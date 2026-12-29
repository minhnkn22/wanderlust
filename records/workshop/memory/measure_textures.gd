extends SceneTree
## Measures Raw vs BC7 (BPTC) vs BC1/BC3 (S3TC) vs Half-Size Raw (for baked lightmaps)
## on every uncompressed > 1 MB VRAM texture in places/bixby/game/.
## Usage:
##   godot --headless --path places/bixby/game --script <this.gd> -- <list.json> <out_dir>

const Pictures := preload("res://addons/anka_world/pictures.gd")

static func _diff_stats(orig: Image, recon: Image) -> Dictionary:
	var w := orig.get_width()
	var h := orig.get_height()
	var a: Image = orig
	if a.get_format() != Image.FORMAT_RGBA8:
		a = a.duplicate()
		a.convert(Image.FORMAT_RGBA8)
	var b: Image = recon
	if b.is_compressed():
		b = b.duplicate()
		if b.decompress() != OK:
			return {"error": "decompress_failed"}
	if b.get_width() != w or b.get_height() != h:
		b = b.duplicate()
		b.resize(w, h, Image.INTERPOLATE_BILINEAR)
	if b.get_format() != Image.FORMAT_RGBA8:
		b = b.duplicate()
		b.convert(Image.FORMAT_RGBA8)
	var ba := a.get_data()
	var bb := b.get_data()
	var n := ba.size()
	var hist := PackedInt64Array()
	hist.resize(256)
	var sum_err := 0
	var max_err := 0
	for i in n:
		var d := absi(ba[i] - bb[i])
		hist[d] += 1
		sum_err += d
		if d > max_err:
			max_err = d
	var mean_err := float(sum_err) / float(n)
	var target99 := int(ceil(float(n) * 0.99))
	var cum := 0
	var p99 := 0
	for v in 256:
		cum += hist[v]
		if cum >= target99:
			p99 = v
			break
	return {"mean": snappedf(mean_err, 0.001), "p99": p99, "max": max_err}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Usage: measure_textures.gd -- <list.json> <out_dir>")
		quit(1)
		return
	var items: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var out_dir: String = args[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var results := []
	var idx := 0
	for item in items:
		idx += 1
		var rel: String = item.rel
		var abs_path: String = item.abs
		var has_mips: bool = bool(item.mips)
		var is_lightmap: bool = bool(item.lightmap)
		var orig := Pictures.load_image(abs_path, false)
		if orig == null:
			results.append({"rel": rel, "error": "load_failed"})
			continue
		var w := orig.get_width()
		var h := orig.get_height()
		var orig_fmt := orig.get_format()
		var has_alpha := orig.detect_alpha() != Image.ALPHA_NONE
		# Raw GPU size: Metal/ANGLE WebGL2 stores RGB8/RGBA8 as 4 B/px
		var mip_mult := (4.0 / 3.0) if has_mips else 1.0
		var raw_vram := int(round(w * h * 4 * mip_mult))

		# Prepare div-4 padded copy if needed for block compression
		var work: Image = orig.duplicate()
		var pw := (w + 3) & ~3
		var ph := (h + 3) & ~3
		if pw != w or ph != h:
			work.resize(pw, ph, Image.INTERPOLATE_LANCZOS)
		if has_mips:
			work.generate_mipmaps()

		# BC7 (BPTC)
		var bc7: Image = work.duplicate()
		var bc7_ok := bc7.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_GENERIC) == OK
		var bc7_vram := bc7.get_data().size() if bc7_ok else 0
		var bc7_fmt := bc7.get_format() if bc7_ok else -1
		var bc7_err := _diff_stats(orig, bc7) if bc7_ok else {"error": "compress_failed"}
		var bc7_raw_path := out_dir.path_join("t_%03d_bc7.raw" % idx)
		if bc7_ok:
			var f := FileAccess.open(bc7_raw_path, FileAccess.WRITE)
			f.store_buffer(bc7.get_data())
			f.close()

		# BC1/BC3 (S3TC)
		var s3tc: Image = work.duplicate()
		var s3tc_ok := s3tc.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC) == OK
		var s3tc_vram := s3tc.get_data().size() if s3tc_ok else 0
		var s3tc_fmt := s3tc.get_format() if s3tc_ok else -1
		var s3tc_err := _diff_stats(orig, s3tc) if s3tc_ok else {"error": "compress_failed"}
		var s3tc_raw_path := out_dir.path_join("t_%03d_s3tc.raw" % idx)
		if s3tc_ok:
			var f := FileAccess.open(s3tc_raw_path, FileAccess.WRITE)
			f.store_buffer(s3tc.get_data())
			f.close()

		var entry := {
			"rel": rel,
			"group": item.group,
			"w": w, "h": h, "pw": pw, "ph": ph,
			"mips": has_mips, "alpha": has_alpha, "lightmap": is_lightmap,
			"raw_vram": raw_vram,
			"bc7_vram": bc7_vram, "bc7_fmt": bc7_fmt, "bc7_err": bc7_err, "bc7_raw_path": bc7_raw_path if bc7_ok else "",
			"s3tc_vram": s3tc_vram, "s3tc_fmt": s3tc_fmt, "s3tc_err": s3tc_err, "s3tc_raw_path": s3tc_raw_path if s3tc_ok else "",
		}

		# Half-size raw for baked lightmaps
		if is_lightmap:
			var half: Image = orig.duplicate()
			half.resize(w / 2, h / 2, Image.INTERPOLATE_LANCZOS)
			var half_vram := int(round((w / 2) * (h / 2) * 4 * mip_mult))
			var half_png := out_dir.path_join("t_%03d_half.png" % idx)
			half.save_png(half_png)
			entry["half_vram"] = half_vram
			entry["half_err"] = _diff_stats(orig, half)
			entry["half_png_path"] = half_png

		results.append(entry)
		if idx % 10 == 0 or idx == items.size():
			print("Compressed %d/%d (%s)" % [idx, items.size(), rel])

	var out_f := FileAccess.open(out_dir.path_join("results.json"), FileAccess.WRITE)
	out_f.store_string(JSON.stringify(results, "  "))
	out_f.close()
	print("MEASURE_TEXTURES_DONE count=%d" % results.size())
	quit()

extends SceneTree
# godot --headless --path GAME --script res://addons/anka_world/pictures_pack.gd -- [OPTIONS] FOLDER ...
# Packs standalone PNG/JPEG/WebP textures in-place into GPU-compressed ATEX (S3TC DXT1/DXT5 + zstd)
# with pre-generated mipmaps so browser builds use 4x-8x less GPU VRAM and skip CPU decode/mipmaps.
#
# Options:
#   --flip NAME        pre-flip vertically before compression (matched by file basename)
#   --skip NAME        leave file untouched (matched by file basename; e.g. CPU-sliced sheets)
#   --resize NAME:W:H  resize before compression (e.g. to match Texture2DArray layer size)
#   --pad4             resize non-multiple-of-4 dimensions up to the next multiple of 4
#   --bptc             compress with BC7 (Image.COMPRESS_BPTC) instead of S3TC
#   --out-ext EXT      write side-by-side output with extension EXT (e.g. .atex) instead of overwriting in place
#   --raw              store raw GPU-compressed blocks without inner zstd (cuts WASM decode peak when HTTP serves .br)
#   --zstd PATH        optional zstd CLI path for level-9 compression

const Pictures := preload("pictures.gd")

var _flips := {}
var _skips := {"worn.webp.bin": true, "plates.png.bin": true}
var _resizes := {}
var _pad4 := false
var _mode := Image.COMPRESS_S3TC
var _out_ext := ""
var _raw := false
var _mipmaps := true
var _zstd := ""


static func _is_dark(image: Image) -> bool:
	for y in 8:
		for x in 8:
			var c := image.get_pixel((2 * x + 1) * image.get_width() / 16, (2 * y + 1) * image.get_height() / 16)
			if c.a > 0.1 and c.srgb_to_linear().get_luminance() > 0.02: return false
	return true


func _walk(path: String, out: Array) -> void:
	var dir := DirAccess.open(path)
	if dir == null: return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		var full := path.path_join(name)
		if dir.current_is_dir():
			if not name.begins_with("."): _walk(full, out)
		else:
			out.append(full)
		name = dir.get_next()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var folders := []
	var i := 0
	while i < args.size():
		match args[i]:
			"--flip":
				i += 1
				if i < args.size(): _flips[args[i]] = true
			"--skip":
				i += 1
				if i < args.size(): _skips[args[i]] = true
			"--resize":
				i += 1
				if i < args.size():
					var parts := args[i].split(":")
					if parts.size() == 3: _resizes[parts[0]] = Vector2i(int(parts[1]), int(parts[2]))
			"--pad4":
				_pad4 = true
			"--bptc":
				_mode = Image.COMPRESS_BPTC
			"--out-ext":
				i += 1
				if i < args.size(): _out_ext = args[i]
			"--raw":
				_raw = true
			"--no-mipmaps":
				_mipmaps = false
			"--zstd":
				i += 1
				if i < args.size(): _zstd = args[i]
			_:
				folders.append(args[i])
		i += 1
	var files := []
	for folder in folders:
		if FileAccess.file_exists(folder): files.append(folder)
		else: _walk(folder, files)
	files.sort()
	var packed := 0
	var skipped := 0
	var bytes_before := 0
	var bytes_after := 0
	var vram_before := 0.0
	var vram_after := 0.0
	var t0 := Time.get_ticks_msec()
	for path in files:
		var base: String = path.get_file()
		if _skips.has(base): continue
		if base.ends_with(".glb.bin") or base.ends_with(".lighter.bin") or base.ends_with(".json") or base.ends_with(".txt") or base.ends_with(".motion.bin") or base.ends_with(".ttf") or base.ends_with(".otf") or base in ["pacific.bin", "sounds.bin", "footing.bin", "soil.bin"]:
			continue
		var raw := FileAccess.get_file_as_bytes(path)
		if raw.size() < 16 or Pictures.is_packed(raw): continue
		var is_png := raw[0] == 0x89 and raw[1] == 0x50
		var is_jpg := raw[0] == 0xFF and raw[1] == 0xD8
		var is_webp := raw[0] == 0x52 and raw[1] == 0x49
		if not (is_png or is_jpg or is_webp): continue
		var img := Pictures.decode_image(raw)
		if img == null: continue
		var w := img.get_width()
		var h := img.get_height()
		if _resizes.has(base):
			var want: Vector2i = _resizes[base]
			if w != want.x or h != want.y:
				img.resize(want.x, want.y, Image.INTERPOLATE_LANCZOS)
				w = want.x
				h = want.y
		if _pad4 and ((w % 4) != 0 or (h % 4) != 0):
			w = (w + 3) & ~3
			h = (h + 3) & ~3
			img.resize(w, h, Image.INTERPOLATE_LANCZOS)
		if w < 16 or h < 16 or (w % 4) != 0 or (h % 4) != 0:
			skipped += 1
			continue
		var flipped: bool = _flips.has(base)
		if flipped: img.flip_y()
		if base.ends_with(".png.bin") and img.detect_alpha() != Image.ALPHA_NONE:
			img.fix_alpha_edges()
		var dark := _is_dark(img)
		var out := Pictures.encode_image(img, _mode, dark, flipped, _zstd, _raw, _mipmaps)
		if out.is_empty():
			skipped += 1
			continue
		var dst: String = path if _out_ext.is_empty() else (path.get_basename() + _out_ext)
		var f := FileAccess.open(dst, FileAccess.WRITE)
		if f == null: continue
		f.store_buffer(out)
		f.close()
		packed += 1
		bytes_before += raw.size()
		bytes_after += out.size()
		vram_before += w * h * 4 * 1.3333 / 1048576.0
		vram_after += out.decode_u32(12) / 1048576.0
	print("Packed %d textures (%d skipped) in %d ms: %.1f -> %.1f MB on disk, %.0f -> %.0f MB Metal VRAM" % [
		packed, skipped, Time.get_ticks_msec() - t0, bytes_before / 1e6, bytes_after / 1e6, vram_before, vram_after
	])
	quit()

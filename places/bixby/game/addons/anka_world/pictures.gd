extends RefCounted
## Pictures in a form that graphics cards read by themselves, at a quarter of the memory. A scan of 1024 pixels takes 5.3 MB on the card as it is decoded, and 1.3 packed.
##
##   var leaf := Pictures.one([path], func(): return Grove.read(path))           # an ImageTexture
##   var scans := Pictures.layers(paths, func(): return paths.map(read))          # a Texture2DArray
##
## Packing takes seconds for each picture and only an editor build can do it, so it is done once, beforehand: tools/play/pack.gd runs the game without a screen and
## writes what the game asks for into data/pictures. Whoever has not packed gets the picture as `make` reads it, and nothing else changes. The files are named by
## what they were made from: a new scan is never shown by an old file. They are built, so keep them out of version control, and in the export.
##
## Not for maps and fields, whose numbers must stay as they are.

## Where they lie. Set it before anything is read, if at all.
static var folder := "res://data/pictures"
## Raise it when what lies in a file changes.
const VERSION := 1
## Self-describing pre-compressed GPU texture header (16 bytes):
## "ATEX" (4) + ver (u8) + Image.Format (u8) + mipmaps (u8) + flags (u8: bit0=dark, bit1=flipped)
## + width (u16) + height (u16) + raw_len (u32), followed by zstd-compressed image bytes.
const MAGIC := [0x41, 0x54, 0x45, 0x58]
const HEADER_SIZE := 16
const FLAG_DARK := 1
const FLAG_FLIPPED := 2
const FLAG_RAW := 4

## True when `bytes` begins with an ATEX packed texture header.
static func is_packed(bytes: PackedByteArray) -> bool:
	return bytes.size() >= HEADER_SIZE and bytes[0] == 0x41 and bytes[1] == 0x54 and bytes[2] == 0x45 and bytes[3] == 0x58


## Dark-print flag stored in an ATEX header so Simple.dark() need not decompress.
static func is_dark_packed(bytes: PackedByteArray) -> bool:
	return is_packed(bytes) and (bytes[7] & FLAG_DARK) != 0


## Decode an ATEX packed texture or a plain PNG/JPEG/WebP buffer into an Image.
static func decode_image(bytes: PackedByteArray) -> Image:
	if bytes.is_empty(): return null
	if is_packed(bytes):
		if bytes[4] != 1: return null
		var fmt := bytes[5]
		var mips := bytes[6] != 0
		var w := bytes.decode_u16(8)
		var h := bytes.decode_u16(10)
		var raw_len := bytes.decode_u32(12)
		var is_raw := (bytes[7] & FLAG_RAW) != 0
		var raw := bytes.slice(HEADER_SIZE) if is_raw else bytes.slice(HEADER_SIZE).decompress(raw_len, FileAccess.COMPRESSION_ZSTD)
		if raw.size() != raw_len: return null
		return _image_from_atex(w, h, mips, fmt, raw)
	var image := Image.new()
	var err := ERR_INVALID_DATA
	if bytes.size() >= 4 and bytes[0] == 0x89 and bytes[1] == 0x50: err = image.load_png_from_buffer(bytes)
	elif bytes.size() >= 3 and bytes[0] == 0xFF and bytes[1] == 0xD8: err = image.load_jpg_from_buffer(bytes)
	else: err = image.load_webp_from_buffer(bytes)
	return image if err == OK else null


static func _image_from_atex(w: int, h: int, mips: bool, fmt: int, raw: PackedByteArray) -> Image:
	var img := Image.create_from_data(w, h, mips, fmt, raw)
	if img == null: return null
	var need_s3tc := fmt in [Image.FORMAT_DXT1, Image.FORMAT_DXT3, Image.FORMAT_DXT5]
	var need_bptc := fmt in [Image.FORMAT_BPTC_RGBA, Image.FORMAT_BPTC_RGBF, Image.FORMAT_BPTC_RGBFU]
	if (need_s3tc and not OS.has_feature("s3tc")) or (need_bptc and not OS.has_feature("bptc")):
		if img.decompress() != OK: return null
	return img


## True when `path` is an ATEX file whose GPU format this host supports natively without CPU decompression.
static func supported_packed_file(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < HEADER_SIZE: return false
	var head := f.get_buffer(HEADER_SIZE)
	f.close()
	if not is_packed(head) or head[4] != 1: return false
	var fmt := head[5]
	if fmt in [Image.FORMAT_DXT1, Image.FORMAT_DXT3, Image.FORMAT_DXT5]: return OS.has_feature("s3tc")
	if fmt in [Image.FORMAT_BPTC_RGBA, Image.FORMAT_BPTC_RGBF, Image.FORMAT_BPTC_RGBFU]: return OS.has_feature("bptc")
	return true


# Read an image file without duplicating ATEX payloads via slice(), freeing raw buffers before returning.
static func _read_file_image(path: String, mipmaps := true) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return [null, false, false]
	var total := f.get_length()
	if total >= HEADER_SIZE:
		var head := f.get_buffer(HEADER_SIZE)
		if is_packed(head) and head[4] == 1:
			var fmt := head[5]
			var mips := head[6] != 0
			var dark := (head[7] & FLAG_DARK) != 0
			var is_raw := (head[7] & FLAG_RAW) != 0
			var w := head.decode_u16(8)
			var h := head.decode_u16(10)
			var raw_len := head.decode_u32(12)
			var raw: PackedByteArray
			if is_raw:
				raw = f.get_buffer(total - HEADER_SIZE)
				f.close()
			else:
				var payload := f.get_buffer(total - HEADER_SIZE)
				f.close()
				raw = payload.decompress(raw_len, FileAccess.COMPRESSION_ZSTD)
				payload.clear()
			if raw.size() != raw_len: return [null, true, dark]
			var img := _image_from_atex(w, h, mips, fmt, raw)
			raw.clear()
			return [img, true, dark]
		f.seek(0)
	var bytes := f.get_buffer(total)
	f.close()
	var image := decode_image(bytes)
	bytes.clear()
	if image == null: return [null, false, false]
	if mipmaps and not image.has_mipmaps() and not image.is_compressed(): image.generate_mipmaps()
	return [image, false, false]


## Load an Image from a path (ATEX, PNG, JPEG or WebP), generating mipmaps if needed.
static func load_image(path: String, mipmaps := true) -> Image:
	return _read_file_image(path, mipmaps)[0]


## Load an ImageTexture from a path (ATEX, PNG, JPEG or WebP). Preserves ATEX dark metadata.
static func load_texture(path: String, mipmaps := true) -> ImageTexture:
	var got := _read_file_image(path, mipmaps)
	var image: Image = got[0]
	if image == null: return null
	var tex := ImageTexture.create_from_image(image)
	if got[1]: tex.set_meta(&"dark", got[2])
	return tex


## Create an ImageTexture directly from an in-memory ATEX/PNG/JPEG/WebP buffer.
static func texture_from_bytes(bytes: PackedByteArray, mipmaps := true) -> ImageTexture:
	var packed := is_packed(bytes)
	var dark := is_dark_packed(bytes) if packed else false
	var image := decode_image(bytes)
	if image == null: return null
	if mipmaps and not image.has_mipmaps() and not image.is_compressed(): image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	if packed: tex.set_meta(&"dark", dark)
	return tex


## Create an ImageTexture from a split 16-byte ATEX header and payload buffer (avoids duplicating a large payload via slice() in WASM).
static func texture_from_atex_parts(head: PackedByteArray, payload: PackedByteArray) -> ImageTexture:
	if not is_packed(head) or head[4] != 1: return null
	var fmt := head[5]
	var mips := head[6] != 0
	var dark := (head[7] & FLAG_DARK) != 0
	var is_raw := (head[7] & FLAG_RAW) != 0
	var w := head.decode_u16(8)
	var h := head.decode_u16(10)
	var raw_len := head.decode_u32(12)
	var raw: PackedByteArray = payload if is_raw else payload.decompress(raw_len, FileAccess.COMPRESSION_ZSTD)
	if not is_raw: payload.clear()
	if raw.size() != raw_len: return null
	var img := _image_from_atex(w, h, mips, fmt, raw)
	raw.clear()
	if img == null: return null
	var tex := ImageTexture.create_from_image(img)
	tex.set_meta(&"dark", dark)
	return tex


## Build-time encoder (editor / headless): compress `image` into an ATEX buffer.
## Returns empty PackedByteArray if dimensions are not divisible by 4 or compression fails.
static func encode_image(image: Image, compress_mode := Image.COMPRESS_S3TC, dark := false, flipped := false, zstd_bin := "", uncompressed := false, mipmaps := true) -> PackedByteArray:
	var w := image.get_width()
	var h := image.get_height()
	if w < 16 or h < 16 or (w % 4) != 0 or (h % 4) != 0: return PackedByteArray()
	var copy: Image = image.duplicate()
	if copy.is_compressed():
		if copy.decompress() != OK: return PackedByteArray()
	if mipmaps and not copy.has_mipmaps(): copy.generate_mipmaps()
	if copy.compress(compress_mode, Image.COMPRESS_SOURCE_GENERIC) != OK: return PackedByteArray()
	var raw := copy.get_data()
	var packed: PackedByteArray
	if uncompressed:
		packed = raw
	else:
		if not zstd_bin.is_empty():
			var tmp := OS.get_temp_dir().path_join("atex-%d.bin" % randi())
			var f := FileAccess.open(tmp, FileAccess.WRITE)
			if f:
				f.store_buffer(raw)
				f.close()
				var out := []
				if OS.execute(zstd_bin, ["-9", "-f", "-q", tmp, "-o", tmp + ".zst"], out) == 0:
					packed = FileAccess.get_file_as_bytes(tmp + ".zst")
				DirAccess.remove_absolute(tmp)
				DirAccess.remove_absolute(tmp + ".zst")
		if packed.is_empty(): packed = raw.compress(FileAccess.COMPRESSION_ZSTD)
	var head := PackedByteArray()
	head.resize(HEADER_SIZE)
	for i in 4: head[i] = MAGIC[i]
	head[4] = 1
	head[5] = copy.get_format()
	head[6] = 1 if copy.has_mipmaps() else 0
	head[7] = (FLAG_DARK if dark else 0) | (FLAG_FLIPPED if flipped else 0) | (FLAG_RAW if uncompressed else 0)
	head.encode_u16(8, w)
	head.encode_u16(10, h)
	head.encode_u32(12, raw.size())
	head.append_array(packed)
	return head

## Set by tools/play/pack.gd: pack whatever is asked for and not there yet.
static var packing := false
static var _asked := {}
static var _told := false
# What somebody holds now, by its name: whoever asks for the same gets the same, and it goes with the last of them.
static var _held := {}
static var _manifest := {}
static var _manifest_folder := ""
static var _lock := Mutex.new()


## `sources` are the files that it is made of, `make` returns the Image with its mipmaps. `how` tells apart two pictures out of the same files.
static func one(sources: Array, make: Callable, how := "") -> ImageTexture:
	var by := _by(sources, how)
	var kept = _kept(by)
	if kept: return kept
	var name := _name(sources, how)
	kept = _kept(name)
	if kept: return _hold(by, kept)
	var packed := _read(sources, how)
	if packed.is_empty():
		var image: Image = make.call()
		if image == null: return null
		packed = _pack([image], sources, how)
	return _hold(by, _hold(name, ImageTexture.create_from_image(packed[0])))


## The same for pictures of one size in one array. `make` returns an Array of them, or null if one is missing.
static func layers(sources: Array, make: Callable, how := "") -> Texture2DArray:
	var by := _by(sources, how + " layers")
	var kept = _kept(by)
	if kept: return kept
	var name := _name(sources, how + " layers")
	kept = _kept(name)
	if kept: return _hold(by, kept)
	var packed := _read(sources, how + " layers")
	if packed.is_empty():
		var images = make.call()
		if images == null or images.is_empty(): return null
		packed = _pack(images, sources, how + " layers")
	var out := Texture2DArray.new()
	var typed: Array[Image] = []
	typed.assign(packed)
	return _hold(by, _hold(name, out)) if out.create_from_images(typed) == OK else null


static func _kept(name: String) -> Texture:
	if packing or name.is_empty(): return null
	# Vehicles and stretches of a road are read on other threads.
	_lock.lock()
	var out = _held[name].get_ref() if _held.has(name) else null
	_lock.unlock()
	return out


static func _hold(name: String, what: Texture) -> Texture:
	if name.is_empty(): return what
	_lock.lock()
	for other in _held.keys():
		if _held[other].get_ref() == null: _held.erase(other)
	_held[name] = weakref(what)
	_lock.unlock()
	return what


# What lies in a pack never changes, so what somebody holds of it is found by its paths alone. Its file may be gone: a page puts a pack away once all in it is read,
# and the hedges that grew after that stopped the game. Empty for loose files, which are read and told apart by what is in them.
static func _by(sources: Array, how: String) -> String:
	return "%s %s %s" % [folder, how, " ".join(sources)] if sources.all(func(path): return FileAccess.get_modified_time(path) == 0) else ""


static func _source_md5(path: String) -> String:
	if FileAccess.file_exists(path): return FileAccess.get_md5(path)
	_lock.lock()
	var cur := folder
	if _manifest_folder != cur:
		_manifest = {}
		_manifest_folder = cur
		var manifest_path := cur.path_join("packed.json")
		if FileAccess.file_exists(manifest_path):
			var json := JSON.new()
			if json.parse(FileAccess.get_file_as_string(manifest_path)) == OK and json.data is Dictionary and json.data.get("from") is Dictionary:
				_manifest = json.data.from
	var out: Variant = _manifest.get(path, "")
	_lock.unlock()
	return out.to_lower() if out is String and out.length() == 32 and out.is_valid_hex_number() else ""


static func _name(sources: Array, how: String) -> String:
	var said := "%d %s" % [VERSION, how]
	for path in sources:
		var digest := _source_md5(path)
		said += " " + (digest if digest else "missing:" + str(path))
	return folder.path_join(said.md5_text() + ".bin")


static func _read(sources: Array, how: String) -> Array:
	if not packing and not DirAccess.dir_exists_absolute(folder):
		if not _told and DisplayServer.get_name() != "headless" and OS.has_feature("editor"): print("The pictures of this place are not packed, so the graphics card holds four times as much of them. Once: godot --headless --path game --script .../tools/play/pack.gd")
		_told = true
		return []
	var path := _name(sources, how)
	_lock.lock()
	_asked[path.get_file()] = sources
	_lock.unlock()
	if not OS.has_feature("bptc") or not FileAccess.file_exists(path): return []
	var file := FileAccess.open(path, FileAccess.READ)
	var about = JSON.parse_string(file.get_line())
	if not about is Dictionary: return []
	var out := []
	for i in int(about.many):
		var bytes := file.get_buffer(int(about.packed[i])).decompress(int(about.bytes), FileAccess.COMPRESSION_ZSTD)
		if bytes.size() != int(about.bytes): return []
		out.append(Image.create_from_data(int(about.wide), int(about.high), about.mipmaps, int(about.format), bytes))
	return out


static func _pack(images: Array, sources: Array, how: String) -> Array:
	if not packing: return images
	var out := []
	for image: Image in images:
		var small: Image = image.duplicate()
		if small.is_compressed() or small.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_GENERIC) != OK: return images
		out.append(small)
	var about := {"many": out.size(), "wide": out[0].get_width(), "high": out[0].get_height(), "mipmaps": out[0].has_mipmaps(), "format": out[0].get_format(), "bytes": out[0].get_data().size(), "packed": []}
	if out.any(func(i): return i.get_data().size() != about.bytes): return images
	var parts := out.map(func(i): return i.get_data().compress(FileAccess.COMPRESSION_ZSTD))
	about.packed = parts.map(func(p): return p.size())
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(_name(sources, how), FileAccess.WRITE)
	if file == null: return images
	file.store_line(JSON.stringify(about))
	for part in parts: file.store_buffer(part)
	return out


## Takes away files that nobody has asked for since the game began, and writes down what the others were made from, for tools/play/packed.py. Returns how many stay.
static func tidy() -> int:
	_lock.lock()
	var stay := 0
	for name in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		if _asked.has(name): stay += 1
		elif name.ends_with(".bin"): DirAccess.remove_absolute(folder.path_join(name))
	var from := {}
	for name in _asked:
		for path in _asked[name]: from[path] = _source_md5(path)
	var path := folder.path_join("packed.json")
	if stay:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify({"about": "Written by tools/play/pack.gd: what the pictures here were made from", "from": from}, " "))
			file.close()
		else: push_error("Cannot write " + path)
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	_manifest = {}
	_manifest_folder = ""
	_lock.unlock()
	return stay

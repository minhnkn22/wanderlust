extends RefCounted
## A scanned surface at the size it really has, from the folder that tools/polyhaven.py fills.
##
##   var scans := Scanned.open(folder)
##   wall.material_override = scans.surface("white_stucco")
##
## Laid out by place in the world, so walls, kerbs and slabs that meet carry one unbroken surface and
## need no texture layout. For a mesh with a layout of its own in metres, say `laid := true`.

const Pictures := preload("../pictures.gd")

var folder := ""
var rows := {}
var _made := {}
var _textures := {}
var _raw := {}
var _known := {}


static func open(at: String) -> RefCounted:
	var scans := new()
	scans.folder = at
	var text := FileAccess.get_file_as_string(at.path_join("polyhaven.json"))
	scans.rows = JSON.parse_string(text) if text else {}
	return scans


## Supply one streamed scan picture directly from bytes (ATEX/JPG/PNG/WebP), avoiding MEMFS parcels.
## Set `keep_raw := true` for scans consumed as CPU Images (e.g. Fronts Texture2DArray layers), then call release_raw() once built.
func put_bytes(name: String, part: String, bytes: PackedByteArray, keep_raw := false) -> bool:
	if bytes.is_empty(): return false
	var key := "%s/%s" % [name, part]
	if keep_raw:
		_raw[key] = bytes
		if _raw.has("%s/diff" % name) and _raw.has("%s/nor_gl" % name): _known[name] = true
		return true
	var tex := Pictures.texture_from_bytes(bytes)
	if tex == null: return false
	_textures[key] = tex
	if _textures.has("%s/diff" % name) and _textures.has("%s/nor_gl" % name): _known[name] = true
	return true


## Supply one already-decoded GPU Texture2D (e.g. from Later.ask_texture) without a WASM slice copy.
func put_texture(name: String, part: String, tex: Texture2D) -> bool:
	if tex == null: return false
	var key := "%s/%s" % [name, part]
	_textures[key] = tex
	if _textures.has("%s/diff" % name) and _textures.has("%s/nor_gl" % name): _known[name] = true
	return true


## Drop temporary compressed buffers held for Texture2DArray layers once built.
func release_raw() -> void:
	_raw.clear()


## Drop temporary compressed buffers for specific scan names once their Texture2DArray is built.
func release_raw_names(names: Array) -> void:
	for name in names:
		_raw.erase("%s/diff" % name)
		_raw.erase("%s/nor_gl" % name)


## True when both albedo and relief maps for `name` are available (loaded, streamed, or on disk).
func has(name: String) -> bool:
	if _known.get(name, false): return true
	if not rows.has(name) or not rows[name].has("files"): return false
	for part in ["diff", "nor_gl"]:
		var key := "%s/%s" % [name, part]
		if _textures.has(key) or _raw.has(key): continue
		var file := "%s_%s.jpg" % [name, part]
		if not rows[name].files.has(file): return false
		var at := folder.path_join(name).path_join(file)
		if not ResourceLoader.exists(at) and not FileAccess.file_exists(at): return false
	_known[name] = true
	return true


## Load a scan picture directly as an Image without allocating a throwaway GPU ImageTexture.
func image(name: String, part: String) -> Image:
	var key := "%s/%s" % [name, part]
	if _raw.has(key):
		var img := Pictures.decode_image(_raw[key])
		if img and not img.has_mipmaps() and not img.is_compressed(): img.generate_mipmaps()
		return img
	if _textures.has(key): return _textures[key].get_image()
	if not rows.has(name) or not rows[name].has("files"): return null
	var file := "%s_%s.jpg" % [name, part]
	if not rows[name].files.has(file): return null
	var at := folder.path_join(name).path_join(file)
	if ResourceLoader.exists(at):
		var tex: Texture2D = load(at)
		return tex.get_image() if tex else null
	if FileAccess.file_exists(at): return Pictures.load_image(at)
	return null


## Shared GPU texture for one channel ("diff", "nor_gl", "arm") of a scan.
func picture(name: String, part: String) -> Texture2D:
	return _picture(name, part)


## `tint` multiplies the scan's own colour, for paint. More than 1 makes it brighter.
## `larger`: drawn at so many times its true size, 1 for that: a wall of cast blocks out of a scan of small ones. A surface at another size than it has is a stand-in, so write it down.
## The same words give the same material, so surfaces that match are drawn together.
func surface(name: String, tint := Color.WHITE, laid := false, larger := 1.0) -> StandardMaterial3D:
	var key := "%s %s %s %s" % [name, var_to_str(tint), laid, larger]      # to_html() ends at 1, and two bright tints would share one
	if _made.has(key): return _made[key]
	if not rows.has(name) or not rows[name].has("metres"):
		push_error("No scanned surface %s in %s" % [name, folder])
		return null
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = _picture(name, "diff")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var relief := _picture(name, "nor_gl")
	if relief:
		mat.normal_enabled = true
		mat.normal_texture = relief
	# Occlusion, roughness and metal share one picture.
	var arm := _picture(name, "arm")
	if arm:
		mat.ao_enabled = true
		mat.ao_texture = arm
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.roughness = 1.0
		mat.roughness_texture = arm
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.metallic = 1.0
		mat.metallic_texture = arm
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	var size: Array = rows[name].metres
	mat.uv1_scale = Vector3(1.0 / size[0], 1.0 / size[1], 1.0 / size[0]) / larger
	if not laid:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_triplanar_sharpness = 8.0
	_made[key] = mat
	return mat


func _picture(name: String, part: String) -> Texture2D:
	var key := "%s/%s" % [name, part]
	if _textures.has(key): return _textures[key]
	if _raw.has(key):
		var tex := Pictures.texture_from_bytes(_raw[key])
		if tex: _textures[key] = tex
		return tex
	var file := "%s_%s.jpg" % [name, part]
	if not rows[name].files.has(file): return null
	var at := folder.path_join(name).path_join(file)
	if ResourceLoader.exists(at):
		var loaded: Texture2D = load(at)
		if loaded: _textures[key] = loaded
		return loaded
	if FileAccess.file_exists(at):
		var tex := Pictures.load_texture(at)
		if tex: _textures[key] = tex
		return tex
	push_error("%s is not imported. Run godot --headless --path game --import" % at)
	return null

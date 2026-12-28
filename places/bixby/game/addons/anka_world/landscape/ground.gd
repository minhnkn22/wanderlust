extends RefCounted
## The material of open ground: ground.gdshader, in every renderer and a browser too, with the scans of environment/scanned.gd and the photograph of tools/landscape/colour.py.
##
##   land.material = Ground.surface(scans, load("res://data/ground.webp"), Rect2(-1100, -2400, 3500, 4800), {"plants": "grass_ground", "soil": "dry_ground_rocks", "rock": "rock_face_03", "cliff": "aerial_rocks_02"})
##
## Two more words are numbers and not scans, both from photographs taken on the ground: "green": [r, g, b] multiplies the photograph where it is green, since scrub seen
## from a road is darker than from an aeroplane, "dry": [r, g, b] does so where it is not, since haze turns dry grass and dirt grey, and "stone": [r, g, b] or [r, g, b, share] is the region's own rock, linear, and how much of a cliff is that.
## "brightest": 0.42 is the most that the ground reflects, dry sand: what the photograph has brighter beside a road was paint or glare.
##
## A fifth, "litter", is what lies below trees, where below() says that they stand and in the colour that its picture has there: {"litter": "forest_leaves_04"}. Without it the ground there is like that around.

const Look := preload("ground.gdshader")
const Pictures := preload("../pictures.gd")
const Stack := preload("../display/stack.gd")
# What the grounds of several stretches share, as long as one of them is there.
static var _piles := {}


static func surface(scans: RefCounted, photo: Texture2D, frame: Rect2, names: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Look
	mat.set_shader_parameter("photo", photo)
	mat.set_shader_parameter("photo_frame", Vector4(frame.position.x, frame.position.y, 1.0 / frame.size.x, 1.0 / frame.size.y))
	var kinds := ["plants", "soil", "rock", "cliff"]
	if names.has("litter"): kinds.append("litter")
	var pile := _pile(scans, kinds.map(func(kind): return names[kind]))
	mat.set_shader_parameter("tones", pile.tones)
	mat.set_shader_parameter("reliefs", pile.reliefs)
	var sizes := Vector4.ZERO
	for i in kinds.size():
		mat.set_shader_parameter(kinds[i] + "_mean", pile.means[i])
		if i < 4: sizes[i] = scans.rows[names[kinds[i]]].metres[0]
	mat.set_shader_parameter("sizes", sizes)
	if names.has("litter"): mat.set_shader_parameter("litter_size", scans.rows[names.litter].metres[0])
	for word: String in ["green", "dry"]:
		var tone = names.get(word)
		if tone is Array and tone.size() == 3: mat.set_shader_parameter(word + "_tone", Vector3(tone[0], tone[1], tone[2]))
	if names.has("brightest"): mat.set_shader_parameter("brightest", float(names.brightest))
	var stone = names.get("stone")
	if stone is Array and stone.size() >= 3: mat.set_shader_parameter("stone_tone", Vector4(stone[0], stone[1], stone[2], stone[3] if stone.size() > 3 else 0.55))
	return mat


## Pre-build and return the shared Texture2DArray pile for `names` so callers can release raw scan bytes before loading land.bin.
static func warm(scans: RefCounted, names: Dictionary) -> Dictionary:
	var kinds := ["plants", "soil", "rock", "cliff"]
	if names.has("litter"): kinds.append("litter")
	return _pile(scans, kinds.map(func(kind): return names[kind]))


# The scans in two layered pictures, and their mean colours. They keep the size and the packing that they have, so long as all have the same.
static func _pile(scans: RefCounted, names: Array) -> Dictionary:
	var key: String = scans.folder + ":" + ",".join(names)
	if _piles.has(key):
		var kept: Dictionary = _piles[key]
		var tones = kept.tones.get_ref()
		var reliefs = kept.reliefs.get_ref()
		if tones and reliefs: return {"tones": tones, "reliefs": reliefs, "means": kept.means}
	var colours := names.map(func(name): return scans.image(name, "diff"))
	var tones := Stack.piled(colours, 2048)
	var means := colours.map(func(image): return _mean(image) if image else Vector3.ONE * 0.18)
	colours.clear()
	var relief_imgs := names.map(func(name): return scans.image(name, "nor_gl"))
	var reliefs := Stack.piled(relief_imgs, 2048)
	relief_imgs.clear()
	var out := {"tones": tones, "reliefs": reliefs, "means": means}
	if out.tones and out.reliefs: _piles[key] = {"tones": weakref(out.tones), "reliefs": weakref(out.reliefs), "means": out.means}
	# Without a screen there are no pictures.
	elif DisplayServer.get_name() != "headless": push_error("The scans of the ground cannot be laid in one: " + key)
	return out


## What the ground is like under trees, floor.webp of tools/landscape/growth.py, on the ground `frame`. `shade`: metres to which the sun's shade is drawn.
static func below(mat: ShaderMaterial, picture: Texture2D, frame: Rect2, shade := 100.0) -> void:
	mat.set_shader_parameter("below", picture)
	mat.set_shader_parameter("below_frame", Vector4(frame.position.x, frame.position.y, 1.0 / frame.size.x, 1.0 / frame.size.y))
	mat.set_shader_parameter("below_to", shade)


## A picture made by the tools: as Godot has imported it, a GPU-packed ATEX beside or in place of it, or straight from its file.
static func picture(path: String) -> Texture2D:
	if ResourceLoader.exists(path) and _imported(path):
		var kept: Texture2D = load(path)
		# There may be one for other graphics cards only.
		if kept: return kept
	var packed_path := path.get_basename() + ".atex"
	if FileAccess.file_exists(packed_path) and Pictures.supported_packed_file(packed_path):
		var packed := Pictures.load_texture(packed_path)
		if packed: return packed
	return Pictures.load_texture(path)


# Word beside a picture tells how Godot is to keep it, and where once it has. Only the word goes into Git, so in a fresh copy nothing lies there yet.
static func _imported(path: String) -> bool:
	var told := ConfigFile.new()
	if told.load(path + ".import") != OK: return true
	return Array(told.get_section_keys("remap")).any(func(key): return key.begins_with("path") and FileAccess.file_exists(told.get_value("remap", key)))


# The mean colour of a scan, linear.
static func _mean(image: Image) -> Vector3:
	image = image.duplicate()
	if image.is_compressed(): image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	image.srgb_to_linear()
	image.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
	var c := image.get_pixel(0, 0)
	return Vector3(c.r, c.g, c.b).max(Vector3.ONE * 0.003)

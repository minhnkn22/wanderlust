extends RefCounted
## Packs for people/performer.gd of somebody who is nobody: two balls and a pillar with every part that a real one has, for tests and for whoever has no
## performers of their own. They say what a pack must hold, and show that a game works with them without anybody's face.
##
##   MadeUp.write("/tmp/packs", {"who": "p000", "wears": "m_any", "moves": "any", "stuffs": {"top": "denim"}})    # false if something could not be written

const BONES := ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]
const FINGERS := {"Thumb": ["Metacarpal", "Proximal", "Distal"], "Index": ["Proximal", "Intermediate", "Distal"], "Middle": ["Proximal", "Intermediate", "Distal"],
	"Ring": ["Proximal", "Intermediate", "Distal"], "Little": ["Proximal", "Intermediate", "Distal"]}
const ACTS := ["open", "oh", "eh", "ff", "shut", "frown", "inner", "outer_l", "outer_r", "squint", "sneer", "smile_l", "smile_r", "grin", "sad", "teeth", "press", "lid_half", "lid", "wide"]
const HEAD := 5
const WIDE := 512


static func write(folder: String, plan: Dictionary) -> bool:
	var fine := _head(folder.path_join(plan.who))
	for name in ["face", "relief"]: fine = _picture(folder.path_join(plan.who).path_join(name + ".webp.bin"), Color(0.7, 0.5, 0.4) if name == "face" else Color(0.5, 0.5, 1.0)) and fine
	if plan.get("wears"):
		var at := folder.path_join("clothes").path_join(plan.wears)
		fine = _clothes(at) and fine
		for name in ["picture", "relief"]: fine = _picture(at.path_join(name + ".webp.bin"), Color(0.5, 0.5, 0.5)) and fine
	if plan.get("moves"): fine = _motion(folder.path_join("motions").path_join(plan.moves), plan.get("motions", ["stand", "talk"])) and fine
	for slot in ["top", "legs"]: fine = _picture(folder.path_join("weaves/%s.webp.bin" % plan.get("stuffs", {}).get(slot, "fleece" if slot == "top" else "twill")), Color(0.5, 0.5, 0.5)) and fine
	return _picture(folder.path_join("weaves/skin.webp.bin"), Color(0.5, 0.5, 0.5)) and fine


## The bones in the order of every file.
static func bones() -> Array:
	var out := BONES.duplicate()
	for side in ["Left", "Right"]:
		for name in ["Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot", "Toes"]: out.append(side + name)
		for finger: String in FINGERS: for part: String in FINGERS[finger]: out.append(side + finger + part)
	return out


static func _head(at: String) -> bool:
	var parts := {}
	var points := _ball(parts, "head", Vector3(0, 1.66, 0), 0.11, HEAD)
	_ball(parts, "hair", Vector3(0, 1.69, 0.02), 0.115, HEAD)
	var brows := _ball(parts, "brow", Vector3(0, 1.70, -0.10), 0.02, HEAD)
	parts.head_shapes = _shapes(points)
	parts.brow_shapes = _shapes(brows)
	var rows := ceili(points / float(WIDE))
	return _save(at.path_join("head.bin"), {"kind": "person", "sex": "m", "acts": ACTS, "bones": bones(), "moving": points, "rows": rows, "brow_rows": ceili(brows / float(WIDE)), "brow_moving": brows,
		"paint": {"flesh": [0.45, 0.25, 0.17], "roots": [0.05, 0.03, 0.02], "dye": [0.05, 0.03, 0.02], "sheet": [0.24, 0.22, 0.0]}, "eyes": [[-0.03, 1.68, -0.1], [0.03, 1.68, -0.1]],
		"neck": [0.0, 1.52, 0.01], "head": [0.0, 1.58, 0.0], "edges": {}, "gain": [1.5, 2.0], "loose": 0.01, "hair": [0.05, 0.03, 0.02]}, parts)


static func _clothes(at: String) -> bool:
	var parts := {}
	_ball(parts, "body", Vector3(0, 0.78, 0), 0.78, 0, Vector3(0.28, 1, 0.2))
	return _save(at.path_join("body.bin"), {"kind": "clothes", "sex": "m", "bones": bones(), "edges": {}}, parts)


# Nobody moves but for a slow sway from one side to the other and back.
static func _motion(at: String, names: Array) -> bool:
	var raw := PackedByteArray()
	var count := bones().size()
	var told := {}
	for name: String in names:
		told[name] = {"first": told.size() * 25, "frames": 25, "rate": 12.0}
		for frame in 25:
			var aside := 0.02 * sin(frame * TAU / 24.0)
			for k in count:
				for v: float in [0.0, 0.0, 0.0, 1.0, aside, 0.0, 0.0, 0.0]:
					raw.resize(raw.size() + 2)
					raw.encode_half(raw.size() - 2, v)
	return _bytes(at.path_join("motion.bin"), raw) and _bytes(at.path_join("motion.json"), JSON.stringify({"version": 1, "bones": count, "motions": told}).to_utf8_buffer())


static func _ball(parts: Dictionary, kind: String, at: Vector3, wide: float, bone: int, form := Vector3.ONE) -> int:
	var ball := SphereMesh.new()
	ball.radius = wide
	ball.height = wide * 2.0
	ball.radial_segments = 12
	ball.rings = 6
	var a := ball.get_mesh_arrays()
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var second := PackedVector2Array()
	var colours := PackedByteArray()
	var own := PackedFloat32Array()
	for i in points.size():
		points[i] = points[i] * form + at
		second.append(Vector2.ZERO)
		colours.append_array([128, 128, 0, 255])
		# A share of one would read as the next bone.
		own.append_array([bone + 0.99609375, 0.0, 0.0, 0.0])
	for pair in [["at", points], ["normal", a[Mesh.ARRAY_NORMAL]], ["tangent", a[Mesh.ARRAY_TANGENT]], ["uv", a[Mesh.ARRAY_TEX_UV]], ["uv2", second], ["own", own], ["index", a[Mesh.ARRAY_INDEX]]]:
		parts["%s_%s" % [kind, pair[0]]] = pair[1].to_byte_array()
	parts[kind + "_color"] = colours
	return points.size()


# Every act moves every point a little, each another way.
static func _shapes(points: int) -> PackedByteArray:
	var wide := WIDE * 2 * 4 * 2
	var rows := ceili(points / float(WIDE))
	var out := PackedByteArray()
	out.resize(ACTS.size() * rows * wide)
	for k in ACTS.size():
		for i in points: out.encode_half((k * rows + i / WIDE) * wide + (i % WIDE) * 16 + (k % 3) * 2, 0.004)
	return out


static func _save(path: String, facts: Dictionary, parts: Dictionary) -> bool:
	var blob := PackedByteArray()
	facts.parts = {}
	for name: String in parts:
		facts.parts[name] = [blob.size(), parts[name].size()]
		blob.append_array(parts[name])
	var head := JSON.stringify(facts).to_utf8_buffer()
	var out := "ATP1".to_ascii_buffer()
	out.resize(12)
	out.encode_u32(4, head.size())
	out.encode_u32(8, blob.size())
	out.append_array(head)
	out.append_array(blob.compress(FileAccess.COMPRESSION_ZSTD))
	return _bytes(path, out)


static func _picture(path: String, colour: Color) -> bool:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(colour)
	return _bytes(path, image.save_webp_to_buffer())


static func _bytes(path: String, what: PackedByteArray) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	return file != null and file.store_buffer(what)

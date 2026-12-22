extends SceneTree
# Bakes the cast's own shade and cuts the staff aprons. Run by build.mjs:
#   godot --headless --path PROJECT --script people_bake.gd
# Writes data/people-KEY.shade.bin beside each character.
const Person := preload("res://addons/anka_world/people/person.gd")
# Rocketbox at rest: metres, +Z up, facing -Y, arms straight out.
const FRAME := {"up": Vector3(0, 0, 1), "ahead": Vector3(0, -1, 0), "metre": 1.0}
const EYES := ["Bip01_LEye", "Bip01_REye"]
# The players' own hands are half a metre from the eye in the car.
const CLOSE := {"region": ["Forearm", "Hand", "Finger"], "levels": 2}
const ARMS := ["UpperArm", "Forearm", "Hand", "Finger"]


func _init() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/people-cast.json"))
	var staff := {}
	for spec in catalog.crew:
		if spec.has("apron"): staff[spec.key] = true
	for key in catalog.actors:
		var started := Time.get_ticks_msec()
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var error := doc.append_from_buffer(FileAccess.get_file_as_bytes("res://data/people-%s.bin" % key), "", state, GLTFDocument.IMPORT_FLAG_GENERATE_TANGENT_ARRAYS)
		assert(error == OK)
		var root := doc.generate_scene(state, 30, false, false)
		var rig: Skeleton3D = root.find_child("Skeleton3D", true, false)
		var parts := {}
		var names := []
		for mesh in root.find_children("*", "MeshInstance3D", true, false):
			if not mesh.skin: continue
			var part: String = mesh.mesh.surface_get_material(0).resource_name.get_slice("_", 1)
			parts[part] = {"mesh": mesh.mesh, "solid": part != "opacity"}
			if part == "body" and key in catalog.players: parts[part].close = CLOSE
			var order := Person.bone_names(mesh.skin, rig)
			assert(names.is_empty() or names == order)
			names = order
		var tall: float = rig.get_bone_global_rest(rig.find_bone("Bip01_Pelvis")).origin.z
		var result: Dictionary
		if staff.has(key):
			result = Person.bake(parts, names, FRAME, EYES, ARMS, "body", apron)
		else:
			result = Person.bake(parts, names, FRAME, EYES, ARMS)
		var file := FileAccess.open("res://data/people-%s.shade.bin" % key, FileAccess.WRITE)
		file.store_var(result)
		file.close()
		print("BAKED ", key, " iris ", result.iris, " garment ", result.garment[0].size() if result.has("garment") else 0, " in ", Time.get_ticks_msec() - started, " ms")
		root.free()
	quit()


# A bib apron, in metres on a body 1.48 m to the shoulder: neck and cross
# straps, a tie at the waist, and a skirt to above the knee.
func apron(drape) -> void:
	var tall := 0.0
	for i in drape.body.triangles: tall = maxf(tall, drape.body.vertices[i].z)
	var k := tall / 1.48
	var shape := [[1.27, 0.1], [1.2, 0.112], [1.13, 0.13], [1.07, 0.158], [1.03, 0.185], [0.98, 0.205], [0.9, 0.22], [0.75, 0.232], [0.58, 0.235]]
	var rows := []
	for i in 40:
		var h := lerpf(shape[0][0], shape[-1][0], i / 39.0)
		for j in shape.size() - 1:
			if h <= shape[j][0] and h >= shape[j + 1][0]:
				rows.append([h * k, lerpf(shape[j][1], shape[j + 1][1], (shape[j][0] - h) / (shape[j][0] - shape[j + 1][0])) * k])
				break
	var middle := Vector3(0, 0, 1.0 * k)
	drape.panel(rows, middle, 33, 0.007, 1.03 * k, 0.006)
	drape.belt(middle, 1.03 * k, 0.03, 0.0095)
	for s in [-1.0, 1.0]:
		var ends := PackedFloat32Array([s * 0.088 * k, s * 0.075 * k])
		drape.strap(Vector3(0, 0, 1.2 * k), ends, 0.024, deg_to_rad(27), deg_to_rad(237), 0.0085)

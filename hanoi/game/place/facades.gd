extends Node3D
# The fronts and roofs of every building, from data/fronts (tools/fronts.py) and data/fronts.json.
# Atum World's fronts/ draws them. The town's plain walls and roofs are taken out of each section that comes,
# its outlines keep stopping whoever walks into them.

const Fronts := preload("res://addons/anka_world/fronts/fronts.gd")
const Scanned := preload("res://addons/anka_world/environment/scanned.gd")
# Share of rooms with a light on, by the hour. Estimated from ordinary evenings at home, not counted in a photograph.
const LIT := [[0.0, 0.10], [1.0, 0.04], [5.0, 0.03], [6.0, 0.14], [7.5, 0.08], [16.0, 0.04], [17.0, 0.12], [18.0, 0.36], [19.5, 0.56], [21.5, 0.52], [23.0, 0.24], [24.0, 0.10]]

var main: Node
var fronts := Fronts.new()


func setup(to) -> void:
	main = to
	add_child(fronts)
	var styles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fronts.json"))
	fronts.setup(styles, "res://data/fronts", Scanned.open("res://assets/fronts"))


func dress(_id: String, node: Node3D) -> void:
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := part.mesh as ArrayMesh
		if mesh == null: continue
		for i in range(mesh.get_surface_count() - 1, -1, -1):
			if mesh.surface_get_material(i).resource_name in ["wall", "roof"]:
				# The materials that the town has put over the surfaces move up with them.
				var over := []
				for k in mesh.get_surface_count(): over.append(part.get_surface_override_material(k))
				over.remove_at(i)
				mesh.surface_remove(i)
				for k in over.size(): part.set_surface_override_material(k, over[k])
		if mesh.get_surface_count() == 0: part.visible = false


func step(_dt: float, eye: Vector3) -> void:
	fronts.follow(eye)


func fill(eye: Vector3) -> void:
	fronts.fill(eye)


func lit(_sun: float) -> void:
	var share := 0.0
	for i in LIT.size() - 1:
		if main.hour >= LIT[i][0] and main.hour <= LIT[i + 1][0]:
			share = remap(main.hour, LIT[i][0], LIT[i + 1][0], LIT[i][1], LIT[i + 1][1])
	var up: float = maxf(main.rig.sun_direction.y, 0.0)
	fronts.light(main.rig.sky_light() + main.rig.sun_light() * (0.25 * up + 0.05), main.rig.sun_direction, share)

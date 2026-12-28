extends Node3D
## A hung bridge made by tools/streets/suspension.py: its solids in one painted surface, its ropes and far bars as strands.
##
##   var bridge := Suspension.new()
##   add_child(bridge)
##   bridge.materials = {"plain": paint}                 # optional: any material that takes the points' colour for its own
##   bridge.open("res://data/bridges/gate")              # x across, y up, -z along: turn and place the node
##   for lamp in bridge.lamps: ...                       # where its lamps hang, in its own metres

const STRAND := preload("res://addons/anka_world/streets/strand.gdshader")

var materials := {}
## Where its lamps and the lights for aircraft are, and what it measures (suspension.json).
var lamps: Array[Vector3] = []
var beacons: Array[Vector3] = []
var measures := {}
## The strands' material: `glow` lights them at night, `lamps` is how brightly the lamps among them burn, `least` how many dots the thinnest is wide.
var strand := ShaderMaterial.new()
## How far from the middle of the bars where somebody stands their boxes are drawn; further off the same bars are strands. 0: as the file says.
var near_reach := 0.0


func open(folder: String) -> bool:
	var read = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("suspension.json")))
	if not read is Dictionary or read.get("version") != 1.0:
		push_error("No hung bridge of version 1 in " + folder)
		return false
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(folder.path_join(read.file)), "", state) != OK:
		push_error("Unreadable " + read.file)
		return false
	strand.shader = STRAND
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.62
	var all := {"plain": paint, "strand": strand}
	all.merge(materials, true)
	for i in state.meshes.size():
		var from: ImporterMesh = state.meshes[i].mesh
		var node := MeshInstance3D.new()
		node.name = String(state.nodes[i].resource_name if i < state.nodes.size() else from.resource_name)
		node.mesh = from.get_mesh()
		for k in from.get_surface_count():
			var finish := String(from.get_surface_material(k).resource_name)
			node.set_surface_override_material(k, all.get(finish, paint))
			if finish == "strand":
				# Strands are no solid: they throw no shadow, and nothing is behind them to be hidden.
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.custom_aabb = node.mesh.get_aabb().grow(2.0)
		var reach: float = near_reach if near_reach > 0.0 else read.get("reach", 0.0)
		if reach > 0.0 and node.name == "bars": node.visibility_range_end = reach
		if reach > 0.0 and node.name == "bars_far": node.visibility_range_begin = reach
		add_child(node)
	for p in read.get("lamps", []): lamps.append(Vector3(p[0], p[1], p[2]))
	for p in read.get("beacons", []): beacons.append(Vector3(p[0], p[1], p[2]))
	measures = read.get("measures", {})
	return true

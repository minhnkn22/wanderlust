extends RefCounted
# The car as the game dresses it, without the coast around it.
const Scenery := preload("res://scenery.gd")


static func build(parent: Node, holder: Node3D) -> Node3D:
	var scenery := Scenery.new()
	parent.add_child(scenery)
	scenery.world = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	for spec in scenery.world.specs.values(): spec.map = null
	var car := scenery.model("vehicle")
	holder.add_child(car)
	return scenery


# Triangles of some of its parts in the car's own metres, as they now stand.
static func faces(scenery, part: String, finishes := []) -> PackedVector3Array:
	var out := PackedVector3Array()
	for node in scenery.bodywork.parts[part]:
		if finishes and not String(node.name).get_slice("_", 1) in finishes: continue
		out.append_array(node.transform * node.mesh.get_faces())
	return out


static func solid(scenery, part: String, finishes := []) -> TriangleMesh:
	var mesh := TriangleMesh.new()
	assert(mesh.create_from_faces(faces(scenery, part, finishes)))
	return mesh

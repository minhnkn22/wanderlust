extends RefCounted
# The drawn ground of an area, to find heights on, wherever nobody walks and the road has no answer.
#
# In a browser that ground has not come yet when the first stones and people are set down on it. So a run with --write-soil FILE keeps every answer, and where that file is part of the game, it answers.
const KEPT := "res://data/soil.bin"
static var _known := {}
static var _asked := {}
var _soil: Array = []


func _init(scenery, area: Rect2):
	if FileAccess.file_exists(KEPT):
		if _known.is_empty(): _known = bytes_to_var(FileAccess.get_file_as_bytes(KEPT))
		return
	for tile in scenery.all_sections.values():
		for node: MeshInstance3D in tile.find_children("*", "MeshInstance3D", true, false):
			var mat := node.mesh.surface_get_material(0) if node.mesh else null
			if mat == null or scenery.world.specs.get(mat.resource_name, {}).get("kind") != "terrain": continue
			var at := node.transform
			var up := node.get_parent()
			while up != tile:
				at = up.transform * at
				up = up.get_parent()
			var box: AABB = tile.transform * at * node.mesh.get_aabb()
			if area.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)):
				_soil.append([node.mesh.generate_triangle_mesh(), (tile.transform * at).affine_inverse(), Rect2(box.position.x, box.position.z, box.size.x, box.size.z)])


# Whether there is nothing here to find heights on.
func empty() -> bool:
	return _soil.is_empty() and _known.is_empty()


# NAN where nothing is drawn.
func height(x: float, z: float) -> float:
	var key := Vector2i(roundi(x * 1000.0), roundi(z * 1000.0))
	if not _known.is_empty():
		if not _known.has(key): push_warning("Nobody wrote down how high the ground is at %.2f, %.2f" % [x, z])
		return _known.get(key, NAN)
	var top := NAN
	for soil in _soil:
		if not soil[2].has_point(Vector2(x, z)): continue
		var hit: Dictionary = soil[0].intersect_ray(soil[1] * Vector3(x, 60, z), soil[1].basis * Vector3.DOWN)
		if hit:
			var y: float = (soil[1].affine_inverse() * hit.position).y
			if is_nan(top) or y > top: top = y
	_asked[key] = top
	return top


static func write(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(var_to_bytes(_asked))
	print("The ground's height at %d places" % _asked.size())

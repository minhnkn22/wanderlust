extends RefCounted
# The drawn ground of an area, to find heights on, wherever nobody walks and the road has no answer.
var _soil: Array = []


func _init(scenery, area: Rect2):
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


func empty() -> bool:
	return _soil.is_empty()


# NAN where nothing is drawn.
func height(x: float, z: float) -> float:
	var top := NAN
	for soil in _soil:
		if not soil[2].has_point(Vector2(x, z)): continue
		var hit: Dictionary = soil[0].intersect_ray(soil[1] * Vector3(x, 60, z), soil[1].basis * Vector3.DOWN)
		if hit:
			var y: float = (soil[1].affine_inverse() * hit.position).y
			if is_nan(top) or y > top: top = y
	return top

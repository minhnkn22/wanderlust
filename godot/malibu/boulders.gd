extends "res://addons/anka_world/stones/stones.gd"
# Malibu's real boulders: the bank beside the pier, loose ones on the sand and the rocks at the end of Carbon Beach. Where they lie and how
# large they are was measured by Atum World's tools from a laser survey. See godot/regions/malibu_boulders.
const DATA := "res://data/boulders/"
# Still water, as src/environment.js has it for this coast.
const SEA := -2.4
# Read off the aerial photograph as shares of the sand beside them: 0.7 as light in the middle, 0.6 and 0.85 at a tenth from either end.
const TONES := [Color("6f6a5e"), Color("807b6e"), Color("948d7d")]
const LOOKS := {
	"pier bank": {"buried": 0.45},
	# Waves go over these, and they stand on the bed.
	"point shallows": {"buried": 0.2, "tide": SEA + 1.0},
	"point water": {"buried": 0.1, "tide": SEA + 1.0},
}
# The photograph shows how far these stand out of the water. The survey measured the others from the ground beside them.
const FROM_WATER := ["point water"]
var _soil: Array = []


func setup(scenery) -> void:
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + "stones.json")).stones
	if not open(DATA.path_join("scans")): return
	for zone in rows:
		if rows[zone].is_empty(): continue
		var area := Rect2(rows[zone][0][0], rows[zone][0][1], 0, 0)
		for row in rows[zone]: area = area.expand(Vector2(row[0], row[1]))
		_dig(scenery, area.grow(4.0))
		if zone in FROM_WATER:
			for row in rows[zone]: row[4] += maxf(0.0, SEA - ground(row[0], row[1]))
		var first := laid.size()
		# The game's bed falls off faster than the real one, so the water covers many that the survey saw.
		lay(rows[zone], ground, {"tones": TONES, "tide": SEA + 0.6, "above": SEA + 0.1}.merged(LOOKS.get(zone, {}), true))
		# A bank hides the ground under it. Single stones shade it.
		if zone == "pier bank" or scenery.landscape == null: continue
		for i in range(first, laid.size()): scenery.landscape.add_mesh(mesh(laid[i][1]), laid[i][0], scenery.landscape.OBJECT)
	_soil.clear()
	if scenery.landscape:
		for mat in materials: scenery.landscape.bind(mat)


# The drawn ground of an area, to find heights on.
func _dig(scenery, area: Rect2) -> void:
	_soil.clear()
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
				_soil.append([node.mesh.generate_triangle_mesh(), (tile.transform * at).affine_inverse()])


func ground(x: float, z: float) -> float:
	var top := -100.0
	for soil in _soil:
		var hit: Dictionary = soil[0].intersect_ray(soil[1] * Vector3(x, 60, z), soil[1].basis * Vector3.DOWN)
		if hit: top = maxf(top, (soil[1].affine_inverse() * hit.position).y)
	return top

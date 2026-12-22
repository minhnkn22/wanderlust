extends SceneTree
# Malibu's adapter for Atum World vegetation without a GPU: its kit recipes
# are valid and bounded, the plants it reads off baked card vegetation are
# the same plants when the cards are moved, reordered and put on a slope,
# and each baked mesh goes to the cover mask as what it is. The cards are
# built the way src/chaparral.js lays them out.
#   godot --headless --path <project> --script flora.gd
const Flora := preload("res://flora.gd")
const Landscape := preload("res://landscape.gd")
const Kit := preload("res://addons/anka_world/vegetation/kit.gd")
const Stand := preload("res://addons/anka_world/vegetation/stand.gd")
const Cover := preload("res://addons/anka_world/vegetation/cover.gd")
const FOOT := [0.504, 0.486, 0.529, 0.449, 0.491, 0.458]
# x, z, height, width, plate, cards, rows, tint and its multiplier
const PLANTS := [
	[0.0, 0.0, 1.4, 0.9, 4, 3, 1, Color(0.5, 0.6, 0.3), 2.0],
	[6.0, 2.0, 5.2, 2.6, 1, 3, 2, Color(0.4, 0.5, 0.3), 1.0],
	[-4.0, 3.0, 0.8, 0.5, 5, 2, 1, Color(0.6, 0.5, 0.25), 3.0],
	[9.0, -7.0, 7.0, 2.0, 3, 3, 2, Color(0.4, 0.5, 0.3), 1.0],
	[2.0, -5.0, 0.2, 0.2, 5, 2, 1, Color(0.3, 0.4, 0.2), 4.0],
	[2.6, -5.1, 0.6, 0.4, 4, 3, 1, Color(0.2, 0.3, 0.2), 1.0],
]
var failed := false


func check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)


func plant(points: PackedVector3Array, uvs: PackedVector2Array, colors: PackedColorArray, indices: PackedInt32Array,
		at: Vector3, p: Array, turn: float) -> void:
	var type: int = p[4]
	for j in int(p[5]):
		var a: float = turn + j * PI / p[5]
		var flip := j % 2
		var tall: float = p[2] * (1.0 - 0.06 * j)
		var spread: float = p[3] * (1.04 - 0.063 * j)
		for m in int(p[6]) + 1:
			var b := points.size()
			var v: float = float(m) / p[6]
			for side in 2:
				var u := 1 - side if flip else side
				var along: float = (u - FOOT[type]) * (-2.0 if flip else 2.0) * spread
				points.append(at + Vector3(cos(a) * along, tall * v, sin(a) * along))
				# The glTF import flips the browser's atlas V.
				uvs.append(Vector2((type % 3 + 0.008 + 0.984 * u) / 3.0, 1.0 - (1 - type / 3 + 0.008 + 0.984 * v) / 2.0))
				# The baker stores a tint above one as its share and one over
				# the multiplier in alpha.
				var k: Color = p[7]
				colors.append(Color(k.r, k.g, k.b, 1.0 / p[8]))
			if m > 0:
				indices.append_array([b - 2, b - 1, b, b - 1, b + 1, b])


func build(origin: Vector3, slope: float, order: Array) -> Array[PackedFloat32Array]:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in order:
		var p: Array = PLANTS[i]
		plant(points, uvs, colors, indices, origin + Vector3(p[0], slope * p[0], p[1]), p, 0.4 * i)
	return Flora.plants(points, uvs, colors, indices)


# The record nearest a plant, or an empty array.
func nearest(records: PackedFloat32Array, at: Vector3) -> PackedFloat32Array:
	for i in records.size() / Stand.STRIDE:
		var r := records.slice(i * Stand.STRIDE, (i + 1) * Stand.STRIDE)
		if Vector2(r[0] - at.x, r[2] - at.z).length() < 0.15:
			return r
	return PackedFloat32Array()


func _initialize():
	# Recipes: valid, and small enough to draw by the thousand.
	var kits := {"shrub": [Flora.SHRUB_KIT, 26], "grass": [Flora.GRASS_KIT, 14], "tuft": [Flora.TUFT_KIT, 6],
		"seedling": [Flora.SEEDLING_KIT, 6], "stalk": [Flora.STALK_KIT, 4]}
	for name in kits:
		var recipe: Dictionary = kits[name][0]
		check(Kit.faults(recipe).is_empty(), "%s: %s" % [name, Kit.faults(recipe)])
		var cards: int = Kit.build(recipe).get_meta("cards")
		check(cards > 0 and cards <= kits[name][1], "%s has %d cards, budget %d" % [name, cards, kits[name][1]])
	for profile in [Flora.STAND, Flora.STAND_ECONOMY]:
		check(profile.radius > profile.band and profile.radius <= 64.0, "ring %s" % profile)
	check(Flora.STAND_ECONOMY.radius < Flora.STAND.radius and Flora.COVER_ECONOMY.extent < Flora.COVER.extent
			and Flora.COVER_ECONOMY.reach < 1.0 and not Flora.COVER_ECONOMY.shadows, "economy is the smaller profile")

	# Plants from cards, at the origin and moved, reordered and on a slope.
	for place in [
		{"origin": Vector3.ZERO, "slope": 0.0, "order": [0, 1, 2, 3, 4, 5]},
		{"origin": Vector3(5000.0, 37.0, -2000.0), "slope": 0.3, "order": [5, 3, 0, 4, 2, 1]},
	]:
		var found := build(place.origin, place.slope, place.order)
		var o: Vector3 = place.origin
		check(found[0].size() == 2 * Stand.STRIDE, "two shrubs, found %d" % (found[0].size() / Stand.STRIDE))
		check(found[1].size() == 2 * Stand.STRIDE, "two grasses, found %d" % (found[1].size() / Stand.STRIDE))
		for i in PLANTS.size():
			var p: Array = PLANTS[i]
			var at := o + Vector3(p[0], place.slope * p[0], p[1])
			var kind: int = p[4]
			if kind != Flora.SHRUB and kind != Flora.GRASS:
				check(nearest(found[0], at).is_empty() and nearest(found[1], at).is_empty(), "a tree became a kit")
				continue
			var r := nearest(found[kind - Flora.SHRUB], at)
			check(not r.is_empty(), "plant %d is missing or on the wrong plate" % i)
			if r.is_empty():
				continue
			check(absf(r[1] - at.y) < 0.01 and absf(r[3] - p[2]) < 0.01, "plant %d foot %f height %f" % [i, r[1], r[3]])
			check(absf(r[4] - p[3] * 1.04) < 0.02, "plant %d radius %f" % [i, r[4]])
			var tint: Color = p[7]
			check(absf(r[6] - tint.r * p[8]) < 0.01 and absf(r[7] - tint.g * p[8]) < 0.01 and absf(r[8] - tint.b * p[8]) < 0.01,
					"plant %d tint %f %f %f" % [i, r[6], r[7], r[8]])
	check(Flora.plants(PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array())[0].is_empty(), "no cards, no plants")

	# What each baked mesh is to the cover mask.
	var flora := Flora.new()
	root.add_child(flora)
	flora.add_cards([])
	flora.add_mesh(BoxMesh.new(), Transform3D.IDENTITY, Landscape.GROUND, true)
	check(flora.counts().plants == 0 and flora.counts().mask_surfaces == 0 and not flora.settling(), "an adapter that was not set up does nothing")
	flora._landscape = Landscape
	flora.cover = Cover.new()
	flora.add_child(flora.cover)
	flora.cover.setup(Flora.COVER_ECONOMY)
	var box := BoxMesh.new()
	flora.add_mesh(box, Transform3D.IDENTITY, Landscape.GROUND, true)
	flora.add_mesh(box, Transform3D.IDENTITY, Landscape.GROUND, false)
	flora.add_mesh(box, Transform3D.IDENTITY, Landscape.STRUCTURE, false)
	flora.add_mesh(box, Transform3D.IDENTITY, Landscape.OBJECT, false)
	check(flora.cover.count() == 4, "terrain, paving, a building and an object reach the mask")
	flora.add_mesh(box, Transform3D.IDENTITY, Landscape.SKIP, false)
	flora.add_mesh(box, Transform3D.IDENTITY, Landscape.CROWNS, false)
	check(flora.cover.count() == 4 and flora.counts().mask_surfaces == 4, "glass, water and card plants do not")
	flora.queue_free()
	if failed:
		print("FLORA FAILED")
	else:
		print("FLORA OK")
	quit(1 if failed else 0)

extends SceneTree
# Malibu's adapter for the environment field without a GPU: what each baked
# material is to the field, and the crowns it reads off card vegetation.
# The cards are built the way src/chaparral.js lays them out, once at the
# origin and once moved, reordered and on a slope.
#   godot --headless --path <project> --script landscape.gd
const Landscape := preload("res://landscape.gd")
const FOOT := [0.504, 0.486, 0.529, 0.449, 0.491, 0.458]
var failed := false


func check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)


# One plant: `count` crossed cards of `rows` quads each, plate `type`.
func plant(points: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array,
		at: Vector3, height: float, width: float, type: int, count: int, rows: int, turn: float) -> void:
	for j in count:
		var a := turn + j * PI / count
		var flip := j % 2
		var tall := height * (1.0 - 0.06 * j)
		var spread := width * (1.04 - 0.063 * j)
		for m in rows + 1:
			var b := points.size()
			var v := float(m) / rows
			for side in 2:
				var u := 1 - side if flip else side
				var along: float = (u - FOOT[type]) * (-2.0 if flip else 2.0) * spread
				points.append(at + Vector3(cos(a) * along, tall * v, sin(a) * along))
				# The glTF import flips the browser's atlas V.
				uvs.append(Vector2((type % 3 + 0.008 + 0.984 * u) / 3.0, 1.0 - (1 - type / 3 + 0.008 + 0.984 * v) / 2.0))
			if m > 0:
				indices.append_array([b - 2, b - 1, b, b - 1, b + 1, b])


func build(origin: Vector3, slope: float, order: Array) -> PackedFloat32Array:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var plants := [
		# x, z, height, width, plate, cards, rows
		[0.0, 0.0, 1.4, 0.9, 4, 3, 1],
		[6.0, 2.0, 5.2, 2.6, 1, 3, 2],
		[-4.0, 3.0, 0.8, 0.5, 5, 2, 1],
		[9.0, -7.0, 7.0, 2.0, 3, 3, 2],
		[2.0, -5.0, 0.2, 0.2, 5, 2, 1],
	]
	for i in order:
		var p: Array = plants[i]
		plant(points, uvs, indices, origin + Vector3(p[0], slope * p[0], p[1]), p[2], p[3], p[4], p[5], p[6], 0.4 * i)
	return Landscape.crowns(points, uvs, indices)


func _initialize():
	var spec := {"kind": "solid", "unlit": false, "transparent": false}
	check(Landscape.role(spec, true) == Landscape.CROWNS, "card vegetation")
	for kind in ["terrain", "road", "stripe", "apron"]:
		check(Landscape.role({"kind": kind, "unlit": false, "transparent": false}, false) == Landscape.GROUND, kind)
	check(Landscape.role({"kind": "wall", "unlit": false, "transparent": false}, false) == Landscape.STRUCTURE, "wall")
	check(Landscape.role({"kind": "glass", "unlit": false, "transparent": false}, false) == Landscape.SKIP, "glass")
	check(Landscape.role(spec, false) == Landscape.OBJECT, "solid")
	check(Landscape.role({"kind": "coastalRock", "unlit": false, "transparent": false}, false) == Landscape.OBJECT, "rock")
	check(Landscape.role({"kind": "solid", "unlit": true, "transparent": false}, false) == Landscape.SKIP, "unlit decal")
	check(Landscape.role({"kind": "solid", "unlit": false, "transparent": true}, false) == Landscape.SKIP, "transparent")

	var home := build(Vector3.ZERO, 0.0, [0, 1, 2, 3, 4])
	# Four plants tall enough to matter, one crown each however many cards.
	check(home.size() == 4 * 5, "crown count %d" % (home.size() / 5))
	# Shrub fan: foliage from the ground, close to the card's width.
	check(absf(home[0]) < 0.1 and absf(home[2]) < 0.1 and absf(home[1]) < 0.01 and absf(home[3] - 1.4 * 0.95) < 0.01, "shrub crown %s" % [home.slice(0, 5)])
	check(home[4] > 0.6 and home[4] < 0.9, "shrub radius %f" % home[4])
	# Broad tree with two rows of quads: the crown starts above the bole.
	check(absf(home[6] - 5.2 * 0.36) < 0.01 and absf(home[8] - 5.2 * 0.95) < 0.01 and home[9] > 1.8, "tree crown %s" % [home.slice(5, 10)])
	# Cypress forks higher than the broad trees.
	check(absf(home[16] - 7.0 * 0.52) < 0.01, "cypress crown %s" % [home.slice(15, 20)])

	# The same plants elsewhere, on a slope and in another order.
	var origin := Vector3(5000.0, 37.0, -2000.0)
	var away := build(origin, 0.3, [3, 0, 4, 2, 1])
	check(away.size() == home.size(), "moved crown count")
	var order := [3, 0, 2, 1]
	for n in 4:
		var a: int = order[n] * 5
		var b: int = n * 5
		var lift: float = origin.y + 0.3 * (away[b] - origin.x)
		check(absf(away[b] - origin.x - home[a]) < 0.05 and absf(away[b + 2] - origin.z - home[a + 2]) < 0.05, "moved crown %d place" % n)
		check(absf(away[b + 1] - lift - home[a + 1]) < 0.08 and absf(away[b + 3] - lift - home[a + 3]) < 0.08, "moved crown %d height" % n)
		check(absf(away[b + 4] - home[a + 4]) < 0.01, "moved crown %d radius" % n)
	print("landscape ", "FAILED" if failed else "passed")
	quit(1 if failed else 0)

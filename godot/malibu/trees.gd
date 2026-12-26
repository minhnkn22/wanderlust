extends Node3D
# The trees of the highway, where a laser saw them and as high: godot/trees.mjs, regions/malibu_trees, docs/godot-trees.md. This says which picture of light and shade they stand in.
# Growing them round the eye is Atum World's (planting/thicket.gd). Absent records leave it empty.
const Thicket := preload("res://addons/anka_world/planting/thicket.gd")
const Growth := preload("res://addons/anka_world/planting/growth.gd")
const Heights := preload("res://addons/anka_world/landscape/heights.gd")
const Hedges := preload("res://addons/anka_world/planting/hedges.gd")
const DATA := "res://data/trees"
# Metres to which a tree is drawn leaf by leaf, with a tenth of that, and as a picture. Shade as far as the second.
const LOOK := {"near": 26.0, "mid": 100.0, "far": 900.0, "band": 7.0, "tile": 64.0, "breeze": 0.08, "shade": 60.0, "scene_fog": true}
const ECONOMY := {"near": 14.0, "mid": 60.0, "far": 600.0, "shade": 30.0}
# Below this share of its height the ground sees past a crown.
const CROWN := 0.35

var thicket: Thicket
var growth := Growth.new()
# The clipped ones along the pavement: how long, broad and high each is was measured with the houses. High ones are figs, low ones pittosporum, which is a guess.
const FIG := 2.0
var hedges: Hedges
var _lit := Vector3.INF


func setup(landscape, economy := false) -> bool:
	if not FileAccess.file_exists(DATA + "/trees.json"): return false
	var read := Heights.read(JSON.parse_string(FileAccess.get_file_as_string(DATA + "/ground.json")), DATA)
	if read.is_empty() or not growth.open(DATA + "/trees.json", read.heights): return false
	thicket = Thicket.new()
	add_child(thicket)
	if not thicket.open(DATA + "/plants", LOOK.merged(ECONOMY, true) if economy else LOOK): return false
	thicket.take(growth, "trees", growth.tall)
	if landscape: _shade(landscape)
	_clip(economy)
	return true


func _clip(economy: bool) -> void:
	var said = JSON.parse_string(FileAccess.get_file_as_string("res://data/fronts/houses.json"))
	if not said is Dictionary or not said.has("hedges"): return
	hedges = Hedges.new()
	add_child(hedges)
	if not hedges.open(DATA + "/hedges", {"near": 22.0, "shade": 40.0, "far": 600.0} if economy else {"far": 900.0}): return
	for one in said.hedges:
		var line := PackedVector3Array()
		for p in one.line: line.append(Vector3(p[0], 0.0, p[1]))
		var high := PackedFloat32Array(one.high)
		var tall := high.duplicate()
		tall.sort()
		hedges.plant("fig_hedge" if tall[tall.size() / 2] > FIG else "box_hedge", line, PackedFloat32Array(one.wide), high, Color(one.tone[0], one.tone[1], one.tone[2]))


# What stands in the sky of the ground below, a square of it at a time.
func _shade(landscape) -> void:
	var size := 128.0
	var all := growth.span()
	for i in range(floori(all.position.x / size), ceili(all.end.x / size)):
		for j in range(floori(all.position.y / size), ceili(all.end.y / size)):
			var rows := growth.trees(Rect2(Vector2(i, j) * size, Vector2.ONE * size))
			var crowns := PackedFloat32Array()
			for k in range(0, rows.size(), Thicket.ROW):
				var tall := rows[k + 5]
				var broad := rows[k + 6] if rows[k + 6] > 0.0 else _breadth(int(rows[k]), tall)
				crowns.append_array([rows[k + 1], rows[k + 2] + tall * CROWN, rows[k + 3], rows[k + 2] + tall, broad * 0.45])
			if crowns: landscape.field.add_canopy(crowns)


# Of a kind that is as broad as it is made.
func _breadth(kind: int, tall: float) -> float:
	var one: Dictionary = thicket.book.plants[growth.tall[kind]].variants[0]
	return 2.0 * one.reach * tall / one.height


# Each frame. A cut has to be whole at once.
func sync(eye: Vector3, rig, cut := false) -> void:
	if cut: thicket.fill(eye)
	else: thicket.follow(eye)
	if hedges: hedges.update(eye)
	var day: Vector3 = (rig.sky_light() + rig.sun_light() * 0.3).snappedf(0.002)
	if day != _lit:
		_lit = day
		thicket.light(day)
		if hedges: hedges.light(day)


func counts() -> Dictionary: return thicket.counts().merged({"surveyed": growth.count, "hedges": hedges.counts() if hedges else {}})

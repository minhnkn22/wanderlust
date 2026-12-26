extends SceneTree
# The surveyed trees: all of them open, each stands on the hill and beside what is built or drives, whoever walks into a trunk is stopped, and they grow round the eye.
const Game = preload("res://game.gd")
const Trees = preload("res://trees.gd")
const Row := Trees.Thicket.ROW
var road
var trees: Trees
var failed := false


func _initialize():
	run.call_deferred()


func check(good: bool, what: String):
	if good: return
	push_error(what)
	failed = true


func run():
	var g := Game.new()
	g.autosave = false
	g.save_base = "user://test-trees-" + str(OS.get_process_id())
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	road = g.road
	trees = Trees.new()
	root.add_child(trees)
	var field := Field.new()
	check(trees.setup({"field": field}), "the trees do not open")
	var said: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trees/trees.json"))
	var rows := trees.growth.trees(trees.growth.span())
	check(trees.growth.count == said.trees and rows.size() / Row == said.trees and said.trees > 12000, "%d of %d trees" % [rows.size() / Row, said.trees])
	check(field.crowns == said.trees, "%d crowns throw shade" % field.crowns)
	_stand(g, rows, said.kinds)
	_older(g, rows, said.kinds)
	# They grow where one looks, and only there.
	for s in [15400.0, 17000.0, 18400.0]:
		trees.thicket.fill(road.pose(s, 0).origin + Vector3.UP * 1.6)
		await process_frame
		check(trees.counts().surveyed == said.trees and trees.thicket.get_child_count() > 0, "nothing grows at %.0f" % s)
	if not failed: print("TREES OK, %d of them" % said.trees)
	quit(1 if failed else 0)


func _stand(g, rows: PackedFloat32Array, kinds: Array):
	var many := {}
	var trunks := 0
	for i in range(0, rows.size(), Row):
		var p := Vector3(rows[i + 1], 0, rows[i + 3])
		var kind: String = kinds[int(rows[i])]
		many[kind] = many.get(kind, 0) + 1
		check(rows[i + 5] > 3.0 and rows[i + 5] < 40.0 and rows[i + 2] > -4.0 and rows[i + 2] < 260.0, "a %s of %.1f m at %.1f m" % [kind, rows[i + 5], rows[i + 2]])
		var s: float = road.project(p)
		if s < road.data.start + 1.0 or s > road.data.end - 1.0: continue
		var u: float = (p * road.frame(s)).x
		if absf(u) > 60.0: continue
		check(absf(u) > road.kerb + 2.4, "a %s stands %.1f m from the middle of the road at %.0f" % [kind, u, s])
		if kind == "laurel_sumac": continue
		trunks += 1
		check(road.blocked(p, 0.244, s), "one walks through a %s at %.0f" % [kind, s])
	check(trunks > 500, "only %d trunks beside the road" % trunks)
	check(many.size() == 8 and many.fan_palm > 300 and many.date_palm > 150, "the kinds are %s" % many)
	# Along the pavement, but for the posts that belong there. A street lamp may stand at the back of it, if one gets past.
	var lamps := 0
	for s in range(int(road.data.start) + 5, int(road.data.end) - 5):
		for u in [road.kerb + 0.9, road.kerb + 2.0]:
			var p: Vector3 = road.pose(s, u).origin
			if u > road.kerb + 1.5 and road.walls.get(floori(p.x / 32), []).any(func(wall): return wall[1] < 0.2 and wall[2] < 0.2 and wall[0].origin.distance_to(p) < 0.6 and (wall[0].origin * road.frame(s)).x > road.kerb + 2.2):
				lamps += 1
				continue
			check(not road.blocked(p, 0.245, s, false, Vector3.INF, false), "the pavement is shut at %d, %.1f m from the middle" % [s, u])
	check(lamps < 60, "%d lamps in the way" % lamps)


# Somebody saved where a trunk stands now, between the browser's trees.
func _older(g, rows: PackedFloat32Array, kinds: Array):
	g.preset(4)
	g.flow.density = 0
	g.flow.place(g)
	check(g.save_trip(), "nothing saved")
	var file := FileAccess.open(g.save_base + ".manual", FileAccess.READ)
	var state: Dictionary = file.get_var(false)
	file.close()
	state.driving = false
	var tried := 0
	var reached := 0
	for i in range(0, rows.size(), Row):
		var p := Vector3(rows[i + 1], 0, rows[i + 3])
		var s: float = road.project(p)
		if s < road.data.start + 40.0 or s > road.data.end - 40.0 or absf((p * road.frame(s)).x) > 45.0 or kinds[int(rows[i])] == "laurel_sumac": continue
		tried += 1
		# Up the hill nobody ever walked: from there one is put beside the car. A step from the pavement or the sand counts, and there every tree.
		var x: float = (p * road.frame(s)).x
		var near: bool = x < road.kerb + 2.7 + 0.5 and (x > -road.kerb - 3.2 or is_finite(road.beach_y(s, x)))
		if near: reached += 1
		elif tried % 25: continue
		state.car = road.pose(s, g.route.mainLane, 1)
		state.station = s
		state.feet = p
		state.foot_s = s
		file = FileAccess.open(g.save_base + ".manual", FileAccess.WRITE)
		file.store_var(state)
		file.close()
		check(g.load_trip(), "not read at %.0f" % s)
		check(not g.driving and g.clear_foot(g.feet) and not road.blocked(g.feet, 0.244, g.foot_s), "in a trunk at %.0f" % s)
		check(Vector2(g.feet.x - p.x, g.feet.z - p.z).length() < (3.5 if near else 60.0), "%.0f m from the trunk at %.0f" % [Vector2(g.feet.x - p.x, g.feet.z - p.z).length(), s])
	DirAccess.remove_absolute(g.save_base + ".manual")
	check(tried > 200 and reached > 10, "only %d trunks to stand in, %d where people walk" % [tried, reached])
	print(reached, " trunks where people walk, of ", tried)


class Field:
	var crowns := 0
	func add_canopy(rows: PackedFloat32Array) -> void: crowns += rows.size() / 5

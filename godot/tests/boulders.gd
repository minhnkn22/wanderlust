extends SceneTree
# The coast's boulders: every stone that was measured lies on the drawn ground, off the road and off the pier, and the old reefs are gone.
var failed := false


func _initialize():
	run.call_deferred()


func check(good: bool, what: String):
	if good: return
	push_error(what)
	failed = true


func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.game.set_process(false)
	scene.sync_world(0.016, true)
	var boulders = scene.boulders
	var zones: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/boulders/stones.json")).stones
	var rows := []
	for zone in zones: rows.append_array(zones[zone])
	check(boulders.laid.size() == rows.size() and rows.size() > 700, "%d of %d laid" % [boulders.laid.size(), rows.size()])
	for spec in scene.scenery.world.specs.values(): check(spec.kind != "coastalRock", "a stretched reef is still there")
	var lowest := INF
	var highest := -INF
	for i in rows.size():
		var row: Array = rows[i]
		var at: Transform3D = boulders.laid[i][0]
		var top: float = boulders.solids[i].w
		lowest = minf(lowest, top)
		highest = maxf(highest, top)
		check(absf(at.origin.x - row[0]) < row[4] and absf(at.origin.z - row[1]) < row[4], "stone %d lies where it was measured" % i)
		check(top > boulders.SEA + 0.1, "stone %d shows above the sea, its top is at %.2f" % [i, top])
		var s: float = scene.game.road.project(at.origin)
		var from_road: float = -(at.origin * scene.game.road.frame(s)).x
		check(from_road > 9.0 + 0.5 * row[2], "stone %d is %.1f m from the middle of the road" % [i, from_road])
		check(not scene.game.road.on_deck(at.origin) or top < -0.6, "stone %d stands through the pier" % i)
	check(highest < 2.0, "nothing towers over the road, the highest is at %.2f" % highest)
	check(boulders.get_child_count() < 200, "%d heaps" % boulders.get_child_count())
	scene.boulders.weather(1.0)
	check(boulders.materials[0].get_shader_parameter("rain") == 1.0, "rain wets them")
	if not failed: print("BOULDERS OK, %d stones in %d heaps, tops from %.2f to %.2f m" % [rows.size(), boulders.get_child_count(), lowest, highest])
	quit(1 if failed else 0)

extends SceneTree
# The coast's boulders: every stone lies in the drawn ground where it was measured, off the road and off the pier. Only those are missing that
# the water would cover.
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
	var rows: Array = boulders.laid.map(func(stone): return stone[2])
	var spots := {}
	for row in rows: spots[Vector2(row[0], row[1])] = true
	var missing := 0
	for zone in zones:
		if zones[zone].is_empty(): continue
		var seen := 0
		boulders._soil = boulders.Soil.new(scene.scenery, area(zones[zone]))
		for row in zones[zone]:
			if spots.has(Vector2(row[0], row[1])):
				seen += 1
				continue
			missing += 1
			var bed: float = boulders.ground(row[0], row[1])
			check(bed > -50.0 and bed < boulders.SEA, "a stone of %s is missing on dry ground at %.2f" % [zone, bed])
			if zone != "point water": check(bed + row[4] < boulders.SEA + 0.35, "a stone of %s is missing that would show" % zone)
		print("%s: %d of %d" % [zone, seen, zones[zone].size()])
	check(rows.size() > 660 and spots.size() == rows.size() and missing < 65, "%d laid, %d missing" % [rows.size(), missing])
	boulders._soil = boulders.Soil.new(scene.scenery, area(rows))
	var lowest := INF
	var highest := -INF
	for i in rows.size():
		var row: Array = rows[i]
		var at: Transform3D = boulders.laid[i][0]
		var top: float = boulders.solids[i].w
		lowest = minf(lowest, top)
		highest = maxf(highest, top)
		check(absf(at.origin.x - row[0]) < row[4] and absf(at.origin.z - row[1]) < row[4], "stone %d lies where it was measured" % i)
		# Its whole lower side is looked at: some of it has to be in the ground, and nothing may show daylight between.
		var gap := INF
		for corner in boulders._kinds[boulders.laid[i][1]].hull:
			var here: Vector3 = at * corner
			gap = minf(gap, here.y - boulders.ground(here.x, here.z))
		check(gap < -0.02, "stone %d hangs %.2f m over the ground" % [i, gap])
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


func area(rows: Array) -> Rect2:
	var all := Rect2(rows[0][0], rows[0][1], 0, 0)
	for row in rows: all = all.expand(Vector2(row[0], row[1]))
	return all.grow(5.0)

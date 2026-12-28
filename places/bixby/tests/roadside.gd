extends SceneTree
## The road's edge comes and goes with its stretches, and its rails stop a car:
##   GODOT --headless --path GAME --script ../tests/roadside.gd
## On the story's own road, held to two stretches as in a browser: every stretch that has a roadside.json has one roadside, never two; a stretch that was let go
## takes its roadside along and gets it again when it is brought back; a jump lays it at the new place; when the road goes, nothing of it is left.
## Then the car is driven at a rail from the road and stays on the road's side of it.

# On the lanes north of Bixby Creek Bridge, in the stretch's own metres.
const START := Vector3(-115.4, 70.0, -635.7)
var ok := true
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good: return
	ok = false
	push_error("ROADSIDE TEST FAIL: " + what)


func _initialize() -> void:
	run.call_deferred()


func _sides(under: Node, out := []) -> Array:
	for child in under.get_children():
		if child.name == "Roadside": out.append(child)
		else: _sides(child, out)
	return out


# One roadside for each stretch that has a sheet, none for the others, and each hangs on a stretch that the road still has.
func _each_once(scene, when: String) -> void:
	var road = scene.road
	check(road.stretches.size() <= 2, "%s: %d stretches at once" % [when, road.stretches.size()])
	for id: String in road.stretches:
		var stretch: Node3D = road.stretches[id]
		if not stretch.visible: continue
		var has := FileAccess.file_exists(stretch.folder.path_join("roadside.json"))
		var many := stretch.get_children().filter(func(n): return n.name.begins_with("Roadside") or n.name.contains("Roadside")).size()
		check(many == int(has), "%s: %s has %d roadsides, its sheet %s" % [when, id, many, "is there" if has else "is not"])
	var alive := _sides(road).filter(func(n): return not n.is_queued_for_deletion() and not n.get_parent().is_queued_for_deletion())
	check(alive.all(func(n): return n.get_parent() in road.stretches.values()), "%s: a roadside hangs on a stretch that is gone" % when)


func run() -> void:
	var save_dir := OS.get_cache_dir().path_join("wanderlust-roadside-test-%d" % OS.get_process_id())
	var scene: Node3D = load("res://story.tscn").instantiate()
	scene.saves = save_dir.path_join("story")
	root.add_child(scene)
	await process_frame
	var spec: Dictionary = scene.journey.scene_spec("big_sur")
	var staged: Dictionary = await scene._stage_road_candidate(spec, "bixby", START)
	check(staged.get("ok", false), "the road opens on bixby: %s" % [staged.get("reason", "")])
	if not staged.get("ok", false):
		quit(1)
		return
	# As in a browser: never more than two stretches.
	staged.road.max_stretches = 2
	scene._commit_road_candidate("big_sur", spec, staged)
	await process_frame
	var road = scene.road
	# Plants move with the world by whole squares only: every square, the browser's too, must fit between the middles of any two stretches.
	var says: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/place.json")).look
	for how in ["near", "far", "close"]:
		for some in [says.get("plants", {}), says.get("plants_web", {})]:
			var tile := float(some.get(how, {}).get("tile", 0.0))
			if tile <= 0.0: continue
			var odd := []
			for row in road.list:
				var by := Vector2(row.at[0] - road.list[0].at[0], row.at[1] - road.list[0].at[1])
				if not (is_zero_approx(fposmod(by.x + 0.5, tile) - 0.5) and is_zero_approx(fposmod(by.y + 0.5, tile) - 0.5)): odd.append(row.id)
			check(odd.is_empty(), "squares of %d m for %s plants fit between all stretches: not %s" % [tile, how, odd])
	check(road.here.id == "bixby" and scene.town == road.here.town, "one stands on bixby: %s" % road.here.id)
	var bixby: Node3D = road.stretches["bixby"]
	var side: Node3D = bixby.get_node_or_null("Roadside")
	check(side != null and side.laid.rail > 500.0 and side.laid.verge > 5000.0 and side.laid.posts > 100, "bixby has its roadside: %s" % [side.laid if side else "none"])
	check(side != null and side.laid.stones == 0, "no stones at the banks")
	var laid: Dictionary = side.laid.duplicate() if side else {}
	_each_once(scene, "at the start")

	# The rails are walls of the stretch's ground, and stop the car.
	var sheet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(bixby.folder.path_join("roadside.json")))
	var driver = scene.ride.driver
	var blows := []
	driver.bumped.connect(func(speed, _n): blows.append(speed))
	var met := 0
	var tried := 0
	for rail: Dictionary in sheet.rails:
		if met == 5: break
		var n: int = rail.points.size() / 3
		if n < 12: continue
		var i := n / 2
		var a := Vector3(rail.points[i * 3], rail.points[i * 3 + 1], rail.points[i * 3 + 2])
		var b := Vector3(rail.points[i * 3 + 3], rail.points[i * 3 + 4], rail.points[i * 3 + 5])
		var way := (b - a) * Vector3(1, 0, 1)
		way = way.normalized()
		# The road is to the left of the way the points run.
		var to_road := Vector3(way.z, 0.0, -way.x)
		var mid := (a + b) * 0.5
		var from := mid + to_road * 6.0
		from.y = bixby.town.footing.base(from.x, from.z)
		var heading := -to_road
		driver.place(from, atan2(-heading.x, -heading.z))
		if not bixby.town.footing.body_clear(driver.pose, driver._half): continue
		tried += 1
		driver.drive.speed = 12.0
		blows.clear()
		var beyond := -INF
		for k in 90:
			driver.step(1 / 60.0, 1.0)
			beyond = maxf(beyond, (driver.pose.origin - mid).dot(heading))
		if blows.size() and beyond < 1.0: met += 1
		else: check(false, "the car went through the rail at %s: %.1f m beyond it, %d blows" % [mid.round(), beyond, blows.size()])
	check(met >= 3 and met == tried, "driven at %d rails, stopped by %d" % [tried, met])
	print("rails: driven at %d, stopped by %d" % [tried, met])

	# A jump to another stretch: with two at most the first one goes, and its roadside with it.
	var others: Array = road.list.map(func(row): return row.id).filter(func(id): return id != "bixby" and FileAccess.file_exists(str(spec.stretches).path_join(id).path_join("town/town.json")))
	check(others.size() >= 2, "two more stretches to drive to: %s" % [others])
	if others.size() >= 2:
		# The neighbour first, then one beyond it, so that bixby is let go.
		for id: String in [others[0], others[1]]:
			var on: Array = road.row(id).on[0]
			check(road.start(id, Vector3(on[0] * 0.8, 0.0, on[1] * 0.8), 1200.0) and road.here.id == id, "a jump to %s" % id)
			scene._on_road_moved(Vector3.ZERO)
			for i in 30: await process_frame
			_each_once(scene, "after the jump to " + id)
			var here: Node3D = road.stretches[id]
			check(here.has_node("Roadside") == FileAccess.file_exists(here.folder.path_join("roadside.json")), "%s has its roadside after the jump" % id)
		check(not road.stretches.has("bixby"), "bixby was let go: %s" % [road.stretches.keys()])
		for i in 3: await process_frame
		check(not is_instance_valid(side), "bixby's roadside outlived bixby")
		# And back: the stretch is new, and so is its roadside, the same as before.
		check(road.start("bixby", staged.at, 1200.0) and road.here.id == "bixby", "back to bixby")
		scene._on_road_moved(Vector3.ZERO)
		for i in 30: await process_frame
		_each_once(scene, "back on bixby")
		var again: Node3D = road.stretches["bixby"].get_node_or_null("Roadside")
		check(again != null and again.laid == laid, "bixby's roadside is laid again as it was: %s" % [again.laid if again else "none"])

	# The road goes: nothing of its edge stays.
	scene.set_process(false)
	scene.set_physics_process(false)
	var gone = scene._detach_road()
	scene._free_road(gone)
	for i in 5: await process_frame
	check(_sides(root).filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion()).is_empty(), "a roadside is left after the road went")
	scene.free()
	if DirAccess.dir_exists_absolute(save_dir):
		for f in DirAccess.get_files_at(save_dir): DirAccess.remove_absolute(save_dir.path_join(f))
		DirAccess.remove_absolute(save_dir)
	if ok: print("ROADSIDE OK, %d checks" % checks)
	quit(0 if ok else 1)

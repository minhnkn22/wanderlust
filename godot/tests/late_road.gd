extends SceneTree
# In a browser the road comes while one plays. What has not come must hold the world still behind the curtain: at the start, after a jump, and on the way.
var failed := false


func check(ok: bool, what: String) -> void:
	if ok: return
	failed = true
	push_error(what)


func _initialize():
	run.call_deferred()


func run():
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	var g = main.game
	var scenery = main.scenery
	g.autosave = false
	g.preset(3)
	for i in 60: await process_frame
	check(not g.waiting and main.opening == 0.0, "A place that has everything waits")
	# On the way: the piece underfoot goes, with the car at speed.
	await _lose(main, g, g.camera.global_position, "on the way")
	# After a jump to where nothing has come.
	var far: Vector3 = g.road.pose(g.route.destinations.pier.s, 0.0).origin
	var taken := _take(scenery, far)
	check(not taken.is_empty(), "Nothing stands at the pier")
	# With the next save due at once: neither the first frame there nor closing the game may write it down.
	g.save_base = "user://late-road-test"
	DirAccess.remove_absolute(g.save_base + ".auto")
	g.autosave = true
	g.preset(4)
	g.save_timer = 11.9999
	var stood: Vector3 = g.car.position
	await process_frame
	await process_frame
	g._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(g.save_timer == 11.9999 and g.car.position == stood, "A frame is played where nothing has come")
	check(not g.save_trip() and not FileAccess.file_exists(g.save_base + ".auto"), "A trip is saved behind the curtain")
	check(g.waiting and main.opening == 1.0 and main.veil.color.a == 1.0, "A jump shows an empty place")
	_give(scenery, taken)
	await _opened(main)
	check(not g.waiting and main.opening == 0.0, "The curtain stays shut after the jump")
	g.save_timer = 12.0
	await process_frame
	await process_frame
	check(FileAccess.file_exists(g.save_base + ".auto"), "Nothing is saved once the road is there")
	g.autosave = false
	DirAccess.remove_absolute(g.save_base + ".auto")
	# What came along the way goes again once it is far behind, four pieces at a time, and comes back when one does.
	scenery._ask_again = 0
	scenery._brought.clear()
	var ids: Array = scenery.tiles.keys().filter(func(id): return scenery.all_sections.has(id)).slice(0, 6)
	for id in ids: scenery._brought[id] = true
	var away := Vector2(1e5, 1e5)
	scenery._let_go(away)
	check(scenery._brought.size() == 2 and ids.filter(func(id): return scenery.all_sections.has(id)).size() == 2, "Far pieces stay, or go all at once")
	scenery._let_go(away)
	check(scenery._brought.is_empty() and scenery.all_sections.size() == scenery.tiles.size() - 6, "What an app has goes as well")
	var here: Vector3 = g.camera.global_position
	var due: Array = ids.filter(func(id): return scenery._away(id, Vector2(here.x, here.z)) < scenery.ASK_WITHIN)
	for i in 120: await process_frame
	check(due.all(func(id): return scenery.all_sections.has(id)), "A piece does not come back")
	print("Late road ", "failed" if failed else "passed")
	quit(1 if failed else 0)


func _opened(main) -> void:
	var since := Time.get_ticks_msec()
	while (main.game.waiting or main.opening > 0.0) and Time.get_ticks_msec() - since < 10000: await process_frame


# Takes away what stands within 150 m, and stops the scenery from asking for it again.
func _take(scenery, at: Vector3) -> Array:
	scenery._ask_again = 1 << 50
	var ids: Array = scenery.tiles.keys().filter(func(id): return scenery._away(id, Vector2(at.x, at.z)) < 150.0)
	for id in ids:
		scenery.loaded.erase(id)
		scenery.all_sections[id].free()
		scenery.all_sections.erase(id)
	return ids


func _give(scenery, ids: Array) -> void:
	for id in ids: check(scenery._arrived(FileAccess.get_file_as_bytes("res://data/%s.glb.bin" % id), id), "A whole file is refused")


func _lose(main, g, at: Vector3, where: String) -> void:
	var ids := _take(main.scenery, at)
	check(not ids.is_empty(), "Nothing stands " + where)
	g.speed = 15.0
	await process_frame
	await process_frame
	var before := [g.car.position, g.hour, g.save_timer, g.speed]
	var key := InputEventKey.new()
	key.keycode = KEY_F
	key.physical_keycode = KEY_F
	key.pressed = true
	for i in 30:
		Input.parse_input_event(key)
		await process_frame
	check(g.waiting and main.veil.color.a == 1.0, "The curtain is open " + where)
	check(before == [g.car.position, g.hour, g.save_timer, g.speed] and g.driving, "The world goes on behind the curtain " + where)
	for bad in [PackedByteArray(), "<html>Sorry, no such road</html>".to_utf8_buffer(), FileAccess.get_file_as_bytes("res://data/%s.glb.bin" % ids[0]).slice(0, 5000)]:
		check(not main.scenery._arrived(bad, ids[0]), "Half a file is taken for a whole one")
	check(main.scenery._come.is_empty(), "What was refused is kept")
	_give(main.scenery, ids)
	await _opened(main)
	check(not g.waiting and main.opening == 0.0 and g.car.position != before[0], "Nothing moves again " + where)

extends Node
# In the browser: the views of VIEWS, "s,off,up,s,off,up;..." after --, each held until the page has taken its picture
func _ready():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.has("--tour"):
		if args[args.find("--tour") + 1] == "evening": await evening()
		else: await tour()
		return
	if not args.has("--views"):
		# What the game waits for, every other second.
		while true:
			await get_tree().create_timer(2.0).timeout
			var place = get_tree().current_scene
			if place == null or not "scenery" in place or place.scenery == null: continue
			var on: Vector3 = place.game.camera.global_position
			print("FILLS %d x %d" % [get_window().size.x, get_window().size.y])
			print("STATE curtain %.2f, at %.0f m with %.0f mph, paused %s, %d of %d sections, %d on their way, to come within 1100 m: %s" % [place.opening, place.game.distance if "distance" in place.game else on.z, place.game.speed * 2.237 if "speed" in place.game else -1.0, place.game.paused, place.scenery.all_sections.size(), place.scenery.tiles.size(), place.scenery.later.waiting(),
				place.scenery.tiles.keys().filter(func(id): return not place.scenery.all_sections.has(id) and place.scenery._away(id, Vector2(on.x, on.z)) < 1100).map(func(id): return "%s %d" % [id, place.scenery._away(id, Vector2(on.x, on.z))])])
	var words: PackedStringArray = args[args.find("--views") + 1].split(";")
	await get_tree().process_frame
	var scene = get_tree().current_scene
	for i in 3: await get_tree().process_frame
	scene.set_process(false)
	scene.opening = 0.0
	scene.veil.color.a = 0.0
	var g = scene.game
	g.set_process(false)
	g.preset(2)
	g.hour = float(args[args.find("--hour") + 1]) if args.has("--hour") else 14.0
	g.flow.density = 1
	g.flow.place(g)
	g.hud.visible = false
	for k in words.size():
		var L := Array(words[k].split_floats(","))
		var eye: Vector3 = g.road.pose(L[0], L[1], 1).origin + Vector3.UP * L[2]
		var ahead: Vector3 = g.road.pose(L[3], L[4], 1).origin + Vector3.UP * L[5]
		g.camera.fov = 58
		g.camera.global_position = eye
		g.camera.look_at(ahead)
		scene.sync_world(0.016, true)
		# What stands there has to come first, and what one sees behind it.
		var since := Time.get_ticks_msec()
		while not scene.scenery.ready_near(eye, 700.0):
			if Time.get_ticks_msec() - since > 30000:
				push_error("The road at view %d has not come" % k)
				break
			await get_tree().process_frame
			scene.sync_world(0.016, false)
		for i in 16:
			await get_tree().process_frame
			scene.sync_world(0.016, false)
		print("VIEW %02d-%d" % [k, L[0]])
		await get_tree().create_timer(2.5).timeout
	print("VIEWS OK")


# Every place that can be loaded, in the car and on foot, by day, at dusk, at night and in the rain: what has not been drawn here is made while somebody plays.
func tour():
	var scene = get_tree().current_scene
	while scene.opening > 0.0: await get_tree().process_frame
	var g = scene.game
	# Those on the beach come later than the road.
	for i in 1800:
		if scene.beachgoers: break
		await get_tree().process_frame
	# The mirrors draw everything in a way of their own, and here all of them every frame.
	scene.mirrors.every = 1
	for preset in [1, 3, 4, 5, 6, 2]:
		for sky in [[9.0, 0.0], [18.6, 0.0], [22.0, 0.0], [13.0, 1.0], [22.0, 1.0]]:
			g.preset(preset)
			g.flow.density = 2
			g.flow.place(g)
			if not await arrived(g): return
			for view in 3:
				g.view = view
				g.yaw = view * 1.6
				# These two are set last: a preset has its own.
				g.hour = sky[0]
				g.rain = sky[1]
				for i in 5: await get_tree().process_frame
	for k in 24:
		g.preset(3)
		g.station = lerpf(g.route.destinations.shop.s, g.route.destinations.pier.s, k / 23.0)
		g.car.transform = g.road.pose(g.station, g.route.mainLane)
		g.hour = [9.0, 18.6, 22.0][k % 3]
		g.rain = float(k % 2)
		if not await arrived(g): return
		for view in [0, 1]:
			g.view = view
			for i in 40:
				await get_tree().process_frame
				# The glass that the eye does not see is not drawn.
				if view == 1: g.yaw = lerpf(-1.4, 1.4, i / 39.0)
		print("TOUR at %.0f m, %d MB" % [g.station, OS.get_static_memory_usage() / 1000000])
	print("TOUR OK")


# A morning's drive and then all that such a drive has not shown, as somebody meets it who plays on: a page that has let go of what it did not need stands still here.
func evening():
	var scene = get_tree().current_scene
	while scene.opening > 0.0: await get_tree().process_frame
	var g = scene.game
	g.assist = true
	await held("morning", 45.0)
	for row in [["dusk", 18.6, 0.0], ["night", 22.0, 0.0], ["rain by night", 22.0, 1.0], ["rain by day", 13.0, 1.0]]:
		g.hour = row[1]
		g.rain = row[2]
		await held(row[0], 5.0)
	g.view = 1
	await held("from behind", 4.0)
	g.preset(2)
	if not await arrived(g): return
	await held("on foot at the cafe", 5.0)
	print("TOUR OK")


func held(what: String, seconds: float):
	var since := Time.get_ticks_msec()
	var before := since
	var longest := 0
	var late := 0
	while before - since < seconds * 1000.0:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		longest = maxi(longest, now - before)
		if now - before > 100: late += now - before
		before = now
	print("STOOD %s: longest %d ms, %d ms in frames over 100" % [what, longest, late])


# A place that has not come yet has shown nothing. Without it there is no TOUR OK, and so no list.
func arrived(g) -> bool:
	await get_tree().process_frame
	await get_tree().process_frame
	var since := Time.get_ticks_msec()
	while g.waiting:
		if Time.get_ticks_msec() - since > 60000:
			push_error("The road at %.0f m has not come" % g.station)
			return false
		await get_tree().process_frame
	return true

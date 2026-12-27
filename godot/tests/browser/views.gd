extends Node
# In the browser: the views of VIEWS, "s,off,up,s,off,up;..." after --, each held until the page has taken its picture
func _ready():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if not args.has("--views"):
		# What the game waits for, every other second.
		while true:
			await get_tree().create_timer(2.0).timeout
			var place = get_tree().current_scene
			if place == null or not "scenery" in place or place.scenery == null: continue
			var on: Vector3 = place.game.camera.global_position
			print("STATE curtain %.2f, paused %s, %d of %d sections, %d on their way, to come within 1100 m: %s" % [place.opening, place.game.paused, place.scenery.all_sections.size(), place.scenery.tiles.size(), place.scenery.later.waiting(),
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
		for i in 8:
			await get_tree().process_frame
			scene.sync_world(0.016, false)
		print("VIEW %02d-%d" % [k, L[0]])
		await get_tree().create_timer(2.5).timeout
	print("VIEWS OK")

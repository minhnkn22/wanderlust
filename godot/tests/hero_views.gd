extends SceneTree
# Rendered portraits of the barista and both players, at face distance and at
# the distances they are seen from in play. Usage, from a built project:
#   godot --path PROJECT --script hero_views.gd -- --capture-trial OUT [ids]
# A list such as "barista,pf-back" draws only those.
const VIEWS := [
	{"id": "barista", "who": "Moonbucks", "hour": 14.0, "from": [0.25, 1.66, 1.15], "at": 1.62, "fov": 26.0},
	{"id": "barista-counter", "who": "Moonbucks", "hour": 14.0, "from": [-0.35, 1.62, 1.9], "at": 1.35, "fov": 40.0},
	{"id": "barista-night", "who": "Moonbucks", "hour": 21.5, "from": [0.35, 1.62, 1.25], "at": 1.5, "fov": 32.0},
	{"id": "barista-serve", "who": "Moonbucks", "hour": 14.0, "serve": 0.55, "from": [-0.9, 1.55, 1.5], "at": 1.15, "fov": 42.0},
	{"id": "terrace-staff", "who": "Rae", "hour": 10.5, "from": [0.6, 1.6, 1.9], "at": 1.15, "fov": 44.0},
	{"id": "terrace-back", "who": "Rae", "hour": 10.5, "from": [0.9, 1.6, -1.6], "at": 1.15, "fov": 44.0},
	{"id": "pf", "avatar": "pf", "hour": 14.0, "from": [0.4, 1.62, 1.15], "at": 1.58, "fov": 26.0},
	{"id": "pf-side", "avatar": "pf", "hour": 17.4, "from": [-1.15, 1.62, 0.4], "at": 1.58, "fov": 26.0},
	{"id": "pf-back", "avatar": "pf", "hour": 14.0, "from": [0.5, 2.0, -3.0], "at": 1.05, "fov": 45.0},
	{"id": "pm", "avatar": "pm", "hour": 14.0, "from": [0.4, 1.74, 1.15], "at": 1.72, "fov": 26.0},
	{"id": "pm-side", "avatar": "pm", "hour": 17.4, "from": [-1.15, 1.74, 0.4], "at": 1.72, "fov": 26.0},
	{"id": "pm-back", "avatar": "pm", "hour": 14.0, "from": [0.5, 2.0, -3.0], "at": 1.1, "fov": 45.0},
	{"id": "local", "who": "Kim", "hour": 14.0, "from": [0.3, 1.6, 1.1], "at": 1.55, "fov": 28.0},
	{"id": "local-man", "who": "Paz", "hour": 14.0, "from": [0.3, 1.65, 1.1], "at": 1.6, "fov": 28.0},
]


func _initialize():
	run.call_deferred()


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		push_error("Name an existing output folder")
		quit(1)
		return
	var only := args[2].split(",") if args.size() > 2 and not args[2].begins_with("-") else PackedStringArray()
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	if args.has("--shadow"):
		RenderingServer.directional_soft_shadow_filter_set_quality(int(args[args.find("--shadow") + 1]))
	var game = scene.game
	var people = scene.people
	for view in VIEWS:
		if not only.is_empty() and not only.has(view.id): continue
		game.preset(2 if view.get("who") == "Moonbucks" else 4)
		game.hour = view.hour
		var node: Node3D
		if view.has("avatar"):
			# On the open deck of the pier, with the sun in front.
			people.select_avatar(view.avatar)
			var deck: Node3D = people.crew[0].root.get_parent()
			game.feet = deck.to_global(Vector3(0.0, 0.019, 60.0))
			game.facing = deck.global_rotation.y + PI
			node = people.player.root
		else:
			node = people.crew.filter(func(actor): return actor.spec.name == view.who)[0].root
			game.feet = node.global_position + node.global_basis.z.normalized() * 1.6
		people.elapsed = 3.0
		game.order = "paid" if view.has("serve") else ""
		game.serve_time = game.counter.serve * (1.0 - view.serve) if view.has("serve") else 0.0
		# A person is placed on the first pass, so frame them on the next.
		for i in 45:
			var ahead := node.global_basis.z.normalized()
			var right := node.global_basis.x.normalized()
			var eye: Array = view.from
			game.camera.global_position = node.global_position + ahead * eye[2] + right * eye[0] + Vector3.UP * eye[1]
			game.camera.look_at(node.global_position + Vector3.UP * view.at)
			game.camera.fov = view.fov
			scene.sync_world(0.0 if i else 1.0 / 60.0, i < 2)
			if view.has("avatar"):
				node.visible = true
				for part in people.player.head: part.visible = true
			else:
				people.player.root.visible = false
			await RenderingServer.frame_post_draw
		for i in 4: await RenderingServer.frame_post_draw
		var path := args[1].path_join(view.id + ".png")
		assert(root.get_texture().get_image().save_png(path) == OK)
		print("HERO VIEW ", view.id, " ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	scene.queue_free()
	await process_frame
	await process_frame
	quit()

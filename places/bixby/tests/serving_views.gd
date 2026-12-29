extends SceneTree
## On an isolated test save with real characters and furniture. Run Godot
## --disable-render-loop --path game --script ../tests/serving_views.gd -- OUTPUT [pm] [motion] [small]
## The shot times follow the simulation, at ten pictures per second with "motion".
const DT := 1.0 / 60.0
const VENUE := "sm/bubueys"
var game
var folder: String
var motion := false


func _initialize() -> void: run.call_deferred()


func _on(seconds: float) -> void:
	for i in roundi(seconds / DT):
		game._process(DT)


func _picture(label: String) -> void:
	# Let transforms, skins, HUD visibility and the active camera reach the server.
	for i in 2: await process_frame
	var rid := RenderingServer
	rid.force_draw(false)
	var image := root.get_texture().get_image()
	assert(image and not image.is_empty())
	var path := folder.path_join("%s_%s.jpg" % [game.who, label])
	assert(image.save_jpg(path, 0.94) == OK)
	print("%s %d draws, %d triangles, %.1f MB textures, %.1f MB buffers" % [label,
		rid.get_rendering_info(rid.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		rid.get_rendering_info(rid.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		rid.get_rendering_info(rid.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
		rid.get_rendering_info(rid.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0])


func _reach(action: String, label: String, frames: int, rail: Transform3D) -> void:
	game.act(action)
	for n in frames:
		_on(0.1)
		if motion or n == 14 or n == frames - 1 and label != "meal":
			game.camera.global_transform = rail
			await _picture("%s_%02d" % [label, n + 1])


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(2)
		return
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	motion = "motion" in args
	root.size = Vector2i(640, 360) if "small" in args else Vector2i(960, 540)
	if "small" in args: root.msaa_3d = Viewport.MSAA_DISABLED
	game = load("res://story.tscn").instantiate()
	game.saves = OS.get_cache_dir().path_join("views_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	root.add_child(game)
	game.set_process(false)
	game.journey.skip_opening()
	if "pm" in args: game._be("pm")
	game.hud.visible = false
	game._place_in_town(VENUE, Vector3.INF)
	var place = game.shells[VENUE].root
	game.walker.place(game.venue_anchor(VENUE, "order"))
	game.act("order")
	game.walker.place(place.at(Vector3(3.12, 0.0, 1.48)))
	_on(0.15)
	game.act("use")
	_on(0.8)
	assert(not game.hands.chair.is_empty())
	var bench: Transform3D = game.hands.chair.seat
	game.hud.visible = true
	await _picture("patio")
	game.hud.visible = false
	var eye := bench * Vector3(1.05, 0.76, -0.68)
	var face := bench * Vector3(0, 0.53, -0.15)
	var frame := Transform3D(Basis(), eye).looking_at(face)
	await _reach("eat", "meal", 30, frame)
	await _reach("sip", "coffee", 30, frame)
	game.act("use")
	game.ride.enter()
	game.ride.view = "seat"
	game.yaw = deg_to_rad(61.0)
	game.pitch = deg_to_rad(-24.0)
	_on(1.0)
	var inside: Transform3D = game.camera.global_transform
	game.act("arm")
	for n in 34:
		_on(0.1)
		if motion or n == 33:
			game.ride.view = "seat"
			game._show_you(0.0)
			game.camera.global_transform = inside
			await _picture("wheel_%02d" % [n+1])
			game.ride.view = "chase"
			game._show_you(0.0)
			var car: Transform3D = game.ride.car.global_transform
			game.camera.look_at_from_position(car * Vector3(-1.65, 1.46, -0.74), car * Vector3(-0.5, 1.06, -0.13))
			game.ride.show_at(0.0, game.camera, {"daylight": game.rig.day, "page": game.dash.page()})
			await _picture("sill_%02d" % [n+1])
			game.ride.view = "seat"
	game.yaw = -0.31
	game.pitch = -0.27
	_on(0.1)
	var sip_eye: Transform3D = game.camera.global_transform
	await _reach("sip", "holder", 46, sip_eye)
	game.free()
	for i in 2: await process_frame
	quit()

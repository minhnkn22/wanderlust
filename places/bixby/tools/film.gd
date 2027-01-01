extends SceneTree
## Films the opening out of the game itself: the real places, the real car, one shot after the other from film_shots.json.
##   godot --fixed-fps 30 --path game --script ../tools/film.gd -- OUT [--only id,id] [--stills]      # needs a graphics card. Use --rendering-method gl_compatibility and a copy
## of the game that addons/anka_world/display/simple_files.gd has gone over, as the page does, or the colours are not the page's.
## Writes OUT/<shot>/0000.jpg and so on, or with --stills three pictures of each shot. tools/film.py makes the film of them.
##
## `drive` names one of the drives in journey.json, or `scene` with `at` [stretch, x, z]. `rig`: "car" moves with the car (x right, y up, z back from it),
## "world" the same but level and turned with the road where the shot begins, "fixed" stands in the world, "seat" looks out from the driver's seat, "house" before the door of its `venue`, "venue" in the frame of it, x east and z south.

var game
var out := ""
var stills := false


func _initialize() -> void: run.call_deferred()


func v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])


func wait(seconds: float) -> void:
	for i in int(seconds * 30.0): await process_frame


func run() -> void:
	# The film lies in a public repository: nobody of CAST.md may be in it.
	if OS.get_environment("WANDERLUST_CAST") != "":
		printerr("Without WANDERLUST_CAST, please")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	out = args[0]
	stills = "--stills" in args
	var only: PackedStringArray = args[args.find("--only") + 1].split(",") if "--only" in args else PackedStringArray()
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../tools/film_shots.json" if FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../tools/film_shots.json")) else "../film_shots.json")))
	root.size = Vector2i(plan.size[0], plan.size[1])
	game = load("res://story.tscn").instantiate()
	game.saves = OS.get_cache_dir().path_join("film-%d" % OS.get_process_id())
	game.filming = true
	root.add_child(game)
	for i in 5: await process_frame
	game.hud.curtain.seconds = 0.02
	game.journey.skip_opening()
	game.hud.visible = false
	for cp: Dictionary in game.journey.checkpoints: game.journey.preview_stamps[str(cp.id)] = true
	for shot: Dictionary in plan.shots:
		if only.is_empty() or shot.id in only: await film(shot)
	print("FILM OK")
	quit()


func film(shot: Dictionary) -> void:
	var drive: Dictionary = game.journey.data.drives.get(shot.get("drive", ""), {})
	var scene: String = shot.get("scene", drive.get("scene", ""))
	var spec: Dictionary = game.journey.scene_spec(scene)
	var sid: String = str(drive.get("stretch", spec.get("start_stretch", "")))
	var at: Vector3 = v(drive.at) if drive.has("at") else game._vec3(spec.get("start_at", []))
	for cp: Dictionary in game.journey.checkpoints:
		if cp.id == drive.get("from", "-"): at = v(cp.at)
	if shot.has("at"):
		sid = shot.at[0]
		at = Vector3(shot.at[1], 0, shot.at[2])
	game._viewer = Transform3D()
	if not game.ride.seated: game.ride.enter()
	game.ride.view = "chase"
	game.journey.hour = float(shot.hour)
	var venue: String = shot.get("venue", "")
	if venue:
		if game._mounted_scene != "sm": await travel("sm", "", Vector3.INF, venue)
		else: await jump(venue, Vector3.INF)
	elif scene == game._mounted_scene and game.road == null: await jump("", at)
	else: await travel(scene, sid, at, "")
	game.journey.hour = float(shot.hour)
	game._sync_clock_light(true)
	game.journey.battery = 90.0
	if not shot.rig in ["house", "venue", "fixed"]:
		game._drive_on()
		if not game.ride.driver.driving_itself():
			var to: Vector3 = game._road_target() if game.road else game.route.goal(scene, "", 1)
			game.ride.go(to)
	if shot.get("arm", false):
		game.hands.window.press()
		game.pilot.arm = true
	await wait(float(shot.get("wait", 4.0)))
	game.journey.hour = float(shot.hour)
	game._sync_clock_light(true)
	var folder := out.path_join(shot.id)
	DirAccess.make_dir_recursive_absolute(folder)
	var count := 9 if stills else int(float(shot.secs) * 30.0)
	var start: Transform3D = game.ride.car.global_transform
	start = Transform3D(Basis(Vector3.UP, start.basis.get_euler().y), start.origin)
	var house: Vector3 = game.venue_anchor(venue, shot.get("anchor", "door")) if venue else Vector3.ZERO
	print("SHOT %s from %s, %.1f m/s, %s" % [shot.id, start.origin, game.ride.driver.speed(), game.road.here.id if game.road and game.road.here else scene])
	for i in count:
		var u := float(i) / maxf(count - 1, 1)
		if shot.get("ease", false): u = smoothstep(0.0, 1.0, u)
		var car: Transform3D = game.ride.car.global_transform
		match shot.rig:
			"car":
				var level := Transform3D(Basis(Vector3.UP, car.basis.get_euler().y), car.origin)
				if i == 0: _level = level
				# The eye sways a little less than the car.
				_level = Transform3D(Basis(Vector3.UP, lerp_angle(_level.basis.get_euler().y, level.basis.get_euler().y, 0.16)), level.origin)
				see(_level * v(shot.from).lerp(v(shot.to), u), _level * v(shot.look))
			"world": see(start * v(shot.from).lerp(v(shot.to), u), start * v(shot.look))
			"fixed": see(v(shot.from).lerp(v(shot.to), u), v(shot.look))
			"venue":
				var of: Dictionary = game.journey.venues[venue]
				var lies := Transform3D(Basis(Vector3.UP, of.get("yaw", 0.0)), v(of.at))
				see(lies * v(shot.from).lerp(v(shot.to), u), lies * v(shot.look))
			"house":
				var out_way: Vector3 = (game.ride.car.position - house) * Vector3(1, 0, 1)
				var turned := Transform3D(Basis.looking_at(-out_way.normalized()), house)
				see(turned * v(shot.from).lerp(v(shot.to), u), turned * Vector3(0, 1.2, 4))
			"seat":
				game._viewer = Transform3D()
				game.ride.view = "seat"
				game.yaw = lerpf(shot.yaw[0], shot.yaw[1], smoothstep(0.0, 1.0, u))
				game._looked = 0.0
		if shot.rig != "seat": game.camera.fov = shot.fov
		await RenderingServer.frame_post_draw
		if not stills or i in [1, count / 2, count - 2]:
			root.get_texture().get_image().save_jpg(folder.path_join("%04d.jpg" % i), 0.93)
		await process_frame
	game.pilot.arm = false
	game.hands.window.take_in()


var _level := Transform3D()


func see(eye: Vector3, to: Vector3) -> void:
	# Never in the ground.
	var ground: float = game.road.height_at(eye.x, eye.z) if game.road else game.town.footing.base(eye.x, eye.z)
	if is_finite(ground): eye.y = maxf(eye.y, ground + 0.5)
	game._viewer = Transform3D(Basis(), eye).looking_at(to)


func travel(scene: String, sid: String, at: Vector3, venue: String) -> void:
	game._travel(scene, sid, at, false, venue)
	await process_frame
	for i in 3000:
		if not game.hud.curtain.busy and not game._travelling: break
		await process_frame


func jump(venue: String, at: Vector3) -> void:
	game._jump_in_town(venue, at, func() -> String: return "")
	await process_frame
	for i in 3000:
		if not game.hud.curtain.busy: break
		await process_frame

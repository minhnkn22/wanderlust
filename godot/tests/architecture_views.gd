extends SceneTree
# Native architecture detail: frames, wall finish, pane optics and entrance
# lights on the baked buildings. Fixed views and short moving passes of the
# scenery alone, as environment_views.gd draws them, with the glass given
# the sun and night level the game gives it.
#
#   godot --path PROJECT --audio-driver Dummy --script architecture_views.gd \
#     -- --capture-trial OUT [--no-architecture] [--economy] [--only id,id] [--pace]
#
# OUT must exist and hold poses.json (see environment_views.gd for a pose).
# --no-architecture draws the same build without the pass, for matched
# pairs. --pace times 90 more frames of each fixed view and a second run of
# each pass: milliseconds per unpresented frame, for comparing two runs on
# one machine and not as a frame rate. report.json also carries
# scenery.buildings.counts() after the last pose.
class Site extends Node3D:
	var scenery = preload("res://scenery.gd").new()

func _initialize():
	run.call_deferred()

func settle(frames: int):
	for i in frames:
		# Canvas passes such as the sky table issue their draw commands in
		# the idle step, so let one run before a picture is forced.
		await process_frame
		RenderingServer.force_draw(false)

# What main.gd and scenery.animate give the buildings each frame.
func glaze(scene, sea, pose: Dictionary):
	var hour: float = pose.hour
	scene.facade.set_shader_parameter("windowSun", sea.sun.global_basis.z)
	scene.facade.set_shader_parameter("night", 1.0 - sea.daylight)
	scene.facade.set_shader_parameter("rain", pose.get("rain", 0.))
	var night := maxf(smoothstep(16.8, 19.2, hour), 1. - smoothstep(5., 7.4, hour))
	scene.update_glow(night)
	if scene.get("buildings") != null: scene.buildings.sync(night, pose.get("rain", 0.))

# At the normal game clock 18 seconds spans six simulated minutes.
func capture_hour(pose: Dictionary, frame: int, advance: bool) -> float:
	if advance and pose.id in ["walk-dusk", "drive-dusk"]:
		return 18.2 + frame * 0.1 / 180.0
	return pose.hour

func run():
	var args := OS.get_cmdline_user_args()
	var advance := args.has("--advance-dusk")
	if args.has("--verify-dusk"):
		for id in ["walk-dusk", "drive-dusk", "villa-14", "walk-21"]:
			var test := {"id": id, "hour": 18.3 if id.ends_with("dusk") else 14.0}
			for f in 181:
				var expected := lerpf(18.2, 18.3, f / 180.0) if id.ends_with("dusk") else 14.0
				if not is_equal_approx(capture_hour(test, f, true), expected) or capture_hour(test, f, false) != test.hour:
					quit(1)
					return
		print("Dusk clock passed")
		quit()
		return
	if advance and args.has("--pace"):
		push_error("Use separate capture and pacing runs for advancing dusk")
		quit(1)
		return
	var at := args.find("--capture-trial")
	if at < 0 or at + 1 >= args.size() or not DirAccess.dir_exists_absolute(args[at + 1]):
		push_error("Usage: -- --capture-trial <existing folder with poses.json>")
		quit(1)
		return
	var out: String = args[at + 1]
	var only := PackedStringArray()
	if args.has("--only"): only = args[args.find("--only") + 1].split(",")
	var site := Site.new()
	root.add_child(site)
	var scene = site.scenery
	site.add_child(scene)
	scene.setup()
	var sea = load("res://pacific.gd").new()
	site.add_child(sea)
	sea.set_muted(true)
	sea.setup()
	var stage := SubViewport.new()
	stage.size = Vector2i(1280, 720)
	stage.msaa_3d = root.msaa_3d
	stage.screen_space_aa = root.screen_space_aa
	stage.use_taa = root.use_taa
	stage.use_debanding = root.use_debanding
	stage.positional_shadow_atlas_size = root.positional_shadow_atlas_size
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	site.add_child(stage)
	RenderingServer.render_loop_enabled = false
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.far = 2200.
	camera.near = .035
	camera.make_current()
	var road = load("res://road.gd").new(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var native: bool = scene.has_method("environment_sync") and scene.landscape != null
	# --no-field leaves the field unbound, so every lookup is fully open:
	# what is left is the difference the converted materials make alone.
	var live := native and not args.has("--no-field")
	var poses = JSON.parse_string(FileAccess.get_file_as_string(out.path_join("poses.json")))
	if not poses is Array:
		push_error("No readable poses.json in " + out)
		quit(1)
		return
	var report := {"twilight_profile": sea.rig.profile.twilight} if advance else {}
	for pose in poses:
		if not only.is_empty() and not only.has(pose.id): continue
		var frames: int = pose.get("frames", 1)
		if advance and pose.id in ["walk-dusk", "drive-dusk"]: frames = 181
		for f in frames:
			var hour := capture_hour(pose, f, advance)
			var station: float = pose.get("station", 0.)
			if frames > 1: station = lerpf(pose.station, pose.to, float(f) / (frames - 1))
			var t := Transform3D.IDENTITY
			if pose.has("station"): t = road.frame(station)
			camera.global_position = t * scene.vector(pose.eye)
			camera.look_at(t * scene.vector(pose.aim))
			camera.fov = pose.get("fov", 58.)
			scene.stream(camera.position, true)
			scene.breeze(4. + f * .1, pose.get("rain", 0.))
			sea.clock = 4. + f * .1 - sea.get_process_delta_time()
			sea.update_world(camera, hour, pose.get("rain", 0.))
			glaze(scene, sea, pose.merged({"hour": hour}, true))
			# The first frame of a pose also has to draw the sky table, the
			# light probe and anything the environment captures on a move.
			await settle(8 if f == 0 else 3)
			var waited := 0
			if live:
				# A fixed view waits for the field. A pass does not: it shows
				# what a player moving at that step would see.
				scene.environment_sync(camera, sea.rig)
				while f == 0 and scene.environment_settling() and waited < 120:
					await settle(1)
					scene.environment_sync(camera, sea.rig)
					waited += 1
				if waited > 0: await settle(2)
			var id: String = pose.id if frames == 1 else "%s-%02d" % [pose.id, f]
			var frame := stage.get_texture().get_image()
			if frame.save_png(out.path_join(id + ".png")) != OK:
				push_error("Cannot save " + id)
				quit(1)
				return
			var gray := frame.duplicate()
			gray.convert(Image.FORMAT_L8)
			gray.resize(64, 36, Image.INTERPOLATE_BILINEAR)
			var low := 255
			var high := 0
			var sum := 0
			for b in gray.get_data():
				low = mini(low, b)
				high = maxi(high, b)
				sum += b
			report[id] = {
				"eye": [camera.global_position.x, camera.global_position.y, camera.global_position.z],
				"hour": hour, "fov": camera.fov, "native": native,
				"forward": [-camera.global_basis.z.x, -camera.global_basis.z.y, -camera.global_basis.z.z],
				"calls": stage.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
				"primitives": stage.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
				"shadow_calls": stage.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
				"low": low, "high": high, "mean": float(sum) / (64 * 36),
				"field_frames": waited,
			}
			if args.has("--pace") and frames == 1:
				var began := Time.get_ticks_usec()
				for i in 90:
					if live: scene.environment_sync(camera, sea.rig)
					RenderingServer.force_draw(false)
				stage.get_texture().get_image()
				report[id]["frame_ms"] = (Time.get_ticks_usec() - began) / 90000.0
				print(id, " frame ms ", report[id]["frame_ms"])
			print(id, " ", report[id])
			if high - low < 8:
				push_error("Flat or blank frame " + id)
				quit(1)
				return
	if args.has("--pace"):
		# Moving: every frame is a new place, so streaming, shadows and the
		# field's redraws are all in the figure.
		for pose in poses:
			var frames: int = pose.get("frames", 1)
			if frames == 1 or (not only.is_empty() and not only.has(pose.id)): continue
			var steps: int = pose.get("pace_steps", frames * 12)
			assert(steps >= 2)
			var began := Time.get_ticks_usec()
			for f in steps:
				var t: Transform3D = road.frame(lerpf(pose.station, pose.to, float(f) / (steps - 1)))
				camera.global_position = t * scene.vector(pose.eye)
				camera.look_at(t * scene.vector(pose.aim))
				scene.stream(camera.position, false)
				sea.update_world(camera, pose.hour, pose.get("rain", 0.))
				glaze(scene, sea, pose)
				if live: scene.environment_sync(camera, sea.rig)
				RenderingServer.force_draw(false)
			stage.get_texture().get_image()
			report[pose.id + "-moving"] = {"frame_ms": (Time.get_ticks_usec() - began) / (1000.0 * steps), "frames": steps}
			print(pose.id, " moving frame ms ", report[pose.id + "-moving"])
	if native:
		var land = scene.landscape
		report["landscape"] = {
			"registered": land.field.count(), "crowns": land.crown_count, "crown_ms": land.crown_ms,
			"grounded_materials": land.grounded_count, "captures": land.field.captures, "resolves": land.field.resolves,
		}
		print("landscape ", report["landscape"])
		# Kits and ground cover, where the build has them (flora.gd).
		if scene.get("flora") != null:
			report["flora"] = scene.flora.counts()
			print("flora ", report["flora"])
		# Sand relief and what the sea left (coast.gd). --no-shore leaves it out.
		if scene.get("coast") != null:
			report["coast"] = scene.coast.counts()
			print("coast ", report["coast"])
	if scene.get("buildings") != null:
		report["buildings"] = scene.buildings.counts()
		print("buildings ", report["buildings"])
	FileAccess.open(out.path_join("report.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	site.queue_free()
	await process_frame
	await process_frame
	quit()

extends SceneTree
# Pictures of the other cars on the road from the kerb and the driver's seat, and what drawing them costs: the mean uncapped frame with all twelve in view and with none.
# They stand still while that is timed. What moving them costs is timed on its own at the end.
# Machine otherwise idle. Works on builds from before the real cars as well.
#   godot --path PROJECT --script road_cars_views.gd -- --capture-trial DIR [--drivers]
# The last draws only those who drive.
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
const FRAMES := 60
var scene
var target: SubViewport


func _initialize():
	run.call_deferred()


# Cars every `gap` metres ahead, both ways, standing.
func fill(gap: float) -> void:
	var g = scene.game
	g.flow.density = 2
	for i in g.traffic.size():
		var a: Dictionary = g.flow.actors[i]
		a.dir = 1 if i % 2 else -1
		a.s = g.station + 9.0 + gap * i
		a.lane = a.dir * (g.route.mainLane if i % 4 < 2 else g.route.passingLane)
		a.goal = a.lane
		a.steering = 0.0
		a.twist = 0.0
		a.v = 0.0
		a.blink = 1 if i == 2 else 0
		g.traffic[i].transform = g.flow.pose(g, a)
		g.traffic[i].visible = true


func mean() -> float:
	for i in 8: await CaptureLab.draw(self)
	var at := Time.get_ticks_usec()
	for i in FRAMES: await CaptureLab.draw(self)
	return (Time.get_ticks_usec() - at) / 1000.0 / FRAMES


func run():
	var args := OS.get_cmdline_user_args()
	var out := args[args.find("--capture-trial") + 1]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await process_frame
	target = CaptureLab.attach(root)
	scene = load("res://main.tscn").instantiate()
	target.add_child(scene)
	scene.set_process(false)
	var g = scene.game
	g.set_process(false)
	g.preset(3)
	fill(8.0)
	for view in [] if "--drivers" in args else ["kerb", "rear", "dusk", "seat"]:
		g.hour = 19.6 if view == "dusk" else 10.0
		var t: Transform3D = g.road.frame(g.station)
		var from := {"kerb": Vector3(8.5, 1.6, -8), "rear": Vector3(-9.0, 2.2, -66), "dusk": Vector3(8.5, 1.6, -8), "seat": Vector3(2.0, 1.5, 1)}
		var to := {"kerb": Vector3(-1, 0.6, -24), "rear": Vector3(0, 0.6, -46), "dusk": Vector3(-1, 0.6, -24), "seat": Vector3(1, 1.0, -30)}
		for pass_ in 3:
			g.camera.global_position = t * from[view]
			g.camera.look_at(t * to[view])
			g.camera.fov = 50
			scene.sync_world(0.016, pass_ == 0)
			for i in 90:
				if not scene.scenery.environment_settling(): break
				await CaptureLab.draw(self)
				scene.scenery.environment_sync(g.camera, scene.pacific.rig)
			for i in 6: await CaptureLab.draw(self)
		target.get_texture().get_image().save_png(out.path_join(view + ".png"))
		# With and without, one after the other, so that drift cancels.
		var with := []
		var bare := []
		var seen := []
		for i in 4:
			for hidden in [false, true]:
				for node in g.traffic: node.visible = not hidden
				scene.sync_world(0.0, false)
				g.camera.global_position = t * from[view]
				g.camera.look_at(t * to[view])
				(bare if hidden else with).append(await mean())
				if not hidden: seen = [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
		for node in g.traffic: node.visible = true
		with.sort()
		bare.sort()
		print("%s with 12 cars %.2f ms, with none %.2f ms, %d calls and %d triangles with them" % [view, (with[1] + with[2]) / 2, (bare[1] + bare[2]) / 2, seen[0], seen[1]])
	# Those who drive, as one meets them in the next lane.
	g.hour = 10.0
	for i in [0, 1, 3, 5]:
		var stands: Transform3D = g.traffic[i].global_transform
		g.camera.global_position = stands * Vector3(-3.2, 1.55, -1.5)
		scene.sync_world(0.0, true)
		g.camera.look_at(stands * Vector3(-0.3, 1.2, -0.1))
		g.camera.fov = 40
		for k in 12: await CaptureLab.draw(self)
		target.get_texture().get_image().save_png(out.path_join("driver%d.png" % i))
	if "road_cars" not in scene or "--drivers" in args:
		quit()
		return
	# Wheels, springs and lamps of all twelve, once a frame.
	var step := 1 / 60.0
	var spent := 0
	for i in 300:
		for a in g.flow.actors: a.v = 15.0
		for node in g.traffic: node.translate_object_local(Vector3(0, 0, -15.0 * step))
		var rows: Array = scene.on_the_road()
		var at := Time.get_ticks_usec()
		scene.road_cars.show_rows(rows, step, step, g.camera, {"daylight": 1.0})
		spent += Time.get_ticks_usec() - at
	print("moving 12 cars takes %.2f ms a frame" % (spent / 300000.0))
	quit()

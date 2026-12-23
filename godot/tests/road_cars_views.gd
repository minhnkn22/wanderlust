extends SceneTree
# Pictures of the other cars on the road from the kerb and the driver's seat, and what drawing them costs: the mean uncapped frame with all twelve in view, with nobody
# in them, and with no cars.
# They stand still while that is timed. What moving them costs is timed on its own at the end.
# Machine otherwise idle. Works on builds from before the real cars as well.
#   godot --path PROJECT --script road_cars_views.gd -- --capture-trial DIR [--drivers]
# The last draws only those who drive.
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
const Pace = preload("res://addons/anka_world/lab/pace.gd")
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


# Of how many the driver's place is in the picture and near enough for them to be drawn.
func drivers_seen() -> int:
	var g = scene.game
	return g.traffic.filter(func(car):
		var at: Vector3 = car.global_transform * Vector3(-0.35, 1.2, 0)
		return g.camera.is_position_in_frustum(at) and g.camera.global_position.distance_to(at) < 80.0).size()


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
	fill(4.0)
	for view in [] if "--drivers" in args else ["kerb", "rear", "dusk", "seat"]:
		g.hour = 19.6 if view == "dusk" else 10.0
		var t: Transform3D = g.road.frame(g.station)
		var from := {"kerb": Vector3(8.5, 1.6, 4), "rear": Vector3(-9.0, 2.2, -72), "dusk": Vector3(8.5, 1.6, 4), "seat": Vector3(2.0, 1.5, 8)}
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
		# One after the other, so that drift cancels. Some displays hold a frame to steps of a few milliseconds: look at the spread before believing a difference.
		# The people and the seats they came with.
		var people := []
		for car in scene.road_cars.cars.values() if "road_cars" in scene else []:
			if car.get("driver"): people += car.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n.material_override == car.driver.material_override)
		var took := {"all": [], "empty": [], "none": []}
		var seen := []
		for i in 5:
			for what in took:
				for node in g.traffic: node.visible = what != "none"
				for person in people: person.visible = what == "all"
				scene.sync_world(0.0, false)
				g.camera.global_position = t * from[view]
				g.camera.look_at(t * to[view])
				took[what].append((await Pace.measure(self, Callable(), 40, 6)).mean)
				if what == "all": seen = [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
		for node in g.traffic: node.visible = true
		for person in people: person.visible = true
		for what in took: took[what].sort()
		print("%s, %d of 12 drivers in view: %s ms, nobody in the cars %s, no cars %s, %d calls and %d triangles" % ([view, drivers_seen()]
			+ took.values().map(func(row): return "%.2f (%.2f to %.2f)" % [row[2], row[0], row[-1]]) + seen))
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

extends SceneTree
# What a frame costs at five places on the beach, on any build. For before against after.
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
const Pace = preload("res://addons/anka_world/lab/pace.gd")
const VIEWS := {
	"along the dunes": [15345, -22, 25, -27, 15.0],
	"sand at one's feet": [16600, -24, 2, -26, 15.0],
	"beside the pier": [17880, -30, 6, -33, 15.0],
	"dunes, low sun": [15345, -22, 12, -30, 17.6],
	"beach from the road": [15900, 4, 40, -30, 15.0],
}
func ground(road, s, x):
	var y: float = road.beach_y(s, x)
	return road.frame(s) * Vector3(x, y if is_finite(y) else 0.0, 0)
func _initialize(): run.call_deferred()
func run():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await process_frame
	var target = CaptureLab.attach(root)
	var scene = load("res://main.tscn").instantiate()
	target.add_child(scene)
	scene.set_process(false)
	var g = scene.game
	g.set_process(false)
	g.preset(2)
	g.flow.density = 0
	g.flow.place(g)
	var took := {}
	for turn in 3:
		for view in VIEWS:
			var r: Array = VIEWS[view]
			var eye: Vector3 = ground(g.road, r[0], r[1]) + Vector3.UP * 1.65
			var aim: Vector3 = ground(g.road, r[0] + r[2], r[3])
			g.hour = r[4]
			for i in 14:
				g.camera.global_position = eye
				g.camera.look_at(aim)
				g.camera.fov = 55
				scene.sync_world(0.016, i == 0)
				for k in 60:
					if not scene.scenery.environment_settling(): break
					await CaptureLab.draw(self)
					scene.scenery.environment_sync(g.camera, scene.pacific.rig)
				await CaptureLab.draw(self)
			took.get_or_add(view, []).append((await Pace.measure(self, Callable(), 20, 6)).mean)
	for view in took:
		took[view].sort()
		print("COST %s: %.2f ms, %d draws" % [view, took[view][1], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	print("COST OK")
	quit()

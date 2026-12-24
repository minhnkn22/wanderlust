extends SceneTree
# Pictures of the coast's boulders from the road, the pier and among them, and what drawing them costs. Works on builds from before them as well.
#   godot --path PROJECT --script boulders_views.gd -- --capture-trial DIR
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
const Pace = preload("res://addons/anka_world/lab/pace.gd")
# Eye, aim, hour and rain.
const VIEWS := {
	"bank-road": [Vector3(-1165, 1.5, 26), Vector3(-1195, -1.0, 48), 15.0, 0.0],
	"bank-sea": [Vector3(-1150, -1.0, 62), Vector3(-1180, -1.0, 42), 15.0, 0.0],
	"bank-above": [Vector3(-1165, 60, 50), Vector3(-1165, 0, 38), 15.0, 0.0],
	"bank-near": [Vector3(-1172, 1.2, 39), Vector3(-1168, -0.6, 43), 15.0, 0.0],
	"pier": [Vector3(-1225, 2.0, 95), Vector3(-1200, -1.0, 55), 15.0, 0.0],
	"dusk": [Vector3(-1225, 2.0, 95), Vector3(-1200, -1.0, 55), 18.6, 0.0],
	"rain": [Vector3(-1172, 1.2, 39), Vector3(-1168, -0.6, 43), 14.0, 0.8],
	"sand": [Vector3(-1075, 0.5, 12), Vector3(-1052, -1.5, 14), 15.0, 0.0],
	"point": [Vector3(1225, 0.8, 50), Vector3(1262, -1.5, 48), 15.0, 0.0],
	"carbon": [Vector3(905, -0.8, 1), Vector3(918, -2.2, 14), 15.0, 0.0],
}
var target: SubViewport


func _initialize():
	run.call_deferred()


func run():
	var args := OS.get_cmdline_user_args()
	var out := args[args.find("--capture-trial") + 1]
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await process_frame
	target = CaptureLab.attach(root)
	var scene = load("res://main.tscn").instantiate()
	target.add_child(scene)
	scene.set_process(false)
	var g = scene.game
	g.set_process(false)
	g.preset(2)
	g.flow.density = 0
	g.flow.place(g)
	for view in VIEWS:
		var row: Array = VIEWS[view]
		g.hour = row[2]
		g.rain = row[3]
		for pass_ in 3:
			g.camera.global_position = row[0]
			g.camera.look_at(row[1])
			g.camera.fov = 55
			scene.sync_world(0.016, pass_ == 0)
			for i in 90:
				if not scene.scenery.environment_settling(): break
				await CaptureLab.draw(self)
				scene.scenery.environment_sync(g.camera, scene.pacific.rig)
			await CaptureLab.draw(self)
		target.get_texture().get_image().save_png(out.path_join(view + ".png"))
		if not view in ["bank-near", "pier", "bank-road"] or not "boulders" in scene: continue
		# With and without them in turn, so that a warming machine counts for both.
		var took := {true: [], false: []}
		for turn in 5:
			for shown in took:
				scene.boulders.visible = shown
				took[shown].append((await Pace.measure(self, Callable(), 30, 6)).mean)
		scene.boulders.visible = true
		for shown in took: took[shown].sort()
		print("COST %s: %.2f ms a frame with them, %.2f without" % [view, took[true][2], took[false][2]])
	print("VIEWS OK")
	quit()

extends SceneTree
# The coast's heights: from the road, from the pier and from the sand, at places that a build from before has as well.
#   godot --path PROJECT --script heights_views.gd -- --capture-trial DIR [--cost]
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
const Pace = preload("res://addons/anka_world/lab/pace.gd")
# Eye and aim, hour.
const FIXED := {
	"road-pier": [Vector3(-1150, 1.3, -9), Vector3(-1230, -2.0, 60), 15.0],
	"rail-down": [Vector3(-1236, 2.0, 112), Vector3(-1195, -4.0, 70), 15.0],
	"pier-along": [Vector3(-1170, 0.5, 130), Vector3(-1290, 0.5, 150), 17.2],
	"above": [Vector3(-1120, 45, 130), Vector3(-1180, -3, 40), 15.0],
	"above-carbon": [Vector3(860, 45, 90), Vector3(910, -3, -20), 15.0],
}
# On the sand: station, metres above the sea at which one stands, turn from the sea in degrees, hour.
const WALKS := {
	"edge": [15380.0, 0.5, 65.0, 15.0],
	"face": [15380.0, 2.0, -60.0, 16.5],
	"back": [15345.0, 4.6, 0.0, 15.0],
	"point": [17900.0, 1.0, 70.0, 17.5],
	"rain": [15380.0, 1.2, 60.0, 14.0],
}
var target: SubViewport


func _initialize():
	run.call_deferred()


func run():
	var args := OS.get_cmdline_user_args()
	var out := args[args.find("--capture-trial") + 1]
	DirAccess.make_dir_recursive_absolute(out)
	target = CaptureLab.attach(root)
	var scene = load("res://main.tscn").instantiate()
	target.add_child(scene)
	scene.set_process(false)
	var g = scene.game
	g.set_process(false)
	g.preset(2)
	g.flow.density = 0
	g.flow.place(g)
	var sea: float = scene.pacific.DATUM
	var views := FIXED.duplicate()
	for view in WALKS:
		var w: Array = WALKS[view]
		var frame: Transform3D = g.road.frame(w[0])
		var lateral := -20.0
		while lateral > -140.0:
			var y: float = g.road.beach_y(w[0], lateral)
			if is_finite(y) and y - sea <= w[1]: break
			lateral -= 0.25
		var here: Vector3 = frame * Vector3(lateral, g.road.beach_y(w[0], lateral), 0)
		var eye := here + Vector3.UP * 1.65
		var way: Vector3 = (-frame.basis.x).rotated(Vector3.UP, deg_to_rad(w[2]))
		views[view] = [eye, eye + way * 20.0 - Vector3.UP * 2.2, w[3]]
		print("WALK %s %.1f m from the road, %.2f m above the sea" % [view, -lateral, here.y - sea])
	for view in views:
		var row: Array = views[view]
		g.hour = row[2]
		g.rain = 0.8 if view == "rain" else 0.0
		for pass_ in 3:
			g.camera.global_position = row[0]
			g.camera.look_at(row[1])
			g.camera.fov = 60
			scene.sync_world(0.016, pass_ == 0)
			for i in 90:
				if not scene.scenery.environment_settling(): break
				await CaptureLab.draw(self)
				scene.scenery.environment_sync(g.camera, scene.pacific.rig)
			await CaptureLab.draw(self)
		target.get_texture().get_image().save_png(out.path_join(view + ".png"))
		if "--cost" in args:
			var took := []
			for turn in 5: took.append((await Pace.measure(self, Callable(), 30, 6)).mean)
			took.sort()
			print("COST %s %.2f ms" % [view, took[2]])
	print("VIEWS OK")
	quit()

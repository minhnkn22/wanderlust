extends SceneTree
# Pictures of loose sand and the plants beside it, at walking height.
#   godot --path PROJECT --script sand_views.gd -- --capture-trial DIR [--only a,b]
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
# Station, metres from the road (negative toward the sea), eye height, aim: station offset, x, height above the ground there, hour.
const VIEWS := {
	"a-dune-down": [15345, -22, 1.65, 1.5, -24, 0.0, 15.0],
	"b-dune-along": [15345, -22, 1.65, 25, -27, 0.3, 15.0],
	"c-dune-low": [15345, -22, 1.65, 12, -30, 0.0, 17.6],
	"d-mid-down": [16600, -24, 1.65, 2, -26, 0.0, 15.0],
	"e-mid-along": [16600, -24, 1.65, 30, -28, 0.5, 15.0],
	"f-mid-back": [16600, -34, 1.65, 12, -14, 0.5, 11.0],
	"g-verge": [16400, -9, 1.65, 10, -15, 0.0, 15.0],
	"h-west-along": [15900, -20, 1.65, 20, -18, 0.3, 15.0],
	"i-pier-sand": [17880, -30, 1.65, 6, -33, 0.0, 15.0],
	"j-low-sun": [16600, -24, 1.65, 8, -30, 0.0, 17.6],
	"k-plant": [15330, -30, 1.2, 0, 0, 0.0, 15.0],
	"l-plants": [15330, -30, 1.65, 0, 0, 0.0, 17.0],
}
var target: SubViewport


func _initialize():
	run.call_deferred()


func run():
	var args := OS.get_cmdline_user_args()
	var out := args[args.find("--capture-trial") + 1]
	var only := args[args.find("--only") + 1].split(",") if args.has("--only") else PackedStringArray()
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
	var road = g.road
	for view in VIEWS:
		if only and view.substr(0, 1) not in only: continue
		var r: Array = VIEWS[view]
		var eye := ground(road, r[0], r[1])
		var aim := ground(road, r[0] + r[3], r[4])
		if view.contains("plant"):
			# Beside a beach bur with a sea rocket behind it.
			var rows = JSON.parse_string(FileAccess.get_file_as_string("res://data/sand_plants.json"))
			var row: Array = rows[40 if view[0] == "k" else 12]
			aim = Vector3(row[0], row[1], row[2])
			eye = aim + (Vector3(1.6, 0, 1.4) if view[0] == "k" else Vector3(-4.5, 0, -2.5))
		print("%s ground at the eye %.2f, at the aim %.2f, %s" % [view, eye.y, aim.y, eye])
		g.hour = r[6]
		g.rain = 0.0
		for pass_ in 3:
			g.camera.global_position = eye + Vector3.UP * r[2]
			g.camera.look_at(aim + Vector3.UP * r[5])
			g.camera.fov = 55
			scene.sync_world(0.016, pass_ == 0)
			for i in 90:
				if not scene.scenery.environment_settling(): break
				await CaptureLab.draw(self)
				scene.scenery.environment_sync(g.camera, scene.pacific.rig)
			await CaptureLab.draw(self)
		target.get_texture().get_image().save_png(out.path_join(view + ".png"))
	print("VIEWS OK")
	quit()


func ground(road, s: float, x: float) -> Vector3:
	var frame: Transform3D = road.frame(s)
	var y: float = road.beach_y(s, x)
	return frame * Vector3(x, y if is_finite(y) else 0.0, 0)

extends SceneTree
# Pictures of the pumps and charging posts as a customer walks up to them, and what drawing them costs. Works on builds from before them as well.
#   godot --path PROJECT --script forecourt_views.gd -- --capture-trial DIR [VIEW]
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
const Pace = preload("res://addons/anka_world/lab/pace.gd")
# Eye and aim in the station's own frame, hour, rain, whether the car stands there and is charging.
const VIEWS := {
	"arrive": [Vector3(4.5, 1.65, 9.5), Vector3(11.0, 1.3, 0.0), 14.0, 0.0, false],
	"pump": [Vector3(8.6, 1.65, 4.7), Vector3(10.9, 1.35, 5.75), 14.0, 0.0, false],
	"pump-side": [Vector3(9.4, 1.65, 8.6), Vector3(10.9, 1.2, 5.6), 10.0, 0.0, false],
	"pump-back": [Vector3(13.4, 1.65, 3.6), Vector3(10.9, 1.2, 5.6), 10.0, 0.0, false],
	"post": [Vector3(9.2, 1.6, 2.0), Vector3(10.9, 1.05, 3.05), 14.0, 0.0, false],
	"charging": [Vector3(5.3, 1.7, 7.0), Vector3(9.6, 0.8, 2.6), 16.5, 0.0, true],
	"lead": [Vector3(9.9, 1.6, 6.0), Vector3(9.6, 0.7, 2.8), 14.0, 0.0, true],
	"plug": [Vector3(5.6, 1.5, 3.6), Vector3(7.0, 0.8, 2.0), 14.0, 0.0, true],
	"night": [Vector3(6.4, 1.65, 9.0), Vector3(11.0, 1.35, 3.0), 21.5, 0.0, false],
	"rain": [Vector3(8.4, 1.65, 1.2), Vector3(11.0, 1.2, 4.6), 17.0, 0.8, false],
}
var target: SubViewport


func _initialize():
	run.call_deferred()


func run():
	var args := OS.get_cmdline_user_args()
	var at := args.find("--capture-trial")
	var out := args[at + 1]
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
	var away: Transform3D = g.car.transform
	var shop: Transform3D = g.road.shop
	for view in [args[at + 2]] if args.size() > at + 2 else VIEWS.keys():
		var row: Array = VIEWS[view]
		g.hour = row[2]
		g.rain = row[3]
		g.charging = row[4]
		g.car.transform = shop * Transform3D(Basis(), Vector3(g.route.shop.bay if "bay" in g.route.shop else 8.0, 0.0, 0.0)) if row[4] else away.translated(Vector3(0, 0, 60))
		for pass_ in 3:
			g.camera.global_position = shop * row[0]
			g.camera.look_at(shop * row[1])
			g.camera.fov = 52
			scene.sync_world(0.016, pass_ == 0)
			for i in 90:
				if not scene.scenery.environment_settling(): break
				await CaptureLab.draw(self)
				scene.scenery.environment_sync(g.camera, scene.pacific.rig)
			await CaptureLab.draw(self)
		target.get_texture().get_image().save_png(out.path_join(view + ".png"))
		if view not in ["arrive", "night"]: continue
		# In turns, so that drift cancels.
		var took := {"as it is": []}
		if "forecourt" in scene: took["without pumps and posts"] = []
		if view == "night" and scene.scenery.station_light: took["without the pumps' two lamps"] = []
		for turn in 5:
			for what in took:
				if "forecourt" in scene: scene.forecourt.visible = what != "without pumps and posts"
				if scene.scenery.station_light:
					var room = scene.scenery.station_light.rooms[0]
					for i in room.lamps.size():
						if String(room.record.lamps[i].id).begins_with("pumps"): room.lamps[i].visible = view == "night" and what != "without the pumps' two lamps"
				took[what].append((await Pace.measure(self, Callable(), 30, 6)).mean)
		if "forecourt" in scene: scene.forecourt.visible = true
		for what in took:
			took[what].sort()
			print("FORECOURT %s, %s: %.2f ms a frame (%.2f to %.2f)" % [view, what, took[what][2], took[what][0], took[what][-1]])
	quit()

extends SceneTree
# What a sharper picture costs: today's 1280 x 720, a full Retina panel, and
# Retina rebuilt by an upscaler. Modes alternate inside one run so drift
# cancels. The scene draws into its own target, so a locked Mac will do.
#   godot --path PROJECT --script sharpness.gd -- --capture-trial OUT [--economy]
#     [--modes today,spatial50]
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
const Pace = preload("res://addons/anka_world/lab/pace.gd")
const PANEL := Vector2i(2560, 1664)
const MODES := {
	"today": [Vector2i(1280, 720), Viewport.SCALING_3D_MODE_BILINEAR, 1.0, Viewport.MSAA_2X],
	"points": [Vector2i(1280, 832), Viewport.SCALING_3D_MODE_BILINEAR, 1.0, Viewport.MSAA_2X],
	"retina": [PANEL, Viewport.SCALING_3D_MODE_BILINEAR, 1.0, Viewport.MSAA_2X],
	"spatial67": [PANEL, Viewport.SCALING_3D_MODE_METALFX_SPATIAL, 0.67, Viewport.MSAA_2X],
	"spatial50": [PANEL, Viewport.SCALING_3D_MODE_METALFX_SPATIAL, 0.5, Viewport.MSAA_2X],
	"bilinear50": [PANEL, Viewport.SCALING_3D_MODE_BILINEAR, 0.5, Viewport.MSAA_2X],
	"smooth50": [PANEL, Viewport.SCALING_3D_MODE_METALFX_SPATIAL, 0.5, Viewport.MSAA_4X],
	# What a player gets since the first play test: stair steps smoothed first.
	"played": [PANEL, Viewport.SCALING_3D_MODE_METALFX_SPATIAL, 0.5, Viewport.MSAA_4X, Viewport.SCREEN_SPACE_AA_SMAA],
	"smooth59": [PANEL, Viewport.SCALING_3D_MODE_METALFX_SPATIAL, 0.59, Viewport.MSAA_4X],
	"temporal67": [PANEL, Viewport.SCALING_3D_MODE_METALFX_TEMPORAL, 0.67, Viewport.MSAA_DISABLED],
	"temporal50": [PANEL, Viewport.SCALING_3D_MODE_METALFX_TEMPORAL, 0.5, Viewport.MSAA_DISABLED],
}
const VIEWS := ["15444-14-normal-driver", "15444-14-normal-walk", "pier", "inside"]


func _initialize():
	run.call_deferred()


func run():
	var args := OS.get_cmdline_user_args()
	var out := args[args.find("--capture-trial") + 1]
	var modes: Array = args[args.find("--modes") + 1].split(",") if args.has("--modes") else MODES.keys()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await process_frame
	var target := CaptureLab.attach(root)
	var scene = load("res://main.tscn").instantiate()
	target.add_child(scene)
	var game = scene.game
	assert(game.capture)
	for view in JSON.parse_string(FileAccess.get_file_as_string("res://data/views.json")):
		if view.id not in VIEWS: continue
		game.preset(view.preset)
		game.hour = view.hour
		game.rain = view.get("rain", 0.0)
		if view.has("car"):
			game.car.position = scene.scenery.vector(view.car)
			game.car.rotation.y = view.heading
		game.camera.global_position = scene.scenery.vector(view.eye)
		if view.has("aim"): game.camera.look_at(scene.scenery.vector(view.aim))
		else: game.camera.rotation = scene.scenery.vector(view.angle)
		game.camera.fov = view.fov
		scene.sync_world(0.016, true)
		for i in 30: await CaptureLab.draw(self)
		var times := {}
		for turn in 3:
			for mode in modes:
				var how: Array = MODES[mode]
				target.size = how[0]
				target.scaling_3d_mode = how[1]
				target.scaling_3d_scale = how[2]
				target.msaa_3d = how[3]
				target.screen_space_aa = how[4] if how.size() > 4 else Viewport.SCREEN_SPACE_AA_DISABLED
				# New targets, then a temporal history, take a few frames.
				var got: Dictionary = await Pace.measure(self, Callable(), 30, 10)
				times.get_or_add(mode, []).append([got.mean, got.p95])
				if turn == 2:
					assert(target.get_texture().get_image().save_png(out.path_join(view.id + "-" + mode + ".png")) == OK)
		var line: String = "SHARP " + view.id
		for mode in times:
			times[mode].sort()
			# The middle turn of three: mean, then p95.
			line += "  %s %.1f/%.1f" % ([mode] + times[mode][1])
		print(line)
	print("SHARP done ", RenderingServer.get_video_adapter_name())
	quit()

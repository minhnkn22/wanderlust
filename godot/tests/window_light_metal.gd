extends SceneTree
# Window light against the physics it stands for, on a real renderer.
#
#   godot --path PROJECT --audio-driver Dummy --script window_light_metal.gd [-- OUT]
#
# One lit pane two metres square stands on a grey floor in an empty, black
# world. The floor in front of it should show albedo x radiance x F, where
# F is the form factor of the rectangle from that point of the floor. The
# rectangle light must follow that everywhere; the cosine lobe that stands
# in for it by default must agree from a window width away and may not be
# brighter than the rectangle near the glass by more than a half. Needs any
# project with res://addons/anka_world and a GPU. Prints the table that
# README.md quotes; OUT, if given, takes a picture of each kind.
const WindowLight := preload("res://addons/anka_world/architecture/window_light.gd")
const RADIANCE := 2.0
const ALBEDO := 0.5
const SIDE := 2.0

func _initialize(): run.call_deferred()

# Point to rectangle form factor over pi, by quadrature: the pane spans
# x from -1 to 1 and y from 0 to 2 at z = 0, the floor point is (x, 0, d).
func factor(x: float, d: float) -> float:
	var sum := 0.0
	var n := 160
	for i in n:
		for j in n:
			var px := -SIDE * 0.5 + SIDE * (i + 0.5) / n
			var py := SIDE * (j + 0.5) / n
			var r2 := (px - x) * (px - x) + py * py + d * d
			sum += py * d / (r2 * r2)
	return sum * SIDE * SIDE / (n * n) / PI

func run():
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 and DirAccess.dir_exists_absolute(args[0]) else ""
	var stage := SubViewport.new()
	stage.size = Vector2i(960, 540)
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage.own_world_3d = true
	root.add_child(stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = env
	stage.add_child(world)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(0, 6, 7)
	camera.look_at(Vector3(0, 0, 2.5))
	camera.make_current()
	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	floor.mesh = plane
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(ALBEDO, ALBEDO, ALBEDO).linear_to_srgb()
	grey.roughness = 1.0
	grey.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	floor.material_override = grey
	stage.add_child(floor)
	var record := {"at": [-SIDE * 0.5, 0.0, 0.0], "yaw": 0.0, "level": 0,
		"elements": [{"kind": "glass", "u": [0.0, SIDE], "v": [0.0, SIDE], "out": 0.0, "room": 1.0}]}
	var failed := false
	for kind in ["area", "spot"]:
		var light := WindowLight.new()
		light.setup([record], {"kind": kind, "reach": 40.0, "dusk": [0.0, 1.0],
			"rooms": [{"above": 0.5, "radiance": [RADIANCE, RADIANCE * 0.5, RADIANCE * 0.25]}]})
		stage.add_child(light)
		light.set_night(1.0)
		if light.lights.size() != 1:
			push_error(kind + ": expected one light")
			failed = true
		for i in 8:
			await process_frame
			RenderingServer.force_draw(false)
		var picture := stage.get_texture().get_image()
		if out != "": picture.save_png(out.path_join("window-light-" + kind + ".png"))
		for d in [0.5, 1.0, 2.0, 3.0, 4.0, 6.0]:
			var at := Vector2i(camera.unproject_position(Vector3(0.0, 0.0, d)))
			var rgb := picture.get_pixelv(at).srgb_to_linear()
			var seen := rgb.r
			# Warm glass exercises the renderer's sRGB conversion. Allow quantisation at distance.
			if d <= 3.0:
				print(kind, " linear RGB ", rgb)
				if absf(rgb.g - seen * 0.5) > seen * 0.05 or absf(rgb.b - seen * 0.25) > seen * 0.05:
					push_error(kind + ": warm glass colour mismatch")
					failed = true
			var due := ALBEDO * RADIANCE * factor(0.0, d)
			var ratio := seen / due
			print("%s  %.1f m  floor %.4f  rectangle %.4f  ratio %.2f" % [kind, d, seen, due, ratio])
			var ok := absf(ratio - 1.0) < 0.15 if kind == "area" or d >= SIDE else ratio > 0.5 and ratio < 1.5
			if not ok:
				push_error("%s is %.2f of the rectangle at %.1f m" % [kind, ratio, d])
				failed = true
		light.free()
	if failed:
		quit(1)
		return
	print("Window light matches its rectangle")
	quit()

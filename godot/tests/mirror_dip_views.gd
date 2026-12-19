extends SceneTree
# Run on a disposable full Metal build. Keep simulation and camera poses
# fixed between shots, then exercise ordinary staggered updates in motion.
const DT := 1.0 / 60
var scene
var g
var output: String
var report := {}
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error(label)


func shot(id: String, expected: float):
	g.refresh()
	scene.sync_world(0, true)
	await RenderingServer.frame_post_draw
	var angles := {}
	var strip := Image.create(960, 182, false, Image.FORMAT_RGB8)
	for view in scene.mirrors.views:
		var mount: Transform3D = view.mount
		var local: Transform3D = g.car.global_transform.affine_inverse() * view.camera.global_transform
		var delta := asin(-local.basis.z.y) - asin(-mount.basis.z.y)
		var side := absf(mount.origin.x) > 0.5
		var column := 1 + signi(roundi(mount.origin.x))
		angles[["left", "center", "right"][column]] = snappedf(delta, 0.00001)
		check(absf(delta + (expected if side else 0.0)) < 0.00001, "Pitch " + id)
		check(local.origin.distance_to(mount.origin) < 0.001, "Position " + id)
		var raw: Image = view.viewport.get_texture().get_image()
		raw.convert(Image.FORMAT_RGB8)
		strip.blit_rect(raw, Rect2i(Vector2i.ZERO, raw.get_size()), Vector2i(320 * column, 0))
	check(angles.size() == 3, "Three mirrors " + id)
	check(strip.save_jpg(output.path_join(id + ".jpg"), .96) == OK, "Lens strip " + id)
	check(root.get_texture().get_image().save_jpg(output.path_join(id + "-seat.jpg"), .9) == OK, "Seat " + id)
	report[id] = {
		"gear": g.gear, "offset_rad": angles,
		"calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	}
	print(id, " ", report[id])
	# The passenger glass sits outside the straight-ahead frustum.
	if id.ends_with("-park") or id.ends_with("-reverse"):
		g.yaw = -0.8
		g.refresh()
		scene.sync_world(0, true)
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_jpg(output.path_join(id + "-right.jpg"), .9) == OK, "Passenger glass " + id)
		g.yaw = 0


func moving(id: String, pedal: float, frames: int):
	var requests := 0
	for i in frames:
		g.step(DT, pedal)
		g.refresh()
		scene.sync_world(DT, false)
		var count := 0
		for v in scene.mirrors.views:
			if RenderingServer.viewport_get_update_mode(v.viewport.get_viewport_rid()) == RenderingServer.VIEWPORT_UPDATE_ONCE:
				count += 1
		check(count <= int(g.driver_view), "Normal refresh budget " + id)
		requests += count
		await RenderingServer.frame_post_draw
	check((requests > 0) == g.driver_view, "Visibility " + id)
	report[id] = {"requests": requests, "frames": frames, "gear": g.gear, "speed": g.speed}
	print(id, " ", report[id])


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	output = args[1]
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.pacific.set_muted(true)
	g = scene.game
	if not g.capture:
		quit(1)
		return
	for site in [1, 4]:
		g.preset(site)
		g.driving = true
		g.view = 1
		g.yaw = 0
		g.hour = 11.0 if site == 1 else 22.0
		if site == 4: g.press(KEY_V)
		g.refresh()
		scene.sync_world(0, true)
		for i in 4: await RenderingServer.frame_post_draw
		var name := "shop" if site == 1 else "pier-night-rain"
		await shot(name + "-park", 0)
		g.press(KEY_X)
		await shot(name + "-reverse", 0.215)
		g.press(KEY_I)
		await shot(name + "-off", 0)
		g.press(KEY_I)
		g.press(KEY_X)
		await shot(name + "-drive", 0)
		await moving(name + "-backing", -1, 12)
		check(g.speed < 0 and g.gear == "R", "Backing " + name)
		g.press(KEY_C)
		await moving(name + "-exterior", 1, 16)
		check(g.speed > 0 and g.gear == "D", "Drive " + name)
		for i in 3: g.press(KEY_C)
		await shot(name + "-return", 0)
		await moving(name + "-forward", 1, 6)
	FileAccess.open(output.path_join("mirrors.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	quit(1 if failed else 0)

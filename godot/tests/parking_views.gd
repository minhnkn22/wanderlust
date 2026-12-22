extends SceneTree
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


func stats() -> Dictionary:
	return {
		"calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	}


# Project independently from the actual mounted camera. Check both arms
# of every rung in the first panel image after the change of pose.
func guides(panel: Image, id: String):
	var p = scene.panel.parking
	var optics: Dictionary = g.route.vehicle.parking
	var center := Vector3(optics.center[0], optics.center[1], optics.center[2])
	var relative: Transform3D = g.car.global_transform.affine_inverse() * p.lens.global_transform
	check(relative.origin.distance_to(center) < 0.001, "Tailgate location")
	var axis := Vector3(0, sin(optics.tilt), cos(optics.tilt))
	check((-relative.basis.z).distance_to(axis) < 0.0001, "Tailgate axis")
	var curvature := tan(g.wheel_angle) / float(optics.wheelbase)
	var offsets := []
	for distance in [1, 2, 3]:
		var d: float = distance + 0.8
		var shift := -curvature * d * d / (1 + sqrt(1 - curvature * curvature * d * d))
		offsets.append(snappedf(shift, 0.001))
		for side in [-1, 1]:
			var ground := Vector3(center.x + side * 0.84 + shift, 0, center.z + distance)
			var uv: Vector2 = p.lens.unproject_position(g.car.to_global(ground)) / Vector2(p.feed.size)
			var at: Vector2 = p.position + Vector2(1 - uv.x, uv.y) * p.size
			var c := panel.get_pixelv(Vector2i(at))
			var dye := Color(1, 0.08, 0.04) if distance == 1 else Color(1, 0.94, 0.79)
			check(absf(c.r - dye.r) < .12 and absf(c.g - dye.g) < .12 and absf(c.b - dye.b) < .12,
				"%s rung %d at %s got %s" % [id, distance, at, c])
	report[id].offset_m = offsets

	# Compare asymmetric scenery above the guides to both possible UVs.
	var raw: Image = p.feed.get_texture().get_image()
	var mirrored := 0.0
	var normal := 0.0
	for x in range(10, 475, 4):
		for y in range(8, 112, 4):
			var c := panel.get_pixelv(Vector2i(p.position) + Vector2i(x, y)).get_luminance()
			var at := Vector2i((Vector2(x, y) + Vector2.ONE * .5) / p.size * Vector2(raw.get_size()))
			normal += absf(c - raw.get_pixelv(at).get_luminance())
			mirrored += absf(c - raw.get_pixel(raw.get_width() - at.x - 1, at.y).get_luminance())
	check(mirrored < normal * .5, "Mirror direction " + id)
	report[id].mirror_error_ratio = snappedf(mirrored / maxf(.001, normal), .001)


func shot(id: String, cut := true) -> Image:
	g.refresh()
	scene.sync_world(DT, cut)
	await RenderingServer.frame_post_draw
	report[id] = stats()
	report[id].merge({"gear": g.gear, "angle": g.wheel_angle, "station": g.station})
	var panel: Image = scene.panel.get_viewport().get_texture().get_image()
	check(panel.save_jpg(output.path_join(id+".jpg"), .94) == OK, "panel")
	if id.ends_with("-left"):
		check(root.get_texture().get_image().save_jpg(output.path_join(id+"-seat.jpg"), .88) == OK, "seat")
	if g.gear == "R":
		guides(panel, id)
	print(id, " ", report[id])
	return panel


func ticks(id: String, expected: int, pedal := 0.0):
	var requests := 0
	var calls := []
	var p = scene.panel.parking
	for i in 12:
		if pedal: g.step(DT, pedal)
		g.refresh()
		scene.sync_world(DT, false)
		# The node caches the last setting. Read the server's live mode,
		# which resets after each one-shot draw.
		if RenderingServer.viewport_get_update_mode(p.feed.get_viewport_rid()) == RenderingServer.VIEWPORT_UPDATE_ONCE:
			requests += 1
		await RenderingServer.frame_post_draw
		calls.append(stats().calls)
	report[id] = {"requests": requests, "draw_calls": calls}
	print(id, " ", report[id])
	check(requests == expected, "Cadence " + id)


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	output = args[1]
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	g = scene.game
	if not g.capture:
		quit(1)
		return
	for index in [1, 4]:
		g.preset(index)
		g.driving = true
		g.view = 1
		g.yaw = 0
		g.pitch = 0
		g.hour = 11.0
		g.refresh()
		var name := "shop" if index == 1 else "pier"
		scene.sync_world(0, true)
		for i in 4: await RenderingServer.frame_post_draw
		var before := await shot(name+"-map")
		if index == 1: check(not scene.panel.parking, "Lazy target")
		g.press(KEY_X)
		var straight := await shot(name+"-straight", false)
		var instruments := Rect2i(0, 45, 264, 350)
		check(before.get_region(instruments).get_data() == straight.get_region(instruments).get_data(), "Speed and instruments")
		await ticks(name+"-active", 3)
		# Compare before advancing the simulation. Reprojecting station
		# even at rest can change antialiasing at the edge of the road.
		g.press(KEY_X)
		var after := await shot(name+"-return", false)
		var map := Rect2i(285, 10, 465, 380)
		check(before.get_region(map).get_data() == after.get_region(map).get_data(), "Map restored")
		g.press(KEY_X)
		for i in 6: g.step(DT, 0, -1)
		check(g.wheel_angle > 0, "A")
		await shot(name+"-left")
		for i in 5: g.step(DT, 0, 1)
		check(g.wheel_angle < 0, "D")
		await shot(name+"-right")
		g.press(KEY_X)
		for i in 5: g.step(DT, 1)
		check(g.speed > 0 and g.gear == "D", "Forward")
		await ticks(name+"-forward", 0, 1.0)
		for i in 22: g.step(DT, -1)
		check(g.gear == "R" and g.speed < 0, "Pedal reverse")
		await shot(name+"-pedal", false)
		g.press(KEY_C)
		await ticks(name+"-exterior", 0)
		check(not scene.panel.parking.visible, "Hidden feed")
		for i in 4: g.step(DT, -1, -1)
		for i in 3: g.press(KEY_C)
		await shot(name+"-cut", false)
		for i in 20: g.step(DT, 1)
		check(g.gear == "D", "Pedal exit")
		await shot(name+"-drive", false)
	FileAccess.open(output.path_join("parking.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	quit(1 if failed else 0)

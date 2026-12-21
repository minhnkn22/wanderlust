extends SceneTree
# One fresh process per site/light so every timing run allocates its own tailgate.
const DT := 1.0 / 60
const BACK := 144
var scene
var g
var output: String
var pier: bool
var wet: bool
var post: Vector3
var tick := 0
var report := {}
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error(label)


func reset():
	g.preset(4 if pier else 1)
	g.driving = true
	g.view = 1
	g.yaw = 0
	g.pitch = 0
	g.hour = 22.0 if wet else 11.0
	if wet: g.press(KEY_V)
	# r61 lamp shaft centre in preset coordinates, or the far pump bollard
	# from src/services.js. Both landmarks stay fixed throughout the drive.
	post = g.car.to_global(Vector3(1.023, 0.65, 3.985)) if pier else (
		g.road.shop * Vector3(10.97, 0.65, g.route.shop.pumpZ + 1.45))
	g.car.translate_object_local(Vector3.FORWARD * 2.4)
	g.station = g.road.project(g.car.position, g.station)
	g.refresh()
	scene.sync_world(0, true)
	tick = 0


# Same signed S/W and A/D inputs as game._process. Coast between taps.
func drive():
	tick += 1
	var pedal := -1 if tick <= 15 or tick % 3 == 0 else 0
	var side := 0
	if tick >= 48 and tick < 55: side = -1
	if tick >= 88 and tick < 95: side = 1
	g.step(DT, pedal if tick <= BACK else 1, side)
	g.refresh()


func summary(values: Array) -> Dictionary:
	values.sort()
	var n := values.size()
	if not n: return {}
	return {"n": n, "median": values[(n-1)/2], "p95": values[ceili(n*.95)-1], "max": values.back()}


func cost() -> Array:
	return [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	]


# No readbacks or file writes during timing. Leave main._process and mirrors on
# their normal clock. Only the captured game's keyboard polling is replaced.
func timing():
	reset()
	for i in 45: await RenderingServer.frame_post_draw
	check(not scene.panel.parking, "Expected a fresh target")
	var start: Vector3 = g.car.position
	var moving := []
	var minimum := 0.0
	var compiles := RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW
	var before := RenderingServer.get_rendering_info(compiles)
	var last := Time.get_ticks_usec()
	physics_frame.connect(drive)
	while tick < BACK:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var ms := (now-last)/1000.0
		last = now
		if tick == 0: continue
		check(g.gear == "R" and g.speed < 0 and scene.panel.parking.visible, "Backing")
		minimum = minf(minimum, g.speed)
		if not report.has("activation_ms"):
			report.activation_ms = ms
			report.activation_tick = tick
			report.activation_cost = cost()
			report.activation_draw_compiles = RenderingServer.get_rendering_info(compiles) - before
		else:
			moving.append(ms)
	report.back_m = start.distance_to(g.car.position)
	report.min_mps = minimum
	check(report.back_m > 2.5 and report.back_m < 2.65, "Reverse distance")
	check(moving.size() > 0, "Missing moving intervals")
	report.moving_ms = summary(moving)
	var braking: Vector3 = g.car.position
	var forward := []
	while tick < BACK + 45:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if g.speed > 0:
			check(g.gear == "D" and not scene.panel.parking.visible, "Forward")
			forward.append((now-last)/1000.0)
		last = now
	physics_frame.disconnect(drive)
	report.forward_ms = summary(forward)
	report.net_forward_m = (braking - g.car.position).dot(g.car.basis.z)
	check(g.speed > 0 and report.net_forward_m > .5, "Forward motion")


func project(world: Vector3) -> Vector2i:
	var p = scene.panel.parking
	var uv: Vector2 = p.lens.unproject_position(world) / Vector2(p.feed.size)
	return Vector2i(p.position + Vector2(1-uv.x, uv.y) * p.size)


func panel_image() -> Image:
	return scene.panel.get_viewport().get_texture().get_image()


func save(panel: Image, id: String):
	check(panel.save_jpg(output.path_join(id+".jpg"), .95) == OK, "Save " + id)


func ground(panel: Image) -> Dictionary:
	# Between the rails, away from text, guides and sky. Display codes, not lux.
	var total := 0.0
	var squares := 0.0
	for y in range(255, 355):
		for x in range(470, 570):
			var value := panel.get_pixel(x, y).get_luminance() * 255
			total += value
			squares += value * value
	var mean := total / 10000
	return {"mean":mean, "sd":sqrt(maxf(0, squares / 10000 - mean * mean))}


func compare_light(panel: Image, at: Vector2i, rungs: Array):
	# Recompose the exact same texture with neutral gain. No new world draw
	# in the feed, so precipitation and headlight motion cannot bias the pair.
	var material = scene.panel.parking.material
	var night: float = material.get_shader_parameter("night")
	check(is_equal_approx(night, float(wet)), "Night fade")
	material.set_shader_parameter("night", 0.0)
	scene.panel.get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var reference := panel_image()
	report.panel_only_cost = cost()
	material.set_shader_parameter("night", night)
	# Repeat without changing pose or requesting mirrors. This time the
	# same panel draw also refreshes the 480 x 320 world view.
	scene.panel.parking.feed.render_target_update_mode = SubViewport.UPDATE_ONCE
	scene.panel.get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	report.panel_and_feed_cost = cost()
	check(report.panel_and_feed_cost[0] > report.panel_only_cost[0], "Missing tailgate draws")
	if not wet:
		check(panel.get_data() == reference.get_data(), "Daylight changed")
		return
	save(reference, "neutral")
	var instruments := Rect2i(0,0,270,470)
	check(panel.get_region(instruments).get_data() == reference.get_region(instruments).get_data(), "Instrument tint")
	for point in rungs:
		check(panel.get_pixelv(point) == reference.get_pixelv(point), "Guide tint")
	report.neutral = {"ground":ground(reference), "post_rgb":reference.get_pixelv(at).to_html(false)}
	report.near.ground = ground(panel)
	if pier:
		check(report.near.ground.sd > 2 * report.neutral.ground.sd, "Pavement texture")
		check(panel.get_pixelv(at).get_luminance() > 2 * reference.get_pixelv(at).get_luminance(), "Post detail")


func inspect_frame(id: String):
	var panel := panel_image()
	var optics: Dictionary = g.route.vehicle.parking
	var p = scene.panel.parking
	var relative: Transform3D = g.car.global_transform.affine_inverse() * p.lens.global_transform
	var center := Vector3(optics.center[0], optics.center[1], optics.center[2])
	check(relative.origin.distance_to(center) < .001, "Tailgate moved")
	var k := tan(g.wheel_angle) / float(optics.wheelbase)
	var colors := []
	var rungs := []
	for distance in [1, 2, 3]:
		var d: float = distance + .8
		var shift := -k*d*d/(1+sqrt(1-k*k*d*d))
		for side in [-1, 1]:
			var ground := Vector3(center.x + side*.84 + shift, 0, center.z + distance)
			var pixel := project(g.car.to_global(ground))
			rungs.append(pixel)
			var c := panel.get_pixelv(pixel)
			var dye := Color(1,.08,.04) if distance == 1 else Color(1,.94,.79)
			check(absf(c.r-dye.r)<.12 and absf(c.g-dye.g)<.12 and absf(c.b-dye.b)<.12, id+" rung")
			colors.append(c.to_html(false))
	# On the left lock the pump masks the bollard centre. Sample 4 cm
	# toward image left on the mirrored feed, halfway inside its 8 cm radius.
	var probe: Vector3 = post
	if not pier and id == "left":
		probe += p.lens.global_basis.x * .04
	var at := project(probe)
	var c := panel.get_pixelv(at)
	report[id] = {"tick":tick, "mps":g.speed, "station":g.station, "angle":g.wheel_angle,
		"post_px":[at.x,at.y], "post_rgb":c.to_html(false), "rungs":colors, "cost":cost()}
	if pier:
		# Sample across the shaft, well above the guides. Check the projected
		# post is distinct from the pavement on its left even on first draw.
		var beside := project(post - g.car.basis.x * .18)
		check(absf(c.get_luminance()-panel.get_pixelv(beside).get_luminance()) > .012, "Post edge "+id)
		if id == "near":
			var foot: Vector3 = g.car.to_local(post)
			foot.y = 0
			var rail := project(g.car.to_global(Vector3(.99,0,foot.z)))
			report.near.post_from_rail_m = foot.x - .99
			check(absf(foot.x-.99) < .1 and panel.get_pixelv(rail).r > .9, "Rail at lamp base")
	elif id != "entry":
		# The pump occludes the far yellow bollard at entry.
		check(c.r > c.g and c.g > 2*c.b, "Bollard "+id)
	save(panel, id)
	if id == "near": await compare_light(panel, at, rungs)


# Replay one tick per draw to compare identical poses and the very first image.
func replay():
	scene.set_process(false)
	scene.panel.parking.free()
	scene.panel.parking = null
	reset()
	for i in 5: await RenderingServer.frame_post_draw
	var before := panel_image()
	var shots := {1:"entry", 53:"left", 93:"right", 141:"near"}
	var refreshes := 0
	var returned := false
	while tick < BACK+22:
		drive()
		scene.sync_world(DT, false)
		var p = scene.panel.parking
		var request := RenderingServer.viewport_get_update_mode(p.feed.get_viewport_rid()) == RenderingServer.VIEWPORT_UPDATE_ONCE
		if request: refreshes += 1
		await RenderingServer.frame_post_draw
		if tick <= BACK:
			check(g.speed < 0 and g.gear == "R" and request == (tick%4 == 1), "Reverse cadence")
			if shots.has(tick):
				await inspect_frame(shots[tick])
			if tick == 1:
				var instruments := Rect2i(0,45,264,350)
				check(before.get_region(instruments).get_data() == panel_image().get_region(instruments).get_data(), "Instruments")
		elif g.gear == "D":
			check(not p.visible and not request, "Feed in drive")
			if not returned:
				returned = true
				var after := panel_image()
				report.map_cost = cost()
				report.map_tick = tick
				save(after,"map")
				# Force a clean map redraw at this exact station for comparison.
				scene.panel.last_key.clear()
				scene.panel.update_panel(g, true, 0, false)
				await RenderingServer.frame_post_draw
				var map := Rect2i(275,70,489,326)
				check(after.get_region(map).get_data() == panel_image().get_region(map).get_data(), "Stale map")
				check(after.get_pixel(502,205).is_equal_approx(scene.panel.accent), "Map marker")
	report.refreshes = refreshes
	check(returned and g.speed > 0 and report.left.angle > 0 and report.right.angle < 0, "Pedals and steering")


func run():
	var args := OS.get_cmdline_user_args()
	if args.size()!=4 or args[0]!="--capture-trial" or not DirAccess.dir_exists_absolute(args[1]) \
			or args[2] not in ["shop","pier"] or args[3] not in ["day","rain"]:
		quit(1)
		return
	output = args[1]
	pier = args[2]=="pier"
	wet = args[3]=="rain"
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	g = scene.game
	if not g.capture or Engine.physics_ticks_per_second != 60:
		quit(1)
		return
	report = {"site":args[2], "light":args[3], "viewport":str(root.size)}
	await timing()
	await replay()
	report.passed = not failed
	print(JSON.stringify(report))
	FileAccess.open(output.path_join("motion.json"), FileAccess.WRITE).store_string(JSON.stringify(report,"  ")+"\n")
	scene.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)

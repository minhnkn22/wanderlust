extends SceneTree
## Those who have packs (CAST.md), photographed in the game. The pictures show private people: OUT must lie outside the repository.
## WANDERLUST_CAST=... godot --path game --rendering-method gl_compatibility --script ../tests/cast_views.gd -- OUT [cafe] [hotel] [faces] [body] [cost] [hour=8.5]
## "cost" needs no packs: run it with and without them and compare what the people of the café take.
const Cast := preload("res://story/cast.gd")
const DT := 1.0 / 60.0
const VENUE := "sm/bubueys"
var game
var out := ""
var hour := 8.5


func _initialize() -> void: run.call_deferred()


func _on(seconds: float) -> void:
	for i in roundi(seconds / DT): game._process(DT)


func _picture(label: String) -> void:
	for i in 2: await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg(out.path_join(label + ".jpg"), 0.92)
	print("%s: %d draws" % [label, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


# What a place asked for comes over some frames.
func _until(ready: Callable) -> bool:
	for i in 600:
		if ready.call(): return true
		game._process(DT)
		await process_frame
	return ready.call()


func run() -> void:
	create_timer(150.0).timeout.connect(func(): printerr("CAST VIEWS: too long"); quit(1))
	var args := OS.get_cmdline_user_args()
	out = args[0]
	for a in args: if a.begins_with("hour="): hour = float(a.get_slice("=", 1))
	root.size = Vector2i(1280, 720)
	game = load("res://story.tscn").instantiate()
	game.saves = OS.get_cache_dir().path_join("cast_%d" % Time.get_ticks_usec())
	root.add_child(game)
	# Places look for the sun in the scene of now.
	current_scene = game
	game.set_process(false)
	game.journey.skip_opening()
	game.journey.hour = hour
	if "cafe" in args: await _cafe()
	if "hotel" in args: await _hotel()
	if "faces" in args: await _faces()
	if "body" in args: await _body()
	if "cost" in args: await _cost()
	game.free()
	for i in 2: await process_frame
	quit()


func _cafe() -> void:
	game.hud.visible = false
	game._place_in_town(VENUE, Vector3.INF)
	var place = game.shells[VENUE].root
	game.walker.place(game.venue_anchor(VENUE, "order"))
	if not await _until(func(): return place.close.size() >= 5): print("only ", place.close.size(), " of them came")
	_on(1.0)
	var eye := Camera3D.new()
	eye.near = 0.05
	root.add_child(eye)
	eye.make_current()
	for one: Node3D in place.close:
		var face: Vector3 = one.to_global(one.eye_point())
		var ahead: Vector3 = -one.global_basis.z
		for far: float in [1.5, 4.0]:
			eye.fov = 34.0
			var side := 0.35
			# From where nobody else stands in the way.
			for turn: float in [0.35, -0.35, 0.8, -0.8, 1.3, -1.3]:
				var to := ahead.rotated(Vector3.UP, turn)
				if place.close.all(func(other): return other == one or Geometry3D.get_closest_point_to_segment(other.to_global(other.eye_point()), face, face + to * (far + 0.8)).distance_to(other.to_global(other.eye_point())) > 0.7):
					side = turn
					break
			eye.look_at_from_position(face + ahead.rotated(Vector3.UP, side) * far + Vector3.UP * 0.06, face - Vector3.UP * (0.12 if far < 2.0 else 0.5))
			# The eye gets used to where the camera is, and the lamps of a room burn for who is in it.
			game.walker.place(Vector3(eye.global_position.x, one.global_position.y, eye.global_position.z))
			_on(0.5)
			game.you.visible = false
			eye.make_current()
			for i in 90: place._mind(DT, eye)
			await _picture("%s_%d" % [one.name, roundi(far * 10)])
	eye.free()


# At the desk, from where one checks in and from the door.
func _hotel() -> void:
	game.hud.visible = false
	game._travel("sf_bush", "", Vector3.INF, false, "sf/golden-gate")
	if not await _until(func(): return game.shells.has("sf/golden-gate") and game.shells["sf/golden-gate"].root != null and not game._travelling): print("no way to San Francisco")
	game.walker.place(game.venue_anchor("sf/golden-gate", "checkin"))
	_on(1.0)
	var place = game.shells["sf/golden-gate"].root
	if not await _until(func(): return place.staff != null): print("nobody came")
	var eye := Camera3D.new()
	eye.near = 0.05
	root.add_child(eye)
	for view: Array in [["staff_15", Vector3(2.2, 1.62, 5.95), 1.5, 34.0], ["staff_40", Vector3(3.3, 1.62, 3.6), 1.3, 40.0]]:
		game.walker.place(place.at(view[1] * Vector3(1, 0, 1)))
		_on(0.5)
		game.you.visible = false
		eye.fov = view[3]
		eye.make_current()
		eye.look_at_from_position(place.at(view[1]), place.at(Vector3(1.9, view[2], 7.45)))
		for i in 90: place._mind_staff(DT, eye.global_position)
		await _picture(view[0])
	eye.free()


func _faces() -> void:
	var t = game.traveller
	t.page = true
	_on(1.0)
	if not t.open: t.run("open")
	if not t.open: print("the screen did not open")
	for one: Dictionary in Cast.faces():
		for command in ["here", "who:" + one.of, "face:" + one.who]: game._run_page_cmd("traveller:" + command)
		await _until(func(): return Cast.worn(game.you) == one.who)
		_on(0.4)
		await _picture("screen_" + one.who)
	game._run_page_cmd("traveller:surprise")
	await _until(func(): return Cast.worn(game.you) == t.face)
	_on(0.4)
	await _picture("screen_surprise")
	# The whole screen again with other skins and hair than their own.
	for look: String in ["{\"skin\":\"deep\",\"hair\":\"black\"}", "{\"skin\":\"fair\",\"hair\":\"blonde\"}"]:
		game._run_page_cmd("traveller:look:" + look)
		_on(0.2)
		await _picture("screen_other_%d" % look.length())
	game._run_page_cmd("traveller:done")
	for i in 90:
		game._process(DT)
		await process_frame


# The traveller at table and at the wheel: the same moments as in serving_views.gd, by whoever has a face.
func _body() -> void:
	game.hud.visible = false
	if "pm" in OS.get_cmdline_user_args(): game._be("pm")
	await _until(func(): return Cast.worn(game.you) != "")
	game._place_in_town(VENUE, Vector3.INF)
	var place = game.shells[VENUE].root
	game.walker.place(game.venue_anchor(VENUE, "order"))
	game.act("order")
	game.walker.place(place.at(Vector3(3.12, 0.0, 1.48)))
	_on(0.15)
	game.act("use")
	_on(0.8)
	var bench: Transform3D = game.hands.chair.seat
	var rail := Transform3D(Basis(), bench * Vector3(1.05, 0.76, -0.68)).looking_at(bench * Vector3(0, 0.53, -0.15))
	for act: String in ["eat", "sip"]:
		game.act(act)
		for n in 30:
			_on(0.1)
			if n != 14: continue
			game.camera.global_transform = rail
			await _picture("own_" + act)
	game.act("use")
	game.ride.enter()
	game.ride.view = "seat"
	game.yaw = -0.31
	game.pitch = -0.4
	_on(1.0)
	await _picture("own_wheel")
	game.yaw = deg_to_rad(61.0)
	game.pitch = deg_to_rad(-24.0)
	_on(1.0)
	game.act("arm")
	_on(3.4)
	await _picture("own_arm")
	game.ride.view = "chase"
	game._show_you(0.0)
	var car: Transform3D = game.ride.car.global_transform
	game.camera.look_at_from_position(car * Vector3(-1.65, 1.46, -0.74), car * Vector3(-0.5, 1.06, -0.13))
	game.ride.show_at(0.0, game.camera, {"daylight": game.rig.day, "page": game.dash.page()})
	await _picture("own_sill")


# A frame at 1080p with the people of the café and without them, from where one orders and from the court. Both ways in turn, and of each the quarter
# that other programs disturbed least ends where the number is taken.
func _cost() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(1920, 1080)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	game.hud.visible = false
	game._place_in_town(VENUE, Vector3.INF)
	var place = game.shells[VENUE].root
	if Cast.here(): await _until(func(): return place.close.size() >= 5)
	var all: Array = place.close + place.people + place.guests
	var eye := Camera3D.new()
	eye.near = 0.05
	eye.fov = 62.0
	root.add_child(eye)
	for view: Array in [["order", Vector3(4.35, 1.6, 11.2), Vector3(6.55, 1.45, 11.2)], ["court", Vector3(4.2, 1.6, 0.9), Vector3(7.3, 1.1, -0.1)]]:
		game.walker.place(place.at(view[1] * Vector3(1, 0, 1)))
		_on(1.0)
		game.you.visible = false
		eye.make_current()
		eye.look_at_from_position(place.at(view[1]), place.at(view[2]))
		var took := {true: [], false: []}
		var parts := {true: [[], [], []], false: [[], [], []]}
		for turn in 16:
			var shown := turn % 2 == 0
			for one in all: one.visible = shown
			for i in 26:
				var from := Time.get_ticks_usec()
				if shown: place._mind(DT, eye)
				var minded := Time.get_ticks_usec()
				await process_frame
				if i < 6: continue
				took[shown].append((Time.get_ticks_usec() - from) / 1000.0)
				parts[shown][0].append((minded - from) / 1000.0)
				parts[shown][1].append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
				parts[shown][2].append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		for shown: bool in took:
			took[shown].sort()
			for list: Array in parts[shown]: list.sort()
		var part := func(k: int) -> float: return parts[true][k][parts[true][k].size() / 4] - parts[false][k][parts[false][k].size() / 4]
		print("     %s: script %.2f ms, drawing calls %.2f ms, graphics chip %.2f ms (whole picture %.2f)" % [view[0], part.call(0), part.call(1), part.call(2), parts[true][2][parts[true][2].size() / 4]])
		var seen := all.filter(func(one): return eye.is_position_in_frustum(one.global_position + Vector3.UP * 1.3))
		print("COST %s %s at 1080p: %d of %d people in the picture, %.2f ms with them, %.2f ms without, %.2f ms for them" % [view[0], "close" if Cast.here() else "plain", seen.size(), all.size(),
			took[true][took[true].size() / 4], took[false][took[false].size() / 4], took[true][took[true].size() / 4] - took[false][took[false].size() / 4]])
		for one in all: one.visible = true
		await _picture("cost_" + view[0])
	eye.free()

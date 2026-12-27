extends Node3D
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
const DensePanel = preload("res://addons/anka_world/display/panel.gd")
var offscreen_capture := false
const FrameLab = preload("res://addons/anka_world/lab/frame.gd")
const DATA = "res://data/"
var scenery = preload("res://scenery.gd").new()
var lead = preload("res://lead.gd").new()
var game
var people
var pacific
var capture := false
var music := preload("music.gd").new()
var cabin
# The view is from the driver's seat.
var in_cabin := false
const ADAPTED := 2.0
# The pavement against the lanes of the road, and the gutter against the pavement: medians of 2.3 km in the photograph of January 2025.
const PAVEMENT := Color(1.86, 1.8, 1.66)
const GUTTER := 0.61
# The car's own working parts, all Atum World's. Where each one sits stands in the car's sheet.
var windshield := preload("res://addons/anka_world/vehicles/glass_rain.gd").new()
var vehicle_lights := preload("res://addons/anka_world/vehicles/lights.gd").new()
var mirrors := preload("res://addons/anka_world/vehicles/mirrors.gd").new()
var photo := preload("res://addons/anka_world/interface/photo.gd").new()
var car_model
const Surroundings := preload("res://addons/anka_world/vehicles/surroundings.gd")
# What the paint mirrors. Absent in the lighter tier, which keeps the sky.
var surroundings: ReflectionProbe
var apartment := preload("home_view.gd").new()
var forecourt := preload("forecourt.gd").new()
var boulders := preload("boulders.gd").new()
var lot
var kerbside
# Pier benches, lamps and boats. Absent in builds without their data.
var waterfront
# Who is on the beach. Absent in builds without their data.
var beachgoers
var signals
var tracks := preload("sand_tracks.gd").new()
var last_eye: Vector3
var panel
# The other cars on the road, whole ones from godot/vehicles. flow.gd moves them.
var road_cars := preload("res://addons/anka_world/streets/fleet.gd").new()
var veil := ColorRect.new()
# A game being played starts with the curtain closed, until the car has
# something to reflect. Tools that load this scene see straight in.
var opening := 0.0
# What the curtain says when the road takes its time (scenery.gd, late files).
var excuse := Label.new()
var waited := 0.0
var drawn := 0
const FIRST_LOOK := 14
const PEOPLE := "res://data/people"
var _asked_people := false
# Browser occasion-based shader preparation (ahead.js).
var _ahead_at := ""
var _ahead_soon := {}
var _ahead_ready_cache := {}
var _ahead_moved := false
var _shown_hour := NAN
var _shown_rain := NAN
var _shown_view := -1
var _ahead_hold_since := 0
var _ahead_hold_key := ""
var _ahead_seen := false

func _ready():
	if OS.has_feature("web") and FileAccess.file_exists("/boot.pck"):
		ProjectSettings.load_resource_pack("/boot.pck", false)
	var args = OS.get_cmdline_user_args()
	capture = args.has("--capture")
	offscreen_capture = capture and args.has("--offscreen")
	# The default filter leaves its sampling pattern on skin at the edge of
	# the sun. One step up costs 0.1 to 0.3 ms on an M2.
	if not args.has("--economy") and RenderingServer.get_current_rendering_method() == "forward_plus":
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	# Four samples keep plank gaps, wires and lane lines whole. Economy makes
	# do with two, and smooths what is left like everyone else.
	if args.has("--economy"): get_window().msaa_3d = Viewport.MSAA_2X
	# The player's window uses every pixel of a Retina panel. Captures and
	# trials keep the size they ask for, so their pictures stay comparable.
	if not capture and not args.has("--capture-trial"):
		DensePanel.fit(get_window(), Vector2i(1280, 720))
		print("Window ", get_window().size, " pixels, 3D at ", get_window().scaling_3d_scale, " with mode ", get_window().scaling_3d_mode)
	if offscreen_capture:
		# Wait until the scene tree is ready before changing viewport.
		await get_tree().process_frame
		var target := CaptureLab.attach(get_tree().root)
		reparent(target, false)
	add_child(lead)
	add_child(scenery)
	if not capture: scenery.begins = load("res://game.gd").last_seen()
	scenery.setup()
	game = load("res://game.gd").new()
	add_child(game)
	game.capture = capture
	game.setup(JSON.parse_string(FileAccess.get_file_as_string(DATA+"route.json")))
	game.road_is_here = func():
		var ready_road: bool = scenery.ready_near(game.camera.global_position, 150.0)
		if OS.has_feature("web") and not capture:
			var needed := _ahead_needed(game.hour, game.rain, game.driving, game.driver_view)
			var pending := _ahead_pending(needed)
			if pending > 0 and (opening > 0.0 or not ready_road or pending > 120):
				_ahead_ask(needed, true)
				return false
		return ready_road
	game.camera.set_cull_mask_value(4,false)
	setup_photo()
	var away := preload("res://addons/anka_world/interface/away.gd").new()
	add_child(away)
	away.left.connect(game.leave)
	game.camera.far = 2200.
	game.camera.near = .035
	pacific = load("res://pacific.gd").new()
	add_child(pacific)
	pacific.data_path = DATA+"pacific.bin"
	pacific.setup()
	game.road.shelter.bind(pacific.rain_material)
	if ResourceLoader.exists("res://waterfront.gd") and load("res://waterfront.gd").available():
		waterfront = load("res://waterfront.gd").new()
		add_child(waterfront)
		waterfront.setup(scenery, game.road)
	add_child(music)
	scenery.station_lighting()
	add_child(forecourt)
	forecourt.setup(scenery, scenery.world.stations)
	add_child(apartment)
	apartment.setup(game.road.home)
	# Below the display, so the notice stays readable in the dark.
	var curtain := CanvasLayer.new()
	curtain.layer = 0
	veil.color = Color(0.02, 0.025, 0.03, 0.0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.add_child(veil)
	excuse.set_anchors_preset(Control.PRESET_FULL_RECT)
	excuse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	excuse.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	excuse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	excuse.visible = false
	curtain.add_child(excuse)
	add_child(curtain)
	add_child(foley)
	foley.setup(pacific.sound,game)
	car_model = scenery.model("vehicle")
	game.car.add_child(car_model)
	if not OS.get_cmdline_user_args().has("--economy"):
		surroundings = Surroundings.new()
		game.car.add_child(surroundings)
		surroundings.setup(Vector3(2.0, 1.6, 4.8), Vector3(0, 0.8, 0))
	cabin = scenery.cabin
	var plan: Dictionary = scenery.bodywork.sheet
	game.car.add_child(vehicle_lights)
	vehicle_lights.setup(plan.lights)
	car_model.add_child(windshield)
	windshield.setup(scenery.bodywork, plan.cabin.windscreen, plan.cabin.rain)
	Surroundings.adopt(windshield)
	setup_screen(plan.cabin.display)
	add_child(mirrors)
	if scenery.lean: mirrors.every = 3
	mirrors.setup(scenery.bodywork, plan.cabin.mirrors, 320, 300.0 if scenery.lean else 650.0)
	add_child(road_cars)
	var plates: Dictionary = road_cars.plates("res://data")
	var kinds: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/malibu_traffic.json")).cars
	road_cars.dress(kinds.map(func(row): return {"folder": "res://data/cars/" + row.car, "paints": [row.pigment], "driver": "res://data/drivers/" + row.driver}.merged(plates)), on_the_road())
	lot = game.road.lot
	for ground in game.road.lots:
		ground.reparent(self)
		ground.setup(scenery, kinds, plates)
	if game.road.kerbs: _lay_kerbs()
	if game.lights.data:
		signals = load("res://signals.gd").new()
		add_child(signals)
		signals.setup(scenery, game.road, game.lights)
	kerbside = game.road.kerbside
	kerbside.reach = 520.0
	kerbside.plain = 60.0
	add_child(kerbside)
	kerbside.draw(plates)
	game.resumed.connect(road_cars.settle)
	game.hud.thanks.text = "Cars on the road: %s. Links and all other credits are in NOTICES.txt, which came with the game" % road_cars.credits(false).replace("\n", "  ·  ")
	if ResourceLoader.exists("res://people.gd"):
		people = load("res://people.gd").new()
		add_child(people)
		people.landscape = scenery.landscape
		people.fittings = scenery.fittings
		people.setup(game)
	scenery.forget()
	if capture:
		await capture_all(args[args.find("--capture")+1])
	else:
		opening = 1.0 if get_tree().current_scene == self else 0.0
		sync_world(.016,true)
	# All read-once startup data (cars, trees, boulders, walls, crew, audio/ocean packs) is now in memory; drop /boot.pck from Emscripten MEMFS.
	if OS.has_feature("web") and FileAccess.file_exists("/boot.pck"):
		var f := FileAccess.open("/boot.pck", FileAccess.WRITE)
		if f: f.close()
		DirAccess.remove_absolute("/boot.pck")

# Those who cross the road, and those on the beach and the pier.
func _people_come(gently: bool):
	if signals and not capture: await signals.people(gently)
	if ResourceLoader.exists("res://beachgoers.gd") and load("res://beachgoers.gd").available():
		beachgoers = load("res://beachgoers.gd").new()
		add_child(beachgoers)
		await beachgoers.setup(scenery, game.road, boulders.solids, gently)
		game.bystanders = beachgoers
	# Once crossings and beachgoers are built, their meshes and textures are cached; drop the temporary pack from browser MEMFS.
	if OS.has_feature("web"): scenery.later.drop_pack(PEOPLE)

func _lay_kerbs():
	var kerbs = game.road.kerbs
	kerbs.finish = {"colour": lot.shaded(PAVEMENT), "tones": Vector3(GUTTER, 0.92, 1.0), "scan": {"grain": scenery.texture("brushed_concrete_diff.webp"), "metres": 1.6}, "strength": 0.6}
	kerbs.draw()
	kerbs.reparent(self)
	if scenery.landscape == null: return
	scenery.landscape.bind(kerbs.material)
	for node in kerbs.get_children():
		scenery.landscape.add_mesh(node.mesh, Transform3D(), scenery.landscape.GROUND)
		if scenery.flora and scenery.flora.cover: scenery.flora.cover.add_blocker(node.mesh, Transform3D())

func _unhandled_key_input(event):
	if capture or not event.pressed or event.echo or game.waiting: return
	match event.keycode:
		KEY_N:
			game.flow.density = (game.flow.density+1)%3
			game.flow.place(game)
			road_cars.settle()

func _process(delta):
	drawn += 1
	_wait_for_the_road(delta)
	if not capture and game != null:
		pacific.set_muted(game.muted or game.paused or game.waiting)
		music.sync(game.music_track, game.music_volume, game.paused or game.music_paused, game.muted)
		foley.hush(pacific.sound.muted)
		if game.is_waiting():
			# Nothing moves until one can see it. What is to be seen goes on coming.
			scenery.stream(game.camera.global_position, false, true)
		elif not game.paused:
			sync_world(0.0001 if game.waiting else delta,false)
		elif panel and in_cabin:
			panel.update_panel(game, true, 0.0, false)

# At the start, after a jump, and when somebody drives faster than the road can come: the curtain is closed and the world stands still until what is near is there. An app has all of it.
func _wait_for_the_road(delta):
	if game == null or capture: return
	var was := opening
	var eye: Vector3 = game.camera.global_position
	game.waiting = game.is_waiting()
	if game.waiting:
		opening = 1.0
		waited += delta
	else:
		waited = 0.0
		if drawn > FIRST_LOOK: opening = maxf(0.0, opening - minf(delta, 0.05) / 0.6)
	game.veiled = opening > 0.5
	_draw_curtain()
	# The page can tell what one sees. The shaders that are wanted before the first picture come first on its list.
	if (was > 0.0) != (opening > 0.0) and OS.has_feature("web"):
		var first_open := opening == 0.0 and not _ahead_seen
		if first_open: _ahead_seen = true
		JavaScriptBridge.eval("window.curtain = '%s'%s" % (["shut", ""] if opening > 0.0 else ["open", "; window.atumAhead?.seen()" if first_open else ""]))
	# In a browser they come once one can see, a few in each frame: nobody of them is near the first stop.
	if opening == 0.0 and not _asked_people:
		_asked_people = true
		if not DirAccess.dir_exists_absolute(PEOPLE): scenery.later.bring(PEOPLE, _people_come.bind(true), 400.0)
	excuse.visible = waited > 1.5
	if excuse.visible: excuse.text = "The road does not come. Is the internet there?\nTrying again by itself." if scenery.trouble() else "The road is still coming …"

func _draw_curtain():
	veil.color.a = smoothstep(0.0, 1.0, maxf(game.recovery.veil, opening))

static func _ahead_record_tag(hour: float, rain: float, driving: bool, _driver_view: bool) -> String:
	var dark := hour >= 16.8 or hour <= 7.4
	if not driving:
		if rain > 0.01: return "foot_rain"
		if dark: return "foot_dark"
		return "foot"
	if rain > 0.01: return "rain"
	if dark: return "dark"
	return "drive"

static func _ahead_needed(hour: float, rain: float, driving: bool, _driver_view: bool) -> String:
	var dark := hour >= 16.8 or hour <= 7.4
	if not driving:
		if rain > 0.01: return "foot foot_dark foot_rain"
		if dark: return "foot foot_dark"
		return "foot"
	if rain > 0.01: return "dark rain"
	if dark: return "dark"
	return "drive"

func _ahead_pending(needed: String) -> int:
	if not OS.has_feature("web") or capture: return 0
	if _ahead_ready_cache.get(needed, false): return 0
	var n := int(JavaScriptBridge.eval("window.atumAhead ? atumAhead.pending('%s') : 0" % needed))
	if n == 0: _ahead_ready_cache[needed] = true
	return n

func _ahead_is_ready(needed: String) -> bool:
	return _ahead_pending(needed) == 0

func _ahead_ask(occ: String, urgent := false) -> void:
	if not OS.has_feature("web") or capture: return
	var level := 2 if urgent else 1
	var ask := PackedStringArray()
	for name in occ.split(" ", false):
		if name == "drive": continue
		if int(_ahead_soon.get(name, 0)) >= level: continue
		_ahead_soon[name] = level
		ask.append(name)
	if not ask.is_empty():
		JavaScriptBridge.eval("window.atumAhead?.soon('%s', %s)" % [" ".join(ask), "true" if urgent else "false"])

func _ahead_drop(occ: String) -> void:
	if not OS.has_feature("web") or capture or not _ahead_soon.get(occ, false): return
	_ahead_soon.erase(occ)
	for key in _ahead_ready_cache.keys():
		if occ in String(key).split(" "): _ahead_ready_cache.erase(key)
	JavaScriptBridge.eval("window.atumAhead?.over('%s')" % occ)

func _ahead_predict(shown_hour: float, shown_rain: float) -> void:
	var tag := _ahead_record_tag(game.hour, game.rain, game.driving, game.driver_view)
	if tag != _ahead_at:
		_ahead_at = tag
		JavaScriptBridge.eval("window.atumAhead?.at('%s')" % tag)
	var h: float = game.hour
	var sh: float = shown_hour if not is_nan(shown_hour) else h
	var sr: float = shown_rain if not is_nan(shown_rain) else game.rain
	var r: float = game.rain
	var want_dark: bool = h >= 15.5 or h <= 7.8 or r > 0.01
	var drop_dark: bool = h > 7.8 and h < 15.0 and sh > 7.8 and sh < 15.0 and r <= 0.01 and sr <= 0.01
	if game.driving and absf(game.speed) > 6.0: _ahead_moved = true
	var want_foot: bool = not game.driving or game.boarding != null or (_ahead_moved and (absf(game.speed) < 5.0 or game.gear == "P"))
	if game.driving:
		if want_dark: _ahead_ask("dark")
		elif drop_dark: _ahead_drop("dark")
		if r > 0.01: _ahead_ask("rain")
		elif sr <= 0.01: _ahead_drop("rain")
	if want_foot:
		_ahead_ask("foot")
		if want_dark: _ahead_ask("foot_dark")
		elif drop_dark: _ahead_drop("foot_dark")
		if r > 0.01: _ahead_ask("foot_rain")
		elif sr <= 0.01: _ahead_drop("foot_rain")
	elif game.driving and absf(game.speed) > 12.0:
		_ahead_drop("foot")
		_ahead_drop("foot_dark")
		_ahead_drop("foot_rain")

func sync_world(dt,instant):
	var holding_env := false
	var real_hour: float = game.hour
	var real_rain: float = game.rain
	var real_view: int = game.view
	if OS.has_feature("web") and not capture:
		if is_nan(_shown_hour):
			_shown_hour = real_hour
			_shown_rain = real_rain
			_shown_view = real_view
		var needed := _ahead_needed(real_hour, real_rain, game.driving, game.driver_view)
		if opening > 0.0:
			_ahead_predict(real_hour, real_rain)
			_shown_hour = real_hour
			_shown_rain = real_rain
			_shown_view = real_view
			_ahead_hold_since = 0
			_ahead_hold_key = ""
		elif not _ahead_is_ready(needed):
			_ahead_ask(needed, true)
			if _ahead_hold_since == 0 or _ahead_hold_key != needed:
				_ahead_hold_since = Time.get_ticks_msec()
				_ahead_hold_key = needed
			if Time.get_ticks_msec() - _ahead_hold_since < 20000:
				holding_env = true
				game.hour = _shown_hour
				game.rain = _shown_rain
				if game.driving and _shown_view >= 0 and _shown_view != real_view:
					game.view = _shown_view
					game.refresh()
			else:
				_shown_hour = real_hour
				_shown_rain = real_rain
				_shown_view = real_view
				_ahead_hold_since = 0
				_ahead_hold_key = ""
		else:
			_ahead_predict(_shown_hour, _shown_rain)
			_shown_hour = real_hour
			_shown_rain = real_rain
			_shown_view = real_view
			_ahead_hold_since = 0
			_ahead_hold_key = ""
	var eye = game.camera.global_position
	var cut: bool = instant or eye.distance_to(last_eye)>150.
	scenery.stream(eye,cut)
	if not boulders.is_inside_tree():
		# They lie on the ground that this has just brought.
		add_child(boulders)
		boulders.setup(scenery)
		if DirAccess.dir_exists_absolute(PEOPLE): _people_come(false)
		var words := OS.get_cmdline_user_args()
		if words.has("--write-soil"):
			preload("soil.gd").write(words[words.find("--write-soil") + 1])
			get_tree().quit()
	apartment.sync(game,dt,cut)
	last_eye = eye
	# F commits the destination immediately, but the camera stays at
	# the driver's eye while the arm comes back through the window.
	var withdrawing = game.boarding != null and game.boarding.cockpit and game.reach > 0
	in_cabin = game.driver_view or withdrawing
	# The body rides its springs. scenery.animate keeps the wheels down.
	car_model.transform = game.chassis.body()
	scenery.animate(game,dt)
	# The game steps its wipers with everything else that a save or a pause must hold.
	windshield.state = game.wipers
	windshield.follow(game.speed)
	windshield.show_at(in_cabin, game.rain)
	# Nothing has driven while the picture jumps, and after a long frame the game goes on by MAX_FRAME at most.
	road_cars.show_rows(on_the_road(), 0.0 if cut else minf(dt, game.MAX_FRAME), dt, game.camera, {"daylight": pacific.daylight, "rain": game.rain})
	_draw_curtain()
	lead.update_lead(game, scenery.bodywork.sheet, forecourt, dt, cut)
	forecourt.sync(scenery.night, game.rain, lead.post)
	boulders.weather(game.rain)
	for ground in game.road.lots: ground.sync(eye, game.rain, scenery.night)
	if game.road.kerbs: game.road.kerbs.weather(game.rain)
	# From behind the wheel one sees no difference beyond a few metres.
	var passing: bool = game.driving and absf(game.speed) > 3.0
	kerbside.near = 9.0 if passing else 14.0
	kerbside.whole = 3 if passing else 6
	if game.road.yards:
		game.road.yards.standing.near = kerbside.near
		game.road.yards.standing.whole = 1 if passing else 3
	kerbside.sync(eye)
	if beachgoers: beachgoers.sync(0.0 if cut else dt, game, cut)
	if signals: signals.sync(dt, game, cut, scenery.night)
	pacific.sound.shelter = game.road.shelter.amount(eye)
	pacific.sound.cabin = in_cabin
	pacific.room(in_cabin)
	pacific.sound.speed = abs(game.speed)
	pacific.sound.aperture = game.aperture
	pacific.sound.honking = game.honking
	pacific.sound.load = absf(game.thrust) / 4.0
	pacific.sound.night = 1.0 - pacific.daylight
	if scenery.station_light: pacific.rig.local_level = scenery.station_light.adapt(eye, dt, cut)
	pacific.update_world(game.camera,game.hour,game.rain)
	if waterfront: waterfront.sync(pacific, eye, game.rain, scenery.night, 1.0 if cut else dt)
	scenery.environment_sync(game.camera, pacific.rig, cut)
	scenery.bodywork.weather(game.rain)
	if surroundings: surroundings.sync(pacific.daylight, cut)
	# Regenerative braking lights the brake lamps too, from about a tenth of g.
	var slowing: bool = game.driving and game.gear != "P" and (game.thrust * signf(game.speed) < -1.0 or absf(game.speed) < 0.1)
	var awake: bool = game.driving or withdrawing
	var side: int = 2 if game.hazard else game.signal_side
	vehicle_lights.sync(scenery.bodywork, dt, awake, slowing, side, pacific.daylight, game.rain, game.lamp_mode, in_cabin)
	if side and vehicle_lights.ticking != (game.blink != 0): pacific.sound.tick(vehicle_lights.ticking)
	game.blink = side if vehicle_lights.ticking else 0
	if panel: panel.update_panel(game, in_cabin, dt, cut)
	scenery.breeze(pacific.clock,game.rain)
	scenery.facade.set_shader_parameter("windowSun", pacific.sun.global_basis.z)
	scenery.facade.set_shader_parameter("night", 1.0 - pacific.daylight)
	scenery.facade.set_shader_parameter("rain", game.rain)
	mirrors.dips = game.mirror_dip
	mirrors.sync(game.car.global_transform, game.camera, in_cabin, game.gear == "R", dt, cut or capture, pacific.daylight)
	var toward: Vector3 = game.car.global_basis.inverse() * pacific.sun.global_basis.z
	scenery.fittings.daylight(pacific.cabin_sky, pacific.cabin_sun, toward, pacific.sun.visible)
	# At the wheel the eye opens to the cabin; from the street it stays with the sun.
	scenery.fittings.adapt(ADAPTED if in_cabin else 1.0, 0.35 if in_cabin else 0.0)
	vehicle_lights.inside_glow(scenery.fittings, awake, pacific.daylight, panel.lightness() if panel else 0.0)
	if people:
		people.update_people(game,dt)
		people.indoors(awake, game.car.global_transform, pacific.cabin_sky, pacific.cabin_sun)
		# Keep the wearer's face in the mirror but out of their own view.
		var home_view: bool = game.first_person and game.road.home.close_camera(game.feet)
		people.player.body_mesh.layers=8 if home_view else 1
		for part in people.player.head:
			part.layers=8 if home_view else 1
			if home_view: part.visible=true

	# Sample the planted foot only after animation and leg adjustment.
	tracks.update(game,scenery.terrain,dt,people)
	if not capture: foley.update(game,people,apartment.door.position.x,dt)
	if holding_env:
		game.hour = real_hour
		game.rain = real_rain
		if game.view != real_view:
			game.view = real_view
			game.refresh()

var foley := preload("foley.gd").new()

# Save what the camera sees, without the panels, where photos live.
func setup_photo():
	add_child(photo)
	photo.folder = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Wanderlust")
	photo.saved.connect(func(_path): game.notify("Photo saved · Downloads" if OS.has_feature("web") else "Photo saved · Pictures, Wanderlust"))
	photo.failed.connect(func(_path): game.notify("Could not save the photo"))
	game.photographed.connect(take_photo)

func take_photo():
	if capture or game.posing: return
	game.posing = true
	await photo.take([game.hud])
	game.posing = false

func on_the_road() -> Array:
	var rows := []
	for i in game.traffic.size():
		var actor: Dictionary = game.flow.actors[i]
		var node: Node3D = game.traffic[i]
		rows.append({"id": i, "model": i, "at": node.transform, "v": actor.v, "turn": actor.blink, "away": not node.visible})
	return rows

func capture_all(dir):
	var views = JSON.parse_string(FileAccess.get_file_as_string(DATA+"views.json"))
	var output = {}
	var camera = game.camera
	for v in views:
		game.preset(v.preset)
		game.hour = v.hour
		game.rain = v.get("rain",0.)
		game.charging = v.get("charging",false)
		pacific.clock = v.get("time",4.)
		if v.has("car"):
			game.car.position = scenery.vector(v.car)
			game.car.rotation.y = v.heading
		if v.has("eye"):
			camera.global_position = scenery.vector(v.eye)
			if v.has("aim"): camera.look_at(scenery.vector(v.aim))
			else: camera.rotation = scenery.vector(v.angle)
			camera.fov = v.fov
		sync_world(.016,true)
		# Resolve the canopy field before reading a fixed pose.
		for i in 90:
			if not scenery.environment_settling(): break
			if offscreen_capture:
				await CaptureLab.draw(get_tree())
			else:
				await RenderingServer.frame_post_draw
			scenery.environment_sync(camera, pacific.rig)
		if scenery.environment_settling():
			push_error("Unresolved environment at "+v.id)
			get_tree().quit(1)
			return
		# The mirrors drew once on arrival, before the scenery settled.
		mirrors.sync(game.car.global_transform,camera,in_cabin,game.gear=="R",0.,true,pacific.daylight)
		for i in 5:
			if offscreen_capture:
				await CaptureLab.draw(get_tree())
			else:
				await RenderingServer.frame_post_draw
		var viewport = get_viewport()
		var image = viewport.get_texture().get_image()
		if image == null or image.is_empty():
			push_error("Missing render for "+v.id)
			get_tree().quit(1)
			return
		var file = dir.path_join(v.id+".png")
		var result = image.save_png(file)
		if result != OK:
			push_error("Cannot save "+file)
			get_tree().quit(1)
			return
		output[v.id] = {"camera":str(camera.global_position),"fov":camera.fov,"tiles":scenery.loaded.size(),"calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
		var landscape = scenery.landscape
		if RenderingServer.get_current_rendering_method() == "forward_plus":
			if not landscape or landscape.crown_count <= 0 or landscape.grounded_count <= 0 or landscape.field.count() <= 0 or landscape.field.captures <= 0:
				push_error("Missing landscape or inactive environment field at "+v.id)
				get_tree().quit(1)
				return
			output[v.id]["landscape"] = {
				"crowns": landscape.crown_count,
				"materials": landscape.grounded_count,
				"registered": landscape.field.count(),
				"captures": landscape.field.captures,
			}
		if scenery.buildings:
			output[v.id]["buildings"] = scenery.buildings.counts()
		if scenery.beach_houses:
			output[v.id]["beach_houses"] = scenery.beach_houses.counts()
		if scenery.hill_houses:
			output[v.id]["hill_houses"] = scenery.hill_houses.counts()
		if scenery.coast:
			output[v.id]["shore"] = scenery.coast.counts()
		if scenery.flora:
			output[v.id]["flora"] = scenery.flora.counts()
		output[v.id]["lab"] = FrameLab.camera_record(camera,image)
		output[v.id]["hour"] = game.hour
		output[v.id]["rain"] = game.rain
		print("Captured ",file," ",output[v.id])
	FileAccess.open(dir.path_join("metrics.json"),FileAccess.WRITE).store_string(JSON.stringify(output,"  "))
	get_tree().quit()

func setup_screen(plan: Dictionary):
	var display = SubViewport.new()
	display.size = Vector2i(768,470)
	display.disable_3d = true
	add_child(display)
	panel = preload("res://dashboard.gd").new()
	display.add_child(panel)
	var picture = StandardMaterial3D.new()
	picture.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	picture.albedo_texture = display.get_texture()
	var screen := MeshInstance3D.new()
	screen.name = "Screen"
	screen.mesh = scenery.Cabin.screen_mesh(plan)
	screen.material_override = picture
	screen.layers = Surroundings.INSIDE
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cabin.add_child(screen)

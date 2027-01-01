extends Node3D
# Highway 1 from Bixby Creek southwards: light from its latitude, the real ground, streets, plants and sea of one stretch after another, somebody to walk, a car to drive or to be driven in,
# traffic, a clock and rain, keys with their hints, photographs, sounds and saves. What stretches there are says data/road.json, and addons/anka_world/onward/road.gd brings and takes them.
#   -- --capture FOLDER   draws data/views.json into FOLDER and leaves. --views FILE draws others

const Sheet := preload("res://addons/anka_world/streets/sheet.gd")
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
const Rain := preload("res://addons/anka_world/weather/rain.gd")
const Wet := preload("res://addons/anka_world/weather/wet.gd")
const Walker := preload("res://addons/anka_world/walking/walker.gd")
const Road := preload("res://addons/anka_world/onward/road.gd")
const Scanned := preload("res://addons/anka_world/environment/scanned.gd")
const Ride := preload("res://addons/anka_world/streets/ride.gd")
const Dash := preload("res://addons/anka_world/streets/dash.gd")
const Hud := preload("hud.gd")
const Ears := preload("ears.gd")
const Keep := preload("res://addons/anka_world/interface/keep.gd")
const Panel_ := preload("res://addons/anka_world/display/panel.gd")
const Frame := preload("res://addons/anka_world/lab/frame.gd")
const Capture := preload("res://addons/anka_world/lab/capture.gd")
const WALK := 1.35      # metres a second, a usual walking speed
const RUN := 3.2
const CAR := "res://assets/cars/model_y"

var place: Dictionary
var yaw := 0.0
var pitch := 0.0
var rain := 0.0
var rig := Rig.new()
var clock: Clock
var drops := Rain.new()
var wet := Wet.new()
var walker := Walker.new()
var camera := Camera3D.new()
var road := Road.new()
var scans := Scanned.open("res://assets/scans")
var ride: Ride
var dash: Dash
var hud: Hud
var ears: Ears
var keep: Keep
# Metres to the next stretch of the road from which on nobody waits for it when the game begins. It lies behind hills there, and comes by itself.
const SOON := 1200.0
var saves := "user://game"
# The last save as it was read, with what this place has no use for today.
var kept := {}
var _sky := 0.0
var _sight := 0
# Whether the car is on its way out of this stretch by itself.
var _on := false
var _way := 1


func _ready() -> void:
	place = JSON.parse_string(FileAccess.get_file_as_string("res://data/place.json"))
	clock = Clock.new(place.latitude.value, place.declination.value, place.hour)
	add_child(rig)
	rig.setup({"atmosphere": {"aerosol_depth": place.aerosol_depth.value}})
	rig.sun.shadow_enabled = true
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	add_child(world)
	add_child(drops)
	drops.setup()
	build()
	camera.fov = 62.0
	camera.near = 0.05
	camera.far = 300000.0
	add_child(camera)
	light(true)
	var args := OS.get_cmdline_user_args()
	if args.has("--capture"):
		# A picture stands still. Nothing else may stop the game: it can also be played where no window draws it.
		set_process(false)
		capture.call_deferred(args[args.find("--capture") + 1])
		return
	Panel_.fit(get_window(), Vector2i(1280, 720))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ears = Ears.new()
	add_child(ears)
	ears.setup(self)
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	keep = Keep.new(saves)
	restore(keep.read("auto", snapshot()))
	if keep.trouble: hud.say(keep.trouble)
	# The first frame is drawn before the first _process.
	camera.position = walker.eye(yaw)
	camera.rotation = Vector3(pitch, yaw, 0)


func build() -> void:
	var look: Dictionary = place.look
	road.look = {"scans": scans, "ground": look.ground, "sea": place.sea, "cars": "res://assets/cars", "people": "res://assets/people/lookout", "bind": rig.bind,
		"compress_land": OS.has_feature("web"),
		"plants": {"folder": "res://assets/plants/big_sur", "scrub": look.scrub, "trees": look.trees, "under": look.under,
			# Beyond that a redwood of 40 metres shows a tenth of its 40,000 triangles.
			"far": {"near": 24.0}},
		"hills": look.hills,
		# Surfaces by finish, each through wet.over() so that rain wets it.
		"finishes": {"road": wet.over(scans.surface("clean_asphalt"), {"level": true}),
			# The scan is of a red road. Here they are pale: the middle of 32,000 points along them on the aerial photographs, sRGB 169, 155, 124, alike on all stretches (sources/tracks.py).
			"dirt": wet.over(scans.surface("gravel_road", Color(1.37, 1.68, 1.81)), {"level": true}),
			# The decks of the old bridges, darker than their walls: wheels have gone over them for ninety years.
			"concrete_road": wet.over(scans.surface("concrete_wall_008", Color(0.81, 0.82, 0.86)), {"level": true}),
			"line_centre": plain(Sheet.TINTS.line_yellow[1], {"level": true}), "line_edge": plain(Color(0.66, 0.66, 0.63), {"level": true}),
			"pavement": plain(Color(0.42, 0.41, 0.39), {"level": true}), "wall": wet.over(scans.surface("weathered_plank_siding"), {"puddles": 0.0}),
			"roof": plain(Color(0.2, 0.18, 0.16), {"puddles": 0.0})},
		"bridges": {"concrete": wet.over(scans.surface("concrete_wall_008"), {"puddles": 0.0}), "masonry": wet.over(scans.surface("rustic_stone_wall_02"), {"puddles": 0.0}),
			# What Caltrans built in 2013 is paler. And the rock shed at Rain Rocks: its stones are concrete, cast in rough moulds and stained, the arcade pale, the end walls green, blue and rust like
			# the serpentine behind them, one course tan. The scans are of cast blocks, drawn larger, and of a rock. The tones are off photographs (CREDITS.md), with the bridge beside it as the ruler.
			"pale_concrete": wet.over(scans.surface("concrete_wall_008", Color(1.2, 1.24, 1.39)), {"puddles": 0.0}),
			"ashlar": wet.over(scans.surface("seaworn_stone_tiles", Color(1.19, 1.28, 1.4), true, 4.0), {"puddles": 0.0}),
			"slate": wet.over(scans.surface("rock_face_03", Color(0.69, 0.94, 1.11), true), {"puddles": 0.0}),
			"slate_blue": wet.over(scans.surface("rock_face_03", Color(0.6, 0.81, 1.13), true), {"puddles": 0.0}),
			"slate_red": wet.over(scans.surface("rock_face_03", Color(0.82, 0.81, 0.93), true), {"puddles": 0.0}),
			"sandstone": wet.over(scans.surface("rock_face_03", Color(0.94, 0.98, 1.06), true), {"puddles": 0.0}),
			"cover": wet.over(scans.surface("gravel_road", Color(1.37, 1.68, 1.81))),
			"steel": plain(Color(0.5, 0.51, 0.52), {"puddles": 0.0, "porous": 0.0})}}
	if OS.has_feature("web"): road.max_stretches = 2
	add_child(road)
	road.open("res://data/road.json", "res://data/stretches")
	road.moved.connect(go_over)
	yaw = place.start.yaw
	# Where somebody goes on is built at once, and not the beginning before it.
	var last := {} if OS.get_cmdline_user_args().has("--capture") else Keep.new(saves).read("auto")
	if road.row(str(last.get("stretch", ""))).is_empty() or not last.get("at") is Vector3 or not last.at.is_finite() or not begin(last.stretch, last.at): begin(place.start.stretch, vector(place.start.at))
	if FileAccess.file_exists(CAR + "/sheet.json"): drive_in(walker.body, last.get("ride"))


# That stretch is there, wherever one was before, with all that is in sight, and the walker, the traffic, the car and the sounds are in it. False if there is no such stretch.
func open_at(id: String, at: Vector3) -> bool:
	var was := road.origin
	var before := road.here
	if not road.start(id, at, SOON): return false
	if before and before != road.here:
		walker.ground = road.here.town.footing
		var by := Vector3(was.x - road.origin.x, 0, was.y - road.origin.y)
		if ride: ride.carry_over(road.here.town, by, {"parked": road.here.parked.bodies() if road.here.parked else [], "net": road.here.net})
		if ears: ears.go_over(by)
	return true


# Somebody stands there.
func begin(id: String, at: Vector3) -> bool:
	if not open_at(id, at): return false
	walker.setup(road.here.town.footing)
	var start: Vector3 = road.here.town.footing.standing(at)
	if not start.is_finite():
		push_error("Nobody can stand anywhere near " + str(at))
		start = Vector3.ZERO
	walker.place(start)
	return true


# Into the next stretch: everything has moved by `by`, in one frame.
func go_over(by: Vector3) -> void:
	walker.ground = road.here.town.footing
	walker.carry_over(by)
	camera.position += by
	drops.carry_over(by)
	if ride:
		var to := Vector3.INF
		if ride.driver.driving_itself() and _on:
			to = road.onward(_way)
			# The road is over here, for now.
			if not to.is_finite(): to = vector(place.sights[road.here.id][0])
		ride.carry_over(road.here.town, by, {"parked": road.here.parked.bodies() if road.here.parked else [], "net": road.here.net, "to": to})
	if ears: ears.go_over(by)


# `was` is what a saved game knows of the car: somebody may have walked far from it and from every road.
func drive_in(start: Vector3, was = null) -> void:
	ride = Ride.new()
	add_child(ride)
	# Count a film of the real street for how many, which and how they drive: addons/anka_world/streets/README.md.
	if not ride.setup(road.here.town, {"own": CAR, "cars": int(place.get("cars", 20)), "parked": road.here.parked.bodies() if road.here.parked else []}):
		ride.free()
		ride = null
		return
	if was is Dictionary and was.get("pose") is Transform3D: ride.set_down(was.pose)
	elif not ride.park(start):
		push_warning("No room for a car within 150 m of the start")
		ride.free()
		ride = null
		return
	# Whoever begins in sight of the car begins at its door.
	var door := ride.leave()
	if door.distance_to(start) < 15.0: walker.place(door)
	dash = Dash.new()
	dash.setup(ride)


# The car drives by itself to the next of the places worth seeing, `sights` in data/place.json, and without any to somewhere far off.
func show_round() -> bool:
	_on = false
	var sights: Array = place.sights.get(road.here.id, [])
	for i in sights.size():
		var to := vector(sights[(_sight + i) % sights.size()])
		if to.distance_to(ride.car.position) < 60.0 or not ride.go(to): continue
		_sight += i + 1
		return true
	return ride.wander()


# And on along the road, into the next stretch and the one after that, back again where there is no other yet.
func go_on() -> bool:
	for i in 2:
		var to := road.onward(_way)
		# Where the road ends for now there is nothing left but the way back.
		if to.is_finite() and to.distance_to(ride.car.position) > 60.0 and ride.go(to):
			_on = true
			return true
		_way = -_way
	return false


static func vector(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])


func plain(colour: Color, how := {}) -> Material:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.9
	return wet.over(mat, how)


# The sky is drawn anew when somebody could tell the difference.
func light(sky := false) -> void:
	rig.sun_direction = clock.sun()
	rig.cover = minf(rain * 2.0, 1.0)
	rig.update_light()
	if sky: rig.update_sky()
	road.light(rig.sky_light() + rig.sun_light() * 0.3, rig.sun_direction, 0.45 * smoothstep(0.12, -0.08, rig.sun_direction.y))
	if road.scrub:
		for one in [road.scrub, road.trees]: one.light(rig.sky_light() + rig.sun_light() * 0.3)


func state() -> String:
	return "car" if ride and ride.seated else "foot"


# What a key does, by its name in hud.gd.
func act(id: String) -> void:
	match id:
		"enter":
			if ride and ride.near(walker.body):
				ride.enter(camera)
				look(0.0)
		"leave":
			var at := ride.leave()
			if at == Vector3.INF:
				hud.say("Stop first" if absf(ride.driver.speed()) > 0.6 else "No room to get out")
				return
			walker.place(at)
			look(ride.car.rotation.y)
		"self":
			if ride.driver.driving_itself(): ride.driver.release()
			elif not go_on() and not show_round(): hud.say("No way leads there")
		"view": ride.outside = not ride.outside
		"rescue": hud.curtain.across(ride.rescue)
		"time":
			clock.next()
			light(true)


func look(at: float) -> void:
	yaw = at
	pitch = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.0025
		pitch = clampf(pitch - event.relative.y * 0.0025, -1.4, 1.4)
		if state() == "car": yaw = clampf(yaw, -2.6, 2.6)
	elif event is InputEventMouseButton and not hud.dial.visible: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"): Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(dt: float) -> void:
	clock.step(dt)
	_sky += dt
	light(_sky > 0.25)
	if _sky > 0.25: _sky = 0.0
	wet.step(dt, rain)
	var wish: Vector2 = hud.keys.way("move", state())
	var seated := state() == "car"
	if ride: ride.step(dt, wish if seated else Vector2.ZERO, seated and hud.keys.held("brake", "car"), rain, walker.body)
	if seated:
		camera.global_transform = ride.eye(dt, yaw, pitch)
		walker.body = ride.car.position
	else:
		walker.step(dt, wish, yaw, RUN if hud.keys.held("run", "foot") else WALK)
		camera.position = walker.eye(yaw)
		camera.rotation = Vector3(pitch, yaw, 0)
	road.cross(walker.body)
	RenderingServer.global_shader_parameter_set("anka_cloud_clock", Time.get_ticks_msec() * 0.001)
	road.follow(dt, camera.global_position)
	if ride:
		dash.show_now({"hour": clock.hour, "music": ears.radio.line()})
		ride.show_at(dt, camera, {"daylight": rig.day, "rain": rain, "page": dash.page()})
		ride.car.light(rig)
	drops.sync(dt, camera.global_position, rain, rig.day)
	ears.hear(dt)
	hud.show_now(dt)
	if not keep.tick(dt, snapshot): hud.say(keep.trouble)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and keep: keep.write("auto", snapshot())


func snapshot() -> Dictionary:
	# A car that is not there today, because its files are not, is still in the save tomorrow.
	return kept.merged({"hour": clock.hour, "held": clock.held, "rain": rain, "stretch": road.here.id, "at": walker.body, "yaw": yaw, "ride": ride.state() if ride else kept.get("ride", {})}, true)


func restore(from: Dictionary) -> void:
	if from.is_empty(): return
	kept = from
	clock.hour = from.hour
	clock.held = from.held
	rain = from.rain
	yaw = from.yaw
	# The first saves know only the first stretch, and have no word for it.
	var id: String = from.get("stretch", place.start.stretch)
	if id != road.here.id:
		if not begin(id, from.at):
			# Nobody goes on in the wrong place, and what was saved there waits for its stretch.
			kept = {}
			keep.refuse("auto", "Your last game was in a stretch that is not here now (%s). It is kept, and this one is not saved" % id)
			return
	if ride:
		# There is one car. With its folder named it would be opened anew, and its screen hangs on the old one.
		var stood: Dictionary = from.ride.duplicate()
		stood.erase("folder")
		ride.restore(stood, from.at, road.clear)
	# Streets may have changed since.
	var at: Vector3 = road.here.town.footing.standing(from.at)
	if at.is_finite() and not is_nan(walker.ground.floor_height_at(at)): walker.place(at)
	road.fill(walker.body, SOON)
	light(true)


func capture(folder: String) -> void:
	if DisplayServer.get_name() == "headless" or not DirAccess.dir_exists_absolute(folder):
		push_error("Capture needs a graphics device and a folder that exists")
		get_tree().quit(1)
		return
	set_process(false)
	var target := Capture.attach(get_window())
	remove_child(camera)
	target.add_child(camera)
	camera.current = true
	var records := {}
	var args := OS.get_cmdline_user_args()
	var list: String = args[args.find("--views") + 1] if args.has("--views") else "res://data/views.json"
	for view in JSON.parse_string(FileAccess.get_file_as_string(list)):
		clock.hour = view.hour
		rain = view.get("rain", 0.0)
		wet.step(1.0, rain, true)
		if not open_at(view.get("stretch", place.start.stretch), vector(view.at)):
			# A picture of another place under this name would be a lie.
			push_error("No view %s: the stretch %s is not here. README.md says how to bring it" % [view.id, view.stretch])
			continue
		camera.look_at_from_position(vector(view.at), vector(view.look))
		# The sky's light on surfaces and the shadows need a few frames after a jump in time.
		for i in 12:
			light(true)
			drops.sync(1 / 60.0, camera.position, rain, rig.day)
			road.follow(1 / 60.0, camera.position)
			if ride:
				ride.step(1 / 60.0)
				ride.show_at(1 / 60.0, camera, {"daylight": rig.day, "rain": rain})
				ride.car.light(rig)
			await Capture.draw(get_tree())
		var image := target.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.save_png(folder.path_join(view.id + ".png"))
		records[view.id] = {"hour": view.hour, "lab": Frame.camera_record(camera, image)}
	FileAccess.open(folder.path_join("metrics.json"), FileAccess.WRITE).store_string(JSON.stringify(records, "  "))
	print("%d views in %s" % [records.size(), folder])
	get_tree().quit()

extends Node3D
# Hanoi, beginning with Vinhomes Ocean Park. The town, its light and hour, somebody to walk, what every key does, and the parts in place/ that dress it.
#   -- --capture FOLDER [IDS]   draws data/views.json (all, or those named with commas) into FOLDER and leaves. --views FILE takes another list with optional [width, height] size per view, --size 1920x1080 overrides them all
#
# Every part in PARTS is a Node3D script in res://place with
#   func setup(main) -> void              once, before anything is shown. main.town, main.rig, main.place are ready
# and, only if it needs them,
#   func step(dt: float, eye: Vector3)    every drawn frame
#   func lit(sun_height: float)           after every change of the light. sun_height is the sine of its elevation
#   func fill(eye: Vector3)               everything near, at once, for a picture
#   func in_the_way() -> Array            who is in the road, as streets/traffic.gd wants it
#   func view(row: Dictionary)            before a picture: what else its row in views.json asks for
# `-- --parts ground,green` starts with only those.
# A part draws one kind of thing and never reaches into another. What two of them need is here: town, traffic, ride, rig, walker, camera.

const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
const Rain := preload("res://addons/anka_world/weather/rain.gd")
const Wet := preload("res://addons/anka_world/weather/wet.gd")
const Walker := preload("res://addons/anka_world/walking/walker.gd")
const Town := preload("res://addons/anka_world/streets/town.gd")
const Traffic := preload("res://addons/anka_world/streets/traffic.gd")
const Ride := preload("res://addons/anka_world/streets/ride.gd")
const Keep := preload("res://addons/anka_world/interface/keep.gd")
const Panel_ := preload("res://addons/anka_world/display/panel.gd")
const Frame := preload("res://addons/anka_world/lab/frame.gd")
const Capture := preload("res://addons/anka_world/lab/capture.gd")
const Hud := preload("place/hud.gd")
const PARTS := ["finish", "ground", "landmarks", "furniture", "life", "driving", "sound"]
const WALK := 1.35
const RUN := 3.4
# Saves of the first days, before interface/keep.gd.
const OLD_SAVE := "user://hanoi-1.json"

var place: Dictionary
var clock: Clock
var hour: float:
	get: return clock.hour
	set(to): clock.hour = to
var yaw := 0.0
var pitch := 0.0
var rain := 0.0
## A closed sky without rain, 0 to 1, as Hanoi has it for weeks in winter.
var grey := 0.0
var rig := Rig.new()
var drops := Rain.new()
var wet := Wet.new()
var walker := Walker.new()
var camera := Camera3D.new()
var town := Town.new()
## Everybody who drives. The part `life` puts them there, and the player's car is one of them while it drives itself.
var traffic := Traffic.new()
## The player's car, made by the part `driving`, or null.
var ride: Ride
var hud: Hud
var parts := {}
var capturing := false
var keep: Keep
var saves := "user://hanoi"
# The last save as it was read, with what this place has no use for today.
var kept := {}
## What a test holds down instead of keys: {"move": Vector2, "brake": bool}.
var hands := {}
var _sky := 0.0


func _ready() -> void:
	# The car that the player sits in is the largest thing to read. It is read beside all that follows.
	Ride.Car.ahead("res://assets/cars/" + JSON.parse_string(FileAccess.get_file_as_string("res://data/driving.json")).car)
	place = JSON.parse_string(FileAccess.get_file_as_string("res://data/place.json"))
	clock = Clock.new(place.latitude.value, place.declination.value, place.hour)
	add_child(rig)
	rig.setup(air())
	rig.sun.shadow_enabled = true
	# Two shadow maps in place of four: everything near stands in each of them and is drawn again. The first ends after 38 m as before, the second at the
	# end of the street, beyond which only towers would throw a shadow that anybody sees.
	rig.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	rig.sun.directional_shadow_max_distance = 260.0
	rig.sun.directional_shadow_split_1 = 0.146
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	# Lamps, light strips and the sun on glass spill a little in any lens.
	rig.environment.glow_enabled = true
	rig.environment.glow_intensity = 0.45
	rig.environment.glow_hdr_threshold = 1.1
	rig.environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	# Lakes mirror the towers behind them. What the picture does not hold is mirrored as sky.
	rig.environment.ssr_enabled = true
	rig.environment.ssr_max_steps = 96
	rig.environment.ssr_depth_tolerance = 1.5
	rig.environment.ssr_fade_in = 0.05
	rig.environment.ssr_fade_out = 1.0
	add_child(world)
	add_child(drops)
	drops.setup()
	add_child(town)
	# Four sections by four are one mesh for each finish, and all level ground is one: see place/ground.gd.
	town.block = 256.0
	town.reach = 900.0
	town.open("res://data/town")
	# Lamp posts, benches, signs and trunks, for feet and wheels: tools/furniture.py.
	var solids: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/furniture_solids.json"))
	town.footing.furnish(solids.boxes, solids.rounds)
	traffic.setup(town.network(), int(place.get("seed", 7)))
	traffic.ground = town.footing
	traffic.unseen = unseen
	var args := OS.get_cmdline_user_args()
	capturing = args.has("--capture")
	walker.setup(town.footing)
	var start: Vector3 = town.footing.standing(vector(place.start.at))
	if not start.is_finite():
		push_error("Nobody can stand anywhere near the start")
		start = Vector3.ZERO
	walker.place(start)
	yaw = place.start.yaw
	camera.fov = 62.0
	camera.near = 0.05
	camera.far = 6000.0
	add_child(camera)
	hud = Hud.new()
	add_child(hud)
	var wanted: PackedStringArray = args[args.find("--parts") + 1].split(",") if args.has("--parts") else PackedStringArray(PARTS)
	for name in PARTS:
		if not wanted.has(name) or not ResourceLoader.exists("res://place/%s.gd" % name): continue
		var part: Node3D = load("res://place/%s.gd" % name).new()
		part.name = name
		parts[name] = part
		add_child(part)
		part.setup(self)
		# The ground was the last to say what the town leaves out: from here on its sections can be read.
		if name == "ground": town.ahead(start)
	hud.setup(self)
	light()
	if capturing:
		# A picture stands still. Nothing else may stop the game: it can also be played where no window draws it.
		set_process(false)
		var at := args.find("--capture")
		var ids: String = args[at + 2] if args.size() > at + 2 and not args[at + 2].begins_with("--") else "all"
		capture.call_deferred(args[at + 1], PackedStringArray() if ids == "all" else ids.split(","))
		return
	keep = Keep.new(saves)
	keep.every = 20.0
	var last := keep.read("auto", snapshot())
	if keep.trouble: hud.say(keep.trouble)
	restore(last if last else older())
	look_out(0.0)
	fill(camera.position)
	Panel_.fit(get_window(), Vector2i(1280, 720))
	get_window().size_changed.connect(lines)
	lines()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## What the sky and the distance are made of, from data/place.json.
## A Mac's window has four times the pixels that one thinks. In middle and cheap quality the town is drawn with at most so many lines and made larger, the
## writing over it is not. `-- --middle --every-line` draws every line of the window.
func lines() -> void:
	var finish = parts.finish.finish if parts.has("finish") else null
	var most := 0.0 if not finish else 900.0 if finish.cheap else 1080.0 if finish.middle else 0.0
	if most <= 0.0 or OS.get_cmdline_user_args().has("--every-line"): return
	# Seen in a browser elsewhere, the place is drawn into a view that has a size of its own, and not into this window.
	if get_viewport() != get_window(): return
	get_window().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	get_window().scaling_3d_scale = clampf(most / maxf(get_window().size.y, 1.0), 0.5, 1.0)


func air() -> Dictionary:
	var said: Dictionary = place.air
	var over: Vector3 = vector(said.glow.value)
	var grey_light: Vector3 = vector(said.grey.value)
	return {"distance": 1.0, "even_sky": true, "overcast_tint": Color(grey_light.x, grey_light.y, grey_light.z), "land": vector(said.land.value), "night_glow": Color(over.x, over.y, over.z), "atmosphere": {"scattering": 2, "aerosol_depth": said.depth.value, "aerosol_angstrom": said.angstrom.value, "aerosol_albedo": said.albedo.value,
		"mie_anisotropy": said.asymmetry.value, "mie_height": said.height.value, "ground": vector(said.land.value)}}


static func vector(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])


## Whether nobody would see something appear there.
func unseen(at: Vector3) -> bool:
	var far := at.distance_to(camera.global_position)
	return far > 330.0 or (far > 60.0 and not camera.is_position_in_frustum(at + Vector3.UP))


func light() -> void:
	rig.sun_direction = clock.sun()
	rig.cover = clampf(maxf(rain * 2.0, grey), 0.0, 1.0)
	rig.toward = -camera.global_basis.z
	# Under a closed sky by day nothing is brighter than the sky, so white may lie lower and there is a little more light: walls and road come up, the dark stays. In the sun, from the last light on and by night all is as usual.
	var usual: float = rig.profile.tonemap_white
	var how: Dictionary = parts.finish.finish.how if parts.has("finish") else {}
	var sky: Dictionary = how.get("sky", {})
	var by_day := smoothstep(0.1, 0.35, rig.sun_direction.y)
	if sky.has("closed_gain"): rig.profile.overcast_gain = float(sky.overcast) * lerpf(1.0, float(sky.closed_gain), by_day)
	rig.update_light()
	rig.environment.tonemap_agx_white = exp(lerpf(log(usual), log(float(sky.get("closed_white", usual))), rig.cover * by_day))
	rig.update_sky()
	for part in parts.values():
		if part.has_method("lit"): part.lit(rig.sun_direction.y)


func fill(eye: Vector3) -> void:
	town.fill(eye)
	for part in parts.values():
		if part.has_method("fill"): part.fill(eye)


func state() -> String:
	return "car" if ride and ride.seated else "foot"


## What a key does, by its name in place/hud.gd. What the parts do themselves they are asked for first.
func act(id: String) -> void:
	for part in parts.values():
		if part.has_method("act") and part.act(id): return
	match id:
		"later", "hour_later":
			clock.hour = fmod(clock.hour + (0.25 if id == "later" else 1.0), 24.0)
			light()
		"save": hud.say("Saved" if keep.write("hand", snapshot()) else keep.trouble)
		"load":
			var from := keep.read("hand", snapshot())
			if from: restore(from)
			hud.say("Loaded" if from else keep.trouble if keep.trouble else "Nothing saved")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.0025
		pitch = clampf(pitch - event.relative.y * 0.0025, -1.4, 1.4)
	elif event is InputEventMouseButton and not hud.dial.visible: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"): Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(dt: float) -> void:
	advance(dt)


## One frame of the whole place. Tests call it with their own time.
func advance(dt: float) -> void:
	clock.step(dt)
	_sky += dt
	wet.step(dt, rain)
	if _sky > 0.25:
		_sky = 0.0
		light()
	think(dt)
	look_out(dt)
	rig.toward = -camera.global_basis.z
	rig.update_light()
	town.follow(camera.position)
	for part in parts.values():
		if part.has_method("step"): part.step(dt, camera.position)
	drops.sync(dt, camera.global_position, rain, rig.day)
	hud.show_now(dt)
	if keep and hands.is_empty() and not keep.tick(dt, snapshot): hud.say(keep.trouble)


## Whoever walks and drives, without any picture.
func think(dt: float) -> void:
	for part in parts.values():
		if part.has_method("think"): part.think(dt, camera.position)
	var wish: Vector2 = hands.get("move", Vector2.ZERO) if hands else (hud.keys.way("move", state()) + hud.keys.way("arrows", state())).clamp(-Vector2.ONE, Vector2.ONE)
	if not ride:
		traffic.step(dt, on_the_road())
	if ride: ride.step(dt, wish if ride.seated else Vector2.ZERO, ride.seated and (hands.get("brake", false) if hands else hud.keys.held("brake", "car")), rain, walker.body, on_the_road())
	if state() == "foot": walker.step(dt, wish, yaw, RUN if not hands and hud.keys.held("run", "foot") else WALK)


## The camera where the eye is.
func look_out(dt: float) -> void:
	if parts.has("driving") and parts.driving.look(dt): return
	camera.position = walker.eye(yaw)
	camera.rotation = Vector3(pitch, yaw, 0)
	camera.fov = 62.0


## Who is not one of the traffic and must be waited for. The player and the player's car are known to ride.gd.
func on_the_road() -> Array:
	var road := []
	if not ride: road.append({"at": walker.body, "radius": 0.4, "velocity": walker.stride.velocity})
	for part in parts.values():
		if part.has_method("in_the_way"): road.append_array(part.in_the_way())
	return road


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and keep: keep.write("auto", snapshot())


func snapshot() -> Dictionary:
	return kept.merged({"hour": clock.hour, "held": clock.held, "rain": rain, "at": walker.body, "yaw": yaw, "ride": ride.state() if ride else kept.get("ride", {}),
		"trip": parts.driving.trip() if parts.has("driving") else kept.get("trip", {})}, true)


func restore(from: Dictionary) -> void:
	if from.is_empty(): return
	kept = from
	clock.hour = from.hour
	clock.held = from.get("held", false)
	rain = from.get("rain", 0.0)
	yaw = from.yaw
	if ride: ride.restore(from.ride, from.at)
	if state() == "foot":
		# Something may stand there by now.
		var at: Vector3 = from.at if town.footing.room(from.at) else town.footing.standing(from.at)
		if at.is_finite(): walker.place(at)
	if parts.has("driving"): parts.driving.resume(from.get("trip", {}))
	light()


# What the first days of this place kept, once.
func older() -> Dictionary:
	if not FileAccess.file_exists(OLD_SAVE): return {}
	var read := JSON.new()
	if read.parse(FileAccess.get_file_as_string(OLD_SAVE)) != OK or not read.data is Dictionary: return {}
	var was: Dictionary = read.data
	if was.get("version") != 1.0 or not was.has_all(["car", "at_wheel", "feet", "yaw", "hour", "seat", "to"]) or was.car.size() != 3 or was.feet.size() != 3: return {}
	return {"hour": was.hour, "yaw": was.yaw, "at": vector(was.feet), "ride": {"pose": Transform3D(Basis(Vector3.UP, was.car[2]), Vector3(was.car[0], 0, was.car[1])), "seated": was.at_wheel, "outside": was.seat == "chase", "bonnet": was.seat == "hood"},
		"trip": {"to": was.to, "itself": false, "lamps": int(was.get("lamps", 0))}}


func capture(folder: String, only: PackedStringArray) -> void:
	if DisplayServer.get_name() == "headless" or not DirAccess.dir_exists_absolute(folder):
		push_error("Capture needs a graphics device and a folder that exists")
		get_tree().quit(1)
		return
	hud.visible = false
	var target := Capture.attach(get_window())
	remove_child(camera)
	target.add_child(camera)
	var args := OS.get_cmdline_user_args()
	if args.has("--size"): target.size = Vector2i(int(args[args.find("--size") + 1].get_slice("x", 0)), int(args[args.find("--size") + 1].get_slice("x", 1)))
	var usual := target.size
	camera.current = true
	var records := {}
	var list: String = args[args.find("--views") + 1] if args.has("--views") else "res://data/views.json"
	var views = JSON.parse_string(FileAccess.get_file_as_string(list))
	for view in views.views if views is Dictionary else views:
		if only.size() and not only.has(view.id): continue
		# Keep a calibrated lens and the source aspect even in a mixed list of studies.
		if not args.has("--size"):
			var size: Array = view.get("size", [usual.x, usual.y])
			if size.size() != 2 or mini(int(size[0]), int(size[1])) < 1 or maxi(int(size[0]), int(size[1])) > 8192:
				push_error("Invalid capture size for " + view.id)
				get_tree().quit(1)
				return
			target.size = Vector2i(int(size[0]), int(size[1]))
		show_view(view)
		# A still, unlike play, can wait for the local wardrobe after moving to each camera.
		if parts.has("life"):
			var guests = parts.life.visitors
			guests.step(0.0, camera.position)
			while guests.loading:
				await get_tree().process_frame
				guests.step(0.0, camera.position)
		# After a jump in time the sky's light takes some frames to come round. That needs no town, which takes long to draw. A car mirrors one.
		for i in 12:
			for node: Node3D in [town] + parts.values(): node.visible = i > 8 or view.has("car")
			light()
			drops.sync(1 / 60.0, camera.global_position, rain, rig.day)
			await Capture.draw(get_tree())
		# What paint mirrors is taken face by face, and until all of it is there cars mirror the sky alone.
		var mirror = parts.finish.finish.mirror if parts.has("finish") else null
		if mirror and mirror.has_method("whole"):
			for i in 40:
				if mirror.whole(): break
				await Capture.draw(get_tree())
		var image := target.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		if image.get_size() != target.size or image.save_png(folder.path_join(view.id + ".png")) != OK:
			push_error("Could not save the requested frame for " + view.id)
			get_tree().quit(1)
			return
		records[view.id] = {"hour": view.hour, "lab": Frame.camera_record(camera, image)}
		print("view ", view.id)
	FileAccess.open(folder.path_join("metrics.json"), FileAccess.WRITE).store_string(JSON.stringify(records, "  "))
	print("%d views in %s" % [records.size(), folder])
	get_tree().quit()


## A row of views.json as a scene, but for the light, which needs a few frames.
func show_view(view: Dictionary) -> void:
	clock.hour = view.hour
	rain = view.get("rain", 0.0)
	grey = view.get("grey", 0.0)
	wet.step(1.0, rain, true)
	light()
	# A camera solved from a photograph leans a little: `up`.
	if view.has("at"): camera.look_at_from_position(vector(view.at), vector(view.look), vector(view.up) if view.has("up") else Vector3.UP)
	camera.fov = view.get("fov", 62.0)
	for part in parts.values():
		if part.has_method("view"): part.view(view)
	fill(camera.position)

extends Node3D
# Hanoi, beginning with Vinhomes Ocean Park. The town, its light, somebody to walk, and the parts in place/ that dress it.
#   -- --capture FOLDER [IDS]   draws data/views.json (all, or those named with commas) into FOLDER and leaves
#
# Every part in PARTS is a Node3D script in res://place with
#   func setup(main) -> void              once, before anything is shown. main.town, main.rig, main.place are ready
# and, only if it needs them,
#   func dress(id: String, node: Node3D)  a section of the town has come. Add children to `node`: they leave with it
#   func step(dt: float, eye: Vector3)    every drawn frame
#   func lit(sun_height: float)           after every change of the light. sun_height is the sine of its elevation
#   func fill(eye: Vector3)               everything near, at once, for a picture
# A part draws one kind of thing and never reaches into another.

const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Walker := preload("res://addons/anka_world/walking/walker.gd")
const Town := preload("res://addons/anka_world/streets/town.gd")
const Panel_ := preload("res://addons/anka_world/display/panel.gd")
const Frame := preload("res://addons/anka_world/lab/frame.gd")
const Capture := preload("res://addons/anka_world/lab/capture.gd")
const PARTS := ["ground", "facades", "green", "furniture", "life", "driving"]
const WALK := 1.35
const RUN := 3.4

var place: Dictionary
var hour := 12.0
var yaw := 0.0
var pitch := 0.0
var rig := Rig.new()
var walker := Walker.new()
var camera := Camera3D.new()
var town := Town.new()
var parts := {}
## A part that carries the player, such as a car, sets itself here and moves the camera.
var ride: Node


func _ready() -> void:
	place = JSON.parse_string(FileAccess.get_file_as_string("res://data/place.json"))
	hour = place.hour
	add_child(rig)
	rig.setup({"atmosphere": {"aerosol_depth": place.aerosol_depth.value}})
	rig.sun.shadow_enabled = true
	rig.sun.directional_shadow_max_distance = 400.0
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	add_child(world)
	add_child(town)
	town.open("res://data/town")
	town.reach = 900.0
	for name in PARTS:
		if not ResourceLoader.exists("res://place/%s.gd" % name): continue
		var part: Node3D = load("res://place/%s.gd" % name).new()
		part.name = name
		parts[name] = part
		add_child(part)
		part.setup(self)
		if part.has_method("dress"): town.came.connect(part.dress)
	name_the_map()
	walker.setup(town.footing)
	var start: Vector3 = town.footing.standing(vector(place.start.at))
	if not start.is_finite():
		push_error("Nobody can stand anywhere near the start")
		start = Vector3.ZERO
	walker.place(start)
	yaw = place.start.yaw
	camera.fov = 62.0
	camera.far = 6000.0
	add_child(camera)
	light()
	var args := OS.get_cmdline_user_args()
	if args.has("--capture"):
		var at := args.find("--capture")
		capture.call_deferred(args[at + 1], args[at + 2].split(",") if args.size() > at + 2 else PackedStringArray())
		return
	fill(start)
	Panel_.fit(get_window(), Vector2i(1280, 720))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# Its licence asks for this wherever the town is shown.
func name_the_map() -> void:
	var said := Label.new()
	said.text = town.credit()
	said.add_theme_font_size_override("font_size", 12)
	said.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	var layer := CanvasLayer.new()
	layer.add_child(said)
	add_child(layer)


static func vector(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])


func light() -> void:
	rig.sun_direction = Rig.Atmosphere.sun_direction(place.latitude.value, hour, place.declination.value)
	rig.update_light()
	rig.update_sky()
	for part in parts.values():
		if part.has_method("lit"): part.lit(rig.sun_direction.y)


func fill(eye: Vector3) -> void:
	town.fill(eye)
	for part in parts.values():
		if part.has_method("fill"): part.fill(eye)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.0025
		pitch = clampf(pitch - event.relative.y * 0.0025, -1.4, 1.4)
	elif event is InputEventMouseButton: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"): Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_L:
		hour = fmod(hour + (0.25 if not event.shift_pressed else 1.0), 24.0)
		light()


func _process(dt: float) -> void:
	if not RenderingServer.render_loop_enabled: return
	if not ride:
		var wish := Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_W)) - int(Input.is_physical_key_pressed(KEY_S)))
		walker.step(dt, wish, yaw, RUN if Input.is_physical_key_pressed(KEY_SHIFT) else WALK)
		camera.position = walker.eye(yaw)
		camera.rotation = Vector3(pitch, yaw, 0)
	town.follow(camera.position)
	for part in parts.values():
		if part.has_method("step"): part.step(dt, camera.position)


func capture(folder: String, only: PackedStringArray) -> void:
	if DisplayServer.get_name() == "headless" or not DirAccess.dir_exists_absolute(folder):
		push_error("Capture needs a graphics device and a folder that exists")
		get_tree().quit(1)
		return
	var target := Capture.attach(get_window())
	remove_child(camera)
	target.add_child(camera)
	camera.current = true
	var records := {}
	for view in JSON.parse_string(FileAccess.get_file_as_string("res://data/views.json")):
		if only.size() and not only.has(view.id): continue
		hour = view.hour
		camera.look_at_from_position(vector(view.at), vector(view.look))
		camera.fov = view.get("fov", 62.0)
		fill(camera.position)
		# The sky's light on surfaces and the shadows need a few frames after a jump in time.
		for i in 12:
			light()
			await Capture.draw(get_tree())
		var image := target.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.save_png(folder.path_join(view.id + ".png"))
		records[view.id] = {"hour": view.hour, "lab": Frame.camera_record(camera, image)}
		print("view ", view.id)
	FileAccess.open(folder.path_join("metrics.json"), FileAccess.WRITE).store_string(JSON.stringify(records, "  "))
	print("%d views in %s" % [records.size(), folder])
	get_tree().quit()

extends CanvasLayer
# What the driver or walker is told: how fast, which gear, where to, and the keys. Every key stands in `keys` once: what it does, its hint and its
# line in the guide come from there. All of it is Atum World's interface/.

const Keys := preload("res://addons/anka_world/interface/keys.gd")
const Legend := preload("res://addons/anka_world/interface/legend.gd")
const Marks := preload("res://addons/anka_world/interface/marks.gd")
const Photo := preload("res://addons/anka_world/interface/photo.gd")
const Dial := preload("res://addons/anka_world/interface/dial.gd")
const Curtain := preload("res://addons/anka_world/interface/curtain.gd")
const INK := Color("fffaf2")

var keys := Keys.new([
	{"id": "move", "keys": [KEY_W, KEY_A, KEY_S, KEY_D], "says": "Move", "group": "Move", "hint": true},
	{"id": "arrows", "keys": [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT], "says": "Move as well", "group": "Move", "shows": "Arrows"},
	{"id": "run", "keys": [KEY_SHIFT], "says": "Run", "in": ["foot"], "group": "Move", "hint": true},
	{"id": "brake", "keys": [KEY_SPACE], "says": "Handbrake", "in": ["car"], "group": "Move"},
	{"id": "reverse", "keys": [KEY_X], "says": "Reverse or drive", "in": ["car"], "group": "Move"},
	{"id": "rescue", "keys": [KEY_R], "says": "Back on the road", "in": ["car"], "group": "Move"},
	{"id": "back_to_car", "keys": [KEY_R], "says": "Back to the car", "in": ["foot"], "group": "Move", "hint": true},
	{"id": "self", "keys": [KEY_G], "says": "Drive for me", "in": ["car"], "group": "Car", "hint": true},
	{"id": "where", "keys": [KEY_T], "says": "Where to", "in": ["car"], "group": "Car", "hint": true},
	{"id": "view", "keys": [KEY_C], "says": "Camera", "in": ["car"], "group": "Car", "hint": true},
	{"id": "enter", "keys": [KEY_F], "says": "Get in", "in": ["foot"], "group": "Car"},
	{"id": "leave", "keys": [KEY_F], "says": "Get out", "in": ["car"], "group": "Car", "hint": true},
	{"id": "left", "keys": [KEY_Q], "says": "Signal left", "in": ["car"], "group": "Car"},
	{"id": "right", "keys": [KEY_E], "says": "Signal right", "in": ["car"], "group": "Car"},
	{"id": "hazard", "keys": [KEY_Z], "says": "Hazard lights", "in": ["car"], "group": "Car"},
	{"id": "lamps", "keys": [KEY_B], "says": "Headlights", "in": ["car"], "group": "Car"},
	{"id": "horn", "keys": [KEY_H], "says": "Horn", "in": ["car"], "group": "Car"},
	{"id": "later", "keys": [KEY_L], "says": "A quarter later", "group": "World", "shift": false},
	{"id": "hour_later", "keys": [KEY_L], "says": "An hour later", "group": "World", "shift": true},
	{"id": "dial", "keys": [KEY_Y], "says": "Time and rain", "group": "World"},
	{"id": "traffic", "keys": [KEY_N], "says": "How much traffic", "group": "World"},
	{"id": "mute", "keys": [KEY_M], "says": "Mute", "group": "World"},
	{"id": "save", "keys": [KEY_F5], "says": "Save", "group": "World"},
	{"id": "load", "keys": [KEY_F9], "says": "Load", "group": "World"},
	{"id": "numbers", "keys": [KEY_I], "says": "Frame rate and cost", "group": "Picture"},
	{"id": "photo", "keys": [KEY_P], "says": "Take a photo", "group": "Picture"},
	{"id": "hide", "keys": [KEY_TAB], "says": "Hide everything", "group": "Picture"},
	{"id": "guide", "keys": [KEY_SLASH, KEY_F1], "says": "All keys", "group": "Picture", "hint": true, "shows": "?"}])
var game
var speed := Label.new()
var unit := Label.new()
var trip := Label.new()
var credit := Label.new()
var hint := Legend.new()
var guide := Legend.new()
var marks := Marks.new()
var dial := Dial.new()
var photo := Photo.new()
var curtain := Curtain.new()
var gauge := PanelContainer.new()
## How fast it runs and what it draws, on a key.
var numbers := Label.new()
var _times := PackedFloat32Array()
var said := ""
var _left := 0.0
var _since := 1.0
var _laid := 0


func _init() -> void:
	for node in [curtain, photo, marks, gauge, trip, hint, guide, dial, credit, numbers]: add_child(node)
	photo.saved.connect(func(_path): say("Saved in Pictures"))
	photo.failed.connect(func(_path): say("The photo could not be saved"))
	guide.visible = false
	guide.text_size = 14
	guide.leading = 5.0
	guide.pad = Vector2(28, 22)
	guide.plate = Color(0.03, 0.06, 0.075, 0.93)
	guide.columns = PackedFloat32Array([240, 230, 230, 220])
	dial.visible = false
	var plate := StyleBoxFlat.new()
	plate.bg_color = hint.plate
	plate.set_corner_radius_all(12)
	for side in [SIDE_LEFT, SIDE_RIGHT]: plate.set_content_margin(side, 16)
	for side in [SIDE_TOP, SIDE_BOTTOM]: plate.set_content_margin(side, 8)
	gauge.add_theme_stylebox_override("panel", plate)
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	gauge.add_child(row)
	speed.add_theme_font_size_override("font_size", 34)
	speed.custom_minimum_size.x = 62
	speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	unit.add_theme_font_size_override("font_size", 14)
	unit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trip.add_theme_font_size_override("font_size", 15)
	trip.add_theme_stylebox_override("normal", plate)
	credit.add_theme_font_size_override("font_size", 12)
	credit.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	credit.add_theme_constant_override("outline_size", 4)
	numbers.visible = false
	numbers.add_theme_font_size_override("font_size", 14)
	numbers.add_theme_stylebox_override("normal", plate)
	for label in [speed, unit, trip, credit, numbers]:
		label.add_theme_color_override("font_color", INK)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(speed)
	row.add_child(unit)


func setup(for_game) -> void:
	game = for_game
	guide.show_rows(keys.guide())
	guide.visible = false
	dial.setup(game.clock)
	dial.rain_changed.connect(func(amount): game.rain = amount)
	credit.text = thanks()


# The licences ask for this wherever the town and the cars are shown: the map's makers always, the cars' beside the guide.
func thanks() -> String:
	var out: String = game.town.credit()
	if not guide.visible: return out
	var lines := PackedStringArray()
	for from in ([game.parts.life.fleet.credits()] if game.parts.has("life") else []) + ([game.ride.car.sheet.get("credit", "")] if game.ride else []):
		for line in from.split("\n", false):
			if line not in lines: lines.append(line)
	return "\n".join(lines + PackedStringArray([out]))


func say(words: String, seconds := 3.5) -> void:
	said = words
	_left = seconds
	_since = 1.0


func _unhandled_key_input(event: InputEvent) -> void:
	if not game or game.capturing: return
	if guide.visible and event.is_action_pressed("ui_cancel"):
		press("guide")
		get_viewport().set_input_as_handled()
		return
	press(keys.pressed(event, game.state()))


func press(id: String) -> void:
	_since = 1.0
	match id:
		"": return
		"photo": photo.take([self])
		"numbers": numbers.visible = not numbers.visible
		"hide": visible = not visible
		"guide":
			guide.visible = not guide.visible
			credit.text = thanks()
		"dial":
			dial.visible = not dial.visible
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if dial.visible else Input.MOUSE_MODE_CAPTURED
		_: game.act(id)


func show_now(dt: float) -> void:
	_left = maxf(0.0, _left - dt)
	if numbers.visible: _count(dt)
	# Ten times a second is as often as anybody reads. Laying out text anew costs a millisecond.
	_since += dt
	if _since < 0.1: return
	_since = 0.0
	var ride = game.ride
	var driving: bool = game.state() == "car"
	gauge.visible = driving
	if driving:
		speed.text = str(roundi(absf(ride.driver.speed()) * 3.6))
		unit.text = "km/h\n%s   %s" % [ride.gear(), {-1: "◀  ", 1: "  ▶", 2: "◀  ▶"}.get(ride.blink(), "")]
	var itself: bool = driving and ride.driver.driving_itself()
	trip.text = "%s   ·   %s" % [game.clock.words(), "Driving itself" if itself else "Driving" if driving else "On foot"]
	if game.parts.has("driving"):
		var car = game.parts.driving
		var street: String = car.street(dt)
		if street: trip.text += "   ·   " + street
		if driving:
			var metres: float = car.left_to_go()
			trip.text += "\n%s   ·   %s" % [car.data.destinations[car.destination].name, "%.1f km" % (metres / 1000.0) if metres >= 950 else "%d m" % (roundi(metres / 10.0) * 10)]
	var rows := []
	if _left > 0.0: rows.append([["", said, 1.0]])
	rows.append_array(keys.hint(game.state(), [keys.cap("enter"), "Get in"] if ride and ride.near(game.walker.body) else []))
	dial.show_now(game.rain)
	var room := get_viewport().get_visible_rect().size
	# Laid out anew only when something is said that was not there before.
	var now := [rows, guide.visible, dial.visible, trip.text, speed.text.length(), unit.text, driving, numbers.visible, numbers.text, credit.text, room].hash()
	if now == _laid: return
	_laid = now
	hint.show_rows([] if guide.visible else rows)
	trip.reset_size()
	gauge.reset_size()
	credit.reset_size()
	trip.position = Vector2(16, 16)
	gauge.position = Vector2(room.x - gauge.size.x - 16, 16)
	dial.position = Vector2(room.x - dial.size.x - 16, 100)
	hint.position = Vector2((room.x - hint.size.x) * 0.5, room.y - hint.size.y - 28)
	guide.position = (room - guide.size) * 0.5
	credit.position = room - credit.size - Vector2(8, 6)
	numbers.position = Vector2(16, 24 + trip.size.y)


# Over the last second or so, for one frame says little.
func _count(dt: float) -> void:
	_times.append(dt * 1000.0)
	var sum := 0.0
	for t in _times: sum += t
	if sum < 1000.0: return
	var sorted := _times.duplicate()
	sorted.sort()
	numbers.text = "%d pictures a second   ·   slowest %d ms\n%s" % [roundi(_times.size() * 1000.0 / sum), roundi(sorted[-1]), cost(get_viewport())]
	numbers.reset_size()
	_times.clear()


## What the last frame drew.
static func cost(view: Viewport) -> String:
	var id := view.get_viewport_rid()
	var got := func(sort: int, what: int) -> int: return RenderingServer.viewport_get_render_info(id, sort, what)
	return "%.1f + %.1f million triangles   ·   %d + %d draws   ·   %.1f GB on the card" % [got.call(0, 1) / 1e6, got.call(1, 1) / 1e6, got.call(0, 2), got.call(1, 2), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e9]

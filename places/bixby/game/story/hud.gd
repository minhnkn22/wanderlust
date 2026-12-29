extends CanvasLayer
## The screen of the story, out of Atum World's panels: the hour and how one is, what comes next, a map of the streets, a card about the place, the speed, and film titles at the beginning and the end.

const Directions := preload("res://addons/anka_world/streets/directions.gd")
const Keys := preload("res://addons/anka_world/interface/keys.gd")
const Line := preload("res://addons/anka_world/journey/line.gd")
const Lesson := preload("res://story/lesson.gd")
const Legend := preload("res://addons/anka_world/interface/legend.gd")
const Curtain := preload("res://addons/anka_world/interface/curtain.gd")
const Look := preload("res://addons/anka_world/interface/look.gd")
const Gauges := preload("res://addons/anka_world/interface/gauges.gd")
const Cue := preload("res://addons/anka_world/interface/cue.gd")
const Pace := preload("res://addons/anka_world/interface/pace.gd")
const Chart := preload("res://addons/anka_world/interface/chart.gd")
const Card := preload("res://addons/anka_world/interface/card.gd")
const Titles := preload("res://addons/anka_world/interface/titles.gd")
const MPH := 0.44704
const PINS := {"cafe": Color("5b3a29"), "hotel": Color("6a4c93"), "charge": Color("2a9d8f"), "fuel": Color("c87d28"), "restroom": Color("4a6fa5")}

var keys := Keys.new([
	{"id": "move", "keys": [KEY_W, KEY_A, KEY_S, KEY_D], "shows": "WASD", "says": "Move", "group": "Move", "hint": true},
	{"id": "run", "keys": [KEY_SHIFT], "shows": "Shift", "says": "Run", "in": ["foot"], "group": "Move"},
	{"id": "brake", "keys": [KEY_SPACE], "shows": "Space", "says": "Handbrake", "in": ["car"], "group": "Move"},
	{"id": "use", "keys": [KEY_E], "shows": "E", "says": "Use", "in": ["foot", "car"], "group": "Story"},
	{"id": "order", "keys": [KEY_Q], "shows": "Q", "says": "Order at counter", "in": ["foot"], "group": "Story"},
	{"id": "eat", "keys": [KEY_3], "shows": "3", "says": "Take a bite", "group": "Story"},
	{"id": "sip", "keys": [KEY_4], "shows": "4", "says": "Take a sip", "group": "Story"},
	{"id": "enter", "keys": [KEY_F], "shows": "F", "says": "Get in", "in": ["foot"], "group": "Car"},
	{"id": "leave", "keys": [KEY_F], "shows": "F", "says": "Get out", "in": ["car"], "group": "Car", "hint": true},
	{"id": "advance", "keys": [KEY_N], "shows": "N", "says": "Go on to the next stop", "group": "Story"},
	{"id": "stops", "keys": [KEY_T], "shows": "T", "says": "Stops", "group": "Story", "hint": true},
	{"id": "skip", "keys": [KEY_ENTER], "shows": "Enter", "says": "Continue", "group": "Story"},
	{"id": "auto", "keys": [KEY_G], "shows": "G", "says": "Autopilot", "in": ["car"], "group": "Car", "hint": true},
	{"id": "window", "keys": [KEY_J], "shows": "J", "says": "Window", "in": ["car"], "group": "Car"},
	{"id": "arm", "keys": [KEY_K], "shows": "K", "says": "Arm out, hold for the wind", "in": ["car"], "group": "Car"},
	{"id": "view", "keys": [KEY_C, KEY_V], "shows": "C", "says": "View", "in": ["car", "foot"], "group": "Move", "hint": true},
	{"id": "rescue", "keys": [KEY_R], "shows": "R", "says": "Back on the road", "in": ["car"], "group": "Car"},
	{"id": "lights", "keys": [KEY_L], "shows": "L", "says": "Lights", "in": ["car"], "group": "Car"},
	{"id": "photo", "keys": [KEY_7], "shows": "7", "says": "Take a photo", "group": "Pictures"},
	{"id": "film", "keys": [KEY_6], "shift": true, "shows": "Shift + 6", "says": "Film camera", "group": "Pictures"},
	{"id": "album", "keys": [KEY_P], "shows": "P", "says": "View album", "group": "Pictures"},
	{"id": "tips", "keys": [KEY_I], "shows": "I", "says": "Show or hide tips", "group": "Story"},
	{"id": "who", "keys": [KEY_8], "shows": "8", "says": "Change character", "group": "Story"},
	{"id": "guide", "keys": [KEY_H], "shows": "H", "says": "All keys", "group": "Story", "hint": true},
])

var curtain := Curtain.new()
var titles := Titles.new()
# Laid out for 1280 by 720 and scaled with the window.
var glass := Control.new()
var logo := Label.new()
var stats := Gauges.new()
var cue := Cue.new()
var chart := Chart.new()
var lesson := Lesson.new()
var card := Card.new()
var pace := Pace.new()
var source := Label.new()
var hint := Legend.new()
var notice := Legend.new()
var guide := Legend.new()
var stops_panel := PanelContainer.new()
var stops_title := Label.new()
var stops_rows := VBoxContainer.new()
var stop_buttons := {}
var game
var _directions := Directions.new()
var _notice := ""
var _notice_left := 0.0


func setup(for_game) -> void:
	game = for_game
	add_child(glass)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in [logo, stats, cue, chart, card, pace, source, lesson]: glass.add_child(part)
	lesson.dismissed.connect(func(): game.act("tips"))
	for legend in [hint, notice, guide]:
		glass.add_child(legend)
		legend.font = Look.inter(560)
		legend.plate = Look.plate
	guide.columns = PackedFloat32Array([240, 240, 240])
	guide.pad = Vector2(28, 22)
	guide.show_rows(keys.guide())
	guide.visible = false
	_setup_stops_panel()
	logo.text = "WANDERLUST"
	for row in [[logo, Look.LOGO, 26, 0.45], [source, Look.inter(500), 9, 0.6]]:
		row[0].mouse_filter = Control.MOUSE_FILTER_IGNORE
		row[0].add_theme_font_override("font", row[1])
		row[0].add_theme_font_size_override("font_size", row[2])
		row[0].add_theme_color_override("font_shadow_color", Color(0, 0, 0, row[3]))
	card.heading = "Coast guide"
	add_child(titles)
	titles.left.connect(func() -> void: game.act("skip_all"))
	add_child(curtain)
	show_streets()


## After another town has come.
func show_streets() -> void:
	_directions = Directions.new()
	var ground := {"roads": []}
	if game.ride and game.ride.traffic and game.ride.traffic.net: ground.roads = Chart.lanes(game.ride.traffic.net)
	chart.show_ground(ground)
	chart.zoom = 0.9


func say(words: String, seconds := 4.5) -> void:
	_notice = words
	_notice_left = seconds if words != "" else 0.0


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var id: String = keys.pressed(event, game.state())
	if game.album.film and id in ["guide", "stops", "tips", "advance"]: game.album.toggle_film()
	if id == "":
		if event.keycode == KEY_SPACE and game.card_open(): game.act("skip_all")
	elif id == "guide":
		if stops_open(): set_stops_open(false)
		guide.visible = not guide.visible
	elif id == "stops":
		guide.visible = false
		toggle_stops()
	elif guide.visible and id != "tips": return
	# Nobody drives, boards or changes behind an open list.
	elif stops_open(): return
	else: game.act(id)


func _setup_stops_panel() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Look.plate
	style.set_corner_radius_all(10)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	stops_panel.add_theme_stylebox_override("panel", style)
	stops_panel.custom_minimum_size = Vector2(520, 440)
	stops_panel.visible = false
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	stops_title.add_theme_font_override("font", Look.inter(600))
	stops_title.add_theme_font_size_override("font_size", 17)
	vbox.add_child(stops_title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(484, 376)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stops_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stops_rows.add_theme_constant_override("separation", 4)
	scroll.add_child(stops_rows)
	vbox.add_child(scroll)
	stops_panel.add_child(vbox)
	glass.add_child(stops_panel)


func stops_open() -> bool:
	return stops_panel.visible


func set_stops_open(open: bool) -> void:
	stops_panel.visible = open
	if open:
		if game and game.journey:
			game.journey.line.did("opened_stops")
		refresh_stops()


func toggle_stops() -> void:
	if not game.can_choose_stop():
		return
	set_stops_open(not stops_panel.visible)


func refresh_stops() -> void:
	for child in stops_rows.get_children():
		child.queue_free()
	stop_buttons.clear()
	var list: Array = game.journey.stop_list()
	stops_title.text = "Stops · %d / %d stamped   ·   T to close" % [game.journey.earned_production_count(), game.journey.chapter_count()]
	var body_font := Look.inter(500)
	for row in list:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_override("font", body_font)
		lbl.add_theme_font_size_override("font_size", 14)
		var mark := "✓" if game.journey.stamps.has(str(row.id)) else ("○" if row.earned else "·")
		lbl.text = "%2d. %s %s" % [int(row.index), mark, str(row.name)]
		line.add_child(lbl)
		if bool(row.can_load):
			var btn := Button.new()
			btn.text = "Start here"
			btn.add_theme_font_override("font", body_font)
			btn.add_theme_font_size_override("font_size", 13)
			var sid := str(row.id)
			btn.pressed.connect(func() -> void: game.start_at_stop(sid))
			line.add_child(btn)
			stop_buttons[sid] = btn
		stops_rows.add_child(line)


# Maps an action name to its keyboard cap; keeps upcoming hand actions readable before their keys are bound.
func action_cap(action_id: String) -> String:
	for row in keys.rows:
		if str(row.id) == action_id:
			return keys.cap(action_id)
	match action_id:
		"order", "sit": return keys.cap("use")
		"eat": return "3"
		"sip": return "4"
		"window": return "J"
		"arm": return "K"
	return action_id


# Miles as on the signs there, and feet when it is near.
static func far(metres: float) -> String:
	return "%d ft" % roundi(snappedf(metres / 0.3048, 10.0)) if metres < 160.0 else "%.1f mi" % (metres / 1609.344)


static func town_cue(sign: Cue, route: Dictionary, title: String, below: String) -> void:
	if route.left < 160.0:
		sign.show_cue("arrive", "Next stop", title, below)
		return
	var icon := "straight"
	if route.distance < 160.0:
		icon = route.side
		var street: String = route.street if route.street else "Turn " + icon
		below = "%s · %s" % [far(route.distance), street]
	sign.show_cue(icon, "Next stop", "%s · %s" % [title, far(route.left)], below)


func show_now(dt: float) -> void:
	_notice_left = maxf(0.0, _notice_left - dt)
	var info: Dictionary = game.hud_dict()
	var film: Dictionary = info.card
	var ends: bool = film.get("kind", "") == "end"
	titles.leave = "Keep exploring" if ends else "Skip intro"
	if film.get("index", 0) == 1: film["grand"] = true
	titles.show_title(film, film.get("index", 1) - 1, film.get("of", 1), -1.0 if ends else info.get("through", -1.0))
	glass.visible = film.is_empty()
	if film: return
	var seated: bool = game.state() == "car"
	var level := {}
	for row in info.gauges: level[row.id] = row.value / 100.0
	stats.show_state(info.clock, [["food", level.food], ["water", level.water], ["comfort", level.comfort], ["rest", level.energy], ["battery", level.battery]], info.purse)
	var pin: Dictionary = info.pin
	var ns: Dictionary = info.get("next_stop", {})
	var route := {}
	if seated and game.road == null and game.ride and not pin.is_empty():
		route = _directions.follow(game.ride.driver, game.journey.town_goal(pin), dt)
	if not ns.is_empty():
		var stop: Dictionary = ns.stop
		var step: Dictionary = ns.step
		var ns_pin: Dictionary = ns.pin
		var step_text := Line.format_actions(str(step.get("text", "")), action_cap)
		if ns_pin.get("elsewhere", false):
			cue.show_cue("straight", "Next stop", str(stop.name), "N   Ride ahead")
		elif not bool(ns.get("playable", true)):
			cue.show_cue("straight", "Next stop", str(stop.name), "N   Ride ahead")
		elif str(ns_pin.get("stretch", "")) != "" and (game.road == null or game.road.here == null or game.road.here.id != str(ns_pin.stretch)):
			cue.show_cue("straight", "Next stop", str(stop.name), step_text if step_text != "" else "Highway 1 North · G drives on")
		elif route and ns_pin.id == pin.id:
			town_cue(cue, route, str(stop.name), step_text if step_text != "" else info.area)
		else:
			var left: float = Vector2(game.walker.body.x - ns_pin.at.x, game.walker.body.z - ns_pin.at.z).length() if ns_pin.at.is_finite() else 0.0
			if ns_pin.at.is_finite() and left >= 160.0:
				cue.show_cue("straight", "Next stop", "%s · %s" % [str(stop.name), far(left)], step_text if step_text != "" else info.area)
			else:
				cue.show_cue("arrive", "Next stop", str(stop.name), step_text if step_text != "" else info.area)
	elif route: town_cue(cue, route, pin.name, info.area)
	elif pin.is_empty(): cue.show_cue("")
	elif pin.elsewhere: cue.show_cue("straight", "Next stop", pin.name, "N   Ride ahead")
	elif pin.cut and not pin.at.is_finite(): cue.show_cue("straight", "Next stop", pin.name, "N   Ride ahead")
	elif pin.get("stretch", "") != "" and (game.road == null or game.road.here == null or game.road.here.id != str(pin.stretch)):
		cue.show_cue("straight", "Next stop", pin.name, "Highway 1 North · G drives on")
	else:
		var left: float = Vector2(game.walker.body.x - pin.at.x, game.walker.body.z - pin.at.z).length()
		cue.show_cue("arrive" if left < 160.0 else "straight", far(left), pin.name, info.area)
	var pins := []
	var pin_here: bool = not pin.is_empty() and not pin.cut and pin.at.is_finite() and (str(pin.get("stretch", "")) == "" or (game.road != null and game.road.here != null and game.road.here.id == str(pin.stretch)))
	if pin_here: pins.append({"at": Vector2(pin.at.x, pin.at.z), "letter": pin.letter if pin.letter else "S", "colour": PINS.get(pin.get("kind", ""), Color("31566b"))})
	if game.road != null and game.road.here != null:
		for sv in game.journey.services_in_stretch(game.road.here.id):
			var sat: Array = sv.get("at", [])
			if sat.size() < 2: continue
			var skinds: Array = sv.get("services", [])
			var skind := "charge" if skinds.has("charge") else ("fuel" if skinds.has("fuel") else "restroom")
			var slet := "E" if skind == "charge" else ("F" if skind == "fuel" else "W")
			pins.append({"at": Vector2(float(sat[0]), float(sat[1])), "letter": slet, "colour": PINS.get(skind, Color("31566b"))})
	if game.ride and not seated: pins.append({"at": Vector2(game.ride.car.position.x, game.ride.car.position.z), "letter": "Y", "colour": Look.route})
	chart.pins = pins
	chart.day = info.hour > 6.4 and info.hour < 18.2
	chart.show_place(Vector2(game.walker.body.x, game.walker.body.z), game.ride.car.rotation.y if seated else game.yaw, 0.0, info.area, "%d%%" % roundi(level.battery * 100.0), info.street)
	pace.visible = seated
	if seated:
		var speed: float = game.ride.driver.speed()
		pace.show_pace(roundi(absf(speed) / MPH), "mph", "R" if speed < -0.1 else "D", absf(speed) / MPH / 155.0, "Model Y")
	card.show_card(info.story)
	source.text = info.credit
	var rows: Array = []
	var les: Dictionary = ns.get("lesson", {})
	if stops_open() or guide.visible: les = {}
	lesson.present(les, Line.format_actions(str(les.get("text", "")), action_cap), action_cap)
	if info.extra_hints:
		rows.append(info.extra_hints)
	rows.append_array(keys.hint(game.state()))
	hint.show_rows(rows)
	notice.show_rows([[["", _notice, 1.0]]] if _notice_left > 0.0 else [])
	_lay_out(get_viewport().get_visible_rect().size)


func _lay_out(size: Vector2) -> void:
	var k := clampf(minf(size.x / 1280.0, size.y / 720.0), 0.5, 3.0)
	glass.scale = Vector2.ONE * k
	var wide := size.x / k
	var tall := size.y / k
	logo.position = Vector2(36, 37)
	lesson.position = Vector2(36, 91)
	stats.position = Vector2((wide - stats.size.x) * 0.5, 32)
	cue.position = Vector2((wide - cue.size.x) * 0.5, 88)
	card.position = Vector2(wide - 36.0 - card.size.x, 32)
	chart.position = Vector2(36, tall - 29.0 - chart.size.y)
	source.position = Vector2(48, tall - 22.0)
	pace.position = Vector2(wide - 36.0 - pace.size.x, tall - 12.0 - pace.size.y)
	hint.position = Vector2((wide - hint.size.x) * 0.5, tall - hint.size.y - 24.0)
	notice.position = Vector2((wide - notice.size.x) * 0.5, hint.position.y - notice.size.y - 12.0)
	guide.position = Vector2((wide - guide.size.x) * 0.5, (tall - guide.size.y) * 0.5)
	stops_panel.position = Vector2((wide - stops_panel.size.x) * 0.5, (tall - stops_panel.size.y) * 0.5)

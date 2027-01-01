extends CanvasLayer
## The screen of the story, out of Atum World's panels: the hour and how one is, what comes next, a map of the streets, a card about the place, the speed, and film titles at the beginning and the end.
## On the open road it steps back by itself and leaves the sign, the speed and what is urgent. See docs/quiet-drive.md.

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
const Tools := preload("res://addons/anka_world/interface/tools.gd")
const Tuck := preload("res://addons/anka_world/interface/tuck.gd")
const Counter := preload("res://story/counter.gd")
const Words := preload("res://story/words.gd")
const MPH := 0.44704
## The panels leave after SETTLE seconds at CRUISE metres a second or more, and come back below SLOW. Between the two nothing changes, so a bend does not
## bring them back.
const CRUISE := 10.0
const SLOW := 6.0
const SETTLE := 8.0
## How long new directions are shown, and from how far before the place they are shown again.
const FRESH := 8.0
const SOON := 1609.344
const PINS := {"cafe": Color("5b3a29"), "hotel": Color("6a4c93"), "charge": Color("2a9d8f"), "fuel": Color("c87d28"), "restroom": Color("4a6fa5")}

## The panels that can be put away, each with the edge where its tab stays.
const PANELS := ["trip", "next", "map", "guide", "speed", "keys"]
# The headings of the list of keys, from the copywriter's words.
const DRIVING := "Driving"
const FOOT := "On foot"
const TRIP := "Trip"
const CAMERA := "Camera"
const SCREEN := "Screen"

var keys := Keys.new([
	{"id": "auto", "keys": [KEY_G], "shows": "G", "says": "Autopilot, for everything", "group": DRIVING, "hint": true},
	{"id": "faster", "keys": [KEY_EQUAL, KEY_KP_ADD], "shows": "+", "says": "Cruise faster", "in": ["car"], "group": DRIVING, "hint": true},
	{"id": "slower", "keys": [KEY_MINUS, KEY_KP_SUBTRACT], "shows": "-", "says": "Cruise slower", "in": ["car"], "group": DRIVING, "hint": true},
	{"id": "brake", "keys": [KEY_SPACE], "shows": "Space", "says": "Handbrake", "in": ["car"], "group": DRIVING},
	{"id": "leave", "keys": [KEY_F], "shows": "F", "says": "Get out", "in": ["car"], "group": DRIVING, "hint": true},
	{"id": "window", "keys": [KEY_J], "shows": "J", "says": "Window", "in": ["car"], "group": DRIVING},
	{"id": "arm", "keys": [KEY_K], "shows": "K", "says": "Arm out, hold", "in": ["car"], "group": DRIVING},
	{"id": "lights", "keys": [KEY_L], "shows": "L", "says": "Lights", "in": ["car"], "group": DRIVING},
	{"id": "rescue", "keys": [KEY_R], "shows": "R", "says": "Back on the road", "in": ["car"], "group": DRIVING},
	{"id": "move", "keys": [KEY_W, KEY_A, KEY_S, KEY_D], "shows": "WASD", "says": "Walk and drive", "group": FOOT, "hint": true},
	{"id": "run", "keys": [KEY_SHIFT], "shows": "Shift", "says": "Run", "in": ["foot"], "group": FOOT},
	{"id": "enter", "keys": [KEY_F], "shows": "F", "says": "Get in", "in": ["foot"], "group": FOOT},
	{"id": "use", "keys": [KEY_E], "shows": "E", "says": "Use, sit, talk", "in": ["foot", "car"], "group": FOOT},
	{"id": "order", "keys": [KEY_Q], "shows": "Q", "says": "Order the usual", "in": ["foot"], "group": FOOT},
	{"id": "eat", "keys": [KEY_3], "shows": "3", "says": "Take a bite", "group": FOOT},
	{"id": "sip", "keys": [KEY_4], "shows": "4", "says": "Take a sip", "group": FOOT},
	{"id": "stops", "keys": [KEY_T], "shows": "T", "says": "Stops", "group": TRIP, "hint": true},
	{"id": "advance", "keys": [KEY_N], "shows": "N", "says": "Ride ahead", "group": TRIP},
	{"id": "guidebook", "keys": [KEY_SEMICOLON], "shows": ";", "says": "Trip guide", "group": TRIP},
	{"id": "skip", "keys": [KEY_ENTER], "shows": "Enter", "says": "Continue", "group": TRIP},
	{"id": "tips", "keys": [KEY_I], "shows": "I", "says": "Show or hide tips", "group": TRIP},
	{"id": "who", "keys": [KEY_8], "shows": "8", "says": "Change character", "group": TRIP},
	{"id": "view", "keys": [KEY_C, KEY_V], "shows": "C", "says": "View", "in": ["car", "foot"], "group": CAMERA, "hint": true},
	{"id": "photo", "keys": [KEY_7], "shows": "7", "says": "Take a photo", "group": CAMERA},
	{"id": "film", "keys": [KEY_6], "shift": true, "shows": "Shift + 6", "says": "Film camera", "group": CAMERA},
	{"id": "album", "keys": [KEY_P], "shows": "P", "says": "Album", "group": CAMERA},
	{"id": "screen", "keys": [KEY_X], "shows": "X", "says": "Car screen", "group": SCREEN, "hint": true},
	{"id": "tabs", "keys": [KEY_TAB], "shows": "Tab", "says": "Panels to the edge", "group": SCREEN},
	{"id": "hide", "keys": [KEY_U], "shows": "U", "says": "Hide everything", "group": SCREEN},
	{"id": "guide", "keys": [KEY_H], "shows": "H", "says": "All keys", "group": SCREEN, "hint": true},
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
var tools := Tools.new()
var tuck := Tuck.new()
var counter := Counter.new()
## What the map says of where one is.
var area := ""
var street := ""
var guide := Legend.new()
var stops_panel := PanelContainer.new()
var stops_title := Label.new()
var stops_rows := VBoxContainer.new()
var stop_buttons := {}
var track_buttons := {}
var game
var _directions := Directions.new()
## The panels have stepped back while the car cruises.
var quiet := false
## Nothing but the world, until the player asks for the words again.
var hidden := false
## The page shows a card about a real place, or the car's screen, where our own card is: that waits behind it.
var reading := false
## The car's screen is open. It tells the hour, the charge and the next stop itself.
var screen := false
## Changing surveys under the same moving car should not change the player's view.
var driving_across := false
var _cruised := 0.0
var _directions_left := 0.0
var _told := ""
var _brief := false
var _open_road := false
var _notice := ""
var _notice_left := 0.0


func setup(for_game) -> void:
	game = for_game
	add_child(glass)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in [logo, stats, cue, chart, card, pace, source, lesson, tools]: glass.add_child(part)
	tools.pressed.connect(press)
	lesson.dismissed.connect(func(): game.act("tips"))
	for legend in [hint, notice, guide]:
		glass.add_child(legend)
		legend.font = Look.inter(560)
		legend.plate = Look.plate
	guide.columns = PackedFloat32Array([212, 212, 212, 196, 212])
	guide.pad = Vector2(28, 22)
	guide.show_rows(keys.guide())
	guide.visible = false
	var tabs: Dictionary = Words.at("hud.tabs")
	for row in [["trip", stats, SIDE_TOP, Vector2(1, 0)], ["next", cue, SIDE_TOP, Vector2(1, 0)], ["map", chart, SIDE_LEFT, Vector2(1, 0)], ["guide", card, SIDE_RIGHT, Vector2(0, 0)],
			["speed", pace, SIDE_RIGHT, Vector2(1, 0)], ["keys", tools, SIDE_BOTTOM, Vector2(1, 0)]]:
		tuck.add(row[0], row[1], tabs["journal" if row[0] == "guide" else row[0]], row[2], row[3])
	tuck.hides = Words.line("hud.tuck")
	tuck.changed.connect(func(_id, _away): game._save_now.call_deferred())
	glass.add_child(tuck)
	counter.setup(game)
	_setup_stops_panel()
	glass.add_child(counter)
	cue.most = 500.0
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
	# On the open road one wants to see the next bends, in town the next corner.
	var open_road: bool = game.road != null
	if open_road != _open_road or chart.zoom == 0.42: chart.zoom = 0.4 if open_road else 0.9
	_open_road = open_road


func say(words: String, seconds := 4.5) -> void:
	_notice = words
	_notice_left = seconds if words != "" else 0.0


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if game._typing: return
	var id: String = keys.pressed(event, game.state())
	if id == "":
		if event.keycode == KEY_SPACE and game.card_open(): game.act("skip_all")
		elif event.keycode == KEY_ESCAPE:
			counter.close()
			set_stops_open(false)
			guide.visible = false
	else: press(id)


## What a key or a button asks for.
func press(id: String) -> void:
	if game.album.film and id in ["guide", "stops", "tips", "advance", "hide", "tabs"]: game.album.toggle_film()
	# Whoever asks for something to read gets the panels too.
	if id in ["guide", "stops", "tips"]: _wake()
	if id == "guide":
		if stops_open(): set_stops_open(false)
		guide.visible = not guide.visible
	elif id == "stops":
		guide.visible = false
		toggle_stops()
	elif guide.visible and id != "tips": return
	# Nobody drives, boards or changes behind an open list.
	elif stops_open(): return
	elif id == "hide": set_hidden(not hidden)
	elif id == "tabs": set_tabs(tuck.away().size() < PANELS.size())
	else: game.act(id)


## Every panel to its tab, or all of them back.
func set_tabs(on: bool) -> void:
	if game.card_open(): return
	for id in PANELS: tuck.put_away(id, on)
	if on: say(Words.line("hud.all_away", {"key": action_cap("tabs")}), 2.5)
	else: say(Words.line("hud.all_back"), 1.8)


func _wake() -> void:
	quiet = false
	_cruised = 0.0


## Only the world, or everything again. Titles, the curtain, the list of keys, the stops and notices are never hidden.
func set_hidden(on: bool) -> void:
	if on and not game.can_choose_stop(): return
	if hidden and not on: _wake()
	hidden = on
	if on: say(Words.line("hud.all_away", {"key": action_cap("hide")}), 2.5)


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
	track_buttons.clear()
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
		var sid := str(row.id)
		if not game.journey.line.stop_by_id(sid).is_empty() and not game.journey.line.is_stop_done(sid) and not row.earned:
			var follow := Button.new()
			var now: bool = str(game.wayside.tracked().get("id", "")) == sid
			follow.text = Words.line("way.tracked", {"place": ""}).trim_suffix(" .") if now else Words.line("way.track")
			follow.disabled = now and game.tracked == ""
			Counter._dress(follow, now)
			follow.pressed.connect(func() -> void:
				game.track(sid)
				refresh_stops())
			line.add_child(follow)
			track_buttons[sid] = follow
		if bool(row.can_load):
			var btn := Button.new()
			btn.text = "Start here"
			Counter._dress(btn)
			btn.pressed.connect(func() -> void: game.start_at_stop(sid))
			line.add_child(btn)
			stop_buttons[sid] = btn
		stops_rows.add_child(line)


# Sitting and standing share the context-sensitive Use key.
func action_cap(action_id: String) -> String:
	return keys.cap("use" if action_id == "sit" else action_id)


# Miles as on the signs there, and feet when it is near.
static func far(metres: float) -> String:
	return "%d ft" % roundi(snappedf(metres / 0.3048, 10.0)) if metres < 160.0 else "%.1f mi" % (metres / 1609.344)


## A connected road to the next place: {name, metres, road, instruction}. The game sends it as `coast` only while such a road is driven.
static func leg_of(info: Dictionary) -> Dictionary:
	var told = info.get("coast", {})
	return told if told is Dictionary and str(told.get("name", "")) != "" else {}


## Says on the sign what fits there, and returns directions that are too long for it.
static func leg_cue(sign: Cue, leg: Dictionary) -> String:
	var metres := float(leg.get("metres", INF))
	var on := str(leg.get("road", ""))
	var turn := str(leg.get("instruction", ""))
	var below := " · ".join(PackedStringArray([on, turn].filter(func(words): return words != "")))
	var fits := Look.wide(below, Look.inter(500), 12) <= sign.most - 83.0
	sign.show_cue("arrive" if metres < 160.0 else "straight", far(maxf(metres, 0.0)) if is_finite(metres) else "", str(leg.name), below if fits else on)
	return "" if fits else turn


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
	if film or (curtain.busy and not driving_across): hidden = false
	if film:
		_wake()
		return
	var seated: bool = game.state() == "car"
	var level := {}
	for row in info.gauges: level[row.id] = row.value / 100.0
	stats.show_state(info.clock, [["food", level.food], ["water", level.water], ["comfort", level.comfort], ["rest", level.energy], ["battery", level.battery]], info.purse)
	_settle(dt, game.ride.driver.speed() if seated else 0.0)
	# An empty battery needs R, and that is told among the keys.
	if seated and level.battery <= 0.0: hidden = false
	var pin: Dictionary = info.pin
	var ns: Dictionary = info.get("next_stop", {})
	var leg := leg_of(info) if seated else {}
	var route := {}
	if leg.is_empty() and seated and game.road == null and game.ride and not pin.is_empty():
		route = _directions.follow(game.ride.driver, game.journey.town_goal(pin), dt)
	var long_directions := ""
	var follows: Dictionary = game.wayside.tracked() if game.tracked != "" else {}
	if not follows.is_empty() and str(follows.id) != str(ns.get("stop", {}).get("id", "")):
		cue.show_cue("straight", "Next stop", "%s · %s" % [follows.name, far(game.wayside.metres())], str(leg.get("road", info.area)))
	elif leg: long_directions = leg_cue(cue, leg)
	elif not ns.is_empty():
		var stop: Dictionary = ns.stop
		var step: Dictionary = ns.step
		var ns_pin: Dictionary = ns.pin
		var step_text := Line.format_actions(str(step.get("text", "")), action_cap)
		if ns_pin.get("elsewhere", false):
			cue.show_cue("straight", "Next stop", str(stop.name), "N   Ride ahead")
		elif not bool(ns.get("playable", true)):
			cue.show_cue("straight", "Next stop", str(stop.name), "N   Ride ahead")
		elif str(ns_pin.get("stretch", "")) != "" and (game.road == null or game.road.here == null or game.road.here.id != str(ns_pin.stretch)):
			cue.show_cue("straight", "Next stop", str(stop.name), step_text if step_text != "" else "Highway 1 North")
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
		cue.show_cue("straight", "Next stop", pin.name, "Highway 1 North")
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
	area = info.area
	street = info.street
	_show_route(seated, info, level.battery)
	pace.visible = seated
	if seated:
		var speed: float = game.ride.driver.speed()
		pace.show_pace(roundi(absf(speed) / MPH), "mph", "R" if speed < -0.1 else "D", absf(speed) / MPH / game.CRUISE_MOST,
			Words.line("hud.cruise_label", {"mph": game.cruise}) if game.cruise > 0 else "Model Y", float(game.cruise) / game.CRUISE_MOST if game.cruise > 0 else -1.0)
	_directions_left = maxf(0.0, _directions_left - dt)
	if long_directions != _told:
		_told = long_directions
		_directions_left = FRESH
	# While a road is driven the guide tells the way there, not the errand of an earlier stop.
	if leg: card.show_card({"kicker": str(leg.get("road", "")).to_upper(), "title": str(leg.name).get_slice(" · ", 0), "story": long_directions} if long_directions else {})
	else: card.show_card(info.story)
	source.text = info.credit
	var rows: Array = []
	var les: Dictionary = ns.get("lesson", {})
	if stops_open() or guide.visible or counter.visible or game.pilot.on or (leg and les.has("at")): les = {}
	lesson.present(les, Line.format_actions(str(les.get("text", "")), action_cap), action_cap)
	if info.extra_hints:
		rows.append(info.extra_hints)
	_show_tools(seated)
	# What only waits, such as food and the ride ahead, steps back with the panels. What has to be done now stays.
	var waits := ["eat", "sip", "advance"].map(action_cap)
	var urgent: Array = info.extra_hints.filter(func(row): return not row[0] in waits)
	_brief = quiet and (_brief or hint.modulate.a <= 0.0)
	hint.show_rows([urgent] if _brief else rows)
	hint.visible = not hint.rows.is_empty() and not counter.visible
	var low: bool = level.values().any(func(share): return share <= stats.low)
	for part in [logo, stats, chart, source, tools]: part.visible = true
	for part in [logo, lesson, tools]: _fade(part, not quiet, dt)
	# The way ahead stays in sight on the open road.
	_fade(chart, true, dt)
	_fade(stats, not screen and (not quiet or low), dt)
	_fade(card, not reading and not screen and (not quiet or (long_directions != "" and (_directions_left > 0.0 or float(leg.get("metres", INF)) < SOON))), dt)
	_fade(hint, not quiet or (_brief and not urgent.is_empty()), dt)
	_fade(cue, not screen, dt)
	_fade(pace, true, dt)
	# Whose map and pictures these are is told at all times, and beside the keys if the words are hidden.
	_fade(source, true, dt, guide.visible)
	notice.show_rows([[["", _notice, 1.0]]] if _notice_left > 0.0 else [])
	_lay_out(get_viewport().get_visible_rect().size, dt)


# The way to the stop that is followed, or on foot the way to walk, and how far it is.
func _show_route(seated: bool, info: Dictionary, battery: float) -> void:
	var side = game.wayside
	var line: PackedVector2Array = side.drive()
	var along: float = side.along
	if not seated and side.way.size() > 1:
		line = PackedVector2Array()
		for p: Vector3 in side.way: line.append(Vector2(p.x, p.z))
		along = 0.0
	chart.show_route(line)
	var to: Dictionary = side.tracked()
	var metres: float = side.metres()
	var foot := Words.line("way.label", {"place": str(to.name).get_slice(" · ", 0), "far": far(metres)}) if not to.is_empty() and metres >= 0.0 else str(info.street)
	chart.show_place(Vector2(game.walker.body.x, game.walker.body.z), game.ride.car.rotation.y if seated else game.yaw, along, info.area, "%d%%" % roundi(battery * 100.0), foot)


func _show_tools(seated: bool) -> void:
	var row := [{"id": "auto", "icon": "wheel", "label": "Autopilot", "key": action_cap("auto"), "on": game.pilot.on}]
	if seated: row.append_array([{"id": "slower", "icon": "less"}, {"id": "faster", "icon": "more"}])
	row.append_array([{"id": "screen", "icon": "seat" if not seated else "map", "label": Words.line("hud.tabs.screen"), "key": action_cap("screen")},
		{"id": "stops", "icon": "arrive", "label": "Stops", "key": action_cap("stops")}, {"id": "photo", "icon": "photo"}, {"id": "guide", "icon": "keys"}])
	tools.show_tools(row)


func _settle(dt: float, speed: float) -> void:
	if speed < SLOW: _wake()
	elif speed >= CRUISE: _cruised += dt
	quiet = _cruised >= SETTLE


# Out slowly, so that nobody notices, and back at once when needed. A panel that is gone takes no click.
func _fade(part: Control, on: bool, dt: float, always := false) -> void:
	on = on and (not hidden or always)
	# A picture without time, as while a road is restored, shows how things stand.
	part.modulate.a = move_toward(part.modulate.a, 1.0 if on else 0.0, dt / (0.25 if on else 0.9) if dt > 0.0 else 1.0)
	part.visible = part.visible and part.modulate.a > 0.0


func _lay_out(size: Vector2, dt := 0.0) -> void:
	var k := clampf(minf(size.x / 1280.0, size.y / 720.0), 0.5, 3.0)
	glass.scale = Vector2.ONE * k
	var wide := size.x / k
	var tall := size.y / k
	logo.position = Vector2(36, 37)
	lesson.position = Vector2(36, 91)
	stats.position = Vector2((wide - stats.size.x) * 0.5, 32)
	# The sign moves up into the place of the gauges, and a notice down into that of the keys.
	cue.position = Vector2((wide - cue.size.x) * 0.5, lerpf(32.0, 88.0, stats.modulate.a))
	card.position = Vector2(wide - 36.0 - card.size.x, 32)
	chart.position = Vector2(36, tall - 29.0 - chart.size.y)
	source.position = Vector2(48, tall - 22.0)
	pace.position = Vector2(wide - 36.0 - pace.size.x, tall - 12.0 - pace.size.y)
	tools.position = Vector2((wide - tools.size.x) * 0.5, tall - tools.size.y - 20.0)
	# What can be done here stands above the buttons and comes down when they leave.
	hint.position = Vector2((wide - hint.size.x) * 0.5, tall - hint.size.y - lerpf(24.0, 76.0, tools.modulate.a if tools.visible and not tuck.is_away("keys") else 0.0))
	counter.size = counter.custom_minimum_size
	counter.position = Vector2((wide - counter.size.x) * 0.5, (tall - counter.size.y) * 0.5)
	notice.position = Vector2((wide - notice.size.x) * 0.5, lerpf(hint.position.y + hint.size.y, hint.position.y - 12.0, hint.modulate.a if hint.visible else 0.0) - notice.size.y)
	guide.position = Vector2((wide - guide.size.x) * 0.5, (tall - guide.size.y) * 0.5)
	stops_panel.position = Vector2((wide - stops_panel.size.x) * 0.5, (tall - stops_panel.size.y) * 0.5)
	tuck.lay(Vector2(wide, tall), dt)

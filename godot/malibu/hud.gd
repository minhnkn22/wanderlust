extends CanvasLayer
const Legend := preload("res://addons/anka_world/interface/legend.gd")
const Marks := preload("res://addons/anka_world/interface/marks.gd")
const Look := preload("res://addons/anka_world/interface/look.gd")
const Gauges := preload("res://addons/anka_world/interface/gauges.gd")
const Tools := preload("res://addons/anka_world/interface/tools.gd")
const Cue := preload("res://addons/anka_world/interface/cue.gd")
const Pace := preload("res://addons/anka_world/interface/pace.gd")
const Chart := preload("res://addons/anka_world/interface/chart.gd")
const Card := preload("res://addons/anka_world/interface/card.gd")
const GUIDE_PREFS := "user://malibu-one-guide.cfg"
const PINS := {"shop": ["M", "5b3a29"], "pier": ["P", "31566b"], "point": ["S", "0f7f86"], "dunes": ["H", "6a4c93"]}
var hidden := false
# Everything that is always there: the hour and how one is, the map, what comes next, the guide, the speed and the buttons. Laid out for 1280 by 720.
var glass := Control.new()
var logo := Label.new()
var stats := Gauges.new()
var tools := Tools.new()
var view_button := Tools.new()
var keys_button := Tools.new()
var cue := Cue.new()
var pace := Pace.new()
var chart := Chart.new()
var card := Card.new()
var source := Label.new()
# Music, and whatever is not as usual.
var trip := Label.new()
# What to do now, what is in the bag, every key, and marks in the world.
var hint := Legend.new()
var supplies := Legend.new()
var sheet := Legend.new()
# Where one can go.
var places := Legend.new()
var marks := Marks.new()
# Who made what the game is built with, below the keys. The rest is in NOTICES.txt.
var thanks := Label.new()
# The keys for driving, walking and sitting show themselves for a while the first times. How long each has been seen, in seconds.
var told := {}
var told_at := 0
var stories := []
var photos := {}
var seen := {}
var story_here := ""
var story := 0
var way: Dictionary


func _ready():
	add_child(marks)
	add_child(glass)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in [logo, stats, tools, view_button, keys_button, cue, pace, chart, card, source]: glass.add_child(part)
	logo.text = "WANDERLUST"
	logo.add_theme_font_override("font", Look.LOGO)
	source.text = "Map © OpenStreetMap contributors"
	source.add_theme_font_override("font", Look.inter(500))
	for row in [[logo, 26, 0.45], [source, 9, 0.6]]:
		row[0].mouse_filter = Control.MOUSE_FILTER_IGNORE
		row[0].add_theme_font_size_override("font_size", row[1])
		row[0].add_theme_color_override("font_shadow_color", Color(0, 0, 0, row[2]))
	card.heading = "Coast guide"
	_read()
	for label in [trip]:
		add_child(label)
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_font_override("font", Look.inter(560))
		label.add_theme_color_override("font_color", Color("fffaf2"))
		var box := StyleBoxFlat.new()
		box.bg_color = hint.plate
		box.set_corner_radius_all(12)
		box.content_margin_left = 16
		box.content_margin_right = 16
		box.content_margin_top = 10
		box.content_margin_bottom = 10
		label.add_theme_stylebox_override("normal", box)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for legend in [hint, supplies, places, sheet]:
		add_child(legend)
		legend.font = Look.inter(560)
		legend.plate = Look.plate
	add_child(thanks)
	thanks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thanks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	thanks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	thanks.add_theme_font_size_override("font_size", 11)
	thanks.add_theme_color_override("font_color", Color(1, 0.98, 0.95, 0.75))
	places.columns = PackedFloat32Array([300])
	places.pad = Vector2(24, 18)
	sheet.text_size = 14
	sheet.leading = 5.0
	sheet.pad = Vector2(28, 22)
	sheet.plate = Color(Look.plate, 0.95)
	sheet.columns = PackedFloat32Array([300, 300, 300])
	var under := StyleBoxFlat.new()
	under.bg_color = sheet.plate
	under.set_corner_radius_all(12)
	under.set_content_margin_all(10)
	under.content_margin_left = 28
	under.content_margin_right = 28
	thanks.add_theme_stylebox_override("normal", under)
	# As wide as the keys from the start: how high its lines are is only known a frame later, and a pause draws one.
	thanks.custom_minimum_size.x = sheet.pad.x * 2.0
	for width in sheet.columns: thanks.custom_minimum_size.x += width


const ACTIONS := {
	"stand": "Stand up",
	"sit": "Sit",
	"plug": "Plug in",
	"unplug": "Unplug",
	"park": "Park by the charger",
	"full": "Fully charged",
	"pickup": "Pick up cold brew",
	"finish": "Finish your coffee first",
	"wc": "Restroom",
	"cross": "Press to cross",
}


func prompt(g, id: String) -> String:
	if g.road.home.actions.has(id):
		return g.road.home.actions[id].label
	if id in ["pay", "order"]:
		var label := "Pay" if id == "pay" else "Order cold brew"
		return label + " · $%.2f" % (g.route.goods.coffee[1] / 100.0)
	if id in ["water", "food"]:
		var goods: Array = g.route.goods[id]
		return "Buy %s · $%.2f" % [goods[0], goods[1] / 100.0]
	return ACTIONS.get(id, "")


func display(g):
	update_light(g)
	visible = not hidden or g.paused
	if not visible:
		return
	var busy: bool = g.paused or g.guide
	_panels(g, busy)
	var also := PackedStringArray()
	if g.freeze_clock: also.append("Time held (O)")
	if g.music_track or g.paused or g.music_hint_time > 0:
		also.append("%s   ·   %d%%" % [g.MUSIC[g.music_track], roundi(g.music_volume * 100)] + ("   ·   Paused" if g.music_paused else ""))
		if g.music_hint_time > 0 and not g.paused:
			also.append("U Pause / resume   ·   [ ] Volume" if g.music_track else "Y Choose music")
	if g.muted: also.append("Audio muted   ·   M Unmute")
	trip.text = "\n".join(also)
	trip.visible = trip.text != ""
	marks.show_marks(g.camera, [] if g.paused or g.guide else g.offers())
	var rows := []
	if g.notice_time > 0: rows.append([["", g.toast, 1.0]])
	var action := prompt(g, g.interaction())
	if action and not g.paused and not marks.marks.any(func(m): return m.near >= 1.0):
		rows.append([["" if g.interaction() in ["finish", "full"] else "E", action, 1.0]])
	if g.paused:
		rows.append([["Esc", "Resume", 1.0], ["F5", "Save trip"], ["F9", "Load trip"], ["?", "Keys"]])
	else:
		var shown := controls(g)
		if shown: rows.append(shown)
	hint.show_rows(rows)
	supplies.show_rows([] if g.paused or g.guide or g.choosing > 0.0 else carried(g))
	places.show_rows(offered(g) if g.choosing > 0.0 and not g.paused and not g.guide else [])
	sheet.show_rows(keys(g) if g.paused or g.guide else [])
	var size := get_viewport().get_visible_rect().size
	var scale_factor := clampf(minf(size.x / 1280.0, size.y / 720.0), 0.5, 3.0)
	trip.reset_size()
	for part in [trip, hint, supplies, places]: part.scale = Vector2.ONE * scale_factor
	_lay_out(size, scale_factor)
	trip.position = Vector2(36, 90) * scale_factor
	hint.position = Vector2((size.x - hint.size.x * scale_factor) * 0.5, size.y - (hint.size.y + (20.0 if busy else 72.0)) * scale_factor)
	places.position = Vector2((size.x - places.size.x * scale_factor) * 0.5, maxf(12.0, (size.y - places.size.y * scale_factor) * 0.36))
	supplies.position = Vector2(size.x - (supplies.size.x + 36.0) * scale_factor, size.y - (supplies.size.y + (155.0 if g.driving else 24.0)) * scale_factor)
	thanks.visible = sheet.visible and thanks.text != ""
	if sheet.visible:
		# As wide as the keys, and as much smaller on a small window.
		thanks.size = Vector2(sheet.size.x, 0)
		var under := thanks.get_combined_minimum_size().y + 8.0 if thanks.visible else 0.0
		var top := 88.0 * scale_factor
		var fit := minf(scale_factor, minf((size.x - 24) / sheet.size.x, (hint.position.y - 12.0 - top) / (sheet.size.y + under)))
		sheet.scale = Vector2.ONE * fit
		sheet.position = Vector2((size.x - sheet.size.x * fit) * 0.5, top + maxf(0.0, (hint.position.y - 12.0 - top - (sheet.size.y + under) * fit) * 0.5))
		thanks.scale = sheet.scale
		thanks.position = sheet.position + Vector2(0, sheet.size.y + 8.0) * fit


func _read() -> void:
	way = JSON.parse_string(FileAccess.get_file_as_string("res://data/chart.json"))
	var plan := {}
	for kind in ["water", "sand"]: plan[kind] = [_line(way[kind])]
	for kind in ["blocks", "green"]: plan[kind] = way[kind].map(_line)
	plan.roads = way.roads.map(func(road): return [road[0], _line(road[1])])
	plan.route = _line(way.route)
	chart.show_ground(plan)
	stories = JSON.parse_string(FileAccess.get_file_as_string("res://data/guide.json"))
	for row in stories:
		if photos.has(row.photo): continue
		var image := Image.new()
		if image.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://data/guide/%s.webp.bin" % row.photo)) != OK: continue
		image.resize(640, roundi(640.0 * image.get_height() / image.get_width()), Image.INTERPOLATE_LANCZOS)
		photos[row.photo] = ImageTexture.create_from_image(image)


static func _line(points: Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	for p in points: line.append(Vector2(p[0], p[1]))
	return line


# The buttons do what their keys do, so there is one way for each thing to happen.
func listen(g) -> void:
	var keep: bool = not g.capture
	var press := func(id: String) -> void:
		if g.capture or (g.waiting and id not in ["pause", "sound"]): return
		match id:
			"auto": g.press(KEY_G)
			"travel": g.press(KEY_T)
			"sound": g.press(KEY_M)
			"photo": g.press(KEY_7)
			"pause": g.press(KEY_ESCAPE)
			"view": g.press(KEY_C)
			"keys": g.press(KEY_SLASH, true)
	for row in [tools, view_button, keys_button]: row.pressed.connect(press)
	card.asked.connect(func(what: String) -> void:
		story = posmod(story + (1 if what == "next" else -1), stories.size())
		if keep: _remember())
	card.turned.connect(func() -> void: if keep: _remember())
	if not keep: return
	var prefs := ConfigFile.new()
	if prefs.load(GUIDE_PREFS) != OK: return
	var before = prefs.get_value("guide", "seen", [])
	if before is Array: for id in before: if stories.any(func(row): return row.id == id): seen[id] = true
	card.folded = prefs.get_value("guide", "folded", false) == true


func _remember() -> void:
	var prefs := ConfigFile.new()
	prefs.set_value("guide", "seen", seen.keys())
	prefs.set_value("guide", "folded", card.folded)
	prefs.save(GUIDE_PREFS)


# Miles as on the signs there, and feet when it is near.
static func far(metres: float) -> String:
	return "%d ft" % roundi(snappedf(metres / 0.3048, 10.0)) if metres < 160.0 else "%.1f mi" % (metres / 1609.344)


func _panels(g, busy: bool) -> void:
	var minutes := int(g.hour * 60)
	stats.show_state("%d:%02d %s" % [int(g.hour) % 12 if int(g.hour) % 12 else 12, minutes % 60, "AM" if minutes < 720 else "PM"],
		[["food", g.food / 100.0], ["water", g.water / 100.0], ["comfort", g.comfort / 100.0], ["rest", g.energy / 100.0], ["battery", g.battery / 100.0]], "$%.2f" % (g.cash / 100.0))
	tools.show_tools([{"id": "auto", "icon": "wheel", "label": "Auto on" if g.assist else "Autopilot", "on": g.assist}, {"id": "travel", "icon": "map", "label": "Travel", "on": g.choosing > 0.0},
		{"id": "sound", "icon": "silent" if g.muted else "sound"}, {"id": "photo", "icon": "photo"}, {"id": "pause", "icon": "play" if g.paused else "pause"}])
	view_button.show_tools([{"id": "view", "icon": "seat", "label": "Camera", "key": "C"}])
	keys_button.show_tools([{"id": "keys", "icon": "keys", "label": "Controls", "key": "?"}])
	for part in [chart, card, view_button, keys_button, source]: part.visible = not busy
	pace.visible = g.driving and not busy
	if busy:
		cue.show_cue("")
		return
	var at: float = g.station if g.driving else g.foot_s
	var target: Dictionary = g.route.destinations[g.destination]
	var left: float = target.s - at
	if g.charging: cue.show_cue("battery", "%d%%" % g.battery, "Charging" if g.charge_left > 0 else "Full, still plugged in", "%d seconds left" % ceili(g.charge_left) if g.charge_left > 0 else "Unplug before you drive on")
	elif absf(left) < 3.0: cue.show_cue("")
	else: cue.show_cue("arrive" if absf(left) < 160.0 else "straight", far(absf(left)), g.place(g.destination), "Pacific Coast Hwy")
	pace.show_pace(roundi(absf(g.speed) / g.route.mph), "mph", g.gear, absf(g.speed) / g.route.mph / 155.0, "Model Y")
	chart.day = g.hour > 6.4 and g.hour < 18.2
	chart.head_for(signi(roundi(left / 3.0)))
	var pins := []
	for id in g.route.destinations:
		var stop: Dictionary = g.route.destinations[id]
		var where: Vector3 = g.road.pose(stop.s, stop.x).origin
		pins.append({"at": Vector2(where.x, where.z), "letter": PINS[id][0], "colour": Color(PINS[id][1])})
	if not g.driving: pins.append({"at": Vector2(g.car.position.x, g.car.position.z), "letter": "Y", "colour": Look.route})
	chart.pins = pins
	var here: Vector3 = g.car.position if g.driving else g.feet
	chart.show_place(Vector2(here.x, here.z), g.car.rotation.y if g.driving else g.facing, (at - way.from) / way.step, "Malibu",
		"%d%% · %d mph" % [g.battery, g.cruise_mph] if g.driving else "%d%%" % g.battery, "Pacific Coast Hwy")
	_tell(g, at)


# The nearest story within its reach, or the one about the whole coast. Leafing on holds until one comes to another place.
func _tell(g, at: float) -> void:
	var best := 0
	for i in range(1, stories.size()):
		if absf(stories[i].s - at) < stories[i].radius and (best == 0 or absf(stories[i].s - at) < absf(stories[best].s - at)): best = i
	if stories[best].id != story_here:
		story_here = stories[best].id
		story = best
	var row: Dictionary = stories[story]
	if not seen.has(story_here):
		seen[story_here] = true
		if not g.capture: _remember()
	card.show_card({"kicker": row.kicker, "title": row.title, "story": row.story, "photo": photos.get(row.photo), "focus": row.focus, "credit": row.credit}, "%d / %d visited" % [seen.size(), stories.size()])


func _lay_out(size: Vector2, k: float) -> void:
	glass.scale = Vector2.ONE * k
	var wide := size.x / k
	var tall := size.y / k
	logo.position = Vector2(72, 37)
	view_button.position = Vector2(252, 32)
	tools.position = Vector2(wide - 36.0 - tools.size.x, 32)
	stats.position = Vector2(clampf((wide - stats.size.x) * 0.5 - 28.0, 252.0 + view_button.size.x + 12.0, maxf(0.0, tools.position.x - stats.size.x - 12.0)), 32)
	cue.position = Vector2((wide - cue.size.x) * 0.5, 88)
	card.position = Vector2(wide - 36.0 - card.size.x, 100)
	chart.position = Vector2(36, tall - 29.0 - chart.size.y)
	source.position = Vector2(48, tall - 22.0)
	pace.position = Vector2(wide - 36.0 - pace.size.x, tall - 12.0 - pace.size.y)
	keys_button.position = Vector2((wide - keys_button.size.x) * 0.5, tall - 21.0 - keys_button.size.y)


# The few keys that matter where the player is, until they have been there for a while. After that they are behind the button below.
func controls(g) -> Array:
	var now := Time.get_ticks_msec()
	var passed := clampf((now - told_at) / 1000.0, 0.0, 0.1)
	told_at = now
	if g.driving and g.gear == "R": return [["S", "Back up"], ["W", "Drive"], ["A D", "Steer"], ["X", "Drive gear"]]
	if not g.driving and not g.seated and g.running and minf(minf(g.water, g.food), g.energy) < 8.0:
		return [["", "Running on empty · eat, drink or rest at home", 1.0]]
	var where := "wheel" if g.driving else ("seat" if g.seated else "foot")
	told[where] = told.get(where, 0.0) + passed
	if told[where] > 20.0: return []
	if g.driving: return [["WASD", "Drive"], ["Space", "Brake"], ["F", "Get out"], ["G", "Take over" if g.assist else "Drive for me"]]
	if g.seated: return [["Drag", "Look around"], ["C", "Camera"]]
	return [["WASD", "Walk"], ["Shift", "Run"], ["Space", "Jump"], ["F", "Get in"]]


# Every stop with its number, and how far it is.
func offered(g) -> Array:
	var rows := [[["", "WHERE TO?", 1.0]]]
	var ids: Array = g.route.destinations.keys()
	for i in ids.size():
		var away := absf(g.route.destinations[ids[i]].s - (g.station if g.driving else g.foot_s))
		rows.append([[str(i + 1), g.place(ids[i]) + ("   ·   here" if away < 3.0 else "   ·   " + far(away)), 1.0 if ids[i] == g.destination else 0.6]])
	rows.append([["", "The car drives you there · or take the wheel", 0.6]])
	return rows


# What is in reach, with the key that uses it.
func carried(g) -> Array:
	var rows := []
	if g.sips:
		rows.append([["4", "Sip %s · %d left" % [g.route.goods.coffee[0].to_lower(), g.sips], 1.0]])
	elif g.order == "paid":
		rows.append([["", "%s waiting at the counter" % g.route.goods.coffee[0], 1.0]])
	if g.bag or g.food < 45 or g.water < 45 or g.sip_time > 0:
		rows.append([["2", "%s · %d ml" % [g.route.goods.water[0], g.quarters * 125]]])
		rows.append([["1", "%s · %d" % [g.route.goods.food[0], g.snacks]]])
	else:
		rows.append([["B", "Bag"]])
	return rows


func keys(g) -> Array:
	var on := func(value: bool) -> String: return "On" if value else "Off"
	var driving := [["", "DRIVING", 1.0], ["WASD", "Drive and steer"], ["Space", "Handbrake"], ["X", "Reverse or drive"],
		["G", "Drive for me"], ["T", "Where to"], ["- +", "Cruise speed"], ["Q  E", "Signal left, right"], ["\\", "Hazard lights"],
		["H", "Horn"], ["5", "Headlights · " + g.LAMPS[g.lamp_mode]], ["/", "Wipers"], ["J", "Window"], ["K", "Arm on the sill"],
		["Shift L", "Look out"], ["I", "Tilt side mirrors · " + on.call(g.mirror_dip)], ["R", "Recover car"]]
	var foot := [["", "ON FOOT", 1.0], ["WASD", "Walk"], ["Shift", "Run"], ["Space", "Jump or climb"], ["E", "Use, buy, sit, talk"],
		["F", "Get in or out"], ["R", "Back to the car"], ["", "SUPPLIES", 1.0], ["1", g.route.goods.food[0]], ["2", g.route.goods.water[0]],
		["4", "Sip your coffee"], ["B", "Bag"], ["", "PICTURE", 1.0], ["C", "Camera"], ["7", "Take a photo"], ["Tab", "Hide everything"], ["F6", "Character"]]
	var world := [["", "WORLD", 1.0], ["O", "Time and weather"], ["L", "Next light"], [", .", "Time back, on"], ["V", "Rain"], ["N", "Traffic"],
		["", "SOUND", 1.0], ["Y", "Next track"], ["U", "Pause music"], ["[ ]", "Music volume"], ["M", "Mute"],
		["", "GO TO  ·  SHIFT AND", 1.0], ["1", "Driver’s seat"], ["2", g.route.destinations.shop.name], ["3", "The open road"], ["4  5", g.route.destinations.pier.name + ", a bench on it"], ["6", g.road.home.site.name], ["Esc", "Pause"]]
	var rows := []
	for i in driving.size(): rows.append([driving[i], foot[i], world[i]])
	return rows


var light_panel: PanelContainer
var clock_slider: HSlider
var rain_slider: HSlider
var hold: CheckButton
var readout: Label

func toggle_light(g):
	if not light_panel:
		light_panel=PanelContainer.new()
		clock_slider=HSlider.new()
		rain_slider=HSlider.new()
		hold=CheckButton.new()
		readout=Label.new()
		add_child(light_panel)
		light_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		light_panel.offset_left=-170
		light_panel.offset_top=14
		light_panel.offset_right=170
		var panel:=StyleBoxFlat.new()
		panel.bg_color=Color(.035,.06,.08,.94)
		panel.set_corner_radius_all(12)
		panel.content_margin_left=18
		panel.content_margin_right=18
		panel.content_margin_top=12
		panel.content_margin_bottom=10
		light_panel.add_theme_stylebox_override("panel",panel)
		var stack:=VBoxContainer.new()
		light_panel.add_child(stack)
		stack.add_theme_constant_override("separation",7)
		stack.add_child(readout)
		for slider in [clock_slider,rain_slider]:
			slider.max_value=1439 if slider==clock_slider else 100
			slider.step=1
			slider.focus_mode=Control.FOCUS_NONE
			slider.custom_minimum_size.y=22
			stack.add_child(slider)
			if slider==clock_slider:
				var weather:=Label.new()
				weather.text="Clear                                             Rain"
				stack.add_child(weather)
		hold.text="Hold time"
		hold.focus_mode=Control.FOCUS_NONE
		stack.add_child(hold)
		clock_slider.value_changed.connect(func(v):
			g.hour=v/60.
			g.freeze_clock=true
			update_light(g))
		rain_slider.value_changed.connect(func(v): g.rain=v/100.)
		hold.toggled.connect(func(on): g.freeze_clock=on)
		light_panel.visible=false
	hidden=false
	light_panel.visible=not light_panel.visible
	update_light(g)

func update_light(g):
	if not light_panel or not light_panel.visible: return
	var minutes:=roundi(g.hour*60.)%1440
	clock_slider.set_value_no_signal(minutes)
	rain_slider.set_value_no_signal(g.rain*100.)
	hold.set_pressed_no_signal(g.freeze_clock)
	readout.text="Time   %02d:%02d                O   Close"%[minutes/60,minutes%60]

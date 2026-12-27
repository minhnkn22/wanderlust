extends CanvasLayer
const Legend := preload("res://addons/anka_world/interface/legend.gd")
const Marks := preload("res://addons/anka_world/interface/marks.gd")
var hidden := false
var trip := Label.new()
var stats := Label.new()
# What to do now, what is in the bag, every key, and marks in the world.
var hint := Legend.new()
var supplies := Legend.new()
var sheet := Legend.new()
# Where one can go.
var places := Legend.new()
var marks := Marks.new()
# Who made what the game is built with, below the keys. The rest is in NOTICES.txt.
var thanks := Label.new()


func _ready():
	add_child(marks)
	for label in [trip, stats]:
		add_child(label)
		label.add_theme_font_size_override("font_size", 15)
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
	for legend in [hint, supplies, places, sheet]: add_child(legend)
	add_child(thanks)
	thanks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thanks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	thanks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	thanks.add_theme_font_size_override("font_size", 11)
	thanks.add_theme_color_override("font_color", Color(1, 0.98, 0.95, 0.75))
	places.columns = PackedFloat32Array([300])
	places.pad = Vector2(24, 18)
	places.plate = Color(0.03, 0.06, 0.075, 0.85)
	sheet.text_size = 14
	sheet.leading = 5.0
	sheet.pad = Vector2(28, 22)
	sheet.plate = Color(0.03, 0.06, 0.075, 0.93)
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
	var target: Dictionary = g.route.destinations[g.destination]
	var mins := int(g.hour * 60)
	var time := (
		"%d:%02d %s"
		% [int(g.hour) % 12 if int(g.hour) % 12 else 12, mins % 60, "AM" if mins < 720 else "PM"]
	)
	var mode := (
		"Assist"
		if g.assist
		else ("Driving" if g.driving else ("Seated" if g.seated else "On foot"))
	)
	trip.text = (
		"%s   ·   %s   ·   $%.2f\n%s   ·   %.0f m"
		% [mode, time, g.cash / 100.0, g.place(g.destination), absf(target.s - (g.station if g.driving else g.foot_s))]
	)
	if g.freeze_clock: trip.text += "   ·   Time held (O)"
	if g.music_track or g.paused or g.music_hint_time > 0:
		trip.text += "\n%s   ·   %d%%" % [g.MUSIC[g.music_track], roundi(g.music_volume * 100)]
		if g.music_paused:
			trip.text += "   ·   Paused"
		if g.music_hint_time > 0 and not g.paused:
			trip.text += "\nU Pause / resume   ·   [ ] Volume" if g.music_track else "\nY Choose music"
	if g.muted:
		trip.text += "\nAudio muted   ·   M Unmute"
	var speed := "%d mph   ·   " % roundi(absf(g.speed) / g.route.mph) if g.driving else ""
	var battery := ("Charging %ds" % ceili(g.charge_left) if g.charge_left > 0 else "Full, still plugged in") if g.charging else "Battery"
	stats.text = (
		"%s%s %d%%\nWater %d   Food %d   Rest %d   WC %d"
		% [speed, battery, g.battery, g.water, g.food, g.energy, g.comfort]
	)
	marks.show_marks(g.camera, [] if g.paused or g.guide else g.offers())
	var rows := []
	if g.notice_time > 0: rows.append([["", g.toast, 1.0]])
	var action := prompt(g, g.interaction())
	if action and not g.paused and not marks.marks.any(func(m): return m.near >= 1.0):
		rows.append([["" if g.interaction() in ["finish", "full"] else "E", action, 1.0]])
	if g.paused:
		rows.append([["Esc", "Resume", 1.0], ["F5", "Save trip"], ["F9", "Load trip"], ["?", "Keys"]])
	else:
		rows.append(controls(g))
	hint.show_rows(rows)
	supplies.show_rows([] if g.paused or g.guide or g.choosing > 0.0 else carried(g))
	places.show_rows(offered(g) if g.choosing > 0.0 and not g.paused and not g.guide else [])
	sheet.show_rows(keys(g) if g.paused or g.guide else [])
	var size := get_viewport().get_visible_rect().size
	var scale_factor := minf(1.0, size.x / 980.0)
	for label in [trip, stats]: label.reset_size()
	for part in [trip, stats, hint, supplies, places]: part.scale = Vector2.ONE * scale_factor
	trip.position = Vector2(16, 16)
	stats.position = Vector2(size.x - stats.size.x * scale_factor - 16, 16)
	hint.position = Vector2((size.x - hint.size.x * scale_factor) * 0.5, size.y - hint.size.y * scale_factor - 20)
	places.position = Vector2((size.x - places.size.x * scale_factor) * 0.5, maxf(12.0, (size.y - places.size.y * scale_factor) * 0.36))
	# Beside the hint when there is room, above it on a narrow window.
	var clear: bool = hint.position.x + hint.size.x * scale_factor + supplies.size.x * scale_factor + 32 < size.x
	supplies.position = Vector2(size.x - supplies.size.x * scale_factor - 16,
		(size.y if clear else hint.position.y + 8) - supplies.size.y * scale_factor - 20)
	thanks.visible = sheet.visible and thanks.text != ""
	if sheet.visible:
		# As wide as the keys, and as much smaller on a small window.
		thanks.size = Vector2(sheet.size.x, 0)
		var under := thanks.get_combined_minimum_size().y + 8.0 if thanks.visible else 0.0
		var fit := minf(1.0, minf((size.x - 24) / sheet.size.x, (hint.position.y - 24) / (sheet.size.y + under)))
		sheet.scale = Vector2.ONE * fit
		sheet.position = Vector2((size.x - sheet.size.x * fit) * 0.5, maxf(12, (hint.position.y - (sheet.size.y + under) * fit) * 0.5))
		thanks.scale = sheet.scale
		thanks.position = sheet.position + Vector2(0, sheet.size.y + 8.0) * fit


# The few keys that matter where the player is.
func controls(g) -> Array:
	if g.driving:
		if g.gear == "R":
			return [["S", "Back up"], ["W", "Drive"], ["A D", "Steer"], ["X", "Drive gear"], ["?", "All keys"]]
		return [["WASD", "Drive"], ["Space", "Brake"], ["F", "Get out"], ["C", "Camera"], ["T", "Travel"], ["G", "Take over" if g.assist else "Drive for me"], ["?", "All keys"]]
	if g.seated:
		return [["Drag", "Look around"], ["C", "Camera"], ["?", "All keys"]]
	if g.running and minf(minf(g.water, g.food), g.energy) < 8.0:
		return [["", "Running on empty · eat, drink or rest at home", 1.0], ["?", "All keys"]]
	return [["WASD", "Walk"], ["Shift", "Run"], ["Space", "Jump"], ["F", "Get in"], ["C", "Camera"], ["?", "All keys"]]


# Every stop with its number, and how far it is.
func offered(g) -> Array:
	var rows := [[["", "WHERE TO?", 1.0]]]
	var ids: Array = g.route.destinations.keys()
	for i in ids.size():
		var away := absf(g.route.destinations[ids[i]].s - (g.station if g.driving else g.foot_s))
		rows.append([[str(i + 1), g.place(ids[i]) + ("   ·   here" if away < 3.0 else "   ·   %.0f m" % (snappedf(away, 10.0) if away > 100.0 else away)), 1.0 if ids[i] == g.destination else 0.6]])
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

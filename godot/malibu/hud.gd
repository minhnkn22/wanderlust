extends CanvasLayer
var hidden := false
var trip := Label.new()
var hint := Label.new()
var stats := Label.new()


func _ready():
	for label in [trip, stats, hint]:
		add_child(label)
		label.add_theme_font_size_override("font_size", 15)
		label.add_theme_color_override("font_color", Color("fffaf2"))
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.03, 0.08, 0.095, 0.82)
		box.set_corner_radius_all(8)
		box.content_margin_left = 14
		box.content_margin_right = 14
		box.content_margin_top = 8
		box.content_margin_bottom = 8
		label.add_theme_stylebox_override("normal", box)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


const ACTIONS := {
	"stand": "Stand up",
	"sit": "Sit down",
	"plug": "Plug in",
	"unplug": "Unplug",
	"park": "Park by the charger",
	"full": "Fully charged",
	"pickup": "Pick up cold brew",
	"finish": "Finish your coffee first",
	"wc": "Restroom",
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
		% [mode, time, g.cash / 100.0, target.name, absf(target.s - g.station)]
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
	var battery := "Charging %ds" % ceili(g.charge_left) if g.charging else "Battery"
	stats.text = (
		"%s%s %d%%\nWater %d   Food %d   Rest %d   WC %d"
		% [speed, battery, g.battery, g.water, g.food, g.energy, g.comfort]
	)
	var controls := (
		"WASD Drive   Space Brake   G Assist   F Get out   C Camera   T Travel   B Bag   O Light"
		if g.driving
		else "WASD Walk   Shift Run   Drag or arrows to look   F Get in   C Camera   B Bag   O Light"
	)
	if not g.driving and g.running and minf(minf(g.water,g.food),g.energy)<8.:
		controls = "Low reserves · B for supplies or rest at home"
	var action := prompt(g, g.interaction())
	var info := "E   " + action if action else ""
	if g.sips:
		info += (
			("    " if info else "")
			+ ("Cupholder" if g.cupholder else "Cold brew")
			+ "   ·   %d %s   ·   4 Sip" % [g.sips, "sip" if g.sips == 1 else "sips"]
		)
	if g.bag:
		info = (
			"1   %s × %d     2   %s · %d ml     4   %s · %d sips"
			% [
				g.route.goods.food[0],
				g.snacks,
				g.route.goods.water[0],
				g.quarters * 125,
				g.route.goods.coffee[0],
				g.sips
			]
		)
		controls = "B   Back"
	if g.paused:
		controls = "Paused   ·   Esc Resume   ·   F5 Save trip   ·   F9 Load trip"
		info = "1 Driver   2 Moonbucks   3 Coast   Shift+4 Pier   5 Bench   6 Home   H Hide HUD\nF6 Character   O Lighting   L Time   V Rain   / Wipers   N Traffic   M Audio\nJ Window   K Arm on sill   Shift+L Lean out   X R/D when stopped"
		info += "\nI   Tilt side mirrors in reverse · " + ("On" if g.mirror_dip else "Off")
		info += "\nY Next track / off   U Pause / resume music   [ ] Music volume"
	hint.text = (
		(g.toast + "\n" if g.notice_time > 0 else "") + (info + "\n" if info else "") + controls
	)
	var size := get_viewport().get_visible_rect().size
	var scale_factor := minf(1.0, size.x / 720.0)
	for label in [trip, stats, hint]:
		label.reset_size()
		label.scale = Vector2.ONE * scale_factor
	trip.position = Vector2(16, 16)
	stats.position = Vector2(size.x - stats.size.x * scale_factor - 16, 16)
	hint.position = Vector2(
		(size.x - hint.size.x * scale_factor) * 0.5, size.y - hint.size.y * scale_factor - 20
	)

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

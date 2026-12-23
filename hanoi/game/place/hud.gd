extends CanvasLayer
# What the driver or walker is told: how fast, which gear, where to, and the keys.
const Legend := preload("res://addons/anka_world/interface/legend.gd")
const Marks := preload("res://addons/anka_world/interface/marks.gd")
const INK := Color("fffaf2")

var speed := Label.new()
var unit := Label.new()
var trip := Label.new()
var hint := Legend.new()
var sheet := Legend.new()
var marks := Marks.new()
var veil := ColorRect.new()
var dial := PanelContainer.new()
var all_keys := false
var said := ""
var _left := 0.0


func _ready() -> void:
	veil.color = Color(0.015, 0.018, 0.02, 0.0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	add_child(marks)
	var plate := StyleBoxFlat.new()
	plate.bg_color = hint.plate
	plate.set_corner_radius_all(12)
	for side in [SIDE_LEFT, SIDE_RIGHT]: plate.set_content_margin(side, 16)
	for side in [SIDE_TOP, SIDE_BOTTOM]: plate.set_content_margin(side, 8)
	dial.add_theme_stylebox_override("panel", plate)
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	dial.add_child(row)
	speed.add_theme_font_size_override("font_size", 34)
	speed.custom_minimum_size.x = 62
	speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	unit.add_theme_font_size_override("font_size", 14)
	unit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trip.add_theme_font_size_override("font_size", 15)
	trip.add_theme_stylebox_override("normal", plate)
	for label in [speed, unit, trip]:
		label.add_theme_color_override("font_color", INK)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(speed)
	row.add_child(unit)
	add_child(dial)
	add_child(trip)
	add_child(hint)
	add_child(sheet)
	sheet.text_size = 14
	sheet.leading = 5.0
	sheet.pad = Vector2(28, 22)
	sheet.plate = Color(0.03, 0.06, 0.075, 0.93)
	sheet.columns = PackedFloat32Array([300, 300, 260])


func notify(what: String, seconds := 3.5) -> void:
	said = what
	_left = seconds


# `now`: driving, speed in m/s, gear, signal, street, to, metres, itself, hour, near_car.
func show_state(now: Dictionary, dt: float) -> void:
	_left = maxf(0.0, _left - dt)
	dial.visible = now.driving
	speed.text = str(roundi(absf(now.speed) * 3.6))
	var arrows: String = {-1: "◀  ", 1: "  ▶", 2: "◀  ▶"}.get(now.signal, "")
	unit.text = "km/h\n%s   %s" % [now.gear, arrows]
	var minutes := int(now.hour * 60.0)
	trip.text = "%02d:%02d   ·   %s" % [minutes / 60, minutes % 60, "Driving itself" if now.itself else "Driving" if now.driving else "On foot"]
	if now.street: trip.text += "   ·   " + now.street
	if now.to: trip.text += "\n%s   ·   %s" % [now.to, "%.1f km" % (now.metres / 1000.0) if now.metres >= 950 else "%d m" % (roundi(now.metres / 10.0) * 10)]
	var rows := []
	if _left > 0.0: rows.append([["", said, 1.0]])
	if now.driving: rows.append([["WASD", "Drive"], ["Space", "Handbrake"], ["G", "Take over" if now.itself else "Drive for me"], ["T", "Where to"], ["C", "Camera"], ["F", "Get out"], ["?", "All keys"]])
	else: rows.append([["WASD", "Walk"], ["Shift", "Run"], ["F", "Get in"] if now.near_car else ["R", "Back to the car"], ["?", "All keys"]])
	hint.show_rows([] if all_keys else rows)
	sheet.show_rows(table() if all_keys else [])
	var size := get_viewport().get_visible_rect().size
	trip.reset_size()
	dial.reset_size()
	trip.position = Vector2(16, 16)
	dial.position = Vector2(size.x - dial.size.x - 16, 16)
	hint.position = Vector2((size.x - hint.size.x) * 0.5, size.y - hint.size.y - 28)
	sheet.position = (size - sheet.size) * 0.5


func table() -> Array:
	var drive := [["", "DRIVING", 1.0], ["WASD", "Drive, brake and steer"], ["Space", "Handbrake"], ["X", "Reverse or drive"], ["G", "Drive for me"], ["T", "Next destination"],
		["Q  E", "Signal left, right"], ["Z", "Hazard lights"], ["B", "Headlights: by itself, on, off"], ["H", "Horn"]]
	var foot := [["", "ON FOOT", 1.0], ["WASD", "Walk"], ["Shift", "Run"], ["F", "Get in or out"], ["R", "Back to the car"], ["", "VIEW", 1.0], ["C", "Camera"], ["Mouse", "Look around"], ["Tab", "Hide everything"], ["Esc", "Free the mouse"]]
	var world := [["", "WORLD", 1.0], ["L", "Later. With Shift an hour"], ["N", "How much traffic"], ["M", "Mute"], ["F5", "Save"], ["F9", "Load"], ["?", "Close"], ["", ""], ["", ""], ["", ""]]
	var rows := []
	for i in drive.size(): rows.append([drive[i], foot[i], world[i]])
	return rows

extends Control
## A single, optional key card. The caller decides when to show it and when
## to retire it. Its key names and the guide come from the same table.
## Sizes are points. `unit` is how many pixels a point has (`Screen.point()`, times the player's size of letters), and `width` how many points
## wide it is, at most `WIDTH`: a narrow window gives it less, and its lines break anew. `size` is in pixels.

const Look := preload("look.gd")
const WIDTH := 292.0
const INSET := 16.0

signal dismissed

var text := ""
## Pixels of one point.
var unit := 1.0:
	set(to):
		if is_equal_approx(to, unit): return
		unit = to
		_lay()
## Points across.
var width := WIDTH:
	set(to):
		to = clampf(to, 160.0, WIDTH)
		if is_equal_approx(to, width): return
		width = to
		_lay()
var _key := ""
var _lines: Array[String] = []
var _dismiss := ""


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		dismissed.emit()


func present(row: Dictionary, full: String, cap: Callable, fallback_key := "Look", hide_label := "Hide tips") -> void:
	visible = not row.is_empty() and not full.is_empty()
	if not visible:
		if text != "" or _key != "" or _dismiss != "":
			text = ""
			_key = ""
			_dismiss = ""
			_lines.clear()
			queue_redraw()
		return
	var next_key := str(cap.call(row.action)) if row.has("action") and cap.is_valid() else str(row.get("key_label", fallback_key))
	var tip_cap := str(cap.call("tips")) if cap.is_valid() else ""
	var next_dismiss := (tip_cap + "   " + hide_label) if not tip_cap.is_empty() else hide_label
	if full == text and next_key == _key and next_dismiss == _dismiss: return
	text = full
	_key = next_key
	_dismiss = next_dismiss
	_lay()


# Lines are broken in points, so that they are the same at every density.
func _lay() -> void:
	_lines.clear()
	var line := ""
	for word in text.split(" ", false):
		var next := line + " " + word if line != "" else word
		if line != "" and Look.wide(next, Look.inter(540), 15) > width - 2 * INSET:
			_lines.append(line)
			line = word
		else:
			line = next
	if line != "": _lines.append(line)
	size = Vector2(width, 57 + 20 * _lines.size()) * unit
	queue_redraw()


func fits() -> bool:
	return _lines.all(func(row): return Look.wide(row, Look.inter(540), 15) <= width - 2 * INSET) and Look.wide(_key, Look.inter(720), 14) + Look.wide(_dismiss, Look.inter(520), 12) < width - 54


static func badge_ink() -> Color:
	return Look.legible(Color(Look.plate, 1.0), Look.fresh)


func _draw() -> void:
	if not visible or _lines.is_empty(): return
	var s := unit
	var box := Look.box(Look.plate, 16 * s, Look.edge)
	box.set_border_width_all(maxi(1, roundi(s)))
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var wide := maxf(28.0, Look.wide(_key, Look.inter(720), 14) + 16.0)
	draw_style_box(Look.box(Look.fresh, 7 * s), Rect2(INSET * s, 13 * s, wide * s, 25 * s))
	Look.words(self, Vector2((INSET + (wide - Look.wide(_key, Look.inter(720), 14)) * 0.5) * s, 0), 25 * s, _key, Look.inter(720), 14 * s, badge_ink())
	Look.words(self, Vector2((width - INSET - Look.wide(_dismiss, Look.inter(520), 12)) * s, 0), 25 * s, _dismiss, Look.inter(520), 12 * s, Look.quiet)
	for i in _lines.size(): Look.words(self, Vector2(INSET * s, 0), (56 + i * 20) * s, _lines[i], Look.inter(540), 15 * s, Look.ink)

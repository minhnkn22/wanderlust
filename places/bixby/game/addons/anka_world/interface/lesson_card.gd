extends Control
## A single, optional key card. The caller decides when to show it and when
## to retire it. Its key names and the guide come from the same table.

const Look := preload("look.gd")
const WIDTH := 292.0
const INSET := 16.0

signal dismissed

var text := ""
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
	_lines.clear()
	var line := ""
	for word in text.split(" ", false):
		var next := line + " " + word if line != "" else word
		if line != "" and Look.wide(next, Look.inter(540), 15) > WIDTH - 2 * INSET:
			_lines.append(line)
			line = word
		else:
			line = next
	if line != "": _lines.append(line)
	size = Vector2(WIDTH, 57 + 20 * _lines.size())
	queue_redraw()


func fits() -> bool:
	return _lines.all(func(row): return Look.wide(row, Look.inter(540), 15) <= WIDTH - 2 * INSET) and Look.wide(_key, Look.inter(720), 14) + Look.wide(_dismiss, Look.inter(520), 12) < WIDTH - 54


func _draw() -> void:
	if not visible or _lines.is_empty(): return
	draw_style_box(Look.box(Look.plate, 16, Look.edge), Rect2(Vector2.ZERO, size))
	var wide := maxf(28.0, Look.wide(_key, Look.inter(720), 14) + 16.0)
	draw_style_box(Look.box(Look.fresh, 7), Rect2(INSET, 13, wide, 25))
	Look.words(self, Vector2(INSET + (wide - Look.wide(_key, Look.inter(720), 14)) * 0.5, 0), 25, _key, Look.inter(720), 14, Color("0d3934"))
	Look.words(self, Vector2(WIDTH - INSET - Look.wide(_dismiss, Look.inter(520), 12), 0), 25, _dismiss, Look.inter(520), 12, Look.quiet)
	for i in _lines.size(): Look.words(self, Vector2(INSET, 0), 56 + i * 20, _lines[i], Look.inter(540), 15, Look.ink)

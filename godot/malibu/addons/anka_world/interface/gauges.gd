extends Control
## The bar at the top: the hour, how the player is, and what is in the purse.
##   gauges.show_state("8:06 AM", [["food", 0.77], ["water", 0.4]], "$50.00")      # icons out of look.gd, values from 0 to 1
const Look := preload("look.gd")
const TALL := 44.0

## Below this a gauge is red.
var low := 0.2
## The same for checks and screen readers.
var text := ""
var _hour := ""
var _rows := []
var _purse := ""


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func show_state(hour: String, rows: Array, purse := "") -> void:
	var next := rows.map(func(row): return [row[0], roundi(clampf(row[1], 0.0, 1.0) * 100.0)])
	if hour == _hour and next == _rows and purse == _purse: return
	_hour = hour
	_rows = next
	_purse = purse
	text = "   ".join(PackedStringArray([hour] + next.map(func(row): return "%s %d" % row) + ([purse] if purse else [])))
	size = Vector2(32.0 + Look.wide("12:59 PM", Look.inter(700), 15) + 14.0 + 48.0 * rows.size() + (16.0 + Look.wide(purse, Look.inter(650), 14) if purse else 0.0), TALL)
	queue_redraw()


func _draw() -> void:
	draw_style_box(Look.box(Look.glass, TALL / 2.0, Look.edge), Rect2(Vector2.ZERO, size))
	var middle := TALL / 2.0
	Look.words(self, Vector2(16, 0), middle, _hour, Look.inter(700), 15, Look.ink)
	var x := 16.0 + Look.wide("12:59 PM", Look.inter(700), 15) + 10.0
	draw_line(Vector2(x, 12), Vector2(x, TALL - 12), Look.edge * Color(1, 1, 1, 2))
	x += 11.0
	for row in _rows:
		var share: float = row[1] / 100.0
		var colour := Look.ink if share > low else Color("ff7a6b")
		draw_texture_rect(Look.icon(row[0], 17), Rect2(x, middle - 8.5, 17, 17), false, colour)
		draw_style_box(Look.box(Color(1, 1, 1, 0.24), 2), Rect2(x + 22, middle - 2, 18, 4))
		draw_style_box(Look.box(colour, 2), Rect2(x + 22, middle - 2, maxf(4.0, 18.0 * share), 4))
		x += 48.0
	if _purse: Look.words(self, Vector2(x + 2.0, 0), middle, _purse, Look.inter(650), 14, Look.ink)

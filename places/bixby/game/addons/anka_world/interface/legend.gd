extends Control
## Rows of keys and what they do, drawn as one quiet panel.
##
## `show_rows([[["E", "Order cold brew"]], [["WASD", "Walk"], ["F", "Get in"]]])`
## An item is [key, label] or [key, label, strength]. An empty key draws
## plain text. Strength 1 is the thing to do now, 0.6 is a reminder.
## Rows are centred, or lined up from the left with `columns`.
## Sizes are points. `unit` is how many pixels a point has: `Screen.point()`, times the player's size of letters if it follows them.

var font: Font
var text_size := 15
var gap := 20.0
var leading := 11.0
var pad := Vector2(18, 12)
var ink := Color("fffaf2")
var plate := Color(0.03, 0.06, 0.075, 0.72)
var cap := Color(1, 1, 1, 0.14)
## Minimum width of each column, including the gap before the next one.
## A nonempty array sets a table. A heading or key can widen its column.
var columns := PackedFloat32Array()
## Pixels of one point. `size` is in pixels, so it changes with this.
var unit := 1.0:
	set(to):
		if is_equal_approx(to, unit): return
		unit = to
		if not rows.is_empty():
			size = measure()
			queue_redraw()
var _widths := PackedFloat32Array()
var rows: Array = []
## The same words without the drawing, for checks and screen readers.
var text := ""


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	# Until there is something to show. What stands beside a legend asks whether it is there.
	visible = false


## Draw again only when the words change.
func show_rows(next: Array) -> void:
	next = next.filter(func(row): return not row.is_empty())
	if next == rows: return
	rows = next.duplicate(true)
	var lines := PackedStringArray()
	for row in rows:
		var words := PackedStringArray()
		for item in row:
			words.append((item[0] + " " + item[1]).strip_edges())
		lines.append("   ".join(words))
	text = "\n".join(lines)
	visible = not rows.is_empty()
	size = measure()
	queue_redraw()


## Letters in pixels.
func letters() -> int: return maxi(1, roundi(text_size * unit))


func _face() -> Font:
	return font if font else ThemeDB.fallback_font


func _wide(words: String) -> float:
	return _face().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters()).x


func _cap_width(key: String) -> float:
	return maxf(_line(), _wide(key) + 14.0 * unit) if key else 0.0


func _item(item: Array) -> float:
	var label := _wide(item[1])
	if not item[0]: return label
	return _cap_width(item[0]) + (9.0 * unit + label if item[1] else 0.0)


func _line() -> float:
	return text_size * 1.6 * unit


func _row(row: Array) -> float:
	var total := gap * unit * (row.size() - 1)
	for item in row: total += _item(item)
	return total


func measure() -> Vector2:
	if rows.is_empty(): return Vector2.ZERO
	var wide := 0.0
	_widths = columns.duplicate()
	for i in _widths.size(): _widths[i] *= unit
	if columns.is_empty():
		for row in rows: wide = maxf(wide, _row(row))
	else:
		for row in rows:
			if row.size() > _widths.size(): _widths.resize(row.size())
		for row in rows:
			for i in row.size():
				var space := gap * unit if i + 1 < _widths.size() else 0.0
				_widths[i] = maxf(_widths[i], ceilf(_item(row[i]) + space))
		for width in _widths: wide += width
	return Vector2(wide, rows.size() * (_line() + leading * unit) - leading * unit) + pad * 2.0 * unit


func _draw() -> void:
	if rows.is_empty(): return
	var back := StyleBoxFlat.new()
	back.bg_color = plate
	back.set_corner_radius_all(roundi(12 * unit))
	back.anti_aliasing_size = 0.6
	draw_style_box(back, Rect2(Vector2.ZERO, size))
	var button := StyleBoxFlat.new()
	button.set_corner_radius_all(roundi(6 * unit))
	button.set_border_width_all(maxi(1, roundi(unit)))
	var face := _face()
	var tall := _line()
	var drop := (tall + face.get_ascent(letters()) - face.get_descent(letters())) * 0.5
	var y := pad.y * unit
	for row in rows:
		var x := pad.x * unit if columns else (size.x - _row(row)) * 0.5
		var start := x
		for i in row.size():
			var item: Array = row[i]
			var strength: float = item[2] if item.size() > 2 else 0.8
			var shade := Color(ink, strength)
			if columns: x = start
			if item[0]:
				var wide := _cap_width(item[0])
				button.bg_color = Color(cap, cap.a * (1.0 + strength))
				button.border_color = Color(ink, 0.35 * strength)
				draw_style_box(button, Rect2(x, y, wide, tall))
				draw_string(face, Vector2(x + (wide - _wide(item[0])) * 0.5, y + drop), item[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letters(), shade)
				draw_string(face, Vector2(x + wide + 9.0 * unit, y + drop), item[1], HORIZONTAL_ALIGNMENT_LEFT, -1, letters(), shade)
			else:
				draw_string(face, Vector2(x, y + drop), item[1], HORIZONTAL_ALIGNMENT_LEFT, -1, letters(), shade)
			x += _item(item) + gap * unit
			if i < _widths.size(): start += _widths[i]
		y += tall + leading * unit

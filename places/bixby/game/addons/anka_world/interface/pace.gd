extends Control
## How fast, in which gear, how much of what the car can do, and its name. `size` is fixed: put its right lower corner where it belongs.
##   pace.show_pace(45, "mph", "D", 0.3, "Tesla Model Y Performance")
##   pace.show_pace(45, "mph", "D", 0.3, "Cruise 65", 0.42)          # with a mark at the speed that the car holds
const Look := preload("look.gd")
const BARS := 22

var text := ""
var _parts := []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(250, 130)


func show_pace(number: int, unit: String, gear: String, share: float, name := "", held := -1.0) -> void:
	var next := [number, unit, gear, clampi(roundi(share * BARS), 0, BARS), name, snappedf(held, 0.002)]
	if next == _parts: return
	_parts = next
	text = "%d %s   %s" % [number, unit, gear]
	queue_redraw()


func _shaded(at: Vector2, middle: float, words: String, face: Font, points: float, colour: Color) -> void:
	Look.words(self, at + Vector2(1, 0), middle + 2.0, words, face, points, Color(0, 0, 0, 0.35))
	Look.words(self, at, middle, words, face, points, colour)


func _draw() -> void:
	if not _parts: return
	var number := str(_parts[0])
	var wide := Look.wide(number, Look.NUMBER, 92)
	_shaded(Vector2(size.x - 48.0 - wide, 0), 42, number, Look.NUMBER, 92, Look.ink)
	draw_style_box(Look.box(Look.accent, 5), Rect2(size.x - 34.0, 14, 28, 25))
	var gear: String = _parts[2]
	Look.words(self, Vector2(size.x - 20.0 - Look.wide(gear, Look.NUMBER, 19) / 2.0, 0), 26.5, gear, Look.NUMBER, 19, Color("171b24"))
	var unit: String = _parts[1].to_upper()
	_shaded(Vector2(size.x - 5.0 - Look.wide(unit, Look.NUMBER, 20), 0), 55, unit, Look.NUMBER, 20, Look.ink)
	for i in BARS:
		var x := size.x - 5.0 - (BARS - i) * 9.0
		var colour := Look.accent if i < _parts[3] else (Color("d8544699") if i >= BARS - 4 else Color(0.62, 0.65, 0.68, 0.6))
		if i < _parts[3] and i >= BARS - 4: colour = Color("ff6a55")
		draw_colored_polygon(PackedVector2Array([Vector2(x + 3, 88), Vector2(x + 9, 88), Vector2(x + 6, 98), Vector2(x, 98)]), colour)
	if _parts[5] >= 0.0:
		var at := size.x - 5.0 - BARS * 9.0 + 6.0 + clampf(_parts[5], 0.0, 1.0) * (BARS * 9.0 - 3.0)
		draw_colored_polygon(PackedVector2Array([Vector2(at - 5.0, 78), Vector2(at + 5.0, 78), Vector2(at, 86)]), Look.fresh)
	var name: String = _parts[4].to_upper()
	_shaded(Vector2(size.x - 5.0 - Look.wide(name, Look.TITLE, 14), 0), 114, name, Look.TITLE, 14, Look.ink)

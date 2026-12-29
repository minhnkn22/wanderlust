extends Control
## The finder and the open journal. Only the page in view holds a texture.
const Look := preload("res://addons/anka_world/interface/look.gd")
const Prints := preload("res://addons/anka_world/interface/prints.gd")
const PAPER := Color("fcf8eb")
const INK := Color("183246")
const BACK := Color("081829f5")

var _row := {}
var _picture: Texture2D
var _number := 0
var _total := 0
var _finder := false
var _notice := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func clear() -> void:
	_picture = null
	_row = {}
	queue_redraw()


func show_print(row: Dictionary, picture: Image, index: int, total: int) -> void:
	_finder = false
	_row = row
	_number = index + 1
	_total = total
	_picture = ImageTexture.create_from_image(picture) if picture else null
	queue_redraw()


func finder(total: int, notice := "") -> void:
	_finder = true
	_total = total
	_notice = notice
	queue_redraw()


func _draw() -> void:
	if size.x <= 0 or size.y <= 0: return
	var scale_by := minf(size.x / 1280.0, size.y / 720.0)
	if _finder:
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * scale_by)
		_frame(size / scale_by)
		return
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	draw_set_transform(size * 0.5 - Vector2(640, 360) * scale_by, 0, Vector2.ONE * scale_by)
	_journal()


func _label(x: float, y: float, text: String, face: Font, points: int, ink := Look.ink, room := -1.0) -> void:
	Look.words(self, Vector2(x, 0), y, text, face, points, ink, room)


func _icon(name: String, x: float, y: float, side: int, ink := Look.ink) -> void:
	draw_texture_rect(Look.icon(name, side), Rect2(x, y - side * 0.5, side, side), false, ink)


func _plate(at: Vector2, words: String, ink := Look.ink) -> void:
	var width := Look.wide(words, Look.STORY, 18) + 36
	draw_style_box(Look.box(Look.plate, 8), Rect2(at.x - width * 0.5, at.y - 19, width, 38))
	_label(at.x - width * 0.5 + 18, at.y, words, Look.STORY, 18, ink)


func _frame(view: Vector2) -> void:
	var centre := view * 0.5
	for x in [-1, 1]:
		for y in [-1, 1]:
			var at := centre + (centre - Vector2(44, 44)) * Vector2(x, y)
			var corner := PackedVector2Array([at - Vector2(42 * x, 0), at, at - Vector2(0, 42 * y)])
			draw_polyline(corner, Look.glass, 5, true)
			draw_polyline(corner, Look.ink, 2, true)
			var cross := centre + Vector2(22 * x, 22 * y)
			var focus := PackedVector2Array([cross - Vector2(9 * x, 0), cross, cross - Vector2(0, 9 * y)])
			draw_polyline(focus, Look.glass, 4, true)
			draw_polyline(focus, Look.ink, 1.5, true)
	_plate(Vector2(centre.x, 48), _notice if _notice else "FILM    /    %02d" % _total, Look.fresh if _notice else Look.accent)
	_plate(Vector2(centre.x, view.y - 48), "7   Take photo         P   Journal         Shift 6   Leave film")


func _journal() -> void:
	_label(70, 76, "WANDERLUST", Look.LOGO, 24, Look.accent)
	draw_line(Vector2(244, 62), Vector2(244, 90), Look.edge, 2)
	_label(269, 74, "Road journal", Look.TITLE, 36)
	_label(1075, 76, "P   /   Esc   Close", Look.STORY, 19, Look.quiet)
	draw_line(Vector2(70, 117), Vector2(1210, 117), Look.edge)
	draw_style_box(Look.box(Color("00000046"), 4), Rect2(72, 155, 768, 468))
	draw_style_box(Look.box(PAPER, 3), Rect2(70, 149, 768, 465))
	var frame := Rect2(82, 161, 744, 418)
	draw_rect(frame, INK)
	if _picture:
		var extent := _picture.get_size()
		extent *= minf(frame.size.x / extent.x, frame.size.y / extent.y)
		draw_texture_rect(_picture, Rect2(frame.get_center() - extent * 0.5, extent), false)
	else:
		_icon("photo", 418, 370, 72, Look.quiet)
		if _total > 0: _label(357, 450, "Photo unavailable", Look.STORY, 24, Look.quiet)
	if _total > 0:
		_label(89, 596, _row.date, Look.STORY, 17, INK)
		_label(638, 596, _row.clock, Look.STORY, 17, INK, 178)
		_caption()
	else:
		_label(882, 197, "YOUR FIRST PRINT", Look.STORY, 19, Look.fresh)
		_label(882, 254, "Find a view", Look.TITLE, 44)
		_label(882, 316, "Press 7 to take a photo.", Look.STORY, 22)
		_label(882, 353, "Shift 6 opens the viewfinder.", Look.STORY, 22)
		_label(882, 416, "Finish a stop to earn a stamp", Look.STORY, 22, Look.quiet)
		_label(882, 448, "and a photo for your journal.", Look.STORY, 22, Look.quiet)
	draw_line(Vector2(70, 643), Vector2(1210, 643), Look.edge)
	_label(70, 672, "Stored on this device. Clearing site data removes these photos.", Look.inter(500), 16, Look.quiet)
	if _total >= Prints.CAPACITY - 1:
		_label(70, 697, "At %d photos the oldest unstamped picture makes way for the next one." % Prints.CAPACITY, Look.inter(500), 16, Look.accent)
	if _total > 0:
		_icon("back", 886, 672, 22, Look.accent)
		_icon("next", 912, 672, 22, Look.accent)
		_label(947, 672, "Turn page", Look.STORY, 19)
		_label(1119, 671, "%02d   /   %02d" % [_number, _total], Look.NUMBER, 24, Look.accent)


func _caption() -> void:
	var stamped: bool = _row.stamp != ""
	_label(882, 181, "STOP COMPLETED" if stamped else "YOUR PHOTO", Look.STORY, 19, Look.fresh if stamped else Look.accent)
	var points := 42
	var title: String = _row.title
	while points > 23 and Look.TITLE.get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, 330, points).y > 105:
		points -= 1
	draw_multiline_string(Look.TITLE, Vector2(882, 210 + points), title, HORIZONTAL_ALIGNMENT_LEFT, 330, points, 2, Look.ink)
	var height := Look.TITLE.get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, 330, points).y
	var start := 210 + height + 36
	var space := 464 if stamped else 596
	var body := Look.inter(500)
	var text: String = _row.caption
	points = 20
	while points > 14 and body.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, 330, points).y > space - start + points:
		points -= 1
	draw_multiline_string(body, Vector2(882, start), text, HORIZONTAL_ALIGNMENT_LEFT, 330, points, -1, Look.quiet)
	if stamped: _stamp(Vector2(952, 542))


func _stamp(at: Vector2) -> void:
	var mint := Look.fresh
	draw_arc(at, 65, 0, TAU, 90, mint, 2.5, true)
	draw_arc(at, 58, 0, TAU, 90, mint, 1.2, true)
	draw_circle(at + Vector2(15, -22), 9, mint)
	draw_polyline(PackedVector2Array([at + Vector2(-44, 5), at + Vector2(-13, -26), at + Vector2(10, 1), at + Vector2(23, -10), at + Vector2(40, 5)]), mint, 3, true)
	for y in [12, 20]:
		var wave := PackedVector2Array()
		for i in 39: wave.append(at + Vector2((i - 19) * 2, y + sin(i * 0.5) * 2))
		draw_polyline(wave, mint, 2, true)
	_label(at.x - 23, at.y + 36, "VISITED", Look.TITLE, 13, mint)

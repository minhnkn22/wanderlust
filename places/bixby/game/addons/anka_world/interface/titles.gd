extends Control
## A film's title over the picture: two dark bars, where and when in small capitals, a large line, one quiet sentence, and how many more there are.
##
##   titles.show_title({"kicker": "Kyoto  /  Japan", "title": "The last tram", "body": "Nine stops to the river"}, 0, 3, 0.4)
##   titles.left.connect(func(): ...)      # the button in the corner, or a tap
##
## The last number is how far this one has come, from 0 to 1: it fades in and out by it. Below 0 it stands until the player goes on. A game moves its camera behind it by the same number.
## `"grand": true` sets the title in the type of the logo. An empty title hides everything.
signal left
const Look := preload("look.gd")
const STRIPES := [Color("ffdb66"), Color("ff9445"), Color("fc5543")]

var bar := 0.06
var text := ""
## What the button says. Empty for none.
var leave := "Skip intro"
var _now := []
var _dusk := GradientTexture2D.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	visible = false
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.62])
	ramp.colors = PackedColorArray([Color("040e1cc8"), Color("040e1c00")])
	_dusk.gradient = ramp
	_dusk.width = 64
	_dusk.height = 64
	_dusk.fill_from = Vector2(0.2, 1.0)
	_dusk.fill_to = Vector2(0.45, 0.0)


func show_title(title: Dictionary, at := 0, of := 1, through := -1.0) -> void:
	var next := [title, at, of, snappedf(through, 0.004), leave, size]
	visible = not title.is_empty()
	if next == _now: return
	# The game may edit the same card between shots.
	next[0] = title.duplicate()
	_now = next
	text = "%s\n%s\n%s" % [title.get("kicker", ""), title.title, title.get("body", "")] if title else ""
	queue_redraw()


static func _spaced(face: Font, by: int) -> Font:
	# A variation of a variation would lose its weight.
	var made := FontVariation.new() if not face is FontVariation else face.duplicate() as FontVariation
	if not made.base_font: made.base_font = face
	made.spacing_glyph = by
	return made


func _scale() -> float: return clampf(minf(size.x / 1280.0, size.y / 720.0), 0.5, 3.0)


func _button() -> Rect2:
	var k := _scale()
	var wide := Look.wide(leave, Look.inter(600), 13.0 * k) + 58.0 * k
	return Rect2(size.x * 0.96 - wide, size.y * (bar + 0.03), wide, 38.0 * k)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not leave or _button().has_point(event.position): left.emit()


func _draw() -> void:
	if not _now or not _now[0]: return
	var title: Dictionary = _now[0]
	var k := _scale()
	var u: float = _now[3]
	var shown := 1.0 if u < 0.0 else clampf(minf(u, 1.0 - u) * 9.0, 0.0, 1.0)
	draw_texture_rect(_dusk, Rect2(Vector2.ZERO, size), false)
	for y in [0.0, size.y * (1.0 - bar)]: draw_rect(Rect2(0, y, size.x, size.y * bar), Color("060a0d"))
	var x := size.x * 0.06
	var room := size.x * 0.86
	var foot := size.y * (1.0 - bar - 0.08)
	var ink := Color(1, 1, 1, shown)
	if title.get("body", ""):
		var small := 18.0 * k
		_words(Vector2(x, foot - small * 0.5), title.body, Look.inter(500), small, ink, room)
		foot -= small + 14.0 * k
	var large := (112.0 if title.get("grand", false) else 70.0) * k
	var face := _spaced(Look.LOGO, int(-large * 0.035)) if title.get("grand", false) else _spaced(Look.inter(700), int(-large * 0.055))
	var line: String = title.title.to_upper() if title.get("grand", false) else title.title
	large *= minf(1.0, room / maxf(1.0, Look.wide(line, face, large)))
	_words(Vector2(x, foot - large * 0.42), line, face, large, ink, -1.0)
	foot -= large * 0.86 + 20.0 * k
	if title.get("kicker", ""):
		var tall := 14.0 * k
		for i in 3:
			var from := Vector2(x + i * 7.0 * k, foot)
			draw_colored_polygon(PackedVector2Array([from, from + Vector2(5.0, 0) * k, from + Vector2(5.0, 0) * k + Vector2(tall * 0.38, -tall), from + Vector2(tall * 0.38, -tall)]), Color(STRIPES[i], shown))
		_words(Vector2(x + 41.0 * k, foot - tall * 0.5), title.kicker.to_upper(), _spaced(Look.inter(700), int(2.5 * k)), 13.0 * k, ink, room)
	if _now[2] > 1:
		for i in _now[2]:
			var part := Rect2(x + i * (size.x * 0.05 + 5.0 * k), size.y * (1.0 - bar - 0.028), size.x * 0.05, 2.0 * k)
			draw_rect(part, Color(1, 1, 1, 0.3))
			part.size.x *= 1.0 if i < _now[1] or (i == _now[1] and u < 0.0) else (u if i == _now[1] else 0.0)
			draw_rect(part, Color.WHITE)
	if leave:
		var button := _button()
		draw_style_box(Look.box(Color("07101d7a"), button.size.y * 0.5, Color(1, 1, 1, 0.37)), button)
		Look.words(self, button.position + Vector2(20.0 * k, 0), button.get_center().y, leave, Look.inter(600), 13.0 * k, Color.WHITE)
		var arrow := 14.0 * k
		draw_texture_rect(Look.icon("next", arrow, 2.2), Rect2(button.end.x - 30.0 * k, button.get_center().y - arrow * 0.5, arrow, arrow), false, Color.WHITE)


# Letters over a moving picture, with a soft shade below them.
func _words(at: Vector2, words: String, face: Font, points: float, ink: Color, room: float) -> void:
	for spread in [3.0, 1.5]: Look.words(self, at + Vector2(0, spread), at.y + spread, words, face, points, Color(0, 0, 0, ink.a * 0.16), room)
	Look.words(self, at, at.y, words, face, points, ink, room)

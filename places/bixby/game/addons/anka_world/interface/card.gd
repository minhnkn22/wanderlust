extends Control
## A card about the place where one is: a photograph, where, what it is called, a few sentences, and whose picture it is. Closed, it is a tab at the edge.
##   card.show_card({"kicker": "SANTA MONICA MOUNTAINS", "title": "Malibu", "story": "...", "photo": texture, "credit": "Tillman · CC BY-SA 2.0"}, "3 / 56 visited")
## `focus` is which strip of a tall photograph is shown, 0 at its top and 1 at its foot.
signal asked(what: String)
## The player folded or opened it.
signal turned
const Look := preload("look.gd")
const WIDE := 313.0
const TOP := 38.0
const PHOTO := 114.0

var heading := "Guide"
## Folded away to a tab. A new card opens by itself only if the player left it open.
var folded := false: set = fold
var text := ""
var _card := {}
var _count := ""
var _lines := PackedStringArray()


func show_card(card: Dictionary, count := "") -> void:
	visible = not card.is_empty()
	if card == _card and count == _count: return
	_card = card
	_count = count
	if card: text = "%s\n%s\n%s\n%s" % [card.get("kicker", ""), card.title, card.story, card.get("credit", "")]
	_lines = _broken(card.get("story", ""), Look.STORY, 15, WIDE - 33.0)
	fold(folded)


static func _broken(story: String, face: Font, points: int, room: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word in story.split(" ", false):
		var longer := word if line == "" else line + " " + word
		if line and Look.wide(longer, face, points) > room:
			lines.append(line)
			line = word
		else: line = longer
	if line: lines.append(line)
	return lines


func fold(on: bool) -> void:
	folded = on
	size = Vector2(44, 66) if on else Vector2(WIDE, TOP + (PHOTO if _card.get("photo") else 0.0) + 64.0 + 20.0 * _lines.size() + (30.0 if _card.get("credit") else 0.0) + (36.0 if _count else 14.0))
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT): return
	accept_event()
	if folded or event.position.y < TOP:
		fold(not folded)
		turned.emit()
	elif _count and event.position.y > size.y - 36.0 and event.position.x > size.x - 78.0: asked.emit("back" if event.position.x < size.x - 40.0 else "next")


func _draw() -> void:
	if not _card: return
	draw_style_box(Look.box(Color("101d2aeb"), 16, Look.edge), Rect2(Vector2.ZERO, size))
	if folded:
		draw_texture_rect(Look.icon("book", 21), Rect2(11.5, 12, 21, 21), false, Look.accent)
		Look.words(self, Vector2((44.0 - Look.wide(heading.left(5), Look.TITLE, 11)) / 2.0, 0), 47, heading.left(5), Look.TITLE, 11, Look.ink)
		return
	draw_texture_rect(Look.icon("book", 19), Rect2(16, 10, 19, 19), false, Look.accent)
	Look.words(self, Vector2(43, 0), 19.5, heading, Look.TITLE, 16, Look.ink)
	draw_texture_rect(Look.icon("next", 17, 2.2), Rect2(size.x - 34, 11, 17, 17), false, Look.ink)
	var y := TOP
	var photo: Texture2D = _card.get("photo")
	if photo:
		# The middle of it, as wide as the card.
		var full := photo.get_size()
		var tall := minf(full.y, full.x * PHOTO / (WIDE - 2.0))
		var wide := tall * (WIDE - 2.0) / PHOTO
		draw_texture_rect_region(photo, Rect2(1, y, WIDE - 2, PHOTO), Rect2((full.x - wide) / 2.0, (full.y - tall) * _card.get("focus", 0.42), wide, tall))
		y += PHOTO
	Look.words(self, Vector2(17, 0), y + 19, _card.get("kicker", ""), Look.TITLE, 11.5, Look.accent)
	Look.words(self, Vector2(17, 0), y + 44, _card.title, Look.TITLE, 23, Look.ink, WIDE - 30.0)
	y += 74.0
	for line in _lines:
		Look.words(self, Vector2(17, 0), y, line, Look.STORY, 15, Color("eef3f6"))
		y += 20.0
	if _card.get("credit"): Look.words(self, Vector2(17, 0), y + 8.0, _card.credit, Look.STORY, 12, Look.quiet, WIDE - 30.0)
	if not _count: return
	var foot := size.y - 36.0
	draw_line(Vector2(1, foot), Vector2(size.x - 1, foot), Look.edge)
	Look.words(self, Vector2(17, 0), foot + 18, _count, Look.STORY, 13, Look.ink)
	draw_texture_rect(Look.icon("back", 16, 2.2), Rect2(size.x - 66, foot + 10, 16, 16), false, Look.ink)
	draw_texture_rect(Look.icon("next", 16, 2.2), Rect2(size.x - 33, foot + 10, 16, 16), false, Look.ink)

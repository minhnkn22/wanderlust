extends CanvasLayer
## One plain text HUD for the story prototype. Replaced when Atum World's interface panels are pinned.

const Keys := preload("res://addons/anka_world/interface/keys.gd")
const Legend := preload("res://addons/anka_world/interface/legend.gd")
const Curtain := preload("res://addons/anka_world/interface/curtain.gd")

var keys := Keys.new([
	{"id": "move", "keys": [KEY_W, KEY_A, KEY_S, KEY_D], "shows": "WASD", "says": "Move", "group": "Move", "hint": true},
	{"id": "run", "keys": [KEY_SHIFT], "shows": "Shift", "says": "Run", "in": ["foot"], "group": "Move"},
	{"id": "brake", "keys": [KEY_SPACE], "shows": "Space", "says": "Handbrake", "in": ["car"], "group": "Move"},
	{"id": "use", "keys": [KEY_E], "shows": "E", "says": "Use", "in": ["foot"], "group": "Story", "hint": true},
	{"id": "enter", "keys": [KEY_F], "shows": "F", "says": "Get in", "in": ["foot"], "group": "Car"},
	{"id": "leave", "keys": [KEY_F], "shows": "F", "says": "Get out", "in": ["car"], "group": "Car", "hint": true},
	{"id": "advance", "keys": [KEY_N], "shows": "N", "says": "Advance cut", "group": "Story"},
	{"id": "skip", "keys": [KEY_ENTER], "shows": "Enter", "says": "Continue", "group": "Story"},
	{"id": "view", "keys": [KEY_V], "shows": "V", "says": "View", "in": ["car"], "group": "Car"},
	{"id": "rescue", "keys": [KEY_R], "shows": "R", "says": "Back on road", "in": ["car"], "group": "Car"},
	{"id": "photo", "keys": [KEY_7], "shows": "7", "says": "Photo", "group": "Story"},
	{"id": "guide", "keys": [KEY_H], "shows": "H", "says": "All keys", "group": "Story", "hint": true},
])

var hint := Legend.new()
var guide := Legend.new()
var curtain := Curtain.new()
var status_label := Label.new()
var card_label := Label.new()
var notice_label := Label.new()
var credit_label := Label.new()
var game
var _notice_left := 0.0


func setup(for_game) -> void:
	game = for_game
	add_child(curtain)
	guide.columns = PackedFloat32Array([220, 220, 220])
	guide.show_rows(keys.guide())
	guide.visible = false
	for node in [hint, guide, status_label, card_label, notice_label, credit_label]:
		add_child(node)
	for lbl in [status_label, card_label, notice_label, credit_label]:
		lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
		lbl.add_theme_constant_override("outline_size", 4)
	status_label.add_theme_font_size_override("font_size", 14)
	card_label.add_theme_font_size_override("font_size", 18)
	card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.add_theme_font_size_override("font_size", 16)
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credit_label.add_theme_font_size_override("font_size", 12)
	credit_label.text = game.credit_text()


func say(words: String, seconds := 4.5) -> void:
	notice_label.text = words
	_notice_left = seconds if words != "" else 0.0


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var id: String = keys.pressed(event, game.state())
	if id == "":
		if event.keycode == KEY_SPACE and game.card_open():
			game.act("skip_all")
		return
	if id == "guide":
		guide.visible = not guide.visible
		return
	game.act(id)


func show_now(dt: float) -> void:
	_notice_left = maxf(0.0, _notice_left - dt)
	notice_label.visible = _notice_left > 0.0
	var info: Dictionary = game.hud_dict()
	status_label.text = info.get("status", "")
	var card: Dictionary = info.get("card", {})
	if card.is_empty():
		card_label.visible = false
	else:
		card_label.visible = true
		var lines := []
		if card.get("kicker", "") != "": lines.append(str(card.kicker))
		if card.get("title", "") != "": lines.append(str(card.title))
		if card.get("body", "") != "": lines.append(str(card.body))
		if card.get("footer", "") != "": lines.append(str(card.footer))
		card_label.text = "\n".join(lines)

	var rows: Array = keys.hint(game.state())
	var extra: Array = info.get("extra_hints", [])
	if not extra.is_empty():
		rows.push_front(extra)
	hint.show_rows(rows)
	credit_label.text = info.get("credit", game.credit_text())

	var room := get_viewport().get_visible_rect().size
	status_label.position = Vector2(16, 14)
	card_label.size = Vector2(minf(room.x - 80, 760), 0)
	card_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_label.position = Vector2((room.x - card_label.size.x) * 0.5, room.y * 0.28)
	notice_label.size = Vector2(minf(room.x - 80, 760), 0)
	notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice_label.position = Vector2((room.x - notice_label.size.x) * 0.5, room.y * 0.14)
	hint.position = Vector2((room.x - hint.size.x) * 0.5, room.y - hint.size.y - 18)
	guide.position = (room - guide.size) * 0.5
	credit_label.position = Vector2(16, room.y - 26)

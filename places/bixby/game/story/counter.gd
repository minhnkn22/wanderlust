extends PanelContainer
## The menu at the counter: what there is, what it costs, and up to four things to take. The prices, names and sections come from the venue.
##   counter.setup(game)
##   counter.show_menu("sm/bubueys")

const Look := preload("res://addons/anka_world/interface/look.gd")
const Words := preload("res://story/words.gd")
const MOST := 4

var venue := ""
var picks: Array = []
var tip := 15
var _game
var _rows := {}
var _list := VBoxContainer.new()
var _sum := Label.new()
var _pay := Button.new()
var _said := Label.new()
var _title := Label.new()
var _scroll := ScrollContainer.new()
var _tips := {}


func _init() -> void:
	visible = false
	var box := Look.box(Look.plate, 18, Look.edge)
	box.content_margin_left = 24
	box.content_margin_right = 18
	box.content_margin_top = 18
	box.content_margin_bottom = 18
	add_theme_stylebox_override("panel", box)
	custom_minimum_size = Vector2(640, 560)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 10)
	add_child(all)
	var head := HBoxContainer.new()
	_letter(_title, 21, 720, Look.ink)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var shut := _button(Words.line("counter.close"))
	shut.pressed.connect(close)
	head.add_child(shut)
	all.add_child(head)
	_letter(_said, 13, 500, Look.quiet)
	all.add_child(_said)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	_scroll.add_child(_list)
	all.add_child(_scroll)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.text = Words.line("counter.tip")
	_letter(label, 13, 600, Look.quiet)
	foot.add_child(label)
	for share in [0, 10, 15, 20]:
		var one := _button("%d%%" % share)
		one.pressed.connect(func(): _set_tip(share))
		_tips[share] = one
		foot.add_child(one)
	_letter(_sum, 14, 600, Look.ink)
	_sum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.add_child(_sum)
	_dress(_pay, true)
	_pay.pressed.connect(pay)
	foot.add_child(_pay)
	all.add_child(foot)


func setup(game) -> void: _game = game


func open() -> bool: return visible


static func _letter(label: Label, points: int, weight: int, colour: Color) -> void:
	label.add_theme_font_override("font", Look.inter(weight))
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", colour)


static func _dress(button: Button, strong := false) -> void:
	button.add_theme_font_override("font", Look.inter(650))
	button.add_theme_font_size_override("font_size", 13)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled"]:
		var ground := Look.accent if strong else Color(1, 1, 1, 0.1)
		if state == "hover": ground = ground.lightened(0.15) if strong else Color(1, 1, 1, 0.18)
		if state == "disabled": ground = Color(1, 1, 1, 0.05)
		var box := Look.box(ground, 9)
		box.content_margin_left = 13
		box.content_margin_right = 13
		box.content_margin_top = 8
		box.content_margin_bottom = 8
		button.add_theme_stylebox_override(state, box)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]: button.add_theme_color_override(state, Color("171b24") if strong else Look.ink)
	button.add_theme_color_override("font_disabled_color", Color(Look.ink, 0.35))


static func _button(words: String) -> Button:
	var button := Button.new()
	button.text = words
	_dress(button)
	return button


func show_menu(of: String) -> void:
	if of != venue: _fill(of)
	venue = of
	var place: Dictionary = _game.journey.venues[of]
	_title.text = "%s · %s" % [place.name, Words.line("counter.title")]
	_said.text = "%s: %s" % [place.get("staff", place.name), Words.line("counter.welcome")]
	picks = []
	tip = int(place.get("default_tip", 15))
	visible = true
	_scroll.scroll_vertical = 0
	_show()


func close() -> void: visible = false


func _fill(of: String) -> void:
	for row in _list.get_children(): row.queue_free()
	_rows = {}
	var place: Dictionary = _game.journey.venues[of]
	var usual: Array = place.get("default_order", [])
	var section := ""
	# The house's own first, so that whoever knows nothing finds them.
	var menu: Array = place.menu.filter(func(row): return row.id in usual) + place.menu.filter(func(row): return not row.id in usual)
	for item: Dictionary in menu:
		var under: String = Words.line("counter.usual") if item.id in usual else str(item.get("section", ""))
		if under != section:
			section = under
			var heading := Label.new()
			heading.text = section.to_upper()
			_letter(heading, 11, 750, Look.accent)
			heading.custom_minimum_size.y = 30
			heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			_list.add_child(heading)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation", 0)
		var name := Label.new()
		name.text = str(item.name)
		_letter(name, 15, 620, Look.ink)
		words.add_child(name)
		if str(item.get("detail", "")) != "":
			var detail := Label.new()
			detail.text = str(item.detail)
			detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_letter(detail, 12, 450, Look.quiet)
			words.add_child(detail)
		row.add_child(words)
		var price := Label.new()
		price.text = _game.journey.money_text(int(item.price))
		_letter(price, 14, 600, Look.ink)
		row.add_child(price)
		var add := _button(Words.line("counter.add"))
		add.custom_minimum_size.x = 86
		add.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add.pressed.connect(func(): choose(str(item.id)))
		row.add_child(add)
		_list.add_child(row)
		_rows[str(item.id)] = add


## Takes one, or puts it back.
func choose(id: String) -> void:
	if picks.has(id): picks.erase(id)
	elif picks.size() >= MOST:
		_game.hud.say(Words.line("counter.full"), 2.5)
		return
	else: picks.append(id)
	_show()


func _set_tip(share: int) -> void:
	tip = share
	_show()


func _show() -> void:
	for id in _rows:
		_rows[id].text = Words.line("counter.remove" if picks.has(id) else "counter.add")
		_rows[id].modulate = Look.fresh if picks.has(id) else Color.WHITE
	for share in _tips: _tips[share].modulate = Look.accent if share == tip else Color.WHITE
	var bill: Dictionary = _game.journey.bill(venue, picks, tip) if not picks.is_empty() else {}
	var total := int(bill.get("total", 0))
	_sum.text = "%s %s" % [Words.line("counter.total"), _game.journey.money_text(total)] if total else ""
	_pay.text = Words.line("counter.pay", {"total": _game.journey.money_text(total)})
	_pay.disabled = picks.is_empty() or total > _game.journey.cash_cents
	if total > _game.journey.cash_cents: _sum.text = Words.line("counter.short")


func pay() -> void:
	if picks.is_empty(): return
	visible = false
	_game.order(venue, picks, tip)

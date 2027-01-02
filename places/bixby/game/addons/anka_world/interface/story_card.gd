extends "screen.gd"
## A mission, an act or a result: a line above, a title, a note, what came of it, and a colour. One at a time, in the order in which they were shown.
##
##   card.show_card({"kicker": "errand.done", "title": "errand.ice", "note": "errand.ice.note", "accent": Color("2f8f6b"), "rows": [["card.time", "4:10"], ["card.pay", "+12 €"]]})
##   card.show_card({"kicker": "errand.new", "title": "errand.ferry", "short": true})
##   card.show_card({"kicker": "errand.done", "title": "errand.ice", "passes": true, "picture": photo, "gains": [{"icon": "coin", "says": "card.paid", "vars": {"n": 12}}], "then": {"title": "act.2", "grand": true}})
##   Presenting.new(line, {"card": card.present})         # the queue of journey/line.gd, see presenting.gd
##
## Held, which is the rule, it stops the world and waits for the player. `short` is a strip at the top that takes neither the keys nor the time and goes by itself, after `seconds` or as long as
## it takes to read. A tap or `dismiss()` ends it earlier. `grand` fills the whole screen, for an act.
##
## `passes` lets a held card go by itself as well: true after as long as it takes to read, a number after so many seconds and never sooner than that. The time follows what the player chose under Time to
## answer: twice as long, or never. It runs out in a bar, and stands while another window or a menu is in front. Keep open, an arrow, the wheel or a tap on the words holds the card, and then it waits like any other.
## `least` keeps it for so many seconds (10 at most) before Continue works, for a penalty. `picture` is a texture, or a Callable that makes a Control of the game's own. `gains` are what one got:
## {"says", "icon" of look.gd or "picture", "vars"}. `then` is the card that follows this one, several, or a Callable that says so when this one goes. `lands` lets it come down like a stamp.

const Choice := preload("choice.gd")
## Letters that are read in a second, and what it takes to look up.
const LETTERS := 18.0
const LOOK_UP := 2.0

## This one is on the screen now, for a sound or for paying what it tells.
signal entered(card: Dictionary)
## This one has gone. `card` is what was shown.
signal dismissed(card: Dictionary)

var _waiting: Array = []
var _left := INF
# How long the one that passes has altogether.
var _all := INF
var _bar: ProgressBar
var _go: Button
var _plate: Control
## What the game has on the screen that can be pressed, as Rect2 in pixels, such as the buttons of touch.gd. A `short` strip goes below what of it is at the upper edge.
var keep_clear := []:
	set(to):
		if to == keep_clear: return
		keep_clear = to.duplicate()
		# At once, so that it never lies over a button for a picture.
		if visible and showing().get("short", false) and is_inside_tree(): _renew()


func _init() -> void:
	super()
	guard = 0.3
	settles = 0.6


func show_card(card: Dictionary) -> void: _add(card.duplicate(true), Callable())


## For presenting.gd: shows `data` of an entry, and calls `done` once when it has gone.
func present(entry: Dictionary, done: Callable) -> void: _add(entry.get("data", {}).duplicate(true), done)


## What is on the screen, or {}.
func showing() -> Dictionary: return _waiting[0].card if _waiting else {}


## Something is on the screen or waits for its turn.
func busy() -> bool: return not _waiting.is_empty()


## Seconds until this one goes by itself, INF if it waits for the player.
func left() -> float: return _left if _waiting else INF


## A card that passes by itself stays now until the player goes on.
func hold() -> void:
	if not is_open() or not is_finite(_left): return
	_left = INF
	_at = "go_on"
	refresh()


## Where a `short` strip lies now, in pixels, or an empty Rect2. Panels of the game keep clear of it.
func strip() -> Rect2:
	if not visible or not showing().get("short", false) or not is_instance_valid(_plate): return Rect2()
	return _plate.get_global_rect()


func dismiss() -> void:
	if _waiting.is_empty(): return
	var gone: Dictionary = _waiting.pop_front()
	# What follows comes before whatever else waits, and whoever waits for this one waits for that too.
	var next = gone.card.get("then")
	if next is Callable: next = next.call()
	var after: Array = next if next is Array else [next] if next else []
	after = after.filter(func(one): return one is Dictionary and not one.is_empty())
	for i in after.size(): _waiting.insert(i, {"card": after[i].duplicate(true), "done": gone.done if i == after.size() - 1 else Callable()})
	if after: gone.done = Callable()
	# The next one may be of the other kind, so each of them opens and closes by itself.
	if gone.card.get("short", false):
		visible = false
		_clear()
		closed.emit()
	else: shut()
	dismissed.emit(gone.card)
	if gone.done.is_valid(): gone.done.call()
	if _waiting and not visible: _enter()


## Forgets all of them, without a word to anybody. For a game that loads another save.
func drop() -> void:
	_waiting.clear()
	shut()
	visible = false
	_clear()


func _add(card: Dictionary, done: Callable) -> void:
	# A queue that gives no words would hold the game behind a dark screen with nothing on it to press.
	if card.is_empty():
		push_warning("A card without anything on it is over at once")
		if done.is_valid(): done.call_deferred()
		return
	_waiting.append({"card": card, "done": done})
	if _waiting.size() == 1: _enter()


func _enter() -> void:
	var card := showing()
	_age = 0.0
	if not card.get("short", false):
		mouse_filter = MOUSE_FILTER_STOP
		first = "go_on"
		_left = INF
		_all = INF
		var passes = card.get("passes", false)
		if passes:
			# Known before it is built, for what it looks like depends on it.
			_all = maxf(maxf(float(passes) if not passes is bool else 0.0, _least()), LOOK_UP + _letters(card) / LETTERS) * Choice.patience
			if _all <= 0.0: _all = INF
			_left = _all
		raise()
		entered.emit(card)
		return
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = true
	_renew()
	_left = card.get("seconds", clampf(2.0 + text.length() * 0.056, 3.5, 12.0))
	entered.emit(card)


func _back() -> void: _go_on()


func _go_on() -> void: if not early() and _age >= _least(): dismiss()


func _least() -> float: return clampf(float(showing().get("least", 0.0)), 0.0, 10.0)


# How much there is to read on it.
func _letters(card: Dictionary) -> int:
	var vars: Dictionary = card.get("vars", {})
	var out := 0
	for key in ["kicker", "title", "note"]: if card.get(key): out += say(card[key], vars).length()
	for row in card.get("rows", []): out += say(row[0], vars).length() + say(row[1], vars).length()
	for one in card.get("gains", []): out += say(one.get("says", ""), vars.merged(one.get("vars", {}), true)).length()
	return out


func _tick(dt: float) -> void:
	if is_instance_valid(_go): _go.modulate.a = 1.0 if _age >= _least() else 0.45
	if not is_finite(_left) or not looked_at(): return
	_left -= dt
	if is_instance_valid(_bar): _bar.value = _left
	if _left <= 0.0: dismiss()


# Whoever reads on, or puts a finger on the words, wants it to stay. Keys of the game that is behind it do not count.
func _take(event: InputEvent) -> bool:
	if not is_finite(_left) or early(): return false
	for action in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_page_up", "ui_page_down", "ui_focus_next", "ui_focus_prev"]: if event.is_action_pressed(action): hold()
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_RIGHT_Y and absf(event.axis_value) > 0.5: hold()
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed and not (is_instance_valid(_go) and _go.get_global_rect().has_point(event.position)): hold()
	return false


func _process(dt: float) -> void:
	super(dt)
	if is_open() or not visible or _waiting.is_empty(): return
	_age += _real(dt)
	if _stale: _renew()
	# Under a menu it would be read by nobody.
	if any_open() or get_tree().paused: return
	_left -= dt
	if _left <= 0.0: dismiss()


func _notification(what: int) -> void: if what == NOTIFICATION_RESIZED and visible: refresh()


func _build() -> void:
	var card := showing()
	if card.is_empty(): return
	var short: bool = card.get("short", false)
	var grand: bool = card.get("grand", false)
	var vars: Dictionary = card.get("vars", {})
	var ground := Color(Look.plate, 1.0)
	var colour: Color = card.get("accent", Look.accent)
	if not short: shade(Color(ground, 1.0) if grand else Look.shade)
	var plate := Look.panel("Sheet" if short else "Band")
	_plate = plate
	var around := frame(-1.0 if short else 0.0)
	var room := safe(-1.0 if short else 16.0).size
	around.add_child(plate)
	plate.size_flags_vertical = SIZE_SHRINK_BEGIN if short else SIZE_SHRINK_CENTER
	if short:
		plate.size_flags_horizontal = SIZE_SHRINK_CENTER
		plate.custom_minimum_size.x = minf(safe(16.0).size.x, u(520) * lerpf(1.0, Look.text_scale, 0.6))
		var column := Rect2((size.x - plate.custom_minimum_size.x) * 0.5, 0.0, plate.custom_minimum_size.x, size.y * 0.4)
		var top := float(around.get_theme_constant("margin_top"))
		for one in keep_clear: if one is Rect2 and one.intersects(column): top = maxf(top, one.end.y + u(8))
		around.add_theme_constant_override("margin_top", roundi(top))
		plate.mouse_filter = MOUSE_FILTER_STOP
		plate.gui_input.connect(func(event: InputEvent) -> void: if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not early(): dismiss())
		var close: StyleBoxFlat = theme.get_stylebox("panel", "Sheet").duplicate()
		close.content_margin_top = u(14)
		close.content_margin_bottom = u(14)
		close.content_margin_left = u(20)
		plate.add_theme_stylebox_override("panel", close)
	elif grand: plate.add_theme_stylebox_override("panel", Look.padded(Color.TRANSPARENT, 0, 0, 0))
	var middle := Look.stack(u(16 if short or tight() else 24), true)
	middle.size_flags_horizontal = SIZE_FILL if short else SIZE_SHRINK_CENTER
	# On a phone that lies, large letters need the width that a picture would take.
	var pictured: bool = not short and card.get("picture") != null and not (low() and Look.text_scale > 1.25)
	# Beside the words, or above them where they need the width.
	var above := pictured and not low() and room.x / (unit() * Look.text_scale) < 760.0
	if not short and not low(): middle.custom_minimum_size.x = minf(safe(edge() if narrow() else 24.0).size.x, u(1060 if pictured and not above else 860) * lerpf(1.0, Look.text_scale, 0.5))
	# What is left for the words where the buttons stand beside them.
	var words_wide := room.x - u(60) - (u(250) * lerpf(1.0, Look.text_scale, 0.8) if low() else 0.0)
	# What stands left of the words, and so left of the buttons under them.
	var before := 0.0
	if pictured and not above:
		var image := Look.picture(card.picture, Vector2(3, 2) * u((56 if cramped() else 76) if low() else 112))
		words_wide -= image.custom_minimum_size.x
		before = image.custom_minimum_size.x + middle.get_theme_constant("separation")
		# Where the words scroll it stands beside their beginning.
		image.size_flags_vertical = SIZE_SHRINK_BEGIN if low() else SIZE_SHRINK_CENTER
		middle.add_child(image)
	var line := ColorRect.new()
	line.color = Look.legible(colour, ground, 3.0)
	line.custom_minimum_size.x = u(5)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	middle.add_child(line)
	var rows := Look.stack(u(2 if short else 8))
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.add_child(rows)
	if above:
		var wide := minf(middle.custom_minimum_size.x, room.x) - u(40)
		var image := Look.picture(card.picture, Vector2(wide, minf(wide / 1.9, room.y * 0.3)))
		rows.add_child(image)
		image.size_flags_horizontal = SIZE_EXPAND_FILL
		_space(rows, 6)
	if card.get("kicker"):
		var over := Look.label(say(card.kicker, vars).to_upper(), "Kicker")
		over.add_theme_color_override("font_color", Look.legible(colour, ground))
		rows.add_child(over)
	var title := Look.label(say(card.get("title", ""), vars), "Title")
	var small := low() or narrow()
	title.add_theme_font_size_override("font_size", Look.points(24 if short else (40 if small else 64) if grand else 26 if tight() else 30 if small else 42, unit()))
	rows.add_child(title)
	if card.get("note"): rows.add_child(Look.label(say(card.note, vars), "Quiet" if short else ""))
	if card.get("rows"):
		if card.get("note"):
			_space(rows, 4)
		rows.add_child(_results(card.rows, vars))
	if card.get("gains") and not short:
		_space(rows, 4)
		var got := HFlowContainer.new()
		got.mouse_filter = MOUSE_FILTER_IGNORE
		for gap in ["h_separation", "v_separation"]: got.add_theme_constant_override(gap, roundi(u(8)))
		for one in card.gains: got.add_child(chip(say(one.get("says", ""), vars.merged(one.get("vars", {}), true)), one.get("icon", ""), one.get("picture"), clampf(words_wide, u(120), u(420))))
		rows.add_child(got)
	if short: plate.add_child(middle)
	else:
		_go = press("go_on", card.get("go_on", "ui.card.go_on"), _go_on, "Primary")
		_go.size_flags_horizontal = SIZE_FILL if low() else SIZE_SHRINK_BEGIN
		if _age < _least(): _go.modulate.a = 0.45
		var buttons: Container = Look.stack(u(8)) if low() else HFlowContainer.new()
		for gap in ["h_separation", "v_separation"]: if not low(): buttons.add_theme_constant_override(gap, roundi(u(10)))
		buttons.add_child(_go)
		_bar = null
		if is_finite(_left):
			buttons.add_child(press("hold", "ui.card.hold", hold, "", "pause"))
			_bar = ProgressBar.new()
			_bar.show_percentage = false
			_bar.max_value = _all
			_bar.step = 0.0
			_bar.value = _left
			_bar.custom_minimum_size.y = u(4)
			_bar.accessibility_name = say("ui.card.passes", {"n": ceili(_left)})
			_bar.add_theme_stylebox_override("background", Look.padded(Color(Look.ink, 0.16), u(2), 0, 0))
			_bar.add_theme_stylebox_override("fill", Look.padded(Look.legible(Look.quiet, ground, 3.0), u(2), 0, 0))
		var foot := Look.stack(0)
		foot.add_theme_constant_override("separation", roundi(u(18)))
		foot.size_flags_horizontal = SIZE_SHRINK_CENTER
		# Beside the words on a phone, where a button below them would hide what came of it.
		var all := Look.stack(u(18), low())
		var long := roll(middle)
		if not low(): middle.size_flags_horizontal = SIZE_SHRINK_CENTER | SIZE_EXPAND
		all.add_child(long)
		if low(): foot.size_flags_vertical = SIZE_SHRINK_END
		else: foot.custom_minimum_size.x = middle.custom_minimum_size.x
		var indent := MarginContainer.new()
		indent.add_theme_constant_override("margin_left", roundi(u(4) if low() else u(29) + before))
		indent.add_theme_constant_override("margin_right", roundi(u(4)))
		indent.add_theme_constant_override("margin_top", roundi(u(4)))
		indent.add_theme_constant_override("margin_bottom", roundi(u(4)))
		var below := Look.stack(u(10))
		if _bar: below.add_child(_bar)
		below.add_child(buttons)
		indent.add_child(below)
		foot.add_child(indent)
		all.add_child(foot)
		var edges := MarginContainer.new()
		for at in ["left", "right"]: edges.add_theme_constant_override("margin_" + at, roundi(u(20 if low() else 0)))
		edges.add_child(all)
		plate.add_child(edges)
		_reader = long
		_only_reader = true
		fit(plate, [long], room.y)
	if card.get("lands", false) and _age == 0.0 and not Look.calm and is_inside_tree():
		# Once it has its size. A container straightens whatever it holds when it lays it out, and not in between.
		var lands := func(by: float) -> void:
			if not is_instance_valid(plate): return
			plate.pivot_offset = plate.size * 0.5
			plate.scale = Vector2.ONE * by
		plate.create_tween().tween_method(lands, 1.3, 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	appear(plate, 0.25)


func _space(into: Control, points: float) -> void:
	var made := Control.new()
	made.custom_minimum_size.y = u(points)
	made.mouse_filter = MOUSE_FILTER_IGNORE
	into.add_child(made)


func _results(results: Array, vars: Dictionary) -> Control:
	var out := HFlowContainer.new()
	out.mouse_filter = MOUSE_FILTER_IGNORE
	out.add_theme_constant_override("h_separation", roundi(u(36)))
	out.add_theme_constant_override("v_separation", roundi(u(8)))
	for row in results:
		var both := Look.stack(0)
		both.add_child(Look.label(say(row[0], vars), "Quiet", false))
		var value := Look.label(say(row[1], vars), "Strong", false)
		value.add_theme_font_size_override("font_size", Look.points(22, unit()))
		both.add_child(value)
		out.add_child(both)
	return out

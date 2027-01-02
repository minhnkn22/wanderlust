extends "screen.gd"
## Something to read that one holds up: a letter, a photograph, a ticket, a document. Pages, a closer look, and the same words in plain type.
##
##   paper.put_away.connect(func(id): story.read(id))
##   paper.hold({"id": "letter.ines", "title": "letter.ines.title", "pages": [
##       {"picture": scan, "text": "letter.ines.1"},                                       a picture, and what stands on it
##       {"heading": "ticket.head", "rows": [["ticket.from", "ticket.quay"]], "text": "ticket.text", "sign": "ticket.sign", "face": handwriting}]})   typed here, on paper
##
##   paper.hold({"id": "phone", "title": "phone.title", "about": "phone.whose", "thought": "phone.hm", "pages": [{"chat": [{"who": "Maud", "when": "22:14", "text": "phone.1"}, {"who": "Yann", "text": "phone.2", "own": true}]}]})
##
## A page without a picture is drawn by leaf.gd, whose head says all that may stand on one: fields, a table, a stamp, a badge, a picture, a chat. Words may be Callables, and `refresh()` asks them again.
## The lines of a chat arrive one after another, as fast as somebody writes them. `there` of a page is how many are there from the start (1), `pace` 2 is twice as fast and 0 all at once, and so is
## `at_once` for the whole paper. Show all, a tap on the sheet or the wish for less motion end the waiting. `add` brings a line that is written while one looks.
##
## Whoever cannot read the picture takes the text instead, or beside it where there is room. `text` may be left out of a photograph that says nothing. `ground` and `ink` on a page colour its paper.
## Page Up, Page Down and the shoulders of a gamepad turn pages, + and − and its triggers zoom, and so do the wheel and two fingers.

signal put_away(id: String)
## A page has been looked at for the first time since it was held up. 0 is the first.
signal turned(page: int)
## It is held up now. What it gives to whoever looks at it can be given.
signal opened(id: String)
## Line `n` of a chat has come, for a sound. 0 is the first.
signal arrived(n: int)

const Leaf := preload("leaf.gd")

const MOST := 4.0

var page := 0
var _now := {}
var _zoom := 1.0
var _plain := false
var _seen := {}
var _done := Callable()
var _sheet: Control
var _written: Leaf
# page -> how many lines of its chat have come. Pages without one are not in it.
var _there := {}
# Seconds until the next one.
var _next := 0.0
var _tapped := Vector2.INF
var _whole := Vector2.ZERO
var _fingers := {}
var _pulled := {}
# What the tools take from the width where they stand at the side.
var _beside := 0.0
# The words on the tools had no room beside each other.
var _brief := false
# Height of the title and the tools.
var _above := 0.0


func _init() -> void:
	super()
	guard = 0.3


func hold(what: Dictionary, done := Callable()) -> void:
	_now = what.duplicate()
	_done = done
	page = 0
	_zoom = 1.0
	_plain = false
	_seen = {}
	_there = {}
	for i in _pages().size():
		var chat: Array = _pages()[i].get("chat", [])
		var pace: float = _pages()[i].get("pace", 1.0)
		if chat and not Look.calm and pace > 0.0 and not _now.get("at_once", false): _there[i] = clampi(int(_pages()[i].get("there", 1)), 0, chat.size())
	_wait()
	first = "all" if coming() else "close"
	raise()
	opened.emit(str(_now.get("id", "")))
	_look()


## For presenting.gd.
func present(entry: Dictionary, done: Callable) -> void: hold({"id": entry.get("id", "")}.merged(entry.get("data", {}), true), done)


func turn(by: int) -> void:
	var to := clampi(page + by, 0, _pages().size() - 1)
	if to == page: return
	page = to
	_zoom = 1.0
	_wait()
	_renew()
	_look()


## Whether lines of the chat on this page are still to come.
func coming() -> bool: return _there.has(page) and _there[page] < _page().get("chat", []).size()


## All lines of the chat at once.
func show_all() -> void:
	if not coming(): return
	_there[page] = _page().chat.size()
	first = "close"
	if focused() == "all": _at = "close"
	_renew()


## One more line of a chat, written while somebody looks at it or before they turn to it. -1 is the page that is open.
func add(said: Dictionary, to := -1) -> void:
	if to < 0: to = page
	var pages: Array = _pages().duplicate()
	var its: Dictionary = pages[to].duplicate()
	var before: int = its.get("chat", []).size()
	its.chat = its.get("chat", []) + [said]
	pages[to] = its
	_now.pages = pages
	if not _there.has(to): _there[to] = before
	if to != page or not is_open(): return
	if _written and not _plain:
		_written._of = its
		_written.there = _there[to]
		_wait()
	else: refresh()


func _wait() -> void:
	if not coming(): return
	var next: Dictionary = _page().chat[_there[page]]
	_next = clampf(0.5 + say(next.get("text", ""), _now.get("vars", {})).length() * 0.022, 0.8, 2.6) / maxf(0.05, _page().get("pace", 1.0))


func _arrive() -> void:
	if not coming(): return
	_there[page] += 1
	if _written: _written.more()
	arrived.emit(_there[page] - 1)
	_wait()
	# The button goes once it has nothing to do.
	if not coming(): _all_came()
	_follow()


func _all_came() -> void:
	first = "close"
	if focused() == "all": _at = "close"
	refresh()


# The newest line comes into sight, unless somebody has gone back to read an older one.
func _follow() -> void:
	if not is_instance_valid(_reader): return
	var bar := _reader.get_v_scroll_bar()
	if _reader.scroll_vertical < bar.max_value - bar.page - u(60): return
	for i in 2: await get_tree().process_frame
	if is_instance_valid(_reader): _reader.scroll_vertical = ceili(_reader.get_v_scroll_bar().max_value)


## 1 shows the whole page, 4 is the nearest.
func zoom(to: float) -> void:
	to = clampf(to, 1.0, MOST)
	if _plain or not _sheet or is_equal_approx(to, _zoom): return
	# What is in the middle stays there.
	var half := _reader.size * 0.5
	var middle := (Vector2(_reader.scroll_horizontal, _reader.scroll_vertical) + half) / _sheet.custom_minimum_size.max(half * 2.0)
	_zoom = to
	_enlarge()
	await get_tree().process_frame
	if not is_instance_valid(_reader): return
	var at := middle * _sheet.custom_minimum_size.max(half * 2.0) - half
	_reader.scroll_horizontal = roundi(at.x)
	_reader.scroll_vertical = roundi(at.y)


func zoomed() -> float: return _zoom


func plain(on: bool) -> void:
	if not _words_of(_page()): return
	_plain = on
	_zoom = 1.0
	_renew()


func shut() -> void:
	if not is_open(): return
	super()
	var done := _done
	_done = Callable()
	put_away.emit(str(_now.get("id", "")))
	if done.is_valid(): done.call()


func _pages() -> Array: return _now.get("pages", [{}])
func _page() -> Dictionary: return _pages()[page]


func _look() -> void:
	if _seen.has(page): return
	_seen[page] = true
	turned.emit(page)


func _back() -> void:
	# Out of a near look first.
	if _zoom > 1.0: zoom(1.0)
	elif not early(): shut()


func _words_of(of: Dictionary) -> String:
	var vars: Dictionary = _now.get("vars", {})
	var as_words := func(what) -> String: return say(what, vars)
	var out := [Leaf.words_of(of, as_words)]
	if _now.get("about"): out.push_front(as_words.call(_now.about))
	if _now.get("thought"): out.append(as_words.call(_now.thought))
	return "\n\n".join(out.filter(func(one): return one != ""))


func _build() -> void:
	shade(Color(Look.shade, maxf(Look.shade.a, 0.82)))
	var vars: Dictionary = _now.get("vars", {})
	var of := _page()
	var around := frame(16.0 if low() or narrow() else 28.0)
	# The tools stand below, and at the right of a phone, where there is no height to give away.
	var all := Look.stack(u(14), low())
	around.add_child(all)
	var has_words := _words_of(of) != ""
	var picture: Texture2D = of.get("picture")
	var room := safe(16.0 if low() or narrow() else 28.0).size
	var side := has_words and picture and not low() and room.x / unit() > 1100.0 * Look.text_scale
	_brief = false
	var tools := _tools(has_words and not side)
	all.add_child(tools)
	if not _icons() and tools.get_combined_minimum_size().x > room.x:
		_brief = true
		all.remove_child(tools)
		tools.free()
		tools = _tools(has_words and not side)
		all.add_child(tools)
	_beside = tools.get_combined_minimum_size().x + u(14) if low() else 0.0
	var desk := Look.stack(u(10))
	desk.size_flags_horizontal = SIZE_EXPAND_FILL
	desk.size_flags_vertical = SIZE_EXPAND_FILL
	all.add_child(desk)
	all.move_child(desk, 0)
	# On the dark behind everything, whatever the colours of the game are.
	var light := Look.legible(Color(1, 1, 1, 1), Color.BLACK)
	if _now.get("title"):
		var title := Look.label(say(_now.title, vars), "Heading")
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_color_override("font_color", light)
		if low() or narrow(): title.add_theme_font_size_override("font_size", Look.points(18, unit()))
		desk.add_child(title)
	# Where the tools have no room for it, the page is told under the title.
	if _icons() and not low() and _pages().size() > 1:
		var count := Look.label(say("ui.paper.page", {"n": page + 1, "of": _pages().size()}), "Quiet")
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.add_theme_color_override("font_color", light)
		desk.add_child(count)
	# What the title and the tools leave of the height, which words that are read as text may fill.
	_above = 0.0 if low() else tools.get_combined_minimum_size().y + u(14)
	for told in desk.get_children():
		told.size.x = room.x - _beside
		_above += told.get_minimum_size().y + u(10)
	var halves := Look.stack(u(20), true)
	halves.size_flags_vertical = SIZE_EXPAND_FILL
	desk.add_child(halves)
	_sheet = null
	_written = null
	if _plain and has_words: halves.add_child(_typed(of))
	else:
		halves.add_child(_shown(of, picture))
		if side:
			var beside := _typed(of)
			beside.size_flags_stretch_ratio = 0.62
			halves.add_child(beside)
			_reader = halves.get_child(0).get_child(0)
	_only_reader = true
	appear(desk)


# The words alone, in the type of everything else.
func _typed(of: Dictionary) -> Control:
	var plate := Look.panel("Sheet")
	plate.size_flags_horizontal = SIZE_EXPAND_FILL
	plate.size_flags_vertical = SIZE_SHRINK_CENTER
	plate.mouse_filter = MOUSE_FILTER_STOP
	var words := Look.label(_words_of(of))
	words.add_theme_constant_override("line_spacing", roundi(u(7)))
	var long := roll(words)
	long.set_meta("id", "words %d" % page)
	plate.add_child(long)
	_reader = long
	# Lines that are too long are hard to find back from.
	if _plain:
		plate.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_CENTER
		plate.custom_minimum_size.x = minf(u(760) * Look.text_scale, safe(16.0).size.x - _beside)
	fit(plate, [long], safe(16.0 if low() or narrow() else 28.0).size.y - _above)
	return plate


func _shown(of: Dictionary, picture: Texture2D) -> Control:
	var holder := MarginContainer.new()
	holder.size_flags_horizontal = SIZE_EXPAND_FILL
	holder.size_flags_vertical = SIZE_EXPAND_FILL
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	_reader = ScrollContainer.new()
	_reader.set_meta("id", "sheet %d" % page)
	_reader.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if picture else ScrollContainer.SCROLL_MODE_DISABLED
	holder.add_child(_reader)
	var middle := CenterContainer.new()
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.size_flags_vertical = SIZE_EXPAND_FILL
	middle.mouse_filter = MOUSE_FILTER_PASS
	_reader.add_child(middle)
	if picture:
		var image := TextureRect.new()
		image.texture = picture
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		image.mouse_filter = MOUSE_FILTER_PASS
		image.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		image.accessibility_name = _words_of(of)
		_sheet = image
		_whole = picture.get_size()
		_reader.resized.connect(_enlarge)
	else:
		_sheet = _leaf(of)
		_whole = Vector2.ZERO
		if coming(): _written.write_dots(true)
	middle.add_child(_sheet)
	_reader.gui_input.connect(_pull)
	return holder


# As large as it fits, times the zoom. Paper that is typed here gets larger letters instead, so that its lines break anew and stay on the screen.
func _enlarge() -> void:
	if not _sheet: return
	if _whole == Vector2.ZERO:
		_renew()
		return
	var by := minf(_reader.size.x / _whole.x, _reader.size.y / _whole.y)
	_sheet.custom_minimum_size = (_whole * by * _zoom).floor()


# About what it is, the sheet, and what one thinks of it, below each other, so that they scroll together.
func _leaf(of: Dictionary) -> Control:
	var wide := minf(safe(16.0).size.x - (_beside if low() else u(20)), u(float(of.get("wide", 600.0))) * sqrt(_zoom) * lerpf(1.0, Look.text_scale, 0.6))
	var vars: Dictionary = _now.get("vars", {})
	_written = Leaf.new()
	_written.say = say
	_written.unit = unit()
	_written.near = _zoom
	_written.letters = Look.text_scale
	_written.across = wide
	_written.tight = tight()
	_written.there = _there.get(page, -1)
	_written.write(of, vars)
	if not _now.get("about") and not _now.get("thought"): return _written
	var all := Look.stack(u(12))
	if _now.get("about"):
		var about := Look.label(say(_now.about, vars), "Quiet")
		about.custom_minimum_size.x = wide
		about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		about.add_theme_color_override("font_color", Look.legible(Color(0.86, 0.88, 0.9), Color.BLACK))
		all.add_child(about)
	all.add_child(_written)
	if _now.get("thought"):
		var note := PanelContainer.new()
		note.mouse_filter = MOUSE_FILTER_PASS
		var ground := Color(Look.paper, 1.0).lerp(Color(Look.accent, 1.0), 0.3)
		note.add_theme_stylebox_override("panel", Look.padded(ground, u(4), u(12 if tight() else 18), u(11)))
		note.custom_minimum_size.x = wide
		var words := Look.label(say(_now.thought, vars))
		words.add_theme_font_override("font", Look.inter(600))
		words.add_theme_color_override("font_color", Look.legible(Look.paper_ink, ground))
		note.add_child(words)
		all.add_child(note)
	return all


# Only icons where the words would not fit beside each other: on a phone either way, or where they turned out to be too long.
func _icons() -> bool: return low() or narrow() or _brief


func _tools(can_read: bool) -> Control:
	var upright := _icons()
	# In the smallest window a closer look waits until the chat is there. Keys, a wheel and two fingers still have it.
	var nearer := not _plain and not (tight() and coming())
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", Look.padded(Look.sheet(), u(Look.corner), u(8), u(8), Look.edge, maxf(1.0, u(1))))
	plate.size_flags_horizontal = SIZE_SHRINK_CENTER
	plate.size_flags_vertical = SIZE_SHRINK_CENTER
	var row: Container
	if not upright: row = Look.stack(u(8), true)
	else:
		row = GridContainer.new()
		var many := (1 if coming() and not _plain else 0) + (2 if _pages().size() > 1 else 0) + (2 if nearer else 0) + (1 if can_read or _plain else 0) + 1
		var button := maxf(maxf(u(48), least()), u(20) * Look.text_scale + 2.0 * u(8.0 if tight() else 16.0))
		# Two beside each other at the side of a phone that lies, where seven would not fit below each other. Below, as many in a row as the width has room for.
		row.columns = 2 if low() else clampi(floori((safe(16.0).size.x - u(16) + u(4)) / (button + u(4))), 1, many)
		# As many rows as it takes, and about as many buttons in each, not one alone below the others.
		if not low(): row.columns = ceili(many / ceilf(many / float(row.columns)))
		row.add_theme_constant_override("h_separation", roundi(u(4)))
		row.add_theme_constant_override("v_separation", roundi(u(4)))
	plate.add_child(row)
	if _pages().size() > 1:
		var back := press_icon("before", "back", "ui.paper.before", turn.bind(-1))
		var on := press_icon("next", "next", "ui.paper.next", turn.bind(1))
		_grey(back, page == 0)
		_grey(on, page == _pages().size() - 1)
		row.add_child(back)
		if not upright:
			var count := Look.label(say("ui.paper.page", {"n": page + 1, "of": _pages().size()}), "Quiet", false)
			count.size_flags_vertical = SIZE_SHRINK_CENTER
			row.add_child(count)
		row.add_child(on)
	if coming() and not _plain: row.add_child(press_icon("all", "chat", "ui.paper.all", show_all) if upright else press("all", "ui.paper.all", show_all, "", "chat"))
	if nearer:
		row.add_child(press_icon("further", "less", "ui.paper.further", func() -> void: zoom(_zoom / 1.5)))
		row.add_child(press_icon("closer", "more", "ui.paper.closer", func() -> void: zoom(_zoom * 1.5)))
	if can_read or _plain:
		var says := "ui.paper.as_paper" if _plain else "ui.paper.as_text"
		row.add_child(press_icon("text", "photo" if _plain else "text", says, func() -> void: plain(not _plain)) if upright else press("text", says, func() -> void: plain(not _plain), "", "photo" if _plain else "text"))
	row.add_child(press_icon("close", "close", "ui.paper.put_away", shut) if upright else press("close", "ui.paper.put_away", shut, "Primary"))
	return plate


# It keeps its place and the focus, so that nobody who turns to the last page is thrown out of the row.
func _grey(button: Button, on: bool) -> void:
	if on: button.modulate.a = 0.45


func _pull(event: InputEvent) -> void:
	# A tap on the sheet, and not the end of pulling it.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: _tapped = event.global_position
		elif coming() and event.global_position.distance_to(_tapped) < u(10): _arrive()
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and not touch:
		scroll_by(-event.relative)
		_reader.accept_event()
	elif event is InputEventMouseButton and event.pressed and _whole != Vector2.ZERO and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom(_zoom * (1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2))
		_reader.accept_event()


func _take(event: InputEvent) -> bool:
	if event is InputEventMagnifyGesture:
		zoom(_zoom * event.factor)
		return true
	if event is InputEventScreenTouch:
		if event.pressed: _fingers[event.index] = event.position
		else: _fingers.erase(event.index)
		return false
	if event is InputEventScreenDrag and _fingers.has(event.index):
		if _fingers.size() != 2:
			_fingers[event.index] = event.position
			return false
		var was: float = _fingers.values()[0].distance_to(_fingers.values()[1])
		_fingers[event.index] = event.position
		if was > 1.0: zoom(_zoom * _fingers.values()[0].distance_to(_fingers.values()[1]) / was)
		return true
	if event is InputEventJoypadMotion:
		var was: float = _pulled.get(event.axis, 0.0)
		_pulled[event.axis] = event.axis_value
		for pair in [[JOY_AXIS_TRIGGER_RIGHT, 1.5], [JOY_AXIS_TRIGGER_LEFT, 1.0 / 1.5]]:
			if event.axis == pair[0] and event.axis_value > 0.5 and was <= 0.5: zoom(_zoom * pair[1])
		# Near by, the left stick moves the page and not the focus. The cross still does that.
		return _zoom > 1.0 and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_LEFT_SHOULDER: turn(-1)
			JOY_BUTTON_RIGHT_SHOULDER: turn(1)
			_: return false
		return true
	if not event is InputEventKey or not event.pressed: return false
	match Keys.code(event):
		KEY_PAGEUP: turn(-1)
		KEY_PAGEDOWN: turn(1)
		KEY_PLUS, KEY_EQUAL, KEY_KP_ADD: zoom(_zoom * 1.5)
		KEY_MINUS, KEY_KP_SUBTRACT: zoom(_zoom / 1.5)
		KEY_LEFT, KEY_RIGHT:
			if _zoom == 1.0: return false
			scroll_by(Vector2(u(56) * (1 if Keys.code(event) == KEY_RIGHT else -1), 0))
		_: return false
	return true


func _tick(dt: float) -> void:
	if coming() and not _plain and looked_at():
		_next -= dt
		if _next <= 0.0: _arrive()
		if coming() and _written and not is_instance_valid(_written._dots): _written.write_dots(true)
	if _zoom == 1.0 or not keys.using_pad(): return
	var pan := Vector2(_pulled.get(JOY_AXIS_LEFT_X, 0.0), _pulled.get(JOY_AXIS_LEFT_Y, 0.0))
	if pan.length() > 0.25: scroll_by(pan * u(900) * dt)

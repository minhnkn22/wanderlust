extends "screen.gd"
## The pages of a settings.gd: what there is at the left, its rows at the right, and the keys and buttons of a keys.gd on a page of their own.
##
##   screen.settings = settings
##   menu.pages.settings = {"screen": screen}       # or screen.open(), from a game without a menu
##
## Everything works at once. What could leave the player before a black screen is undone after ten seconds unless they say that it is fine.

const Settings := preload("settings.gd")
const Choice := preload("choice.gd")
## Seconds for a key to be pressed, and for a risky change to be kept.
const LISTENS := 6.0
const TRIES := 10.0

var settings: set = _with_settings
var page := ""
## The question that lies over it now, or null.
var asking: Control
var _hears := {}
# What went wrong, as a func() -> String, so that it is said in the language of the moment.
var _notice = null
var _stop: Button
var _wait: Label


func open(at := "") -> void:
	page = at if at in settings.pages() else settings.pages()[0]
	first = "page." + page
	_notice = null
	raise()


func show_page(to: String) -> void:
	page = to
	_notice = null
	_at = "page." + to
	_renew()


func _with_settings(to) -> void:
	settings = to
	settings.changed.connect(_heard_of)


func _heard_of(id: String, _value) -> void:
	# A slide shows its own number, and is not taken from the hand that holds it.
	if id != "keys" and settings.row(id).get("kind") == "slide" and part(id):
		_numbers(id)
		return
	refresh()


func _exit_tree() -> void:
	super()
	if settings: settings.settle(false)


func _back() -> void: shut()


func shut() -> void:
	_stop_hearing()
	super()


# --- what is seen

func _build() -> void:
	if not settings or _away: return
	shade()
	var plate := Look.panel("Sheet")
	plate.mouse_filter = MOUSE_FILTER_STOP
	var room := safe(edge()).size
	plate.custom_minimum_size = Vector2(minf(room.x, u(1060) * lerpf(1.0, Look.text_scale, 0.5)), minf(room.y, u(640)))
	plate.size_flags_horizontal = SIZE_SHRINK_CENTER
	plate.size_flags_vertical = SIZE_SHRINK_CENTER
	frame().add_child(plate)
	var all := Look.stack(u(8 if low() else 16))
	plate.add_child(all)
	all.add_child(head(say("ui.menu.settings"), shut))
	# On a phone that stands the names of the pages go above what is on them, as many in a row as fit, for beside them each would have a third of the width.
	var stacked := plate.custom_minimum_size.x / (unit() * Look.text_scale) < 640.0
	var halves := Look.stack(u(8 if stacked else 16 if low() else 28), not stacked)
	halves.size_flags_vertical = SIZE_EXPAND_FILL
	all.add_child(halves)
	var names := Look.stack(u(4 if stacked else 2), stacked)
	var widest := 0.0
	for one in settings.pages():
		var button: Button = press("page." + one, say("ui.set." + one), show_page.bind(one), "Row") if stacked else entry("page." + one, say("ui.set." + one), "", false, show_page.bind(one), "Row")
		if one == page:
			here(button)
			button.add_theme_font_override("font", Look.inter(750))
			for label in button.find_children("*", "Label", true, false): label.add_theme_font_override("font", Look.inter(750))
		for word in say("ui.set." + one).split(" "): widest = maxf(widest, Look.inter(750).get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.points(18.5, unit())).x)
		names.add_child(button)
		# A name that is longer than the row itself, with large letters in a small window, goes on in a second line.
		if stacked:
			var most := plate.custom_minimum_size.x - theme.get_stylebox("panel", "Sheet").get_minimum_size().x
			# Reckoned from the letters, for a button that is not in the tree yet does not know its own.
			if Look.inter(750).get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, theme.get_font_size("font_size", "Row")).x + theme.get_stylebox("normal", "Row").get_minimum_size().x + 2.0 > most:
				button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				button.custom_minimum_size.x = floorf(most)
	if stacked:
		# One row that a finger pulls sideways, and that follows the focus of keys and gamepads.
		var across := ScrollContainer.new()
		across.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		across.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		across.follow_focus = true
		across.set_meta("id", "pages")
		across.add_child(names)
		halves.add_child(across)
	else:
		var index := roll(names)
		index.set_meta("id", "pages")
		index.size_flags_stretch_ratio = 0.4
		# No name of a page is broken inside a word: its margins and the bar beside it come on top.
		index.custom_minimum_size.x = minf(widest + u(48), plate.custom_minimum_size.x * 0.45)
		index.size_flags_vertical = SIZE_EXPAND_FILL
		halves.add_child(index)
	var inside := Look.stack(u(2))
	if _notice:
		var told := Look.label(say(_notice))
		told.add_theme_color_override("font_color", Look.legible(Look.danger, Look.sheet()))
		inside.add_child(told)
	# Names beside what sets them, or above it where letters are large or the screen is small.
	var narrow := plate.custom_minimum_size.x * (1.0 if stacked else 0.66) / (unit() * Look.text_scale) < 560.0
	if page == "keys": _keys(inside, narrow)
	else:
		for one in settings.rows: if one.page == page and Settings.shown(one) and one.get("kind") != "data": inside.add_child(_row(one, narrow))
	var gap := Control.new()
	gap.custom_minimum_size.y = u(8)
	inside.add_child(gap)
	# The sign alone in a window that has no room for the words. Whoever cannot see it is told them.
	var all_back := press_icon("reset", "undo", "ui.set.reset_page", _ask_reset, "") if cramped() else press("reset", "ui.set.reset_page", _ask_reset, "", "undo")
	all_back.size_flags_horizontal = SIZE_SHRINK_BEGIN
	# In line with the names of the rows above it.
	var in_line := Look.panel("Line")
	in_line.add_child(all_back)
	inside.add_child(in_line)
	var clear := MarginContainer.new()
	clear.add_theme_constant_override("margin_right", roundi(u(8 if tight() else 14)))
	clear.add_theme_constant_override("margin_left", roundi(u(2)))
	clear.add_theme_constant_override("margin_bottom", roundi(u(4)))
	clear.add_child(inside)
	var long := roll(clear)
	long.set_meta("id", "rows of " + page)
	long.size_flags_vertical = SIZE_EXPAND_FILL
	halves.add_child(long)
	_reader = long
	if not low(): all.add_child(hints([["ui_accept", "ui.choose"], ["ui_cancel", "ui.back"]]))
	appear(plate)
	if _hears: _listen_sheet()


# A name, a word of help and the control, lit as one while the focus is on it.
func _line(says: String, help: String, control: Control, narrow: bool) -> PanelContainer:
	var out := Look.panel("Line")
	var both := Look.stack(u(6 if narrow else 18), not narrow)
	out.add_child(both)
	var words := Look.stack(0)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	var name_ := Look.label(says)
	name_.add_theme_font_override("font", Look.inter(600))
	words.add_child(name_)
	if help: words.add_child(Look.label(help, "Quiet"))
	both.add_child(words)
	control.size_flags_horizontal = SIZE_EXPAND_FILL
	control.size_flags_vertical = SIZE_SHRINK_CENTER
	both.add_child(control)
	return out


func _lit_by(line: PanelContainer, control: Control) -> void:
	control.focus_entered.connect(func() -> void: line.theme_type_variation = "LineOn")
	control.focus_exited.connect(func() -> void: line.theme_type_variation = "Line")


func _row(one: Dictionary, narrow: bool) -> Control:
	var says := say(one.get("says", "ui.set." + one.id))
	var help := say(one.help) if one.has("help") else ""
	var control: Control
	var on: Control
	match one.kind:
		"slide":
			control = Look.stack(u(6 if tight() else 12), true)
			var slider := HSlider.new()
			slider.min_value = one.from
			slider.max_value = one.to
			slider.step = one.get("step", 0.05)
			slider.value = settings.of(one.id)
			slider.scrollable = false
			slider.custom_minimum_size = Vector2(u(64 if tight() else 150), maxf(u(48), least()))
			slider.size_flags_horizontal = SIZE_EXPAND_FILL
			slider.mouse_filter = MOUSE_FILTER_PASS
			slider.set_meta("id", one.id)
			slider.value_changed.connect(func(to: float) -> void: _change(one.id, to))
			attend(slider)
			var number := Look.label(_shown(one), "Strong", false)
			number.name = "Number"
			number.custom_minimum_size.x = u(46 if tight() else 62) * Look.text_scale
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			number.size_flags_vertical = SIZE_SHRINK_CENTER
			control.add_child(slider)
			control.add_child(number)
			on = slider
		"do":
			# A button that wants the settings, such as the one that lets the player move the touch buttons and keeps where they are, gets them.
			control = press(one.id, one.get("button", says), func() -> void:
				if one.does.get_argument_count() > 0: one.does.call(settings)
				else: one.does.call())
			on = control
		_:
			control = _pick(one)
			on = control
	on.accessibility_name = says
	on.accessibility_description = help
	var line := _line(says, help, control, narrow)
	_lit_by(line, on)
	if not one.get("sample", false): return line
	var rows := Look.stack(u(6))
	rows.add_child(line)
	var sample := Look.subtitle(say("ui.set.subtitle_sample"), unit(), settings.of("subtitle_size"), settings.of(one.id))
	sample.name = "Sample"
	sample.size_flags_horizontal = SIZE_SHRINK_CENTER
	# Never wider than the rows, less the ramp around it.
	sample.custom_minimum_size.x = minf(u(260 if low() or narrow() else 420), safe(edge()).size.x - u(78 if tight() else 114))
	# On something bright and something dark, for that is what subtitles stand on.
	var behind := PanelContainer.new()
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color("c9d6dc"), Color("39464f")])
	var picture := GradientTexture2D.new()
	picture.gradient = ramp
	var box := StyleBoxTexture.new()
	box.texture = picture
	box.set_content_margin_all(u(14))
	behind.add_theme_stylebox_override("panel", box)
	behind.add_child(sample)
	behind.mouse_filter = MOUSE_FILTER_IGNORE
	rows.add_child(behind)
	rows.visible = settings.of("subtitles") != false
	return rows


# One of a few. Left and right go through them, and so does a press on either half.
func _pick(one: Dictionary) -> Button:
	var step := func(by: int) -> void:
		var at := 0
		for i in one.of.size(): if Settings._same(one.of[i], settings.of(one.id)): at = i
		_change(one.id, one.of[posmod(at + by, one.of.size())])
	# A press with a mouse or a finger says where, one with a key goes on to the next.
	var way := [1]
	var out := press(one.id, "", func() -> void:
		step.call(way[0])
		way[0] = 1, "Cap")
	var inside := MarginContainer.new()
	inside.mouse_filter = MOUSE_FILTER_IGNORE
	for side in ["left", "right"]: inside.add_theme_constant_override("margin_" + side, roundi(u(4 if tight() else 10)))
	out.add_child(inside)
	inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var across := Look.stack(u(2 if tight() else 8), true)
	inside.add_child(across)
	var arrow := u(14 if tight() else 18)
	var value := Look.label(_shown(one), "Strong")
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.size_flags_vertical = SIZE_SHRINK_CENTER
	across.add_child(Look.sign_of("back", arrow, Look.ink))
	across.add_child(value)
	across.add_child(Look.sign_of("next", arrow, Look.ink))
	out.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT: way[0] = -1 if event.position.x < out.size.x * 0.4 else 1
		for to in [["ui_left", -1], ["ui_right", 1]]:
			if not event.is_action_pressed(to[0], true): continue
			out.accept_event()
			# A stick that is held speaks again with every tremble.
			if not event is InputEventJoypadMotion or Input.is_action_just_pressed_by_event(to[0], event): step.call(to[1]))
	out.custom_minimum_size.x = u(120 if tight() else 190)
	grow(out, inside, value)
	return out


func _shown(one: Dictionary) -> String:
	var value = settings.of(one.id)
	if one.has("names"):
		for i in one.of.size(): if Settings._same(one.of[i], value): return say(one.names[i])
	if one.has("shown"): return say(one.shown.call(value))
	return say("ui.percent", {"n": roundi(value * 100.0)}) if value is float or value is int else str(value)


func _numbers(id: String) -> void:
	var slider := part(id)
	if slider is HSlider:
		slider.set_value_no_signal(settings.of(id))
		slider.get_parent().get_node("Number").text = _shown(settings.row(id))
	if settings.row(id).get("sample", false): refresh()


func _change(id: String, value) -> void:
	if not settings.row(id).get("risky", false):
		settings.put(id, value)
		return
	if not settings.try_out(id, value): return
	asking = Choice.over(self, {"ask": "ui.set.keep_ask", "note": "ui.set.keep_note", "seconds": TRIES, "strict": true, "otherwise": "no", "leave": "no", "first": "no",
		"options": [{"id": "no", "text": "ui.set.keep_no"}, {"id": "yes", "text": "ui.set.keep_yes"}]}, func(answer: String) -> void:
			settings.settle(answer == "yes")
			refresh())


func _ask_reset() -> void:
	asking = Choice.over(self, {"ask": "ui.set.reset_ask", "leave": "no", "first": "no", "options": [{"id": "no", "text": "ui.cancel"}, {"id": "yes", "text": "ui.set.reset_yes"}]},
		func(answer: String) -> void: if answer == "yes": settings.reset(page))


# --- keys and buttons

func _keys(into: Control, narrow: bool) -> void:
	var its = settings.keys
	for group in its.groups():
		var over := Look.label(say(group).to_upper(), "Kicker")
		over.custom_minimum_size.y = u(34)
		over.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		into.add_child(over)
		for row in its.rows:
			if row.group != group: continue
			# Below each other where the name stands above them, or the keys and the buttons of a gamepad would not fit beside each other.
			var caps := Look.stack(u(8 if narrow else 12), not narrow)
			var line := _line(say(row.says), "", caps, narrow)
			# Four keys to walk with want to stand beside each other.
			if not narrow: caps.size_flags_stretch_ratio = 1.9
			for side in ["key", "pad"]:
				var some := _caps(its, row, side, line)
				some.size_flags_stretch_ratio = 2.2 if side == "key" else 1.0
				caps.add_child(some)
			var back := press_icon("reset." + row.id, "undo", "", func() -> void: its.reset(row.id))
			back.accessibility_name = say("ui.keys.reset", {"what": say(row.says)})
			back.tooltip_text = back.accessibility_name
			back.size_flags_vertical = SIZE_SHRINK_CENTER
			_lit_by(line, back)
			# Its place stays, so that the caps of all rows stand below each other.
			if not its.is_changed(row.id):
				back.modulate.a = 0.0
				back.disabled = true
				back.focus_mode = FOCUS_NONE
				back.mouse_filter = MOUSE_FILTER_IGNORE
			caps.add_child(back)
			into.add_child(line)


func _caps(its, row: Dictionary, side: String, line: PanelContainer) -> Control:
	var out := HFlowContainer.new()
	out.mouse_filter = MOUSE_FILTER_IGNORE
	out.size_flags_horizontal = SIZE_EXPAND_FILL
	out.size_flags_vertical = SIZE_SHRINK_CENTER
	for gap in ["h_separation", "v_separation"]: out.add_theme_constant_override(gap, roundi(u(4)))
	var slots := []
	while its.cap(row.id, "%s:%d" % [side, slots.size()]): slots.append("%s:%d" % [side, slots.size()])
	# A stick is one thing with four ends. A single button in its place would leave somebody who cannot walk.
	var stick: bool = side == "pad" and its.cap(row.id, "pad") != "" and slots.is_empty()
	if slots.size() == 1: slots = [side]
	elif slots.is_empty(): slots = [side]
	for slot in slots:
		var says: String = its.cap(row.id, side if slot == side else slot)
		var fixed: bool = row.get("locked", false) or stick
		var button := press("%s.%s" % [row.id, slot], says if says else say("ui.keys.none"), func() -> void: if not fixed: _hear(row.id, slot), "Cap")
		button.accessibility_name = "%s, %s, %s" % [say(row.says), say("ui.keys.keyboard" if side == "key" else "ui.keys.pad"), button.text]
		button.tooltip_text = button.accessibility_name
		if fixed: button.add_theme_color_override("font_color", Look.legible(Look.quiet, Look.lift()))
		for state in ["normal", "hover", "pressed", "focus"]:
			var tight: StyleBox = theme.get_stylebox(state, "Cap").duplicate()
			tight.content_margin_left = u(9)
			tight.content_margin_right = u(9)
			button.add_theme_stylebox_override(state, tight)
		_lit_by(line, button)
		out.add_child(button)
	return out


func _hear(id: String, slot: String) -> void:
	if not settings.keys.listen(id, slot, {"cancel": [KEY_ESCAPE]}): return
	_hears = {"id": id, "slot": slot, "left": LISTENS, "says": ""}
	_notice = null
	_renew()


func _stop_hearing() -> void:
	if _hears.is_empty(): return
	_hears = {}
	settings.keys.cancel_listen()


func _listen_sheet() -> void:
	shade(Color(Look.shade, 0.72))
	var plate := Look.panel("Sheet")
	plate.size_flags_horizontal = SIZE_SHRINK_CENTER
	plate.size_flags_vertical = SIZE_SHRINK_CENTER
	plate.custom_minimum_size.x = minf(safe(16.0).size.x, u(560) * lerpf(1.0, Look.text_scale, 0.6))
	frame().add_child(plate)
	var rows := Look.stack(u(14))
	plate.add_child(rows)
	var pad: bool = _hears.slot.begins_with("pad")
	rows.add_child(Look.label(say("ui.keys.press_pad" if pad else "ui.keys.press", {"what": _called(_hears.id)}), "Heading"))
	if _hears.says:
		var told := Look.label(_hears.says)
		told.add_theme_color_override("font_color", Look.legible(Look.danger, Look.sheet()))
		rows.add_child(told)
	_wait = Look.label("", "Quiet")
	rows.add_child(_wait)
	_stop = press("stop", "ui.cancel", func() -> void: pass)
	_stop.size_flags_horizontal = SIZE_SHRINK_BEGIN
	rows.add_child(_stop)
	_at = "stop"
	_tick(0.0)


func _tick(dt: float) -> void:
	if _hears.is_empty(): return
	_hears.left -= dt
	if _hears.left <= 0.0: _heard_key({"state": "cancelled"})
	else: _wait.text = say("ui.keys.stop", {"cap": "Esc", "n": ceili(_hears.left)})


func _take(event: InputEvent) -> bool:
	if _hears.is_empty():
		var by := 0
		if event is InputEventJoypadButton and event.pressed: by = 1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else 0
		elif event is InputEventKey and event.pressed: by = 1 if event.keycode == KEY_PAGEDOWN else -1 if event.keycode == KEY_PAGEUP else 0
		if by == 0: return false
		var all: Array = settings.pages()
		show_page(all[posmod(all.find(page) + by, all.size())])
		return true
	# The left button of a mouse can be bound too, but not where it says that one has thought better of it.
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and _stop and _stop.get_global_rect().has_point(event.position):
		if event.is_pressed(): _heard_key({"state": "cancelled"})
		return true
	# A finger is no key. Its shadow comes as a mouse.
	if event is InputEventScreenTouch or event is InputEventScreenDrag or touch and event is InputEventMouse: return true
	_heard_key(settings.keys.capture(event))
	return true


func _heard_key(what: Dictionary) -> void:
	if what.state in ["waiting", "idle"]: return
	var id: String = _hears.id
	var slot: String = _hears.slot
	if what.state in ["wrong_slot", "reserved"]:
		_hears.says = say("ui.keys.reserved", {"cap": what.cap}) if what.state == "reserved" else say("ui.keys.wrong_pad" if slot.begins_with("pad") else "ui.keys.wrong_key")
		_hears.left = LISTENS
		refresh()
		return
	_stop_hearing()
	_at = "%s.%s" % [id, slot]
	_renew()
	if what.state != "clash": return
	var its = settings.keys
	var other: String = what.clashes[0].id if what.clashes else id
	var clash := func() -> String: return say("ui.keys.clash", {"cap": what.cap, "other": _called(other)})
	# One that is locked gives nothing away.
	if what.why != "clash" or its.rows.any(func(row): return row.id == other and row.get("locked", false)):
		_notice = clash
		refresh()
		return
	asking = Choice.over(self, {"ask": clash, "leave": "leave", "first": "leave",
		"options": [{"id": "leave", "text": "ui.keys.leave"}, {"id": "swap", "text": "ui.keys.swap"}, {"id": "take", "text": "ui.keys.take"}]}, func(answer: String) -> void:
			if answer == "leave" or its.rebind(id, slot, what.event, answer).ok: return
			_notice = func() -> String: return say("ui.keys.failed", {"other": _called(other)})
			refresh())


func _called(id: String) -> String:
	for row in settings.keys.rows: if row.id == id: return say(row.says)
	return id

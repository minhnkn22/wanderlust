extends "screen.gd"
## Where the player puts the buttons of touch.gd: drag one with a finger or the mouse, or choose it with the keys or a gamepad, press to pick it up, move it with the arrows and press again.
## Smaller and Larger change the one that was chosen last, Reset goes back to the first arrangement, and Done, Escape and the right button of a gamepad keep what is there now.
##
##   touch.arrange(func(layout): settings.put("touch_layout", layout))      # touch.gd opens it over the screen on top
##
## What it shows is what the buttons will be at this size of window, with a left hand if that is set: nothing outside what the notch leaves and nothing over another, as touch.gd settles it.

const Marks := preload("marks.gd")

var controls
var layout := {}
var _done := Callable()
var _chosen := ""
# Picked up by a key or a gamepad: the arrows move it until it is put down again.
var _held := false
# A finger or the mouse that holds a slot: which, from where, and where its middle was then.
var _drag := {}
var _rects := {}
var _by_hand := false


func hold(of, done := Callable()) -> void:
	controls = of
	layout = of.layout.duplicate(true)
	_done = done
	_chosen = ""
	_held = false
	first = "slot main"
	raise()


func _back() -> void:
	if _held:
		_held = false
		refresh()
	else: _finish()


func _finish() -> void:
	controls.layout = layout
	var done := _done
	_done = Callable()
	shut()
	if done.is_valid(): done.call(controls.layout)


func _build() -> void:
	shade(Color(Look.shade, 0.35))
	var board := Control.new()
	board.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(board)
	board.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_rects.clear()
	var taken := []
	for one in controls.slots(layout):
		var rect: Rect2 = one.rect
		_rects[one.slot] = rect
		taken.append(rect)
		var made := press("slot " + one.slot, one.word if one.word else "", _pick.bind(one.slot), "Cap", one.icon if not one.word else "")
		made.custom_minimum_size = Vector2.ZERO
		made.clip_text = true
		if not one.word:
			made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			made.accessibility_name = one.slot
		for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			var box: StyleBox = theme.get_stylebox(state, "Cap").duplicate()
			if box is StyleBoxFlat:
				box.set_corner_radius_all(roundi(minf(rect.size.x, rect.size.y) * 0.5))
				box.content_margin_left = u(6)
				box.content_margin_right = u(6)
				# Seen also on a dark ground, where a plate alone is lost.
				if state in ["normal", "hover", "pressed", "hover_pressed"]:
					box.border_color = Look.legible(Look.quiet, Look.lift(), 3.0)
					box.set_border_width_all(maxi(1, roundi(u(1.5))))
				if one.slot == _chosen and _held and state in ["normal", "focus", "hover"]:
					box.border_color = Look.legible(Look.accent, Look.lift(), 3.0)
					box.set_border_width_all(roundi(u(3)))
			made.add_theme_stylebox_override(state, box)
		made.gui_input.connect(_slot_input.bind(one.slot, made))
		board.add_child(made)
		made.position = rect.position
		made.size = rect.size
	# The tools stand where no button is, as near to the middle as that allows.
	var tools := PanelContainer.new()
	tools.add_theme_stylebox_override("panel", Look.padded(Look.sheet(), u(Look.corner), u(10), u(10), Look.edge, maxf(1.0, u(1))))
	tools.mouse_filter = MOUSE_FILTER_STOP
	var row := GridContainer.new()
	var button := maxf(u(48), least())
	var room := safe(16.0)
	row.columns = 4 if room.size.x >= button * 4.0 + u(120) + u(360) * Look.text_scale else 2
	row.add_theme_constant_override("h_separation", roundi(u(8)))
	row.add_theme_constant_override("v_separation", roundi(u(8)))
	tools.add_child(row)
	var cant_size := _chosen == "" or _chosen == "move"
	var size_now: float = layout.get(_chosen, {}).get("size", 1.0)
	for one in [["smaller", "ui.touch.smaller", func() -> void: _grow(-0.1), cant_size or size_now <= controls.sizes().x + 0.01],
			["larger", "ui.touch.larger", func() -> void: _grow(0.1), cant_size or size_now >= controls.sizes().y - 0.01],
			["reset", "ui.touch.reset", _reset, layout.is_empty()], ["done", "ui.touch.done", _finish, false]]:
		var made := press(one[0], one[1], one[2], "Primary" if one[0] == "done" else "")
		made.disabled = one[3]
		made.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(made)
	add_child(tools)
	tools.reset_size()
	var middle := Rect2(room.get_center() - tools.size * 0.5, tools.size)
	tools.position = Marks.beside(middle, taken.map(func(r: Rect2) -> Rect2: return r.grow(u(8))), room)
	appear(tools)


func _pick(slot: String) -> void:
	_chosen = slot
	# A key or a gamepad picks it up. A finger or the mouse has just put it down.
	_held = not _by_hand and not _held
	refresh()


func _grow(by: float) -> void:
	if _chosen == "" or _chosen == "move" or not _rects.has(_chosen): return
	var now: Dictionary = layout.get(_chosen, controls.share(_rects[_chosen].get_center()))
	var size := clampf(float(now.get("size", 1.0)) + by, controls.sizes().x, controls.sizes().y)
	layout[_chosen] = controls.share(_rects[_chosen].get_center(), size)
	refresh()


func _reset() -> void:
	layout = {}
	_held = false
	refresh()


func _put(slot: String, at: Vector2) -> void:
	var size: float = layout.get(slot, {}).get("size", 1.0)
	layout[slot] = controls.share(at, size)


func _slot_input(event: InputEvent, slot: String, made: Control) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_by_hand = true
		if event.pressed:
			_drag = {"slot": slot, "from": event.global_position, "middle": _rects[slot].get_center(), "moved": false}
			_chosen = slot
		elif _drag.get("slot") == slot:
			if _drag.moved: _put(slot, made.get_global_rect().get_center())
			_drag = {}
			refresh()
	elif event is InputEventMouseMotion and _drag.get("slot") == slot and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var by: Vector2 = event.global_position - _drag.from
		if not _drag.moved and by.length() < u(6): return
		_drag.moved = true
		var room := safe(0.0)
		var middle: Vector2 = (_drag.middle + by).clamp(room.position + made.size * 0.5, room.end - made.size * 0.5)
		made.position = middle - made.size * 0.5
		made.accept_event()


func _take(event: InputEvent) -> bool:
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		_by_hand = true
		if event is InputEventMouseButton and event.pressed and _chosen and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_grow(0.1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.1)
			return true
		return false
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion: _by_hand = false
	if event is InputEventKey and event.pressed:
		match Keys.code(event):
			KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
				_grow(0.1)
				return true
			KEY_MINUS, KEY_KP_SUBTRACT:
				_grow(-0.1)
				return true
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_grow(0.1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -0.1)
		return true
	if not _held or not _rects.has(_chosen): return false
	var step := Vector2.ZERO
	for way in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
		if event.is_action_pressed(way[0], true): step = way[1]
	if step == Vector2.ZERO: return false
	_put(_chosen, _rects[_chosen].get_center() + step * u(12))
	refresh()
	return true

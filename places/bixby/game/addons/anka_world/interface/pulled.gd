extends ScrollContainer
## The window of `Screen.roll()`: a list that a finger pulls. Godot pulls one only where the system reports a touch screen, and a slider in it takes every finger that lands on it, so that
## whoever wanted to see what stands further down in the settings has changed them. Here the finger decides with its first few points: up and down moves the list, across moves the slider under
## it, and a tap is a tap. Mouse, wheel, keys and a gamepad do what they always did.

const Self := preload("screen.gd")
## Points that a finger moves before it means to pull.
const SLOP := 9.0
## What is left of its speed a second after the finger has gone.
const GLIDES := 0.06

var _finger := -1
var _from := Vector2.ZERO
var _at := Vector2.ZERO
var _means := ""
var _slider: Slider
var _was := 0.0
var _speed := 0.0
var _exact := 0.0


# The mouse that Godot makes out of a finger must not pull a second time.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION: accept_event()


func _input(event: InputEvent) -> void:
	if Self.any_open() and not Self.top().is_ancestor_of(self):
		_finger = -1
		return
	# That mouse comes before the finger, and a slider jumps to where it is pressed.
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		if event.pressed and is_visible_in_tree() and _slider_at(make_input_local(event).position): get_viewport().set_input_as_handled()
		return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag) or not is_visible_in_tree(): return
	var at: Vector2 = make_input_local(event).position
	if event is InputEventScreenTouch and event.pressed:
		if _finger >= 0 and event.index != _finger or not Rect2(Vector2.ZERO, size).has_point(at): return
		_finger = event.index
		_from = at
		_at = at
		_means = ""
		_speed = 0.0
		_exact = scroll_vertical
		_slider = _slider_at(at)
		if _slider: _was = _slider.value
	elif event.index != _finger: return
	elif event is InputEventScreenDrag:
		if _means == "":
			var by := at - _from
			if by.length() < SLOP * Self.point(self, get_viewport_rect().size): return
			_means = "slide" if _slider and absf(by.x) > absf(by.y) else "pull"
			# A button under the finger is not pressed any more.
			if _means == "pull": propagate_notification(NOTIFICATION_SCROLL_BEGIN)
		if _means == "slide": _slider.value = _was + (at.x - _from.x) / maxf(1.0, _slider.size.x) * (_slider.max_value - _slider.min_value)
		else:
			_speed = lerpf(_speed, (_at.y - at.y) / maxf(get_process_delta_time(), 0.004), 0.4)
			_pull(_at.y - at.y)
		_at = at
	else:
		if _means == "" and _slider and not event.canceled:
			_slider.value = _slider.min_value + clampf((at.x - _slider.global_position.x + global_position.x) / maxf(1.0, _slider.size.x), 0.0, 1.0) * (_slider.max_value - _slider.min_value)
		if _means == "pull": propagate_notification(NOTIFICATION_SCROLL_END)
		else: _speed = 0.0
		_finger = -1
		_slider = null


func _process(dt: float) -> void:
	if _finger >= 0 or absf(_speed) < 8.0: return
	# Whoever scrolls it in another way meanwhile has the last word.
	if roundi(_exact) != scroll_vertical:
		_speed = 0.0
		return
	_pull(_speed * dt)
	_speed *= pow(GLIDES, dt)


func _pull(by: float) -> void:
	_exact = clampf(_exact + by, 0.0, maxf(0.0, get_v_scroll_bar().max_value - get_v_scroll_bar().page))
	scroll_vertical = roundi(_exact)


func _slider_at(at: Vector2) -> Slider:
	if not Rect2(Vector2.ZERO, size).has_point(at): return null
	for one: Slider in find_children("*", "Slider", true, false): if one.is_visible_in_tree() and one.editable and one.get_global_rect().has_point(at + global_position): return one
	return null

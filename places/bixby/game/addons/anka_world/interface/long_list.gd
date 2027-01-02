extends Control
## Any number of rows in a window of `roll` in screen.gd, of which only those near what is seen exist.
##
##   var list := LongList.new()
##   list.fill(300, func(i): return entry("row.%d" % i, names[i], "", false, pick.bind(i), "Row"), u(48))
##   var window := roll(list)
##   list.reach(120)                     # makes this row too, so that it can have the focus. The window then follows the focus
##
## Rows are as high as their words need. One that was never seen counts as `guess`, and what is above the window may turn out higher without moving what one reads.

## Between two rows, and what the bar of the window takes at the right, in pixels.
var gap := 0.0
var beside := 0.0
var many := 0
var _make: Callable
var _guess := 48.0
var _tall := PackedFloat32Array()
var _rows := {}
# Somebody has a finger or a button down on this one, and it must not go away under it.
var _hand: Control
var _busy := false
var _wide := -1.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_PASS


## `like` is what `heights` of a list before this one said, so that the same place in both is the same row.
func fill(count: int, make: Callable, guess: float, like := PackedFloat32Array()) -> void:
	for i in _rows.keys(): _drop(i)
	many = count
	_make = make
	_guess = guess
	_tall.resize(count)
	_tall.fill(guess)
	if like.size() == count: _tall = like.duplicate()
	_long()
	lay()


func heights() -> PackedFloat32Array: return _tall


## How many rows exist now.
func made() -> int: return _rows.size()


## The row with this number, or null if it does not exist now.
func row(i: int) -> Control: return _rows.get(i)


## Its number, or -1 for what is no row of this list.
func number(of: Node) -> int:
	while of and of.get_parent() != self: of = of.get_parent()
	return -1 if of == null else int(of.get_meta("number", -1))


## Makes this row wherever it is, and gives it back.
func reach(i: int) -> Control:
	if i < 0 or i >= many: return null
	if not _rows.has(i): _add(i, _above(i))
	return _rows[i]


## Of the rows that take the focus and are wholly in the window the one nearest to number `i`, or null.
func nearest(i: int) -> Control:
	var best: Control = null
	for at in _rows:
		if _rows[at].focus_mode == FOCUS_NONE or not in_sight(_rows[at]): continue
		if best == null or absi(at - i) < absi(number(best) - i): best = _rows[at]
	return best


## Whether the window shows all of it, or nothing else for one that is higher than the window.
func in_sight(what: Control) -> bool:
	var window := get_parent() as ScrollContainer
	var top: float = what.position.y - window.scroll_vertical
	return top <= 1.0 and top + what.size.y >= window.size.y - 1.0 or top >= -1.0 and top + what.size.y <= window.size.y + 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED and get_parent() is ScrollContainer:
		var window: ScrollContainer = get_parent()
		window.get_v_scroll_bar().value_changed.connect(func(_to) -> void: lay())
		window.resized.connect(lay)
	elif what == NOTIFICATION_RESIZED: lay()


func _above(i: int) -> float:
	var y := 0.0
	for k in i: y += _tall[k] + gap
	return y


func _long() -> void: custom_minimum_size.y = maxf(0.0, _above(many) - gap)


## Makes what has come near, lets go of what is far, and puts each where it belongs.
func lay() -> void:
	var window := get_parent() as ScrollContainer
	if _busy or window == null or size.x < 1.0 or window.size.y < 1.0 or not _make.is_valid(): return
	_busy = true
	if _wide != size.x:
		_wide = size.x
		for i in _rows: _tall[i] = _settle(_rows[i])
	# A row that turns out lower than it was taken for makes room for another one.
	for again in 4:
		var from := float(window.scroll_vertical)
		var spare := maxf(window.size.y * 0.5, _guess * 2.0)
		var y := 0.0
		var moved := 0.0
		var changed := false
		for i in many:
			var near := y + _tall[i] >= from - spare and y <= from + window.size.y + spare
			if near and not _rows.has(i):
				var was := _tall[i]
				_add(i, y)
				changed = changed or _tall[i] != was
				if y + was < from: moved += _tall[i] - was
			elif not near and _rows.has(i) and _rows[i] != _hand and not _rows[i].has_focus(): _drop(i)
			if _rows.has(i):
				_rows[i].position.y = y
				_rows[i].size = Vector2(size.x - beside, _tall[i])
			y += _tall[i] + gap
		_long()
		if moved:
			# The bar learns of the new length only with the next sorting, and would hold back what goes beyond the old one.
			window.get_v_scroll_bar().max_value = maxf(window.get_v_scroll_bar().max_value, custom_minimum_size.y)
			window.scroll_vertical = roundi(from + moved)
		if not changed: break
	_busy = false


func _add(i: int, y: float) -> void:
	var one: Control = _make.call(i)
	one.set_meta("number", i)
	_rows[i] = one
	add_child(one)
	# In their order, for whoever reads them one after the other.
	for k in get_child_count():
		if int(get_child(k).get_meta("number", -1)) > i:
			move_child(one, k)
			break
	one.position = Vector2(0, y)
	_tall[i] = _settle(one)
	one.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT: _hand = one if event.pressed else null)


func _drop(i: int) -> void:
	var one: Control = _rows[i]
	_rows.erase(i)
	if one == _hand: _hand = null
	remove_child(one)
	one.queue_free()


# Words know how high they are only once they know how wide. Containers tell them so later in the same picture, which is too late to say where the next row begins, so here they are told at once.
func _settle(one: Control) -> float:
	one.size.x = maxf(1.0, size.x - beside)
	_told(one)
	var high := 0.0
	if one is BaseButton:
		for child in one.get_children(): if child is Control: high = maxf(high, child.get_combined_minimum_size().y)
		one.custom_minimum_size.y = maxf(_guess, high)
	return maxf(one.custom_minimum_size.y, one.get_combined_minimum_size().y)


static func _told(what: Node) -> void:
	if what is Container: what.notification(Container.NOTIFICATION_SORT_CHILDREN)
	elif what is Label: what.update_minimum_size()
	for child in what.get_children(): _told(child)

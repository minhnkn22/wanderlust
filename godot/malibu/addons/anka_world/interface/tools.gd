extends Control
## A row of round buttons, each with its key.
##   tools.show_tools([{"id": "auto", "icon": "wheel", "label": "Drive for me", "on": false}, {"id": "pause", "icon": "pause"}])
##   tools.pressed.connect(func(id): ...)
signal pressed(id: String)
const Look := preload("look.gd")
const TALL := 44.0

var text := ""
var _items := []
var _places := []
var _over := -1


func show_tools(items: Array) -> void:
	if items == _items: return
	_items = items.duplicate(true)
	_places = []
	var x := 0.0
	for item in items:
		var wide := TALL
		if item.has("label"): wide = 48.0 + Look.wide(item.label, Look.inter(650), 14) + 17.0
		if item.has("key"): wide += Look.wide(item.key, Look.inter(600), 10) + 20.0
		_places.append(Rect2(x, 0, wide, TALL))
		x += wide + 11.0
	size = Vector2(maxf(0.0, x - 11.0), TALL)
	text = "   ".join(PackedStringArray(items.map(func(item): return item.get("label", item.id))))
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		var on := -1
		for i in _places.size(): if _places[i].has_point(event.position): on = i
		if on != _over:
			_over = on
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if on >= 0 else CURSOR_ARROW
			queue_redraw()
		if on >= 0 and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			pressed.emit(_items[on].id)


# Between the buttons the world gets the mouse.
func _has_point(point: Vector2) -> bool:
	return _places.any(func(place): return place.has_point(point))


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _over >= 0:
		_over = -1
		queue_redraw()


func _draw() -> void:
	for i in _items.size():
		var item: Dictionary = _items[i]
		var place: Rect2 = _places[i]
		var on: bool = item.get("on", false)
		var ground: Color = Look.accent if on else Look.glass
		if i == _over: ground = ground.lightened(0.12)
		if item.has("label"): draw_style_box(Look.box(ground, TALL / 2.0, Look.edge), place)
		else:
			# A box as round as it is wide has a seam down its middle.
			draw_circle(place.get_center(), TALL / 2.0, ground, true, -1.0, true)
			draw_circle(place.get_center(), TALL / 2.0 - 0.5, Look.edge, false, 1.0, true)
		var colour := Color("171b24") if on else Look.ink
		var x := place.position.x + (17.0 if item.has("label") else (TALL - 20.0) / 2.0)
		draw_texture_rect(Look.icon(item.icon, 20), Rect2(x, (TALL - 20.0) / 2.0, 20, 20), false, colour)
		if not item.has("label"): continue
		Look.words(self, Vector2(x + 28.0, 0), TALL / 2.0, item.label, Look.inter(650), 14, colour)
		if item.has("key"):
			var wide := Look.wide(item.key, Look.inter(600), 10)
			var cap := Rect2(place.end.x - wide - 26.0, 11, wide + 13.0, 21)
			draw_style_box(Look.box(Color(0, 0, 0, 0.12) if on else Color(1, 1, 1, 0.08), 5, Color(colour, 0.3)), cap)
			Look.words(self, Vector2(cap.position.x + 6.5, 0), TALL / 2.0, item.key, Look.inter(600), 10, colour)

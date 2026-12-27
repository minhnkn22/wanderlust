extends Control
## A small map that turns with the traveller, who stays where the arrow is: the way ahead in one colour, the way behind in another, water, houses, streets and places.
##
##   chart.show_ground({"route": line, "water": [polygon, ...], "sand": [line, ...], "blocks": [polygon, ...], "roads": [[6.0, line], ...]})
##   chart.pins = [{"at": Vector2(x, z), "letter": "C", "colour": Color("5b3a29")}]
##   chart.show_place(Vector2(x, z), yaw, along, "Malibu", "78 %", "Pacific Coast Hwy")
##
## Points are metres east and south, as x and z in the world, and `yaw` is about the vertical as in Godot, 0 to the north. `along` is where on the route the
## traveller is, as an index into it with a fraction. The ground becomes one mesh for each colour, drawn once and then only turned, so a town of ten thousand houses costs as much as ten.
signal zoomed(scale: float)
const Look := preload("look.gd")
const HEAD := 38.0
const FOOT := 38.0

var day := true
## Points on the screen for a metre.
var zoom := 0.42
var nearest := 1.6
var farthest := 0.05
var pins := []
var text := ""
var _window := Control.new()
var _ground := Node2D.new()
var _way := Node2D.new()
var _over := Control.new()
var _data := {}
var _meshes := []
var _line := PackedVector2Array()
var _at := Vector2.ZERO
var _yaw := 0.0
var _along := 0.0
var _split := -1.0
var _words := []


func _init() -> void:
	size = Vector2(246, 410)
	_window.clip_contents = true
	for part in [_window, _over]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(part)
	_window.add_child(_ground)
	_window.add_child(_way)
	_ground.draw.connect(_draw_ground)
	_way.draw.connect(_draw_way)
	_over.draw.connect(_draw_over)


func show_ground(data: Dictionary) -> void:
	_data = data
	_line = PackedVector2Array(data.get("route", []))
	_meshes = []
	for kind in ["water", "green", "blocks"]:
		if data.get(kind): _meshes.append([kind, _joined(data[kind])])
	_split = -1.0
	_ground.queue_redraw()
	_way.queue_redraw()


## The streets of a town as `roads`, off the network its traffic drives on (streets/network.gd): `chart.show_ground({"roads": Chart.lanes(ride.traffic.net)})`.
static func lanes(net) -> Array:
	return net.at.map(func(line): return [3.6, PackedVector2Array(Array(line).map(func(p): return Vector2(p.x, p.z)))])


static func _joined(polygons: Array) -> ArrayMesh:
	var points := PackedVector2Array()
	var order := PackedInt32Array()
	for polygon in polygons:
		var ring := PackedVector2Array(polygon)
		var from := points.size()
		points.append_array(ring)
		for i in Geometry2D.triangulate_polygon(ring): order.append(from + i)
	if not order: return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh


func colours() -> Dictionary:
	return {"land": Color("e8ecea"), "water": Color("86d8f7"), "sand": Color("ffefd2"), "green": Color("cedecc"), "blocks": Color("d3d9d9"), "roads": Color("ffffff"), "rim": Color("b3c2cd"), "way": Color("ffffff"),
		"paper": Color("f9fbfc"), "ink": Color("18242f")} if day else {"land": Color("1b2c39"), "water": Color("0e4159"), "sand": Color("6f6a55"), "green": Color("213b37"), "blocks": Color("2c4152"), "roads": Color("4b6175"),
		"rim": Color("0f1c27"), "way": Color("dfe9ef"), "paper": Color("142330"), "ink": Color("eef3f6")}


func show_place(at: Vector2, yaw: float, along: float, title: String, state := "", below := "") -> void:
	_at = at
	_yaw = yaw
	_along = clampf(along, 0.0, maxf(0.0, _line.size() - 1.0))
	if absf(_along - _split) > 0.25: _way.queue_redraw()
	var words := [title, state, below, day]
	if words != _words:
		if _words and _words[3] != day:
			_ground.queue_redraw()
			_way.queue_redraw()
		_words = words
		text = "%s   %s\n%s" % [title, state, below]
		queue_redraw()
	_turn()
	_over.queue_redraw()


func _turn() -> void:
	_window.position = Vector2(0, HEAD)
	_window.size = size - Vector2(0, HEAD + FOOT)
	_over.position = _window.position
	_over.size = _window.size
	var view := Transform2D(_yaw, Vector2.ONE * zoom, 0.0, _middle())
	view.origin -= view.basis_xform(_at)
	_ground.transform = view
	_way.transform = view


# The traveller is below the middle, since what comes matters more than what was.
func _middle() -> Vector2:
	return Vector2(_window.size.x * 0.5, _window.size.y * 0.68)


func zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, farthest, nearest)
	_ground.queue_redraw()
	_way.queue_redraw()
	_turn()
	zoomed.emit(zoom)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed): return
	if event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_by(1.2)
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_by(1.0 / 1.2)
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if _button(0).has_point(event.position): zoom_by(1.5)
		elif _button(1).has_point(event.position): zoom_by(1.0 / 1.5)
	accept_event()


func _button(i: int) -> Rect2:
	return Rect2(size.x - 40.0, size.y - FOOT - 74.0 + 32.0 * i, 30, 32)


func _draw() -> void:
	var c := colours()
	draw_style_box(Look.box(Color(0.03, 0.09, 0.15, 0.24), 25), Rect2(Vector2(-1, 2), size + Vector2(2, 2)))
	draw_style_box(Look.box(c.paper, 23), Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(0, HEAD, size.x, size.y - HEAD - FOOT), c.land)
	if not _words: return
	Look.words(self, Vector2(14, 0), HEAD / 2.0, _words[0], Look.inter(680), 12, c.ink, size.x * 0.62)
	var state := Color("129457") if day else Look.fresh
	Look.words(self, Vector2(size.x - 14.0 - Look.wide(_words[1], Look.inter(680), 11), 0), HEAD / 2.0, _words[1], Look.inter(680), 11, state)
	Look.words(self, Vector2(14, 0), size.y - FOOT / 2.0, _words[2], Look.inter(560), 11, Color(c.ink, 0.72), size.x - 28.0)


func _draw_ground() -> void:
	var c := colours()
	for made in _meshes: if made[1]: _ground.draw_mesh(made[1], null, Transform2D.IDENTITY, c[made[0]])
	for line in _data.get("sand", []): _ground.draw_polyline(PackedVector2Array(line), c.sand, 6.0 / zoom)
	for road in _data.get("roads", []): if road[1].size() > 1: _ground.draw_polyline(PackedVector2Array(road[1]), c.roads, maxf(road[0], 1.6 / zoom), true)
	if _line.size() > 1:
		_ground.draw_polyline(_line, c.rim, 15.0 / zoom, true)
		_ground.draw_polyline(_line, c.way, 12.5 / zoom, true)


func _draw_way() -> void:
	if _line.size() < 2: return
	_split = _along
	var i := mini(int(_along), _line.size() - 2)
	var here := _line[i].lerp(_line[i + 1], _along - i)
	var behind := _line.slice(0, i + 1)
	behind.append(here)
	var ahead := PackedVector2Array([here])
	ahead.append_array(_line.slice(i + 1))
	# Which end lies ahead is the game's to say: `way` is 1 toward the end of the route, -1 back to its beginning, 0 without a goal.
	var goal: int = _data.get("way", 1)
	for part in [[behind, -1], [ahead, 1]]:
		if part[0].size() > 1: _way.draw_polyline(part[0], Look.route if part[1] == goal else Look.driven, (9.0 if part[1] == goal else 6.0) / zoom, true)


## 1 when the goal lies toward the end of the route, -1 when it lies toward its beginning.
func head_for(way: int) -> void:
	if _data.get("way", 1) == way: return
	_data.way = way
	_way.queue_redraw()


func _draw_over() -> void:
	var c := colours()
	var inside := Rect2(Vector2.ZERO, _over.size).grow(-13.0)
	for pin in pins:
		var at: Vector2 = _ground.transform * pin.at
		if not inside.has_point(at): continue
		_over.draw_circle(at, 12.0, Color.WHITE, true, -1.0, true)
		_over.draw_circle(at, 10.0, pin.get("colour", Color("31566b")), true, -1.0, true)
		Look.words(_over, Vector2(at.x - Look.wide(pin.letter, Look.inter(760), 11) / 2.0, 0), at.y, pin.letter, Look.inter(760), 11, Color.WHITE)
	var me := _middle()
	_over.draw_circle(me, 28.0, Color(Look.route, 0.17), true, -1.0, true)
	var arrow := PackedVector2Array([me + Vector2(0, -17), me + Vector2(13, 13), me + Vector2(0, 7), me + Vector2(-13, 13)])
	_over.draw_colored_polygon(arrow, Look.route)
	arrow.append(arrow[0])
	_over.draw_polyline(arrow, Color.WHITE, 2.6, true)
	var both := _button(0).merge(_button(1))
	both.position.y -= HEAD
	_over.draw_style_box(Look.box(c.paper, 13), both)
	for i in 2: _over.draw_texture_rect(Look.icon(["more", "less"][i], 14, 2.4), Rect2(both.position + Vector2(8, 9 + 32 * i), Vector2(14, 14)), false, c.ink)

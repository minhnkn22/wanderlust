extends Control
## A small map that turns with the traveller, who stays where the arrow is: the way ahead in one colour, the way behind in another, water, houses, streets and places.
##
##   chart.show_ground({"route": line, "water": [polygon, ...], "sand": [line, ...], "blocks": [polygon, ...], "roads": [[6.0, line], ...]})
##   chart.pins = [{"at": Vector2(x, z), "letter": "C", "colour": Color("5b3a29")}]
##   chart.show_place(Vector2(x, z), yaw, along, "Malibu", "78 %", "Pacific Coast Hwy", "9:41 AM")
##   chart.show_route(line)          # another way over the same ground
##
## Points are metres east and south, as x and z in the world, and `yaw` is about the vertical as in Godot, 0 to the north. `along` is where on the route the
## traveller is, as an index into it with a fraction. The ground becomes one mesh for each colour, drawn once and then only turned, so a town of ten thousand houses costs as much as ten.
## Streets are one mesh too. While one travels nothing is drawn anew, but for the line of the way, each time that the traveller has come half an arrow further.
signal zoomed(scale: float)
const Look := preload("look.gd")
const HEAD := 38.0
const FOOT := 38.0

var day := true
## Points on the screen for a metre.
var zoom := 0.42
var nearest := 1.6
var farthest := 0.05
## For a large map in a book, as in journal.gd. `bare` leaves out the plate, the words and the two buttons, and the traveller stands in the middle. `north` is always up, and the arrow turns instead.
## `aside` is how many metres from the traveller one looks, and `larger` by how much pins and the arrow grow.
var bare := false
var north := false
var aside := Vector2.ZERO: set = _look_aside
var larger := 1.0
var pins := []: set = _set_pins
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
var _split := Vector2.INF
var _reach := 0.0
var _view := Transform2D.IDENTITY
var _extent := Rect2()
var _marks: Array[Control] = []
var _strokes := []
var _route_strokes := []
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
	_extent = Rect2()
	_line = PackedVector2Array(data.get("route", []))
	_meshes = []
	for kind in ["water", "green", "blocks"]:
		if data.get(kind): _meshes.append([kind, _joined(data[kind])])
	_anew()


## Another way over the same ground, as to a place that was just chosen. The streets and houses are not made anew.
func show_route(line: PackedVector2Array) -> void:
	if line == _line: return
	_line = line
	_along = 0.0
	_route_strokes = []
	_split = Vector2.INF
	_ground.queue_redraw()
	_way.queue_redraw()


## All the ground that is known, in metres, for whoever lets somebody look around in it.
func extent() -> Rect2:
	if _extent.has_area(): return _extent
	var least := Vector2.INF
	var most := -Vector2.INF
	for line in [_line] + _data.get("water", []) + _data.get("green", []) + _data.get("blocks", []) + _data.get("sand", []) + _data.get("roads", []).map(func(road): return road[1]):
		for p: Vector2 in line:
			least = least.min(p)
			most = most.max(p)
	_extent = Rect2(least, most - least) if least.is_finite() else Rect2(_at, Vector2.ZERO)
	return _extent


func _look_aside(to: Vector2) -> void:
	if to == aside: return
	aside = to
	_way.queue_redraw()
	_turn()


# What depends on the scale or on the hour of the day.
func _anew() -> void:
	_strokes = []
	_route_strokes = []
	for part in [_ground, _way, _over] + _marks: part.queue_redraw()


## The streets of a town as `roads`, off the network its traffic drives on (streets/network.gd): `chart.show_ground({"roads": Chart.lanes(ride.traffic.net)})`.
## Prunes 2D collinear points introduced only by 3D elevation slopes (< 0.05 m chord error, sub-pixel on the minimap).
static func lanes(net) -> Array:
	var out := []
	out.resize(net.at.size())
	var k := 0
	for line3: PackedVector3Array in net.at:
		var n := line3.size()
		var line := PackedVector2Array()
		if n > 0:
			var first := Vector2(line3[0].x, line3[0].z)
			line.append(first)
			var last := first
			for i in range(1, n - 1):
				var cur := Vector2(line3[i].x, line3[i].z)
				if last.distance_squared_to(cur) <= 0.0001: continue
				var nxt := Vector2(line3[i + 1].x, line3[i + 1].z)
				var seg := nxt - last
				var seg_len := seg.length()
				if seg_len < 1e-6: continue
				if absf((cur.x - last.x) * seg.y - (cur.y - last.y) * seg.x) / seg_len > 0.05:
					line.append(cur)
					last = cur
			if n > 1:
				var end_pt := Vector2(line3[n - 1].x, line3[n - 1].z)
				if last.distance_squared_to(end_pt) > 0.0001: line.append(end_pt)
		out[k] = [3.6, line]
		k += 1
	return out


## Water polygons from a Heights grid, in the same metres as the ground. Sample every
## stride cells. Interpolate the waterline on each row, keeping the first and last
## samples. Only join matching channels, so a bend or an island cannot flood a bank.
static func water(grid, level: float, stride := 1) -> Array:
	var out := []
	if not is_finite(level) or stride < 1 or grid == null: return out
	var width: int = grid.columns
	var depth: int = grid.rows
	var cell: float = grid.cell
	var heights: PackedFloat32Array = grid.y
	if width < 2 or depth < 2 or cell <= 0. or heights.size() != width * depth: return out
	var previous := PackedVector2Array()
	var last: float = grid.z
	var row := 0
	while true:
		var z: float = grid.z + row * cell
		var wet := PackedVector2Array()
		var start: float = grid.x
		var i := row * width
		var col := 0
		while col < width - 1:
			var right := mini(width - 1, col + stride)
			var a := heights[i + col]
			var b := heights[i + right]
			if (a < level) != (b < level):
				var edge: float = grid.x + cell * (col + (right - col) * (level - a) / (b - a))
				if a < level:
					if start < edge: wet.append(Vector2(start, edge))
				else: start = edge
			col = right
		if heights[i + col] < level: wet.append(Vector2(start, grid.x + cell * col))
		if row > 0:
			var match_rows := previous.size() == wet.size()
			if match_rows:
				for k in wet.size():
					if wet[k].x >= previous[k].y or previous[k].x >= wet[k].y:
						match_rows = false
						break
			if match_rows:
				_bands(out, previous, wet, last, z)
			else:
				var middle := (z + last) * 0.5
				_bands(out, previous, previous, last, middle)
				_bands(out, wet, wet, middle, z)
		if row == depth - 1: break
		row = mini(depth - 1, row + stride)
		last = z
		previous = wet
	return out


static func _bands(result: Array, a: PackedVector2Array, b: PackedVector2Array, near: float, far: float) -> void:
	for i in a.size():
		result.append(PackedVector2Array([Vector2(a[i].x, near), Vector2(a[i].y, near), Vector2(b[i].y, far), Vector2(b[i].x, far)]))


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


## Lines, each with its width in metres, as one mesh. Their edges fade over `soft` metres, a point on the screen.
static func _stroked(lines: Array, soft: float) -> ArrayMesh:
	var points := PackedVector2Array()
	var shades := PackedColorArray()
	var order := PackedInt32Array()
	for row in lines:
		var line := PackedVector2Array()
		for p in row[1]: if line.is_empty() or line[-1].distance_squared_to(p) > 0.0001: line.append(p)
		if line.size() < 2: continue
		for i in line.size():
			var come := (line[i] - line[i - 1]).normalized() if i else (line[1] - line[0]).normalized()
			var go := (line[i + 1] - line[i]).normalized() if i < line.size() - 1 else come
			var across := (come + go).normalized().orthogonal() if (come + go).length_squared() > 0.01 else come.orthogonal()
			# A sharp corner keeps its width up to twice, and is cut beyond that.
			across /= maxf(0.5, absf(across.dot(come.orthogonal())))
			var from := points.size()
			for off in [-row[0] * 0.5 - soft, -row[0] * 0.5, row[0] * 0.5, row[0] * 0.5 + soft]: points.append(line[i] + across * off)
			shades.append_array([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
			if i: for k in 3: order.append_array([from + k - 4, from + k - 3, from + k, from + k, from + k - 3, from + k + 1])
	if not order: return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = shades
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh


func colours() -> Dictionary:
	return {"land": Color("e8ecea"), "water": Color("86d8f7"), "sand": Color("ffefd2"), "green": Color("cedecc"), "blocks": Color("d3d9d9"), "roads": Color("ffffff"), "rim": Color("b3c2cd"), "way": Color("ffffff"),
		"paper": Color("f9fbfc"), "ink": Color("18242f")} if day else {"land": Color("1b2c39"), "water": Color("0e4159"), "sand": Color("6f6a55"), "green": Color("213b37"), "blocks": Color("2c4152"), "roads": Color("4b6175"),
		"rim": Color("0f1c27"), "way": Color("dfe9ef"), "paper": Color("142330"), "ink": Color("eef3f6")}


func show_place(at: Vector2, yaw: float, along: float, title: String, state := "", below := "", clock := "") -> void:
	_at = at
	_yaw = yaw
	_along = clampf(along, 0.0, maxf(0.0, _line.size() - 1.0))
	# The arrow hides where the colours change, so that place may stay behind it by half its length. And only what the window shows is drawn, with some to spare.
	if _split.distance_to(at) * zoom > 8.0 or _reach != _far(): _way.queue_redraw()
	var words := [title, state, below, day, clock]
	if words != _words:
		if _words and _words[3] != day: _anew()
		_words = words
		text = ("%s   %s\n%s   %s" % [title, state, below, clock]).strip_edges()
		queue_redraw()
	_turn()


func _far() -> float: return (size.x + size.y) / zoom + aside.length()


func _turn() -> void:
	_window.position = Vector2(0, 0.0 if bare else HEAD)
	_window.size = size - Vector2(0, 0.0 if bare else HEAD + FOOT)
	_over.position = _window.position
	_over.size = _window.size
	var view := Transform2D(0.0 if north else _yaw, Vector2.ONE * zoom, 0.0, _middle())
	view.origin -= view.basis_xform(_at + aside)
	if bare and view != _view: _over.queue_redraw()
	_view = view
	_ground.transform = view
	_way.transform = view
	var inside := Rect2(Vector2.ZERO, _over.size).grow(-13.0)
	for i in _marks.size():
		_marks[i].position = view * pins[i].at
		_marks[i].scale = Vector2.ONE * larger
		_marks[i].visible = inside.has_point(_marks[i].position)


# A pin that only moves is not drawn anew.
func _set_pins(next: Array) -> void:
	var before := pins
	pins = next
	while _marks.size() > next.size(): _marks.pop_back().free()
	while _marks.size() < next.size():
		var mark := Control.new()
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		mark.draw.connect(_draw_pin.bind(mark))
		_window.add_child(mark)
		_marks.append(mark)
	for i in next.size():
		if i >= before.size() or before[i].letter != next[i].letter or before[i].get("colour") != next[i].get("colour"): _marks[i].queue_redraw()


# The traveller is below the middle, since what comes matters more than what was.
func _middle() -> Vector2:
	if bare: return _window.size * 0.5
	return Vector2(_window.size.x * 0.5, _window.size.y * 0.68)


## The pin under a point of this map, or -1.
func pin_at(point: Vector2) -> int:
	var best := -1
	for i in _marks.size():
		var far := _marks[i].position.distance_to(point - _window.position)
		if _marks[i].visible and far < 24.0 * larger and (best < 0 or far < _marks[best].position.distance_to(point - _window.position)): best = i
	return best


func zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, farthest, nearest)
	_anew()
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
	if bare:
		draw_rect(Rect2(Vector2.ZERO, size), c.land)
		return
	draw_style_box(Look.box(Color(0.03, 0.09, 0.15, 0.24), 25), Rect2(Vector2(-1, 2), size + Vector2(2, 2)))
	draw_style_box(Look.box(c.paper, 23), Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(0, HEAD, size.x, size.y - HEAD - FOOT), c.land)
	if not _words: return
	Look.words(self, Vector2(14, 0), HEAD / 2.0, _words[0], Look.inter(680), 12, c.ink, size.x * 0.62)
	var state := Color("129457") if day else Look.fresh
	Look.words(self, Vector2(size.x - 14.0 - Look.wide(_words[1], Look.inter(680), 11), 0), HEAD / 2.0, _words[1], Look.inter(680), 11, state)
	var clock := 0.0 if _words[4] == "" else Look.wide(_words[4], Look.inter(620), 11)
	if clock > 0.0: Look.words(self, Vector2(size.x - 14.0 - clock, 0), size.y - FOOT / 2.0, _words[4], Look.inter(620), 11, c.ink)
	Look.words(self, Vector2(14, 0), size.y - FOOT / 2.0, _words[2], Look.inter(560), 11, Color(c.ink, 0.72), size.x - 28.0 - (clock + 10.0 if clock > 0.0 else 0.0))


func _draw_ground() -> void:
	var c := colours()
	for made in _meshes: if made[1]: _ground.draw_mesh(made[1], null, Transform2D.IDENTITY, c[made[0]])
	if not _strokes:
		_strokes = [["sand", _data.get("sand", []).map(func(line): return [6.0 / zoom, line])], ["roads", _data.get("roads", []).map(func(road): return [maxf(road[0], 1.6 / zoom), road[1]])]].map(_as_strokes)
	if not _route_strokes: _route_strokes = [["rim", [[15.0 / zoom, _line]]], ["way", [[12.5 / zoom, _line]]]].map(_as_strokes)
	for made in _strokes + _route_strokes: if made[1]: _ground.draw_mesh(made[1], null, Transform2D.IDENTITY, c[made[0]])


func _as_strokes(row: Array) -> Array: return [row[0], _stroked(row[1], 0.7 / zoom)]


func _draw_way() -> void:
	if _line.size() < 2: return
	_split = _at
	_reach = _far()
	var i := mini(int(_along), _line.size() - 2)
	var here := _line[i].lerp(_line[i + 1], _along - i)
	var first := i
	while first > 0 and _line[first].distance_to(here) < _reach: first -= 1
	var last := i + 1
	while last < _line.size() - 1 and _line[last].distance_to(here) < _reach: last += 1
	var behind := _line.slice(first, i + 1)
	behind.append(here)
	var ahead := PackedVector2Array([here])
	ahead.append_array(_line.slice(i + 1, last + 1))
	# Which end lies ahead is the game's to say: `way` is 1 toward the end of the route, -1 back to its beginning, 0 without a goal.
	var goal: int = _data.get("way", 1)
	for part in [[behind, -1], [ahead, 1]]:
		if part[0].size() > 1: _way.draw_polyline(part[0], Look.route if part[1] == goal else Look.driven, (9.0 if part[1] == goal else 6.0) / zoom, true)


## 1 when the goal lies toward the end of the route, -1 when it lies toward its beginning.
func head_for(way: int) -> void:
	if _data.get("way", 1) == way: return
	_data.way = way
	_way.queue_redraw()


func _draw_pin(mark: Control) -> void:
	var pin: Dictionary = pins[_marks.find(mark)]
	mark.draw_circle(Vector2.ZERO, 12.0, Color.WHITE, true, -1.0, true)
	mark.draw_circle(Vector2.ZERO, 10.0, pin.get("colour", Color("31566b")), true, -1.0, true)
	Look.words(mark, Vector2(-Look.wide(pin.letter, Look.inter(760), 11) / 2.0, 0), 0.0, pin.letter, Look.inter(760), 11, Color.WHITE)


func _draw_over() -> void:
	var c := colours()
	var me := _view * _at if bare else _middle()
	if bare: _over.draw_set_transform(me, -_yaw if north else 0.0, Vector2.ONE * larger)
	if bare: me = Vector2.ZERO
	_over.draw_circle(me, 28.0, Color(Look.route, 0.17), true, -1.0, true)
	var arrow := PackedVector2Array([me + Vector2(0, -17), me + Vector2(13, 13), me + Vector2(0, 7), me + Vector2(-13, 13)])
	_over.draw_colored_polygon(arrow, Look.route)
	arrow.append(arrow[0])
	_over.draw_polyline(arrow, Color.WHITE, 2.6, true)
	if bare: return
	var both := _button(0).merge(_button(1))
	both.position.y -= HEAD
	_over.draw_style_box(Look.box(c.paper, 13), both)
	for i in 2: _over.draw_texture_rect(Look.icon(["more", "less"][i], 14, 2.4), Rect2(both.position + Vector2(8, 9 + 32 * i), Vector2(14, 14)), false, c.ink)

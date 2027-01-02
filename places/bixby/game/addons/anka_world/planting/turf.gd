extends Node3D
## Blades on the lawns of a town, on its hills too: around the eye, out of the pictures that tools/streets/gardens.py made of its gardens and verges.
##
##   var turf := Turf.new()
##   add_child(turf)
##   turf.setup(sheet.yard, 64.0, 1.0, func(x, z): return ground.height_at(x, z))      # pictures of a section by its id, metres of a section, metres that a picture knows to both sides of an edge
##   turf.follow(eye)                                                                  # every frame, in metres of the place
##
## A square of `WIDE` metres lies round the eye, a map of the lawns and one of the heights. When the eye nears its edge the next one is made, some heights in each frame.
const Lawn := preload("lawn.gd")
const WIDE := 56.0
const CELLS := 40
## Heights that are asked for in a frame.
const EACH := 160

var lawn: Lawn
var _picture: Callable
var _height: Callable
var _size := 64.0
var _kept := {}
var _at := Vector2.INF
var _next := Vector2.INF
var _row := PackedFloat32Array()
var _any := false


## `picture` may give null for a section that has none.
func setup(picture: Callable, section: float, reach: float, height: Callable, more := {}) -> void:
	_picture = picture
	_height = height
	_size = section
	lawn = Lawn.new()
	add_child(lawn)
	lawn.setup(null, Vector4(0, 0, 1, 1), {"spacing": 0.17, "radius": 19.0, "tall": Vector2(0.035, 0.085), "blades": 6}.merged(more, true))
	lawn.material.set_shader_parameter("reads", Vector2(0.5, 2.0 * reach))
	lawn.material.set_shader_parameter("weedy", 0.0)


## All of it at once, behind a curtain.
func fill(eye: Vector3) -> void:
	if not _ready_to(): return
	_next = _corner(eye)
	_row.clear()
	while _next.is_finite(): _go_on()
	follow(eye)


func follow(eye: Vector3) -> void:
	if not _ready_to(): return
	if not _next.is_finite():
		var want := _corner(eye)
		if not _at.is_finite() or want.distance_to(_at) >= 5.0:
			_next = want
			_row.clear()
	if _next.is_finite(): _go_on()
	lawn.visible = false
	if _any: lawn.update(eye)


# Not before setup(), nor for a town without pictures.
func _ready_to() -> bool:
	if lawn == null: return false
	if _picture.is_valid() and _height.is_valid(): return true
	lawn.visible = false
	return false


# Whole cells, so that a height is asked for where it was before.
func _corner(eye: Vector3) -> Vector2: return ((Vector2(eye.x, eye.z) - Vector2.ONE * WIDE / 2.0) / (WIDE / CELLS)).round() * (WIDE / CELLS)


func _go_on() -> void:
	if _row.is_empty() and not _map(false):
		# No lawn anywhere: nothing to ask heights for.
		_at = _next
		_next = Vector2.INF
		_any = false
		return
	var step := WIDE / CELLS
	for k in mini(EACH, CELLS * CELLS - _row.size()):
		var i := _row.size()
		_row.append(_height.call(_next.x + (i % CELLS + 0.5) * step, _next.y + (i / CELLS + 0.5) * step))
	if _row.size() < CELLS * CELLS: return
	_map(true)
	_at = _next
	_next = Vector2.INF
	_row.clear()


# The lawns of the next square. True if there are any.
func _map(lay: bool) -> bool:
	var out: Image = null
	var there := {}
	var low := (_next / _size).floor()
	var high := ((_next + Vector2.ONE * WIDE) / _size).floor()
	for j in range(int(low.y), int(high.y) + 1):
		for i in range(int(low.x), int(high.x) + 1):
			var id := "s_%d_%d" % [i, j]
			there[id] = _kept[id] if _kept.get(id) else _picture.call(id)
			var one: Image = there[id]
			if one == null: continue
			var per := one.get_width() / _size
			if out == null: out = Image.create(roundi(WIDE * per), roundi(WIDE * per), false, one.get_format())
			out.blit_rect(one, Rect2i(Vector2i.ZERO, one.get_size()), Vector2i(((Vector2(i, j) * _size - _next) * per).round()))
	_kept = there
	if out == null: return false
	if not lay:
		var small: Image = out.duplicate()
		small.resize(28, 28, Image.INTERPOLATE_TRILINEAR if small.has_mipmaps() else Image.INTERPOLATE_BILINEAR)
		for y in 28:
			for x in 28:
				if small.get_pixel(x, y).r > 0.4: return true
		return false
	var least := INF
	var most := -INF
	for y in _row:
		least = minf(least, y)
		most = maxf(most, y)
	var middle := (least + most) / 2.0
	for k in _row.size(): _row[k] -= middle
	var ground := Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_RF, _row.to_byte_array())
	# Whole numbers of 32 bits are not smoothed by every browser, those of 16 are.
	ground.convert(Image.FORMAT_RH)
	lawn.lay(ImageTexture.create_from_image(out), Vector4(_next.x, _next.y, WIDE, WIDE), ImageTexture.create_from_image(ground), middle, (most - least) / 2.0)
	_any = true
	return true

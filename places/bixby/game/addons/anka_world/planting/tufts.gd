extends Node3D
## Mid- and far-range procedural grass tufts extending beyond `planting/lawn.gd` out to ~60 m.
## Three concentric tiled distance rings; tiles over streets/paving are hidden using the
## downsampled lawn map so only tiles containing grass are drawn.
##
##   var tufts := Tufts.new()
##   add_child(tufts)
##   tufts.setup(lawn.material)
##   for mat in tufts.looks: still.bind(mat)
##   tufts.set_lamplit(night)
##   tufts.update(camera.global_position)

const Surroundings := preload("../surroundings.gd")

const DEFAULT_RINGS := [
	{"span": Vector4(3.0, 7.0, 13.0, 21.0), "spacing": 0.19, "tall": Vector2(0.038, 0.074), "blade": 0.013, "parts": 4},
	{"span": Vector4(12.0, 20.0, 26.0, 36.0), "spacing": 0.5, "tall": Vector2(0.045, 0.085), "blade": 0.019, "parts": 6},
	{"span": Vector4(25.0, 35.0, 44.0, 60.0), "spacing": 1.05, "tall": Vector2(0.055, 0.1), "blade": 0.034, "parts": 8},
]
const STEP := 1.5

var looks: Array[ShaderMaterial] = []
var max_eye_height := 14.0

var _tiles: Array[Array] = []
var _green: Image
var _town := Rect2(0, 0, 1, 1)
var _asked: Array[Vector2] = []


## Build tuft rings sharing the lawn map, ground height, tones and drifts of a `planting/lawn.gd` material.
func setup(like: ShaderMaterial, rings := DEFAULT_RINGS) -> bool:
	if like == null:
		return false
	var lawn_tex: Texture2D = like.get_shader_parameter("lawn")
	var town_v = like.get_shader_parameter("town")
	if lawn_tex == null or town_v == null:
		return false
	var town: Vector4 = town_v
	_town = Rect2(town.x, town.y, town.z, town.w)
	_green = lawn_tex.get_image()
	if _green == null:
		return false
	for tiles in _tiles:
		for tile in tiles: tile.free()
	_tiles.clear()
	_asked.clear()
	looks.clear()
	if _green.is_compressed():
		_green.decompress()
	for _i in 2:
		if _green.get_width() > 4 and _green.get_height() > 4:
			_green.shrink_x2()
	for ring: Dictionary in rings:
		var look := ShaderMaterial.new()
		look.shader = preload("tufts.gdshader")
		for key in ["lawn", "town", "ground", "low", "high", "tinge", "drifts", "drifts_town"]:
			var value = like.get_shader_parameter(key)
			if value != null:
				look.set_shader_parameter(key, value)
		for key in ["span", "spacing", "tall", "blade"]:
			look.set_shader_parameter(key, ring[key])
		looks.append(look)
		_ring(look, ring.span, float(ring.spacing), int(ring.parts))
	return true


func _ring(look: ShaderMaterial, span: Vector4, spacing: float, parts: int) -> void:
	var reach := span.w
	var n := ceili(reach / spacing)
	var part := ceili(n * 2 / float(parts))
	var tiles: Array[MeshInstance3D] = []
	_tiles.append(tiles)
	_asked.append(Vector2.INF)
	for tile in parts * parts:
		var at := PackedVector3Array()
		var uv := PackedVector2Array()
		var cells := PackedVector2Array()
		var order := PackedInt32Array()
		for i in part:
			for j in part:
				var c := Vector2(tile % parts * part + i - n, tile / parts * part + j - n)
				var off := c.length() * spacing
				if off > reach or off < span.x - 1.0:
					continue
				var first := at.size()
				for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					at.append(Vector3(corner.x - 0.5, 1.0 - corner.y, 0.0))
					uv.append(corner)
					cells.append(c)
				for k in [0, 1, 2, 0, 2, 3]:
					order.append(first + k)
		if at.is_empty():
			continue
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = at
		var up := PackedVector3Array()
		up.resize(at.size())
		up.fill(Vector3.UP)
		data[Mesh.ARRAY_NORMAL] = up
		data[Mesh.ARRAY_TEX_UV] = uv
		data[Mesh.ARRAY_TEX_UV2] = cells
		data[Mesh.ARRAY_INDEX] = order
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = look
		node.layers = Surroundings.SMALL
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.set_meta("low", Vector2(tile % parts * part - n, tile / parts * part - n) * spacing)
		node.set_meta("wide", part * spacing)
		tiles.append(node)
		add_child(node)


## Set street-lamp green preservation factor (0 by day, up to 1 at night).
func set_lamplit(amount: float) -> void:
	for look in looks:
		look.set_shader_parameter("lamplit", amount)


## Set temporal upscaler dither phase (0 when static) and motion calm factor (1 when still).
func set_temporal(turn: float, calm := 1.0) -> void:
	for look in looks:
		look.set_shader_parameter("dither_turn", turn)
		look.set_shader_parameter("dither_calm", calm)


## Update ring positions and cull tiles that have no lawn pixels under them.
func update(eye: Vector3) -> void:
	visible = _green != null and eye.y < max_eye_height
	if not visible:
		return
	for look in looks:
		look.set_shader_parameter("eye", eye)
	var here := Vector2(eye.x, eye.z)
	for i in _tiles.size():
		var went := here.distance_to(_asked[i])
		if went < STEP:
			continue
		_asked[i] = here
		for node: MeshInstance3D in _tiles[i]:
			var over := Rect2(here + node.get_meta("low"), Vector2.ONE * float(node.get_meta("wide"))).grow(STEP * 2.0)
			node.visible = _any(over)
			node.custom_aabb = AABB(Vector3(over.position.x, -0.1, over.position.y), Vector3(over.size.x, 0.6, over.size.y))
		if went < STEP * 1.5:
			return


## Count currently visible tuft tiles across all rings (for tests and draw budgets).
func visible_tiles() -> int:
	if not visible:
		return 0
	var count := 0
	for ring in _tiles:
		for node: MeshInstance3D in ring:
			if node.visible:
				count += 1
	return count


func _any(at: Rect2) -> bool:
	var fine := Vector2(_green.get_size()) / _town.size
	var from := Vector2i(((at.position - _town.position) * fine).floor()).maxi(0)
	var to := Vector2i(((at.end - _town.position) * fine).ceil()).min(_green.get_size())
	for y in range(from.y, to.y):
		for x in range(from.x, to.x):
			if _green.get_pixel(x, y).r > 0.0:
				return true
	return false

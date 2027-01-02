extends RefCounted
## What the streets of res://data/story/king_city are made of, for streets/town.gd: sun-baked asphalt, scored concrete, oat grass,
## and plastered shop fronts with terracotta roofs on the plain blocks, so that they stand as King City's Broadway round the plaza.
##
##   town.materials = load("res://story/places/king_city_looks.gd").materials()      # before town.open()
##
## Every picture is painted here when it is asked for: nothing to download, no licence. The colours and the fronts are invented.
## The town's own layout is in metres (x and z on level ground, along and up on walls), and so are these.

## How far round the eye the town is shown: the whole of it, from one end to the other.
const REACH := 220.0

## Metres that one picture of shop fronts covers, along and up: two bays and two storeys. The walls are 3.2 or 6.4 m high from KERB.
const FRONT := Vector2(4.0, 6.4)
const KERB := 0.13

static var _made := {}


static func materials() -> Dictionary:
	if _made.is_empty():
		_made = {
			"road": _matte(_asphalt(), Vector2(4.0, 4.0), 0.93),
			"pavement": _matte(_slabs(), Vector2(3.0, 3.0), 0.9),
			"kerb": _matte(_grain(Color("bdb5a4"), 0.07, 0.11, 11), Vector2(2.0, 2.0), 0.9),
			"ground": _matte(_grass(), Vector2(7.0, 7.0), 1.0),
			"wall": _fronts(),
			"roof": _matte(_tiles(), Vector2(2.4, 2.4), 0.88),
		}
	# The caller may add to it, never take from ours.
	return _made.duplicate()


static func _matte(picture: Image, metres: Vector2, rough: float) -> StandardMaterial3D:
	picture.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(picture)
	mat.uv1_scale = Vector3(1.0 / metres.x, 1.0 / metres.y, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.roughness = rough
	mat.metallic_specular = 0.25
	return mat


## A small tile of one colour, lighter and darker by `rough` in patches and by half of that from point to point. It meets itself at its edges.
static func _grain(tone: Color, rough: float, often: float, seed_: int, wide := 64) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = often
	noise.fractal_octaves = 3
	var patches := noise.get_seamless_image(wide, wide)
	patches.convert(Image.FORMAT_L8)
	var at := patches.get_data()
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_
	var out := PackedByteArray()
	out.resize(wide * wide * 3)
	for i in wide * wide:
		var k := 1.0 + (at[i] / 255.0 - 0.5) * 2.0 * rough + dice.randf_range(-0.5, 0.5) * rough
		out[i * 3] = clampi(roundi(tone.r8 * k), 0, 255)
		out[i * 3 + 1] = clampi(roundi(tone.g8 * k), 0, 255)
		out[i * 3 + 2] = clampi(roundi(tone.b8 * k), 0, 255)
	return Image.create_from_data(wide, wide, false, Image.FORMAT_RGB8, out)


static func _asphalt() -> Image:
	return _grain(Color("7b766e"), 0.11, 0.035, 3, 128)


static func _grass() -> Image:
	return _grain(Color("9d8348"), 0.17, 0.03, 7, 128)


## Concrete, scored into squares of a metre and a half.
static func _slabs() -> Image:
	var out := _over(_grain(Color("b4ab9a"), 0.06, 0.06, 5), 128, 128)
	for i in 2:
		out.fill_rect(Rect2i(0, i * 64, 128, 1), Color("8b8374"))
		out.fill_rect(Rect2i(i * 64, 0, 1, 128), Color("8b8374"))
	return out


## Terracotta in courses, seen from above.
static func _tiles() -> Image:
	var out := _over(_grain(Color("a9603f"), 0.13, 0.09, 9), 128, 128)
	for row in 8:
		out.fill_rect(Rect2i(0, row * 16, 128, 2), Color("7a402a"))
		for column in 8: out.fill_rect(Rect2i(column * 16 + (row % 2) * 8, row * 16, 1, 16), Color("8d4c32"))
	return out


static func _over(tile: Image, wide: int, high: int) -> Image:
	var out := Image.create_empty(wide, high, false, Image.FORMAT_RGB8)
	for x in range(0, wide, tile.get_width()):
		for y in range(0, high, tile.get_height()): out.blit_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), Vector2i(x, y))
	return out


## Cream plaster: shop windows under awnings below, sash windows above. Rows of the picture go up the wall, as its layout does.
## Every front of the town is a whole number of two-metre bays long, so no window is cut by a corner.
static func _fronts() -> StandardMaterial3D:
	const WIDE := 256
	const HIGH := 400
	var out := _over(_grain(Color("dcc7a0"), 0.045, 0.05, 13), WIDE, HIGH)
	var metre := Vector2(WIDE / FRONT.x, HIGH / FRONT.y)
	var put := func(x0: float, y0: float, x1: float, y1: float, tone: String) -> void:
		var a := Vector2i((Vector2(x0, y0) * metre).round())
		out.fill_rect(Rect2i(a, Vector2i((Vector2(x1, y1) * metre).round()) - a), Color(tone))
	# A plinth against splashes, a band between the storeys, a cornice.
	put.call(0.0, 0.0, 4.0, 0.42, "a06a4b")
	put.call(0.0, 3.02, 4.0, 3.2, "efe2c6")
	put.call(0.0, 6.12, 4.0, 6.4, "b2704e")
	put.call(0.0, 6.06, 4.0, 6.12, "8b7a5f")
	for bay in 2:
		var x := bay * 2.0
		# The shop window in its frame, with a stall riser and the shade of its awning.
		put.call(x + 0.3, 0.42, x + 1.7, 2.45, "5b4636")
		put.call(x + 0.37, 0.8, x + 1.63, 2.05, "3a4a4f")
		put.call(x + 0.37, 1.55, x + 1.63, 2.05, "50646a")
		put.call(x + 0.98, 0.8, x + 1.02, 2.05, "5b4636")
		for stripe in 8: put.call(x + 0.2 + stripe * 0.2, 2.1, x + 0.4 + stripe * 0.2, 2.62, ("b4553a" if bay == 0 else "3f7f78") if stripe % 2 == 0 else "efe2c6")
		put.call(x + 0.2, 2.06, x + 1.8, 2.1, "4a3a2e")
		# Two sashes over two, and the sill's shade below it.
		put.call(x + 0.5, 3.95, x + 1.5, 5.55, "efe2c6")
		put.call(x + 0.58, 4.05, x + 1.42, 5.47, "34434a")
		put.call(x + 0.58, 4.75, x + 1.42, 5.47, "4d6168")
		put.call(x + 0.98, 4.05, x + 1.02, 5.47, "efe2c6")
		put.call(x + 0.58, 4.73, x + 1.42, 4.79, "efe2c6")
		put.call(x + 0.44, 3.86, x + 1.56, 3.95, "b2704e")
		put.call(x + 0.46, 3.8, x + 1.54, 3.86, "a8946f")
	var mat := _matte(out, FRONT, 0.92)
	mat.uv1_offset.y = -KERB / FRONT.y
	return mat

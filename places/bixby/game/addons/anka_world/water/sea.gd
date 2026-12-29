extends MeshInstance3D
## The sea of an open coast, over a surveyed seabed.
##
##   var sea := Sea.new()
##   add_child(sea)
##   sea.setup(0.9, land.picture(), land.frame())       # still water, heights of land and bed in metres, and where that picture lies
##   sea.blow(6.0, Vector2(1, 0.3))                      # wind in metres a second, and the way the swell runs
##   sea.show_at(dt, camera.global_position)            # every frame
##
## One round sheet of water moves with the eye, fine near it and coarse at the horizon. Along a road each stretch has a sea of its own over its own bed, and `keep_to` says how much
## of the water is whose.

const Look := preload("sea.gdshader")
const Bits := preload("../display/bits.gd")
const RINGS := 150
const SPOKES := 192
const HORIZON := 290000.0
## Points along the side of the square of wind sea.
const SQUARE := 256

var level := 0.0
var water := ShaderMaterial.new()
var clock := 0.0
static var _round: ArrayMesh
static var _ripples: ImageTexture


func setup(still: float, bed: Texture2D, frame: Rect2, photo: Texture2D = null, photo_frame := Rect2(0, 0, 1, 1)) -> void:
	level = still
	# The same for every sea.
	var bits := Bits.new()
	ahead(bits)
	bits.all()
	mesh = _round
	water.shader = Look
	material_override = water
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 8.0
	position.y = level
	water.set_shader_parameter("level", level)
	water.set_shader_parameter("ripples", _ripples)
	water.set_shader_parameter("bed", bed)
	water.set_shader_parameter("bed_frame", _corner(frame))
	if photo:
		water.set_shader_parameter("photo", photo)
		water.set_shader_parameter("photo_frame", _corner(photo_frame))


func blow(wind: float, way: Vector2, high := 1.2, long := 95.0) -> void:
	water.set_shader_parameter("wind", wind)
	water.set_shader_parameter("swell_way", way.normalized())
	water.set_shader_parameter("swell", high)
	water.set_shader_parameter("swell_length", long)


## Water that is not the clear one of an open coast, such as a bay's, full of silt: any of `fades` (how fast red, green and blue go out in a metre of it),
## `deep` (its colour where no bed shows) and `sand` (the bed's), each three numbers, and `white`: how bright the
## aerial photograph is where white water begins and where all is white, [0.24, 0.42] untold; over a bed of pale sand that takes more. What is not told stays.
func tint(how: Dictionary) -> void:
	for name: String in ["fades", "deep", "sand"]:
		var v = how.get(name)
		if v is Array and v.size() == 3: water.set_shader_parameter(name, Vector3(v[0], v[1], v[2]))
	var white = how.get("white")
	if white is Array and white.size() == 2: water.set_shader_parameter("whitens", Vector2(white[0], white[1]))


## How the swell bends over this bed, from tools/landscape/swell.py: its picture of seconds and where that lies. `blow` has to say the same way and length as there.
func bend(late: Texture2D, frame: Rect2) -> void:
	water.set_shader_parameter("late", late)
	water.set_shader_parameter("late_frame", _corner(frame))
	water.set_shader_parameter("bends", 1.0)


## What tools/landscape/swell.py wrote into a folder: {"late", "frame", "way", "length"}, or {} if there is none or it is broken.
static func bent(folder: String) -> Dictionary:
	var path := folder.path_join("swell.json")
	if not FileAccess.file_exists(path) or not FileAccess.file_exists(folder.path_join("swell.bin")): return {}
	return bent_from_bytes(FileAccess.get_file_as_string(path), FileAccess.get_file_as_bytes(folder.path_join("swell.bin")))


## Same as bent(), from already-fetched JSON text and compressed swell.bin bytes (frees temporary buffer immediately).
static func bent_from_bytes(json_text: String, bin_bytes: PackedByteArray) -> Dictionary:
	var row: Variant = JSON.parse_string(json_text)
	if not row is Dictionary or row.get("version") != 1: return {}
	for what in ["x", "z", "cell", "length", "columns", "rows", "bytes"]: if not row.get(what) is float: return {}
	if not row.get("way") is Array or row.way.size() != 2 or not row.way.all(func(v): return v is float): return {}
	# Every number in JSON is a float here. Half a column is none.
	for what in ["columns", "rows", "bytes"]: if row[what] != floorf(row[what]): return {}
	if row.cell <= 0.0 or minf(row.columns, row.rows) < 1.0 or maxf(row.columns, row.rows) > 16384.0 or int(row.columns) * int(row.rows) * 4 != int(row.bytes) or bin_bytes.is_empty(): return {}
	var raw := bin_bytes.decompress(int(row.bytes), FileAccess.COMPRESSION_DEFLATE)
	bin_bytes.clear()
	if raw.size() != int(row.bytes): return {}
	var image := Image.create_from_data(int(row.columns), int(row.rows), false, Image.FORMAT_RF, raw)
	raw.clear()
	# A point of the grid is the middle of a point of the picture.
	return {"late": ImageTexture.create_from_image(image), "frame": Rect2(row.x - row.cell * 0.5, row.z - row.cell * 0.5, row.columns * row.cell, row.rows * row.cell),
		"way": Vector2(row.way[0], row.way[1]).normalized(), "length": float(row.length)}


## Whether that was reckoned for this swell.
static func fits(swell: Dictionary, way: Vector2, long: float) -> bool: return not swell.is_empty() and swell.way.is_equal_approx(way.normalized()) and is_equal_approx(swell.length, long)


## Water only from there to there in the world. INF for as far as one sees.
func keep_to(low: Vector2, high: Vector2) -> void:
	low = low.max(-Vector2.ONE * 1e9)
	high = high.min(Vector2.ONE * 1e9)
	water.set_shader_parameter("part", Vector4(low.x, low.y, high.x, high.y))


func show_at(dt: float, eye: Vector3) -> void:
	clock += dt
	water.set_shader_parameter("clock", clock)
	# In steps, so that the points of the sheet do not swim over the waves.
	global_position = Vector3(snappedf(eye.x, 4.0), global_position.y, snappedf(eye.z, 4.0)) if is_inside_tree() else Vector3(snappedf(eye.x, 4.0), position.y, snappedf(eye.z, 4.0))


static func _corner(r: Rect2) -> Vector4:
	return Vector4(r.position.x, r.position.y, 1.0 / r.size.x, 1.0 / r.size.y)


## What every sea needs and only the first one makes: half a second of a browser's time, a few milliseconds in each bit. Put it down while the coast is still far off, and setup() finds it done.
static func ahead(bits: Bits) -> void:
	if _round == null: _sheet(bits)
	if _ripples == null: _make_ripples(bits)


static func _sheet(bits: Bits) -> void:
	var at := PackedVector3Array([Vector3.ZERO])
	at.resize(1 + RINGS * SPOKES)
	var index := PackedInt32Array()
	index.resize(3 * SPOKES + 6 * SPOKES * (RINGS - 1))
	# In a row of its own, for a packed array would be copied for the one who writes into it.
	var made := [at, index]
	for from in range(0, RINGS, 5): bits.add(func():
		var points: PackedVector3Array = made[0]
		var corners: PackedInt32Array = made[1]
		made[0] = null
		made[1] = null
		for i in range(from, from + 5):
			# Each ring is wider than the last by the same share.
			var r := 1.5 * (pow(HORIZON / 1.5, float(i) / (RINGS - 1)))
			var a := 1 + i * SPOKES
			var to := 3 * SPOKES + 6 * SPOKES * i
			for k in SPOKES:
				points[a + k] = Vector3(cos(TAU * k / SPOKES) * r, 0, sin(TAU * k / SPOKES) * r)
				var l := (k + 1) % SPOKES
				if i == 0:
					corners[k * 3] = 0
					corners[k * 3 + 1] = 1 + k
					corners[k * 3 + 2] = 1 + l
				if i == RINGS - 1: continue
				corners[to] = a + k
				corners[to + 1] = a + SPOKES + k
				corners[to + 2] = a + l
				corners[to + 3] = a + l
				corners[to + 4] = a + SPOKES + k
				corners[to + 5] = a + SPOKES + l
				to += 6
		made[0] = points
		made[1] = corners)
	bits.add(func():
		var normals := PackedVector3Array()
		normals.resize(made[0].size())
		normals.fill(Vector3.UP)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = made[0]
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = made[1]
		var mesh_ := ArrayMesh.new()
		mesh_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_round = mesh_)


## One square of wind sea that repeats: slopes in red and green around a half, height in blue. The same every time.
static func ripples() -> ImageTexture:
	if _ripples == null:
		var bits := Bits.new()
		_make_ripples(bits)
		bits.all()
	return _ripples


static func _make_ripples(bits: Bits) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var n := SQUARE
	var high := PackedFloat32Array()
	var dx := PackedFloat32Array()
	var dz := PackedFloat32Array()
	for a: PackedFloat32Array in [high, dx, dz]: a.resize(n * n)
	var made := [high, dx, dz]
	var turns := PackedFloat32Array()
	turns.resize(n)
	for i in n: turns[i] = sin(i * TAU / n)
	for w in 48:
		var long := pow(2.0, random.randf_range(1.0, 5.2))
		var turn := random.randfn(0.0, 0.75)
		var kx := roundi(cos(turn) * long)
		var kz := roundi(sin(turn) * long)
		if kx == 0 and kz == 0: continue
		var size := pow(Vector2(kx, kz).length(), -1.35)
		var phase := random.randi_range(0, n - 1)
		for from in range(0, n, 32): bits.add(func(): _wave(made, turns, kx, kz, size, phase, from, from + 32))
	bits.add(func(): _paint(made, bits))


static func _wave(made: Array, turns: PackedFloat32Array, kx: int, kz: int, size: float, phase: int, from: int, to: int) -> void:
	var n := SQUARE
	var high: PackedFloat32Array = made[0]
	var dx: PackedFloat32Array = made[1]
	var dz: PackedFloat32Array = made[2]
	made.fill(null)
	var at := from * n
	for j in range(from, to):
		var row := phase + kz * j
		for i in n:
			var s := turns[posmod(row + kx * i, n)]
			var c := turns[posmod(row + kx * i + n / 4, n)]
			# Crests are sharper than troughs.
			high[at] += size * (s + 0.25 * s * s)
			dx[at] += size * kx * c
			dz[at] += size * kz * c
			at += 1
	made[0] = high
	made[1] = dx
	made[2] = dz


static func _paint(made: Array, bits: Bits) -> void:
	var n := SQUARE
	var image := Image.create(n, n, false, Image.FORMAT_RGB8)
	var sums := [0.0, 0.0]
	for from in range(0, n, 32): bits.add(func():
		var most := 0.0
		var top := 0.0
		for i in range(from * n, (from + 32) * n):
			most += made[1][i] * made[1][i] + made[2][i] * made[2][i]
			top += made[0][i] * made[0][i]
		sums[0] += most
		sums[1] += top)
	for from in range(0, n, 16): bits.add(func():
		var high: PackedFloat32Array = made[0]
		var dx: PackedFloat32Array = made[1]
		var dz: PackedFloat32Array = made[2]
		var slope := 0.12 / sqrt(sums[0] / (n * n) * 0.5)
		var tall := 0.17 / sqrt(sums[1] / (n * n))
		for i in range(from * n, (from + 16) * n):
			image.set_pixel(i % n, i / n, Color(clampf(0.5 + dx[i] * slope, 0, 1), clampf(0.5 + dz[i] * slope, 0, 1), clampf(0.45 + high[i] * tall, 0, 1))))
	bits.add(func():
		image.generate_mipmaps()
		_ripples = ImageTexture.create_from_image(image))

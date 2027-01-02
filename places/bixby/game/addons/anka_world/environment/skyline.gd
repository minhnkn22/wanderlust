extends RefCounted
## Horizon skyline ring and directional lamp tables around the eye, for water and wet streets without a live planar mirror.
##
## `picture` is a 1D RGF texture going once around the eye (azimuth atan2(z, x) / TAU):
##   R = tangent of the roof elevation angle above the eye level
##   G = distance in metres to those roofs
##
## `lamps` is a 1D RGBAF texture naming the nearest unoccluded waterside lamp in each azimuth bin (RGB = world head position, A = intensity).
## `over_streets` is the same for all street lamps while `streets = true` (for wet paving lamp streaks without a mirror).
## Both are computed on a worker thread whenever the eye moves past `step_distance` (or 1 m for lamps).

const Threads := preload("../threads.gd")

## Azimuthal resolution of the skyline ring.
var round_size := 256
## Azimuthal resolution of the waterside lamp ring.
var lamp_bins := 512
## Azimuthal resolution of the wet-street lamp ring.
var street_bins := 256
## Max distance (m) at which waterside lamps cast streaks, max distance (m) from water, and lamp intensity at 1 m.
var shines := 600.0
var bank := 70.0
var lamp_power := 26.0
## Max distance (m) for wet-street lamp streaks.
var down := 320.0
## Max distance (m) for buildings in the skyline ring.
var reach := 1400.0
## Eye travel (m) before recomputing the skyline ring.
var step_distance := 10.0
## Value in `lies` map representing water and buildings (matches Paving.LIES).
var water_code := 9
var house_code := 10
## Default horizon slope and distance (m) where no building stands (e.g. trees on a far bank).
var trees := Vector2(0.012, 500.0)
## Building height (m) that occludes street lamps behind it.
var hides_height := 7.5
## Assumed minimum height (m) of building footprints in `lies` for close line-of-sight checks.
var low_height := 6.0
## When true, also update `over_streets` for wet streets without a live planar mirror.
var streets := false

var picture: ImageTexture
var lamps: ImageTexture
var over_streets: ImageTexture

var _walls := PackedFloat32Array()      # x0, z0, x1, z1, top: five floats per wall edge
var _stood := Vector3.INF
var _task := -1
var _out := []
var _heads := PackedVector3Array()
var _all := PackedVector3Array()
var _hung := Vector3.INF
var _hanging := -1
var _seen: Array[Image] = [null, null]
var _lamps_image: Image
var _streets_image: Image
var _rim := PackedFloat32Array()
var _hides := PackedFloat32Array()
var _lies := PackedByteArray()
var _across := 0
var _corner := Vector2.ZERO


func _init() -> void:
	picture = ImageTexture.create_from_image(Image.create(round_size, 1, false, Image.FORMAT_RGF))
	lamps = ImageTexture.create_from_image(Image.create(lamp_bins, 1, false, Image.FORMAT_RGBAF))
	over_streets = ImageTexture.create_from_image(Image.create(street_bins, 1, false, Image.FORMAT_RGBAF))


## Load building wall segments from a JSON path (`buildings.json`) or directly from an Array of
## `{"top": float, "fronts": [[x0, z0, x1, z1], ...]}` records.
func open(buildings) -> void:
	close()
	_walls.clear()
	_stood = Vector3.INF
	_rim = PackedFloat32Array()
	_hides = PackedFloat32Array()
	_out = []
	_heads = PackedVector3Array()
	_all = PackedVector3Array()
	_lies = PackedByteArray()
	_seen = [null, null]
	_lamps_image = null
	_streets_image = null
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(buildings)) if buildings is String else buildings
	for house: Dictionary in rows:
		if float(house.top) < 3.0:
			continue
		for edge: Array in house.fronts:
			_walls.append_array([float(edge[0]), float(edge[1]), float(edge[2]), float(edge[3]), float(house.top)])
	picture = ImageTexture.create_from_image(Image.create(round_size, 1, false, Image.FORMAT_RGF))
	lamps = ImageTexture.create_from_image(Image.create(lamp_bins, 1, false, Image.FORMAT_RGBAF))
	over_streets = ImageTexture.create_from_image(Image.create(street_bins, 1, false, Image.FORMAT_RGBAF))


## Register street lamp head positions, a `lies` land-cover map (WebP path String or Image), and its `[x0, z0, width, height]` frame in metres.
func hang(heads: PackedVector3Array, lies_source, frame: Array) -> void:
	if _hanging >= 0:
		Threads.finish(_hanging)
		_hanging = -1
	_all = heads
	_hung = Vector3.INF
	var water_id := water_code
	var bank_m := bank
	if lies_source is Image:
		var img: Image = lies_source.duplicate()
		img.convert(Image.FORMAT_R8)
		_heads = _by_water(heads, img, frame, water_id, bank_m)
		_across = img.get_width()
		_corner = Vector2(float(frame[0]), float(frame[1]))
		_lies = img.get_data()
		return
	var lies_path := str(lies_source)
	_hanging = WorkerThreadPool.add_task(func() -> void:
		var what := Image.new()
		if what.load_webp_from_buffer(FileAccess.get_file_as_bytes(lies_path)) != OK:
			return
		what.convert(Image.FORMAT_R8)
		_heads = _by_water(heads, what, frame, water_id, bank_m)
		_across = what.get_width()
		_corner = Vector2(float(frame[0]), float(frame[1]))
		_lies = what.get_data())


## Advance background jobs and start new ones when the eye moves. Pass `now = true` to finish synchronously (e.g. for captures).
func step(eye: Vector3, now := false) -> void:
	_houses(eye, now)
	_lamps(eye, now)


func _houses(eye: Vector3, now: bool) -> void:
	if _task >= 0 and (now or WorkerThreadPool.is_task_completed(_task)):
		_take()
	if _task >= 0 or eye.distance_to(_stood) < step_distance:
		return
	_stood = eye
	var walls := _walls
	var n := round_size
	var r := reach
	var tr := trees
	var hh := hides_height
	var out := []
	_out = out
	_task = WorkerThreadPool.add_task(func() -> void: out.assign(_round(walls, Vector2(eye.x, eye.z), n, r, tr, hh)))
	if now:
		_take()


## True if `way` (e.g. sun direction) clears the surrounding skyline ring from the eye.
func open_to(way: Vector3) -> bool:
	if _rim.is_empty():
		return true
	return way.y / maxf(Vector2(way.x, way.z).length(), 1e-3) > _rim[posmod(floori(Vector2(way.x, way.z).angle() / TAU * round_size), round_size) * 2]


static func _hidden(hides: PackedFloat32Array, eye: Vector3, at: Vector3, n: int, margin: float) -> bool:
	return hides.size() > 0 and hides[posmod(floori(Vector2(at.x - eye.x, at.z - eye.z).angle() / TAU * n), n)] < eye.distance_to(at) - margin


## True if a building hides `at` from `eye`.
func hidden(eye: Vector3, at: Vector3) -> bool:
	return _hidden(_hides, eye, at, round_size, step_distance) or _behind(eye, at)


## Metres from `eye` along `way` (x, z; length 1) to the first house of the land-cover map, at most `far`.
## An eye inside a house looks out of it. From above `low_height` the houses are taken not to hide anything.
func sight(eye: Vector3, way: Vector2, far: float) -> float:
	if _lies.is_empty() or _across <= 0 or eye.y > low_height:
		return far
	var from := Vector2(eye.x, eye.z) - _corner
	var down_rows := _lies.size() / _across
	var out := false
	var s := 0.0
	while s < far:
		var p := from + way * s
		if p.x < 0.0 or p.y < 0.0 or p.x >= _across or p.y >= down_rows or _lies[int(p.y) * _across + int(p.x)] != house_code:
			out = true
		elif out:
			return s
		s += 1.5
	return far


func _behind(eye: Vector3, at: Vector3) -> bool:
	if _lies.is_empty() or _across <= 0:
		return false
	var from := Vector2(eye.x, eye.z) - _corner
	var way := Vector2(at.x - eye.x, at.z - eye.z)
	var far := way.length()
	way /= maxf(far, 0.01)
	var end := minf(far - 2.0, INF if at.y <= low_height else far * (low_height - eye.y) / (at.y - eye.y))
	var down_rows := _lies.size() / _across
	var s := 1.0
	while s < end:
		var p := from + way * s
		if p.x >= 0.0 and p.y >= 0.0 and p.x < _across and p.y < down_rows and _lies[int(p.y) * _across + int(p.x)] == house_code:
			return true
		s += 1.5
	return false


func _lamps(eye: Vector3, now: bool) -> void:
	if _hanging < 0 and (_heads.is_empty() and (not streets or _all.is_empty()) or eye.distance_to(_hung) < 1.0):
		return
	if _hanging >= 0:
		if not now and not WorkerThreadPool.is_task_completed(_hanging):
			return
		Threads.finish(_hanging)
		_hanging = -1
		if _seen[0]:
			_lamps_image = _seen[0]
			lamps.update(_seen[0])
		if _seen[1]:
			_streets_image = _seen[1]
			over_streets.update(_seen[1])
		_seen = [null, null]
	if (_heads.is_empty() and (not streets or _all.is_empty())) or eye.distance_to(_hung) < 1.0:
		return
	_hung = eye
	var heads := _heads
	var all := _all if streets else PackedVector3Array()
	var out: Array[Image] = [null, null]
	_seen = out
	var hides := _hides
	var lb := lamp_bins
	var sb := street_bins
	var sh := shines
	var dn := down
	_hanging = WorkerThreadPool.add_task(func() -> void:
		if heads.size():
			out[0] = _brightest(heads, eye, hides, lb, sh, 0.12)
		if all.size():
			out[1] = _brightest(all, eye, hides, sb, dn, 0.6))
	if now:
		_lamps(eye, true)


static func _by_water(heads: PackedVector3Array, what: Image, frame: Array, water_id: int, bank_m: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var origin := Vector2(float(frame[0]), float(frame[1]))
	var span := Vector2(float(frame[2]), float(frame[3]))
	var img_size := Vector2(what.get_size())
	var bounds := Rect2i(Vector2i.ZERO, what.get_size())
	for head in heads:
		for i in 24:
			var at := Vector2(head.x, head.z) + Vector2.from_angle(i * TAU / 8.0) * bank_m * float(i / 8 + 1) / 3.0
			var spot := Vector2i((at - origin) / span * img_size)
			if not bounds.has_point(spot) or what.get_pixelv(spot).r8 != water_id:
				continue
			out.append(head)
			break
	return out


func _brightest(heads: PackedVector3Array, eye: Vector3, hides: PackedFloat32Array, many: int, max_dist: float, least: float) -> Image:
	var rows := PackedVector4Array()
	rows.resize(many)
	for head in heads:
		var far := eye.distance_to(head)
		if far > max_dist:
			continue
		var i := posmod(floori(Vector2(head.x - eye.x, head.z - eye.z).angle() / TAU * many), many)
		var power := lamp_power * smoothstep(max_dist, max_dist * 0.7, far) * lerpf(least, 1.0, fposmod(head.x * 0.37 + head.z * 0.73, 1.0))
		if rows[i].w > 0.0 and eye.distance_to(Vector3(rows[i].x, rows[i].y, rows[i].z)) <= far or _hidden(hides, eye, head, round_size, step_distance) or _behind(eye, head):
			continue
		rows[i] = Vector4(head.x, head.y, head.z, power)
	return Image.create_from_data(many, 1, false, Image.FORMAT_RGBAF, rows.to_byte_array())


## CPU copies of the latest computed skyline ring and lamp tables (safe to inspect in headless tests).
func rim() -> PackedFloat32Array:
	return _rim


func lamps_image() -> Image:
	return _lamps_image


func streets_image() -> Image:
	return _streets_image


func close() -> void:
	if _task >= 0:
		_take()
	if _hanging >= 0:
		Threads.finish(_hanging)
		_hanging = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _task >= 0:
			Threads.finish(_task)
			_task = -1
		if _hanging >= 0:
			Threads.finish(_hanging)
			_hanging = -1


func _take() -> void:
	Threads.finish(_task)
	_task = -1
	_rim = _out[0]
	_hides = _out[1]
	_hung = Vector3.INF
	picture.update(Image.create_from_data(round_size, 1, false, Image.FORMAT_RGF, _rim.to_byte_array()))


static func _round(walls: PackedFloat32Array, eye: Vector2, n: int, max_dist: float, fallback: Vector2, hides_h: float) -> Array:
	var hides := PackedFloat32Array()
	hides.resize(n)
	hides.fill(max_dist)
	var up := PackedFloat32Array()
	up.resize(n * 2)
	for i: int in n:
		up[i * 2] = fallback.x
		up[i * 2 + 1] = fallback.y
	for i: int in range(0, walls.size(), 5):
		var a := Vector2(walls[i], walls[i + 1]) - eye
		if absf(a.x) > max_dist or absf(a.y) > max_dist:
			continue
		var b := Vector2(walls[i + 2], walls[i + 3]) - eye
		var from := a.angle() / TAU
		var wide := angle_difference(a.angle(), b.angle()) / TAU
		var many := maxi(1, ceili(absf(wide) * n))
		for k: int in many + 1:
			var share := float(k) / many
			var away := maxf(a.lerp(b, share).length(), 4.0)
			var at := posmod(floori((from + wide * share) * n), n) * 2
			if walls[i + 4] > hides_h:
				hides[at / 2] = minf(hides[at / 2], away)
			var high := walls[i + 4] / away
			if high <= up[at]:
				continue
			up[at] = high
			up[at + 1] = away
	return [up, hides]

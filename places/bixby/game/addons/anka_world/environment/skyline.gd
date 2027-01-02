extends RefCounted
## Horizon skyline ring and directional lamp tables around the eye, for water and wet streets without a live planar mirror.
##
## `picture` is a 1D RGF (Compatibility: RGH) texture going once around the eye (azimuth atan2(z, x) / TAU):
##   R = tangent of the roof elevation angle above the eye level
##   G = distance in metres to those roofs
##
## `lamps` is a 1D RGBAF texture naming the nearest unoccluded waterside lamp in each azimuth bin (RGB = world head position, A = intensity).
## `over_streets` is the same for all street lamps while `streets = true` (for wet paving lamp streaks without a mirror).
## Both are computed on a worker thread whenever the eye moves past `step_distance` (or 1 m for lamps).
## Where there are no worker threads (a browser), they are computed a part in each frame instead, see `parts`.

const Threads := preload("../threads.gd")
## Without the optional float-linear extension WebGL 2 samples a filtered RGF ring as black.
static var _format := Image.FORMAT_RGH if RenderingServer.get_current_rendering_method() == "gl_compatibility" else Image.FORMAT_RGF

## Azimuthal resolution of the skyline ring.
var round_size := 256:
	set(value):
		value = maxi(value, 1)
		if round_size == value: return
		close()
		round_size = value
		_rim.clear()
		_hides.clear()
		picture.set_image(Image.create(value, 1, false, _format))
## Azimuthal resolution of the waterside lamp ring.
var lamp_bins := 512:
	set(value):
		value = maxi(value, 1)
		if lamp_bins == value: return
		_cancel_lamps()
		lamp_bins = value
		_lamps_image = null
		lamps.set_image(Image.create(value, 1, false, Image.FORMAT_RGBAF))
## Azimuthal resolution of the wet-street lamp ring.
var street_bins := 256:
	set(value):
		value = maxi(value, 1)
		if street_bins == value: return
		_cancel_lamps()
		street_bins = value
		_streets_image = null
		over_streets.set_image(Image.create(value, 1, false, Image.FORMAT_RGBAF))
## Max distance (m) at which waterside lamps cast streaks, max distance (m) from water, and lamp intensity at 1 m.
var shines := 600.0:
	set(value):
		if shines == value: return
		_cancel_lamps()
		shines = value
var bank := 70.0
var lamp_power := 26.0:
	set(value):
		if lamp_power == value: return
		_cancel_lamps()
		lamp_power = value
## Max distance (m) for wet-street lamp streaks.
var down := 320.0:
	set(value):
		if down == value: return
		_cancel_lamps()
		down = value
## Max distance (m) for buildings in the skyline ring.
var reach := 1400.0:
	set(value):
		if reach == value: return
		close()
		reach = value
## Eye travel (m) before recomputing the skyline ring.
var step_distance := 10.0:
	set(value):
		if step_distance == value: return
		_cancel_lamps()
		step_distance = value
## Value in `lies` map representing water and buildings (matches Paving.LIES).
var water_code := 9
var house_code := 10:
	set(value):
		if house_code == value: return
		_cancel_lamps()
		house_code = value
## Default horizon slope and distance (m) where no building stands (e.g. trees on a far bank).
var trees := Vector2(0.012, 500.0):
	set(value):
		if trees == value: return
		close()
		trees = value
## Building height (m) that occludes street lamps behind it.
var hides_height := 7.5:
	set(value):
		if hides_height == value: return
		close()
		hides_height = value
## Assumed minimum height (m) of building footprints in `lies` for close line-of-sight checks.
var low_height := 6.0:
	set(value):
		if low_height == value: return
		_cancel_lamps()
		low_height = value
## When true, also update `over_streets` for wet streets without a live planar mirror.
var streets := false:
	set(value):
		if streets == value: return
		_cancel_lamps()
		streets = value
		if not streets and _streets_image:
			_streets_image = null
			over_streets.update(Image.create(street_bins, 1, false, Image.FORMAT_RGBAF))
## Into how many parts the work of one table is divided, one for each call of `step`. 1 leaves all of it to a worker thread.
var parts := 1 if OS.has_feature("threads") else 8:
	set(value):
		value = maxi(value, 1)
		if parts == value: return
		close()
		parts = value
## Eye travel (m) before recomputing the lamps in parts.
var lamp_distance := 2.5

var picture: ImageTexture
var lamps: ImageTexture
var over_streets: ImageTexture

var _walls := PackedFloat32Array()      # x0, z0, x1, z1, top: five floats per wall edge
var _stood := Vector3.INF
var _task := -1
var _out := []


# A queued callable must never retain this skyline: its destructor joins the queue.
class Land:
	var heads := PackedVector3Array()
	var lies := PackedByteArray()
	var across := 0
	var corner := Vector2.ZERO


class Lamps:
	var eye: Vector3
	var hides: PackedFloat32Array
	var land: Land
	var margin: float
	var power: float
	var low: float
	var house: int
	var rows := PackedVector4Array()
	var first := 0
	var street := false


var _land := Land.new()
var _loading: Land
var _all := PackedVector3Array()
var _hung := Vector3.INF
var _hanging := -1
var _seen: Array[Image] = [null, null]
var _lamps_image: Image
var _streets_image: Image
var _rim := PackedFloat32Array()
var _hides := PackedFloat32Array()
var _from := -1                         # the next wall edge of a ring in parts, or -1
var _middle := Vector2.ZERO
var _pass: Lamps


func _init() -> void:
	picture = ImageTexture.create_from_image(Image.create(round_size, 1, false, _format))
	lamps = ImageTexture.create_from_image(Image.create(lamp_bins, 1, false, Image.FORMAT_RGBAF))
	over_streets = ImageTexture.create_from_image(Image.create(street_bins, 1, false, Image.FORMAT_RGBAF))


## Load building wall segments from a JSON path (`buildings.json`) or directly from an Array of
## `{"top": float, "fronts": [[x0, z0, x1, z1], ...]}` records.
func open(buildings) -> void:
	close()
	_walls.clear()
	_rim = PackedFloat32Array()
	_hides = PackedFloat32Array()
	_land = Land.new()
	_all = PackedVector3Array()
	_lamps_image = null
	_streets_image = null
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(buildings)) if buildings is String else buildings
	for house: Dictionary in rows:
		if float(house.top) < 3.0:
			continue
		for edge: Array in house.fronts:
			_walls.append_array([float(edge[0]), float(edge[1]), float(edge[2]), float(edge[3]), float(house.top)])
	picture.set_image(Image.create(round_size, 1, false, _format))
	lamps.set_image(Image.create(lamp_bins, 1, false, Image.FORMAT_RGBAF))
	over_streets.set_image(Image.create(street_bins, 1, false, Image.FORMAT_RGBAF))


## Register street lamp head positions, a `lies` land-cover map (WebP path String or Image), and its `[x0, z0, width, height]` frame in metres.
func hang(heads: PackedVector3Array, lies_source, frame: Array) -> void:
	_cancel_lamps()
	if _lamps_image:
		_lamps_image = null
		lamps.update(Image.create(lamp_bins, 1, false, Image.FORMAT_RGBAF))
	if _streets_image:
		_streets_image = null
		over_streets.update(Image.create(street_bins, 1, false, Image.FORMAT_RGBAF))
	_all = heads
	_land = Land.new()
	var land := Land.new()
	var water_id := water_code
	var bank_m := bank
	var load_map := func() -> void:
		var what := Image.new()
		if lies_source is Image:
			what = lies_source.duplicate()
		elif what.load_webp_from_buffer(FileAccess.get_file_as_bytes(str(lies_source))) != OK:
			return
		what.convert(Image.FORMAT_R8)
		land.heads = _by_water(heads, what, frame, water_id, bank_m)
		land.across = what.get_width()
		land.corner = Vector2(float(frame[0]), float(frame[1]))
		land.lies = what.get_data()
	if lies_source is Image:
		load_map.call()
		_land = land
	else:
		_loading = land
		_hanging = WorkerThreadPool.add_task(load_map)


## Advance background jobs and start new ones when the eye moves. Pass `now = true` to finish synchronously (e.g. for captures).
func step(eye: Vector3, now := false) -> void:
	_houses(eye, now)
	_lamps(eye, now)


func _houses(eye: Vector3, now: bool) -> void:
	if parts > 1:
		_houses_in_parts(eye, now)
		return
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
	_task = WorkerThreadPool.add_task(func() -> void: _round(walls, Vector2(eye.x, eye.z), n, r, tr, hh, out, 0, walls.size()))
	if now:
		_take()


func _houses_in_parts(eye: Vector3, now: bool) -> void:
	if _from < 0 or now:
		if _from < 0 and eye.distance_to(_stood) < step_distance: return
		_stood = eye
		_middle = Vector2(eye.x, eye.z)
		_from = 0
	var end := _walls.size() if now else mini(_walls.size(), _from + ceili(_walls.size() / 5.0 / parts) * 5)
	if _from == 0: _out = []
	_round(_walls, _middle, round_size, reach, trees, hides_height, _out, _from, end)
	_from = end if end < _walls.size() else -1
	if _from < 0: _told()


## True if `way` (e.g. sun direction) clears the surrounding skyline ring from the eye.
func open_to(way: Vector3) -> bool:
	if _rim.is_empty():
		return true
	return way.y / maxf(Vector2(way.x, way.z).length(), 1e-3) > _rim[posmod(floori(Vector2(way.x, way.z).angle() / TAU * round_size), round_size) * 2]


static func _hidden(hides: PackedFloat32Array, eye: Vector3, at: Vector3, n: int, margin: float) -> bool:
	return hides.size() > 0 and hides[posmod(floori(Vector2(at.x - eye.x, at.z - eye.z).angle() / TAU * n), n)] < eye.distance_to(at) - margin


## True if a building hides `at` from `eye`.
func hidden(eye: Vector3, at: Vector3) -> bool:
	return _hidden(_hides, eye, at, round_size, step_distance) or _behind(eye, at, _land, low_height, house_code)


## Metres from `eye` along `way` (x, z; length 1) to the first house of the land-cover map, at most `far`.
## An eye inside a house looks out of it. From above `low_height` the houses are taken not to hide anything.
func sight(eye: Vector3, way: Vector2, far: float) -> float:
	if _land.lies.is_empty() or _land.across <= 0 or eye.y > low_height:
		return far
	var from := Vector2(eye.x, eye.z) - _land.corner
	var down_rows := _land.lies.size() / _land.across
	var out := false
	var s := 0.0
	while s < far:
		var p := from + way * s
		if p.x < 0.0 or p.y < 0.0 or p.x >= _land.across or p.y >= down_rows or _land.lies[int(p.y) * _land.across + int(p.x)] != house_code:
			out = true
		elif out:
			return s
		s += 1.5
	return far


static func _behind(eye: Vector3, at: Vector3, land: Land, low: float, house: int) -> bool:
	if land.lies.is_empty() or land.across <= 0:
		return false
	var from := Vector2(eye.x, eye.z) - land.corner
	var way := Vector2(at.x - eye.x, at.z - eye.z)
	var far := way.length()
	way /= maxf(far, 0.01)
	var end := minf(far - 2.0, INF if at.y <= low else far * (low - eye.y) / (at.y - eye.y))
	var down_rows := land.lies.size() / land.across
	var s := 1.0
	while s < end:
		var p := from + way * s
		if p.x >= 0.0 and p.y >= 0.0 and p.x < land.across and p.y < down_rows and land.lies[int(p.y) * land.across + int(p.x)] == house:
			return true
		s += 1.5
	return false


func _join_lamps() -> void:
	if _hanging < 0: return
	Threads.finish(_hanging)
	_hanging = -1
	if _loading:
		_land = _loading
		_loading = null


func _cancel_lamps() -> void:
	_join_lamps()
	_pass = null
	_seen = [null, null]
	_hung = Vector3.INF


func _publish() -> void:
	if _seen[0]:
		_lamps_image = _seen[0]
		lamps.update(_lamps_image)
	if _seen[1]:
		_streets_image = _seen[1]
		over_streets.update(_streets_image)
	_seen = [null, null]


func _lamps(eye: Vector3, now: bool) -> void:
	if _hanging >= 0:
		if not now and not WorkerThreadPool.is_task_completed(_hanging): return
		_join_lamps()
		_publish()
	if _land.heads.is_empty() and (not streets or _all.is_empty()): return
	if _pass:
		if not now:
			_next_lamps()
			return
		_cancel_lamps()
	# Wait for pending slices before starting a new pass. Finish an existing one even in continuous motion.
	if _from >= 0 or _rim.is_empty() or eye.distance_to(_hung) < (lamp_distance if parts > 1 and not now else 1.0): return
	_hung = eye
	var work := Lamps.new()
	work.eye = eye
	work.hides = _hides
	work.land = _land
	work.margin = step_distance
	work.power = lamp_power
	work.low = low_height
	work.house = house_code
	if parts > 1:
		_pass = work
		work.street = _land.heads.is_empty()
		_next_lamps()
		while now and _pass: _next_lamps()
		return
	var heads := _land.heads
	var all := _all if streets else PackedVector3Array()
	var lb := lamp_bins
	var sb := street_bins
	var sh := shines
	var dn := down
	var out := _seen
	_hanging = WorkerThreadPool.add_task(func() -> void:
		if heads.size():
			out[0] = _brightest(work, heads, lb, sh, 0.12, 0, heads.size())
		if all.size():
			out[1] = _brightest(work, all, sb, dn, 0.6, 0, all.size()))
	if now:
		_join_lamps()
		_publish()


# Divide the input, not the bins. Keep the original order even when every lamp is in one direction.
func _next_lamps() -> void:
	var street := _pass.street
	var heads := _all if street else _land.heads
	var end := mini(heads.size(), _pass.first + ceili(float(heads.size()) / parts))
	_seen[int(street)] = _brightest(_pass, heads, street_bins if street else lamp_bins, down if street else shines, 0.6 if street else 0.12, _pass.first, end)
	if end < heads.size():
		_pass.first = end
		return
	if not street and streets and not _all.is_empty():
		_pass.street = true
		_pass.first = 0
		return
	_pass = null
	_publish()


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


static func _brightest(work: Lamps, heads: PackedVector3Array, many: int, max_dist: float, least: float, first: int, end: int) -> Image:
	var eye := work.eye
	var rows := work.rows
	work.rows = PackedVector4Array()
	if first == 0:
		rows = PackedVector4Array()
		rows.resize(many)
	for j in range(first, end):
		var head := heads[j]
		var far := eye.distance_to(head)
		if far > max_dist:
			continue
		var i := posmod(floori(Vector2(head.x - eye.x, head.z - eye.z).angle() / TAU * many), many)
		var power := work.power * smoothstep(max_dist, max_dist * 0.7, far) * lerpf(least, 1.0, fposmod(head.x * 0.37 + head.z * 0.73, 1.0))
		if rows[i].w > 0.0 and eye.distance_to(Vector3(rows[i].x, rows[i].y, rows[i].z)) <= far: continue
		if _hidden(work.hides, eye, head, work.hides.size(), work.margin) or _behind(eye, head, work.land, work.low, work.house):
			continue
		rows[i] = Vector4(head.x, head.y, head.z, power)
	if end < heads.size():
		work.rows = rows
		return null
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
		Threads.finish(_task)
		_task = -1
	_from = -1
	_stood = Vector3.INF
	_out = []
	_cancel_lamps()


func _notification(what: int) -> void:
	# A dying RefCounted cannot call an instance method here.
	if what == NOTIFICATION_PREDELETE:
		if _task >= 0: Threads.finish(_task)
		if _hanging >= 0: Threads.finish(_hanging)


func _take() -> void:
	Threads.finish(_task)
	_task = -1
	_told()


func _told() -> void:
	_rim = _out[0]
	_hides = _out[1]
	_hung = Vector3.INF
	var image := Image.create_from_data(round_size, 1, false, Image.FORMAT_RGF, _rim.to_byte_array())
	image.convert(_format)
	picture.update(image)


static func _round(walls: PackedFloat32Array, eye: Vector2, n: int, max_dist: float, fallback: Vector2, hides_h: float, out: Array, first: int, end: int) -> void:
	var hides := PackedFloat32Array()
	var up := PackedFloat32Array()
	if first == 0:
		hides.resize(n)
		hides.fill(max_dist)
		up.resize(n * 2)
		for i: int in n:
			up[i * 2] = fallback.x
			up[i * 2 + 1] = fallback.y
	else:
		up = out[0]
		hides = out[1]
		out.clear()
	for i: int in range(first, end, 5):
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
	out.assign([up, hides])

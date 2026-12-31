extends Node3D
## The air of the California coast over Atum World's light rig: a marine layer that comes in at night, stands off the coast by noon and turns gold in the evening, moving cloud, and haze by place and hour.
##
##   var air := PacificLight.new()
##   rig.setup(PacificLight.profile())
##   add_child(air)
##   air.setup(rig)
##   air.tell(where, clock.hour, camera.global_position.y, journey.day, clock.declination)   # before rig.update_light() and rig.update_sky(), at the pace at which the clock already asks for them
##   air.follow(dt, camera.global_position, where)                                            # every frame
##
## `where` is latitude and longitude: place() reads them out of a stretch's row or a town's plan. data/story/pacific_light.json has the coast and its places. docs/pacific-light.md has sources, costs and limits.

const DATA := "res://data/story/pacific_light.json"
const DECKS := "res://story/skies/"
const Veil := preload("pacific_veil.gdshader")
## The game's eye sees every layer. Mirrors and the light probe see only theirs. A camera with a mask of its own needs this one in it.
const LAYER := 1 << 16
const NORTH := 111132.0
const EAST := 111320.0
## Metres of shore to either side of the nearest point that say which way inland is.
const AROUND := 5000.0
## Off the coast the layer retreats by shares of this.
const OFFING := 5000.0
## The map of the lumps repeats after so many metres in both its sizes, which keeps its numbers small: 73 times 1900, 19 times 7300.
const TILE := 138700.0

var rig: Node3D
var data := {}
## What the last tell() came to.
var now := {}
## Height of still water in the world: mean sea level in NAVD88, as in place.json.
var sea := 0.9
## False leaves the rig's own haze and clouds: the cheap way.
var veiled := true:
	set(on):
		veiled = on
		_show()

var _veil: MeshInstance3D
var _air := ShaderMaterial.new()
var _line := PackedVector2Array()
var _along := PackedFloat32Array()
var _stations := []
var _shore := Vector4(1, 0, 0, 0)
var _asked := Vector2.INF
var _drift := Vector2.ZERO
var _drawn := {}


## For rig.setup(). The clear air stays what the road was matched to.
static func profile() -> Dictionary:
	return {
		"atmosphere": {"aerosol_depth": 0.06, "mie_anisotropy": 0.72},
		# A camera pointed at a low sun keeps its colour.
		"glow_meter": 0.12,
		# The glare round a low sun was half the picture: this and the anisotropy above.
		"sun_disc": 22.0,
		"cloud_height": 2100.0, "cloud_wind": Vector2(9.0, 4.0), "cloud_life": 190.0, "cloud_amount": 0.3,
		"high_height": 8500.0, "high_wind": Vector2(24.0, 7.0), "high_life": 320.0, "high_amount": 0.6,
	}


## Latitude and longitude of a point in a stretch (a row of road.json, `box` around its zero) or a town (its plan has `latitude` and `longitude` of its zero). `at` is in its own metres.
static func place(row: Dictionary, at := Vector3.ZERO) -> Vector2:
	var zero := Vector2.INF
	if row.has("latitude") and row.has("longitude"): zero = Vector2(row.latitude, row.longitude)
	elif row.get("box") is Array and row.box.size() == 4: zero = Vector2((float(row.box[0]) + float(row.box[2])) * 0.5, (float(row.box[1]) + float(row.box[3])) * 0.5)
	if not zero.is_finite(): return zero
	return zero + Vector2(-at.z / NORTH, at.x / (EAST * cos(deg_to_rad(zero.x))))


## The day of the year with that declination, the earlier of the two: 20 degrees is 21 May.
static func day_of(declination: float) -> float:
	return 172.0 - acos(clampf(declination / 23.44, -1.0, 1.0)) / TAU * 365.0


static func load_data(path := DATA) -> Dictionary:
	var got = JSON.parse_string(FileAccess.get_file_as_string(path))
	return got if got is Dictionary else {}


func setup(over: Node3D, from := {}) -> bool:
	rig = over
	if not read(from if from else load_data()):
		push_error("No air for this coast in " + DATA)
		return false
	if ResourceLoader.exists(DECKS + "low.webp") and ResourceLoader.exists(DECKS + "high.webp"):
		rig.set_clouds(load(DECKS + "low.webp"), load(DECKS + "high.webp"))
	else: push_warning("The sky has no clouds: " + DECKS)
	_air.shader = Veil
	# Before glass and leaves, which stand in front of it.
	_air.render_priority = Material.RENDER_PRIORITY_MIN
	_air.set_shader_parameter("lumps", _lumps())
	rig.bind(_air)
	var sheet := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(3, -1, 0), Vector3(-1, 3, 0)])
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_veil = MeshInstance3D.new()
	_veil.mesh = sheet
	_veil.material_override = _air
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_veil.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_veil.custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6)
	_veil.layers = LAYER
	add_child(_veil)
	_show()
	return true


## The coast and its places, without anything drawn.
func read(from: Dictionary) -> bool:
	data = from
	_line.clear()
	_along.clear()
	_stations.clear()
	_asked = Vector2.INF
	if int(data.get("version", 0)) != 1 or data.get("coast", []).size() < 2 or data.get("stations", []).is_empty(): return false
	var gone := 0.0
	for row in data.coast:
		var p := Vector2(row[0], row[1])
		if _line: gone += _metres(_line[-1], p).length()
		_line.append(p)
		_along.append(gone)
	for one: Dictionary in data.stations:
		var row := one.duplicate()
		row.s = _nearest(Vector2(one.at[0], one.at[1])).s
		_stations.append(row)
	_stations.sort_custom(func(a, b): return a.s < b.s)
	return true


# East and south from one point to another.
static func _metres(from: Vector2, to: Vector2) -> Vector2:
	return Vector2((to.y - from.y) * EAST * cos(deg_to_rad((from.x + to.x) * 0.5)), (from.x - to.x) * NORTH)


func _nearest(where: Vector2) -> Dictionary:
	var scale := Vector2(EAST * cos(deg_to_rad(where.x)), -NORTH)
	var best := INF
	var out := {}
	var a := Vector2((_line[0].y - where.y) * scale.x, (_line[0].x - where.x) * scale.y)
	for i in range(1, _line.size()):
		var b := Vector2((_line[i].y - where.y) * scale.x, (_line[i].x - where.x) * scale.y)
		var way := b - a
		var t := clampf(-a.dot(way) / maxf(way.length_squared(), 1e-6), 0.0, 1.0)
		var away := (a + way * t).length_squared()
		if away < best:
			best = away
			out = {"s": lerpf(_along[i - 1], _along[i], t), "away": away}
		a = b
	out.away = sqrt(out.away)
	return out


# The point `s` metres down the coast.
func _point(s: float) -> Vector2:
	var i := clampi(_along.bsearch(s), 1, _line.size() - 1)
	return _line[i - 1].lerp(_line[i], clampf((s - _along[i - 1]) / maxf(_along[i] - _along[i - 1], 1e-3), 0.0, 1.0))


## The shore as a straight line near there: x and y the way inland (east, south), z the metres inland, w how far down the coast that is.
func shore_at(where: Vector2) -> Vector4:
	var near := _nearest(where)
	var way := _metres(_point(near.s - AROUND), _point(near.s + AROUND)).normalized()
	# The sea is on the right hand of whoever goes south.
	var inland := Vector2(way.y, -way.x)
	var middle := Vector2.ZERO
	for k in 5: middle += _metres(where, _point(near.s + (k - 2) * AROUND * 0.4)) * 0.2
	return Vector4(inland.x, inland.y, -middle.dot(inland), near.s)


# What two rows have between them. Words stay the first one's.
static func _between(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for key: String in a:
		if a[key] is float or a[key] is int: out[key] = lerpf(a[key], b.get(key, a[key]), t)
	out.wind = Vector2(a.wind[0], a.wind[1]).lerp(Vector2(b.wind[0], b.wind[1]), t)
	return out


func _station(s: float) -> Dictionary:
	for i in range(1, _stations.size()):
		if s < _stations[i].s: return _between(_stations[i - 1], _stations[i], smoothstep(_stations[i - 1].s, _stations[i].s, s))
	return _between(_stations[-1], _stations[-1], 0.0)


# The row of the day at an hour, round midnight.
func _hour(hour: float) -> PackedFloat32Array:
	var rows: Array = data.day.rows
	hour = fposmod(hour, 24.0)
	for i in rows.size():
		var next: Array = rows[(i + 1) % rows.size()]
		var end := float(next[0]) + (24.0 if i == rows.size() - 1 else 0.0)
		if hour >= rows[i][0] and hour <= end:
			var t := smoothstep(0.0, 1.0, (hour - rows[i][0]) / maxf(end - rows[i][0], 1e-3))
			return PackedFloat32Array([lerpf(rows[i][1], next[1], t), lerpf(rows[i][2], next[2], t), lerpf(rows[i][3], next[3], t), lerpf(rows[i][4], next[4], t)])
	return PackedFloat32Array([rows[0][1], rows[0][2], rows[0][3], rows[0][4]])


## What the air is like there and then. Touches nothing. `height` is the eye above the sea, `day` the day of the trip: no two are alike, and each is the same again.
func reading(where: Vector2, hour: float, height: float, day := 1, declination := 20.0) -> Dictionary:
	var shore := shore_at(where)
	var of := _station(shore.w)
	var by := _hour(hour)
	var away := absf(day_of(declination) - float(of.peak))
	var season := lerpf(1.0, float(data.off_season), smoothstep(45.0, 130.0, minf(away, 365.0 - away)))
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(day * 7919)
	dice.randi()
	var luck := dice.randf_range(0.82, 1.1)
	var lift := dice.randf_range(-22.0, 30.0)
	var wisps := dice.randf_range(0.5, 1.25)
	var amount := clampf(by[0] * float(of.share) * season * luck, 0.0, 1.0)
	# As it burns off, its foot rises.
	var base := float(of.base) + 70.0 * (1.0 - by[0]) * smoothstep(-0.2, 0.2, by[1])
	var top := maxf(float(of.top) + lift - 40.0 * (1.0 - by[0]), base + 60.0)
	var reach := (float(of.reach) if by[1] >= 0.0 else OFFING) * by[1]
	# Above the layer the air is dry and clear.
	var above := smoothstep(top, top + 260.0, height)
	var inside := (1.0 - smoothstep(-1300.0, 1300.0, shore.z - reach)) * amount
	return {
		"shore": shore, "wind": of.wind, "amount": amount, "base": base, "top": top, "reach": reach,
		"thick": float(of.thick) * smoothstep(0.05, 0.75, amount), "inside": inside,
		"haze": clampf(by[2] * float(of.haze) * lerpf(0.75, 1.0, season) * lerpf(1.0, 0.35, above), 0.0, 1.0),
		# What the layer above the eye leaves of the sun, as a mean over its lumps.
		"overhead": inside * clampf((top - maxf(height, base)) / maxf(top - base, 1.0), 0.0, 1.0),
		"low": clampf(float(of.low) * lerpf(1.35, 1.0, season) * wisps, 0.0, 1.0),
		"high": clampf(float(of.high) * wisps * by[3], 0.0, 1.0),
	}


## Sets what the rig is told. The caller then calls rig.update_light() and rig.update_sky(), as it does for the sun: nothing here asks for either.
func tell(where: Vector2, hour: float, height: float, day := 1, declination := 20.0) -> Dictionary:
	if not where.is_finite() or _line.is_empty(): return now
	now = reading(where, hour, height - sea, day, declination)
	# In steps, so that a hill climbed does not draw the sky's table again.
	rig.haze = snappedf(now.haze, 0.02)
	rig.sun_access = snappedf(1.0 - 0.55 * now.overhead, 0.02)
	rig.cover = 0.0
	rig.profile.cloud_amount = now.low
	rig.profile.high_amount = now.high
	return now


## The wind, and where the layer lies as seen from here. `where` as for tell().
func follow(dt: float, eye: Vector3, where: Vector2) -> void:
	if rig == null or _veil == null or now.is_empty(): return
	rig.time += dt
	RenderingServer.global_shader_parameter_set(rig.CLOCK, rig.time)
	_drift = (_drift + Vector2(now.wind) * dt).posmod(TILE)
	if not _veil.visible or not where.is_finite(): return
	# A bend of the coast turns it slowly. Somebody who has jumped finds it as it is.
	if not _asked.is_finite() or _metres(_asked, where).length() > 150.0:
		var leapt := not _asked.is_finite() or _metres(_asked, where).length() > 3000.0
		_asked = where
		now.shore = shore_at(where)
		if leapt: _shore = now.shore
	var inland := Vector2(_shore.x, _shore.y).slerp(Vector2(now.shore.x, now.shore.y), 1.0 - exp(-0.4 * dt)).normalized()
	_shore = Vector4(inland.x, inland.y, lerpf(_shore.z, now.shore.z, 1.0 - exp(-0.4 * dt)), now.shore.w)
	# The lumps lie on the map of the country: a world whose zero moves along takes none of them with it.
	var here := _metres(_line[0], where)
	here.x = (where.y - _line[0].y) * EAST * cos(deg_to_rad(36.0))
	var ease := 1.0 if _drawn.is_empty() else 1.0 - exp(-0.8 * dt)
	for key: String in ["base", "top", "reach", "thick"]: _drawn[key] = lerpf(_drawn.get(key, now[key]), now[key], ease)
	_air.set_shader_parameter("shore", Vector4(_shore.x, _shore.y, _shore.z, _drawn.reach))
	_air.set_shader_parameter("anchor", (here - Vector2(eye.x, eye.z) - _drift).posmod(TILE))
	_air.set_shader_parameter("heights", Vector4(sea, _drawn.base, _drawn.top, 14.0 + 0.05 * _drawn.top))
	_air.set_shader_parameter("thick", _drawn.thick)
	_air.set_shader_parameter("sky_light", rig.sky_light())
	# What reaches its head, not the eye below it.
	_air.set_shader_parameter("sun_light", rig.sun_light() / maxf(rig.sun_access, 0.05))


## After a jump or behind a curtain: nothing glides over from where one was.
func settle() -> void:
	_asked = Vector2.INF
	_drawn.clear()


func _show() -> void:
	if _veil: _veil.visible = veiled


static func _lumps() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 36
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.016
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.48
	var image := noise.get_seamless_image(256, 256)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

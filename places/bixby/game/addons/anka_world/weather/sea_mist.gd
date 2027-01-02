extends Node3D
## Coastal sea mist / marine layer over Atum World's light_rig.gd and weather/.
##
## Draws a low bank of cloud or mist lying over the sea and reaching ashore, with height,
## thickness (or Koschmieder visibility), wind and solar hour as settings, in both Forward+
## and Compatibility (WebGL 2). Composes with existing weather overcast/rain (`rig.cover`),
## baseline haze and terrain sun occlusion instead of overwriting them.
##
## Two ways to drive it:
##
## 1. Direct settings (no coastline file needed):
##      var mist := preload("res://addons/anka_world/weather/sea_mist.gd").new()
##      add_child(mist)
##      mist.setup(rig)
##      mist.base = 0.0; mist.top = 220.0; mist.visibility = 900.0
##      mist.wind = Vector2(4.5, 2.0); mist.inland_dir = Vector2(1.0, 0.0); mist.reach = 1500.0
##      mist.tell_local(camera.global_position, clock.hour, base_haze, terrain_sun_access)
##      rig.update_light(); rig.update_sky()
##      mist.follow(dt, camera.global_position)
##
## 2. Coastline + climate stations data (for multi-region coastal drives):
##      mist.setup(rig, coast_data)                       # or mist.read_coast(coast_data)
##      mist.tell(where_latlon, clock.hour, camera.global_position.y, day, clock.declination, base_haze, terrain_sun_access)
##      rig.update_light(); rig.update_sky()
##      mist.follow(dt, camera.global_position, where_latlon)
##
## Published references for default marine-layer scales:
## - WMO Meteorological Optical Range (Koschmieder 1924, 5% contrast): V = ln(20) / sigma ~= 2.9957 / sigma.
##   WMO Mist: V = 1,000..5,000 m (sigma = 0.0006..0.0030 m^-1); WMO Fog: V < 1,000 m (sigma > 0.0030 m^-1).
## - Coastal marine boundary layer heights & diurnal cycle: NOAA/USGS Torregrosa et al. (2016)
##   and Clemesha et al. (2016, doi:10.1002/2015GL067081): stratus top typically 200..600 m along cool
##   upwelling coasts (base 0 m for surface fog, 50..250 m for lifted stratus), advancing ashore overnight
##   and retreating offshore toward midday.

const VEIL := preload("sea_mist.gdshader")
## Default render layer: seen by standard cameras (all layers), skipped by reflection probes & environment/field.gd.
const LAYER := 1 << 16
## Metres per degree of latitude and equatorial longitude.
const NORTH := 111132.0
const EAST := 111320.0
## Koschmieder 5% contrast constant: ln(20) = 2.99573227.
const KOSCHMIEDER := 2.99573227
## Repeat span of the billow noise map (73 * 1900 = 19 * 7300) to keep coordinates bounded.
const TILE := 138700.0
## Metres of coastline fitted to each side of the nearest shore point.
const DEFAULT_AROUND := 5000.0
## Default diurnal profile: [solar_hour, layer_share, reach_share, haze_share, high_cloud_share].
## Negative reach_share means the bank retreats offshore by reach_share * offing.
const DEFAULT_DIURNAL := [
	[0.0, 0.85, 0.70, 0.34, 0.60],
	[4.5, 1.00, 1.00, 0.42, 0.90],
	[6.5, 1.00, 1.00, 0.44, 1.00],
	[8.0, 0.90, 0.75, 0.40, 0.80],
	[9.5, 0.68, 0.20, 0.32, 0.60],
	[11.0, 0.50, -0.35, 0.22, 0.50],
	[13.0, 0.42, -0.80, 0.15, 0.45],
	[15.5, 0.46, -0.90, 0.12, 0.60],
	[17.5, 0.60, -0.70, 0.13, 1.10],
	[18.8, 0.70, -0.45, 0.14, 1.50],
	[20.0, 0.80, 0.05, 0.18, 1.30],
	[22.0, 0.84, 0.50, 0.30, 0.70],
]

var rig: Node3D
## Coastline + stations dictionary if loaded via read_coast().
var data := {}
## Result of the most recent tell() or tell_local() call.
var now := {}
## Reason the last read_coast() returned false, empty on success.
var why := ""

## World Y of mean sea level (metres).
var sea_level := 0.0
## Direct-mode layer foot and top above sea_level (metres).
var base := 0.0
var top := 220.0
## Direct-mode optical extinction inside the bank (m^-1). 0.0030 ~= 1 km visibility (WMO fog/mist boundary).
var thickness := 0.0032
## Direct-mode wind over world XZ (m/s).
var wind := Vector2(4.5, 2.0)
## Direct-mode unit vector in world XZ pointing inland from the sea.
var inland_dir := Vector2(1.0, 0.0)
## Direct-mode signed position of the shoreline along inland_dir (metres).
## An eye at XZ has signed inland distance = dot(eye.xz, inland_dir) - shore_line.
var shore_line := 0.0
## Direct-mode inland reach at peak (metres; negative puts the bank offshore).
var reach := 1500.0
## Direct-mode peak haze added to rig.haze (0..1).
var haze := 0.45
## Offshore retreat scale (metres) when diurnal reach_share < 0.
var offing := 5000.0
## Half-width (metres) of the ragged inland edge transition.
var edge_width := 1300.0
## Spatial scale of cloud billows (1.0 = regional coast; lower for compact scenes).
var lump_scale := 1.0
## Metres in front of the eye kept clear so near roads and signs stay readable.
var clear_distance := 60.0
## Share of direct sunlight dimmed when standing below a full-thickness overhead layer.
var sun_dim := 0.55
## When true in direct mode, hour modulates thickness, base lift, top, reach and haze using diurnal_rows.
## When false in direct mode, base, top, thickness, reach and haze are applied directly.
var use_diurnal := true
## Diurnal curve rows: [[hour, amount, reach_share, haze_share, high_share], ...].
var diurnal_rows: Array = DEFAULT_DIURNAL
## When true, coastline stations also set rig.profile.cloud_amount and high_amount (never overrides rig.cover).
var drive_clouds := false
## Coastline tangent fit half-length in metres.
var shore_fit := DEFAULT_AROUND
## Render layer mask for the fullscreen mist triangle.
var layer_mask := LAYER:
	set(mask):
		layer_mask = mask
		if _veil: _veil.layers = mask
## False hides the depth-reading mist triangle (no WebGL depth copy) while keeping rig haze and sun dimming.
var veiled := true:
	set(on):
		veiled = on
		_show()

## Convenience accessor: Meteorological Optical Range (metres) for direct-mode `thickness`.
var visibility: float:
	get:
		return visibility_for_extinction(thickness)
	set(v):
		thickness = extinction_for_visibility(v)

var _veil: MeshInstance3D
var _air := ShaderMaterial.new()
var _line := PackedVector2Array()
var _along := PackedFloat32Array()
var _stations := []
var _sea_sign := 1.0
var _ref_cos := 1.0
var _shore := Vector4(1.0, 0.0, 0.0, 0.0)
var _asked := Vector2.INF
var _drift := Vector2.ZERO
var _drawn := {}
static var _shared_lumps: ImageTexture = null


## Extinction coefficient sigma (m^-1) for a WMO Meteorological Optical Range V (metres).
static func extinction_for_visibility(vis_metres: float) -> float:
	if vis_metres <= 0.0 or not is_finite(vis_metres): return 0.0
	return KOSCHMIEDER / maxf(vis_metres, 1.0)


## WMO Meteorological Optical Range V (metres) for an extinction coefficient sigma (m^-1).
static func visibility_for_extinction(sigma: float) -> float:
	if sigma <= 1e-9: return INF
	return KOSCHMIEDER / sigma


## Suggested light_rig.gd overrides for coastal scenes with low sun glare over water/mist.
static func coastal_profile() -> Dictionary:
	return {
		"atmosphere": {"aerosol_depth": 0.06, "mie_anisotropy": 0.72},
		"glow_meter": 0.12,
		"sun_disc": 22.0,
		"cloud_height": 2100.0, "cloud_wind": Vector2(9.0, 4.0), "cloud_life": 190.0, "cloud_amount": 0.3,
		"high_height": 8500.0, "high_wind": Vector2(24.0, 7.0), "high_life": 320.0, "high_amount": 0.6,
	}


## Latitude and longitude of a point in a stretch (`box` [s, w, n, e]) or town plan (`latitude`, `longitude`).
static func place(row: Dictionary, at := Vector3.ZERO) -> Vector2:
	var zero := Vector2.INF
	if row.has("latitude") and row.has("longitude"):
		zero = Vector2(float(row.latitude), float(row.longitude))
	elif row.get("box") is Array and row.box.size() == 4:
		zero = Vector2((float(row.box[0]) + float(row.box[2])) * 0.5, (float(row.box[1]) + float(row.box[3])) * 0.5)
	if not zero.is_finite(): return zero
	var cos_lat := maxf(cos(deg_to_rad(zero.x)), 0.05)
	return zero + Vector2(-at.z / NORTH, at.x / (EAST * cos_lat))


## Earlier day of the year matching a solar declination in degrees (e.g. +20 deg ~= day 141, 21 May).
static func day_of(declination: float) -> float:
	return 172.0 - acos(clampf(declination / 23.44, -1.0, 1.0)) / TAU * 365.0


## Attaches the sea mist triangle to `over` (a lighting/light_rig.gd node).
## Pass `coast_data` (Dictionary) to enable geographic coastline + stations mode immediately;
## omit or pass `{}` to use direct settings mode.
func setup(over: Node3D, coast_data := {}) -> bool:
	rig = over
	if not coast_data.is_empty():
		if not read_coast(coast_data):
			return false
		drive_clouds = true
	if _veil == null:
		_air.shader = VEIL
		# Draw before transparent glass and leaves so they sit in front of the mist.
		_air.render_priority = Material.RENDER_PRIORITY_MIN
		_air.set_shader_parameter("anka_mist_lumps", _lumps())
		var sheet := ArrayMesh.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(3, -1, 0), Vector3(-1, 3, 0)])
		sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_veil = MeshInstance3D.new()
		_veil.name = "sea_mist_veil"
		_veil.mesh = sheet
		_veil.material_override = _air
		_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_veil.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_veil.custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6)
		_veil.layers = layer_mask
		add_child(_veil)
	if rig != null and rig.has_method("bind"):
		rig.bind(_air)
	_show()
	return true


## Loads a coastline polyline and climate stations without touching the scene.
## Expected keys: `version` (1), `coast` (array of [lat, lon] pairs, >= 2), `stations` (array of dicts, >= 1).
## Optional: `day.rows`, `off_season` (default 0.4), `sea_side` ("right" default, or "left").
func read_coast(from: Dictionary) -> bool:
	why = ""
	data = from
	_line.clear()
	_along.clear()
	_stations.clear()
	_asked = Vector2.INF
	if int(data.get("version", 0)) != 1 or not data.get("coast") is Array or data.coast.size() < 2:
		why = "Sea mist coast data requires version=1 and >= 2 coast points"
		return false
	if not data.get("stations") is Array or data.stations.is_empty():
		why = "Sea mist coast data requires at least one station"
		return false
	_sea_sign = -1.0 if str(data.get("sea_side", "right")) == "left" else 1.0
	var gone := 0.0
	var lat_sum := 0.0
	for row in data.coast:
		var p := Vector2(float(row[0]), float(row[1]))
		if not _line.is_empty():
			gone += _metres(_line[-1], p).length()
		_line.append(p)
		_along.append(gone)
		lat_sum += p.x
	_ref_cos = maxf(cos(deg_to_rad(lat_sum / float(_line.size()))), 0.05)
	for one: Dictionary in data.stations:
		var row := one.duplicate(true)
		row.s = _nearest(Vector2(float(one.at[0]), float(one.at[1]))).s
		_stations.append(row)
	_stations.sort_custom(func(a, b): return a.s < b.s)
	if data.get("day") is Dictionary and data.day.get("rows") is Array and not data.day.rows.is_empty():
		diurnal_rows = data.day.rows
	return true


## True when a geographic coastline has been loaded via read_coast().
func has_coast() -> bool:
	return _line.size() >= 2 and not _stations.is_empty()


## East (+X) and south (+Z) metres from one lat/lon point to another.
static func _metres(from: Vector2, to: Vector2) -> Vector2:
	var cos_mid := maxf(cos(deg_to_rad((from.x + to.x) * 0.5)), 0.05)
	return Vector2((to.y - from.y) * EAST * cos_mid, (from.x - to.x) * NORTH)


func _nearest(where: Vector2) -> Dictionary:
	var scale := Vector2(EAST * maxf(cos(deg_to_rad(where.x)), 0.05), -NORTH)
	var best := INF
	var out := {"s": 0.0, "away": 0.0}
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


func _point(s: float) -> Vector2:
	var i := clampi(_along.bsearch(s), 1, _line.size() - 1)
	return _line[i - 1].lerp(_line[i], clampf((s - _along[i - 1]) / maxf(_along[i] - _along[i - 1], 1e-3), 0.0, 1.0))


## Local straight-line shore approximation: xy = unit inland (east, south), z = metres inland, w = distance along coast.
func shore_at(where: Vector2) -> Vector4:
	var near := _nearest(where)
	var way := _metres(_point(near.s - shore_fit), _point(near.s + shore_fit))
	if way.length_squared() < 1e-6:
		return Vector4(1.0, 0.0, 0.0, near.s)
	way = way.normalized()
	# With sea on the right of the coastline direction, inland is rotated left: (way.y, -way.x).
	var inland := Vector2(way.y, -way.x) * _sea_sign
	var middle := Vector2.ZERO
	for k in 5:
		middle += _metres(where, _point(near.s + (k - 2) * shore_fit * 0.4)) * 0.2
	return Vector4(inland.x, inland.y, -middle.dot(inland), near.s)


static func _between(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for key: String in a:
		if a[key] is float or a[key] is int:
			out[key] = lerpf(float(a[key]), float(b.get(key, a[key])), t)
	var wa: Array = a.get("wind", [4.0, 0.0])
	var wb: Array = b.get("wind", wa)
	out.wind = Vector2(float(wa[0]), float(wa[1])).lerp(Vector2(float(wb[0]), float(wb[1])), t)
	return out


func _station(s: float) -> Dictionary:
	for i in range(1, _stations.size()):
		if s < _stations[i].s:
			return _between(_stations[i - 1], _stations[i], smoothstep(_stations[i - 1].s, _stations[i].s, s))
	return _between(_stations[-1], _stations[-1], 0.0)


func _hour_curve(hour: float) -> PackedFloat32Array:
	var rows: Array = diurnal_rows if not diurnal_rows.is_empty() else DEFAULT_DIURNAL
	hour = fposmod(hour, 24.0)
	for i in rows.size():
		var next: Array = rows[(i + 1) % rows.size()]
		var end := float(next[0]) + (24.0 if i == rows.size() - 1 else 0.0)
		if hour >= float(rows[i][0]) and hour <= end:
			var t := smoothstep(0.0, 1.0, (hour - float(rows[i][0])) / maxf(end - float(rows[i][0]), 1e-3))
			return PackedFloat32Array([
				lerpf(float(rows[i][1]), float(next[1]), t),
				lerpf(float(rows[i][2]), float(next[2]), t),
				lerpf(float(rows[i][3]), float(next[3]), t),
				lerpf(float(rows[i][4]), float(next[4]), t),
			])
	return PackedFloat32Array([float(rows[0][1]), float(rows[0][2]), float(rows[0][3]), float(rows[0][4])])


## Pure geographic reading at lat/lon `where`, solar `hour` (0..24), `height` above sea_level (metres).
## Touches nothing on the rig or shader.
func reading(where: Vector2, hour: float, height: float, day := 1, declination := 20.0) -> Dictionary:
	var shore := shore_at(where)
	var of := _station(shore.w)
	var by := _hour_curve(hour)
	var away := absf(day_of(declination) - float(of.get("peak", 185.0)))
	var off_season := float(data.get("off_season", 0.4))
	var season := lerpf(1.0, off_season, smoothstep(45.0, 130.0, minf(away, 365.0 - away)))
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(day * 7919)
	dice.randi()
	var luck := dice.randf_range(0.82, 1.1)
	var lift := dice.randf_range(-22.0, 30.0)
	var wisps := dice.randf_range(0.5, 1.25)
	var amount := clampf(by[0] * float(of.get("share", 0.8)) * season * luck, 0.0, 1.0)
	# As the layer burns off, its foot lifts off the surface.
	var foot := float(of.get("base", 0.0)) + 70.0 * (1.0 - by[0]) * smoothstep(-0.2, 0.2, by[1])
	var head := maxf(float(of.get("top", 260.0)) + lift - 40.0 * (1.0 - by[0]), foot + 60.0)
	var cur_reach := (float(of.get("reach", 2000.0)) if by[1] >= 0.0 else offing) * by[1]
	var above := smoothstep(head, head + 260.0, height)
	var inside := (1.0 - smoothstep(-edge_width, edge_width, shore.z - cur_reach)) * amount
	var cur_thick := float(of.get("thick", 0.0032)) * smoothstep(0.05, 0.75, amount)
	return {
		"shore": shore,
		"wind": of.wind,
		"amount": amount,
		"base": foot,
		"top": head,
		"reach": cur_reach,
		"thick": cur_thick,
		"visibility": visibility_for_extinction(cur_thick),
		"inside": inside,
		"haze": clampf(by[2] * float(of.get("haze", 1.0)) * lerpf(0.75, 1.0, season) * lerpf(1.0, 0.35, above), 0.0, 1.0),
		"overhead": inside * clampf((head - maxf(height, foot)) / maxf(head - foot, 1.0), 0.0, 1.0),
		"low": clampf(float(of.get("low", 0.1)) * lerpf(1.35, 1.0, season) * wisps, 0.0, 1.0),
		"high": clampf(float(of.get("high", 0.3)) * wisps * by[3], 0.0, 1.0),
	}


## Pure direct-mode reading from the node's own settings (base, top, thickness, wind, inland_dir, shore_line, reach, hour).
func reading_local(eye: Vector3, hour: float) -> Dictionary:
	var dir := inland_dir.normalized() if inland_dir.length_squared() > 1e-6 else Vector2(1.0, 0.0)
	var inland_m := Vector2(eye.x, eye.z).dot(dir) - shore_line
	var shore := Vector4(dir.x, dir.y, inland_m, 0.0)
	var height := eye.y - sea_level
	var amount := 1.0
	var foot := base
	var head := maxf(top, foot + 20.0)
	var cur_reach := reach
	var cur_thick := maxf(thickness, 0.0)
	var haze_share := 1.0
	if use_diurnal:
		var by := _hour_curve(hour)
		amount = clampf(by[0], 0.0, 1.0)
		foot = base + 70.0 * (1.0 - by[0]) * smoothstep(-0.2, 0.2, by[1])
		head = maxf(top - 40.0 * (1.0 - by[0]), foot + 40.0)
		cur_reach = (reach if by[1] >= 0.0 else offing) * by[1]
		cur_thick = maxf(thickness, 0.0) * smoothstep(0.05, 0.75, amount)
		haze_share = by[2]
	var above := smoothstep(head, head + 260.0, height)
	var inside := (1.0 - smoothstep(-edge_width, edge_width, inland_m - cur_reach)) * amount
	return {
		"shore": shore,
		"wind": wind,
		"amount": amount,
		"base": foot,
		"top": head,
		"reach": cur_reach,
		"thick": cur_thick,
		"visibility": visibility_for_extinction(cur_thick),
		"inside": inside,
		"haze": clampf(haze * haze_share * lerpf(1.0, 0.35, above), 0.0, 1.0),
		"overhead": inside * clampf((head - maxf(height, foot)) / maxf(head - foot, 1.0), 0.0, 1.0),
		"low": -1.0,
		"high": -1.0,
	}


## Updates light_rig.gd from geographic coastline data. Never overwrites rig.cover (weather/rain).
## Composes with caller's `base_haze` (probabilistic union) and `terrain_sun_access` (multiplicative).
## Caller still calls rig.update_light() and rig.update_sky().
func tell(where: Vector2, hour: float, height: float, day := 1, declination := 20.0, base_haze := 0.0, terrain_sun_access := 1.0) -> Dictionary:
	if not where.is_finite() or not has_coast():
		return now
	now = reading(where, hour, height - sea_level, day, declination)
	_apply_to_rig(base_haze, terrain_sun_access)
	return now


## Updates light_rig.gd from direct settings (no coastline file needed). Never overwrites rig.cover.
func tell_local(eye: Vector3, hour: float, base_haze := 0.0, terrain_sun_access := 1.0) -> Dictionary:
	now = reading_local(eye, hour)
	_apply_to_rig(base_haze, terrain_sun_access)
	return now


func _apply_to_rig(base_haze: float, terrain_sun_access: float) -> void:
	if rig == null or now.is_empty(): return
	var b_haze := clampf(base_haze, 0.0, 1.0)
	var m_haze := clampf(float(now.haze), 0.0, 1.0)
	# Union preserves baseline regional haze and snaps in 0.02 steps so climbing does not churn the sky LUT.
	var joined_haze := 1.0 - (1.0 - b_haze) * (1.0 - m_haze)
	rig.haze = snappedf(clampf(joined_haze, 0.0, 1.0), 0.02)
	var mist_access := 1.0 - sun_dim * float(now.overhead)
	rig.sun_access = snappedf(clampf(terrain_sun_access * mist_access, 0.0, 1.0), 0.02)
	if drive_clouds and float(now.get("low", -1.0)) >= 0.0:
		rig.profile.cloud_amount = float(now.low)
		rig.profile.high_amount = float(now.high)


## Advances wind drift and updates shader uniforms every frame. The clock of the clouds (`rig.time`) is the game's to move.
## Pass `where` (lat/lon) in geographic coastline mode; omit in direct settings mode.
func follow(dt: float, eye: Vector3, where := Vector2.INF) -> void:
	if rig == null or _veil == null or now.is_empty():
		return
	dt = maxf(dt, 0.0)
	var tile_span := TILE * maxf(lump_scale, 0.05)
	_drift = (_drift + Vector2(now.wind) * dt).posmod(tile_span)
	if not _veil.visible:
		return

	var anchor := (-_drift).posmod(tile_span)
	if where.is_finite() and has_coast():
		if not _asked.is_finite() or _metres(_asked, where).length() > 150.0:
			var leapt := not _asked.is_finite() or _metres(_asked, where).length() > 3000.0
			_asked = where
			now.shore = shore_at(where)
			if leapt: _shore = now.shore
		var k := 1.0 - exp(-0.4 * dt) if dt > 0.0 else 1.0
		var inland := Vector2(_shore.x, _shore.y).slerp(Vector2(now.shore.x, now.shore.y), k).normalized()
		_shore = Vector4(inland.x, inland.y, lerpf(_shore.z, now.shore.z, k), now.shore.w)
		# Keep cloud billows anchored to geographic coordinates when a game shifts its world origin.
		var here := Vector2((where.y - _line[0].y) * EAST * _ref_cos, (_line[0].x - where.x) * NORTH)
		anchor = (here - Vector2(eye.x, eye.z) - _drift).posmod(tile_span)
	else:
		var dir := inland_dir.normalized() if inland_dir.length_squared() > 1e-6 else Vector2(1.0, 0.0)
		var inland_m := Vector2(eye.x, eye.z).dot(dir) - shore_line
		_shore = Vector4(dir.x, dir.y, inland_m, 0.0)

	var ease := 1.0 if (_drawn.is_empty() or dt <= 0.0) else (1.0 - exp(-0.8 * dt))
	for key: String in ["base", "top", "reach", "thick"]:
		_drawn[key] = lerpf(float(_drawn.get(key, now[key])), float(now[key]), ease)

	var soft_edge := 14.0 + 0.05 * float(_drawn.top)
	_air.set_shader_parameter("anka_mist_shore", Vector4(_shore.x, _shore.y, _shore.z, float(_drawn.reach)))
	_air.set_shader_parameter("anka_mist_anchor", anchor)
	_air.set_shader_parameter("anka_mist_heights", Vector4(sea_level, float(_drawn.base), float(_drawn.top), soft_edge))
	_air.set_shader_parameter("anka_mist_thick", float(_drawn.thick))
	_air.set_shader_parameter("anka_mist_clear", maxf(clear_distance, 0.0))
	_air.set_shader_parameter("anka_mist_edge", Vector2(maxf(edge_width, 20.0), maxf(lump_scale, 0.05)))
	_air.set_shader_parameter("anka_mist_sky_light", rig.sky_light())
	# Sunlight arriving at the bank top (undoing the eye's local sun_access dimming, while keeping overcast attenuation).
	_air.set_shader_parameter("anka_mist_sun_light", rig.sun_light() / maxf(rig.sun_access, 0.05))


## Clears smoothing state after a camera jump or scene transition so nothing glides across.
func settle() -> void:
	_asked = Vector2.INF
	_drawn.clear()


func _show() -> void:
	if _veil: _veil.visible = veiled


static func _lumps() -> ImageTexture:
	if _shared_lumps == null:
		var noise := FastNoiseLite.new()
		noise.seed = 36
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.016
		noise.fractal_octaves = 4
		noise.fractal_gain = 0.48
		var image := noise.get_seamless_image(256, 256)
		image.generate_mipmaps()
		_shared_lumps = ImageTexture.create_from_image(image)
	return _shared_lumps

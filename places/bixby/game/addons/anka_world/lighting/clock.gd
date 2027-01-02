extends RefCounted
## The time of day at a place. It passes faster than in life, and slower again while the sun is near the horizon, wherever and in whatever season that is.
##
##   var clock := Clock.new(21.03, 11.4)        # latitude and the sun's declination, degrees
##   clock.step(dt)
##   rig.sun_direction = clock.sun()
##
## Solar hours by default. Set noon from noon_at() for a local wall clock.

const Atmosphere := preload("atmosphere.gd")

var latitude: float
var declination: float
var hour := 12.0
## Whole days elapsed since start; advances automatically when `step()`, `next()` or `advance_hours()` crosses midnight.
var day := 0
## Hour on the wall when the sun is highest. Use noon_at() for civil time.
var noon := 12.0
## Minutes that a day would last at full pace. The slow hours come on top.
var minutes := 72.0
## Share of that pace while the sun is within `edge` degrees of the horizon.
var slow := 0.33
var edge := 4.5
## The player holds the time.
var held := false


func _init(at := 0.0, sun := 0.0, from := 12.0) -> void:
	latitude = at
	declination = sun
	hour = from


## The sun's declination on a day of the year, 1 to 365.
static func season(day: int) -> float:
	return rad_to_deg(asin(0.39779 * cos(deg_to_rad(0.98565 * (day + 10) + 1.914 * sin(deg_to_rad(0.98565 * (day - 2)))))) * -1.0)


## Local clock hour at solar noon. Degrees and hours east are positive.
## Include any daylight saving in utc_offset. The optional equation of time
## is apparent minus mean solar time, in minutes for the chosen date.
static func noon_at(longitude: float, utc_offset: float, equation_minutes := 0.) -> float:
	return fposmod(12.0 + utc_offset - longitude / 15.0 - equation_minutes / 60.0, 24.0)


## Solar hours for a light calculation, leaving the displayed time alone.
static func solar_hour(wall_hour: float, local_noon: float) -> float:
	return fposmod(wall_hour + (12.0 - local_noon), 24.0)


func sun() -> Vector3:
	return Atmosphere.sun_direction(latitude, solar_hour(hour, noon), declination)


func pace() -> float:
	var height := rad_to_deg(asin(clampf(sun().y, -1.0, 1.0)))
	return lerpf(slow, 1.0, smoothstep(edge, edge * 2.4, absf(height)))


func step(dt: float) -> void:
	if held: return
	advance_hours(dt * 24.0 / (minutes * 60.0) * pace())


## Monotonic total hours since day 0, 00:00 (for `journey/line.gd` and `regard/schedule.gd`).
func total_hours() -> float:
	return day * 24.0 + hour


## Advances the clock forward by `hours`, incrementing `day` on every midnight crossing.
func advance_hours(hours: float) -> void:
	if hours <= 0.0: return
	var raw := hour + hours
	if raw >= 24.0: day += int(floor(raw / 24.0))
	hour = fposmod(raw, 24.0)


func _solar_edges() -> PackedFloat32Array:
	if absf(latitude) >= 90.0: return PackedFloat32Array()
	var c := -tan(deg_to_rad(latitude)) * tan(deg_to_rad(declination))
	if absf(c) >= 1.0: return PackedFloat32Array()
	var half := rad_to_deg(acos(c)) / 15.0
	return PackedFloat32Array([12.0 - half, 12.0 + half])


func _local(times: PackedFloat32Array) -> PackedFloat32Array:
	for i in times.size():
		times[i] = fposmod(times[i] + (noon - 12.0), 24.0)
		# A value just before midnight can round up when packed into 32 bits.
		if times[i] >= 24.0: times[i] = 0.0
	return times


## Hours of sunrise and sunset in that order, or nothing in polar day or night.
## If sunset is past midnight it can read earlier on the clock than sunrise.
func edges() -> PackedFloat32Array:
	return _local(_solar_edges())


## Hours whose light is worth a visit: just after sunrise, morning, noon, low sun, sunset, dusk, night.
func moments() -> PackedFloat32Array:
	var e := _solar_edges()
	var out: PackedFloat32Array
	if e.is_empty():
		out = PackedFloat32Array([6.0, 9.0, 12.0, 15.0, 18.0, 21.0])
	else:
		out = PackedFloat32Array([e[0] + 0.4, (e[0] + 12.0) * 0.5, 12.0, e[1] - 0.55, e[1] - 0.18, e[1] + 0.33, e[1] + 2.9])
	# On short days and in long nights they may fall over each other or past midnight.
	out = _local(out)
	out.sort()
	return out


## On to the next of them.
func next() -> void:
	for at in moments():
		if at > hour + 0.02:
			hour = at
			return
	day += 1
	hour = moments()[0]


func words() -> String:
	var m := roundi(hour * 60.0) % 1440
	return "%02d:%02d" % [m / 60, m % 60]

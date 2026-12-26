extends RefCounted
# The traffic lights of the highway: what they say, who stops for them, and where one presses. No drawing: signals.gd shows them. Where they are says godot/regions/malibu_highway/lights.json.
const Clock := preload("res://addons/anka_world/streets/signal_clock.gd")
const Signals := preload("res://addons/anka_world/streets/signals.gd")
const PATH := "res://data/lights.json"
# From the middle of a car to its nose, and how far before the line one stops.
const NOSE := 2.4
const SHORT := 1.0
# How far off drivers look for a light.
const SIGHT := 130.0
# So long the amber lamps blink after somebody has pressed, where there are no others.
const BLINKS := 25.0
const REACH := 1.25
# Drivers brake like this for a light that they have seen in time, metres a second squared, and harder if it has just changed.
const BRAKES := 2.4
var data := {}
var crossings: Array = []
var clocks := {}
# Where the buttons are: [id, on the ground].
var buttons := []
# Those who cross, if anybody does: crossers.gd.
var folk
var _road
var _blinks := {}


func _init(road):
	_road = road
	if not FileAccess.file_exists(PATH): return
	data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	crossings = data.crossings
	var wide: float = road.kerb * 2.0
	for row in crossings:
		_blinks[row.id] = 0.0
		if not row.warns: clocks[row.id] = Clock.new(Clock.times(data.speed * road.data.mph, wide))
	for row in data.masts:
		if row.has("button"): buttons.append([row.id, foot(row) * Signals.button(row).origin * Vector3(1, 0, 1)])


# Where a mast or a lamp stands, in the engine's frame: its arm to -Z, over the road, and who it is for drives to +X. Those on the hill's side are for who drives up the coast.
func foot(row: Dictionary) -> Transform3D:
	var here: Transform3D = _road.frame(row.s)
	var over: Vector3 = here.basis.x * row.side
	return Transform3D(Basis(over.cross(Vector3.UP) * -1.0, Vector3.UP, over), here.origin + here.basis.x * row.u + Vector3.UP * ground(row))


func ground(row: Dictionary) -> float:
	var y: float = _road.footing_y(row.s, row.u)
	return y if not is_nan(y) and absf(y) < 0.3 else 0.05


func step(dt: float) -> void:
	for id in clocks: clocks[id].step(dt)
	for id in _blinks: _blinks[id] = maxf(_blinks[id] - dt, 0.0)


func press(id: String) -> void:
	if clocks.has(id): clocks[id].call_()
	else: _blinks[id] = BLINKS


# The button within reach of somebody on foot, or nothing.
func button(feet: Vector3) -> String:
	for row in buttons: if Vector2(row[1].x - feet.x, row[1].z - feet.z).length() < REACH: return row[0]
	return ""


# What drivers see there, or do without lamps: nobody drives at people.
func lamp(id: String) -> String:
	if folk and folk.on(id): return "red"
	if clocks.has(id): return clocks[id].lamp()
	return "red" if _blinks[id] > 0.0 or (folk and folk.waits(id)) else "green"


func blinking(id: String) -> bool:
	return _blinks[id] > 0.0 or (folk != null and (folk.waits(id) or not folk.on(id).is_empty()))


# What those on foot see: [walk, seconds left].
func shows(id: String) -> Array:
	return [clocks[id].walk(), clocks[id].left()] if clocks.has(id) else ["walk", 99.0]


# How fast somebody may drive who sees a lamp ahead. `a` is one of flow.gd's, and keeps in mind for which light they stop.
func cap(a: Dictionary, wet: float) -> float:
	var out := INF
	for row in crossings:
		var gap: float = (row.stops[0 if a.dir > 0 else 1] - a.s) * a.dir - NOSE
		if gap > SIGHT or gap < -1.5: continue
		var did: bool = a.get("stops", "") == row.id
		if Clock.must_stop(lamp(row.id), gap, a.v, wet, did):
			# The assisted driver's foot follows half a second behind.
			var room := maxf(gap - SHORT - (a.v * 0.5 if a.get("player", false) else 0.0), 0.0)
			if not did: a.brakes = clampf(a.v * a.v / (2.0 * maxf(room, 0.5)), BRAKES * (1.0 - 0.3 * wet), 7.0)
			a.stops = row.id
			out = minf(out, sqrt(2.0 * float(a.get("brakes", BRAKES)) * room))
		elif did: a.erase("stops")
	return out


# Whether the assisted driver stands at a light, or behind others who do.
func queues(g) -> bool:
	if g.flow.driver.has("stops"): return true
	return g.flow.actors.any(func(a): return a.has("stops") and a.dir == g.direction and (a.s - g.station) * a.dir > 0.0 and (a.s - g.station) * a.dir < 60.0)


# Every car near a crossing as crossers.gd wants it: how far from the kerb on the hill's side, how far its nose is from the stripes, how fast.
func cars(g, id: String) -> Array:
	var row: Dictionary = crossings[crossings.find_custom(func(one): return one.id == id)]
	var from: float = row.sides[0][1]
	var out := []
	for a in g.flow.actors:
		if g.flow.density > 0 and g.traffic[a.slot].visible and absf(row.s - a.s) < SIGHT:
			out.append([from - a.lane, (row.s - a.s) * a.dir - NOSE, a.v])
	var here: Transform3D = g.road.frame(g.station)
	if absf(row.s - g.station) < SIGHT:
		var dir := 1.0 if cos(g.car.rotation.y - here.basis.get_euler().y) >= 0.0 else -1.0
		if g.speed < 0.0: dir = -dir
		out.append([from - (g.car.position * here).x, (row.s - g.station) * dir - NOSE, absf(g.speed)])
	return out

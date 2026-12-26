extends RefCounted
# The traffic lights of the highway: what they say, who stops for them, and where one presses. No drawing: signals.gd shows them. Where they are says godot/regions/malibu_highway/lights.json.
const Clock := preload("res://addons/anka_world/streets/signal_clock.gd")
const Signals := preload("res://addons/anka_world/streets/signals.gd")
const PATH := "res://data/lights.json"
# From the middle of a car to its nose, and how far before the line one stops.
const NOSE := 2.4
const HALF := Vector2(1.02, 2.4)
const SHORT := 1.0
# How far off people look for cars.
const NEAR := 200.0
# How far off drivers look for a light, or as far as they need to stop.
const SIGHT := 130.0
# So long the amber lamps blink after somebody has pressed, where there are no others.
const BLINKS := 25.0
const REACH := 1.25
# Drivers brake like this for a light that they have seen in time, metres a second squared, and harder if it has just changed.
const BRAKES := 2.4
const FASTEST := 36.0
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
	if _road.kerbs:
		var here: Vector3 = _road.frame(row.s) * Vector3(row.u, 0, 0)
		var stone: float = _road.kerbs.height(here.x, here.z)
		if not is_nan(stone): return stone
	var y: float = _road.footing_y(row.s, row.u)
	return y if not is_nan(y) and absf(y) < 0.3 else 0.05


func step(dt: float) -> void:
	for id in clocks:
		# Cars wait until the last one is off the road, and see it.
		clocks[id].held = folk != null and not folk.on(id).is_empty()
		clocks[id].step(dt)
	for id in _blinks: _blinks[id] = maxf(_blinks[id] - dt, 0.0)


func press(id: String) -> void:
	if clocks.has(id): clocks[id].call_()
	else: _blinks[id] = BLINKS


# The button within reach of somebody on foot, or nothing.
func button(feet: Vector3) -> String:
	for row in buttons: if within(row, feet): return row[0]
	return ""


func within(row: Array, feet: Vector3) -> bool:
	return Vector2(row[1].x - feet.x, row[1].z - feet.z).length() < REACH


# Whether a car that moves from one place to another would run into somebody who crosses.
func hits(to: Transform3D, from: Transform3D) -> bool:
	return folk != null and folk.under(to, HALF, from)


# What drivers see there, or do without lamps: they let people over.
func lamp(id: String) -> String:
	return clocks[id].lamp() if clocks.has(id) else ("red" if blinking(id) else "green")


func blinking(id: String) -> bool:
	return _blinks[id] > 0.0 or (folk != null and (folk.waits(id) or not folk.on(id).is_empty()))


# What those on foot see: [walk, seconds left].
func shows(id: String) -> Array:
	return [clocks[id].walk(), clocks[id].left()] if clocks.has(id) else ["walk", 99.0]


# How fast somebody may drive who sees a lamp ahead. `a` is one of flow.gd's, and keeps in mind for which light they stop.
func cap(a: Dictionary, wet: float) -> float:
	var out := INF
	var brakes := BRAKES * (1.0 - 0.3 * wet)
	var sight := maxf(SIGHT, a.v * 1.5 + a.v * a.v / (2.0 * brakes) + 10.0)
	var stopped: String = a.get("stops", "")
	a.erase("stops")
	for row in crossings:
		var gap: float = (row.stops[0 if a.dir > 0 else 1] - a.s) * a.dir - NOSE
		# Amber is as long as somebody needs at the posted speed. From more than twice that nobody could heed it, so the assisted driver comes no faster, whatever the player asks for.
		if a.get("player", false) and gap > 0.0 and gap < 1500.0 and lamp(row.id) == "green": out = minf(out, sqrt(FASTEST * FASTEST + 2.0 * brakes * maxf(gap - 260.0, 0.0)))
		if gap > sight or gap < -40.0: continue
		if folk and gap < SIGHT: out = minf(out, _for_people(a, row))
		var did: bool = stopped == row.id
		var seconds: float = clocks[row.id].left() if clocks.has(row.id) else INF
		if not Clock.must_stop(lamp(row.id), gap, a.v, wet, did, seconds): continue
		# The assisted driver's foot follows half a second behind.
		var room := maxf(gap - SHORT - (a.v * 0.5 if a.get("player", false) else 0.0), 0.0)
		if not did: a.brakes = clampf(a.v * a.v / (2.0 * maxf(room, 0.5)), brakes, 7.0)
		a.stops = row.id
		out = minf(out, sqrt(2.0 * float(a.get("brakes", brakes)) * room))
	return out


# Whoever is over the line already still waits for those who walk before them.
func _for_people(a: Dictionary, row: Dictionary) -> float:
	var out := INF
	var across: float = row.sides[0][1] - a.get("physical", a.lane)
	for one in folk.on(row.id):
		var apart: float = one[0] - across
		if absf(apart) > (4.5 if (apart < 0.0) == one[1] else 1.8): continue
		var room: float = (_road.project(one[2], row.s) - a.s) * a.dir - NOSE - 1.0
		# Whose nose is over there already gets out of the way.
		if room > -1.0: out = minf(out, sqrt(7.0 * maxf(room, 0.0)))
	return out


# Whether the assisted driver stands at a light, or behind others who do.
func queues(g) -> bool:
	if g.flow.driver.has("stops"): return true
	return g.flow.actors.any(func(a): return a.has("stops") and a.dir == g.direction and (a.s - g.station) * a.dir > 0.0 and (a.s - g.station) * a.dir < 60.0)


# Every car near a crossing as crossers.gd wants it: how far from the kerb on the hill's side, how fast, and where it is.
func cars(g, id: String) -> Array:
	var row: Dictionary = crossings[crossings.find_custom(func(one): return one.id == id)]
	var from: float = row.sides[0][1]
	var out := []
	for a in g.flow.actors:
		var body = g.traffic[a.slot]
		if g.flow.density > 0 and body.visible and absf(row.s - a.s) < NEAR: out.append([from - a.lane, 0.0, a.v, body.transform, HALF])
	if absf(row.s - g.station) < NEAR:
		var at: Transform3D = g.car.transform
		if g.speed < 0.0: at.basis = at.basis.rotated(Vector3.UP, PI)
		out.append([from - (at.origin * g.road.frame(g.station)).x, 0.0, absf(g.speed), at, HALF])
	return out

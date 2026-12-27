extends Node3D
# The masts, lamps and people at the highway's crossings. lights.gd says what is lit.
const Signals := preload("res://addons/anka_world/streets/signals.gd")
const StreetLamp := preload("res://addons/anka_world/props/street_lamp.gd")
const Lamps := preload("res://addons/anka_world/roadside/lamps.gd")
const Crossers := preload("res://addons/anka_world/people/crossers.gd")
const PEOPLE := "res://data/people/lookout"
const LIGHT := Color("ffe2bd")
# How far along the pavement they come and go, and how far from the middle of the road one may do that, the best first.
const FAR := 36.0
const LANES := [14.0, 14.3, 13.7, 14.6, 13.4, 14.9]
const Simple := preload("res://addons/anka_world/display/simple.gd")
var signals := Signals.new()
var lamps := Lamps.new()
var folk: Crossers
var _glass := ShaderMaterial.new()
var _night := -1.0
var _lights
var _road


func setup(scenery, road, lights) -> void:
	_lights = lights
	_road = road
	var bare := StandardMaterial3D.new()
	bare.vertex_color_use_as_albedo = true
	bare.roughness = 0.45
	bare.metallic = 0.6
	var steel := Simple.tinted(bare)
	_glass.shader = preload("res://addons/anka_world/props/lamp_glass.gdshader")
	_glass.set_shader_parameter("glow", LIGHT)
	_glass.set_shader_parameter("power", 9.0)
	signals.steel = steel
	signals.glass = _glass
	add_child(signals)
	signals.setup(lights.data.masts.map(func(row): return row.merged({"at": lights.foot(row)})))
	var heads: Array = signals.lamps.map(func(at): return [at.origin, at.origin.y])
	_poles(steel, heads)
	add_child(lamps)
	lamps.setup(heads, {"tone": LIGHT.to_html(false), "lights": 8, "energy": 26.0, "pool": 0.16, "head": 120.0, "far": 1400.0})
	if scenery.landscape:
		for node in signals.get_children():
			if node is MeshInstance3D: scenery.landscape.add_mesh(node.mesh, node.transform, scenery.landscape.OBJECT)


# One mesh for every length of arm, in stretches that come and go with the distance.
func _poles(steel: Material, heads: Array) -> void:
	var kinds := {}
	for row in _lights.data.lamps:
		var key := [row.arm, floori(row.s / 300.0)]
		if not kinds.has(key): kinds[key] = []
		kinds[key].append(_lights.foot(row))
	var meshes := {}
	for key in kinds:
		var style := Signals.lamp_style(key[0])
		if not meshes.has(key[0]): meshes[key[0]] = StreetLamp.build(style, steel, _glass)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = meshes[key[0]]
		many.instance_count = kinds[key].size()
		var middle: Vector3 = kinds[key][0].origin
		for i in many.instance_count:
			var at: Transform3D = kinds[key][i]
			many.set_instance_transform(i, Transform3D(at.basis, at.origin - middle))
			heads.append([at * StreetLamp.lens(style).origin, StreetLamp.lens(style).origin.y])
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.position = middle
		node.visibility_range_end = 1000.0
		add_child(node)


func people(gently := false) -> void:
	if _lights.crossings.is_empty() or not DirAccess.dir_exists_absolute(PEOPLE): return
	var who: Array = Array(DirAccess.get_directories_at(PEOPLE)).filter(func(name): return JSON.parse_string(FileAccess.get_file_as_string(PEOPLE.path_join(name).path_join("standing.json"))).has("walk"))
	if who.is_empty(): return
	var places := []
	for row in _lights.crossings:
		var sides: Array = row.sides.map(_side)
		if sides.all(func(side): return not side.ways.is_empty()): places.append({"id": row.id, "sides": sides})
	folk = Crossers.new()
	add_child(folk)
	folk.setup(places, PEOPLE, who, func(p): return _road.floor_y(p, _road.project(p)) - _road.SOLE, {"every": 75.0})
	folk.shows = _lights.shows
	folk.open = _open
	folk.asked.connect(func(id): if _lights.clocks.has(id): _lights.press(id))
	_lights.folk = folk
	await folk.prepare(gently)


# Up and down the pavement from a crossing, as far as nothing stands there.
func _side(end: Array) -> Dictionary:
	var out := signf(end[1])
	var place := func(s: float, u: float) -> Vector3:
		var at: Vector3 = _road.pose(s, u).origin
		at.y = _road.floor_y(at, s)
		return at
	var ways := []
	for dir in [1.0, -1.0]:
		var best := 0.0
		var lane := 0.0
		for u in LANES:
			var far := 1.0
			while far < FAR and not _road.blocked(place.call(end[0] + dir * far, u * out), 0.55, end[0] + dir * far): far += 0.8
			if far > best + 0.5:
				best = far
				lane = u
			if best >= FAR: break
		if best > 12.0: ways.append([place.call(end[0], end[1]), place.call(end[0] + dir * 1.2, lane * out), place.call(end[0] + dir * (best - 1.0), lane * out)])
	return {"wait": place.call(end[0], end[1]), "ways": ways}


# Whether somebody gets straight from one point to the other, past masts, lamps and walls.
func _open(a: Vector3, b: Vector3) -> bool:
	var steps := ceili(a.distance_to(b) / 0.25)
	var hint: float = _road.project(a)
	for k in steps + 1: if _road.blocked(a.lerp(b, float(k) / maxi(steps, 1)), 0.3, hint): return false
	return true


# Many by day, few at night and in the rain.
static func busy(hour: float, rain: float) -> float:
	return clampf(minf(hour - 6.0, 22.5 - hour) / 3.5, 0.08, 1.0) * (1.0 - 0.75 * rain)


func sync(dt: float, game, cut: bool, night: float) -> void:
	for row in _lights.crossings:
		if row.warns: signals.show_as(row.id, "amber" if _lights.blinking(row.id) and fmod(Time.get_ticks_msec() * 0.001, 1.0) < 0.5 else "")
		else:
			var clock = _lights.clocks[row.id]
			signals.show_as(row.id, clock.lamp(), clock.walk(), clock.hand(), clock.left())
	if not is_equal_approx(night, _night):
		_night = night
		_glass.set_shader_parameter("night", night)
		signals.power = lerpf(3.0, 1.1, night)
		lamps.night = night
	lamps.update(game.camera.global_position)
	if folk == null: return
	if cut: folk.clear()
	folk.cars = func(id): return _lights.cars(game, id)
	folk.others = PackedVector3Array() if game.driving or game.seated else PackedVector3Array([game.feet])
	folk.step(0.0 if cut else dt, game.camera, busy(game.hour, game.rain))

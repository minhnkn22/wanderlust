extends "res://addons/anka_world/streets/lot.gd"
# The car park beside the pier, and the cars that stand in it. Its measures are godot/regions/malibu_lot. yards.gd is the same across the road.
const Parked := preload("res://addons/anka_world/streets/lot_cars.gd")
const StreetLamp := preload("res://addons/anka_world/props/street_lamp.gd")
const Shapes := preload("res://addons/anka_world/props/shapes.gd")
const Bench := preload("res://addons/anka_world/props/bench.gd")
# A bin's outline as (radius, height), with the hole in its lid.
const BIN := [[0.0, 0.0], [0.27, 0.0], [0.29, 0.02], [0.3, 0.8], [0.32, 0.82], [0.31, 0.88], [0.24, 1.0], [0.13, 1.05], [0.12, 1.04], [0.11, 0.9], [0.0, 0.9]]
const LAMP_LIGHT := Color("ffe2bd")
# By eye beside the lit forecourt.
const LAMP := 60.0
# A winter morning takes fewer than a summer noon. The photographs show 20, 21 and 37 of its 86 stalls taken.
const Simple := preload("res://addons/anka_world/display/simple.gd")
var full := 0.34
var dice := 11
# Shares of light against the car park's own asphalt, off the photographs: pavement 1.42, concrete 1.25. The asphalt itself is 1.45 times as light as the lanes beside it (pavement.gdshader) in the photograph of January 2025, which makes the road 0.69 of it.
const ASPHALT := Color(0.167, 0.164, 0.156)
const ROAD := 0.69
var data := "res://data/lot.json"
# -1 towards the sea, 1 towards the hill.
var side := -1.0
# How far from the middle of the road it begins. Nearer nobody needs to ask.
var start := 0.0
var standing: Parked
## What else nobody walks or drives through: {"at": Transform3D, "half": Vector2 across and along}.
var solids: Array = []
var lights: Array[SpotLight3D] = []
var _glass := ShaderMaterial.new()
var _night := -1.0
var _rain := -1.0


func setup(scenery, traffic: Array, plates: Dictionary) -> void:
	var tar := {"grain": scenery.texture("asphalt_floor.webp"), "metres": 2.35}
	var slab := {"grain": scenery.texture("brushed_concrete_diff.webp"), "metres": 1.6}
	finishes = _finishes(tar, slab, shade)
	draw()
	if scenery.landscape:
		for mat in materials: scenery.landscape.bind(mat)
		for node in get_children():
			if not String(node.name).begins_with("ground"): continue
			scenery.landscape.add_mesh(node.mesh, Transform3D(), scenery.landscape.GROUND)
			# No grass through the tar.
			if scenery.flora and scenery.flora.cover: scenery.flora.cover.add_blocker(node.mesh, Transform3D())
	_furnish(scenery)
	_park(scenery, traffic, plates)
	# Raw JSON setup arrays are no longer needed once draw(), _furnish(), and _park() finish.
	_meshes.clear()
	things.clear()
	stalls.clear()


## So many times as light as the car park's own asphalt.
static func shade(times: float) -> Color: return Color(ASPHALT.r * times, ASPHALT.g * times, ASPHALT.b * times).linear_to_srgb()


## `share` against the lanes of the road, colour by colour.
static func shaded(share: Color) -> Color: return Color(ASPHALT.r * share.r * ROAD, ASPHALT.g * share.g * ROAD, ASPHALT.b * share.b * ROAD).linear_to_srgb()


func _finishes(tar: Dictionary, slab: Dictionary, shade: Callable) -> Dictionary:
	return {
		"asphalt": {"colour": shade.call(1.0), "scan": tar, "strength": 0.8},
		"road": {"colour": shade.call(ROAD), "scan": tar},
		"concrete": {"colour": shade.call(1.25), "scan": slab, "strength": 0.6, "joints": Vector2(4.5, 0)},
		"paving": {"colour": shade.call(1.42), "scan": slab, "strength": 0.6, "joints": Vector2(1.5, 0)},
		"kerb": {"colour": shade.call(1.35), "scan": slab, "strength": 0.6, "joints": Vector2(3.0, 0)},
		"kerb red": {"colour": Color("8f3a33"), "scan": slab, "strength": 0.6},
	}


func _furnish(scenery) -> void:
	var steel := _solid(0.45, 0.6)
	var plain := _solid(0.8, 0.0)
	var stucco: StandardMaterial3D = _solid(0.84, 0.0, false)
	stucco.albedo_texture = scenery.texture("white_stucco.webp")
	stucco.normal_enabled = true
	stucco.normal_texture = scenery.texture("white_stucco_nor_gl.webp")
	stucco.normal_scale = 0.55
	stucco.uv1_triplanar = true
	stucco.uv1_world_triplanar = true
	stucco.uv1_scale = Vector3.ONE * 0.28
	_glass.shader = preload("res://addons/anka_world/props/lamp_glass.gdshader")
	_glass.set_shader_parameter("glow", LAMP_LIGHT)
	_glass.set_shader_parameter("power", 9.0)
	for thing in things:
		var at := place(thing)
		var mesh: Mesh
		var half := Vector2.ONE * 0.12
		match thing.kind:
			"lamp":
				var style := {"height": thing.height, "arm": thing.arm}
				mesh = StreetLamp.build(style, steel, _glass)
				_light(at * StreetLamp.lens(style))
			"bin":
				var tub := Shapes.new()
				var outline := PackedVector2Array()
				for p in BIN: outline.append(Vector2(p[0], p[1]))
				tub.turned(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO), outline, 24, Color("5b6662"))
				mesh = ArrayMesh.new()
				tub.add_to(mesh, plain)
				half = Vector2.ONE * 0.28
			"bench":
				mesh = Bench.build({}, steel, plain)
				# A sitter faces +Z there and looks where the plan says.
				at = at.rotated_local(Vector3.UP, PI)
				half = Vector2(Bench.length({}) * 0.5, 0.35)
			"wall":
				var end := Vector3(thing.end[0], thing.end[1], thing.end[2])
				var way := end - at.origin
				var box := BoxMesh.new()
				box.size = Vector3(0.2, thing.height + 0.6, way.length())
				box.material = stucco
				mesh = box
				at = Transform3D(Basis.looking_at(way), (at.origin + end) * 0.5 + Vector3.UP * (thing.height * 0.5 - 0.3))
				half = Vector2(0.1, way.length() * 0.5)
			_:
				push_error("No such thing in a car park: " + str(thing.kind))
				continue
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.transform = at
		node.visibility_range_end = 700.0
		add_child(node)
		solids.append({"at": at, "half": half})
		if scenery.landscape: scenery.landscape.add_mesh(mesh, at, scenery.landscape.OBJECT)


func _light(at: Transform3D) -> void:
	var light := SpotLight3D.new()
	light.light_color = LAMP_LIGHT
	light.spot_range = 24.0
	light.spot_angle = 66.0
	light.spot_angle_attenuation = 0.7
	light.spot_attenuation = 1.1
	light.distance_fade_enabled = true
	light.distance_fade_begin = 160.0
	light.visible = false
	add_child(light)
	light.transform = at
	lights.append(light)


func _solid(rough: float, metal: float, tinted := true) -> Material:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = tinted
	mat.roughness = rough
	mat.metallic = metal
	return Simple.tinted(mat)


func _park(scenery, traffic: Array, plates: Dictionary) -> void:
	var kinds := traffic.map(func(row): return {"folder": "res://data/cars/" + row.car, "paint": row.pigment, "share": 0.35 if row.car in ["porsche_930", "vw_t1"] else 1.0})
	standing = Parked.new()
	add_child(standing)
	standing.setup(parked(dice, full, kinds), kinds, plates)
	if scenery.landscape == null: return
	for car in standing.cars:
		var body := BoxMesh.new()
		body.size = Vector3(car.half.x * 1.8, 1.1, car.half.y * 1.8)
		scenery.landscape.add_mesh(body, car.body.translated_local(Vector3(0, 0.85, 0)), scenery.landscape.OBJECT)


## Every drawn frame.
func sync(eye: Vector3, rain: float, night: float) -> void:
	if not is_equal_approx(night, _night):
		_night = night
		_glass.set_shader_parameter("night", night)
		for light in lights:
			light.visible = night > 0.02
			light.light_energy = LAMP * night
	if _rain != rain:
		_rain = rain
		for mat in materials:
			mat.set_shader_parameter("wet", rain)
			mat.set_shader_parameter("falling", rain)
	# Rings where drops fall.
	if rain > 0.0:
		for mat in materials: mat.set_shader_parameter("seconds", fmod(Time.get_ticks_msec() * 0.001, 600.0))
	standing.sync(eye)


enum { UNKNOWN, OPEN, CLOSED }
# How far out this ground ends at the road's own, which needs no edge.
var edge := INF


func near(at: Vector3, r: float) -> bool:
	return Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z).grow(r).has_point(Vector2(at.x, at.z))


## What the ground here says to a circle, for road.gd. One of more than half a metre is a car. `along` is the road's frame there. UNKNOWN leaves it to the road's own rules.
func allows(at: Vector3, r: float, along: Transform3D, previous := Vector3.INF) -> int:
	var driven := r > 0.5
	if not (drives(at.x, at.z) if driven else walks(at.x, at.z)): return UNKNOWN
	if standing and standing.blocked(at, r, previous): return CLOSED
	for solid in solids:
		if Parked.hits(solid.at, solid.half, at, r, previous): return CLOSED
	if not driven: return OPEN
	# A car keeps off kerbs and off the edge. Towards the road there is neither.
	for i in 12:
		var rim := at + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 12.0) * r
		if (rim * along).x * side > edge and not drives(rim.x, rim.z): return CLOSED
	return OPEN

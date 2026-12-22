extends Node3D
# Benches and lamps on the pier, and the boats off it, built from the sizes
# in regions/malibu_waterfront.json by Atum World's props. The baked
# stand-ins were removed by godot/waterfront.mjs.

const Bench := preload("res://addons/anka_world/props/bench.gd")
const Bulkhead := preload("res://addons/anka_world/props/bulkhead.gd")
const Sloop := preload("res://addons/anka_world/props/sloop.gd")
const Float := preload("res://addons/anka_world/water/float.gd")
const PATH := "res://data/waterfront.json"
const SIGHT := 420.0
const LIGHTS := 5

var spec: Dictionary
var pier := Node3D.new()
var benches := MultiMeshInstance3D.new()
var lamps := MultiMeshInstance3D.new()
var lamp_places: Array[Transform3D] = []
var glow := ShaderMaterial.new()
var pools: Array[OmniLight3D] = []
var boats: Array[Dictionary] = []
var finishes: Array[ShaderMaterial] = []


static func available() -> bool:
	return FileAccess.file_exists(PATH)


## Rows along the walkway face the sea on their own side. The benches at the
## end of the pier look straight out.
static func bench_places(deck: Dictionary, row_offset: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for side in [1.0, -1.0]:
		for row in deck.rows:
			out.append(Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3(side * row_offset, 0.0, row)))
	for a in deck.benches:
		out.append(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(a.x, 0.0, a.z)))
	return out


func setup(scenery, road) -> void:
	spec = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	add_child(pier)
	pier.transform = road.deck
	var cast := _finish(scenery, "brushed_concrete_diff.webp", Color8(106, 99, 88), 0.55, Vector2(0.9, 0.9), 0.93)
	var paint := _finish(scenery, "japanese_cedar_planks_diff.webp", Color8(172, 98, 11), 0.22, Vector2(0.35, 1.7), 0.5)
	paint.set_shader_parameter("relief", scenery.texture("japanese_cedar_planks_nor_gl.webp"))
	paint.set_shader_parameter("relief_depth", 0.35)
	paint.set_shader_parameter("bare", Color("8d8377"))
	paint.set_shader_parameter("wear", 0.62)
	benches.multimesh = _many(Bench.build(spec.bench, cast, paint), bench_places(road.data.deck, spec.rows.offset))
	pier.add_child(benches)
	var case := _finish(scenery, "white_stucco.webp", Color.WHITE, 0.0, Vector2.ONE, 0.42)
	glow.shader = load("res://addons/anka_world/props/lamp_glass.gdshader")
	glow.set_shader_parameter("glow", Color(spec.lamp.glow))
	glow.set_shader_parameter("power", spec.lamp.power)
	for run in spec.lamp.runs:
		for v in range(run.from, run.to, spec.lamp.every):
			for side in [-1.0, 1.0]:
				lamp_places.append(Transform3D(Basis(Vector3.UP, -side * PI / 2), Vector3(side * (run.half - 0.15 - spec.lamp.off_rail), spec.lamp.height, v)))
	lamps.multimesh = _many(Bulkhead.build(spec.lamp, case, glow), lamp_places)
	pier.add_child(lamps)
	for i in LIGHTS:
		var pool := OmniLight3D.new()
		pool.light_color = Color(spec.lamp.glow)
		pool.omni_range = spec.lamp.reach
		pool.omni_attenuation = 1.3
		pool.light_specular = 0.4
		pool.visible = false
		pools.append(pool)
		pier.add_child(pool)
	_fleet()


func _finish(scenery, file: String, mean: Color, share: float, scale: Vector2, rough: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://addons/anka_world/props/finish.gdshader")
	mat.set_shader_parameter("grain", scenery.texture(file))
	mat.set_shader_parameter("grain_mean", mean)
	mat.set_shader_parameter("grain_share", share)
	mat.set_shader_parameter("grain_scale", scale)
	mat.set_shader_parameter("rough", rough)
	if scenery.landscape: scenery.landscape.bind(mat)
	finishes.append(mat)
	return mat


static func _many(mesh: Mesh, places: Array[Transform3D]) -> MultiMesh:
	var out := MultiMesh.new()
	out.transform_format = MultiMesh.TRANSFORM_3D
	out.mesh = mesh
	out.instance_count = places.size()
	for i in places.size():
		out.set_instance_transform(i, places[i])
	return out


func _fleet() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://addons/anka_world/props/gelcoat.gdshader")
	var cloth := ShaderMaterial.new()
	cloth.shader = load("res://addons/anka_world/props/sailcloth.gdshader")
	# Compass bearings: 0 is north (−Z here), 90 east (+X).
	var wind: float = spec.boats.wind_from
	for row in spec.boats.moored:
		var style: Dictionary = row.merged({"rig": "moored"})
		_launch(row, [Sloop.build(style, paint, cloth)], deg_to_rad(-wind))
	for row in spec.boats.sailing:
		var legs := []
		for bearing in [row.course, row.course + 180.0]:
			var off := wrapf(wind - bearing, -180.0, 180.0)
			# Sails fill away from the wind and are let out as it draws aft.
			var style: Dictionary = row.merged({"rig": "sailing", "tack": -1.0 if off > 0.0 else 1.0,
				"sheet": clampf(remap(absf(off), 45.0, 170.0, 9.0, 62.0), 9.0, 62.0)})
			legs.append(Sloop.build(style, paint, cloth))
		_launch(row, legs, deg_to_rad(-row.course))


func _launch(row: Dictionary, meshes: Array, yaw: float) -> void:
	var p := Sloop.profile(row)
	var node := Node3D.new()
	add_child(node)
	var skins := []
	for mesh in meshes:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.scale = Vector3.ONE * row.get("scale", 1.0)
		node.add_child(part)
		skins.append(part)
	var ride := Float.new()
	var size: float = row.get("scale", 1.0)
	ride.length = p.waterline * size
	ride.beam = p.beam * size
	# A keelboat's roll slows with its beam, pitch with its length.
	ride.roll_period = 1.05 * ride.beam
	ride.pitch_period = 0.3 * ride.length
	boats.append({"node": node, "skins": skins, "ride": ride, "row": row, "yaw": yaw, "size": size, "spec": p})


# Height of the open sea over still water: the offshore branch of waveHeight
# in src/swell.js, which the water shader draws.
static func sea(x: float, z: float, t: float, wind: float) -> float:
	return (0.246 * sin(x * 0.058 + z * 0.227 + 1.29 * t) + 0.132 * sin(z * 0.396 - x * 0.137 + 1.57 * t)) * (1.0 + 0.56 * wind)


# Out on the course, round, back on the other tack and round again.
static func track(row: Dictionary, seconds: float) -> Dictionary:
	var run: float = row.run
	var turn := 16.0
	var lap := 2.0 * run + TAU * turn
	var s := fposmod(row.start * lap + seconds * row.speed, lap)
	var x := turn
	var y := 0.0
	var head := 0.0
	var leg := 0
	if s < run:
		y = s - run * 0.5
	elif s < run + PI * turn:
		var a := (s - run) / turn
		x = cos(a) * turn
		y = run * 0.5 + sin(a) * turn
		head = a
		leg = 0 if a < PI * 0.5 else 1
	elif s < 2.0 * run + PI * turn:
		x = -turn
		y = run * 0.5 - (s - run - PI * turn)
		head = PI
		leg = 1
	else:
		var a := (s - 2.0 * run - PI * turn) / turn
		x = -cos(a) * turn
		y = -run * 0.5 - sin(a) * turn
		head = PI + a
		leg = 1 if a < PI * 0.5 else 0
	# Course frame: y ahead, x to starboard. Turning to port raises yaw.
	var yaw := deg_to_rad(-row.course)
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	return {"at": Vector2(row.at[0], row.at[1]) + ahead * y + right * x, "yaw": yaw + head, "leg": leg}


func sync(pacific, eye: Vector3, rain: float, night: float, dt: float) -> void:
	for mat in finishes:
		mat.set_shader_parameter("rain", rain)
	var here: Vector3 = eye * pier.transform
	pier.visible = Vector3(maxf(absf(here.x) - 17.0, 0.0), here.y, here.z - clampf(here.z, -7.0, 222.0)).length() < SIGHT
	glow.set_shader_parameter("night", night)
	_light(here, night)
	var seconds: float = pacific.clock
	var origin: Vector3 = pacific.ORIGIN
	var surface := func(x: float, z: float, t: float) -> float: return sea(x + origin.x, z + origin.z, t, rain)
	var wind := deg_to_rad(-spec.boats.wind_from)
	for boat in boats:
		var row: Dictionary = boat.row
		var at := Vector2(row.at[0], row.at[1])
		var yaw: float = boat.yaw
		var heel := 0.0
		if row.has("run"):
			var now := track(row, seconds)
			at = now.at
			yaw = now.yaw
			for i in 2: boat.skins[i].visible = i == now.leg
			var off := wrapf(wind - yaw, -PI, PI)
			# Most when the wind is on the beam, least running before it.
			heel = -signf(off) * deg_to_rad(13.0 + 6.0 * rain) * pow(absf(sin(off)), 0.7) * (1.0 + 0.12 * sin(seconds * 0.31 + row.start * 20.0))
		else:
			# At anchor a boat hunts slowly from side to side.
			yaw += 0.2 * sin(seconds * 0.052 + at.x) + 0.07 * sin(seconds * 0.137 + at.y)
		boat.node.visible = Vector2(eye.x, eye.z).distance_to(at) < 1500.0
		boat.at = at
		boat.yaw_now = yaw
		if boat.node.visible:
			boat.node.global_transform = boat.ride.ride(surface, at, yaw, heel, pacific.DATUM, seconds, dt)
	_mirror(pacific, eye)


# The nearest boats, as the water shader mirrors them.
func _mirror(pacific, eye: Vector3) -> void:
	var near := boats.duplicate()
	near.sort_custom(func(a, b): return a.at.distance_squared_to(Vector2(eye.x, eye.z)) < b.at.distance_squared_to(Vector2(eye.x, eye.z)))
	var cards := PackedVector4Array()
	var looks := PackedVector4Array()
	for boat in near.slice(0, 6):
		var p: Dictionary = boat.spec
		var view := (boat.at - Vector2(eye.x, eye.z)).normalized() as Vector2
		var ahead := Vector2(-sin(boat.yaw_now), -cos(boat.yaw_now))
		var side := absf(ahead.cross(view))
		var hull := lerpf(p.beam * 0.8, p.length * 0.94, side) * boat.size as float
		var sailing: bool = boat.row.has("run")
		cards.append(Vector4(boat.at.x + pacific.ORIGIN.x, boat.at.y + pacific.ORIGIN.z, hull, (p.i if sailing else 0.0) * boat.size))
		looks.append(Vector4(p.freeboard * 1.25 * boat.size, lerpf(1.1, p.e + 0.4, side) * boat.size, Color(p.hull).srgb_to_linear().get_luminance() * 0.8, 0.62))
	pacific.water.set_shader_parameter("anka_vessels", cards)
	pacific.water.set_shader_parameter("anka_vessel_look", looks)


func _light(here: Vector3, night: float) -> void:
	var lit := night > 0.02 and pier.visible
	if not lit:
		for pool in pools: pool.visible = false
		return
	var order := range(lamp_places.size())
	order.sort_custom(func(a, b): return lamp_places[a].origin.distance_squared_to(here) < lamp_places[b].origin.distance_squared_to(here))
	# Fade the farthest out before it changes places with the next.
	var edge: float = lamp_places[order[LIGHTS]].origin.distance_to(here)
	for i in LIGHTS:
		var place := lamp_places[order[i]]
		pools[i].position = place.origin + place.basis.z * 0.25
		pools[i].light_energy = spec.lamp.light * night * smoothstep(0.0, 4.0, edge - place.origin.distance_to(here))
		pools[i].visible = pools[i].light_energy > 0.005

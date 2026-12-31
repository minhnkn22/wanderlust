extends Node3D
## Resting northern elephant seals. Surveyed patches are rectangles in local XZ,
## relative to the anchor. Only suitable ground gets populated, up to each limit.
const Seal := preload("./elephant_seal.gd")
const Simple := preload("../display/simple.gd")
const Bank := preload("../audio/bank.gd")
const COATS := ["ac9773", "d1bd94", "8f7958", "b8ab8a", "79674e", "9e8b71", "d2c4a7"]
const MAX_SEALS := 80
const REACH := 2.16
const FLANK := .69
var patches := [{"sand": Rect2(-11,-5,22,10), "limit": 36}]
var seals: Array[Dictionary] = []
var loss := 0.0
var _rng := RandomNumberGenerator.new()
var _fur := ShaderMaterial.new()
var _bank: RefCounted
var _voice: AudioStreamPlayer3D
var _age := 0.0
var _next := 2.0
var _start := -100.0
var _caller := -1
var _duration := 0.0


func _ready() -> void:
	set_process(not seals.is_empty())


func setup(ground, centre: Vector3, water: float, sounds := "", variation := 221) -> int:
	if not seals.is_empty() or not centre.is_finite() or not is_finite(water): return 0
	_rng.seed = variation
	for patch: Dictionary in patches:
		var sand: Rect2 = patch.sand
		sand.position += Vector2(centre.x, centre.z)
		_fill(ground, sand, water, clampi(patch.limit, 0, MAX_SEALS - seals.size()))
	if seals.is_empty(): return 0
	_fur.shader = preload("./elephant_seal.gdshader")
	_batch(true)
	_batch(false)
	_contact(ground)
	if (not sounds.is_empty() and FileAccess.file_exists(sounds.path_join("sounds.json"))
			and FileAccess.file_exists(sounds.path_join("sounds.bin"))):
		_bank = Bank.open(sounds.path_join("sounds.json"), sounds.path_join("sounds.bin"))
		if _bank and not _bank.clips.get("call", []).is_empty():
			_voice = AudioStreamPlayer3D.new()
			_voice.unit_size = 14.
			_voice.max_distance = 135.
			add_child(_voice)
	set_process(true)
	return seals.size()


func _fill(ground, sand: Rect2, tide: float, limit: int) -> void:
	var added := 0
	for trial in limit * 24:
		if added == limit: break
		var p := sand.position + sand.size * Vector2(_rng.randf(), _rng.randf())
		var bull := added % 11 == 0 and trial < 22 + added*6
		var size := _rng.randf_range(3.86,4.4) if bull else _rng.randf_range(2.1,3.18)
		var unit := size / Seal.LENGTH
		var axis := Vector2.from_angle(_rng.randf_range(-PI,PI))
		# Capsules include both extended flipper tips and the swept muzzle.
		var a := p - axis * REACH * unit
		var b := p + axis * REACH * unit
		var radius := FLANK * unit
		if _crowded(a,b,radius,p,unit): continue
		var pose := _rest(ground, tide, p, axis, unit)
		if pose == Transform3D(): continue
		var coat := Color(COATS[_rng.randi() % COATS.size()])
		if bull: coat = coat.darkened(.18)
		var phase := Color(_rng.randf(), _rng.randf(), _rng.randf(), seals.size()/255.)
		seals.append({"centre": p, "unit": unit, "pose": pose, "a": a, "b": b, "radius": radius,
			"bull": bull, "tone": coat, "phase": phase})
		added += 1


func _crowded(a: Vector2, b: Vector2, radius: float, p: Vector2, unit: float) -> bool:
	for other: Dictionary in seals:
		var span := (REACH + FLANK) * (unit + float(other.unit))
		if p.distance_squared_to(other.centre) > span * span: continue
		var near := Geometry2D.get_closest_points_between_segments(a,b,other.a,other.b)
		if near[0].distance_to(near[1]) < radius + other.radius: return true
	return false


static func _rest(ground, tide: float, p: Vector2, axis: Vector2, unit: float) -> Transform3D:
	var r := Seal.HALF_SPAN * unit
	if not ground.knows(p.x - r, p.y - r) or not ground.knows(p.x + r, p.y + r): return Transform3D()
	var y: float = ground.height_at(p.x,p.y)
	if not is_finite(y) or y < tide+.17 or y > tide+2.: return Transform3D()
	var dx: float = ground.height_at(p.x+.5,p.y) - ground.height_at(p.x-.5,p.y)
	var dz: float = ground.height_at(p.x,p.y+.5) - ground.height_at(p.x,p.y-.5)
	var slope := Vector2(dx,dz)
	if not slope.is_finite() or slope.length() > .29: return Transform3D()
	var along := Vector3(axis.x, slope.dot(axis), axis.y).normalized()
	var up := Vector3(-dx,1.,-dz).normalized()
	var pose := Transform3D(Basis(along,up,along.cross(up)).scaled(Vector3.ONE*unit), Vector3(p.x,y,p.y))
	for i in 9:
		for j in [-1.,0.,1.]:
			var q := pose * Vector3(Seal.HALF_SPAN * (i*.25-1.), 0., j*.52)
			if not ground.knows(q.x,q.z): return Transform3D()
			var h: float = ground.height_at(q.x,q.z)
			if not is_finite(h) or h < tide+.10 or absf(q.y-h) > .073 * unit: return Transform3D()
	return pose


func _batch(bull: bool) -> void:
	var members := seals.filter(func(a: Dictionary): return a.bull == bull)
	if members.is_empty(): return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = Seal.build(bull)
	batch.use_colors = true
	batch.use_custom_data = true
	batch.instance_count = members.size()
	for i in members.size():
		batch.set_instance_transform(i,members[i].pose)
		batch.set_instance_color(i,members[i].tone)
		batch.set_instance_custom_data(i,members[i].phase)
	var group := MultiMeshInstance3D.new()
	group.multimesh = batch
	group.extra_cull_margin = 1.7
	group.material_override = _fur
	group.visibility_range_end = 190.
	add_child(group)


# A diffuse shadow where the sand meets the belly. Keep it shorter and
# fainter under the flippers and muzzle, which can leave the ground.
static func _print_material() -> Material:
	var ink := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	for i in ink.get_width():
		var x := (i / 63. - .5) * 4.64
		var weight := smoothstep(-2.07, -.32, x) * (1. - smoothstep(.89, 2.24, x))
		var taper := smoothstep(-2.32, -1.73, x) * (1. - smoothstep(1.65, 2.32, x))
		var spread := .47 + .48 * weight
		for j in ink.get_height():
			var z := absf(j / 31. - .5) * 1.9
			var strength := taper * (.32 + .53 * weight) * (1. - smoothstep(.24, spread, z))
			ink.set_pixel(i,j,Color(0,0,0,strength))
	ink.generate_mipmaps()
	var picture := ImageTexture.create_from_image(ink)
	picture.set_meta(&"dark", true)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.texture_repeat = false
	material.albedo_texture = picture
	return Simple.shade(material)


# Project all patches onto the same terrain as the animals in one draw.
func _contact(ground) -> void:
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var triangles := PackedInt32Array()
	for body: Dictionary in seals:
		var rest: Transform3D = body.pose
		for j in 5:
			for i in 13:
				var at := Vector2(i/12., j/4.)
				var p := rest * Vector3((at.x - .5) * 4.64, 0., (at.y - .5) * 1.9)
				if ground.knows(p.x, p.z):
					var h: float = ground.height_at(p.x, p.z)
					if is_finite(h): p.y = h
				var n := vertices.size()
				vertices.append(p + Vector3.UP * .012)
				uv.append(at)
				if i < 12 and j < 4:
					triangles.append_array([n,n+1,n+13, n+13,n+1,n+14])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = "Contact"
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.mesh = mesh
	node.material_override = _print_material()
	node.visibility_range_end = 100.
	add_child(node)


func _process(delta: float) -> void:
	_age += delta
	_fur.set_shader_parameter("seconds", _age)
	if _voice == null: return
	# Choose an animal before its call, leaving time for the head to rise.
	if _age >= _next:
		_caller = (_caller + 1 + _rng.randi() % maxi(1,seals.size()-1)) % seals.size()
		_fur.set_shader_parameter("caller", float(_caller))
		_voice.position = seals[_caller].pose * Vector3(2.,1.,0.)
		_voice.stream = _bank.take("call").stream
		_start = _age + .74
		_duration = _voice.stream.get_length()
		_next = _age + _rng.randf_range(9.0,21.)
	_voice.volume_db = Bank.gain(67. - loss)
	var t := _age - _start
	if t >= 0. and _age - delta < _start: _voice.play()
	var call := smoothstep(-.74,.0,t) * (1. - smoothstep(_duration, _duration + 1.1,t))
	_fur.set_shader_parameter("call_pose", call * .85)

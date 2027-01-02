extends Node3D
## Light of hundreds of street lamps for the price of a few: real lights without shadows for the nearest, and for all others a pool
## on the ground drawn as one picture, which is where nearly all of a lamp's light is seen.
##
##   lamps.setup([[head, height], ...], {"tone": "ffd9a0"})
##   lamps.night = 1.0                                         # 0 by day
##   lamps.update(eye)                                         # every frame
##   lamps.reach([wall, leaf])                                 # materials that include lamplight.gdshaderinc and are lit from afar

const Surroundings := preload("../surroundings.gd")
const HERE := "res://addons/anka_world/roadside/"
const DEFAULTS := {
	"lights": 16, "tone": "ffd6a1", "energy": 14.0, "reach": 2.4, "pool": 0.14,
	"far": 2500.0, "block": 250.0, "head": 260.0, "spill": 0.5, "cell": 4.0,
	# Opt-in evening & wet-street settings (off/unchanged by default).
	"cull_pools": false,
	"halo": 0.0,
	"halo_far": 900.0,
	"wet_pool": 1.0,
	"wet_specular": 0.6,
	"dark_stop": 1.0,
}
var profile := {}
var night := 0.0:
	set(value):
		night = value
		_sync_pool_night()
		_star.set_shader_parameter("night", night * float(profile.get("head", 0.0)))
		var halo_gain := float(profile.get("halo", 0.0))
		if halo_gain > 0.0:
			_halo.set_shader_parameter("night", night * halo_gain)
			var show_halo := night > 0.02
			for node in _halos:
				node.visible = show_halo
		var tone := Color(profile.get("tone", "ffffff")).srgb_to_linear()
		var spill := Vector3(tone.r, tone.g, tone.b) * night * float(profile.get("spill", 0.0))
		for id in _reached.keys():
			var mat: ShaderMaterial = _reached[id].get_ref()
			if mat: mat.set_shader_parameter("anka_lamp_tone", spill)
			else: _reached.erase(id)
		visible = night > 0.001
		# Whoever turns the light on after the eye has come to rest still gets the nearest lamps.
		update(_eye)
## Air dampness multiplier for lamp halos (1.0 in normal evening haze, ~2.4 in heavy rain).
var damp := 1.0:
	set(value):
		damp = value
		if not _halos.is_empty():
			_halo.set_shader_parameter("damp", damp)
## Surface wetness (0..1): dims far lamp pools (via `wet_pool`) and softens near lamp speculars (via `wet_specular`).
var wet := 0.0:
	set(value):
		wet = clampf(value, 0.0, 1.0)
		_sync_pool_night()
		var spec := lerpf(0.6, float(profile.get("wet_specular", 0.6)), wet)
		for light in _lights:
			light.light_specular = spec
var _heads := PackedVector3Array()
var _high := PackedFloat32Array()
var _lights: Array[SpotLight3D] = []
var _look := ShaderMaterial.new()
var _star := ShaderMaterial.new()
var _halo := ShaderMaterial.new()
var _halos: Array[MultiMeshInstance3D] = []
var _blocks: Array[MultiMeshInstance3D] = []
var _near_grid := {}
var _opens := 1.0
var _stood := Vector3.INF
var _reached: Dictionary[int, WeakRef] = {}
var _map: ImageTexture
var _box := Vector4(0, 0, 1, 1)
var _sorted := Vector3.INF
var _eye := Vector3.ZERO


static func _pool_shader(cull_near: bool) -> Shader:
	if not cull_near:
		return preload("pool.gdshader")
	var out := Shader.new()
	out.code = FileAccess.get_file_as_string(HERE + "pool.gdshader").replace("shader_type spatial;", "shader_type spatial;\n#define ANKA_POOL_CULL")
	return out


func _sync_pool_night() -> void:
	var pool_gain := float(profile.get("pool", 0.1))
	var wet_factor := lerpf(1.0, float(profile.get("wet_pool", 1.0)), smoothstep(0.0, 0.6, wet))
	_look.set_shader_parameter("night", night * pool_gain * wet_factor)


## World positions of every lamp head registered with `setup()` (one shared source of truth).
func heads() -> PackedVector3Array:
	return _heads


## Sum of nearby street-lamp proximity weights (each lamp contributes 0 at 50 m up to 1 within 15 m).
func nearby_light(eye: Vector3) -> float:
	var here := Vector2i((Vector2(eye.x, eye.z) / 50.0).floor())
	var total := 0.0
	for x in range(-1, 2):
		for z in range(-1, 2):
			for head: Vector3 in _near_grid.get(here + Vector2i(x, z), PackedVector3Array()):
				total += smoothstep(50.0, 15.0, head.distance_to(eye))
	return total


## Darkness share away from street lamps in [0, 1]: 0 on a well-lit street (`full_count` nearby), 1 in the dark.
func unlit_share(eye: Vector3, full_count := 6.0) -> float:
	return 1.0 - clampf(nearby_light(eye) / maxf(full_count, 0.01), 0.0, 1.0)


## Smooth night exposure multiplier for `LightRig.opens` (1.0 on lit streets, up to `dark_stop` in dark areas).
## Snaps immediately on camera cuts (`cut = true` or jumps > 30 m).
func exposure_open(eye: Vector3, dark_stop := -1.0, cut := false) -> float:
	var stop := float(profile.get("dark_stop", 1.0)) if dark_stop < 0.0 else dark_stop
	var to := lerpf(stop, 1.0, clampf(nearby_light(eye) / 6.0, 0.0, 1.0))
	_opens = to if cut or eye.distance_to(_stood) > 30.0 else move_toward(_opens, to, 0.04)
	_stood = eye
	return _opens


## Number of MultiMesh draw blocks created for lamp halos (0 when `halo <= 0`).
func halo_draw_calls() -> int:
	if not visible or _halos.is_empty() or not _halos[0].visible:
		return 0
	return _halos.size()


func setup(rows: Array, more := {}) -> void:
	for light in _lights: light.free()
	for block in _blocks: block.free()
	_lights.clear()
	_blocks.clear()
	for ref in _reached.values():
		var mat: ShaderMaterial = ref.get_ref()
		if mat:
			mat.set_shader_parameter("anka_lamp_tone", Vector3.ZERO)
			mat.set_shader_parameter("anka_lamp_map", null)
	_reached.clear()
	_map = null
	_sorted = Vector3.INF
	_stood = Vector3.INF
	profile = DEFAULTS.merged(more, true)
	_heads.clear()
	_high.clear()
	_near_grid.clear()
	_halos.clear()
	for row in rows:
		var h: Vector3 = row[0]
		_heads.append(h)
		_high.append(row[1])
		var cell_key := Vector2i((Vector2(h.x, h.z) / 50.0).floor())
		if not _near_grid.has(cell_key):
			_near_grid[cell_key] = PackedVector3Array()
		_near_grid[cell_key].append(h)
	for i in int(profile.lights):
		var light := SpotLight3D.new()
		light.light_color = Color(profile.tone)
		light.spot_angle = 68.0
		light.spot_angle_attenuation = 0.7
		light.spot_attenuation = 1.1
		light.rotation.x = -PI / 2
		light.shadow_enabled = false
		light.light_specular = lerpf(0.6, float(profile.wet_specular), wet)
		add_child(light)
		_lights.append(light)
	_look.shader = _pool_shader(bool(profile.cull_pools))
	_look.set_shader_parameter("tone", Color(profile.tone))
	var blocks := {}
	for i in _heads.size():
		var key := Vector2i(floori(_heads[i].x / profile.block), floori(_heads[i].z / profile.block))
		if not blocks.has(key): blocks[key] = []
		blocks[key].append(i)
	_star.shader = preload("star.gdshader")
	_star.set_shader_parameter("tone", Color(profile.tone))
	var make_halos := float(profile.halo) > 0.0
	if make_halos:
		_halo.shader = preload("halo.gdshader")
		_halo.set_shader_parameter("tone", Color(profile.tone))
		_halo.set_shader_parameter("damp", damp)
	var dot := QuadMesh.new()
	_draw_map()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	for key in blocks:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = plane
		many.instance_count = blocks[key].size()
		for k in blocks[key].size():
			var i: int = blocks[key][k]
			var wide: float = _high[i] * float(profile.reach)
			many.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(wide, 1, wide)), Vector3(_heads[i].x, 0.16, _heads[i].z)))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = _look
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = profile.far
		add_child(node)
		_blocks.append(node)
		var points := MultiMesh.new()
		points.transform_format = MultiMesh.TRANSFORM_3D
		points.mesh = dot
		points.instance_count = blocks[key].size()
		for k in blocks[key].size(): points.set_instance_transform(k, Transform3D(Basis(), _heads[blocks[key][k]]))
		var stars := MultiMeshInstance3D.new()
		stars.multimesh = points
		stars.material_override = _star
		stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stars.extra_cull_margin = 2.0
		add_child(stars)
		_blocks.append(stars)
		if make_halos:
			var glow_mesh := MultiMesh.new()
			glow_mesh.transform_format = MultiMesh.TRANSFORM_3D
			glow_mesh.mesh = dot
			glow_mesh.instance_count = blocks[key].size()
			for k in blocks[key].size():
				glow_mesh.set_instance_transform(k, Transform3D(Basis(), _heads[blocks[key][k]]))
			var halos := MultiMeshInstance3D.new()
			halos.multimesh = glow_mesh
			halos.material_override = _halo
			halos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			halos.extra_cull_margin = 8.0
			halos.visibility_range_end = float(profile.halo_far)
			halos.layers = Surroundings.SMALL
			halos.visible = false
			add_child(halos)
			_blocks.append(halos)
			_halos.append(halos)
	night = 0.0


# How bright it is about five metres above the ground, from all lamps together.
func _draw_map() -> void:
	if _heads.is_empty(): return
	var low := Vector2(INF, INF)
	var high := -low
	for h in _heads:
		low = low.min(Vector2(h.x, h.z))
		high = high.max(Vector2(h.x, h.z))
	low -= Vector2(40, 40)
	high += Vector2(40, 40)
	var cell := float(profile.cell)
	var wide := int((high.x - low.x) / cell) + 1
	var deep := int((high.y - low.y) / cell) + 1
	var sum := PackedFloat32Array()
	sum.resize(wide * deep)
	for i in _heads.size():
		var at := (Vector2(_heads[i].x, _heads[i].z) - low) / cell
		var reach_ := _high[i] * 3.0 / cell
		for z in range(maxi(0, int(at.y - reach_)), mini(deep, int(at.y + reach_) + 2)):
			for x in range(maxi(0, int(at.x - reach_)), mini(wide, int(at.x + reach_) + 2)):
				var r := Vector2(x + 0.5 - at.x, z + 0.5 - at.y).length() * cell / _high[i]
				if r < 3.0: sum[z * wide + x] += pow(1.0 + r * r, -1.5) * (1.0 - r / 3.0)
	var bytes := PackedByteArray()
	bytes.resize(sum.size())
	for i in sum.size(): bytes[i] = int(minf(sum[i], 1.5) / 1.5 * 255.0)
	_map = ImageTexture.create_from_image(Image.create_from_data(wide, deep, false, Image.FORMAT_R8, bytes))
	_box = Vector4(low.x, low.y, wide * cell, deep * cell)


## Lets these materials feel the lamps. Their shaders include lamplight.gdshaderinc.
func reach(materials: Array) -> void:
	for mat in materials:
		mat.set_shader_parameter("anka_lamp_map", _map)
		mat.set_shader_parameter("anka_lamp_box", _box)
		_reached[mat.get_instance_id()] = weakref(mat)
	night = night


func update(eye: Vector3) -> void:
	_eye = eye
	if not visible: return
	if eye.distance_to(_sorted) > 4.0:
		_sorted = eye
		var near := []
		for i in _heads.size():
			var d := eye.distance_squared_to(_heads[i])
			if d < 14400.0: near.append([d, i])
		near.sort_custom(func(a, b): return a[0] < b[0])
		var last := 60.0
		for k in _lights.size():
			_lights[k].visible = k < near.size()
			if not _lights[k].visible: continue
			var i: int = near[k][1]
			_lights[k].position = _heads[i]
			_lights[k].spot_range = _high[i] * 2.6
			_lights[k].set_meta("high", _high[i])
			if k == _lights.size() - 1: last = sqrt(near[k][0])
		# The pools begin where the real lights end.
		_look.set_shader_parameter("begin", Vector2(last * 0.75, last))
		_look.set_shader_parameter("eye", eye)
		for light in _lights:
			if light.visible: light.set_meta("share", smoothstep(last, last * 0.75, eye.distance_to(light.position)))
	for light in _lights:
		if light.visible: light.light_energy = float(profile.energy) * night * pow(float(light.get_meta("high")) / 8.0, 1.3) * float(light.get_meta("share", 1.0))

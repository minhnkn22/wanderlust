extends MultiMeshInstance3D
## Mist and water drops thrown up behind tyres of vehicles moving on a wet road.
## One MultiMesh draw call for all nearby vehicles; hidden (zero draw calls) when the
## road is dry or no vehicle exceeds `slow` m/s.
##
##   var spray := Spray.new()
##   add_child(spray)
##   lamps.reach([spray.look])               # street-lamp illumination on mist
##   beams.spray = spray                     # passing headlight/tail-lamp scatter
##   spray.step(dt, eye, movers, wet.amount, day_light)

const DEFAULT_REACH := 50.0
const DEFAULT_MOST := 8
const MIST := 16
const DROPS := 9
const DEFAULT_SLOW := 3.5

var reach := DEFAULT_REACH
var most := DEFAULT_MOST:
	set(value):
		most = maxi(value, 1)
		if multimesh != null:
			multimesh.instance_count = most * 4
var slow := DEFAULT_SLOW
## Optional warmup frames drawing one zero-water instance after startup so the first rain compiles no shader mid-drive.
var warmup := 0
var look := ShaderMaterial.new()

var _seconds := 0.0


func _init() -> void:
	look.shader = preload("spray.gdshader")
	look.set_shader_parameter("cloud", _cloud())
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _bundle()
	multimesh.instance_count = most * 4
	multimesh.visible_instance_count = 0
	material_override = look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Receive nearby vehicle lamp positions, linear colours and forward directions (called by `roadside/beams.gd`).
func set_car_lamps(lamps: PackedVector4Array, tones: PackedVector3Array, ways: PackedVector3Array, count := -1) -> void:
	var n := mini(lamps.size(), 12) if count < 0 else mini(count, 12)
	var l := lamps.duplicate()
	var t := tones.duplicate()
	var w := ways.duplicate()
	l.resize(12)
	t.resize(12)
	w.resize(12)
	look.set_shader_parameter("anka_spray_cars", n)
	look.set_shader_parameter("anka_spray_car_lamps", l)
	look.set_shader_parameter("anka_spray_car_tones", t)
	look.set_shader_parameter("anka_spray_car_ways", w)


## `movers`: Array of `[distance, pose, {kind, v}]` (as from `roadside/beams.gd` `near`) or `{pose, kind, v}`, nearest first.
## `water`: 0 for a dry road, up to 1 when soaked. `light`: linear light on a white card outside.
func step(dt: float, eye: Vector3, movers: Array, water: float, light: Vector3) -> void:
	_seconds = fposmod(_seconds + maxf(dt, 0.0), 850.0)
	var n := 0
	var limit := multimesh.instance_count
	if water > 0.05:
		for i in mini(movers.size(), most):
			var item = movers[i]
			var dist: float
			var at: Transform3D
			var rec: Dictionary
			if item is Array:
				dist = float(item[0])
				at = item[1]
				rec = item[2]
			elif item is Dictionary and item.has("pose"):
				at = item.pose
				dist = at.origin.distance_to(eye)
				rec = item
			else:
				continue
			if dist > reach:
				continue
			var speed := float(rec.get("v", 0.0))
			var pace := absf(speed)
			if pace < slow:
				continue
			var kind: Dictionary = rec.get("kind", {})
			var bike: bool = kind.get("as", "car") == "motorcycle"
			var length := float(kind.get("length", 4.4))
			var half := float(kind.get("axles", length * 0.6)) * 0.5
			var aside := 0.0 if bike else float(kind.get("width", 1.8)) * 0.4
			var share := (0.65 if bike else 1.0) * smoothstep(0.05, 0.6, water)
			var basis := at.basis.rotated(Vector3.UP, PI) if speed < 0.0 else at.basis
			for front in [false, true]:
				for s: float in ([0.0] if bike else [-1.0, 1.0]):
					if n >= limit:
						break
					multimesh.set_instance_transform(n, Transform3D(basis, at.origin + basis.z * (half * (-1.0 if front else 1.0) + 0.25) + basis.x * aside * s))
					multimesh.set_instance_custom_data(n, Color(pace, share * (0.4 if front else 1.0), -s, fposmod(i * 0.317 + n * 0.173, 1.0)))
					n += 1
	if n == 0 and warmup > 0:
		multimesh.set_instance_transform(0, Transform3D(Basis(), eye))
		multimesh.set_instance_custom_data(0, Color(0.0, 0.0, 0.0, 0.0))
		n = 1
	warmup = maxi(warmup - 1, 0)
	visible = n > 0
	if not visible:
		multimesh.visible_instance_count = 0
		return
	multimesh.visible_instance_count = n
	custom_aabb = AABB(eye - Vector3(reach, 10.0, reach), Vector3(reach, 10.0, reach) * 2.0)
	look.set_shader_parameter("seconds", _seconds)
	look.set_shader_parameter("day", light)


## Active wheel plume instances currently drawn (0 when dry or stationary).
func active_wheels() -> int:
	return multimesh.visible_instance_count if visible else 0


static func _bundle() -> ArrayMesh:
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var which := PackedVector2Array()
	for i in MIST + DROPS:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			at.append(Vector3(c.x - 0.5, 0.5 - c.y, 0.0))
			uv.append(c)
			which.append(Vector2(i + 1, 0.0 if i < MIST else 1.0))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = at
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TEX_UV2] = which
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh


static func _cloud() -> ImageTexture:
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var bytes := PackedByteArray()
	bytes.resize(64 * 64)
	for i in bytes.size():
		bytes[i] = dice.randi() & 255
	var image := Image.create_from_data(64, 64, false, Image.FORMAT_L8, bytes)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

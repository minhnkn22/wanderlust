extends Node3D
## Night headlight beams, tail-lamp ground glow, lamp halos and wet-road lamp lists
## for nearby traffic in a single MultiMesh draw call (zero draw calls by day).
##
##   var beams := Beams.new()
##   add_child(beams)
##   beams.setup(paving, spray)
##   beams.step(eye, night, vehicles, wet_amount, rain_amount, skyline)
##
## `vehicles` is an Array of Dictionaries `{pose: Transform3D, kind: {length, width, as?}, brake?: bool, id?: int, v?: float}`
## or use `step_traffic(eye, night, traffic, wet_amount, rain_amount, skyline)` with `streets/traffic.gd`.

const DEFAULT_REACH := 130.0
const DEFAULT_MOST := 40
const DEFAULT_IN_WATER := 12
const DEFAULT_HEAD := Vector3(1.0, 0.95, 0.86)
const DEFAULT_TAIL := Vector3(1.0, 0.055, 0.03)

var reach := DEFAULT_REACH
var most := DEFAULT_MOST
var in_water := DEFAULT_IN_WATER
var head_tone := DEFAULT_HEAD
var tail_tone := DEFAULT_TAIL

## Optional `paving/paving.gd` whose `car_lamps()` receives visible wet-road vehicle streaks.
var paving: RefCounted
## Optional `weather/spray.gd` whose `set_car_lamps()` receives vehicle lamp positions and aim directions.
var spray: Node
## Optional extra ShaderMaterials receiving `anka_car_count`, `anka_car_lamps`, `anka_car_tones`.
var street_materials: Array[ShaderMaterial] = []

## Vehicles within `reach`, sorted nearest first: `[distance, pose, row]`.
## Populated at night, or by day when `wet > 0.05` and `spray != null`, so `weather/spray.gd` can reuse it.
var near: Array = []
## Last wet-road lamp list pushed out (exposed for tests and custom consumers).
var seen_count := 0
var seen_lamps := PackedVector4Array()
var seen_tones := PackedVector3Array()
var seen_ways := PackedVector3Array()

var _look := ShaderMaterial.new()
var _many := MultiMesh.new()
var _node := MultiMeshInstance3D.new()
var _told := 0
var _hid := {}
var _turn := 0
var _ready_done := false


## Prepare the single MultiMesh draw call and bind optional paving/spray/material targets.
func setup(paving_ref: RefCounted = null, spray_node: Node = null, extra_materials := []) -> void:
	paving = paving_ref
	spray = spray_node
	street_materials.clear()
	for m in extra_materials:
		if m is ShaderMaterial:
			street_materials.append(m)
	if _ready_done:
		_many.instance_count = most * 6
		return
	_ready_done = true
	_look.shader = preload("beams.gdshader")
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.use_colors = true
	_many.use_custom_data = true
	_many.mesh = QuadMesh.new()
	_many.instance_count = most * 6
	_many.visible_instance_count = 0
	_node.multimesh = _many
	_node.material_override = _look
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_node)
	visible = false


## Update beams, halos and wet-road lamp lists from a `streets/traffic.gd` instance (duck-typed).
func step_traffic(eye: Vector3, night: float, traffic, wet := 0.0, rain := 0.0, occluder = null) -> void:
	if traffic == null:
		step(eye, night, [], wet, rain, occluder)
		return
	var rows: Array = []
	if night > 0.02 or (spray != null and wet > 0.05):
		for v: Dictionary in traffic.vehicles:
			if v.get("away", false):
				continue
			var at: Transform3D = traffic.pose(v)
			if at.origin.distance_to(eye) < reach:
				rows.append({"pose": at, "kind": v.kind, "brake": v.get("brake", false), "id": v.get("id", 0), "v": v.get("v", 0.0)})
	step(eye, night, rows, wet, rain, occluder)


## Update beams, halos and wet-road lamp lists from generic vehicle records.
## Each record in `vehicles` is `{pose: Transform3D, kind: {length, width, as?}, brake?: bool, id?: int, v?: float}`.
func step(eye: Vector3, night: float, vehicles: Array, wet := 0.0, rain := 0.0, occluder = null) -> void:
	if not _ready_done:
		setup(paving, spray, street_materials)
	visible = night > 0.02
	near = []
	if visible or (spray != null and wet > 0.05):
		_gather(eye, vehicles)
	if not visible:
		_many.visible_instance_count = 0
		_tell([])
		return
	_look.set_shader_parameter("damp", 1.0 + 0.9 * rain)
	var n := 0
	var limit := _many.instance_count
	var seen: Array = []
	_turn += 1
	var was := _hid
	_hid = {}
	var has_occluder: bool = occluder != null and occluder.has_method("hidden")
	for i in near.size():
		var row: Array = near[i]
		var at: Transform3D = row[1]
		var rec: Dictionary = row[2]
		var kind: Dictionary = rec.kind
		var bike: bool = kind.get("as", "car") == "motorcycle"
		var half: float = float(kind.get("length", 4.4)) * 0.5
		var side: float = 0.0 if bike else float(kind.get("width", 1.8)) * 0.36
		var ahead := -at.basis.z
		var key: int = int(rec.get("id", i))
		if seen.size() < in_water and wet > 0.01:
			if has_occluder:
				_hid[key] = was[key] if was.has(key) and i % 7 != _turn % 7 else occluder.hidden(eye, at.origin + Vector3.UP * 0.8)
			else:
				_hid[key] = false
		var share: float = smoothstep(reach, reach * 0.7, row[0]) * night
		var braking: bool = bool(rec.get("brake", false))
		for back in [false, true]:
			var way := -ahead if back else ahead
			var middle := at.origin + way * (half * (0.8 if bike else 0.95)) + Vector3.UP * (0.85 if back or bike else 0.7)
			var to_eye := eye - middle
			var faces := smoothstep(-0.1, 0.75, way.dot(to_eye.normalized()) if to_eye.length_squared() > 1e-6 else 1.0)
			var power := (0.4 if braking else 0.13) if back else 0.11
			if faces <= 0.0:
				continue
			for s in ([0.0] if bike else [-side, side]):
				if n >= limit:
					break
				_put(n, Transform3D(Basis.from_scale(Vector3.ONE * (0.7 if back else 1.1)), middle + at.basis.x * s), (tail_tone if back else head_tone) * power * faces * share, 0.0)
				n += 1
			if back and n < limit:
				_put(n, Transform3D(Basis(at.basis.x * (1.6 if bike else 3.0), way * -2.8, Vector3.UP), at.origin + way * (half * 0.9 + 1.4) + Vector3.UP * 0.07), tail_tone * (0.45 if braking else 0.24) * share, 2.0)
				n += 1
			if seen.size() < in_water and not _hid.get(key, true):
				seen.append([middle, (9.0 if braking else 4.0) if back else 9.0 * faces, tail_tone if back else head_tone, way])
		if n < limit:
			var lying := Basis(at.basis.x * 9.0, ahead * -17.0, Vector3.UP)
			_put(n, Transform3D(lying, at.origin + ahead * (half + 8.5) + Vector3.UP * 0.07), head_tone * (0.10 if bike else 0.2) * share * lerpf(1.0, 0.5, wet), 1.0)
			n += 1
	_many.visible_instance_count = n
	_many.custom_aabb = AABB(eye - Vector3(reach, 20.0, reach), Vector3(reach, 20.0, reach) * 2.0)
	_tell(seen if wet > 0.01 else [])


## Current visible quad instance count (0 by day).
func active_instances() -> int:
	return _many.visible_instance_count if visible else 0


func _gather(eye: Vector3, vehicles: Array) -> void:
	for rec in vehicles:
		if not rec is Dictionary or not rec.has("pose"):
			continue
		var at: Transform3D = rec.pose
		var far := at.origin.distance_to(eye)
		if far < reach:
			near.append([far, at, rec])
	near.sort_custom(func(a, b): return a[0] < b[0])
	near.resize(mini(near.size(), most))


func _put(i: int, at: Transform3D, tone: Vector3, lies: float) -> void:
	_many.set_instance_transform(i, at)
	_many.set_instance_color(i, Color(tone.x, tone.y, tone.z))
	_many.set_instance_custom_data(i, Color(lies, 0.0, 0.0, 0.0))


func _tell(seen: Array) -> void:
	if seen.is_empty() and _told == 0:
		return
	_told = seen.size()
	seen_count = _told
	var lamps := PackedVector4Array()
	var tones := PackedVector3Array()
	var ways := PackedVector3Array()
	var lamps_arr := []
	var tones_arr := []
	for one in seen:
		var lv := Vector4(one[0].x, one[0].y, one[0].z, one[1])
		lamps.append(lv)
		tones.append(one[2])
		ways.append(one[3])
		lamps_arr.append(lv)
		tones_arr.append(one[2])
	lamps.resize(in_water)
	tones.resize(in_water)
	ways.resize(in_water)
	seen_lamps = lamps
	seen_tones = tones
	seen_ways = ways
	if paving != null and paving.has_method("car_lamps"):
		paving.car_lamps(lamps_arr, tones_arr)
	if spray != null and spray.has_method("set_car_lamps"):
		spray.set_car_lamps(lamps, tones, ways, _told)
	for mat in street_materials:
		mat.set_shader_parameter("anka_car_count", _told)
		mat.set_shader_parameter("anka_car_lamps", lamps)
		mat.set_shader_parameter("anka_car_tones", tones)

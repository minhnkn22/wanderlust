extends Node3D
## Arrowheads on the ground along a way, from a step ahead of somebody to as far as they would look for a path, and a mark over its end.
##
##   arrows.setup(Color("ffe9b8"))
##   arrows.lay(path.way, walker.body, town.footing)     # a few times a second, or whenever it changes
##   arrows.mark(door)                                   # Vector3.INF takes it away
##   arrows.clear()

const Footpath := preload("footpath.gd")
const STEP := 1.3
const FROM := 1.5
const TO := 24.0
const LIFT := 0.035

## Where they lie now.
var places: Array[Transform3D] = []

var _paint := ShaderMaterial.new()
var _marks := MultiMeshInstance3D.new()
var _over := MeshInstance3D.new()
var _time := 0.0
var _shown := 0.0
var _wanted := false


func setup(colour := Color(1.0, 0.96, 0.86)) -> void:
	_paint.shader = preload("arrows.gdshader")
	_paint.set_shader_parameter("colour", colour)
	_paint.set_shader_parameter("shown", 0.0)
	_marks.multimesh = MultiMesh.new()
	_marks.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_marks.multimesh.use_custom_data = true
	_marks.multimesh.mesh = _head()
	_marks.multimesh.instance_count = int((TO - FROM) / STEP) + 1
	_marks.multimesh.visible_instance_count = 0
	# The same head, on its point.
	_over.mesh = _marks.multimesh.mesh
	_over.visible = false
	for node: GeometryInstance3D in [_marks, _over]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.top_level = true
		add_child(node)
	_marks.material_override = _paint
	# Nobody tells a single mesh how near it is, so it has a paint of its own that needs no telling.
	var flat := StandardMaterial3D.new()
	flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flat.albedo_color = Color(colour, 0.9)
	_over.material_override = flat


# A chevron 50 cm wide that points along -Z. UV.x is 0 on its outline and 1 on its spine.
static func _head() -> ArrayMesh:
	var out := PackedVector3Array()
	var uv := PackedVector2Array()
	for side in [-1.0, 1.0]:
		var tip := Vector3(0, 0, -0.26)
		var notch := Vector3(0, 0, -0.02)
		var back := Vector3(0.27 * side, 0, 0.26)
		var front := Vector3(0.27 * side, 0, 0.02)
		var a := (tip + notch) * 0.5
		var b := (back + front) * 0.5 - Vector3(0.04 * side, 0, 0.03)
		for row in [[tip, 0.0, front, 0.0, a, 1.0], [front, 0.0, b, 1.0, a, 1.0], [front, 0.0, back, 0.0, b, 1.0], [back, 0.0, notch, 0.0, b, 1.0], [notch, 0.0, a, 1.0, b, 1.0]]:
			for i in 3:
				out.append(row[i * 2])
				uv.append(Vector2(row[i * 2 + 1], 0))
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = out
	parts[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return mesh


func _process(dt: float) -> void:
	_time += dt
	_shown = move_toward(_shown, 1.0 if _wanted else 0.0, dt * 3.0)
	_paint.set_shader_parameter("shown", _shown)
	_marks.visible = _shown > 0.0
	if not _over.visible: return
	_over.rotation = Vector3(-PI / 2, _time * 1.2, 0)
	_over.position = _over.get_meta("at") + Vector3.UP * (0.07 * sin(_time * 2.2))


func clear() -> void:
	places.clear()
	_wanted = false
	_over.visible = false


func mark(at: Vector3, size := 1.0) -> void:
	_over.visible = at.is_finite()
	if not at.is_finite(): return
	_over.set_meta("at", at)
	_over.position = at
	_over.scale = Vector3.ONE * size


func lay(way: PackedVector3Array, from: Vector3, ground = null) -> void:
	var on := Footpath.along(way, from)
	places.clear()
	_wanted = not on.is_empty() and on.left > FROM
	if not _wanted: return
	# At fixed places along the way, so that they lie still while somebody walks over them.
	var next: float = ceilf((on.gone + FROM) / STEP) * STEP
	var so_far := 0.0
	var marks := _marks.multimesh
	var box := AABB(from, Vector3.ZERO)
	for i in range(1, way.size()):
		var long := way[i - 1].distance_to(way[i])
		while next <= so_far + long and next < on.gone + TO and places.size() < marks.instance_count:
			var at := way[i - 1].lerp(way[i], (next - so_far) / maxf(long, 0.001))
			var ahead := (way[i] - way[i - 1]).normalized()
			var right := Vector3(-ahead.z, 0, ahead.x).normalized()
			if ground != null:
				var y: float = ground.floor_height_at(at)
				if not is_nan(y):
					at.y = y
					var before: float = ground.floor_height_at(at + ahead * 0.3)
					var beside: float = ground.floor_height_at(at + right * 0.3)
					# The edge of a kerb is no slope.
					ahead.y = (before - y) / 0.3 if absf(before - y) < 0.12 else 0.0
					right.y = (beside - y) / 0.3 if absf(beside - y) < 0.12 else 0.0
			var up := right.cross(ahead).normalized()
			if up.y > 0.2 and ahead.length() > 0.01:
				var pose := Transform3D(Basis.looking_at(ahead.normalized(), up), at + up * LIFT)
				marks.set_instance_transform(places.size(), pose)
				marks.set_instance_custom_data(places.size(), Color(next, clampf(minf((TO - (next - on.gone)) / 8.0, (next - on.gone - FROM) / 1.0 + 0.3), 0.0, 1.0), 0, 0))
				box = box.expand(at)
				places.append(pose)
			next += STEP
		so_far += long
		if next >= on.gone + TO: break
	marks.visible_instance_count = places.size()
	marks.custom_aabb = box.grow(1.0)

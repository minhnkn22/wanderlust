extends "crumbs.gd"
## Sample only the window that actually burst. Reuse the fleet's ballistic
## glass, spin, skid, bounded heap count and clock. One draw per window.


var _fresh: Array[MultiMeshInstance3D] = []
var _birth_step := -1


func tick(dt: float) -> void:
	# A chassis impact is already at the end of this physics step.
	# Older clouds still advance, including when two windows pop together.
	if _birth_step == Engine.get_physics_frames():
		for cloud in _fresh:
			if is_instance_valid(cloud): cloud.set_meta("born", _clock + dt)
	_fresh.clear()
	super.tick(dt)


# Read the stock index streams once at attachment, outside the contact
# step. Glass finishes can span several windows on the same immutable mesh.
# Cache body-space triangles only. Each instance still samples its own
# opening, deformation, motion and break location at the time of failure.
const SURFACES := &"_anka_tempered_surfaces"


static func prepare(car) -> void:
	for pane in car.wreck.form.panes:
		if pane.what != "tempered": continue
		for part in car.body.parts:
			var node: MeshInstance3D = car.body.node(part, pane.finish)
			if node and pane.box.grow(.003).intersects(node.get_aabb()):
				if _surface(node.mesh, pane.box).area > 0.: break


static func _surface(mesh: Mesh, box: AABB) -> Dictionary:
	if not mesh.has_meta(SURFACES): mesh.set_meta(SURFACES, {})
	var cache: Dictionary = mesh.get_meta(SURFACES)
	if cache.has(box): return cache[box]
	var triangles := PackedVector3Array()
	var weights := PackedFloat32Array()
	var area := 0.
	var clip := box.grow(.003)
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		if not clip.has_point(a): continue
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		if not clip.has_point(b) or not clip.has_point(c): continue
		var surface := (b - a).cross(c - a).length() * .5
		if surface < .0000001: continue
		area += surface
		weights.append(area)
		triangles.append(a)
		triangles.append(b)
		triangles.append(c)
	cache[box] = {"triangles":triangles, "weights":weights, "area":area}
	return cache[box]


func shed(car, pane: Dictionary, velocity: Vector3, ground: float, pose: Transform3D, carried: bool) -> bool:
	var box: AABB = pane.box
	var node: MeshInstance3D
	var sample: Dictionary
	for part in car.body.parts:
		node = car.body.node(part, pane.finish)
		if not node or not box.grow(.003).intersects(node.get_aabb()): continue
		sample = _surface(node.mesh, box)
		if sample.area > 0.: break
	if not sample or sample.area == 0.: return false
	var triangles: PackedVector3Array = sample.triangles
	var weights: PackedFloat32Array = sample.weights
	var area: float = sample.area
	var glass: ShaderMaterial = node.material_override
	var lowered: float = glass.get_shader_parameter("open") if glass.get_shader_parameter("open") else 0.
	var angle := 0.
	var axis := Vector2.ZERO
	var belt := Vector2(-10., 0.)
	if lowered > 0.:
		axis = glass.get_shader_parameter("axis")
		angle = lowered * glass.get_shader_parameter("travel")
		belt = glass.get_shader_parameter("belt")
	var place := pose * node.global_transform
	var normal: Vector3 = place.basis * pane.normal
	var centre := place * box.get_center()
	var many := clampi(roundi(MANY * area / .45), 40, MANY)
	var heap := MultiMesh.new()
	heap.transform_format = MultiMesh.TRANSFORM_3D
	heap.use_custom_data = true
	var crumb := BoxMesh.new()
	crumb.size = Vector3(1., .78, .47) * SIZE
	heap.mesh = crumb
	heap.instance_count = many
	var count := 0
	var t := 0
	for i in many:
		var sample_at := (i + _rng.randf()) * area / many
		while t + 1 < weights.size() and weights[t] < sample_at: t += 1
		var a := triangles[3 * t]
		var b := triangles[3 * t + 1]
		var c := triangles[3 * t + 2]
		var p := a.lerp(b.lerp(c, _rng.randf()), sqrt(_rng.randf()))
		if lowered > 0.:
			var xy := (Vector2(p.x, p.y) - axis).rotated(angle) + axis
			if xy.y < belt.x + belt.y * p.z: continue
			p = Vector3(xy.x, xy.y, p.z)
		var at: Vector3 = place * (p + car.wreck.at(p))
		# A few agglomerates amid individual safety-glass pellets.
		# Their spread and relative sizes are estimates for visibility.
		var size := .65 + 2.95 * pow(_rng.randf(), 8.)
		var spin := Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)
		spin = spin.scaled_local(Vector3(size, size * _rng.randf_range(.62, 1.15), 1.))
		spin.y += spin.x * _rng.randf_range(-.47, .47)
		var outward := normal * _rng.randf_range(-.75, 3.6)
		var scatter := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * .63
		var v := velocity + (outward + scatter + (at - centre) * 1.8) / sqrt(size)
		heap.set_instance_transform(count, Transform3D(spin, at))
		heap.set_instance_custom_data(count, Color(v.x, v.y, v.z, _rng.randf()))
		count += 1
	if count == 0: return false
	heap.visible_instance_count = count
	var cloud := MultiMeshInstance3D.new()
	cloud.multimesh = heap
	var look := ShaderMaterial.new()
	look.shader = Look
	look.set_shader_parameter("facets", true)
	look.set_shader_parameter("ground", ground)
	cloud.material_override = look
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.custom_aabb = AABB(centre, Vector3.ZERO).expand(centre + velocity * 1.6).grow(12.)
	cloud.set_meta("born", _clock)
	if carried:
		if _birth_step != Engine.get_physics_frames(): _fresh.clear()
		_birth_step = Engine.get_physics_frames()
		_fresh.append(cloud)
	add_child(cloud)
	_heaps.append(cloud)
	while _heaps.size() > most: _heaps.pop_front().queue_free()
	return true

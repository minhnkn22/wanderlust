extends RefCounted
## Optional rendering of Wreck's existing persistent pane state.
## A burst comes from a live break signal only. Restoring holes is silent.

const Crumbs := preload("tempered.gd")

var broken_count := 0
var bursts := 0
var stars := 0
var carrier: RigidBody3D
var _car
var _chips: Crumbs


func attach(car) -> void:
	_car = car
	Crumbs.prepare(car)
	_car.wreck.broke.connect(_broke)


func detach() -> void:
	_car.wreck.broke.disconnect(_broke)
	_clear()
	_car = null


func _clear() -> void:
	if _chips:
		_chips.hide()
		_chips.queue_free()
		_chips = null
	broken_count = 0
	stars = 0
	bursts = 0


func tick(dt: float) -> void:
	if _chips: _chips.tick(dt)


func _broke(what: String, box: AABB) -> void:
	if what != "tempered" or not _car.is_inside_tree(): return
	if not _chips:
		_chips = Crumbs.new()
		_chips.top_level = true
		_chips._rng.seed = 109
		_car.add_child(_chips)
	var velocity: Vector3 = -_car.global_basis.z * _car.speed
	var ground: float = _car.global_position.y
	var pose := Transform3D.IDENTITY
	var carried := is_instance_valid(carrier) and carrier.is_inside_tree()
	if carried:
		# Pair loads run before the body mesh catches up with the rigid body.
		pose = carrier.global_transform * _car.global_transform.affine_inverse()
		ground = carrier.global_position.y
		var at := carrier.to_global(box.get_center())
		velocity = carrier.linear_velocity + carrier.angular_velocity.cross(at - carrier.to_global(carrier.center_of_mass))
		var road := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 12., 1, [carrier.get_rid()])
		var hit := carrier.get_world_3d().direct_space_state.intersect_ray(road)
		if hit: ground = hit.position.y
	for pane in _car.wreck.form.panes:
		if pane.box == box and _chips.shed(_car, pane, velocity, ground, pose, carried):
			bursts += 1
			break


func sync() -> void:
	var wreck = _car.wreck
	if wreck.whole():
		_clear()
		return
	broken_count = 0
	for i in wreck.gone:
		if wreck.form.panes[i].what == "tempered": broken_count += 1
	stars = 0
	# A single tint can cover the windscreen, sunroof and all side windows.
	# Resolve each star once in body space. No glass damage travels with the camera.
	for finish in wreck.form.get("holds", []):
		if not _car.body.finishes.has(finish): continue
		var glass: ShaderMaterial = _car.body.finishes[finish]
		var hits := PackedVector4Array()
		var middle := PackedVector4Array()
		var bounds := PackedVector4Array()
		for run: Vector4 in wreck.cracks:
			var p := Vector3(run.x, run.y, run.z)
			for i in wreck.form.panes.size():
				var pane: Dictionary = wreck.form.panes[i]
				if pane.what != "laminated" or pane.finish != finish or i in wreck.gone: continue
				var box: AABB = pane.box
				if not box.grow(.031).has_point(p): continue
				var c := box.get_center()
				var half := box.size * .5
				# Frame strain is measured at the corners of a box. Bring
				# those points just onto the curved glass, inside its seal.
				var d := p - c
				if d.abs().is_equal_approx(half * .92):
					d = d.clamp(-half * .84, half * .84)
				var along := Vector2(-pane.normal.z, pane.normal.y).normalized()
				hits.append(Vector4(c.x + d.x, c.y + d.y, c.z + d.z, run.w))
				middle.append(Vector4(c.x, c.y, c.z, along.x))
				bounds.append(Vector4(half.x, half.y, half.z, along.y))
				stars += 1
				break
		glass.set_shader_parameter("cracks", hits.size())
		if hits:
			glass.set_shader_parameter("crack", hits)
			glass.set_shader_parameter("pane_center", middle)
			glass.set_shader_parameter("pane_half", bounds)

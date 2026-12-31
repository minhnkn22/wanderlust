extends "fascia.gd"
## The existing fascia hangs by a clip. If a fresh front strike parts it,
## a small rigid body gets the same separated geometry and a frozen bend.
const POINTS := &"_anka_cover_samples"
const COUNT := 48 # samples per finish, using only the cover's indices
const SHED_AT := 8. # estimated second velocity change in m/s
var missing := false
var _time := 0.
var _loose: RigidBody3D


static func samples(mesh: Mesh) -> PackedVector3Array:
	if mesh.has_meta(POINTS): return mesh.get_meta(POINTS)
	var arrays := mesh.surface_get_arrays(0)
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var points := PackedVector3Array()
	for i in COUNT: points.append(vertices[index[i*index.size()/COUNT]])
	mesh.set_meta(POINTS, points)
	return points


static func warm(view: Car) -> void:
	for finish in ISLANDS:
		var part := view.body.node("body", finish)
		if part and part.mesh.has_meta(CACHE): samples(part.mesh.get_meta(CACHE)[1])


func repair() -> void:
	if is_instance_valid(_loose): _loose.queue_free()
	_loose = null
	missing = false
	_time = 0.
	super.repair()


func step(car: Car, dt: float, speed: float, road: int, ignore: RID) -> void:
	if missing or side == 0.: return
	_time += dt
	super.step(car, dt, speed, road, ignore)


func hide_cover() -> void:
	if not side: return
	missing = true
	contact = false
	for node in _nodes: node.visible = false


func shed(shell, delta: Vector3) -> void:
	if missing or not side or _time < shell.REBOUND or delta.z < SHED_AT: return
	var frame: Transform3D = _nodes[0].global_transform.orthonormalized()
	var local := frame.affine_inverse()
	var points := PackedVector3Array()
	for node in _nodes:
		var into: Transform3D = local * node.global_transform
		for rest in samples(node.mesh):
			points.append(into * (rest + shell.car.wreck.at(rest)))
	var box := AABB(points[0], Vector3.ZERO)
	for p in points: box = box.expand(p)
	var center := box.get_center()
	for i in points.size(): points[i] -= center
	var hull := ConvexPolygonShape3D.new()
	hull.margin = .006
	hull.points = points
	var shape := CollisionShape3D.new()
	shape.shape = hull
	_loose = RigidBody3D.new()
	_loose.name = "Released_front_fascia"
	_loose.add_child(shape)
	_loose.top_level = true
	_loose.transform = frame.translated_local(center)
	_loose.mass = 8. # kg, estimated plastic skin and grille
	_loose.collision_layer = shell.collision_layer
	_loose.collision_mask = shell.collision_mask
	_loose.continuous_cd = true
	shell.add_child(_loose)
	_loose.add_collision_exception_with(shell)
	# Leave with the speed of the tether and part of the lost forward
	# motion. The bent cover keeps swinging as it comes loose.
	var arm: Vector3 = _loose.position - shell.to_global(shell.center_of_mass)
	var speed: Vector3 = shell.linear_velocity + shell.angular_velocity.cross(arm)
	_loose.linear_velocity = speed - shell.global_basis * delta.limit_length(12.) * .35
	_loose.angular_velocity = shell.angular_velocity + shell.global_basis * Vector3(0., side*swing, -side*fall)
	for node in _nodes:
		var mesh := MeshInstance3D.new()
		mesh.mesh = node.mesh
		mesh.cast_shadow = node.cast_shadow
		mesh.material_override = node.material_override.duplicate()
		if mesh.material_override is ShaderMaterial:
			mesh.material_override.set_shader_parameter("bent_fraction", 1.)
			mesh.material_override.set_shader_parameter("bent_before", null)
		_loose.add_child(mesh)
		mesh.global_transform = node.global_transform
	hide_cover()
	shell.panel_lost.emit("bumper-free", _loose)

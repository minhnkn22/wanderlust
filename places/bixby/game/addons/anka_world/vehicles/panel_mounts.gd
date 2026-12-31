extends RefCounted
## Stock body islands. Only the index streams differ, and the split
## resources live with the original mesh, shared between instances.
const Ranges := preload("panel_ranges.gd")
const Cover := preload("torn_cover.gd")
const Car := preload("car.gd")
const Released := preload("released.gd")
const CACHE := &"_anka_panel_meshes"
var loose := {} # key -> world rigid body
var missing := [] # split panels absent in a visibility-only save
var joints := {}
var _work := {}
var _hinge := {}
var _pieces := {}
var _stock := {}
var _bounds := {}
var _shed := {} # kg removed from the chassis, including hidden-only saves
var _frozen := {} # release-time crush grids for restored skins


static func _split(source: Mesh, cuts: Dictionary) -> Dictionary:
	if source.has_meta(CACHE): return source.get_meta(CACHE)
	var arrays := source.surface_get_arrays(0)
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var groups := {"":PackedInt32Array()}
	var runs := []
	for key in cuts:
		groups[key] = PackedInt32Array()
		for i in range(0, cuts[key].size(), 2):
			runs.append([cuts[key][i]*3, cuts[key][i+1]*3, key])
	runs.sort_custom(func(a,b): return a[0] < b[0])
	var start := 0
	for run in runs:
		groups[""].append_array(index.slice(start, run[0]))
		groups[run[2]].append_array(index.slice(run[0], run[1]))
		start = run[1]
	groups[""].append_array(index.slice(start))
	var meshes := {}
	for key in groups:
		arrays[Mesh.ARRAY_INDEX] = groups[key]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		meshes[key] = mesh
	source.set_meta(CACHE, meshes)
	return meshes


func setup(car: Car) -> void:
	var paint := car.body.node("body", "paint")
	if not paint: return
	var count: int = paint.mesh.surface_get_array_index_len(0) / 3
	var finishes: Dictionary = Ranges.PROFILES.get(count, {})
	if count == Cover.ISLANDS.paint[0]:
		# Joint split so each finish loses its bonnet and bumper once.
		finishes = finishes.duplicate(true)
		for finish in Cover.ISLANDS:
			var runs: Array = Cover.ISLANDS[finish]
			if not finishes.has(finish): finishes[finish] = [runs[0], {}]
			finishes[finish][1].bumper = runs.slice(1)
	for finish in finishes:
		var stock := car.body.node("body", finish)
		if not stock or stock.mesh.surface_get_array_index_len(0) != finishes[finish][0]*3: return
	for finish in finishes:
		var part := car.body.node("body", finish)
		var sections := _split(part.mesh, finishes[finish][1])
		_stock[part] = part.mesh
		part.mesh = sections[""]
		for key in finishes[finish][1]:
			var piece := MeshInstance3D.new()
			piece.name = key + "_" + finish
			piece.mesh = sections[key]
			piece.material_override = part.material_override
			piece.cast_shadow = part.cast_shadow
			part.add_child(piece)
			if not _pieces.has(key): _pieces[key] = []
			_pieces[key].append(piece)
			for p in Cover.samples(piece.mesh):
				if not _bounds.has(key): _bounds[key] = AABB(p, Vector3.ZERO)
				_bounds[key] = _bounds[key].expand(p)


func yielded() -> int:
	return joints.size()


func hinge_load(shell, point: Vector3, delta: Vector3) -> Vector3:
	var key := "door-fr" if point.x > 0. else "door-fl"
	if not shell.dangling.has(key) or absf(delta.x) < 1.8: return delta
	if point.y < .05 or point.y > 1.45: return delta
	var hinge := Car.Cabin.vector(shell.car.sheet.parts[key].pivot)
	if absf(point.x - hinge.x) > .52 or point.z < hinge.z - .16 or point.z > hinge.z + 1.33: return delta
	_hinge[key] = _hinge.get(key, 0.) + delta.x * delta.x
	delta.x = signf(delta.x) * sqrt(_hinge[key])
	return delta


func impact(shell, point: Vector3, delta: Vector3) -> void:
	for key in _pieces:
		if key in missing: continue
		var box: AABB = _bounds[key]
		var side := signf(box.get_center().x)
		var load := 0.
		if key == "bonnet" or key == "bumper":
			if point.z < -1.05:
				load = maxf(0., delta.z) + .36 * absf(delta.x)
				load /= 6.8 if key == "bonnet" else 4.2
		elif point.z > .8 and side * point.x > -.22:
			load = (maxf(-delta.z, 0.) + .72 * absf(delta.y) + .45 * absf(delta.x)) / 4.6
		if load < .06: continue
		_work[key] = _work.get(key, 0.) + load
		if _work[key] < 1.: continue
		if not joints.has(key):
			joints[key] = {"angle":.015, "rate":3.4 if key=="bonnet" else .95,
				"side":1. if point.x >= 0. else -1., "age":0.}
		elif joints[key].age > shell.REBOUND and load > .48:
			# The surviving clip takes both shares of a fresh hard hit.
			_work[key] += load
			joints[key].rate += minf(3., load * 1.4)


func _pose(shell, key: String, j: Dictionary) -> Array:
	var box: AABB = _bounds[key]
	var root := box.get_center()
	var tip := root
	var axis := Vector3.RIGHT
	root.y = box.end.y
	tip.y = box.position.y
	if key == "bonnet":
		root.z = box.end.z
		tip.z = box.position.z
	elif key == "bumper":
		root.x -= box.size.x * j.side * .45
		tip.x += box.size.x * j.side * .44
		axis = Vector3.BACK * -j.side
	else:
		root.z = box.position.z
		tip.z = box.end.z
	root += shell.car.wreck.at(root)
	tip += shell.car.wreck.at(tip)
	var basis := Basis(axis, j.angle)
	var pose := Transform3D(basis, root - basis * root)
	for part in _pieces[key]: part.transform = pose
	return [axis, root, pose * tip]


func step(shell, dt: float) -> void:
	if joints.is_empty(): return
	var local: Basis = shell.global_basis.inverse()
	var dv: Vector3 = local * (shell.linear_velocity - shell._last_velocity)
	for key in joints.keys():
		var j: Dictionary = joints[key]
		j.age += dt
		# A remote impact can still snap the last exhaust hanger. Use
		# the actual chassis speed change beyond a 5 m/s dead band,
		# only after the initiating strike has ended.
		if key.begins_with("exhaust") and j.age > shell.REBOUND:
			_work[key] += maxf(0., dv.length() - 5.) / 4.6
		var pose := _pose(shell, key, j)
		var axis: Vector3 = pose[0]
		var arm: Vector3 = pose[2] - pose[1]
		var accel := local * Vector3.DOWN * 9.81 * dt - dv.limit_length(3.)
		var torque := axis.dot(arm.cross(accel)) / maxf(.15, arm.length_squared())
		var lift := 0.
		if key == "bonnet":
			lift = .037 * pow(maxf(0., -(local * shell.linear_velocity).z), 2.) * sin(j.angle)
		j.rate += torque + (lift - 2.4*j.rate - 3.*j.angle) * dt
		j.angle += j.rate * dt
		var limit := 1.22 if key == "bonnet" else .58
		if key != "bonnet":
			var tip: Vector3 = shell.car._model.to_global(pose[2])
			var up: Vector3 = shell.global_basis.y
			var query := PhysicsRayQueryParameters3D.create(tip + up*.36, tip - up*.09, shell.road_mask, [shell.get_rid()])
			var hit: Dictionary = shell.get_world_3d().direct_space_state.intersect_ray(query)
			if hit and up.dot(hit.normal) > .5:
				limit = clampf(j.angle + (tip - hit.position).dot(up) / maxf(.18, arm.length()), .025, limit)
				if j.angle >= limit:
					shell.dragging = true
					shell.scrape_at = hit.position
					_work[key] += shell.linear_velocity.length() * dt * .11
		if j.angle > limit or j.angle < .025:
			j.angle = clampf(j.angle, .025, limit)
			j.rate *= -.21
		if j.age > .20 and _work[key] >= (4.3 if key == "bonnet" else 3.65):
			_release(shell, key, axis * j.rate, pose[1], dv)


static func _mass(key: String) -> float:
	if key.begins_with("door"): return Released.MASS
	if key == "bonnet": return 16.
	if key == "bumper": return 8.
	return 5.


func shed(shell, key: String) -> void:
	if _shed.has(key): return
	var kg := minf(_mass(key), shell.mass * .5)
	shell.mass -= kg
	_shed[key] = kg


# Restore only the panel contribution. Wheel losses are managed separately.
func refund(shell) -> void:
	for kg in _shed.values(): shell.mass += kg
	_shed.clear()


func track(shell, key: String, part: RigidBody3D) -> void:
	shed(shell, key)
	part.mass = _shed[key]
	loose[key] = part
	_frozen[key] = shell.car.wreck.state()
	part.collision_layer = shell.collision_layer
	part.collision_mask = shell.collision_mask
	part.add_collision_exception_with(shell)


func _release(shell, key: String, spin: Vector3, pivot: Vector3, dv: Vector3) -> void:
	var nodes: Array = _pieces[key]
	var frame: Transform3D = nodes[0].global_transform.orthonormalized()
	var points := PackedVector3Array()
	for node in nodes:
		var into: Transform3D = frame.affine_inverse() * node.global_transform
		for rest in Cover.samples(node.mesh):
			points.append(into * (rest + shell.car.wreck.at(rest)))
	var box := AABB(points[0], Vector3.ZERO)
	for p in points: box = box.expand(p)
	var center := box.get_center()
	for i in points.size(): points[i] -= center
	var part := _body(shell, key, frame.translated_local(center), points)
	var arm: Vector3 = part.position - shell.to_global(shell.center_of_mass)
	part.linear_velocity = shell.linear_velocity + shell.angular_velocity.cross(arm)
	var omega: Vector3 = shell.global_basis * spin
	part.angular_velocity = shell.angular_velocity + omega
	part.linear_velocity += omega.cross(part.position - shell.car._model.to_global(pivot))
	# A flexible hanger passes on most of the shell impulse before
	# parting. Retain a fraction of the pre-impact translation.
	part.linear_velocity -= shell.global_basis * dv.limit_length(9.) * .28
	_copy_skin(part, nodes)
	missing.append(key)
	joints.erase(key)
	shell.panel_lost.emit(key, part)


func _body(shell, key: String, pose: Transform3D, points: PackedVector3Array) -> RigidBody3D:
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	hull.margin = .006
	var shape := CollisionShape3D.new()
	shape.shape = hull
	var part := RigidBody3D.new()
	part.name = "Released_" + key
	part.add_child(shape)
	part.top_level = true
	part.transform = pose
	part.continuous_cd = true
	if key.begins_with("door"):
		part.physics_material_override = PhysicsMaterial.new()
		part.physics_material_override.friction = .65
		part.physics_material_override.bounce = .12
		shell.car.add_child(part)
	else:
		shell.add_child(part)
	track(shell, key, part)
	return part


func _copy_skin(part: RigidBody3D, nodes: Array, poses := []) -> Dictionary:
	var finishes := {}
	for i in nodes.size():
		var node: MeshInstance3D = nodes[i]
		var mesh := MeshInstance3D.new()
		mesh.mesh = node.mesh
		mesh.cast_shadow = node.cast_shadow
		if node.material_override: mesh.material_override = node.material_override.duplicate()
		if mesh.material_override is ShaderMaterial:
			mesh.material_override.set_shader_parameter("bent_fraction", 1.)
			mesh.material_override.set_shader_parameter("bent_before", null)
			finishes[String(node.name).get_slice("_", 1)] = mesh.material_override
		part.add_child(mesh)
		if poses.is_empty():
			mesh.global_transform = node.global_transform
		else:
			mesh.transform = poses[i][0]
			mesh.visible = poses[i][1]
		node.visible = false
	return finishes


func hide(shell, keys: Array) -> void:
	for key in keys:
		if _pieces.has(key): shed(shell, key)
		if not _pieces.has(key) or key in missing: continue
		missing.append(key)
		for node in _pieces[key]: node.visible = false


func state(shell) -> Dictionary:
	var out := {}
	for key in loose:
		var body: RigidBody3D = loose[key]
		if not is_instance_valid(body): continue
		# Keep the actual released hull even after a later dent on the car.
		var poses := []
		var points := PackedVector3Array()
		for child in body.get_children():
			if child is MeshInstance3D: poses.append([child.transform, child.visible])
			if child is CollisionShape3D and child.shape is ConvexPolygonShape3D:
				points = child.shape.points
		out[key] = [body.global_transform, body.linear_velocity, body.angular_velocity, points, poses, _frozen[key].duplicate(true)]
	return {"joints":joints.duplicate(true), "work":_work.duplicate(), "hinge":_hinge.duplicate(),
		"doors":shell.dangling.duplicate(true), "loose":out, "missing":missing.duplicate()}


func restore(shell, data: Dictionary) -> void:
	if not data.is_empty(): reset(shell)
	# A visibility-only save can have missing doors without rigid bodies.
	hide(shell, data.get("missing", missing))
	for key in shell.car._repairs: shed(shell, key)
	if data.is_empty(): return
	_work = data.work.duplicate()
	_hinge = data.hinge.duplicate()
	shell.dangling = data.doors.duplicate(true)
	for key in data.joints:
		if _pieces.has(key):
			joints[key] = data.joints[key].duplicate()
			_pose(shell, key, joints[key])
	for key in data.loose:
		var nodes: Array = _pieces.get(key, [])
		if key.begins_with("door"):
			shell._hide_door(key)
			if not shell.car._repairs.has(key): continue
			var old: Dictionary = shell.car._repairs[key]
			if is_instance_valid(old.panel): old.panel.queue_free()
			nodes = old.pieces
		var row: Array = data.loose[key]
		if nodes.is_empty() or nodes.size() != row[4].size(): continue
		var part := _body(shell, key, row[0], row[3])
		var finishes := _copy_skin(part, nodes, row[4])
		_frozen[key] = row[5].duplicate(true)
		var wreck := Car.Wreck.new(shell.car.wreck.folder)
		wreck.continuous_front = shell.car.wreck.continuous_front
		wreck.fold_corners = shell.car.wreck.fold_corners
		wreck.sheet_metal = shell.car.wreck.sheet_metal
		wreck.layered_glass = shell.car.wreck.layered_glass
		wreck.restore(row[5])
		wreck.dress(finishes)
		if key.begins_with("door"): shell.car._repairs[key].panel = part
		part.linear_velocity = row[1]
		part.angular_velocity = row[2]


func reset(shell) -> void:
	refund(shell)
	for key in loose:
		if _pieces.has(key) and is_instance_valid(loose[key]): loose[key].queue_free()
	loose.clear()
	_frozen.clear()
	missing.clear()
	joints.clear()
	_work.clear()
	_hinge.clear()
	for nodes in _pieces.values():
		for node in nodes:
			if is_instance_valid(node):
				node.transform = Transform3D.IDENTITY
				node.visible = true


func dispose(shell) -> void:
	reset(shell)
	for nodes in _pieces.values():
		for node in nodes:
			if is_instance_valid(node): node.queue_free()
	for part in _stock:
		if is_instance_valid(part): part.mesh = _stock[part]

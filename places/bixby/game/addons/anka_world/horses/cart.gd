extends Node3D
## A two-wheeled cart or covered carriage drawn behind one Mount or a team of two.
## Follows the shafts (or central pole) with bounded articulation, stops at walls on
## walking/ground.gd or 3D physics, rolls its wheels and provides a driver bench()
## and front_board() geometry for long reins.

const KINDS := {
	"cart": {"top": 5.0, "far": 2.55, "wide": 0.92, "bench": Vector3(0, 1.14, -0.66), "wheel_r": 0.62,
		"board": {"z": -1.36, "top": 1.10, "half_x": 0.62}},
	"carriage": {"top": 7.0, "far": 2.35, "wide": 0.86, "bench": Vector3(0, 1.36, -0.93), "wheel_r": 0.62,
		"board": {"z": -1.52, "top": 1.28, "half_x": 0.60}},
}
## Maximum shaft bend angle relative to the horse, radians.
const BENDS := 0.62

var kind := "cart"
var yaw := 0.0
var wall_mask := 1
var body_layer := 16
## Hitched mounts: one for single shafts, two [near_left, off_right] for a pair team.
var mounts: Array[Node3D] = []
## Lateral centre-to-centre spacing between two hitched animals (metres).
var pair_span := 0.96
## Optional override for front board geometry {"z", "top", "half_x"} in cart local space.
var board := {}
## Leather colour for live traces connecting horse(s) to cart.
var trace_colour := Color(0.10, 0.055, 0.03)
## Optional func(at: Vector3, speed: float) for audio/bank.gd wheel creaks.
var on_creak := Callable()

var _probe := PhysicsShapeQueryParameters3D.new()
var _wheels: Array[Node3D] = []
var _shafts: Array[Node3D] = []
var _pole: Node3D
var _traces_mesh := ImmediateMesh.new()
var _traces_view: MeshInstance3D
var _rolled := 0.0
var _creak_dist := 0.0
var _stood_pos := Vector3.INF
var _stood_yaw := NAN


func setup(what := "cart", visual: Node3D = null) -> void:
	kind = what if KINDS.has(what) else "cart"
	var r: float = float(KINDS[kind].wide)
	var ball := CapsuleShape3D.new()
	ball.radius = r - 0.06
	ball.height = 1.75
	_probe.shape = ball
	_probe.collision_mask = wall_mask
	var body := StaticBody3D.new()
	body.collision_layer = body_layer
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(r * 1.9, 1.3, 2.5)
	shape.shape = box
	shape.position = Vector3(0, 1.0, 0.1)
	body.add_child(shape)
	add_child(body)
	if visual != null:
		add_child(visual)
	elif DisplayServer.get_name() != "headless":
		_build()


func top() -> float:
	return float(KINDS[kind].top)


## Front board (splashboard/dashboard) dimensions in cart local space: {"z", "top", "half_x"}.
func front_board() -> Dictionary:
	return board if not board.is_empty() else (KINDS[kind].board as Dictionary)


## Hitches one Mount between the shafts, or a team of two abreast (`mount` on the left, `mate` on the right).
func hitch(mount: Node3D, mate: Node3D = null) -> void:
	unhitch()
	for m in [mount, mate]:
		if is_instance_valid(m) and is_instance_valid(m.cart): m.cart.unhitch()
	mount.cart = self
	mounts = [mount]
	if is_instance_valid(mate) and mate != mount:
		mate.cart = self
		mounts.append(mate)
		var w0: float = float(mount.body.size.get("width", 0.56)) if is_instance_valid(mount.get("body")) else 0.56
		var w1: float = float(mate.body.size.get("width", 0.56)) if is_instance_valid(mate.get("body")) else 0.56
		pair_span = maxf(0.86, maxf(w0, w1) + 0.36)
		_place_mate(mount, mate, 0.0)
	var is_pair := mounts.size() >= 2
	for m in mounts:
		m.tree_exiting.connect(unhitch)
		if is_instance_valid(m) and is_instance_valid(m.get("body")) and m.body.has_method("set_harness"):
			m.body.set_harness(true, {}, is_pair)
	_sync_rigging()
	yaw = float(mount.yaw)
	_stand(mount, _hip(mount) - mount.forward() * float(KINDS[kind].far))
	_stood_pos = mount.global_position
	_stood_yaw = float(mount.yaw)
	_update_harness_links()


func unhitch(mount: Node3D = null) -> void:
	for m in mounts:
		if is_instance_valid(m):
			if m.tree_exiting.is_connected(unhitch): m.tree_exiting.disconnect(unhitch)
			if m.cart == self:
				if is_instance_valid(m.get("body")) and m.body.has_method("set_harness"):
					m.body.set_harness(false)
				m.cart = null
	if is_instance_valid(mount) and mount.cart == self:
		if is_instance_valid(mount.get("body")) and mount.body.has_method("set_harness"):
			mount.body.set_harness(false)
		mount.cart = null
	mounts.clear()
	_sync_rigging()
	_update_harness_links()


func _exit_tree() -> void:
	if not mounts.is_empty(): unhitch()


func _sync_rigging() -> void:
	var is_pair := mounts.size() >= 2
	for s in _shafts:
		if is_instance_valid(s): s.visible = not is_pair
	if is_instance_valid(_pole): _pole.visible = is_pair


func bench() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, KINDS[kind].bench as Vector3)


func tail() -> Vector3:
	return global_position + global_basis.z * 1.7


func wheels_rolled() -> float:
	return _rolled


## Before the horse moves: true if the cart stays clear of walls (or is already wedged and freeing itself).
func allows(mount: Node3D, dt: float) -> bool:
	if mounts.size() >= 2 and mount != mounts[0]: return true
	var next := _axle(global_position, float(mount.yaw), _hip(mount) + mount.forward() * float(mount.speed) * dt)
	next.y = global_position.y
	return _free(mount, next) or not _free(mount, global_position)


## After the horse moves: trails the axle behind the horse's hip and rolls the wheels.
func follow(mount: Node3D, dt: float) -> void:
	if mounts.size() >= 2 and mount != mounts[0]: return
	if mounts.size() >= 2 and is_instance_valid(mounts[1]):
		_place_mate(mount, mounts[1], dt)
	var h_pos: Vector3 = mount.global_position
	if float(mount.speed) == 0.0 and float(mount.spin) == 0.0 and not bool(mount.flying) and _stood_pos == h_pos and _stood_yaw == float(mount.yaw):
		_update_harness_links()
		return
	var was := global_position
	_stand(mount, _axle(global_position, float(mount.yaw), _hip(mount)))
	_stood_pos = h_pos
	_stood_yaw = float(mount.yaw)
	_update_harness_links()
	var travel := (global_position - was).dot(-global_basis.z)
	_rolled += travel / float(KINDS[kind].wheel_r)
	for w in _wheels: w.rotation.x = -_rolled
	if on_creak.is_valid() and absf(float(mount.speed)) > 1.0:
		_creak_dist += absf(travel)
		if _creak_dist >= 2.2:
			_creak_dist = 0.0
			on_creak.call(global_position, absf(float(mount.speed)))


func _place_mate(leader: Node3D, mate: Node3D, dt: float) -> void:
	var target: Vector3 = leader.global_position + leader.side() * pair_span
	var y: float = leader._floor(target, leader.global_position.y) if leader.has_method("_floor") else leader.global_position.y
	if is_finite(y): target.y = y
	mate.global_position = target
	mate.yaw = float(leader.yaw)
	mate.pitch = float(leader.pitch)
	mate.speed = float(leader.speed)
	mate.spin = float(leader.spin)
	mate.velocity = leader.velocity
	mate.global_basis = Basis(Vector3.UP, mate.yaw) * Basis(Vector3.RIGHT, mate.pitch)
	if is_instance_valid(mate.get("body")):
		mate.body.move(leader.velocity, float(leader.spin))
		if dt > 0.0: mate.body.step(dt)
		else: mate.body.step(0.001)


func _hip(mount: Node3D) -> Vector3:
	var half: float = mount.half_length() if mount.has_method("half_length") else 0.65
	var origin := mount.global_position
	if mounts.size() >= 2 and is_instance_valid(mounts[0]) and is_instance_valid(mounts[1]):
		origin = (mounts[0].global_position + mounts[1].global_position) * 0.5
	return origin - mount.forward() * (half + 0.15)


func _axle(from: Vector3, ahead: float, hip: Vector3) -> Vector3:
	var to := Vector3(hip.x - from.x, 0.0, hip.z - from.z)
	var a := atan2(-to.x, -to.z) if to.length() > 0.1 else ahead
	a = ahead + clampf(wrapf(a - ahead, -PI, PI), -BENDS, BENDS)
	return hip - Basis(Vector3.UP, a) * Vector3.FORWARD * float(KINDS[kind].far)


func _free(mount: Node3D, at: Vector3) -> bool:
	var r: float = float(KINDS[kind].wide) - 0.06
	if mount.has_method("_blocks"):
		var blocks: Dictionary = mount._blocks()
		for id in blocks:
			if mount._box_hit(blocks[id], at, at.y, r, false).x > 0.0:
				return false
	if bool(mount.get("use_physics")) and is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space:
			_probe.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 1.5, 0))
			if not space.intersect_shape(_probe, 1).is_empty():
				return false
	return true


func _stand(mount: Node3D, at: Vector3) -> void:
	var hip := _hip(mount)
	var to := Vector3(hip.x - at.x, 0.0, hip.z - at.z)
	yaw = atan2(-to.x, -to.z)
	var y: float = mount._floor(at, mount.global_position.y) if mount.has_method("_floor") else mount.global_position.y
	if is_nan(y): y = mount.global_position.y
	global_position = Vector3(at.x, y, at.z)
	var rise := atan2(mount.global_position.y - y, maxf(1.0, to.length())) * 0.8
	global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, clampf(rise, -0.4, 0.4))


func _build() -> void:
	var wood := _stain(Color("4b2d1c"))
	var lacquer := _stain(Color("5a1712"), 0.45)
	var cloth := _stain(Color("2d3a46"), 0.95)
	var iron := _stain(Color("2a2724"), 0.6)
	_box(Vector3(1.24, 0.09, 2.1), Vector3(0, 0.86, 0.15), wood)
	_shafts.clear()
	for x: float in [-0.59, 0.59]:
		_box(Vector3(0.05, 0.42, 1.5), Vector3(x, 1.11, 0.42), lacquer if kind == "carriage" else wood)
		_shafts.append(_box(Vector3(0.07, 0.07, 2.9), Vector3(x * 0.86, 0.82, -1.9), wood))
		if kind == "carriage":
			for z: float in [-0.32, 1.16]: _box(Vector3(0.06, 1.22, 0.06), Vector3(x, 1.5, z), wood)
			_box(Vector3(0.03, 0.72, 1.44), Vector3(x, 1.68, 0.42), cloth)
	# Central pole + splinter bar for a team of two (hidden for single hitch).
	_pole = Node3D.new()
	add_child(_pole)
	_box(Vector3(0.08, 0.08, 3.2), Vector3(0, 0.84, -2.05), wood, _pole)
	_box(Vector3(1.5, 0.07, 0.08), Vector3(0, 0.84, -1.10), wood, _pole)
	# Singletree / trace bar at the front of the cart for single hitch.
	_box(Vector3(1.06, 0.06, 0.07), Vector3(0, 0.82, -1.12), wood)
	_traces_view = MeshInstance3D.new()
	_traces_view.top_level = true
	_traces_view.mesh = _traces_mesh
	var trace_mat := _stain(trace_colour, 0.65)
	trace_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_traces_view.material_override = trace_mat
	_traces_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_traces_view)
	_sync_rigging()
	if kind == "carriage":
		_box(Vector3(1.2, 1.12, 0.03), Vector3(0, 1.48, 1.17), cloth)
		_box(Vector3(1.18, 0.95, 0.03), Vector3(0, 1.56, -0.33), cloth)
		for i in 7:
			var a := lerpf(-1.05, 1.05, i / 6.0)
			var slat := _box(Vector3(0.30, 0.04, 2.0), Vector3(sin(a) * 0.70, 1.92 + cos(a) * 0.34, 0.34), cloth)
			slat.rotation.z = -a
		_box(Vector3(1.1, 0.06, 0.36), Vector3(0, 1.24, -0.98), wood)
		_box(Vector3(1.1, 0.34, 0.05), Vector3(0, 1.05, -0.82), lacquer)
		_box(Vector3(1.16, 0.06, 0.66), Vector3(0, 0.92, -1.20), wood)
		_box(Vector3(1.16, 0.34, 0.05), Vector3(0, 1.11, -1.52), lacquer)
	else:
		_box(Vector3(1.2, 0.42, 0.05), Vector3(0, 1.11, 1.17), wood)
		_box(Vector3(1.1, 0.06, 0.36), Vector3(0, 1.02, -0.68), wood)
		_box(Vector3(1.22, 0.06, 0.56), Vector3(0, 0.74, -1.10), wood)
		_box(Vector3(1.22, 0.34, 0.05), Vector3(0, 0.93, -1.36), wood)
	for x: float in [-0.76, 0.76]:
		var wheel := Node3D.new()
		wheel.position = Vector3(x, 0.62, 0.2)
		add_child(wheel)
		var rim := TorusMesh.new()
		rim.inner_radius = 0.53
		rim.outer_radius = 0.62
		rim.ring_segments = 8
		rim.rings = 28
		var ring := MeshInstance3D.new()
		ring.mesh = rim
		ring.rotation.z = PI * 0.5
		ring.material_override = iron
		wheel.add_child(ring)
		for i in 9:
			var spoke := _box(Vector3(0.04, 0.54, 0.05), Vector3.ZERO, wood, wheel)
			spoke.rotation.x = TAU * i / 9.0
			spoke.position = Basis(Vector3.RIGHT, TAU * i / 9.0) * Vector3(0, 0.28, 0)
		_box(Vector3(0.16, 0.18, 0.18), Vector3.ZERO, wood, wheel)
		_wheels.append(wheel)


static func _stain(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _box(size: Vector3, at: Vector3, of: Material, to: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = at
	m.material_override = of
	(to if to else self).add_child(m)
	return m


## Aligns the single-hitch shafts through the animal's shaft tugs and draws live leather traces
## from each hitched animal's trace anchors (breast collar or yoke ends) to the cart crossbar.
func _update_harness_links() -> void:
	if _shafts.is_empty() and not is_instance_valid(_traces_view): return
	_traces_mesh.clear_surfaces()
	if mounts.is_empty():
		for i in _shafts.size():
			var x := -0.59 if i == 0 else 0.59
			_shafts[i].transform = Transform3D(Basis.IDENTITY, Vector3(x * 0.86, 0.82, -1.9))
		if is_instance_valid(_traces_view): _traces_view.visible = false
		return
	var inv := global_transform.orthonormalized().affine_inverse()
	var hook_z := -1.12
	var hook_y := 0.82
	if mounts.size() == 1 and _shafts.size() == 2:
		var m := mounts[0]
		if is_instance_valid(m) and is_instance_valid(m.get("body")) and m.body.has_method("tug"):
			var h: Node3D = m.body
			for i in 2:
				var sd := -1.0 if i == 0 else 1.0
				var base := Vector3(sd * 0.55, 0.84, -0.78)
				var through := inv * (h.tug(sd) as Vector3)
				var dir := through - base
				if dir.length() > 0.2:
					var tip := through + dir.normalized() * 0.34
					var span := tip - base
					var length := span.length()
					var mid := (base + tip) * 0.5
					var b := Basis.looking_at(span.normalized(), Vector3.UP)
					_shafts[i].transform = Transform3D(b.scaled_local(Vector3(1.0, 1.0, length / 2.9)), mid)
	if not is_instance_valid(_traces_view): return
	_traces_view.visible = true
	_traces_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if mounts.size() == 1:
		var m := mounts[0]
		if is_instance_valid(m) and is_instance_valid(m.get("body")) and m.body.has_method("trace_anchor"):
			var h: Node3D = m.body
			for sd: float in [-1.0, 1.0]:
				var a: Vector3 = h.trace_anchor(sd)
				var c := global_transform * Vector3(sd * 0.44, hook_y, hook_z)
				_emit_trace_strap(a, c, 0.032)
	else:
		var pole_tip := global_transform * Vector3(0.0, 0.86, -3.55)
		for mi in mini(2, mounts.size()):
			var m := mounts[mi]
			if not is_instance_valid(m) or not is_instance_valid(m.get("body")) or not m.body.has_method("trace_anchor"):
				continue
			var h: Node3D = m.body
			var center_x := (-0.5 if mi == 0 else 0.5) * pair_span
			for sd: float in [-1.0, 1.0]:
				var a: Vector3 = h.trace_anchor(sd)
				var c := global_transform * Vector3(clampf(center_x + sd * 0.26, -0.74, 0.74), 0.84, -1.10)
				_emit_trace_strap(a, c, 0.030)
			# Pole strap from central pole tip to inner collar/yoke anchor.
			var inner_s := 1.0 if mi == 0 else -1.0
			_emit_trace_strap(h.trace_anchor(inner_s), pole_tip, 0.022)
	_traces_mesh.surface_end()


func _emit_trace_strap(a: Vector3, b: Vector3, width: float) -> void:
	var d := b - a
	if d.length_squared() < 1e-4: return
	var t := d.normalized()
	var up := Vector3.UP.slide(t)
	if up.length_squared() < 1e-6: up = Vector3.RIGHT
	up = up.normalized()
	var side := t.cross(up).normalized()
	var across := (up * 0.80 + side * 0.60).normalized()
	var n := t.cross(across).normalized()
	var half := across * (width * 0.5)
	var a0 := a - half
	var a1 := a + half
	var b0 := b - half
	var b1 := b + half
	_traces_mesh.surface_set_normal(n)
	_traces_mesh.surface_add_vertex(a0)
	_traces_mesh.surface_add_vertex(a1)
	_traces_mesh.surface_add_vertex(b0)
	_traces_mesh.surface_add_vertex(a1)
	_traces_mesh.surface_add_vertex(b1)
	_traces_mesh.surface_add_vertex(b0)

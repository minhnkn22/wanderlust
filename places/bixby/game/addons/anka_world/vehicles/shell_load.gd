extends RefCounted
## Residual shell loads for a nearby adaptive car. Consume a vertical strike
## instead of applying Wreck.press twice. Jolt remains the impulse solver.
const Wreck := preload("wreck.gd")
const LIMIT := .16 # m per rail end, estimate
const ELASTIC := 1450. # J recovered by the shell before plastic bending, estimate
const YIELD_FORCE := 42000. # N per rail end, estimate
const HARDENING := 1.15e6 # N/m per rail end, estimate
const SPAN := .072 # s, estimated collapse interval
var wreck: Wreck
var hits := 0
var _loads := []
var _roof_limit: float
var active: bool:
	get: return not _loads.is_empty()
var roof: float:
	get: return wreck.depth[Wreck.TOP]
var floor_crush: float:
	get: return maxf(maxf(wreck.rails.x, wreck.rails.y), maxf(wreck.rails.z, wreck.rails.w))
var twist: float:
	get:
		var r := wreck.rails
		var span: float = wreck.form.size.x * .76
		return atan2(r.y - r.x, span) - atan2(r.w - r.z, span)


func _init(body: Wreck, upper_height := 0.) -> void:
	wreck = body
	# The cab hull can retreat by 76% of its height. Off-car probes
	# use the same nominal fraction of the available body envelope.
	_roof_limit = .76 * (upper_height if upper_height > 0. else .45 * float(wreck.form.size.y))
	wreck.changed.connect(_reset)


func _reset() -> void:
	if not wreck.whole(): return
	_loads.clear()
	hits = 0


# Called only for the winner of the chassis' existing approach, work and
# rebound checks. Never sum the same kinetic energy over a manifold.
func contact(shell: RigidBody3D, state: PhysicsDirectBodyState3D, closing: float, local_push: Vector3, work: float, target: int) -> bool:
	if Wreck.face_of(local_push) != Wreck.TOP: return false
	if work <= ELASTIC: return true
	var t := state.transform
	var local := t.affine_inverse()
	var normal := t.basis * local_push
	var total := 0.
	var bounds := AABB()
	var support := 0
	for i in state.get_contact_count():
		if state.get_contact_collider_id(i) != target:
			# Several child shapes can share one rebound lock.
			var part := state.get_contact_collider_object(i)
			if not is_instance_valid(part) or not part.has_meta("breakable"): continue
			if part.get_meta("breakable").get_instance_id() != target: continue
		if state.get_contact_local_normal(i).dot(normal) < .9: continue
		# Tyre stops transfer landings to the suspension. Their
		# contact with a flat road is not a direct hit on a sill.
		var index := state.get_contact_local_shape(i)
		var owner := shell.shape_owner_get_owner(shell.shape_find_owner(index)) as CollisionShape3D
		if owner and owner.shape is SphereShape3D: continue
		var p := local * state.get_contact_local_position(i)
		bounds = AABB(p, Vector3.ZERO) if support == 0 else bounds.expand(p)
		support += 1
		total += maxf(0., state.get_contact_impulse(i).dot(normal))
	if support == 0: return true
	# The winner's effective mass already includes its lever arm. If
	# available use the impulse to bound the work of a glancing contact.
	var energy := work
	if total > .1:
		energy = minf(work, .5 * total * closing)
	enqueue(bounds.get_center(), local_push, energy, bounds.size)
	return true


func enqueue(at: Vector3, push: Vector3, energy: float, size: Vector3) -> void:
	var top := push.y < 0.
	var plastic := (energy - ELASTIC) * (.76 if top else .54)
	if plastic <= 0. or not is_finite(plastic): return
	# Spread broad roof hits across the rails. A narrow strike begins at
	# one corner. Bound concurrent work even in a long multi-car tumble.
	var radius := clampf(.38 + maxf(size.x, size.z) * .5, .38, 1.26)
	if _loads.size() >= 4: return
	_loads.append({"at":at, "top":top, "energy":plastic, "width":radius, "age":0., "initial":roof})
	hits += 1


func advance(dt: float) -> void:
	if _loads.is_empty() or dt <= 0.: return
	for i in range(_loads.size() - 1, -1, -1):
		var load: Dictionary = _loads[i]
		var previous: float = load.age
		load.age = minf(SPAN, previous + dt)
		var work: float = load.energy * (smoothstep(0., SPAN, load.age) - smoothstep(0., SPAN, previous))
		if load.top:
			# Limit the entire pulse, including near-edge loads that have
			# few resisting columns. The work law may produce less stroke.
			var ceiling := lerpf(load.initial, _roof_limit, smoothstep(0., SPAN, load.age))
			wreck.press(load.at, Vector3.DOWN, work, {"wide":load.width, "plastic":true, "batch":true, "ceiling":ceiling})
		else:
			_rail_work(load.at, work)
		if load.age >= SPAN: _loads.remove_at(i)
	wreck.flush_batch()


func _rail_work(at: Vector3, energy: float) -> void:
	# A pair of longitudinal rails with separate front and rear supports.
	# Distribute work by distance, integrating F = A + B * stroke.
	var uv: Vector3 = (at - wreck.form.from) / wreck.form.size
	var rear := smoothstep(.12, .88, uv.z)
	var right := smoothstep(.12, .88, uv.x)
	var share := Vector4((1.-right)*(1.-rear), right*(1.-rear), (1.-right)*rear, right*rear)
	var stroke := wreck.rails
	for i in 4:
		var force := YIELD_FORCE + HARDENING * stroke[i]
		var raised := sqrt(force * force + 2. * HARDENING * share[i] * energy)
		stroke[i] = clampf((raised - YIELD_FORCE) / HARDENING, stroke[i], LIMIT)
	wreck.bend_rails(stroke)

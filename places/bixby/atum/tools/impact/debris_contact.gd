extends RefCounted
## Detached parts and road furniture exchange momentum through Jolt.
## Read actual contacts to put the lost work into a pane or panel.
const Shell := preload("res://addons/anka_world/vehicles/free_chassis.gd")
const Prop := preload("res://addons/anka_world/roadside/furniture.gd")
const Pane := preload("res://addons/anka_world/breaking/pane.gd")
const Chunk := preload("res://addons/anka_world/breaking/chunk.gd")
const Breakable := preload("res://addons/anka_world/breaking/breakable.gd")
const CONTACTS := 6
const BUDGET := 8 # maximum expensive distinct damage callbacks per physics step
var heavy := false
var secondary := 0
var work := 0.
var peak := 0.
var skipped := 0
var _spin := {}
var _strikes := []
var hits := 0
var dents := 0
var _before := {}
var _cold := {}
var _last := -1.

# A released part can reach a neighbour before its first full flight step.
func track(part: RigidBody3D) -> void:
	if heavy and part.name.begins_with("Mirror_"): return
	part.max_contacts_reported = maxi(CONTACTS,part.max_contacts_reported)
	_before[part.get_instance_id()] = part.linear_velocity
	if heavy:
		part.set_meta(&"_anka_ballistic_part", true)
		_spin[part.get_instance_id()] = part.angular_velocity

func tick(run, dt: float) -> void:
	if dt <= 0. or run.clock == _last: return
	_last = run.clock
	var now := {}
	var spin := {}
	for car in run.cars:
		now[car.get_instance_id()] = car.linear_velocity
		if heavy:
			spin[car.get_instance_id()] = car.angular_velocity
			if car.mechanics:
				for key in car.mechanics.loose: _loose(run,car,car.mechanics.loose[key],now,spin)
			if car.mounts:
				for key in car.mounts.loose: _loose(run,car,car.mounts.loose[key],now,spin)
			continue
		if not car.mechanics: continue
		for wheel in car.mechanics.loose.values(): _watch(run,wheel,now)
	for item in run.fixtures:
		if not item.broken: continue
		_watch(run,item.body,now)
		for part in item.pieces: _watch(run,part,now)
	if heavy:
		_spend(run)
		_spin = spin
	_before = now
	for key in _cold.keys():
		if run.clock >= _cold[key]: _cold.erase(key)

func _watch(run, piece: RigidBody3D, now: Dictionary) -> void:
	if not is_instance_valid(piece) or piece.freeze or piece.is_queued_for_deletion(): return
	if piece.max_contacts_reported < 6: piece.max_contacts_reported = 6
	var id := piece.get_instance_id()
	now[id] = piece.linear_velocity
	if not _before.has(id) or piece.sleeping: return
	var state := PhysicsServer3D.body_get_direct_state(piece.get_rid())
	if not state: return
	for i in state.get_contact_count():
		var other := state.get_contact_collider_object(i)
		if not is_instance_valid(other): continue
		var glass: bool = other is Chunk and other.held and other.thing is Pane
		if not glass and not other is Shell and not other is Prop.Mount: continue
		var target: int = other.thing.get_instance_id() if glass else other.get_instance_id()
		# A second loose object is already free of its bolts. Count
		# only strikes on the fixture that was standing last tick.
		if other is Prop.Mount and (_before.has(target) or other.get_parent() == piece.get_parent()): continue
		var pair := [id,target]
		if _cold.has(pair):
			_cold[pair] = run.clock + .20
			continue
		var n := -state.get_contact_local_normal(i)
		var at := state.get_contact_collider_position(i)
		var v: Vector3 = _before[id] - _before.get(target,Vector3.ZERO)
		var closing := v.dot(n)
		if closing < 3.: continue
		var impulse := absf(state.get_contact_impulse(i).dot(n))
		var lost := .5 * minf(impulse, piece.mass * closing) * closing
		if lost < 10.: continue
		_cold[pair] = run.clock + .20
		if glass:
			if other.thing.shattered: continue
			other.thing.strike(at,n,lost,.09,other)
		elif other is Shell:
			# The chassis spends the strongest approach in its own
			# callback. Only fill a missed contact or an intact skin.
			# A grazing impulse can set the lock without making a dent.
			if other.car.wreck and (not other._recent.has(id) or other.car.wreck.whole()):
				_skin(other,at,n,lost,Vector3.ZERO,other._recent.has(id))
				other._recent[id] = other.REBOUND
		# Fixture mounts measure the transferred kinetic energy and
		# release their bolts independently in _integrate_forces.
		hits += 1
		run.record("debris",at,clampf(lost/2400.,.12,1.))


# Jolt already applied every contact impulse. Combine points on a single
# part/target into one line of action before measuring normal work. A
# tumbling bumper can be travelling much faster at its tip than its centre.
func _loose(run, source: Shell, piece: RigidBody3D, now: Dictionary, spin: Dictionary) -> void:
	if not is_instance_valid(piece) or piece.is_queued_for_deletion(): return
	var id := piece.get_instance_id()
	now[id] = piece.linear_velocity
	spin[id] = piece.angular_velocity
	if not piece.has_meta(&"_anka_ballistic_part"):
		track(piece) # a restored part has no incoming sample yet
		return
	if piece.freeze or piece.sleeping or not _before.has(id): return
	var state := PhysicsServer3D.body_get_direct_state(piece.get_rid())
	if not state or state.get_contact_count() == 0: return
	var groups := {}
	for i in mini(CONTACTS,state.get_contact_count()):
		var other := state.get_contact_collider_object(i) as RigidBody3D
		if not is_instance_valid(other) or other == source: continue
		var wall: bool = other is Chunk and other.held and other.thing is Breakable
		if not wall and not other is Shell and not other is Prop.Mount: continue
		var target: int = other.thing.get_instance_id() if wall else other.get_instance_id()
		if other is Prop.Mount and _before.has(target): continue
		if wall and other.thing is Pane and other.thing.shattered: continue
		var pair := [id,target]
		if _cold.has(pair):
			_cold[pair] = run.clock + .20
			continue
		var n := -state.get_contact_local_normal(i)
		var j := absf(state.get_contact_impulse(i).dot(n))
		if j < .001: continue
		var q := state.get_contact_collider_position(i)
		var local := other.to_local(q) if other is Shell else Vector3.ZERO
		if not groups.has(target):
			groups[target] = {"body":other, "jn":n*j, "point":q*j, "j":j, "bounds":AABB(local,Vector3.ZERO)}
		else:
			var g: Dictionary = groups[target]
			g.point += q*j
			g.jn += n*j
			g.j += j
			g.bounds = g.bounds.expand(local)
	for target in groups:
		var g: Dictionary = groups[target]
		var other: RigidBody3D = g.body
		var at: Vector3 = g.point/g.j
		var n: Vector3 = g.jn.normalized()
		var arm := at - state.transform * state.center_of_mass_local
		var dv: Vector3 = _before[id] + _spin[id].cross(arm)
		var after := piece.linear_velocity + piece.angular_velocity.cross(arm)
		var a := arm.cross(n)
		var inverse := state.inverse_mass + a.dot(state.inverse_inertia_tensor*a)
		if not other.freeze:
			var peer := PhysicsServer3D.body_get_direct_state(other.get_rid())
			if not peer: continue
			var r := at - peer.transform * peer.center_of_mass_local
			dv -= _before.get(target,Vector3.ZERO) + _spin.get(target,Vector3.ZERO).cross(r)
			after -= other.linear_velocity + other.angular_velocity.cross(r)
			var b := r.cross(n)
			inverse += peer.inverse_mass + b.dot(peer.inverse_inertia_tensor*b)
		var closing := dv.dot(n)
		if closing < 3. or inverse <= 0.: continue
		# Across a normal impulse the dissipated work equals the impulse
		# times mean approach speed. Cap at incident relative normal energy.
		var joules := minf(.5*closing*closing/inverse, .5*g.jn.length()*(closing+after.dot(n)))
		if joules < 10.: continue
		_cold[[id,target]] = run.clock+.20
		_offer([joules,other,at,n,g.jn,closing,g.bounds.size])


# The same local axis points into the roof or up into the floor. Keep
# vertical hits off the legacy blunt path, which treats both as the roof.
func _skin(body: Shell, at: Vector3, n: Vector3, joules: float, footprint: Vector3, recent := false) -> void:
	if heavy and body.shell_load:
		var push := body.global_basis.inverse()*n
		if Shell.Car.Wreck.face_of(push) == Shell.Car.Wreck.TOP:
			# A chassis-owned fixture pulse can still be pending on an intact skin.
			if recent: return
			var prior := body.shell_load.hits
			body.shell_load.enqueue(body.to_local(at),push,joules,footprint)
			if body.shell_load.hits > prior: dents += 1
			return
	var damage: Dictionary = body.car.wreck.hit({"kind":"blunt", "at":at, "way":n, "energy":joules},body.global_transform)
	if damage.crush or damage.broke: dents += 1


# Keep the queue itself bounded, even in an unusually large pile-up.
# A contact dropped here has already been resolved by the physics engine.
func _offer(hit: Array) -> void:
	if _strikes.size() < BUDGET:
		_strikes.append(hit)
		return
	skipped += 1
	var weakest := 0
	for i in range(1,BUDGET):
		if _strikes[i][0] < _strikes[weakest][0]: weakest = i
	if hit[0] > _strikes[weakest][0]: _strikes[weakest] = hit


func _spend(run) -> void:
	if _strikes.is_empty(): return
	for hit in _strikes:
		if not is_instance_valid(hit[1]) or hit[1].is_queued_for_deletion(): continue
		var joules: float = hit[0]
		var body: RigidBody3D = hit[1]
		var at: Vector3 = hit[2]
		var n: Vector3 = hit[3]
		if body is Chunk:
			if not body.held or (body.thing is Pane and body.thing.shattered): continue
			body.thing.strike(at,n,joules,.09,body)
		elif body is Shell:
			if body.car.wreck: _skin(body,at,n,joules,hit[6])
			if body.mechanics: body.mechanics.impact(body,body.to_local(at),body.global_basis.inverse()*n,joules)
			body.load_panels(at,hit[4])
			body.collision.emit(at,hit[5],joules)
		# Furniture independently tears loose in Mount._integrate_forces.
		secondary += 1
		hits += 1
		work += joules
		peak = maxf(peak,joules)
		run.record("debris",at,clampf(joules/2400.,.12,1.))
	_strikes.clear()

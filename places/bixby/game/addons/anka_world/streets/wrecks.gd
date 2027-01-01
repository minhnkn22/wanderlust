extends Node3D
## What blows do to the cars of a place: the player's own, those of the traffic and those that stand about. Each gets a vehicles/wreck.gd when it is first struck, and wears it from then on.
##
##   var wrecks := Wrecks.new()
##   add_child(wrecks)
##   wrecks.join(ride)                          # its own car and the traffic. After ride.bumps, if there is one
##   wrecks.feel(hulls)                         # what shots, blades and blasts do to them
##   wrecks.impact = impact; wrecks.report = report        # weapons/, for glass that is seen and heard to break. Without them it only falls
##   func _physics_process(dt): ride.step(dt, wish); wrecks.sync(ride)
##   wrecks.struck.connect(func(id, came, closing): ...)
##
## A joined ride drives as a real car does when it hits something hard: what goes into a wall is gone at once, and it bounces back a little. ride.rescue() makes the player's car whole again.
## Cars of the traffic that drive no more stand with their hazard lights on for `wait` seconds and until nobody looks. Whoever comes into the town for them is whole.

const Blow := preload("../blow.gd")
const Car := preload("../vehicles/car.gd")
const Cooling := preload("../vehicles/cooling.gd")
const Steam := preload("../vehicles/steam.gd")
const Crumbs := preload("../vehicles/crumbs.gd")
const Fleet := preload("fleet.gd")
const Hulls := preload("hulls.gd")
const Wreck := preload("../vehicles/wreck.gd")
const OF_WALL := 0.35 # share of the energy that stays in the car when a wall breaks. ESTIMATE
const OF_BODY := 0.3 # and when somebody or something loose is thrown. ESTIMATE
const GRAZES := 0.9 # metres, half of what a wall touches that a car slides along. ESTIMATE
const SEEN := 4.0 # times that long it stands if somebody always looks. Then it drives off after all, or it would close the street for good
const HEADS := 9.0 # m/s from which somebody who is run over cracks the windscreen. ESTIMATE

## came: {crush, broke, flat} as wreck.gd has it.
signal struck(id: Variant, came: Dictionary, closing: float)

var impact
var report
## The ground under a place, for what falls. Set by join().
var ground := func(_at: Vector3) -> float: return 0.0
## Seconds that one of the traffic stands after it was wrecked, before it is gone as soon as nobody looks.
var wait := 60.0
## id -> wreck.gd
var all := {}
var crumbs := Crumbs.new()
var _places := {} # id -> its transform, and how it moves
var _hulls: Hulls
var _ride: WeakRef
## Follow the town's Solid by default. Zero disables handoff, a positive
## mask permits an independently built static road on the specified layers.
var flight_mask: int = -1:
	get:
		if flight_mask >= 0: return flight_mask
		var ride = _ride.get_ref() if _ride else null
		if not ride or not is_instance_valid(ride.town): return 0
		var ground_body = ride.town.solid_roads
		return ground_body.layer if is_instance_valid(ground_body) else 0
var breakable_mask := 0
## Set before join(). Keep the same drive damage through flight and landing.
var living := false
## Before join: resolve the powertrain by folder if the sheet omits electric.
var electric: Callable
var blunt_stall_joules := 0.0
var cooling := {} # id -> Cooling, shared with the shell during flight
var steam := {} # id -> Steam, only while a nearby model is venting
var _landed := {} # id -> mechanical state and missing panels
var _covers := {} # id -> missing fascia on a road model
var _loose := {} # id -> detached wheel bodies while the car is driving on lanes
var flying := {} # id -> Flight
var _pending := {}
const LAUNCH := 5.0 # m/s impulse per unit mass, estimated
const SEVERE := 17.0 # m/s normal closing speed, estimated

class Flight extends "../vehicles/free_chassis.gd":
	var vehicle := {}
	var quiet := 0.0
	var told := false


func _init() -> void:
	add_child(crumbs)


func _process(dt: float) -> void: crumbs.tick(dt)


## The wreck of a car, made when it is first asked for.
func of(id, folder: String) -> Wreck:
	if all.has(id) and all[id].folder == folder: return all[id]
	_clear_cooling(id)
	var it := Wreck.new(folder)
	if living:
		var sheet := Car.sheet_of(folder)
		if not sheet.has("rider"):
			var ev: bool = electric.call(folder) if electric.is_valid() else sheet.get("electric", true)
			cooling[id] = Cooling.new(it, Car.ends(sheet).x, ev)
			it.blunt_stall_joules = blunt_stall_joules
	all[id] = it
	it.broke.connect(_broke.bind(id))
	return it


func heal(id) -> void:
	ground_car(id)
	_reset_running_gear(id)
	if living and id is int:
		var ride = _ride.get_ref() if _ride else null
		if ride:
			for v in ride.traffic.vehicles:
				if v.id == id: v.erase("drive_limit")
	if not all.has(id): return
	all[id].heal()
	_clear_steam(id)
	if id is String and id == "own" and _ride and _ride.get_ref(): _ride.get_ref().driver.worn = {}
	if _hulls: _hulls.bend(id, null)


func busy(id) -> bool: return flying.has(id) or _pending.has(id)


# Transfer snapshots, never instances with callbacks bound to the old id.
func release_vehicle(id, ride) -> Dictionary:
	var saved := snapshot(id)
	_forget(id, ride)
	_places.erase(id)
	if _hulls:
		_hulls.suspend(id, true)
		_hulls.suspend(id, false)
	return saved


func receive_vehicle(id, folder: String, at: Transform3D, saved: Dictionary) -> void:
	place(id, at)
	if id is String and id == "own":
		restore(saved, folder)
		if all.has(id):
			var ride = _ride.get_ref()
			ride.car.wear(all[id])
			ride.driver.worn = _limits(id)
	elif saved:
		of(id, folder).restore(saved)
		if cooling.has(id): cooling[id].restore(saved.get("cooling", {}))
		if saved.has("running_gear"): _landed[id] = saved.running_gear.duplicate(true)


## The player's car and the traffic of a ride.gd.
func join(ride) -> void:
	# The player's model is already loaded. Build its panel index buffers
	# and deformation lookup during setup, before a collision needs them.
	# Traffic sharing this model reuses the same meshes.
	if is_instance_valid(ride.car) and not ride.car.body.parts.is_empty():
		Flight.prepare_panels(ride.car)
		if FileAccess.file_exists(ride.folder.path_join("far.glb.bin")):
			Wreck.shape_of(ride.folder)
	_ride = weakref(ride)
	ride.wrecks = self
	if living: ride.traffic.watch_wrecks = true
	ride.driver.hard = true
	ride.driver.crashed.connect(_crashed.bind(ride))
	ride.traffic.secondary.connect(_secondary.bind(ride))
	ride.traffic.turned_up.connect(func(v): _forget(v.id, ride))
	if ride.bumps: ride.bumps.bumped.connect(_bumped.bind(ride))
	ground = func(at: Vector3) -> float: return ride.town.footing.floor_height_at(at)


func feel(hulls: Hulls) -> void:
	_hulls = hulls
	hulls.made.connect(func(id): if all.has(id) and all[id].folder == hulls.folder(id) and not all[id].whole(): hulls.bend(id, all[id]))
	hulls.struck.connect(func(id, blow, _surface):
		if not hulls.bodies.has(id): return
		place(id, hulls.bodies[id].transform)
		hit(id, hulls.folder(id), blow))


## Where a car of your own stands and how it moves, before hit() or press() on it.
func place(id, at: Transform3D, velocity := Vector3.ZERO) -> void: _places[id] = [at, velocity]


func _place(id) -> Array: return _places.get(id, [Transform3D(), Vector3.ZERO])


# Attach before the first live dent so even an initial roadside impact can
# play the crush. A loaded wreck is already bent when the view first sees it.
func _live(id, folder: String) -> Wreck:
	var it := of(id, folder)
	var ride = _ride.get_ref() if _ride else null
	if ride:
		var view: Car = ride.car if id is String and id == "own" else ride.fleet.cars.get(id)
		if view and not view.wreck: view.wear(it)
	return it


## A blow of blow.gd on a car.
func hit(id, folder: String, blow: Dictionary, closing := 0.0) -> Dictionary:
	var it := _live(id, folder)
	if flying.has(id): return _done(id, it, flying[id].struck(blow), closing)
	if blow.kind == "blast" and _ride and _ride.get_ref():
		_shove(id, blow, _ride.get_ref())
	return _done(id, it, it.hit(blow, _place(id)[0]), closing)


func _shove(id, blow: Dictionary, ride) -> void:
	var impulse: Vector3 = blow.way * blow.get("vehicle_push", blow.push)
	if impulse.is_zero_approx(): return
	var turn: float = (blow.at - _place(id)[0].origin).cross(impulse).y
	var mass: float = ride.driver.drive.car.mass
	if id is String and id == "own":
		if impulse.length() >= mass * LAUNCH and _launch(ride, id, {}, mass, impulse, blow.at): return
		if ride.bike and impulse.length() >= mass * LAUNCH: ride.unseat(impulse / mass)
		ride.driver.shunt(impulse/mass, turn/(mass*1.69))
		_shock(ride.car, ride.car.global_basis.inverse() * impulse/mass)
	elif id is int:
		for v in ride.traffic.vehicles:
			if v.id != id or v.away: continue
			mass = v.kind.get("mass",mass*.85*v.kind.width/ride.driver.kind.width)
			if impulse.length() >= mass * LAUNCH and _launch(ride, id, v, mass, impulse, blow.at): return
			ride.traffic.shunt(v,impulse/mass,turn/(mass*1.69))
			_shock(ride.fleet.cars.get(id),_place(id)[0].basis.inverse()*impulse/mass)
			break


## So many joules left in a car by something at `at` that goes into it along `way`, both in the world. `patch` as in wreck.gd.
func press(id, folder: String, at: Vector3, way: Vector3, energy: float, patch := {}, closing := 0.0) -> Dictionary:
	var it := _live(id, folder)
	var to: Transform3D = _place(id)[0].affine_inverse()
	var came := {"crush": 0.0, "broke": [], "flat": []}
	if patch.has("normal"): patch = patch.merged({"normal": to.basis * patch.normal}, true)
	var local := (to.basis * way).normalized()
	came.crush = it.press(to * at, local, energy, patch, came)
	if living and _pending.has(id):
		# The road contact already deformed the metal. Its work also
		# reaches the drivetrain, once, before Jolt takes over.
		_pending[id].contacts.append([to * at, local, energy])
	return _done(id, it, came, closing)


func _done(id, it: Wreck, came: Dictionary, closing: float) -> Dictionary:
	if came.crush > 0.03 and _hulls: _hulls.bend(id, it)
	if came.crush > 0.0 or came.broke or came.flat or came.get("stalled", false): struck.emit(id, came, closing)
	return came


func _broke(what: String, box: AABB, id) -> void:
	var at: Transform3D = _place(id)[0]
	var moved: Vector3 = all[id].at(box.get_center())
	var middle := at * (box.get_center() + moved)
	if what == "tempered": crumbs.fall(box, at, _place(id)[1], ground.call(middle))
	elif impact and what != "tyre": impact.strike(middle, at.basis * Vector3(0, 0, signf(box.get_center().z)), at.basis * Vector3(0, 0, -signf(box.get_center().z)), 700.0, "glass", null, "blunt")
	if report: report.strike("rubber" if what == "tyre" else "glass", middle, 900.0 if what == "tempered" else 250.0)


# --- the player's car

# With a car of the traffic or with what never gives.
func _crashed(what: Dictionary, ride) -> void:
	var car: Car = ride.car
	place("own", car.transform, ride.driver.velocity())
	var own: String = ride.folder
	# What it drives into meets its front, though it stands askew. Only what it grazes meets its side.
	var low := {"low": 0.25, "high": 0.75} if what.has("id") else {}
	# The driver knows a flat world. The car stands on a hill, so all of it goes through the car's own space.
	var to: Transform3D = what.from.affine_inverse()
	var hill := car.transform.basis * to.basis
	var at: Vector3 = to * what.at
	var kick: Vector3 = what.get("kick", what.normal * what.closing)
	_shock(car, to.basis * kick)
	if not ride.bike: _consider("own", {}, what.closing, kick)
	if what.has("kick"):
		# A car can be struck from behind while travelling forward.
		press("own", own, car.transform * at, hill * what.normal, what.energy,
			low.merged({"wide": what.wide, "normal": hill * what.normal}), what.closing)
	elif what.normal.dot(-what.way) > 0.4: press("own", own, car.transform * at, hill * -what.way, what.energy, low.merged({"wide": what.wide, "normal": hill * what.normal}), what.closing)
	else:
		# All along it, from the corner on: it comes to lie flat against it.
		at.z = move_toward(at.z, 0.0, GRAZES)
		press("own", own, car.transform * at, car.transform.basis.x * signf((to.basis * what.normal).x), what.energy, low.merged({"wide": GRAZES}), what.closing)
	if ride.bike and what.closing >= LAUNCH: ride.unseat(kick)
	if not what.has("id"): return
	var v: Dictionary = what.vehicle
	if not v.kind.has("model"): return
	var folder: String = ride.models[v.kind.model].folder
	var stands: Transform3D = ride.traffic.pose(v)
	to = what.other.affine_inverse()
	var other_kick: Vector3 = what.get("other_kick", -what.normal * what.closing)
	_shock(ride.fleet.cars.get(v.id), to.basis * other_kick)
	_consider(v.id, v, what.closing, other_kick)
	hill = stands.basis * to.basis
	place(v.id, Hulls.axles_of(folder, stands), what.velocity)
	press(v.id, folder, stands * (to * what.at), hill * -what.normal, what.energy, {"wide": what.wide, "low": 0.25, "high": 0.75, "normal": hill * -what.normal}, what.closing)


# A collision farther down a line of traffic uses the very same contact
# patch as its yaw response. Keep the contact in each car's own coordinates
# until the transform on the road has been recovered.
func _secondary(a: Dictionary, b: Dictionary, contact: Dictionary, result: Dictionary, ride) -> void:
	for first in [true, false]:
		var v: Dictionary = a if first else b
		if not v.kind.has("model"): continue
		var folder: String = ride.models[v.kind.model].folder
		var stands: Transform3D = ride.traffic.pose(v)
		var to: Transform3D = (contact.a if first else contact.b).affine_inverse()
		var normal: Vector3 = stands.basis * (to.basis * (-contact.n if first else contact.n))
		var spot: Vector3 = stands * (to * (contact.at + 0.5 * Vector3.UP))
		place(v.id, Hulls.axles_of(folder, stands), v.loose.velocity)
		var kick: Vector3 = result.kick_a if first else result.kick_b
		_shock(ride.fleet.cars.get(v.id), to.basis * kick)
		_consider(v.id, v, result.closing, kick)
		press(v.id, folder, spot, normal, result.energy, {"wide": contact.wide,
			"low": 0.25, "high": 0.75, "normal": normal}, result.closing)


# A car beyond the draw distance may have a wreck but no chassis yet.
func _shock(car: Car, local_kick: Vector3) -> void:
	if car: car.springs.shock(local_kick)


# With what breaks, flies or falls: bumps.gd.
func _bumped(id, blow: Dictionary, came: Dictionary, ride) -> void:
	var folder: String = ride.folder
	var at: Transform3D = ride.car.transform
	var speed: Vector3 = ride.driver.velocity()
	if not id is String:
		var found: Array = ride.traffic.vehicles.filter(func(v): return v.id == id)
		if found.is_empty() or not found[0].kind.has("model"): return
		folder = ride.models[found[0].kind.model].folder
		at = Hulls.axles_of(folder, ride.traffic.pose(found[0]))
		speed = found[0].loose.velocity if found[0].loose else Vector3.ZERO
	var car: Car = ride.car if id is String else ride.fleet.cars.get(id)
	var mass: float = ride.driver.drive.car.mass if id is String else 1650.0
	_shock(car, at.basis.inverse() * (-blow.way * blow.push / mass))
	place(id, at, speed)
	run_into(id, folder, blow, came)


## The same for a car of your own that bumps.gd told of. Its place comes first.
func run_into(id, folder: String, blow: Dictionary, came: Dictionary) -> void:
	var closing: float = 2.0 * blow.energy / maxf(blow.push, 1.0)
	var alive: bool = came.has("part") or blow.on is PhysicalBone3D
	var share := 1.0
	var patch := {"wide": blow.get("broad", INF)}
	if alive or blow.on is RigidBody3D and not blow.on.freeze:
		share = OF_BODY
		patch = {"wide": 0.25, "low": 0.2, "high": 1.0}
	elif came.get("broke", false): share = OF_WALL
	if blow.normal != Vector3.ZERO: patch.normal = blow.normal
	press(id, folder, blow.at, -blow.way, blow.energy * share, patch, closing)
	if not alive or closing < HEADS: return
	# Their head meets the glass above where their legs met the bumper.
	var it := of(id, folder)
	var p: Vector3 = _place(id)[0].affine_inverse() * (blow.at as Vector3)
	if p.z > 0.0: return
	for pane in it.form.panes:
		if pane.what != "laminated" or absf(pane.normal.z) < 0.15: continue
		var box: AABB = pane.box
		var spot := Vector3(clampf(p.x, box.position.x + 0.15, box.end.x - 0.15), box.position.y + box.size.y * 0.35, box.position.z + box.size.z * 0.35)
		it.crack(spot, 0.35)
		it.changed.emit()
		struck.emit(id, {"crush": 0.0, "broke": ["laminated"], "flat": []}, closing)
		return


# Once per Ride step, outside its steering substeps. A free body shares the
# circuit but never steps it. Parked vehicles have no drive demand.
func thermal(ride, dt: float, pedal: float) -> void:
	if cooling.is_empty(): return
	if cooling.has("own"):
		var speed: float = ride.driver.speed()
		var load := absf(pedal) if speed * pedal >= 0 else 0.0
		if ride.driver.me: load = _demand(ride.driver.me)
		_heat("own", dt, absf(speed), load)
		ride.driver.worn = _limits("own")
	for v in ride.traffic.vehicles:
		if v.away or not cooling.has(v.id): continue
		_heat(v.id, dt, v.loose.velocity.length() if v.loose else v.v, _demand(v))
		if not flying.has(v.id): v.drive_limit = _limits(v.id)
	for id in cooling:
		if id is Array or (id is String and id != "own"): _heat(id, dt, 0, 0)


func _demand(v: Dictionary) -> float:
	return 0.0 if v.loose else clampf(v.push / maxf(v.kind.pull, 0.01), 0, 1)


func _heat(id, dt: float, speed: float, load: float) -> void:
	var loop: Cooling = cooling[id]
	if flying.has(id):
		var body: Flight = flying[id]
		speed = body.linear_velocity.length()
		load = absf(body.drive_force) / (body.mass * 8.0) # estimated full pull, m/s²
	loop.step(dt, speed, load)


func _vent(id) -> void:
	var loop: Cooling = cooling[id]
	var view := _view(id)
	if not is_instance_valid(view) or not view.is_visible_in_tree() or Steam.strength(loop) <= 0:
		_clear_steam(id)
		return
	if not steam.has(id):
		steam[id] = Steam.new()
		add_child(steam[id])
	steam[id].vent(loop, view.global_transform)


func _clear_steam(id) -> void:
	if not steam.has(id): return
	steam[id].queue_free()
	remove_child(steam[id])
	steam.erase(id)


func _clear_cooling(id) -> void:
	_clear_steam(id)
	cooling.erase(id)


## Every physics frame after ride.step(): whoever was struck wears it, and those that left the town leave it behind.
func sync(ride) -> void:
	for id in _pending:
		var job: Dictionary = _pending[id]
		var v: Dictionary = job.vehicle
		if v and (v.away or not v.loose or v.has("gone")): continue
		var mass: float = v.loose.get("mass", v.kind.get("mass", 1650.)) if v else ride.driver.drive.car.mass
		_launch(ride, id, v, mass, Vector3.ZERO, Vector3.ZERO, job.kick)
	_pending.clear()
	for id in flying.keys(): _follow(ride, id)
	if all.has("own") and ride.car.wreck != all.own:
		ride.car.wear(all.own)
		if _landed.has("own"): _dress("own", ride.car)
	if all.has("own"): ride.driver.worn = _limits("own")
	var there := {}
	for v in ride.traffic.vehicles:
		if v.away: continue
		there[v.id] = true
		if not all.has(v.id): continue
		if not flying.has(v.id) and v.loose and _limits(v.id).dead:
			# It stands, and once nobody looks somebody has towed it away.
			if not v.loose.has("wait"): v.loose.wait = wait * SEEN
			elif v.loose.rest > wait and (ride.traffic.unseen.call(ride.traffic.pose(v).origin) or (living and v.loose.rest > wait * SEEN)):
				ride.traffic.send_off(v)
		var car: Car = ride.fleet.cars.get(v.id)
		if car and car.wreck != all[v.id] and all[v.id].folder == ride.models[v.kind.model].folder:
			car.wear(all[v.id])
			if _landed.has(v.id): _dress(v.id, car)
	for row in ride._returned.values():
		if not all.has(row.id): continue
		var parked: Car = ride.fleet.cars.get(row.id)
		if parked and parked.wreck != all[row.id]:
			parked.wear(all[row.id])
			if _landed.has(row.id): _dress(row.id, parked)
	for id in all.keys():
		if id is String or id is Array or there.has(id): continue
		_forget(id, ride)
	for id in cooling: _vent(id)


# It left, and whoever comes under its number is another one.
func _forget(id, ride) -> void:
	ground_car(id)
	_reset_running_gear(id)
	if not all.has(id): return
	_clear_cooling(id)
	all.erase(id)
	_places.erase(id)
	if _hulls: _hulls.bend(id, null)
	var car: Car = ride.fleet.cars.get(id)
	if car: car.wear(null)


# Effects still felt when the inexpensive road solver takes over. Wreck
# already accounts for flats and bent mounts. Only add loss not captured by
# the tyre remaining flat, using the worse of the two estimates for drag.
func _limits(id) -> Dictionary:
	var limits: Dictionary = all[id].limits()
	if cooling.has(id):
		limits.power = cooling[id].factor
		limits.dead = limits.dead or limits.power == 0
	if not _landed.has(id): return limits
	var kept: Dictionary = _landed[id]
	var drive: Dictionary = kept.mechanical
	var missing: int = drive.loose.size() + drive.pending.size()
	limits.power = kept.power * limits.get("power", 1.0)
	# A later hit processed only by the lane solver can still trip
	# the original cut-off. Never revive a newly dead vehicle on sync.
	limits.dead = all[id].stalled or (limits.dead and all[id].depth[0] > kept.front + .005) or limits.power <= .01 or missing >= 2
	if missing:
		limits.top = minf(limits.top, 6.)
		limits.drag = maxf(limits.drag, 1.5)
	for key in drive.damage:
		if not all[id].form.wheels.has(key): continue
		var hub: Vector3 = all[id].form.wheels[key].at
		var wear: float = drive.damage[key]
		if hub.z < 0.:
			limits.pull -= signf(hub.x) * .10 * wear
		limits.drag = maxf(limits.drag, wear)
	return limits


func _view(id) -> Car:
	var ride = _ride.get_ref() if _ride else null
	if not ride: return null
	return ride.car if id is String and id == "own" else ride.fleet.cars.get(id)


func _snapshot(body: Flight) -> Dictionary:
	# Keep the live circuit in one place. A landed snapshot would go stale
	# as the car heats up, and its saved power must not count derating twice.
	var gear := body.mechanical_state()
	gear.erase("cooling")
	return {"mechanical": gear, "panels": body.panels(), "power": body.mechanics.mechanical_power,
		"front": body.car.wreck.depth[0], "folder": body.car.wreck.folder}


func _show_wheels(car: Car, saved: Dictionary, visible: bool) -> void:
	if not is_instance_valid(car): return
	for key in saved.mechanical.loose.keys() + saved.mechanical.pending.keys():
		for part in car.body.parts.get(key, []): part.visible = visible


func _repair_cover(id) -> void:
	if not _covers.has(id): return
	_covers[id].repair()
	_covers.erase(id)


func _hide_lost_parts(id, car: Car) -> void:
	_repair_cover(id)
	if "bumper-free" in _landed[id].panels:
		var cover := Flight.Fascia.new()
		cover.tear(car, 1., 0.)
		cover.hide_cover()
		_covers[id] = cover
	_show_wheels(car, _landed[id], false)


func _dress(id, car: Car) -> void:
	# Apply the existing panel restore once to a newly made view. Hinges
	# and tethered fascia rest on the lane and swing again in flight.
	var saved: Dictionary = _landed[id]
	var missing: Array = saved.panels.filter(func(k): return k.begins_with("door-") or k.begins_with("mirror-"))
	if missing:
		var fitter := Flight.new()
		fitter.car = car
		fitter.restore_panels(missing)
		fitter.free()
	_hide_lost_parts(id, car)


func _clear_loose(id) -> void:
	if not _loose.has(id): return
	for wheel in _loose[id].values():
		if not is_instance_valid(wheel): continue
		wheel.collision_layer = 0
		wheel.collision_mask = 0
		wheel.queue_free()
	_loose.erase(id)


func _reset_running_gear(id) -> void:
	if not _landed.has(id): return
	_repair_cover(id)
	_show_wheels(_view(id), _landed[id], true)
	_clear_loose(id)
	_landed.erase(id)


func _park(id, body: Flight) -> void:
	var saved := _snapshot(body)
	_landed[id] = saved
	if body.vehicle: body.vehicle.drive_limit = _limits(id)
	# Detached wheels continue rolling in this world while their former
	# car uses the road model. Remove their dependency on the controller.
	if body.mechanics.loose:
		_loose[id] = body.mechanics.loose.duplicate()
		for wheel in _loose[id].values():
			wheel.remove_collision_exception_with(body)
			wheel.reparent(self)
		body.mechanics.loose.clear()
	body.mechanics.cooling = null
	body.retire_mechanics()
	body._reset_panels()
	_hide_lost_parts(id, body.car)


func _resume(id, body: Flight) -> void:
	if not _landed.has(id):
		body.mechanics.cooling = cooling.get(id)
		return
	var saved: Dictionary = _landed[id]
	for key in _loose.get(id, {}):
		var wheel: RigidBody3D = _loose[id][key]
		if is_instance_valid(wheel):
			saved.mechanical.loose[key] = [wheel.global_transform, wheel.linear_velocity, wheel.angular_velocity]
	_clear_loose(id)
	_landed.erase(id)
	body.restore_panels(saved.panels)
	body.restore_mechanical(saved.mechanical)
	body.mechanics.cooling = cooling.get(id)


## The traffic is made anew by a place, so only the player's own is kept.
func state() -> Dictionary: return snapshot("own")


func snapshot(id) -> Dictionary:
	var result: Dictionary = all[id].state() if all.has(id) else {}
	if living and (flying.has(id) or _landed.has(id)):
		var saved: Dictionary = _snapshot(flying[id]) if flying.has(id) else _landed[id].duplicate(true)
		# The controller and loose objects return at rest after a load.
		for key in saved.mechanical.loose:
			var row: Array = saved.mechanical.loose[key]
			if _loose.has(id) and is_instance_valid(_loose[id].get(key)):
				row[0] = _loose[id][key].global_transform
			row[1] = Vector3.ZERO
			row[2] = Vector3.ZERO
		for key in saved.mechanical.pending: saved.mechanical.pending[key] = Vector3.ZERO
		result.running_gear = saved
	if result and cooling.has(id): result.cooling = cooling[id].state()
	return result


func restore(from: Dictionary, folder: String) -> void:
	heal("own")
	if from:
		of("own", folder).restore(from)
		if cooling.has("own"): cooling.own.restore(from.get("cooling", {}))
		if living and from.has("running_gear") and from.running_gear.folder == folder:
			_landed.own = from.running_gear.duplicate(true)
			var car := _view("own")
			if is_instance_valid(car):
				car.wear(all.own)
				if _landed.own.mechanical.loose and is_inside_tree() and car.is_inside_tree():
					# Use the same wheel construction as a real handoff. The
					# temporary chassis never takes a simulation step.
					var fitter := _chassis(car, {}, Vector3.ZERO, _ride.get_ref().driver.drive.car.mass)
					_resume("own", fitter)
					_park("own", fitter)
					fitter.free()
				else: _dress("own", car)
		if _hulls: _hulls.bend("own", all.own)
		if _ride and _ride.get_ref(): _ride.get_ref().driver.worn = _limits("own")


func carry_over(by: Vector3) -> void:
	crumbs.carry_over(by)
	for body in flying.values():
		body.position += by
		if body.mechanics:
			for wheel in body.mechanics.loose.values(): wheel.global_position += by
	for saved in _landed.values():
		for row in saved.mechanical.loose.values(): row[0].origin += by
	for loose in _loose.values():
		for wheel in loose.values():
			if is_instance_valid(wheel): wheel.global_position += by


# The driver's callback precedes the end of the collision tick. Take over
# during sync(), after both vehicles have their post-impact velocities.
func _consider(id, v: Dictionary, closing: float, kick: Vector3) -> void:
	if flight_mask and closing >= SEVERE and kick.length() >= LAUNCH:
		# A car can be struck and reach a third car before the next sync.
		if living and _pending.has(id): _pending[id].kick += kick
		else: _pending[id] = {"vehicle": v, "kick": kick, "contacts": []}


func _chassis(car: Car, v: Dictionary, speed: Vector3, mass: float) -> Flight:
	var body := Flight.new()
	body.vehicle = v
	body.collision_layer = _hulls.layer if _hulls else 1
	body.collision_mask = flight_mask | breakable_mask | body.collision_layer
	body.road_mask = flight_mask
	body.breakable_mask = breakable_mask
	body.brake = .6
	add_child(body)
	body.latch_failure = true
	body.adaptive = living
	body.dynamics6 = living
	body.take(car, speed, mass)
	return body


func _launch(ride, id, v: Dictionary, mass: float, impulse: Vector3, at: Vector3, kick := Vector3.ZERO) -> bool:
	if not flight_mask or flying.has(id) or not is_inside_tree(): return false
	var car: Car = ride.fleet.cars.get(id) if v else ride.car
	if not is_instance_valid(car) or not car.is_inside_tree() or car.sheet.has("rider"): return false
	var t: Transform3D = Hulls.axles_of(all[id].folder, ride.traffic.pose(v)) if v else car.transform
	var exclude: Array[RID] = []
	if _hulls and _hulls.bodies.has(id): exclude.append(_hulls.bodies[id].get_rid())
	var query := PhysicsRayQueryParameters3D.create(t.origin + Vector3.UP * .35, t.origin + Vector3.DOWN * .6, flight_mask, exclude)
	var road := get_world_3d().direct_space_state.intersect_ray(query)
	if not road or not road.collider is StaticBody3D or road.normal.y < .6: return false
	var speed: Vector3 = ride.driver.velocity()
	var yaw: float = ride.driver.drive.spin
	if v:
		speed = v.loose.velocity if v.loose else -t.basis.z * v.v
		yaw = v.loose.spin if v.loose else 0.
		ride.traffic.struck_car(v, ride.traffic.flat(t), speed, yaw, -1., mass)
		v.loose.flying = true
		v.loose.erase("wait")
	else:
		ride.driver.release()
		ride.driver.drive.stop(ride.driver.pose.basis.get_euler().y)
	if _hulls: _hulls.suspend(id, true)
	if car.wreck != all[id]: car.wear(all[id])
	car.transform = t
	_repair_cover(id)
	var body := _chassis(car, v, speed, mass)
	if living:
		_resume(id, body)
		for contact in _pending.get(id, {}).get("contacts", []):
			body.mechanics.impact(body, contact[0], contact[1], contact[2])
		if not impulse.is_zero_approx():
			body.mechanics.impact(body, body.to_local(at), body.global_basis.inverse() * impulse.normalized(), .5 * impulse.length_squared() / mass)
	body.set_meta("car", id)
	body.angular_velocity = Vector3.UP * yaw
	if not impulse.is_zero_approx():
		body.apply_impulse(impulse, at - body.global_position)
		body.load_panels(at, impulse)
	elif not kick.is_zero_approx():
		# The road solver already transferred linear and yaw momentum.
		# Add the missing pitch/roll from the estimated bumper height.
		body.apply_torque_impulse((-.15 * Vector3.UP).cross(kick * mass))
	flying[id] = body
	return true


func _follow(ride, id) -> void:
	var body: Flight = flying[id]
	var v := body.vehicle
	if not is_instance_valid(body.car) or v and (v.away or v.has("gone")):
		ground_car(id)
		return
	var t := body.global_transform
	var speed := body.linear_velocity
	var where: Transform3D = ride.traffic.flat(t)
	place(id, t, speed)
	if v:
		var ends := Car.ends(body.car.sheet)
		where = ride.traffic.flat(t.translated_local(Vector3(0, 0, (ends.y - ends.x) * .5)))
		v.loose.pose = where
		v.loose.velocity = speed * Vector3(1,0,1)
	else:
		ride.driver.pose = where
		ride.driver._take_velocity(speed * Vector3(1,0,1))
	var quiet := speed.length() < .42 and body.angular_velocity.length() < .24
	body.quiet = body.quiet + get_physics_process_delta_time() if quiet else 0.
	if body.quiet >= .35 and t.basis.y.y > .93 and body.grounded >= 3 and absf(t.origin.y - ride.town.footing.base(t.origin.x, t.origin.z)) < .5:
		ground_car(id)
		return
	if t.origin.y < ride.town.footing.base(t.origin.x,t.origin.z) - 8.:
		# A streamed road can vanish while the car is airborne.
		if v: ride.traffic.send_off(v)
		else: ride.rescue()
		ground_car(id)
	elif v and body.quiet > wait and (ride.traffic.unseen.call(t.origin) or body.quiet > wait * SEEN):
		ride.traffic.send_off(v)
		ground_car(id)
	elif not v and body.quiet > 2.5 and not body.told:
		body.told = true
		ride.stuck.emit()


## Give back control on landing, rescue or load. Release the dynamic body
## before restoring the bullet hull so that neither sees its own vehicle.
func ground_car(id) -> void:
	_pending.erase(id)
	if not flying.has(id): return
	var body: Flight = flying[id]
	flying.erase(id)
	if is_instance_valid(_hulls): _hulls.suspend(id, false)
	if body.mechanics and is_instance_valid(body.car) and body.is_inside_tree() and not is_queued_for_deletion():
		_park(id, body)
	body.collision_layer = 0
	body.collision_mask = 0
	body.set_physics_process(false)
	body.queue_free()
	var ride = _ride.get_ref()
	if body.vehicle:
		var out: Dictionary = body.vehicle.loose
		if out.has("flying"):
			out.erase("flying")
			out.velocity = Vector3.ZERO
			out.spin = 0.
	elif ride and is_instance_valid(ride.car):
		ride.driver.place(body.position, ride.driver.pose.basis.get_euler().y)
		ride.car.transform = ride.driver.stand(0.)
		ride.car.put(0.)


func _exit_tree() -> void:
	for id in flying.keys(): ground_car(id)
	for id in _landed.keys(): _reset_running_gear(id)

extends Node3D
# Everybody else: cars, taxis, motorbikes with their riders, buses on their stops, cars at the kerb and people on foot. Who and how many is
# data/life.json. How they move is Atum World's: streets/around.gd, traffic.gd, parked.gd, strollers.gd. What is drawn: vehicles/fleet.gd and
# people/crowd.gd. A model whose folder is not there yet borrows the shape of its fallback at its own size.

const Around := preload("res://addons/anka_world/streets/around.gd")
const Parked := preload("res://addons/anka_world/streets/parked.gd")
const Strollers := preload("res://addons/anka_world/streets/strollers.gd")
const Traffic := preload("res://addons/anka_world/streets/traffic.gd")
const Fleet := preload("res://addons/anka_world/vehicles/fleet.gd")
const Motorcar := preload("res://addons/anka_world/vehicles/motorcar.gd")
const Plates := preload("res://addons/anka_world/vehicles/plates.gd")
const Crowd := preload("res://addons/anka_world/people/crowd.gd")
const FOLDERS := ["res://assets/cars/", "res://assets/bikes/"]
const PLATES := 55.0
const BLINK := 0.75

var main
var data: Dictionary
var around := Around.new()
var parked := Parked.new()
var strollers := Strollers.new()
var fleet := Fleet.new()
var plates := Plates.new()
var crowd := Crowd.new()
var buses: Array[Dictionary] = []
## Models with a folder of their own, for a report.
var real := []
var _bikes := []
var _level := 0
var _stops: Array = []
var _random := RandomNumberGenerator.new()
var _parked := []
var _clock := 0.0
var _night := 0.0
var _drawn := true


func setup(place) -> void:
	main = place
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/life.json"))
	_random.seed = int(data.seed)
	_level = int(data.level)
	_drawn = DisplayServer.get_name() != "headless"
	add_child(fleet)
	add_child(plates)
	add_child(crowd)
	plates.setup()
	crowd.open("res://assets/people")
	_models()
	var net = main.traffic.net
	around.busy = data.busy
	around.count = int(data.levels[_level])
	var kinds := []
	for row in data.moving:
		var kind := _kind(row)
		if not kind.is_empty(): kinds.append(kind)
	around.setup(main.traffic, kinds, int(data.seed))
	around.came.connect(_dress)
	for tree in main.town.plan.trees: parked.clear.append([Vector3(tree[0], 0, tree[-1]) if tree is Array else Vector3(tree.at[0], 0, tree.at[-1]), 0.5])
	var standing := kinds.filter(func(k): return k.as == "car" and k.use == "")
	standing.append(_kind({"model": "bike", "as": "motorcycle", "share": data.parked.bikes}))
	parked.setup(net, main.town.footing, int(data.seed), data.parked.share, standing)
	strollers.count = int(data.walkers)
	strollers.cast = maxi(1, crowd.people.size())
	strollers.tints = data.clothes.map(func(c): return Color(Color(c), 0.35))
	strollers.travel = func(who): return crowd.travel("walk", who) if who < crowd.people.size() else 1.3
	strollers.unseen = main.unseen
	strollers.blocked = _taken
	strollers.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/paths.json")), main.town.footing, int(data.seed))
	_send_buses()


func _exit_tree() -> void:
	Motorcar.forget()


func _models() -> void:
	for id in data.models:
		if id == "about": continue
		var row: Array = data.models[id]
		var sort := "bus" if id.ends_with("bus") else "car"
		if _add(id): continue
		var like: Dictionary = data.fallback[sort]
		fleet.add(id, FOLDERS[0] + like.model, Vector3(row[1] / like.size[1], row[2] / like.size[2], row[0] / like.size[0]))
	# Whatever scooters there are.
	for name in ResourceLoader.list_directory(FOLDERS[1]) if DirAccess.dir_exists_absolute(FOLDERS[1]) else PackedStringArray():
		var id := String(name).trim_suffix("/")
		if id.begins_with("vinfast_") and _add(id): _bikes.append(id)
	if _bikes.is_empty():
		_bikes.append("stand_scooter")
		fleet.add("stand_scooter", FOLDERS[1] + "stand_scooter")


func _add(id: String) -> bool:
	for folder in FOLDERS:
		# A street full of whole bodies would stop the game. tools/vehicles/far.py makes the light copy.
		if FileAccess.file_exists(folder + id + "/far.glb.bin") and fleet.add(id, folder + id):
			real.append(id)
			return true
	return false


# One row of data as traffic.gd wants it.
func _kind(row: Dictionary) -> Dictionary:
	var sort: String = row.get("as", "car")
	var kind: Dictionary = data.driving[sort].duplicate()
	kind.merge({"as": sort, "model": row.model, "share": row.get("share", 1.0), "use": row.get("use", ""), "plate": row.get("plate", "trade" if row.get("use", "") else "private")})
	if data.models.has(row.model):
		var size: Array = data.models[row.model]
		kind.merge({"length": size[0], "width": size[1], "axles": size[3]}, true)
	return Traffic.kind(kind)


# How one of them looks, for as long as it is here.
func _dress(v: Dictionary) -> void:
	v.look = _look(v.kind, v.id, _random)


func _look(kind: Dictionary, key, random: RandomNumberGenerator) -> Dictionary:
	var look := {"key": key, "model": kind.model, "paint": {}, "at": Transform3D(), "speed": 0.0, "angle": 0.0, "lamps": 0}
	var bike: bool = kind.as == "motorcycle"
	if bike:
		look.model = _bikes[random.randi() % _bikes.size()]
		look.riders = [_rider(random)]
		if random.randf() < data.riders.two: look.riders.append(_rider(random))
	if kind.use == "taxi": look.paint = data.taxi.paint
	elif kind.as == "bus": look.paint = data.bus.paint
	elif not fleet.models[look.model].sheet.has("paints"):
		look.paint = {"pigment": data.bike_paints[random.randi() % data.bike_paints.size()], "metal": 0.1, "flake": 0.4} if bike else data.car_paints[random.randi() % data.car_paints.size()]
	else: look.paint = fleet.paint(look.model, random.randf())
	look.says = Plates.invent(data.plates.motorcycle if bike else data.plates[kind.plate], random)
	look.ground = Color(data.plates.motorcycle.ground if bike else data.plates[kind.plate].ground)
	look.bike = bike
	return look


func _rider(random: RandomNumberGenerator) -> Dictionary:
	return {"who": random.randi() % strollers.cast, "helmet": random.randf() < data.riders.helmet, "tint": Color(Color(data.helmets[random.randi() % data.helmets.size()]).srgb_to_linear(), 0.0), "phase": 0.0}


## Buses go from stop to stop. `v.to` and `v.route` are what traffic.gd keeps to.
func _send_buses() -> void:
	var kind: Dictionary = data.driving.bus.duplicate()
	var size: Array = data.models[data.bus.model]
	kind.merge({"as": "bus", "model": data.bus.model, "length": size[0], "width": size[1], "axles": size[3], "roads": data.bus.roads, "use": "bus", "plate": "trade"})
	kind = Traffic.kind(kind)
	var net = main.traffic.net
	_stops = JSON.parse_string(FileAccess.get_file_as_string("res://data/buses.json")).stops
	for stop in _stops:
		stop.lane = int(stop.lane)
		if stop.lane >= net.lanes.size() or net.point(stop.lane, stop.s).distance_to(Vector3(stop.at[0], 0, stop.at[1])) > 2.0:
			push_error("The town is newer than data/buses.json. Run tools/buses.gd")
			return
	for i in int(data.bus.count):
		var at := i * _stops.size() / int(data.bus.count)
		var v: Dictionary = main.traffic.add(kind, _stops[at].lane, _stops[at].s, PackedInt32Array([_stops[at].lane]))
		if v.is_empty(): continue
		_dress(v)
		var bus := {"v": v, "next": at, "stands": _random.randf() * data.bus.stands}
		buses.append(bus)
		v.stop = _stops[at].s
		v.v = 0.0


func _drive_buses(dt: float) -> void:
	for bus in buses:
		var v: Dictionary = bus.v
		if v.get("still", 0.0) > 60.0 and v.lane != _stops[bus.next].lane and main.unseen(main.traffic.pose(v).origin):
			# Shut in by something that will not go, such as a car left in the street. It turns up at the stop it was going to.
			var on: Dictionary = _stops[bus.next]
			if main.unseen(Vector3(on.at[0], 0, on.at[1])):
				main.traffic.remove(v)
				var again: Dictionary = main.traffic.add(v.kind, on.lane, on.s, PackedInt32Array([on.lane]))
				if again.is_empty(): main.traffic.vehicles.append(v)
				else:
					again.merge({"look": v.look, "stop": on.s, "v": 0.0}, true)
					bus.v = again
				continue
		if v.away or v.loose or v.v > 0.1 or v.lane != _stops[bus.next].lane or v.s < _stops[bus.next].s - 4.0: continue
		bus.stands -= dt
		if bus.stands > 0.0: continue
		bus.stands = float(data.bus.stands)
		bus.next = (bus.next + 1) % _stops.size()
		var to: Dictionary = _stops[bus.next]
		# Nothing that it was let into on its old way may stay taken.
		for id in v.holds.duplicate(): main.traffic._release(v, id)
		v.route = main.traffic.net.route(v.lane, to.lane, v.kind.width, "bus")
		v.merge({"to": to.lane, "to_s": to.s, "stop": INF, "plan": PackedInt32Array()}, true)
		main.traffic.choose(v)


func in_the_way() -> Array:
	return strollers.on_the_road()


## The simulation without its picture.
func think(dt: float, eye: Vector3) -> void:
	if dt <= 0.0: return
	_clock = fmod(_clock + dt, BLINK)
	around.step(dt, eye)
	_drive_buses(dt)
	if parked.follow(eye): _park(eye)
	strollers.step(dt, eye, main.traffic)


func step(dt: float, eye: Vector3) -> void:
	think(dt, eye)
	var near := {}
	for v in main.traffic.vehicles:
		# There is no recording of a motorbike yet, and a car's would be wrong.
		if v.away or v.kind.as == "motorcycle" or not v.has("look"): continue
		if v.look.at.origin.distance_squared_to(eye) < 6400.0: near[v.id] = v.look.at.origin
	main.heard.traffic = near
	if _drawn: show_all(dt, eye)


# Parked cars are solid for whoever is on foot or drives into them.
func _park(eye: Vector3) -> void:
	var blocks: Dictionary = main.town.footing.blocks
	for key in blocks.keys():
		if key is String and key.begins_with("parked "): blocks.erase(key)
	_parked.clear()
	for car in parked.cars:
		if not car.has("look"):
			var random := RandomNumberGenerator.new()
			random.seed = hash([data.seed, car.id])
			car.look = _look(car.kind, "p" + car.id, random)
			car.look.at = car.at
			if car.look.bike:
				# On its side stand, and nobody on it.
				car.look.riders = []
				car.look.at = car.at * Transform3D(Basis(Vector3.BACK, 0.14), Vector3.ZERO)
		_parked.append(car.look)
		if car.at.origin.distance_to(eye) < 95.0:
			blocks["parked " + car.id] = {"at": car.at.origin + Vector3.UP * 0.8, "size": Vector3(car.kind.width, 1.6, car.kind.length), "rotation": car.at.basis.get_euler().y}


func _taken(at: Vector3) -> bool:
	for b in main.town.footing.blocks.values():
		var off: Vector3 = at - b.at
		if absf(off.x) + absf(off.z) > 5.0: continue
		off = off.rotated(Vector3.UP, -b.get("rotation", 0.0))
		if absf(off.x) < b.size.x * 0.5 + 0.35 and absf(off.z) < b.size.z * 0.5 + 0.35: return true
	return not main.ride and Vector2(at.x - main.walker.body.x, at.z - main.walker.body.z).length() < 0.6


func show_all(dt: float, eye: Vector3) -> void:
	var all := []
	var people := []
	var signs := []
	var lit := _clock < BLINK * 0.55
	for v in main.traffic.vehicles:
		if v.away or not v.has("look"): continue
		var look: Dictionary = v.look
		var was: float = look.at.basis.get_euler().y
		look.at = main.traffic.pose(v)
		var speed: float = v.loose.velocity.length() if v.loose else v.v
		look.speed = speed
		look.lamps = int(_night > 0.05) | (2 if v.brake else 0) | (4 if v.blink == -1 and lit else 0) | (8 if v.blink == 1 and lit else 0)
		var turned := angle_difference(was, look.at.basis.get_euler().y)
		if dt > 0.0 and speed > 0.5 and absf(turned) < 0.5:
			look.angle = lerpf(look.angle, atan(turned / dt * v.kind.axles / speed), 1.0 - exp(-8.0 * dt))
			if look.bike:
				# Two wheels lean into a bend by as much as the bend pushes.
				look.lean = lerpf(look.get("lean", 0.0), clampf(atan(turned / dt * speed / 9.81), -0.6, 0.6), 1.0 - exp(-6.0 * dt))
		if look.bike: look.at.basis = look.at.basis * Basis(Vector3.BACK, look.get("lean", 0.0))
		all.append(look)
	all.append_array(_parked)
	for look in all:
		if look.at.origin.distance_to(eye) > PLATES and not look.bike: continue
		var model: Dictionary = fleet.models[look.model]
		if look.bike: _seat(look, model, people)
		if look.at.origin.distance_to(eye) < PLATES: _sign(look, model, signs)
	fleet.show_vehicles(dt, eye, all)
	plates.show_plates(signs)
	if crowd.people: crowd.show_people(eye, strollers.people + people)


func _seat(look: Dictionary, model: Dictionary, people: Array) -> void:
	# The pose is made for one hip point, and other scooters say where theirs is.
	var hip: Array = model.sheet.get("rider", {}).get("hip", [0, 0.90, 0.17])
	var off := Vector3(hip[0], hip[1] - 0.90, hip[2] - 0.17)
	for i in look.riders.size():
		var rider: Dictionary = look.riders[i]
		rider.clip = "ride" if i == 0 else "pillion"
		rider.at = look.at * Transform3D(Basis(), off)
		people.append(rider)


func _sign(look: Dictionary, model: Dictionary, signs: Array) -> void:
	var rows: Array = model.sheet.get("plates", [])
	for row in rows:
		var front: bool = row.get("front", row.center[2] < 0.0)
		var at := Transform3D(Basis(Vector3.UP, PI if front else 0.0) * Basis(Vector3.RIGHT, row.get("tilt", 0.0)), Vector3(row.center[0], row.center[1], row.center[2]) * model.size)
		at.origin += at.basis.z * 0.012
		var size: Array = data.plates.bike if look.bike else data.plates.front if front else data.plates.rear
		signs.append({"at": look.at * at, "size": Vector2(size[0], size[1]), "says": look.says, "ground": look.ground, "rows": 1 if front else 2})


func lit(sun_height: float) -> void:
	_night = 1.0 - smoothstep(0.02, 0.14, sun_height)


func fill(eye: Vector3) -> void:
	around.fill(eye)
	parked.follow(eye, true)
	_park(eye)
	strollers.fill(eye)
	if not main.capturing: return
	fleet.ready_all()
	# Time enough for them to spread out as they would, and for the wheels to turn.
	for i in 240:
		main.traffic.step(1.0 / 20, main.on_the_road())
		strollers.step(1.0 / 20, eye, main.traffic)
		_drive_buses(1.0 / 20)
	for i in fleet.most + 2: show_all(1.0 / 60, eye)


func _unhandled_key_input(event: InputEvent) -> void:
	if not main or main.capturing or not event.pressed or event.echo or event.physical_keycode != KEY_N: return
	_level = (_level + 1) % data.levels.size()
	around.count = int(data.levels[_level])
	main.say.emit("Traffic · %d vehicles near you" % around.count if around.count else "No traffic")

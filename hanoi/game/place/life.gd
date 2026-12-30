extends Node3D
# Everybody else: cars, taxis, motorbikes with their riders, buses on their stops, cars at the kerb and people on foot. Who and how many is
# data/life.json. All else is Atum World's: around, traffic, parked, strollers, buses and fleet in streets/, and people/crowd.gd.
# A model whose folder is not there yet borrows the shape of its fallback at its own size.

const Around := preload("res://addons/anka_world/streets/around.gd")
const Buses := preload("res://addons/anka_world/streets/buses.gd")
const Fleet := preload("res://addons/anka_world/streets/fleet.gd")
const Parked := preload("res://addons/anka_world/streets/parked.gd")
const Strollers := preload("res://addons/anka_world/streets/strollers.gd")
const People := preload("res://addons/anka_world/people/people.gd")
const Visitors := preload("res://addons/anka_world/people/visitors.gd")
const Crowd := preload("res://addons/anka_world/people/crowd.gd")
## Metres to which scooters stand before the houses.
const STANDS := 75.0
const FOLDERS := ["res://assets/cars/", "res://assets/bikes/"]

var main
var data: Dictionary
var around := Around.new()
var buses := Buses.new()
var parked := Parked.new()
var strollers := Strollers.new()
var fleet := Fleet.new()
var crowd := Crowd.new()
## Those who stand and look, data/people.json.
var visitors := Visitors.new()
## Models with a folder of their own, for a report.
var real := []
var _level := 0
var _bus := {}
var _depot: Array[Transform3D] = []
var _stands: Array = []
# Cars that stand off the road.
var _lot: Array[Dictionary] = []
# Who sits, sells and talks before shophouses, by tools/dress.py: [pose, x, y, z, turn].
var _company: Array = []
var _guests := []
var _asked := Vector3.INF
var _scooters: Array = []
var _drawn := true
var _settled := 0


func setup(place) -> void:
	main = place
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/life.json"))
	_level = int(data.level)
	_drawn = DisplayServer.get_name() != "headless"
	add_child(crowd)
	crowd.open("res://assets/people")
	add_child(visitors)
	# A local library is optional. The path comes only from the local environment, never from a saved game.
	var library = null
	var humans := OS.get_environment("ATUM_HUMANS")
	if humans.is_absolute_path() and FileAccess.file_exists(humans.path_join("library/looks.json")):
		library = People.new(humans.path_join("library"))
	var gathering: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/people.json"))
	visitors.set_down(gathering.rows, "res://assets/people/lookout", main.town.footing, library)
	var models := the_models()
	fleet.near = data.whole.within
	fleet.most = int(data.whole.at_most)
	# A whole car has up to 170,000 triangles, drawn again for each shadow map.
	if main.parts.has("finish") and main.parts.finish.finish.middle: fleet.most = 2
	if main.parts.has("finish") and main.parts.finish.finish.cheap: fleet.most = 1
	# One picture of the street for the paint and glass of all vehicles near the eye.
	if main.parts.has("finish"): fleet.mirror = main.parts.finish.finish.mirror
	fleet.drivers = Fleet.people("res://assets/people/rocketbox")
	add_child(fleet)
	fleet.setup(main.traffic, models)
	var kinds := Fleet.kinds(models)
	around.busy = data.busy
	around.count = int(data.levels[_level])
	around.setup(main.traffic, kinds.filter(func(k): return k.as != "bus"), int(data.seed))
	for tree in main.town.plan.trees: parked.clear.append([Vector3(tree[0], 0, tree[-1]) if tree is Array else Vector3(tree.at[0], 0, tree.at[-1]), 0.5])
	for spot in data.parked.get("clear", {}).get("spots", []): parked.clear.append([Vector3(spot[0], 0, spot[1]), spot[2]])
	# Nobody parks where people cross: x, z, turn and how wide the road is there.
	for row in JSON.parse_string(FileAccess.get_file_as_string("res://data/ground/crossings.json")).rows:
		var over: Vector3 = Basis(Vector3.UP, row[2]) * Vector3(0, 0, row[3] * 0.5)
		for end in [-1.0, 1.0]: parked.clear.append([Vector3(row[0], 0, row[1]) + over * end, 3.0])
	# Nor in the way through the gate of a school.
	for g in JSON.parse_string(FileAccess.get_file_as_string("res://data/finish/grounds.json")).gates: parked.clear.append([Vector3(g.at[0], 0, g.at[-1]), g.wide * 0.5 + 2.5])
	# Nor among tables, stalls and their guests: middle, turn, width along the wall and depth of each group.
	for g in JSON.parse_string(FileAccess.get_file_as_string("res://data/finish/company.json")).groups:
		for k in [-1.0, 0.0, 1.0]: parked.clear.append([Vector3(g[0], 0, g[2]) + Basis(Vector3.UP, g[3]) * Vector3(k * maxf(g[4] - g[5], 0.0) * 0.5, 0, 0), g[5] * 0.5])
	var standing := kinds.filter(func(k): return k.as == "car" and not k.has("use"))
	var bikes := kinds.filter(func(k): return k.as == "motorcycle")
	var all: float = bikes.reduce(func(sum, k): return sum + k.share, 0.0)
	standing.append_array(bikes.map(func(k): return k.merged({"share": data.parked.bikes * k.share / all}, true)))
	_cars_there(standing, models)
	parked.mixed = float(data.parked.mixed)
	parked.ways = data.parked.ways
	parked.setup(main.traffic.net, main.town.footing, int(data.seed), data.parked.share, standing)
	if main.parts.has("finish") and main.parts.finish.finish.how: _stands = main.parts.finish.finish._things.get("scooter", [])
	if FileAccess.file_exists("res://data/finish/company.json"): _company = JSON.parse_string(FileAccess.get_file_as_string("res://data/finish/company.json")).people
	# Twenty places in the rows, shared out as the traffic is.
	for k in bikes: for n in roundi(20.0 * k.share / all): _scooters.append(k)
	if bikes.is_empty(): _stands = []
	_bus = kinds.filter(func(k): return k.as == "bus")[0]
	for row in JSON.parse_string(FileAccess.get_file_as_string("res://data/ground/set.json")).get("buses", []): _depot.append(Transform3D(Basis(Vector3.UP, row[2]), Vector3(row[0], 0, row[1])))
	strollers.count = int(data.walkers)
	strollers.far = data.get("walkers_within", 100.0)
	strollers.cast = maxi(1, crowd.people.size())
	strollers.tints = data.clothes.map(func(c): return Color(Color(c), 0.35))
	strollers.travel = func(who): return crowd.travel("walk", who) if who < crowd.people.size() else 1.3
	strollers.unseen = main.unseen
	strollers.blocked = _taken
	strollers.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/paths.json")), main.town.footing, int(data.seed))
	buses.unseen = main.unseen
	if not buses.setup(main.traffic, kinds.filter(func(k): return k.as == "bus")[0], JSON.parse_string(FileAccess.get_file_as_string("res://data/buses.json")).stops, int(data.bus.count), data.bus.stands, int(data.seed)):
		push_error("The town is newer than data/buses.json. Run tools/buses.gd")


# Cars on the paving before shops, and those that a photograph shows. Each spot always has the same car.
func _cars_there(kinds: Array, models: Array) -> void:
	var cars := kinds.filter(func(k): return k.as == "car")
	if cars.is_empty(): return
	var total := 0.0
	for k in cars: total += k.share
	var rows: Array = data.get("stands", {}).get("rows", []).map(func(r): return [r[0], r[1], deg_to_rad(r[2])] + r.slice(3))
	if main.parts.has("finish") and main.parts.finish.finish.how:
		for r in main.parts.finish.finish._things.get("car", []): rows.append([r[0], r[2], r[3]])
	for i in rows.size():
		var row: Array = rows[i]
		var kind: Dictionary = {}
		if row.size() > 3:
			# The last of its kind in the list: a VF 9 from the showroom comes after the one that drives.
			for k in cars:
				if models[k.model].folder.get_file() == row[3]: kind = k
		var dice := absi(hash(i * 5381 + 11)) % 10007 / 10007.0 * total
		for k in cars:
			if kind: break
			dice -= k.share
			if dice <= 0.0: kind = k
		if not kind: kind = cars[0]
		var spot := Vector3(row[0], 0, row[1])
		# Those that a rule has set stood up to half a metre in the lane here and there, and no bus came past. The photographed ones stay where they are.
		if row.size() == 3: spot = Parked.make_way(main.traffic.net, main.town.footing, Transform3D(Basis(Vector3.UP, row[2]), spot), Vector2(kind.width, kind.length) * 0.5).origin
		if not spot.is_finite(): continue
		var y: float = main.town.footing.floor_height_at(spot)
		_lot.append({"kind": kind, "at": Transform3D(Basis(Vector3.UP, row[2]), Vector3(spot.x, 0.0 if is_nan(y) else y, spot.z))})
		if row.size() > 4: _lot[-1].paint = {"pigment": row[4], "metal": 0.4, "flake": 0.5}
	main.traffic.stand(_lot.map(func(c): return {"pose": c.at, "half": Vector2(c.kind.width, c.kind.length) * 0.5}))


# How much of its full number something has at this hour.
func _share(what: String) -> float:
	var line: Array = data.get("hours", {}).get(what, [[0, 1], [24, 1]])
	for i in line.size() - 1:
		if main.hour <= line[i + 1][0]: return remap(main.hour, line[i][0], line[i + 1][0], line[i][1], line[i + 1][1])
	return line[-1][1]


func _numbers() -> void:
	around.count = roundi(data.levels[_level] * _share("traffic"))
	strollers.count = roundi(data.walkers * _share("walkers"))


# data/life.json as streets/fleet.gd wants it: one model for each row that drives.
func the_models() -> Array:
	var plates := {}
	for name in ["private", "trade", "motorcycle", "showroom"]: plates[name] = Fleet.plates("res://data/plates/" + name)
	var out := []
	# How much of the private cars other makes are is one number, `others` in the data.
	var ours := 0.0
	var theirs := 0.0
	var private: Array = data.moving.filter(func(row): return row.get("as", "car") == "car" and not row.has("use"))
	for row in private:
		if row.model.begins_with("vinfast_"): ours += row.share
		else: theirs += row.share
	var scale: float = 0.0 if theirs <= 0.0 else ours * data.others.share / (1.0 - data.others.share) / theirs
	for row in private: if not row.model.begins_with("vinfast_"): row.share *= scale
	var weights := _bikes()
	for row in data.moving + [data.bus]:
		var sort: String = row.get("as", "car")
		var folders := [_folder(row.model)] if sort != "motorcycle" else weights.keys()
		# Another make that this copy of the game does not carry.
		if folders == [""] and not data.models.has(row.model): continue
		for folder: String in folders:
			var model := {"folder": folder, "as": sort, "share": row.get("share", 0.0) * weights.get(folder, 1.0)}
			for key in ["use", "roads"]:
				if row.has(key): model[key] = row[key]
			model.merge(data.driving[sort])
			if row.has("route"):
				var sign := Image.new()
				if sign.load_png_from_buffer(FileAccess.get_file_as_bytes("res://data/" + row.route)) == OK: model.shows = {"route": sign}
			if folder == "":
				var size: Array = data.models[row.model]
				model.merge({"folder": FOLDERS[0] + data.fallback[sort], "size": size.slice(0, 3), "axles": size[3]}, true)
			elif sort != "motorcycle": real.append(row.model)
			var own: Dictionary = Fleet.Car.sheet_of(model.folder)
			model.paints = [row.paint] if row.has("paint") else data.bike_paints if sort == "motorcycle" and not own.has("paints") else Fleet.paints_of(own) if folder != "" and own.has("paints") else data.car_paints
			var not_these: Array = data.others.two_wheelers.without.get(folder.get_file(), [])
			if not_these: model.paints = own.paints.keys().filter(func(name): return not not_these.has(name)).map(func(name): return own.paints[name])
			model.merge(plates["motorcycle" if sort == "motorcycle" else row.get("plate", "trade" if row.has("use") else "private")])
			if sort == "motorcycle": model.riders = data.riders.merged({"cast": maxi(1, crowd.people.size()), "helmets": data.helmets, "clips": crowd.people[0].clips.keys() if crowd.people else []})
			out.append(model)
	return out


# Where it lies, if tools/vehicles/far.py has made its light copy too. A street full of whole bodies would stop the game.
func _folder(id: String) -> String:
	var at: String = FOLDERS[0] + id
	if not FileAccess.file_exists(at + "/sheet.json") or Fleet.Car.Folder.wrong(at) != "": return ""
	# A taxi may bring only what it has more than the car it is.
	return at if FileAccess.file_exists(Fleet.Car.Folder.files(at, "far.glb.bin")[0]) else ""


# Whatever two-wheelers there are, by folder: how much of all of them each kind is. `others.two_wheelers` in the data says how many are not VinFast's.
func _bikes() -> Dictionary:
	var how: Dictionary = data.others.two_wheelers
	var ours := []
	var theirs := {}
	for name in DirAccess.get_directories_at(FOLDERS[1]):
		if not FileAccess.file_exists(FOLDERS[1] + name + "/far.glb.bin"): continue
		if name.begins_with("vinfast_"): ours.append(name)
		elif how.models.has(name): theirs[name] = float(how.models[name])
	var out := {}
	var total: float = theirs.values().reduce(func(a, b): return a + b, 0.0)
	var rest: float = how.share if theirs and ours else 1.0 if theirs else 0.0
	for name in ours: out[FOLDERS[1] + name] = (1.0 - rest) / ours.size()
	for name in theirs: out[FOLDERS[1] + name] = rest * theirs[name] / total
	real.append_array(out.keys())
	return out if out else {FOLDERS[1] + data.fallback.motorcycle: 1.0}


func in_the_way() -> Array:
	return strollers.on_the_road()


# For a picture, what near cars mirror is taken once more when the light has settled: driving.gd does the same for the player's.
func lit(sun_height: float) -> void:
	if not main.capturing: return
	_settled += 1
	if _settled != 3: return
	var mirror = main.parts.finish.finish.mirror if main.parts.has("finish") else null
	if not mirror: return
	for car in fleet.cars.values(): if is_instance_valid(car): mirror.offer(car.global_position + Vector3.UP * 1.75)
	if main.ride and main.ride.seated: mirror.offer(main.ride.car.global_position + Vector3.UP * 1.75)
	mirror.about(main.camera.position, sun_height, true)


func view(_row: Dictionary) -> void: _settled = 0


## The simulation without its picture.
func think(dt: float, eye: Vector3) -> void:
	if dt <= 0.0: return
	_numbers()
	around.step(dt, eye)
	buses.step(dt)
	if parked.follow(eye):
		_park(eye)
		main.traffic.stand(parked.news(), true)
	strollers.step(dt, eye, main.traffic)


func step(dt: float, eye: Vector3) -> void:
	if not _drawn: return
	visitors.step(dt, eye)
	fleet.eyes = main.ride.car.mirrors.eyes() if main.ride and main.ride.car.mirrors else []
	fleet.show_at(dt, main.camera, {"daylight": main.rig.day, "rain": main.rain})
	if crowd.people: crowd.show_people(eye, strollers.people + fleet.riders + _seated(dt, eye))


# Each always is the same person. By night most have gone home.
func _seated(dt: float, eye: Vector3) -> Array:
	if _asked.distance_to(eye) > 4.0:
		_asked = eye
		_guests.clear()
		var late: bool = main.hour > 22.5 or main.hour < 6.0
		for i in _company.size():
			var row: Array = _company[i]
			var at := Vector3(row[1], row[2], row[3])
			var dice := absi(hash(i * 7919))
			if at.distance_to(eye) > 70.0 or late and dice % 5: continue
			var who := dice / 1000 % crowd.people.size()
			if not crowd.people[who].clips.has(row[0]): continue
			_guests.append({"who": who, "at": Transform3D(Basis(Vector3.UP, row[4]), at), "clip": row[0], "phase": dice % 101 / 101.0, "helmet": false, "tint": strollers.tints[dice / 7 % strollers.tints.size()]})
	for one in _guests: one.phase = fmod(one.phase + dt / maxf(crowd.people[one.who].clips[one.clip].seconds, 0.1), 1.0)
	return _guests


# Parked cars are solid for whoever is on foot or drives into them.
func _park(eye: Vector3) -> void:
	var blocks: Dictionary = main.town.footing.blocks
	for key in blocks.keys():
		if key is String and key.begins_with("parked "): blocks.erase(key)
	fleet.standing.clear()
	# Buses that stand in their depot, by tools/furniture.py.
	for i in _depot.size():
		var at: Transform3D = _depot[i]
		if at.origin.distance_to(eye) > 320.0: continue
		var id := "parked bus %d" % i
		fleet.standing.append({"id": id, "model": _bus.model, "at": at, "awake": false})
		if at.origin.distance_to(eye) < 95.0: blocks[id] = {"at": at.origin + Vector3.UP * 1.5, "size": Vector3(_bus.width, 3.0, _bus.length), "rotation": at.basis.get_euler().y}
	# Scooters in rows before the houses, by tools/dress.py.
	for i in _stands.size():
		var at := Transform3D(Basis(Vector3.UP, _stands[i][3]), Vector3(_stands[i][0], _stands[i][1], _stands[i][2]))
		if at.origin.distance_to(eye) > STANDS: continue
		var id := "parked scooter %d" % i
		fleet.standing.append({"id": id, "model": _scooters[i * 7 % _scooters.size()].model, "at": at, "awake": false, "lean": 0.14, "empty": true})
		if at.origin.distance_to(eye) < 60.0: blocks[id] = {"at": at.origin + Vector3.UP * 0.6, "size": Vector3(0.7, 1.2, 1.85), "rotation": at.basis.get_euler().y}
	for i in _lot.size():
		var car: Dictionary = _lot[i]
		var off: float = car.at.origin.distance_to(eye)
		if off > 260.0: continue
		var id := "parked lot %d" % i
		var stands := {"id": id, "model": car.kind.model, "at": car.at, "awake": false}
		if car.has("paint"): stands.paint = car.paint
		fleet.standing.append(stands)
		if off < 95.0: blocks[id] = {"at": car.at.origin + Vector3.UP * 0.8, "size": Vector3(car.kind.width, 1.6, car.kind.length), "rotation": car.at.basis.get_euler().y}
	for car in parked.cars:
		var row := {"id": "parked " + car.id, "model": car.kind.model, "at": car.at, "awake": false}
		# On its side stand, and nobody on it.
		if car.kind.as == "motorcycle": row.merge({"lean": 0.14, "empty": true})
		fleet.standing.append(row)
		if car.at.origin.distance_to(eye) < 95.0:
			blocks[row.id] = {"at": car.at.origin + Vector3.UP * 0.8, "size": Vector3(car.kind.width, 1.6, car.kind.length), "rotation": car.at.basis.get_euler().y}


func _taken(at: Vector3) -> bool:
	if main.town.footing.taken(at, 0.35): return true
	return main.state() == "foot" and Vector2(at.x - main.walker.body.x, at.z - main.walker.body.z).length() < 0.6


func fill(eye: Vector3) -> void:
	_numbers()
	around.fill(eye)
	parked.follow(eye, true)
	_park(eye)
	main.traffic.stand(parked.news(), true)
	strollers.fill(eye)
	if not main.capturing: return
	fleet.prepare()
	# Time enough for them to spread out as they would, and for the wheels to turn.
	for i in 240:
		buses.step(1.0 / 20)
		if main.ride and main.ride.seated: main.traffic.step(1.0 / 20, main.on_the_road() + main.ride.driver.seen())
		else: main.traffic.step(1.0 / 20, main.on_the_road())
		strollers.step(1.0 / 20, eye, main.traffic)
	# A picture shows whole cars where a player sees them, not the copies that stand there until their turn comes.
	for i in 4: step(1.0 / 60, eye)
	fleet.complete(main.camera, {"daylight": main.rig.day, "rain": main.rain})


func act(id: String) -> bool:
	if id != "traffic": return false
	_level = (_level + 1) % data.levels.size()
	_numbers()
	main.hud.say("Traffic · %d vehicles near you" % around.count if around.count else "No traffic")
	return true

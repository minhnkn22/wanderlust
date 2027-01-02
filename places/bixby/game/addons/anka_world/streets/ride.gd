extends Node3D
## The player's car in a town and all that drives round it, as one thing: walk up to it, get in, drive or be driven, look about, get out. The game says
## which keys mean what, and owns the camera.
##
##   ride.setup(town, {"own": "res://assets/cars/model_y", "cars": 24})        # after add_child
##   ride.park(walker.body)
##   func _process(dt):
##       ride.step(dt, wish, handbrake, rain, walker.body)     # wish: right and forward, -1 to 1
##       if ride.seated: camera.global_transform = ride.eye(dt, yaw, pitch)
##       ride.show_at(dt, camera, {"daylight": rig.day, "rain": rain})
##       ride.car.light(rig)
##   if ride.near(walker.body): ride.enter(camera)
##   var at := ride.leave()                                    # INF while it moves
##   ride.next_view()                                          # behind the car, farther behind it, over the bonnet, in the seat
##   ride.stuck.connect(func(): curtain.across(ride.rescue))   # interface/curtain.gd

## The host transfers the rider to its fall controller. World position and delta-v in m/s.
signal fell(at: Vector3, kick: Vector3)
signal stuck
signal arrived
signal bumped(closing: float)
signal pulled_in(stop: Dictionary)
signal rejoined
signal pull_in_aborted(reason: String)
signal cruise_changed(speed_mps: float, holding: bool)

const Hulls := preload("hulls.gd")
const Scooter := preload("../vehicles/scooter.gd")
# ESTIMATE for an electric step-through. Sheets and caller overrides win.
const SCOOTER := {"mass": 115.0, "power": 3500.0, "top": 19.5, "pull": 3.1, "reverse": 1.0,
	"backwards": 1.0, "brake": 7.5, "authority": 7.5, "front_drive": 0.0}
const EXTERIOR := ["chase", "wide"]
const Car := preload("../vehicles/car.gd")
const Driver := preload("driver.gd")
const Fleet := preload("fleet.gd")
const Town := preload("town.gd")
const Traffic := preload("traffic.gd")
const Boom := preload("../camera/boom.gd")
const Sight := preload("../camera/sight.gd")
## The views, in the order of next_view(). Metres behind the car's tail, over its roof, and radians that it looks down. The seat has none.
const VIEWS := {"chase": [5.2, 1.3, 0.127], "wide": [7.6, 3.0, 0.245], "hood": [-2.96, 0.14, 0.117], "seat": []}
# Metres round somebody on foot within which cars are solid.
const NEAR := 9.0

var town: Town
var car := Car.new()
## One picture for the paint of all vehicles, as fleet.gd has it: finish.gd keeps one. Without it the player's car has its own.
var mirror: ReflectionProbe
var driver := Driver.new()
var traffic := Traffic.new()
var fleet := Fleet.new()
var _shared_fleet := false
var seated := false
## What the car runs into that can feel it: a bumps.gd with its `space`, or null. Call step() in the physics frame then.
var bumps: RefCounted
## A wrecks.gd that joined it, or null.
var wrecks: Node
## The folder of its own car, and the models of the traffic as fleet.gd has them.
var folder := ""
var models: Array = []
var bike := false
var lean := 0.0
var _tread: Scooter
var _external := false
var _with := {}
var _livery := {}
var _drive := {}
var _serial := 0
var _identity := "ride 0"
var _returned := {}
var _fall := Vector3.ZERO
## Where the eye is: one of VIEWS.
var view := "seat":
	set(to):
		if _external and to not in EXTERIOR: to = "chase"
		if to == view or not VIEWS.has(to): return
		view = to
		_cut = true
## Whether that is not the seat. True puts it behind the car.
var outside: bool:
	get: return view != "seat"
	set(to):
		if to != outside: view = "chase" if to else "seat"
## The driver's door opens and shuts by itself while somebody gets in or out. False where a figure does it: people/player.gd.
var swings_door := true
## From over the bonnet, without the cabin. `outside` goes first.
var bonnet := false:
	set(value): bonnet = value and not _external
## What the hand has set: -1 left, 1 right, 2 both, 0 none. It goes off after a turn. See indicate().
var signals := 0
## Whoever drives has chosen to go back. Only gear() and the screen heed it.
var backing := false
## How fast keys turn the wheel, in 1/s from the middle to the end. 0 is at once, for a stick.
var hands := 0.0
## Metres from the car at which one can get in.
var arm := 1.1
var _half := Vector2.ONE
var _side := -1.0
var _camera: Camera3D
var _from := Transform3D()
var _since := 1.0
var _boom := Boom.new()
var _sight
# How far the car has turned that the eye has not yet, and the slope that it sees along, both in radians.
var _trail := 0.0
var _slope := 0.0
var _heading := 0.0
var _cut := true
var _rests := true
var _bent := false
var _hand := 0.0
var _out := 1.0
var _door := 9.0
var _handle := ""


## `own` is the player's car folder. The rest may be left out: `with` for its car.gd, `drive` for its drive.gd, `models` as in fleet.gd (every
## car that lies beside its own), `plates` a folder by tools/vehicles/plates.py, `drivers` as in fleet.gd (everybody in assets/people), `kinds` of traffic besides, `cars` how many, `number` the seed. A game that has its own `traffic`, set up already, gives it,
## and its `fleet` to share the model index with wrecks. The caller still draws that fleet. Without wrecks it may give `models` [] instead.
## `parked` is what reaches into the lanes, as traffic.stand() takes it. False if nothing drives in this town.
func setup(on: Town, what: Dictionary) -> bool:
	town = on
	var net: Traffic.Network = what.traffic.net if what.has("traffic") else town.network()
	if net.lanes.is_empty(): return false
	if what.has("traffic"): traffic = what.traffic
	else: traffic.setup(net, what.get("number", 1))
	traffic.ground = town.footing
	# Traffic that a game has set up itself knows already what stands beside its lanes.
	if what.has("parked") or not what.has("traffic"): traffic.stand(what.get("parked", []))
	if not what.has("traffic"): traffic.unseen = func(at: Vector3) -> bool:
		return not _camera or at.distance_to(_camera.global_position) > 160.0 or (at.distance_to(_camera.global_position) > 25.0 and not _camera.is_position_in_frustum(at + Vector3.UP))
	folder = what.own
	_boom.whiskers = [5.0, 13.0, 26.0]
	_boom.foresight = 0.0
	_boom.draw_in = 9.0
	_boom.let_out = 2.2
	mirror = what.get("mirror")
	_shared_fleet = what.has("fleet")
	if _shared_fleet:
		fleet.free()
		fleet = what.fleet
		models = fleet._models
	else:
		fleet.mirror = mirror
		models = what.models if what.has("models") else Fleet.beside(what.own)
		if what.has("plates"):
			var plates := Fleet.plates(what.plates)
			models = models.map(func(row): return row.merged(plates))
	add_child(car)
	_with = {"probe": mirror == null, "kerb": -1 if net.side == "left" else 1}.merged(what.get("with", {}), true)
	var coat := {}
	for key in ["paint", "pigment", "plate", "plate_size", "front", "front_size", "shows"]:
		if _with.has(key): coat[key] = _with[key]
		_with.erase(key)
	if not _available(folder): return false
	_open(folder, coat, what.get("drive", {}))
	driver.stuck.connect(stuck.emit)
	driver.arrived.connect(arrived.emit)
	driver.bumped.connect(func(closing, _normal): bumped.emit(closing))
	driver.pulled_in.connect(pulled_in.emit)
	driver.rejoined.connect(rejoined.emit)
	driver.pull_in_aborted.connect(pull_in_aborted.emit)
	driver.cruise_changed.connect(cruise_changed.emit)
	if not _shared_fleet:
		fleet.drivers = what.get("drivers", Fleet.people("res://assets/people"))
		add_child(fleet)
		if what.get("cars", 0) > 0: traffic.fill(what.cars, Fleet.kinds(models) + what.get("kinds", []))
		# With no models too: a game may dress the fleet once its road has traffic.
		fleet.setup(traffic, models)
	driver.arrived.connect(func(): _rests = true)
	return true


func _available(path: String) -> bool:
	if not FileAccess.file_exists(path.path_join("sheet.json")) or Car.Folder.wrong(path): return false
	for file in Car.Folder.files(path, "body.glb.bin"):
		if not FileAccess.file_exists(file): return false
	if wrecks and not FileAccess.file_exists(Car.Folder.file(path, "far.glb.bin")): return false
	var sheet := Car.sheet_of(path)
	return sheet.has("size") and sheet.has("parts") and sheet.parts.values().filter(func(p): return p.role == "wheel").size() >= 2


func _open(path: String, coat: Dictionary, drive: Dictionary) -> void:
	folder = path
	var sheet := Car.sheet_of(path)
	bike = sheet.has("rider")
	_external = bike or not sheet.get("cabin", {}).has("eye") or not FileAccess.file_exists(Car.Folder.file(path, "cabin.glb.bin")) or not _with.get("inside", true)
	_livery = coat.duplicate()
	if _livery.has("pigment"): _livery.paint = {"pigment": _livery.pigment}
	if _livery.has("paint") and not _livery.paint is Dictionary: _livery.paint = {"pigment": _livery.paint}
	var options := _with.merged(_livery, true)
	options.inside = not _external
	car.open(path, options)
	car.visible = true
	if not _livery.get("paint"): _livery.paint = {"pigment": sheet.finishes.get("paint", {}).get("pigment", "#c9cacb")}
	_half = Vector2(sheet.size[1], sheet.size[0]) * 0.5
	_side = -float(_with.kerb) if _external else signf(sheet.cabin.eye[0])
	_handle = ""
	if not _external:
		for key in sheet.parts:
			var part: Dictionary = sheet.parts[key]
			if part.role == "door" and signf(part.pivot[0]) == _side:
				_handle = key
				break
	_tread = Scooter.new() if bike else null
	if _tread and not _tread.fit(sheet): _tread = null
	_drive = (SCOOTER if bike else {}).merged({"axle": car.axle}, true).merged(sheet.get("drive", {}), true).merged(drive, true)
	driver.setup(town.footing, traffic, _drive, {"length": sheet.size[0], "width": sheet.size[1], "axles": car.axle, "two_wheels": bike})
	lean = 0.0
	_fall = Vector3.ZERO
	_hand = 0.0
	signals = 0
	backing = false
	_rests = true
	_cut = true
	_since = 1.0
	_door = 9.0
	bonnet = false
	if _external: view = "chase"


func _centre(axles: Transform3D, sheet: Dictionary) -> Transform3D:
	var ends := Car.ends(sheet)
	return axles.translated_local(Vector3(0, 0, (ends.y - ends.x) * 0.5))


# Only the donor's own blocker may occupy the proposed footprint.
func _fits(v: Dictionary, at: Transform3D, sheet: Dictionary) -> bool:
	var half := Vector2(sheet.size[1], sheet.size[0]) * 0.5
	var centre := Traffic.flat(_centre(at, sheet))
	if folder and Traffic.Contact.overlap(centre, _centre(driver.pose, car.sheet), half, _half).depth > 0.0: return false
	if traffic.touched(centre, half, v): return false
	var blocks: Dictionary = town.footing.blocks
	var block = blocks.get(v.id)
	if block: blocks.erase(v.id)
	var clear := town.footing.body_clear(centre, half)
	if block: blocks[v.id] = block
	return clear


func _can_release() -> bool:
	if seated or (wrecks and wrecks.busy("own")): return false
	if not folder: return true
	var centre := _centre(driver.pose, car.sheet)
	return absf(driver.speed()) <= 0.6 and town.footing.body_clear(centre, _half) and traffic.touched(centre, _half).is_empty()


## Accept a live traffic row, a Fleet standing row, or {id, folder, axles, remove}.
## An adapter's remove() returns true after detaching its controller and reservation.
func take(v: Dictionary, opts := {}) -> bool:
	if not _can_release() or v.get("id") == null or is_same(v.id, "own") or v.has("gone") or v.get("away", false): return false
	if wrecks and wrecks.busy(v.id): return false
	var live := traffic.vehicles.any(func(row): return is_same(row, v))
	var index := fleet.standing.find_custom(func(row): return is_same(row, v))
	var remove: Callable = opts.get("remove", v.get("remove", Callable()))
	if not live and index < 0 and not remove.is_valid(): return false
	if not live and fleet.claimed.has(v.id): return false
	if not live and not v.get("axles", v.get("at")) is Transform3D: return false
	if v.get("returned", false) and not is_same(_returned.get(v.id), v): return false
	var speed := maxf(absf(v.get("v", 0.0)), v.get("loose", {}).get("velocity", Vector3.ZERO).length())
	if speed > opts.get("max_speed", 0.6) or v.get("loose", {}).has("flying"): return false
	var model: int = v.kind.get("model", -1) if live else v.get("model", -1)
	if model >= models.size() or (model < 0 and (live or not v.has("folder"))): return false
	var path: String = models[model].folder if model >= 0 else v.folder
	if not _available(path): return false
	var at: Transform3D = v.get("axles", Transform3D(Basis(), Vector3.INF))
	if live: at = Hulls.axles_of(path, traffic.pose(v))
	elif not v.has("axles") and v.has("at"): at = Hulls.axles_of(path, v.at)
	if not at.is_finite() or not at.basis.is_conformal() or not is_equal_approx(at.basis.determinant(), 1.0) or at.basis.y.y < 0.5: return false
	if not _fits(v, at, Car.sheet_of(path)): return false
	var coat: Dictionary = fleet.livery(v.id, model) if model >= 0 else {}
	coat.merge(v.get("livery", {}), true)
	for key in ["paint", "plate", "plate_size", "front", "front_size"]:
		if v.has(key): coat[key] = v[key]
	var drive: Dictionary = opts.get("drive", v.get("drive", models[model].get("drive", {}) if model >= 0 else {}))
	if remove.is_valid() and not remove.call(): return false
	var saved: Dictionary = wrecks.release_vehicle(v.id, self) if wrecks else {}
	if live:
		v.claimed = true
		traffic.remove(v)
	else:
		if not v.get("returned", false): fleet.claimed[v.id] = true
		_unpark(v)
	fleet._drop(v.id)
	if folder: _stand_own()
	_serial += 1
	_identity = v.id if v.get("returned", false) else "ride %d" % _serial
	_open(path, coat, drive)
	driver.place(at.origin, at.basis.get_euler().y)
	car.transform = driver.stand(0.0)
	if wrecks: wrecks.receive_vehicle("own", path, car.transform, saved)
	_solid(Vector3.INF)
	return true


func _unpark(row: Dictionary) -> void:
	fleet.standing.erase(row)
	town.footing.blocks.erase(row.id)
	_returned.erase(row.id)
	var kept := traffic.parked.filter(func(body): return not is_same(body.get("id"), row.id) and not is_same(body.pose, row.get("at")))
	if kept.size() != traffic.parked.size(): traffic.stand(kept)


func _park_row(row: Dictionary, saved: Dictionary) -> void:
	var model := fleet.standing_model(row.folder, traffic)
	models = fleet._models
	row.model = model
	var size: Array = fleet._sheets[row.folder].size
	var half := Vector2(size[1], size[0]) * 0.5
	_returned[row.id] = row
	fleet.standing.append(row)
	town.footing.blocks[row.id] = {"at": row.at.origin + Vector3.UP * size[2] * 0.5, "size": Vector3(size[1], size[2], size[0]), "rotation": row.at.basis.get_euler().y}
	traffic.stand([{"id": row.id, "pose": row.at, "half": half}], true)
	if wrecks: wrecks.receive_vehicle(row.id, row.folder, row.axles, saved)


func _stand_own() -> Dictionary:
	var axles := driver.stand(0.0)
	var centre := _centre(axles, car.sheet)
	var row := {"id": _identity, "returned": true, "folder": folder, "at": centre, "axles": axles,
		"livery": _livery, "paint": _livery.paint, "drive": _drive, "awake": false, "empty": true}
	var saved: Dictionary = wrecks.release_vehicle("own", self) if wrecks else {}
	if _livery.has("plate"): row.plate = _livery.plate
	_park_row(row, saved)
	return row


func give_up() -> Dictionary:
	if not folder or not _can_release(): return {}
	var row := _stand_own()
	driver.release()
	car.wear(null)
	car.visible = false
	folder = ""
	bike = false
	_solid(Vector3.INF)
	return row


## All vehicles owned by this Ride, for Hulls.sync alongside Hulls.driving.
func hull_rows() -> Array:
	var rows := []
	for row in _returned.values(): rows.append({"id": row.id, "folder": row.folder, "at": row.axles})
	if folder: rows.append({"id": "own", "folder": folder, "at": car.transform})
	return rows


# Nothing of it stays behind in the town.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	if is_instance_valid(town) and town.footing: town.footing.bodies = {}
	for node in ([car] if _shared_fleet else [car, fleet]):
		if is_instance_valid(node) and not node.get_parent(): node.free()


## Beside the lane nearest to somebody, not on top of them, out of the way of others if there is room, and facing as they do. False if there is no
## place within 150 m.
func park(near_: Vector3) -> bool:
	if not folder: return false
	var net := traffic.net
	var kerb := 1.0 if net.side == "right" else -1.0
	var places := []
	for id in net.lanes.size():
		if net.is_turn(id) or not traffic.fits(id, driver.kind): continue
		var s := _half.y + 3.0
		while s < net.length(id) - _half.y - 3.0:
			var p := net.point(id, s)
			if p.distance_to(near_) < 150.0: places.append([p.distance_to(near_), id, s])
			s += 4.0
	places.sort()
	# Clear of the lane, then half in it, then in it.
	for off in [1.0, 0.5, 0.0]:
		for place in places:
			if off > 0.0 and place[0] > 60.0: break
			var way := net.way(place[1], place[2])
			var right := way.cross(Vector3.UP).normalized() * kerb
			var out: float = off * (net.lanes[place[1]].width * 0.5 + _half.x)
			var there := Traffic.flat(Transform3D(Basis.looking_at(way), net.point(place[1], place[2]) + right * out))
			if off > 0.0 and _in_a_lane(there, off): continue
			if _gap(there, near_) < 0.5: continue
			if not town.footing.body_clear(there, _half + Vector2(0.15, 0.3)) or traffic.touched(there, _half + Vector2.ONE * 0.5): continue
			set_down(there)
			return true
	return false


# Whether it would stand in the way of a lane, or with `off` of one half as wide.
func _in_a_lane(at: Transform3D, off: float) -> bool:
	for z in [-1.0, 0.0, 1.0]:
		var p := at * Vector3(0, 0, z * _half.y)
		p.y = town.footing.base(p.x, p.z)
		var found := traffic.net.nearest(p, Vector3.ZERO, 12.0)
		if found and absf(found.off) < (traffic.net.lanes[found.lane].width * 0.5 + _half.x) * off - 0.15: return true
	return false


## Exactly there, as from a saved game.
func set_down(at: Transform3D) -> void:
	if wrecks: wrecks.ground_car("own")
	driver.place(at.origin, at.basis.get_euler().y)
	for v in traffic.touched(driver.pose, _half + Vector2.ONE * 0.3): traffic.send_off(v)
	car.transform = driver.stand(0.0)
	_cut = true
	_door = 9.0
	if _handle: car.doors[_handle] = 0.0
	_solid(Vector3.INF)


## Metres from the side of the car to somebody.
func away(from: Vector3) -> float: return _gap(driver.pose, from)


func _gap(at: Transform3D, from: Vector3) -> float:
	var p := Traffic.flat(at).affine_inverse() * Vector3(from.x, 0, from.z)
	return Vector2(maxf(absf(p.x) - _half.x, 0.0), maxf(absf(p.z) - _half.y, 0.0)).length()


func in_flight() -> bool: return is_instance_valid(wrecks) and wrecks.flying.has("own")


func near(from: Vector3) -> bool: return not folder.is_empty() and not in_flight() and not seated and away(from) < arm and absf(from.y - car.position.y) < 2.5


## The eye goes over from where the camera is.
func enter(camera: Camera3D = null) -> void:
	if not folder or in_flight(): return
	seated = true
	_rests = true
	driver.entered()
	_begin(camera)


## Out, to the place that it returns: at the driver's door, or wherever else one can stand. INF while the car moves, or if there is no such place.
func leave() -> Vector3:
	if in_flight() or absf(driver.speed()) > 0.6: return Vector3.INF
	var at := Vector3.INF
	# On a bridge there is ground below as well, so it matters how high the car stands.
	var stands := Transform3D(driver.pose.basis, Vector3(driver.pose.origin.x, car.position.y, driver.pose.origin.z))
	for p in [Vector2(_side, 0.1), Vector2(-_side, 0.1), Vector2(_side, 0.8), Vector2(-_side, 0.8), Vector2(0, 1.0), Vector2(0, -1.0)]:
		var side := Vector3(p.x * _half.x, 0, p.y * _half.y)
		var beside: Vector3 = stands * (side + Vector3(p.x, 0, p.y if p.x == 0.0 else 0.0) * 0.5)
		# Not through a wall either.
		if not _free(beside) or town.footing.hit(stands * side, beside, 0.05) >= 0: continue
		at = beside
		break
	if at == Vector3.INF: at = _somewhere()
	if at == Vector3.INF: return at
	at.y = town.footing.floor_height_at(at)
	driver.release()
	driver.drive.stop()
	seated = false
	signals = 0
	backing = false
	_begin(null)
	_out = 0.0
	_solid(at)
	return at


## The eye of whoever has just got out goes over to `to`, where it is on foot. `from` is where the camera was in the car.
func walk_out(dt: float, from: Transform3D, to: Transform3D) -> Transform3D:
	_out += dt
	return from.interpolate_with(to, smoothstep(0.0, 0.75, _out)) if _out < 0.75 else to


## An indicator, or with 2 both, on, and off with the same call again.
func indicate(side: int) -> void:
	signals = 0 if signals == side else side
	_bent = false


## What its indicators say, whoever drives: -1 left, 1 right, 2 both.
func blink() -> int:
	return signals if signals == 2 or not driver.driving_itself() else driver.blink()


## P, R or D.
func gear() -> String:
	if not seated: return "P"
	if driver.speed() < -0.1: return "R"
	if absf(driver.speed()) < 0.5 and backing: return "R"
	return "P" if _rests else "D"


func _free(at: Vector3) -> bool:
	# Beside the road on a bridge there is ground as well, far below. A hill may be steep, but no door opens onto a drop.
	var foot := town.footing.floor_height_at(at)
	if is_nan(foot) or absf(foot - at.y) > 1.5 + _gap(driver.pose, at): return false
	return _gap(driver.pose, at) > 0.25 and town.footing.room(at) and traffic.touched(Transform3D(Basis(), Vector3(at.x, 0, at.z)), Vector2.ONE * 0.3).is_empty()


# Shut in on all sides: the nearest free place from which one gets to a street.
func _somewhere() -> Vector3:
	var shut := {}
	var middle := Vector3(driver.pose.origin.x, car.position.y, driver.pose.origin.z)
	for ring in range(2, 60):
		for i in ring * 6:
			var p := middle + Vector3(ring * 0.5, 0, 0).rotated(Vector3.UP, i * TAU / (ring * 6))
			if _free(p) and not shut.has(Vector2i(roundi(p.x), roundi(p.z))) and town.footing.gets_out(p, 0.184, 0.2, shut): return p
	return Vector3.INF


func _begin(camera: Camera3D) -> void:
	_since = 1.0 if camera == null else 0.0
	if camera: _from = camera.global_transform
	_door = 0.0
	_cut = true


## Drives there by itself until a key is pressed. False if no way leads there.
func go(to: Vector3) -> bool:
	if not seated or in_flight() or not driver.go(to): return false
	_rests = false
	return true


## Pulls off onto a clear shoulder beside `target` (Vector3 or stop Dictionary).
func pull_in(target, opts := {}) -> Dictionary:
	if not seated: return {"ok": false, "reason": "not_seated"}
	if in_flight(): return {"ok": false, "reason": "in_flight"}
	return driver.pull_in(target, opts)


## Signals, waits for a safe gap, rejoins the lane, and drives on toward `to`.
func rejoin(to := Vector3.INF) -> bool:
	return seated and not in_flight() and driver.rejoin(to)


## Refuses or cancels an active pull-in while continuing assisted driving.
func cancel_pull_in(resume_to := Vector3.INF) -> bool:
	return seated and not in_flight() and driver.cancel_pull_in(resume_to)


## Nudges cruise speed by `steps` increments of `driver.cruise_step` (m/s).
func nudge_cruise(steps: int) -> float:
	if not seated or in_flight(): return driver.cruise
	return driver.nudge_cruise(steps)


## Sets cruise speed directly in m/s (0 turns cruise off).
func set_cruise(speed_mps: float, hold := true) -> float:
	if not seated or in_flight(): return driver.cruise
	return driver.set_cruise(speed_mps, hold)


## Turns cruise off without braking.
func clear_cruise() -> void:
	driver.clear_cruise()


## True when stopped clear of driving lanes (and within `radius` of `near_point` when finite).
func is_pulled_over(near_point := Vector3.INF, radius := INF) -> bool:
	return driver.is_pulled_over(near_point, radius)


## Drives to some place far off, for whoever only wants to look out of the window. False if no way leads anywhere.
func wander() -> bool:
	var net := traffic.net
	var places := []
	for i in 24:
		var id := randi() % net.lanes.size()
		if net.is_turn(id) or not traffic.fits(id, driver.kind): continue
		var p := net.point(id, net.length(id) * 0.5)
		places.append([-p.distance_to(car.position), p])
	places.sort()
	return places.any(func(place): return go(place[1]))


## Out of any trouble. Do it in the dark. Whoever has got out by then has no more trouble, and may stand where it would go. With `to` onto a
## lane that leads there, and off: for when go() found none, as in a yard.
func rescue(to := Vector3.INF) -> void:
	if not seated and not in_flight(): return
	if wrecks:
		wrecks.heal("own")
		driver.worn = {}
	driver.rescue(to)
	_rests = not driver.driving_itself()
	car.transform = driver.stand(0.0)
	_cut = true


## Once a frame, for the car, the others and whoever walks at `walker`. `people` are more of them, as in traffic.gd.
func step(dt: float, wish := Vector2.ZERO, hand := false, rain := 0.0, walker := Vector3.INF, people := []) -> void:
	var left := minf(dt, 0.1)
	if left <= 0.0: return
	if wrecks and wrecks.living: wrecks.thermal(self, left, wish.y if seated and not hand else 0.0)
	var all := people.duplicate()
	# Nobody brakes for whoever walks under a bridge.
	if not seated and walker != Vector3.INF and not town.footing.below(walker): all.append({"at": walker, "radius": 0.4})
	if not folder:
		traffic.step(left, all)
		_solid(walker)
		return
	var yaw := driver.pose.basis.get_euler().y
	# Hands that still ease back to the middle are no wish to take over.
	if hands > 0.0:
		_hand = move_toward(_hand, wish.x, left * hands * (2.0 if wish.x == 0.0 or wish.x * _hand < 0.0 else 1.0))
		if wish.x == 0.0 and (driver.driving_itself() or absf(_hand) < 0.02): _hand = 0.0
		wish.x = _hand
	if seated and (wish.y != 0.0 or absf(driver.speed()) > 0.5):
		_rests = false
		if driver.speed() > 0.5: backing = false
	var free := in_flight()
	var parts := ceili(left * 30.0 - 0.01)
	for i in parts:
		var part := left / parts
		if free:
			traffic.step(part, all + driver.seen())
			continue
		if seated: driver.step(part, clampf(wish.y, -1, 1), clampf(-wish.x, -1, 1), hand, rain)
		elif driver.hard and (driver.drive.skidding or absf(driver.speed()) > .01):
			# A blast can reach an empty car. The parking brake remains on.
			driver.step(part, 0., 0., true, rain)
			if absf(driver.speed()) <= .01 and absf(driver.drive.spin) < .025:
				driver.drive.stop(driver.pose.basis.get_euler().y)
		traffic.step(part, all + driver.seen())
	if not free: car.transform = driver.stand(left)
	var road := car.transform
	if bike:
		lean = Fleet.rolling_lean(lean, angle_difference(yaw, driver.pose.basis.get_euler().y), left, driver.speed())
		car.basis *= Basis(Vector3.BACK, lean)
		if _tread: car.transform *= _tread.settle(lean, driver.wheel_angle)
	if bumps: bumps.drive(self, left)
	if free:
		_solid(walker)
		return
	car.move(left, driver.speed(), driver.wheel_angle, rain)
	if _tread and car.under: car.under.transform = car.transform.affine_inverse() * road
	if not _fall.is_zero_approx():
		var kick := _fall
		_fall = Vector3.ZERO
		driver.release()
		seated = false
		signals = 0
		fell.emit(anchor().origin, kick)
	if absf(signals) == 1:
		# A finished turn puts the stalk back.
		var turned := -driver.wheel_angle * signals
		if turned > 0.12: _bent = true
		elif _bent and turned < 0.03: signals = 0
	_door += left
	# Open, and shut again, while somebody gets in or out.
	var open := smoothstep(0.0, 0.35, _door) * (1.0 - smoothstep(0.55, 0.95, _door))
	if _handle and swings_door: car.doors[_handle] = open
	_solid(walker)


# Delay the handoff until Driver has finished solving the contact.
func unseat(kick: Vector3) -> void:
	if seated and bike: _fall = kick


func anchor(pillion := false) -> Transform3D:
	if not bike: return Transform3D(Basis(), Vector3.INF)
	var row: Dictionary = car.sheet.get("pillion" if pillion else "rider", {})
	if not row.has("hip"): return Transform3D(Basis(), Vector3.INF)
	return (car.global_transform * car.springs.body()).translated_local(Car.Cabin.vector(row.hip))


# Cars are in the way of whoever walks, but not of each other's drivers, who look for themselves.
func _solid(walker: Vector3) -> void:
	var bodies := {}
	if not seated and walker != Vector3.INF:
		if folder and away(walker) < NEAR: bodies.own = {"at": Vector3(driver.pose.origin.x, car.position.y, driver.pose.origin.z), "size": Vector3(_half.x * 2.0, 1.6, _half.y * 2.0), "rotation": driver.pose.basis.get_euler().y}
		for v in traffic.vehicles:
			if v.away: continue
			var at := traffic.pose(v)
			if at.origin.distance_to(walker) < NEAR: bodies[v.id] = {"at": at.origin, "size": Vector3(v.kind.width, 1.6, v.kind.length), "rotation": at.basis.get_euler().y}
	town.footing.bodies = bodies


## Where whoever sits in it looks from.
func eye(dt: float, yaw := 0.0, pitch := 0.0) -> Transform3D:
	var to := _behind(dt, yaw, pitch) if outside else _over(yaw, pitch) if bonnet else car.global_transform * car.view(yaw, pitch)
	_since += dt
	return _from.interpolate_with(to, smoothstep(0.0, 0.75, _since)) if _since < 0.75 else to


# The foot of the windscreen, or where a sheet has its cabin.bonnet.
func _over(yaw: float, pitch: float) -> Transform3D:
	var at: Array = car.sheet.cabin.get("bonnet", [0, 1.22, -car.axle * 0.33])
	return car.global_transform * car.springs.body() * Transform3D(Basis.from_euler(Vector3(pitch - 0.05, yaw, 0)), Vector3(at[0], at[1], at[2]))


func _behind(dt: float, yaw: float, pitch: float) -> Transform3D:
	var spec: Array = VIEWS[view]
	var long: float = car.sheet.size[0] * 0.5
	var high: float = car.sheet.size[2] + spec[1]
	var heading := car.global_rotation.y
	var climbs := asin(clampf(-car.global_basis.z.normalized().y, -1.0, 1.0))
	if _cut:
		_trail = 0.0
		_slope = climbs
		_boom.reset()
		_sight = null
	else:
		# It swings round a little later than the car, and a crest does not throw it about.
		_trail = clampf(_trail + angle_difference(_heading, heading), -0.7, 0.7) * exp(-6.0 * dt)
		_slope = lerpf(_slope, climbs, 1.0 - exp(-3.0 * dt))
	_heading = heading
	if view == "hood":
		var at := car.global_transform * Vector3(0, high, long + spec[0])
		return Transform3D(Basis(Vector3.UP, heading + yaw) * Basis(Vector3.RIGHT, climbs * cos(yaw) + pitch - spec[2]), at)
	var turned := Basis(Vector3.UP, heading + yaw - _trail) * Basis(Vector3.RIGHT, _slope * cos(yaw))
	var orbit := clampf(pitch, -1.39, 0.36)
	var back: float = long + spec[0] + minf(0.8, absf(driver.speed()) * 0.019)
	var middle := car.global_position + Vector3.UP * 1.25
	var to := car.global_position + turned * Vector3(0, high - back * sin(orbit), back * cos(orbit))
	var most := middle.distance_to(to)
	_boom.shortest = minf(long + 0.4, most)
	_sight = Sight.about(town.footing, middle, 14.0, _sight, dt)
	var at := _boom.place(_sight, middle, (to - middle) / most, most, turned.x, 0.0, dt)
	at.y = maxf(at.y, town.footing.base(at.x, at.z) + 0.3) if not town.footing.below(at) else at.y
	return Transform3D(turned * Basis(Vector3.RIGHT, clampf(pitch - spec[2], -1.5, 1.2)), at)


## On to the next view. Says which it is.
func next_view() -> String:
	var all := EXTERIOR if _external else VIEWS.keys()
	view = all[(all.find(view) + 1) % all.size()]
	return view


## Degrees by which the eye opens at this speed. Not in the seat, where the car stands still round it.
func widens() -> float: return minf(6.0, absf(driver.speed()) * 0.14) if outside else 0.0


## Every drawn frame, after the camera has got its place. `now` as in car.gd.
func show_at(dt: float, camera: Camera3D, now := {}) -> void:
	_camera = camera
	if not _shared_fleet and fleet._models: fleet.show_at(dt, camera, now)
	if not folder: return
	if mirror: mirror.offer(car.position + Vector3.UP * (car.sheet.size[2] + 0.15))
	car.show_at(dt, camera, {"awake": seated or signals == 2, "occupied": seated and _since > 0.4, "inside": seated and not outside and not bonnet and _since > 0.4, "turn": blink(), "cut": _cut, "reversing": seated and gear() == "R"}.merged(now))
	_cut = false


## On into the next place of a long road, whose zero lies elsewhere: see onward/road.gd. Everybody drives on, and nobody in the car notices. `what`: `parked` as for setup(), `net` if another
## thread has read its lanes already, and `to` where the car is going there while it drives itself.
func carry_over(on: Town, by: Vector3, what := {}) -> void:
	town.footing.bodies = {}
	town = on
	traffic.ground = on.footing
	var net: Traffic.Network = what.net if what.get("net") else on.network()
	# What stands there narrows its lanes before anybody is put into one.
	net.narrow(what.get("parked", []))
	traffic.carry_over(net, by)
	traffic.parked = what.get("parked", []).duplicate()
	driver.carry_over(on.footing, by, what.get("to", Vector3.INF))
	fleet.carry_over(by)
	if wrecks: wrecks.carry_over(by)
	car.position += by
	_sight = null
	_from.origin += by


## For a saved game, and back.
func state() -> Dictionary:
	var parked := []
	for row in _returned.values():
		var saved: Dictionary = row.merged({"livery": _plates(row.livery, true), "damage": wrecks.snapshot(row.id) if wrecks else {}}, true)
		saved.erase("plate")
		parked.append(saved)
	return {"pose": Transform3D(driver.pose.basis, car.position), "seated": seated, "outside": outside, "view": view, "bonnet": bonnet,
		"folder": folder, "livery": _plates(_livery, true), "drive": _drive, "identity": _identity, "serial": _serial,
		"parked": parked, "claimed": fleet.claimed.keys()}


# Plate pictures are runtime objects. Keep their pixels in object-free Variant saves.
static func _plates(coat: Dictionary, saving: bool) -> Dictionary:
	var out := coat.duplicate()
	if out.has("shows"): out.shows = _plates(out.shows, saving)
	for key in out.keys():
		var picture = out.get(key)
		if saving:
			if picture is Texture2D: picture = picture.get_image()
			if picture is Image: out[key] = picture.save_png_to_buffer()
		elif picture is PackedByteArray:
			var img := Image.new()
			if img.load_png_from_buffer(picture) == OK: out[key] = img
			else: out.erase(key)
	return out


## `walker` is where whoever got out of it stands. `clear` says whether a car has room in a pose, given that and half its size, for a road where it may stand in another place than its driver:
## onward/road.gd has one.
func restore(from: Dictionary, walker := Vector3.INF, clear := Callable()) -> void:
	if not from.get("pose") is Transform3D: return
	if from.has("folder"):
		if from.folder and not _available(from.folder): return
		for row in from.parked:
			if not _available(row.folder): return
		for row in _returned.values():
			if wrecks: wrecks.release_vehicle(row.id, self)
			_unpark(row)
			fleet._drop(row.id)
		fleet.claimed.clear()
		for id in from.claimed: fleet.claimed[id] = true
		for row in fleet.standing.duplicate():
			if fleet.claimed.has(row.id): _unpark(row)
		for row in from.parked:
			var restored: Dictionary = row.duplicate()
			restored.livery = _plates(row.livery, false)
			if restored.livery.has("plate"): restored.plate = restored.livery.plate
			restored.erase("damage")
			_park_row(restored, row.damage)
		_identity = from.identity
		_serial = from.serial
		if wrecks: wrecks.release_vehicle("own", self)
		if not from.folder:
			car.wear(null)
			driver.release()
			folder = ""
			seated = false
			bike = false
			car.visible = false
			_solid(walker)
			return
		_open(from.folder, _plates(from.livery, false), from.drive)
	set_down(from.pose)
	seated = from.get("seated", false)
	view = str(from.get("view", "chase" if from.get("outside", false) else "seat"))
	bonnet = from.get("bonnet", false)
	# The town may have changed since.
	var room: bool = clear.call(driver.pose, _half) if clear.is_valid() and not seated else town.footing.body_clear(driver.pose, _half)
	if not room and (seated or not park(walker if walker.is_finite() else driver.pose.origin)):
		driver.rescue()
		car.transform = driver.stand(0.0)
	_solid(walker)

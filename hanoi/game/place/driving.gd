extends Node3D
# The player's car. All of it is Atum World's streets/ride.gd. Which car, where it can take itself and from where it is seen is data/driving.json.

const Dash := preload("res://addons/anka_world/streets/dash.gd")
const Fleet := preload("res://addons/anka_world/streets/fleet.gd")
const Ride := preload("res://addons/anka_world/streets/ride.gd")
const FOLDER := "res://assets/cars/"
const SEATS := ["seat", "behind", "bonnet"]
const LAMPS := ["Lights by themselves", "Lights on", "Lights off"]

var main
var data: Dictionary
var ride := Ride.new()
var dash := Dash.new()
var destination := 0
var lamps := 0
# The camera in the car, while somebody climbs out of it.
var _seen := Transform3D()
var _name := ""
var _asked := 0.0
var _settled := 0


func setup(place) -> void:
	main = place
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/driving.json"))
	add_child(ride)
	var folder: String = FOLDER + (data.car if FileAccess.file_exists(FOLDER + data.car + "/cabin.glb.bin") else data.stand_in)
	var own := Fleet.plates("res://data/plates/own")
	var with := {"plate": own.plates[0], "plate_size": own.plate_size, "front": own.fronts[0], "front_size": own.front_size}
	if data.paint: with.paint = data.paint
	if data.has("driver") and FileAccess.file_exists(data.driver.folder + "/person.glb.bin"):
		with.driver = data.driver.folder
		with.driver_wheel = main.vector(data.driver.wheel)
	ride.setup(main.town, {"own": folder, "with": with, "drive": data.drive, "traffic": main.traffic, "models": [], "mirror": main.parts.finish.finish.mirror if main.parts.has("finish") else null})
	ride.hands = data.hands
	ride.driver.queued = data.patience
	ride.stuck.connect(func(): main.hud.curtain.across(ride.rescue))
	ride.arrived.connect(func(): main.hud.say("Arrived · " + data.destinations[destination].name))
	dash.setup(ride)
	# Street lamps reach into the cabin.
	if main.parts.has("furniture"): main.parts.furniture.lamps.reach(ride.car.cabin.materials)
	main.ride = ride
	start()


## At the wheel, in the lane that the data name.
func start() -> void:
	put(Vector3(data.start.at[0], 0, data.start.at[1]), Vector3(data.start.heading[0], 0, data.start.heading[1]))
	ride.enter()
	shut()
	sit(data.start.view)


## Whoever begins in the seat, or comes back to it with a saved game, has been sitting there: no door swings shut behind them.
func shut() -> void: ride._door = 9.0


## The car in the lane there, facing along `way`.
func put(at: Vector3, way: Vector3) -> void:
	var near: Dictionary = main.traffic.net.nearest(at, way)
	ride.set_down(Transform3D(Basis.looking_at(main.traffic.net.way(near.lane, near.s)), main.traffic.net.point(near.lane, near.s)))
	if not main.town.footing.body_clear(ride.driver.pose, ride._half):
		ride.driver.rescue()
		ride.car.transform = ride.driver.stand(0.0)


func seat() -> String: return "behind" if ride.outside else "bonnet" if ride.bonnet else "seat"


func sit(where: String) -> void:
	ride.outside = where == "behind"
	ride.bonnet = where == "bonnet"
	ride._cut = true


## True if that key is the car's.
func act(id: String) -> bool:
	match id:
		"enter":
			if ride.near(main.walker.body):
				ride.enter(main.camera)
				face(0.0)
			else: main.hud.say("Too far from the car · R goes there")
		"leave":
			_seen = main.camera.global_transform
			var at := ride.leave()
			if at == Vector3.INF:
				main.hud.say("Stop first" if absf(ride.driver.speed()) > 0.6 else "No room to get out")
				return true
			main.walker.place(at)
			face(ride.car.rotation.y)
		"back_to_car":
			var beside: Vector3 = main.town.footing.standing(ride.driver.pose * Vector3(ride._side * (ride._half.x + 0.6), 0, 0))
			if beside.is_finite():
				main.walker.place(beside)
				face(ride.car.rotation.y)
		"view": sit(SEATS[(SEATS.find(seat()) + 1) % SEATS.size()])
		"where":
			destination = (destination + 1) % data.destinations.size()
			if ride.driver.driving_itself(): go(destination)
			else: main.hud.say("%s · G drives there" % data.destinations[destination].name)
		"self":
			if ride.driver.driving_itself():
				ride.driver.release()
				main.hud.say("You drive")
			else: go(destination)
		"rescue": main.hud.curtain.across(ride.rescue)
		"reverse":
			if absf(ride.driver.speed()) > 0.6: main.hud.say("Stop first")
			else:
				ride.driver.release()
				ride.backing = not ride.backing
				main.hud.say("Reverse · S goes back, W goes on" if ride.backing else "Drive")
		"left": ride.indicate(-1)
		"right": ride.indicate(1)
		"hazard": ride.indicate(2)
		"lamps":
			lamps = (lamps + 1) % LAMPS.size()
			main.hud.say(LAMPS[lamps])
		_: return false
	return true


func face(yaw: float) -> void:
	main.yaw = yaw
	main.pitch = 0.0


func point(id: int) -> Vector3: return Vector3(data.destinations[id].at[0], 0, data.destinations[id].at[1])


func go(id: int) -> void:
	destination = id
	var called: String = data.destinations[id].name
	if ride.go(point(id)):
		main.hud.say("On the way to %s · any driving key takes over" % called)
		return
	# Off the streets, as in a yard. Dark, and from the nearest lane that leads there.
	main.hud.curtain.across(func():
		ride.rescue(point(id))
		main.hud.say("On the way to %s, from the nearest street" % called if ride.driver.driving_itself() else "No street leads to " + called))


func left_to_go() -> float:
	var from := ride.driver.pose.origin
	return Vector2(point(destination).x - from.x, point(destination).z - from.z).length()


## Whether it has the camera now: in the car, and on the way out of it.
func look(dt: float) -> bool:
	if ride.seated:
		main.camera.fov = 60.0 + minf(8.0, absf(ride.driver.speed()) * 0.2) if ride.outside else 66.0
		if seat() == "seat": main.yaw = clampf(main.yaw, -2.6, 2.6)
		main.camera.global_transform = ride.eye(dt, main.yaw, main.pitch)
		_seen = main.camera.global_transform
		return true
	if ride._out >= 0.75: return false
	main.camera.global_transform = ride.walk_out(dt, _seen, Transform3D(Basis.from_euler(Vector3(main.pitch, main.yaw, 0)), main.walker.eye(main.yaw)))
	return true


func step(dt: float, _eye: Vector3) -> void:
	dash.show_now({"hour": main.hour, "dark": main.rig.day < 0.5, "to": point(destination), "name": data.destinations[destination].name})
	ride.show_at(dt, main.camera, {"daylight": main.rig.day, "rain": main.rain, "page": dash.page(), "lamps": lamps})
	# Between street lamps as bright as ours a low beam is lost to the eye. Only the player's own is strengthened.
	if ride.car.lights and ride.car.lights.beam and ride.car.lights.beam.visible:
		ride.car.lights.beam.light_energy *= data.beams.strength
		ride.car.lights.beam.spot_attenuation = data.beams.fall
	ride.car.light(main.rig)


## The name of the street, looked up twice a second.
func street(dt: float) -> String:
	_asked -= dt
	if _asked <= 0.0:
		_asked = 0.5
		var on: Dictionary = main.traffic.net.nearest(ride.driver.pose.origin if ride.seated else main.walker.body, Vector3.ZERO, 14.0)
		if on and main.traffic.net.lanes[on.lane].name: _name = main.traffic.net.lanes[on.lane].name
		elif on.is_empty(): _name = ""
	return _name


## For a saved game, and back.
func trip() -> Dictionary:
	return {"to": data.destinations[destination].id, "itself": ride.driver.driving_itself(), "lamps": lamps}


func resume(from: Dictionary) -> void:
	for i in data.destinations.size():
		if data.destinations[i].id == from.get("to"): destination = i
	lamps = clampi(from.get("lamps", 0), 0, LAMPS.size() - 1)
	shut()
	if from.get("itself", false) and ride.seated: go(destination)


func lit(sun_height: float) -> void:
	if not main.capturing or not ride.car.probe: return
	# A picture is drawn from a standstill: take the street once the new light has arrived in it.
	_settled += 1
	if _settled == 3: ride.car.probe.sync(sun_height, true)


## A picture with the car in it: "car": [x, z] and "way": [x, z] put it into the lane there, "seat" looks from it, "turn" of the front wheels.
func view(row: Dictionary) -> void:
	_settled = 0
	ride.seated = row.has("car")
	ride.car.visible = ride.seated
	if not ride.seated: return
	put(Vector3(row.car[0], 0, row.car[1]), Vector3(row.way[0], 0, row.way[1]))
	ride._rests = false
	ride.backing = row.get("back", false)
	ride.car.move(0.0, 0.0, row.get("turn", 0.0))
	if row.has("seat"):
		sit(row.seat)
		main.yaw = row.get("look_yaw", 0.0)
		main.pitch = row.get("look_pitch", 0.0)
		ride._since = 1.0
		look(0.0)
	step(1.0, main.camera.position)

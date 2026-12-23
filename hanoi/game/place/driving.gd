extends Node3D
# The player's car: at the wheel, beside it, and on its way by itself. How it moves is streets/driver.gd, what it is
# vehicles/motorcar.gd, and which car it is one id in data/driving.json.

const Driver := preload("res://addons/anka_world/streets/driver.gd")
const Motorcar := preload("res://addons/anka_world/vehicles/motorcar.gd")
const Instrument := preload("res://addons/anka_world/vehicles/instrument.gd")
const Mirrors := preload("res://addons/anka_world/vehicles/mirrors.gd")
const Plates := preload("res://addons/anka_world/vehicles/plates.gd")
const Boom := preload("res://addons/anka_world/camera/boom.gd")
const Footing := preload("res://addons/anka_world/streets/footing.gd")
const Hud := preload("hud.gd")
const FOLDER := "res://assets/cars"
const SEATS := ["driver", "chase", "hood"]
const LAMPS := ["Lights by themselves", "Lights on", "Lights off"]
const BLINK := 0.75
const SAVE := "user://hanoi-1.json"

var main
var data: Dictionary
var driver := Driver.new()
var car := Motorcar.new()
var boom := Boom.new()
var hud := Hud.new()
var screen := Instrument.new()
var mirrors := Mirrors.new()
var plates := Plates.new()
var at_wheel := true
var seat := "chase"
var seats: Array = SEATS
var gear := "P"
var signal_side := 0
var hazard := false
var lamp_mode := 0
var honking := false
var destination := 0
# Seconds of getting in (above 0) or out (below 0) that are left.
var boarding := 0.0
var hidden := false
## Keys of a test. Empty for a real player.
var hands := {}
var _hands := 0.0
var _clock := 0.0
var _armed := false
var _trail := 0.0
var _rescue := 0.0
var _slow := false
var _was := 0.0
var _from := Transform3D()
var _night := 0.0
var _bump := 0.0
var _load := 0.0
var _settled := 0
var _then := -1
var _asked := 0.0
var _name := ""


func setup(place) -> void:
	main = place
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/driving.json"))
	add_child(car)
	if not car.open(FOLDER.path_join(data.car)) and not car.open(FOLDER.path_join(data.stand_in)): push_error("No car called %s or %s" % [data.car, data.stand_in])
	# Without a cabin there is nothing to sit in.
	seats = SEATS.filter(func(s): return s != "driver" or car.cabin != null)
	if data.paint: car.paint(data.paint)
	car.mirror_street()
	add_child(screen)
	if not screen.setup(car, main.traffic.net): screen = null
	car.shell.add_child(plates)
	plates.setup()
	plates.show_plates(_own_plates())
	car.add_child(mirrors)
	mirrors.setup(car)
	var sheet: Dictionary = data.drive.duplicate()
	for word in ["about", "from"]: sheet.erase(word)
	driver.setup(main.town.footing, main.traffic, sheet, data.size)
	driver.queued = data.patience
	driver.stuck.connect(func(): if _rescue == 0.0: _rescue = 0.001)
	driver.bumped.connect(func(closing, _side): _bump = maxf(_bump, closing))
	driver.arrived.connect(func():
		hud.notify("Arrived · " + data.destinations[destination].name)
		gear = "P")
	add_child(hud)
	main.say.connect(hud.notify)
	hud.visible = not main.capturing
	start()
	if not main.capturing: load_trip()


func _own_plates() -> Array:
	var rows := []
	for row in car.sheet.get("plates", []):
		var front: bool = row.get("front", row.center[2] < 0.0)
		var at := Transform3D(Basis(Vector3.UP, PI if front else 0.0) * Basis(Vector3.RIGHT, row.get("tilt", 0.0)), Vector3(row.center[0], row.center[1], row.center[2]))
		at.origin += at.basis.z * 0.012
		rows.append({"at": at, "size": Vector2(0.52, 0.11) if front else Vector2(0.33, 0.165), "says": data.plate, "ground": Color("#eeeeea"), "rows": 1 if front else 2})
	return rows


func start() -> void:
	var near: Dictionary = main.traffic.net.nearest(Vector3(data.start.at[0], 0, data.start.at[1]), Vector3(data.start.heading[0], 0, data.start.heading[1]))
	put(main.traffic.net.point(near.lane, near.s), main.traffic.net.way(near.lane, near.s))
	take_wheel(true)


## The car there, facing along `way`.
func put(at: Vector3, way: Vector3) -> void:
	driver.place(at, atan2(-way.x, -way.z))
	if not main.town.footing.body_clear(driver.pose, driver._half): driver.rescue()
	car.transform = driver.stand(0.0)
	car.chassis.reset()
	_trail = 0.0


func take_wheel(yes: bool) -> void:
	at_wheel = yes
	main.ride = self if yes else null
	main.town.footing.blocks.erase("the car")
	main.pitch = 0.0
	boom.reset()
	if yes: main.yaw = 0.0
	else:
		driver.release()
		driver.drive.stop()
		gear = "P"
		signal_side = 0
		main.town.footing.blocks["the car"] = {"at": driver.pose.origin + Vector3.UP * 0.8, "size": Vector3(data.size.width, 1.6, data.size.length), "rotation": driver.pose.basis.get_euler().y}


## For the traffic: whoever sits in it is no body in the road.
func in_the_way() -> Array:
	return driver.seen()


func go(id: int) -> void:
	destination = id
	var to: Dictionary = data.destinations[id]
	if driver.go(Vector3(to.at[0], 0, to.at[1])):
		gear = "D"
		hud.notify("On the way to %s · any driving key takes over" % to.name)
	else:
		# Off the streets, as in a yard. Dark, and from the nearest lane that leads there.
		_then = id
		if _rescue == 0.0 or _rescue >= 0.45: _rescue = 0.001


func _unhandled_key_input(event: InputEvent) -> void:
	if not main or main.capturing or not event.pressed or event.echo: return
	press(event.physical_keycode, event.shift_pressed)


func press(key: int, shift := false) -> void:
	if key == KEY_SLASH and shift or key == KEY_F1 or (hud.all_keys and key == KEY_ESCAPE): hud.all_keys = not hud.all_keys
	elif key == KEY_TAB:
		hidden = not hidden
		hud.visible = not hidden
	elif key == KEY_F5:
		save_trip()
		hud.notify("Saved")
	elif key == KEY_F9: hud.notify("Loaded" if load_trip() else "Nothing saved")
	elif key == KEY_F: board()
	elif key == KEY_C:
		if at_wheel:
			seat = seats[(seats.find(seat) + 1) % seats.size()]
			boom.reset()
	elif key == KEY_T or key == KEY_G:
		if not at_wheel or boarding != 0.0: return
		if key == KEY_G and driver.driving_itself():
			driver.release()
			hud.notify("You drive")
		elif key == KEY_G: go(destination)
		else:
			destination = (destination + 1) % data.destinations.size()
			if driver.driving_itself(): go(destination)
			else: hud.notify("%s · G drives there" % data.destinations[destination].name)
	elif key == KEY_R:
		if at_wheel: _rescue = maxf(_rescue, 0.001)
		else:
			var spot := beside()
			if spot.is_finite():
				main.walker.place(spot)
				main.yaw = driver.pose.basis.get_euler().y
	elif not at_wheel: return
	elif key == KEY_X:
		if absf(driver.speed()) > 0.6: hud.notify("Stop first")
		else:
			driver.release()
			gear = "D" if gear == "R" else "R"
			hud.notify("Reverse · S goes back, W goes on" if gear == "R" else "Drive")
	elif key in [KEY_Q, KEY_E]:
		var side := -1 if key == KEY_Q else 1
		signal_side = 0 if signal_side == side else side
		hazard = false
		_armed = false
	elif key == KEY_Z:
		hazard = not hazard
		signal_side = 0
	elif key == KEY_B:
		lamp_mode = (lamp_mode + 1) % LAMPS.size()
		hud.notify(LAMPS[lamp_mode])


## Where there is room to stand beside it: the driver's side first.
func beside() -> Vector3:
	var out: float = data.size.width * 0.5 + 0.55
	for spot in [Vector3(-out, 0, -0.1), Vector3(out, 0, -0.1), Vector3(-out, 0, 1.4), Vector3(out, 0, 1.4), Vector3(0, 0, data.size.length * 0.5 + 0.6), Vector3(0, 0, -data.size.length * 0.5 - 0.6)]:
		var p: Vector3 = driver.pose * spot
		var y: float = main.town.footing.floor_height_at(p)
		if is_nan(y): continue
		p.y = y
		if main.town.footing.hit(p, p, main.walker.radius) < 0: return p
	return Vector3.INF


func near_car() -> bool:
	return not at_wheel and main.walker.body.distance_to(driver.pose.origin) < 3.6


func board() -> void:
	if boarding != 0.0: return
	if at_wheel:
		if absf(driver.speed()) > 0.8:
			hud.notify("Stop first")
			return
		var spot := beside()
		if not spot.is_finite():
			hud.notify("No room to open a door")
			return
		_from = main.camera.global_transform
		take_wheel(false)
		main.walker.place(spot)
		main.yaw = driver.pose.basis.get_euler().y
		boarding = -1.3
	elif near_car():
		_from = main.camera.global_transform
		boarding = 1.3
		# Until the door is shut the camera is on its way.
		main.ride = self
	else: hud.notify("Too far from the car · R goes there")


func held(key: int) -> bool:
	return hands.get(key, false) if hands else Input.is_physical_key_pressed(key) and not main.capturing


func step(dt: float, _eye: Vector3) -> void:
	dt = minf(dt, 0.1)
	var pedal := 0.0
	var wish := 0.0
	var brake := false
	if at_wheel and boarding == 0.0 and _rescue == 0.0:
		pedal = float(held(KEY_W) or held(KEY_UP)) - float(held(KEY_S) or held(KEY_DOWN))
		wish = float(held(KEY_A) or held(KEY_LEFT)) - float(held(KEY_D) or held(KEY_RIGHT))
		brake = held(KEY_SPACE)
	honking = at_wheel and held(KEY_H)
	# Keys are off or on. Hands take a moment.
	_hands = move_toward(_hands, wish, dt * (5.0 if wish == 0.0 or wish * _hands < 0.0 else 2.6))
	var before := driver.speed()
	# Hands that still ease back to the middle are no wish to take over.
	if wish == 0.0 and (driver.driving_itself() or absf(_hands) < 0.02): _hands = 0.0
	driver.step(dt, pedal, _hands, brake)
	var speed := driver.speed()
	var gained := (absf(speed) - absf(before)) / dt if dt > 0.0 else 0.0
	_slow = (gained < -1.0) if absf(speed) > 0.3 else at_wheel and gear != "P"
	if not at_wheel: gear = "P"
	elif pedal != 0.0 and speed * pedal >= 0.0 and absf(speed) > 0.05: gear = "D" if speed > 0.0 else "R"
	elif driver.driving_itself(): gear = "R" if speed < -0.05 else "D"
	car.transform = driver.stand(dt)
	car.roll(dt, speed, driver.wheel_angle, driver.pose.basis.get_euler().y, not at_wheel)
	_signals(dt)
	_board(dt)
	_save_soon(dt)
	if _rescue > 0.0: _lift_out(dt)
	if at_wheel or boarding != 0.0: _look(dt)
	_glass(dt)
	_load = lerpf(_load, gained, 1.0 - exp(-6.0 * dt))
	main.heard.car = {"at": car.global_position, "within": at_wheel and seat == "driver", "speed": speed, "load": _load, "horn": honking, "bump": _bump, "door": car.doors.values().max() if car.doors else 0.0,
		"tick": (hazard or signal_side != 0) and _clock < BLINK * 0.55}
	_bump = 0.0
	hud.show_state({"driving": at_wheel, "speed": speed, "gear": gear, "signal": 2 if hazard else signal_side, "itself": driver.driving_itself(), "hour": main.hour,
		"street": _street(dt), "to": data.destinations[destination].name if at_wheel else "", "metres": left_to_go(), "near_car": near_car()}, dt)


# Screen, mirrors and the light in the cabin.
func _glass(dt: float, all := false) -> void:
	var within := at_wheel and seat == "driver" and boarding == 0.0
	if screen:
		screen.night = _night > 0.5
		var to: Dictionary = data.destinations[destination]
		if within: screen.show_state(dt, {"speed": driver.speed(), "gear": gear, "turn": 0 if _clock > BLINK * 0.55 else 2 if hazard else signal_side, "at": car.global_transform, "to": Vector3(to.at[0], 0, to.at[1]), "name": to.name,
			"hour": main.hour, "itself": driver.driving_itself()})
	mirrors.follow(main.camera, within, _night, all)
	car.daylight(main.rig, within, screen.lightness() if screen else 0.3)


# The name of the street, looked up twice a second.
func _street(dt: float) -> String:
	_asked -= dt
	if _asked <= 0.0:
		_asked = 0.5
		var on: Dictionary = main.traffic.net.nearest(driver.pose.origin if at_wheel else main.walker.body, Vector3.ZERO, 14.0)
		if on and main.traffic.net.lanes[on.lane].name: _name = main.traffic.net.lanes[on.lane].name
		elif on.is_empty(): _name = ""
	return _name


func left_to_go() -> float:
	var to: Array = data.destinations[destination].at
	return Vector2(to[0] - driver.pose.origin.x, to[1] - driver.pose.origin.z).length()


func _signals(dt: float) -> void:
	_clock = fmod(_clock + dt, BLINK)
	var side := signal_side
	if driver.driving_itself(): side = driver.me.blink
	elif signal_side:
		# A finished turn puts the stalk back.
		var turned := -driver.wheel_angle * signal_side
		if turned > 0.12: _armed = true
		elif _armed and turned < 0.03:
			signal_side = 0
			_armed = false
	if hazard: side = 2
	var night := _night if lamp_mode == 0 else 1.0 if lamp_mode == 1 else 0.0
	car.lamps({"on": at_wheel or hazard, "night": night, "slow": _slow, "turn": side if _clock < BLINK * 0.55 else 0, "back": gear == "R"})


func lit(sun_height: float) -> void:
	if main.capturing and car.probe:
		# A picture is drawn from a standstill: take the street once the new light has arrived in it.
		_settled += 1
		if _settled == 3: car.probe.sync(sun_height, true)
	_night = 1.0 - smoothstep(0.02, 0.14, sun_height)


func _board(dt: float) -> void:
	if boarding == 0.0: return
	var side := "door-fl" if car.eye.x < 0.0 else "door-fr"
	var was := boarding
	boarding = move_toward(boarding, 0.0, dt)
	var t := 1.0 - absf(boarding) / 1.3
	car.doors[side] = sin(PI * clampf(t * 1.05, 0.0, 1.0))
	if was > 0.0 and boarding == 0.0: take_wheel(true)
	if boarding == 0.0: car.doors[side] = 0.0


# Dark, onto a free place in a lane, and light again.
func _lift_out(dt: float) -> void:
	var was := _rescue
	_rescue += dt
	if was < 0.45 and _rescue >= 0.45:
		var to: Array = data.destinations[_then].at if _then >= 0 else []
		driver.rescue(Vector3(to[0], 0, to[1]) if to else Vector3.INF)
		if _then >= 0: hud.notify("On the way to %s, from the nearest street" % data.destinations[_then].name if driver.driving_itself() else "No street leads to " + data.destinations[_then].name)
		_then = -1
		car.transform = driver.stand(0.0)
		car.chassis.reset()
		boom.reset()
	hud.veil.color.a = smoothstep(0.0, 0.4, _rescue) * (1.0 - smoothstep(0.6, 1.1, _rescue))
	if _rescue > 1.1:
		_rescue = 0.0
		hud.veil.color.a = 0.0


func _look(dt: float) -> void:
	var camera: Camera3D = main.camera
	if boarding != 0.0:
		var t := smoothstep(0.0, 1.0, 1.0 - absf(boarding) / 1.3)
		var to := car.seat() if boarding > 0.0 else Transform3D(Basis.from_euler(Vector3(main.pitch, main.yaw, 0)), main.walker.eye(main.yaw))
		camera.global_transform = _from.interpolate_with(to, t)
		return
	camera.fov = 66.0
	var yaw := driver.pose.basis.get_euler().y
	_trail = lerp_angle(_trail, 0.0, 1.0 - exp(-4.5 * dt)) + clampf(angle_difference(_was, yaw), -0.2, 0.2) * 0.85
	_was = yaw
	match seat:
		"driver": camera.global_transform = car.seat(Vector2(main.yaw, main.pitch - 0.12))
		"hood": camera.global_transform = car.global_transform * car.shell.transform * Transform3D(Basis.from_euler(Vector3(main.pitch - 0.05, main.yaw, 0)), Vector3(0, 1.22, -0.95))
		"chase":
			camera.fov = 60.0 + minf(8.0, absf(driver.speed()) * 0.2)
			var turn: float = yaw + main.yaw - _trail
			var tilt := clampf(main.pitch - 0.2, -1.3, 0.12)
			var ray := Vector3.BACK.rotated(Vector3.RIGHT, tilt).rotated(Vector3.UP, turn)
			var focus := car.global_position + Vector3.UP * 1.25
			var eye := boom.place(_open, focus, ray, 6.4 + minf(1.0, absf(driver.speed()) * 0.03), Vector3.RIGHT.rotated(Vector3.UP, turn), 0.0, dt)
			eye.y = maxf(eye.y, car.global_position.y + 0.35)
			camera.global_position = eye
			camera.rotation = Vector3(tilt, turn, 0)


## A picture with the car in it: "car": [x, z] and "way": [x, z] put it into the lane there, "seat" looks from it, "turn" of the front wheels.
func view(row: Dictionary) -> void:
	hud.visible = false
	_settled = 0
	at_wheel = row.has("car")
	car.visible = at_wheel
	if not at_wheel: return
	var way := Vector3(row.way[0], 0, row.way[1])
	var near: Dictionary = main.traffic.net.nearest(Vector3(row.car[0], 0, row.car[1]), way)
	put(main.traffic.net.point(near.lane, near.s), main.traffic.net.way(near.lane, near.s))
	gear = "D"
	car.roll(0.0, 0.0, row.get("turn", 0.0), driver.pose.basis.get_euler().y)
	lit(main.rig.sun_direction.y)
	if row.has("seat"):
		seat = row.seat
		main.yaw = row.get("look_yaw", 0.0)
		main.pitch = row.get("look_pitch", 0.0)
		boom.reset()
		_was = driver.pose.basis.get_euler().y
		_look(0.0)
	_signals(0.0)
	_glass(1.0, true)


func _exit_tree() -> void:
	Motorcar.forget()


func _open(p: Vector3) -> bool:
	return main.town.footing.kind(p.x, p.z) != Footing.HOUSE


var _since := 0.0

func _save_soon(dt: float) -> void:
	_since += dt
	if _since > 20.0 and not hands and not main.capturing and boarding == 0.0:
		_since = 0.0
		save_trip()


func save_trip(to := SAVE) -> void:
	var at := driver.pose.origin
	var on: Vector3 = main.walker.body
	var file := FileAccess.open(to, FileAccess.WRITE)
	if file: file.store_string(JSON.stringify({"version": 1, "car": [at.x, at.z, driver.pose.basis.get_euler().y], "at_wheel": at_wheel, "feet": [on.x, on.y, on.z], "yaw": main.yaw,
		"hour": main.hour, "seat": seat, "to": data.destinations[destination].id, "itself": driver.driving_itself(), "lamps": lamp_mode}))


## False if there is none, or if it is not whole. Then nothing has changed.
func load_trip(from := SAVE) -> bool:
	if not FileAccess.file_exists(from): return false
	var read := JSON.new()
	if read.parse(FileAccess.get_file_as_string(from)) != OK: return false
	var trip = read.data
	if not trip is Dictionary or trip.get("version") != 1.0 or not trip.has_all(["car", "at_wheel", "feet", "yaw", "hour", "seat", "to", "itself"]): return false
	if not trip.car is Array or not trip.feet is Array or trip.car.size() != 3 or trip.feet.size() != 3: return false
	var way := Vector3(-sin(trip.car[2]), 0, -cos(trip.car[2]))
	put(Vector3(trip.car[0], 0, trip.car[1]), way)
	take_wheel(trip.at_wheel)
	if not at_wheel:
		main.walker.place(Vector3(trip.feet[0], trip.feet[1], trip.feet[2]))
		# Something may stand there by now.
		if is_nan(main.town.footing.floor_height_at(main.walker.body)):
			var spot := beside()
			main.walker.place(spot if spot.is_finite() else main.town.footing.standing(main.walker.body))
		main.yaw = trip.yaw
	seat = trip.seat if trip.seat in seats else "chase"
	lamp_mode = clampi(int(trip.get("lamps", 0)), 0, 2)
	main.hour = trip.hour
	main.light()
	for i in data.destinations.size():
		if data.destinations[i].id == trip.to: destination = i
	if trip.itself and at_wheel: go(destination)
	return true

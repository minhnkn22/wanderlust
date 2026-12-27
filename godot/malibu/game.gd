extends Node3D
const Boarding = preload("boarding.gd")
const Road = preload("road.gd")
const Motor = preload("motor.gd")
const Flow = preload("flow.gd")
const Hud = preload("hud.gd")
const Wipers = preload("res://addons/anka_world/vehicles/wipers.gd")
const Stride = preload("res://addons/anka_world/walking/stride.gd")
const Chassis = preload("res://addons/anka_world/vehicles/chassis.gd")
const Contact = preload("res://addons/anka_world/vehicles/contact.gd")
const Keep = preload("res://addons/anka_world/interface/keep.gd")
const Recovery = preload("recovery.gd")
const Older = preload("older.gd")
const Keys = preload("res://addons/anka_world/interface/keys.gd")
# A long frame advances this much at most. The rest of a stall is dropped
# so traffic, needs and the car never jump ahead of what was drawn.
const MAX_FRAME := 0.1
const STEP_EYE_SPEED := 1.0 # vertical metres per second while climbing a step

var boarding: Boarding
var withdrawal_look := Vector2.ZERO
var withdrawal_start := 0.0
var board_clip: Dictionary
var pedestrian: bool:
	get:
		return not driving or boarding != null
var contact: Vector3:
	get:
		if not boarding:
			return feet
		if boarding.approaching:
			return boarding.point
		return boarding.path[-1] if boarding.enter else feet

var character := "pf"
var car := Node3D.new()
var camera := Camera3D.new()
var traffic: Array[Node3D] = []
var feet := Vector3.ZERO
var facing := 0.0
# Persist the requested endpoints. Glass travel, arm and camera share the
# simulation clock and can reverse without resetting the driver's pose.
enum Rest { WHEEL, SILL, LEAN }
var window_down := false
var aperture := 0.0
var rest := Rest.WHEEL
var reach := 0.0
var lean: float:
	get:
		return smoothstep(1.0, 2.0, reach)
var driving := true
var walking := false
var seated := false
var sips := 0
var hour := 8.0
var rain := 0.0
var wiper_mode := 0
var wipers := Wipers.new()
var driver_view: bool:
	get:
		return driving and view == 1
var first_person: bool:
	get:
		return not driving and (view == 1 or (road != null and road.home.close_camera(feet)))
var cupholder: bool:
	get:
		return driving and sips > 0
var capture := false
var gait := 0.0
var speed := 0.0
# Transient indication only. The pedals still control the motor directly.
var gear := "P"
const MIRROR_PREFS := "user://malibu-one-mirrors.cfg"
var mirror_dip := true
var heading := 0.0
var steer := 0.0
# The driver's hands between the keys and the wheel. They belong to live
# input, not to the handling model or a saved trip.
var hands := 0.0
var hands_rate := 0.0
# A photo is being taken: nothing drawn over the view until it is.
var posing := false
var boom := preload("res://addons/anka_world/camera/boom.gd").new()
# Seconds since the camera was last placed. Zero cuts.
var camera_step := 0.0
var counter_view := 1.0
var wheel_angle := 0.0
var slide := 0.0
var station := 0.0
var foot_s := 0.0
var assist := false
var direction := 1
var turn_side := 0.0
var rejoining := false
var thrust := 0.0
var yaw_rate := 0.0
# What the road's own paint says.
var cruise_mph := 45.0
var destination := "pier"
# How long the list of places is still to be seen, in seconds: from the start of a new trip until something is done, and for a while after T.
var choosing := 0.0
var mileage := 0.0
var food := 78.0
var water := 68.0
var comfort := 90.0
var energy := 95.0
var caffeine := 0.0
var battery := 78.0
var cash := 5000
var snacks := 2
var quarters := 12
var bag := false
var running := false
var receipt := ""
var order := ""
var counter: Dictionary
var serve_time := 0.0
var pickup_time := 0.0
var taking_cup: bool:
	get:
		return pickup_time > 0 and pickup_time < counter.pickup
var sip_time := 0.0
## What the hand is lifting while sip_time runs: coffee, water or food.
var serving := "coffee"
# Horn, indicators and lamps. Q and E signal, 5 turns the switch.
var honking := false
var signal_side := 0
var signal_armed := false
var hazard := false
## Which indicators are lit this instant: -1 left, 1 right, 2 both.
var blink := 0
const LAMPS := ["Auto", "On", "Off"]
var lamp_mode := 0
var guide := false
signal photographed
# A saved trip was read: everything stands where it was then.
signal resumed
# Something was used with E: a counter, a shelf, a switch.
signal used(choice: String)
var charging := false
var charge_from := 0.0
var charge_left := 0.0
var charge_duration := 0.0
var yaw := 0.0
var pitch := 0.0
var view := 0
var stand_at := Vector3.ZERO
var lift := 0.0
var vertical := 0.0
# Momentum, body motion and camera lag are transient. They restart at
# rest on a preset or a loaded trip and never enter the v1 save.
var foot := Stride.new()
var traversal := preload("traversal.gd").new()
var residents: Array[Node3D] = []
var camera_ground := NAN
var freeze_clock := false
const SPACE_RADIUS := .63
# How much room a walker takes up beside what stands still.
const WALKER := 0.245

# Those on the beach, who only stand and sit there: beachgoers.gd.
var bystanders
# The traffic lights, and who crosses by them.
const Lights := preload("lights.gd")
var lights: Lights

func free_seat(p: Vector3) -> Dictionary:
	var seat: Dictionary = road.seat_at(p)
	return {} if bystanders and seat and bystanders.taken(seat.at) else seat


func clear_people(p: Vector3) -> bool:
	if bystanders and bystanders.blocked(p, WALKER, feet): return false
	if lights.folk and lights.folk.blocked(p, WALKER, feet): return false
	for node in residents:
		if not is_instance_valid(node): continue
		var pos := node.global_position
		if absf(pos.y-p.y)>1.55: continue
		var d := Vector2(p.x-pos.x,p.z-pos.z).length_squared()
		if d<SPACE_RADIUS*SPACE_RADIUS and d<=Vector2(feet.x-pos.x,feet.z-pos.z).length_squared()+.000001:
			return false
	return true

var chassis := Chassis.new()
var trail := 0.0
var recovery := Recovery.new()
# How hard the car has just hit something, 0 to 1, until it has been heard.
var bump := 0.0
var route: Dictionary
var road: Road
var flow := Flow.new()
var hud := Hud.new()
var paused := false
# Session controls stay independent of trip snapshots, presets and boarding.
const MUSIC := ["Music off", "Sunset Keys", "Night Drive"]
var music_track := 0
var music_volume := 0.72
var music_paused := false
var music_hint_time := 0.0
var muted := false
var toast := ""
var notice_time := 0.0
var save_timer := 0.0
const TRIPS := "user://malibu-one-v1"
var save_base := TRIPS
var _keep: Keep
var autosave := true
var saved_cash := 5000
# A page can be closed without a word.
var SAVE_EVERY := 5.0 if OS.has_feature("web") else 12.0
# The road around the player has not come yet: nothing moves, nobody steers and no trip is saved until it has.
var waiting := false
# Whether it has come, by whoever brings it (main.gd). Without one everything is there.
var road_is_here := Callable()
# And until one can see it.
var veiled := false


func setup(layout: Dictionary):
	route = layout
	assert(route.version == 1 and route.samples.size() == route.end - route.start + 1)
	road = Road.new(route)
	lights = Lights.new(road)
	for ground in road.lots: add_child(ground)
	if road.kerbs: add_child(road.kerbs)
	board_clip = JSON.parse_string(FileAccess.get_file_as_string("res://data/people-boarding.json"))
	counter = JSON.parse_string(FileAccess.get_file_as_string("res://data/people-counter.json"))
	# Simulate before main.gd poses the world for the same frame.
	process_priority = -10
	add_child(car)
	add_child(camera)
	camera.near = 0.04
	camera.far = 5000
	camera.current = true
	for i in 12:
		var actor := Node3D.new()
		add_child(actor)
		traffic.append(actor)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture"):
			capture = true
	# Like the browser's cabin settings, this preference belongs to the device.
	if not capture:
		var prefs := ConfigFile.new()
		if prefs.load(MIRROR_PREFS) == OK:
			var enabled = prefs.get_value("mirrors", "dip", true)
			mirror_dip = enabled if enabled is bool else true
	add_child(hud)
	hud.visible = not capture
	preset(1)
	if not capture and autosave: resume()


# What somebody has, needs and has done, and the time of day. Going somewhere else at once changes none of it.
const KEPT := ["hour", "rain", "wiper_mode", "mileage", "battery", "food", "water", "energy", "comfort", "caffeine", "cash", "bag", "snacks", "quarters", "order", "serve_time", "receipt", "sips", "serving"]


# Shift and a number: the same trip, somewhere else.
func jump(index: int):
	var kept := {}
	for field in KEPT: kept[field] = get(field)
	var home := [road.home.lit, road.home.shades]
	preset(index)
	for field in KEPT: set(field, kept[field])
	road.home.lit = home[0]
	road.home.shades = home[1]


# A trip as it begins, at one of six places. Everything earlier is gone.
func preset(index: int):
	if index < 1 or index > 6:
		return
	boarding = null
	window_down = false
	aperture = 0
	rest = Rest.WHEEL
	reach = 0
	var shop: Dictionary = route.destinations.shop
	var pier: Dictionary = route.destinations.pier
	var stop: Dictionary = shop if index <= 2 else pier
	road.home.lit = false
	road.home.shades = false
	if index == 6: stop = route.destinations[road.home.site.parking]
	station = stop.s if index != 3 else (shop.s + pier.s) * 0.5
	car.transform = road.pose(station, road.bay(stop, 1) if index != 3 else route.mainLane)
	speed = 0
	gear = "P"
	steer = 0
	wheel_angle = 0
	heading = car.rotation.y
	slide = 0
	assist = false
	paused = false
	direction = 1
	destination = "pier" if index <= 3 else "shop"
	choosing = 0.0
	driving = index == 1 or index == 3
	walking = false
	seated = false
	gait = 0
	lift = 0
	vertical = 0
	foot.reset()
	traversal.reset()
	camera_ground=NAN
	chassis.reset()
	recovery.reset()
	trail = 0
	feet = Road.local_point(car.transform, route.vehicle.landing)
	yaw = 0
	pitch = 0
	view = 1 if index == 1 else 0
	facing = heading
	hour = 8.0
	rain = 0
	wiper_mode = 0
	wipers = Wipers.new()
	mileage = 0
	battery = 78
	food = 78
	water = 68
	energy = 95
	comfort = 90
	caffeine = 0
	cash = 5000
	bag = false
	running = false
	snacks = 2
	quarters = 12
	order = ""
	serve_time = 0
	pickup_time = 0
	hands = 0.0
	hands_rate = 0.0
	receipt = ""
	sips = 0
	sip_time = 0
	serving = "coffee"
	signal_side = 0
	hazard = false
	charging = false
	charge_left = 0
	notice_time = 0
	if index == 2:
		feet = road.shop * Vector3(12.75, 0, 0)
		yaw = heading - PI / 2
		pitch = -0.11
		facing = yaw
	elif index == 6:
		car.transform = road.pose(station,road.bay(stop,-1),-1)
		heading = car.rotation.y
		feet = road.home.frame * Vector3(1.65,0,-.25)
		yaw = road.home.angle
		facing = yaw
		pitch = -.12
		hour = 7.25
		view = 1
		notify(road.home.site.name + " · E to interact")
	elif index >= 4:
		feet = Road.local_point(road.deck, route.deck.gate)
		yaw = route.deck.yaw + PI
		facing = yaw
		if index == 5:
			feet = road.deck * Vector3(Road.BENCH_OFFSET - 0.85, 0, route.deck.rows[1])
			feet.y = 0.019
			sit(road.seat_at(feet))
			hour = 17.22
	foot_s = road.project(feet, station)
	if not seated:
		feet.y = road.floor_y(feet, foot_s)
	flow.reset(self)
	boom.reset()
	counter_view = -1.0
	refresh()


func notify(message: String):
	toast = message
	notice_time = 3.0


func clear_foot(p: Vector3) -> bool:
	if road.blocked(p, WALKER, foot_s, false, feet) or Flow.contains(car.transform, p) or not clear_people(p):
		return false
	for actor in traffic:
		if actor.visible and Flow.contains(actor.transform, p):
			return false
	return true


func place_feet(p: Vector3):
	feet = p
	seated = false
	boarding = null
	traversal.reset()
	camera_ground = NAN
	boom.reset()
	counter_view = -1.0
	foot_s = road.project(p, station)
	feet.y = road.floor_y(feet, foot_s)
	yaw = car.rotation.y
	facing = yaw
	lift = 0
	vertical = 0
	foot.reset()


# `p`, or the nearest open floor if furniture has been moved onto it since the
# trip was saved, or somebody has sat down there with all that is theirs.
func beside(p: Vector3) -> Vector3:
	var crowded: bool = bystanders != null and bystanders.blocked(p, WALKER)
	if not crowded and not road.blocked(p, WALKER, foot_s, false, p, false): return p
	for ring in range(1, 61 if crowded else 21):
		for i in 16:
			var spot := p + Vector3(ring * 0.05, 0, 0).rotated(Vector3.UP, i * TAU / 16)
			if clear_foot(spot) and not (bystanders and bystanders.blocked(spot, WALKER)): return spot
	return p


# On foot where others have come meanwhile: a step aside, on the ground there.
func step_aside():
	if driving or boarding or seated or traversal.active or traversal.roof: return
	var spot := beside(feet)
	if spot == feet: return
	feet = spot
	foot_s = road.project(feet, foot_s)
	feet.y = road.floor_y(feet, foot_s) + lift


# Same swing clearance samples as the browser exit, in car metres.
func door_clear(landing: Vector3) -> bool:
	if not clear_foot(landing):
		return false
	for pair in [[-1.4, -0.16], [-1.83, -0.56], [-1.39, -0.78]]:
		if not clear_foot(Road.local_point(car.transform, pair)):
			return false
	return true


# Q and E behave like the stalk: once more, the other way, or a finished
# turn puts it back.
func signal_turn(side: int):
	hazard = false
	signal_side = 0 if signal_side == side else side
	signal_armed = false


func settle_signal():
	if not driving: signal_side = 0
	if not signal_side: return
	# wheel_angle is positive to the left.
	var turned := -wheel_angle * signal_side
	if turned > 0.12: signal_armed = true
	elif signal_armed and turned < 0.03:
		signal_side = 0
		signal_armed = false


func board():
	if traversal.roof or traversal.active:
		notify("Jump down before boarding · Move + Space")
		return
	if boarding or pickup_time > 0 or sip_time > 0:
		return
	if charging:
		notify("Charging · E to unplug")
		return
	if seated or lift > 0 or vertical > 0 or foot.state != Stride.READY:
		return
	foot.reset()
	var motion := Boarding.new(self, board_clip)
	if driving:
		if absf(speed) > 0.8:
			notify("Stop the car first")
			return
		foot_s = station
		var landing := Road.local_point(car.transform, route.vehicle.landing)
		if not door_clear(landing):
			notify("Driver’s door blocked · leave more space on the left")
			return
		# An inward or downward gaze must come back with the shoulders.
		# The normal outward view can stay fixed until the door opens.
		withdrawal_look = Vector2(yaw, pitch)
		withdrawal_start = reach if sin(yaw + 0.58 * lean) < 0 or pitch < -0.2 else 0.0
		assist = false
		rest = Rest.WHEEL
		speed = 0
		feet = landing
		feet.y = road.floor_y(feet, station)
		yaw = car.rotation.y
		if absf(station - road.pier_s) < 22:
			var to := Road.local_point(road.deck, route.deck.gate) - feet
			yaw = atan2(-to.x, -to.z)
		facing = yaw
		pitch = -0.134
		view = 0
		driving = false
		notify(
			(
				"Walk around the car to reach the chargers and shop"
				if absf(station - road.shop_s) < 14
				else "On foot · drag or use arrows to look around"
			)
		)
	else:
		var door := Road.local_point(car.transform, route.vehicle.landing)
		if feet.distance_to(car.position) > 4 or not motion.plan(self, door):
			notify("Approach the driver’s door")
			return
		# Earlier v1 trips can be parked where the door has no room to swing.
		# Keep their immediate entry so the player is never locked out.
		if motion.cramped or not door_clear(door):
			motion = null
		driving = true
		view = 0
		yaw = 0
		pitch = 0
		notify("Driving")
	boarding = motion
	gear = "P"
	if boarding:
		boarding.advance(self, 0)
	walking = false
	running = false
	refresh()


func clear_path(to: Vector3, start := feet) -> bool:
	var count := maxi(1, ceili(start.distance_to(to) / 0.16))
	for i in range(1, count + 1):
		if not clear_foot(start.lerp(to, float(i) / count)):
			return false
	return true


func sit(seat: Dictionary):
	if seat.is_empty():
		return
	stand_at = feet
	feet = seat.at
	facing = seat.facing
	yaw = seat.cam
	pitch = -0.15
	walking = false
	seated = true
	foot.reset()


func interaction() -> String:
	if traversal.roof or traversal.active: return ""
	if boarding or driving or lift > 0 or pickup_time > 0:
		return ""
	if seated:
		return "stand"
	var at_home := road.home.action(feet)
	if at_home: return at_home
	var q := feet * road.shop
	var bay := car.position * road.shop
	var pump: Array = route.shop.pump
	if Vector2(q.x - pump[0], absf(q.z) - pump[1]).length() < 1.2 and q.x < 10.6:
		if charging:
			return "unplug"
		if absf(bay.x + road.frontage - route.destinations.shop.x) > 1.7 or absf(bay.z) > 4.2:
			return "park"
		return "full" if battery >= 99.99 else "plug"
	if feet.distance_to(Road.local_point(road.shop, route.shop.counter)) < 1.14:
		if order == "paid":
			# The hand that takes the cup may still be holding a snack.
			return "" if sip_time > 0 else "pickup"
		if sips:
			return "finish"
		if order == "cart":
			return "pay"
		return "order"
	for item in ["food", "water"]:
		if feet.distance_to(Road.local_point(road.shop, route.shop[item])) < 0.86:
			return item
	if feet.distance_to(Road.local_point(road.shop, route.shop.wc)) < 0.95:
		return "wc"
	if not free_seat(feet).is_empty():
		return "sit"
	return "cross" if lights.button(feet) else ""


# Things nearby that can be used, for the marks on screen. `near` runs from
# 0 at the edge of notice to 1 where E works.
func offers() -> Array:
	var found := []
	if driving or boarding or seated or pickup_time > 0: return found
	var now := interaction()
	if road.home.floor_at(feet):
		for id in road.home.actions:
			var item = road.home.actions[id]
			_offer(found, now, id, road.home.frame * Vector3(item.point.x, 1.05, item.point.y))
		return found
	var q := feet * road.shop
	if Vector2(q.x - 14.0, q.z).length() < 9.0:
		var spots := {"pump": 1.2, "counter": 1.02, "food": 1.25, "water": 1.25, "wc": 1.2}
		for id in spots:
			var at: Array = route.shop[id]
			# Shelves and doors stand behind the spot where a person stops.
			var back := 0.45 if id != "pump" else 0.0
			var name: String = {"counter": "order", "pump": "plug"}.get(id, id)
			if id == "counter" and order: name = "pickup" if order == "paid" else "pay"
			elif id == "counter" and sips: continue
			if id == "pump" and charging: name = "unplug"
			_offer(found, now, name, road.shop * Vector3(at[0] + back, spots[id], at[1]))
	var seat := free_seat(feet)
	if seat: _offer(found, now, "sit", seat.at + Vector3.UP * 0.75)
	for row in lights.buttons:
		if Vector2(row[1].x - feet.x, row[1].z - feet.z).length() < 5.0: _offer(found, now if lights.within(row, feet) else "", "cross", row[1] + Vector3.UP * 1.07)
	return found


func _offer(found: Array, now: String, id: String, at: Vector3):
	var apart := Vector2(at.x - feet.x, at.z - feet.z).length()
	var near := 1.0 if id == now else 0.98 * (1.0 - smoothstep(1.4, 5.0, apart))
	if near > 0.01:
		found.append({"at": at, "key": "E", "label": hud.prompt(self, id), "near": near})


func interact():
	var choice := interaction()
	var refused := choice == "brew" and (sips > 0 or order == "paid" or sip_time > 0)
	if road.home.actions.has(choice):
		road.home.use(self,choice)
	elif choice == "order":
		order = "cart"
	elif choice == "pay":
		var cost := int(route.goods.coffee[1])
		if cash < cost:
			notify("Need $%.2f more" % ((cost - cash) / 100.0))
			return
		cash -= cost
		order = "paid"
		serve_time = counter.serve
		receipt = (
			"%s · %s · $%.2f" % [route.destinations.shop.name, route.goods.coffee[0], cost / 100.0]
		)
		notify(receipt)
	elif choice == "pickup":
		if not clear_path(road.shop * Road.vector(counter.position)):
			return
		# The third E owns the single transfer, even if the clerk is
		# still serving. The pose can resume without replaying a sale.
		order = ""
		sips = 3
		pickup_time = counter.pickup
		vertical = 0
	elif choice == "plug":
		charge_from = battery
		charge_duration = ceil(3 + (100 - battery) * 0.36)
		charge_left = charge_duration
		charging = true
	elif choice == "unplug":
		charging = false
		charge_left = 0
	elif choice in ["food", "water"]:
		var item := choice
		var cost := int(route.goods[item][1])
		if cash < cost:
			notify("Need $%.2f more" % ((cost - cash) / 100.0))
			return
		cash -= cost
		if item == "food":
			snacks += 1
		else:
			quarters += 4
		notify(route.goods[item][0] + " · B for your bag")
	elif choice == "wc":
		comfort = 100
		hour = fposmod(hour + 0.08, 24)
	elif choice == "cross":
		lights.press(lights.button(feet))
	elif choice == "sit":
		sit(free_seat(feet))
	elif choice == "stand":
		var spot := beside(stand_at)
		if clear_foot(spot):
			feet = spot
			seated = false
			pitch = -0.134
			facing = yaw
	elif choice:
		notify(hud.prompt(self, choice))
	if choice and not refused: used.emit(choice)
	refresh()


const SUPPLIES := {KEY_1: "food", KEY_2: "water", KEY_4: "coffee"}


func left(kind: String) -> int:
	return {"food": snacks, "water": quarters, "coffee": sips}[kind]


# One hand lifts one thing. The numbers move when it comes down again.
func consume(kind: String):
	if boarding or sip_time > 0 or pickup_time > 0:
		return
	if left(kind) <= 0:
		if kind == "coffee":
			notify("Your coffee is on the counter" if order == "paid" else "No coffee · order at the %s counter" % route.destinations.shop.name)
		else:
			notify("No %s left · on the shelves at %s" % [route.goods[kind][0].to_lower(), route.destinations.shop.name])
		return
	bag = false
	serving = kind
	sip_time = route.goods.coffee[3]
	notify(route.goods[kind][2])


func swallow():
	if serving == "food":
		snacks = maxi(0, snacks - 1)
		food = minf(100, food + 32)
		water = maxf(0, water - 3)
	elif serving == "water":
		quarters = maxi(0, quarters - 1)
		water = minf(100, water + 11)
		comfort = maxf(0, comfort - 1.75)
	else:
		sips = maxi(0, sips - 1)
		water = minf(100, water + 6)
		comfort = maxf(0, comfort - 13.0 / 3)
		var dose := clampf(minf(100 - energy, 18 - caffeine), 0, 6)
		caffeine += dose
		energy += dose
	serving = "coffee"


func tick(dt: float):
	serve_time = maxf(0, serve_time - dt)
	if sip_time > 0 and reach == 0:
		sip_time = maxf(0, sip_time - dt)
		if sip_time == 0:
			swallow()
	if charging and charge_left > 0:
		charge_left = maxf(0, charge_left - dt)
		battery = 100 - (100 - charge_from) * pow(charge_left / charge_duration, 1.43)
		hour += dt / 60
		if charge_left == 0:
			notify("Charging complete · 100%")
	settle_signal()
	if driving:
		var distance := absf(speed) * dt
		battery = maxf(
			0,
			battery - distance * 100 / route.vehicle.range * (1 + maxf(0, absf(speed) - 30) * 0.018)
		)
		cash += 600 * (floori((mileage + distance) / 16093.44) - floori(mileage / 16093.44))
		mileage += distance
		dt *= 1 - 0.8 * smoothstep(3, 14, absf(speed))
	if not freeze_clock: hour = fposmod(hour + dt / 180 * dusk_pace(hour), 24)
	var effort := 1.0 if driving else 1.3
	food = maxf(0, food - effort * dt / 14.4)
	water = maxf(0, water - effort * dt / 8.1)
	comfort = maxf(0, comfort - dt / 10.8)
	var fading := minf(caffeine, dt / 24)
	caffeine -= fading
	var load_factor := 1.0 if driving else (2.3 if running else (1.3 if walking else 0.82))
	energy = maxf(0, energy - dt * load_factor / 28.8 - fading)


# What a stop is called. The one in front of the studio is the way home.
func place(id: String) -> String:
	return road.home.site.name if id == road.home.site.parking else route.destinations[id].name


# Out of the list of places: the car sets off by itself, or waits for its driver.
func travel(id: String):
	choosing = 0.0
	destination = id
	assist = false
	if absf(route.destinations[id].s - (station if driving else foot_s)) < 3.0: notify("This is " + place(id))
	elif driving: pilot()
	else: notify(place(id) + " · F by the car, G to drive")


func pilot():
	if not driving:
		notify("F by the car")
		return
	# A plan made for another destination or driver is void.
	recovery.calm()
	if assist:
		assist = false
		notify("Manual driving")
		return
	if road.in_lot(car.position):
		notify("Drive out of the car park first")
		return
	if absf(route.destinations[destination].s - station) < 3:
		destination = "shop" if destination == "pier" else "pier"
	direction = 1 if route.destinations[destination].s > station else -1
	flow.driver.clear()
	turn_side = 0
	thrust = 0
	yaw_rate = 0
	rejoining = (
		absf((car.position * road.frame(station)).x) > route.mainLane + 1.23
		or cos(car.rotation.y - road.frame(station).basis.get_euler().y) * direction < 0.6
	)
	assist = true
	choosing = 0.0
	notify("Assist · " + place(destination))


# cabinSystems.directionGear. Native assist always drives nose first,
# including when the destination lies behind the car.
func update_gear(pedal: float):
	if pedestrian or charging:
		gear = "P"
	elif speed < -0.05:
		gear = "R"
	elif speed > 0.05 or assist:
		gear = "D"
	elif pedal:
		gear = "R" if pedal < 0 else "D"


func drive(dt: float, pedal: float, turn: float, hand: bool, cap: float):
	if pedal or turn or hand or battery <= 0:
		assist = false
	if recovery.closing:
		# Rolling to a stop behind the veil.
		speed = move_toward(speed, 0, 14 * dt)
		thrust = 0
		return
	if recovery.active and assist:
		recovery.drive(self, dt)
		return
	recovery.active = false
	var proposed := (
		Motor.cruise(self, dt, cap) if assist else Motor.manual(self, dt, pedal, turn, hand)
	)
	# A slow start moves less than a coordinate can hold. That is no obstacle.
	var held := false
	if not make_way(proposed):
		if assist:
			# Wait for it. A car that never leaves is driven round.
			speed = 0
			heading = car.rotation.y
			thrust = 0
			return
		proposed = scrape(proposed, dt)
		held = proposed == car.transform
	elif not road.body_clear(proposed, station, car.transform):
		# A pole cannot be treated as a continuous kerb to slide along.
		var slid := car.transform if road.hits_post(proposed, car.transform) else glance(dt)
		if slid == car.transform or Flow.taken(self, slid): slid = scrape(proposed, dt)
		held = slid == car.transform
		if assist and held: recovery.begin(self)
		proposed = slid
	# Whatever it does, it does not go through people.
	if lights.hits(proposed, car.transform): held = true
	if held:
		speed = 0
		heading = car.rotation.y
		thrust = 0
		return
	car.transform = proposed
	car.position.y = road.car_y(car.position, station)
	station = road.project(car.position, station)
	if assist and (route.destinations[destination].s - station) * direction < 0.55:
		var bay: float = Road.bay(route.destinations[destination], direction)
		if absf((car.position * road.frame(station)).x - bay) > 2.0:
			# Level with the stop but still elsewhere on the road. Come at it again.
			recovery.rescue(self)
			return
		speed = 0
		assist = false
		notify(place(destination) + " · F to get out")
		destination = "shop" if destination == "pier" else "pier"


# Other cars give way to the player's, whatever they were doing. False when one
# is pinned, or when the assisted driver should wait for it instead.
func make_way(proposed: Transform3D) -> bool:
	for slot in traffic.size():
		var body := traffic[slot]
		if not body.visible or not Flow.overlaps(body.transform, proposed): continue
		var touch := Contact.overlap(proposed, body.transform, Flow.HALF)
		# Coming out of a touch is always allowed.
		if touch.depth <= Contact.overlap(car.transform, body.transform, Flow.HALF).depth: continue
		if assist: return false
		var actor: Dictionary = flow.actors[slot]
		var way := Motor.forward(heading)
		var hit := actor.has("shove")
		var going: Vector3 = actor.shove.velocity if hit else -body.basis.z * actor.v
		var mass: float = route.vehicle.chassis.mass
		var blow := Contact.impact(proposed, way, speed, mass, body.transform, going, mass * 0.85, touch.normal)
		if not flow.shove(self, slot, proposed, way * signf(speed), absf(speed), blow): return false
		# Only the first blow costs speed. Pushing on is a steady drag.
		speed = speed * 0.99 if hit else blow.speed
		jolt(blow.closing, touch.normal)
	return true


# A blow the springs and the ears can feel, from `normal`'s side.
func jolt(closing: float, normal: Vector3):
	if closing < 0.6: return
	var force := minf(1.0, closing / 14.0)
	chassis.pitch_rate -= normal.dot(-car.basis.z) * force * 2.6
	chassis.roll_rate += normal.dot(car.basis.x) * force * 3.2
	bump = maxf(bump, force)


# Whatever the angle, the car goes along, round or off what it has met.
func scrape(proposed: Transform3D, dt: float) -> Transform3D:
	var tangent := -road.frame(station).basis.z
	if tangent.dot(-car.basis.z) < 0: tangent = -tangent
	var past := Contact.brush(car.transform, proposed.origin - car.position, atan2(-tangent.x, -tangent.z), dt,
		func(p): return road.body_clear(p, station, car.transform) and not Flow.taken(self, p))
	# The assisted driver rubs along a kerb but plans its way off a wall.
	if past.is_empty() or (assist and past.bend > 0.3): return car.transform
	if past.bend > 0.5: jolt(absf(speed) * sin(past.bend) * 0.5, -car.basis.z * signf(speed))
	if assist: recovery.rub += 2.0 * dt
	speed *= past.share
	heading = past.pose.basis.get_euler().y
	slide_reset()
	return past.pose


# A shallow touch on the kerb line or rail deflects the car along the road
# and costs speed in proportion to the angle. Returns the present pose for a
# square hit, a crawl or the assisted driver, which `scrape` takes from there.
func glance(dt: float) -> Transform3D:
	if assist or absf(speed) < 1.5:
		return car.transform
	var tangent := -road.frame(station).basis.z
	# Parallel unit vectors can round just beyond the domain of the square root.
	var along := clampf((Motor.forward(heading) * signf(speed)).dot(tangent), -1.0, 1.0)
	if absf(along) < 0.5:
		return car.transform
	var bite := sqrt(1.0 - along * along)
	# Speed is lost as the nose comes round, in proportion to the angle
	# removed this step. The whole turn costs cos(a) * (1 - 0.45 sin(a))
	# once, at any frame rate, instead of that much on every frame of contact.
	var angle := asin(bite)
	var eased := maxf(0.0, angle - 2.4 * dt)
	var cost := (cos(angle) * (1.0 - 0.45 * bite)) / (cos(eased) * (1.0 - 0.45 * sin(eased)))
	var way := tangent * signf(along)
	var aim := atan2(-way.x, -way.z) + (PI if speed < 0 else 0.0)
	var yaw := car.rotation.y
	var origin := car.position + way * absf(speed * along) * dt
	var here := road.frame(station)
	var inward := -here.basis.x * signf((car.position * here).x)
	# A post or wall end standing in from the edge shoves the car toward
	# the road and costs more speed. Nothing clear within 0.3 m is a crash.
	for shove in [0.0, 0.12, 0.3]:
		for turn in [yaw + clampf(angle_difference(yaw, aim), -2.4 * dt, 2.4 * dt), yaw]:
			var slide := Transform3D(Basis(Vector3.UP, turn), origin + inward * shove)
			if road.body_clear(slide, station):
				# The outside springs take the blow and the nose dips. A body
				# that cannot turn yet scrapes instead.
				var kept := cost if turn != yaw else 1.0 - 1.5 * bite * dt
				bite = minf(1.0, bite + 2.0 * shove)
				chassis.roll_rate += signf(angle_difference(aim, yaw) + 0.0001 * inward.dot(here.basis.x)) * bite * 66.0 * dt
				chassis.pitch_rate -= bite * 30.0 * dt
				speed *= kept * (1.0 - 1.2 * shove)
				heading = turn
				slide_reset()
				return slide
	return car.transform


func slide_reset():
	slide = 0.0
	thrust = 0.0


func walk(dt: float, f: float, right: float, run: bool):
	walking = false
	if seated:
		running = false
		return
	var pace := 1.14 if energy < 8 else 1.48
	if run:
		# Low supplies reduce endurance pace without silently disabling Shift.
		var reserve := minf(minf(food,water),energy)
		pace = lerpf(3.35,4.38,smoothstep(0.,8.,reserve))
	if traversal.active:
		traversal.advance(self,dt)
		return
	if foot.state==Stride.GATHER and foot.age==0:
		var direction:=Vector3(right,0,-f).rotated(Vector3.UP,yaw)
		if traversal.plan(self,direction,run):
			foot.reset()
			foot.state=Stride.FLIGHT
			traversal.advance(self,dt)
			return
	if traversal.roof:
		if foot.state==Stride.GATHER:
			foot.reset()
			notify("Blocked landing · face another side")
		foot.leap(0.,0.,dt)
		var offset:=feet*car.transform
		var move:=foot.move(yaw,f,right,1.48,dt)
		var next: Vector3=(feet+move)*car.transform
		next.x=clampf(next.x,-.57,.57)
		next.z=clampf(next.z,-.47,.91)
		feet=car.transform*next
		walking=offset.distance_to(next)>.0001
		running=false
		if walking: facing=foot.turn(facing,move,dt)
		return
	var motion := foot.move(yaw, f, right, pace * (1.0 - 0.2 * minf(1.0, foot.load)), dt)
	var start := feet
	var ground := road.floor_y(feet, foot_s)
	if clear_foot(feet + motion):
		feet += motion
	elif not motion.is_zero_approx():
		# Slide in the local building/deck frame at a diagonal obstruction.
		var axis := road.frame(foot_s).basis.x
		if (feet * road.deck).z > -7:
			axis = road.deck.basis.x
		var across := axis * axis.dot(motion)
		for part in [across, motion - across]:
			if clear_foot(feet + part):
				feet += part
	var delta := feet - start
	delta.y = 0
	foot.moved(delta, dt)
	running = foot.jogging
	if delta.length_squared() > 0.00000001:
		walking = true
		# Legs hold their pose in the air. Only ground contact advances a step.
		if not foot.air:
			gait = fposmod(gait + delta.length() / (3.02 if running else 1.47), 1)
		facing = foot.turn(facing, delta, dt)
		foot_s = road.project(feet, foot_s)
	var floor := road.floor_y(feet, foot_s)
	# Height is stored above the ground. Keep the arc when the ground steps.
	if foot.air:
		lift = maxf(0, lift - (floor - ground))
	var hop := foot.leap(lift, vertical, dt)
	lift = hop.x
	vertical = hop.y
	feet.y = floor + lift + foot.climb(floor - ground, dt)


# Walk the last step into the same pose used to solve the receiving arm.
# Until pickup is requested the player can leave and return freely.
func collect(dt: float):
	var target: Vector3 = road.shop * Road.vector(counter.position)
	var before := feet
	foot.reset()
	feet = feet.move_toward(target, dt * 1.48)
	walking = before != feet
	running = false
	if walking:
		foot_s = road.project(feet, foot_s)
	var heading_at_counter: float = road.shop.basis.get_euler().y + counter.yaw - PI
	facing = rotate_toward(facing, heading_at_counter, dt * 10)
	var ready: bool = serve_time <= counter.serve * (1.0 - counter.settled)
	if feet == target and ready and absf(angle_difference(facing, heading_at_counter)) < 0.0001:
		pickup_time = maxf(0, pickup_time - dt)
		if pickup_time == 0:
			notify("Cold brew · 3 sips")


func window_key(code: int):
	if not driving or boarding:
		return
	if code == KEY_J:
		window_down = not window_down
		if not window_down:
			rest = Rest.WHEEL
		notify("Window down" if window_down else "Window up")
		return
	window_down = true
	if code == KEY_K:
		rest = Rest.SILL if rest == Rest.WHEEL else Rest.WHEEL
		notify("Arm on sill" if rest == Rest.SILL else "Arm in")
	else:
		rest = Rest.SILL if rest == Rest.LEAN else Rest.LEAN
		notify("Looking outside · Drag to look" if rest == Rest.LEAN else "Driver seat")
	if rest != Rest.WHEEL and (view != 1 or code == KEY_L):
		view = 1
		yaw = 0
		pitch = 0


func move_window(dt: float):
	# Withdraw before closing, opening the door or reaching for coffee.
	if not driving and not boarding:
		reach = 0
	if window_down or reach == 0:
		aperture = move_toward(aperture, float(window_down), dt / 0.64)
	var target := float(rest) if aperture == 1 and sip_time == 0 else 0.0
	reach = move_toward(reach, target, dt / 0.58)


func step(dt: float, forward := 0.0, right := 0.0, fast := false, brake := false):
	if paused or dt <= 0:
		return
	notice_time = maxf(0, notice_time - dt)
	choosing = maxf(0, choosing - dt)
	music_hint_time = maxf(0, music_hint_time - dt)
	if boarding and (forward or right or brake):
		boarding = null
	move_window(dt)
	lights.step(dt)
	var cap := flow.update(self, dt)
	if boarding:
		if reach == 0 and boarding.advance(self, dt):
			boarding = null
		else:
			foot_s = road.project(contact, station)
	elif driving:
		var before := car.rotation.y
		drive(dt, forward, -right, brake, cap)
		update_gear(forward)
		# The chase camera swings behind the car instead of being bolted to it.
		trail = clampf(trail + angle_difference(before, car.rotation.y), -0.7, 0.7) * exp(-6 * dt)
	elif pickup_time > 0:
		collect(dt)
	else:
		walk(dt, forward, right, fast)
	recovery.update(self, dt, driving and forward != 0 and not brake and battery > 0)
	chassis.update(dt, speed, car.rotation.y, route.vehicle.chassis.lever, pedestrian)
	if pedestrian:
		trail = 0
	wipers.advance(dt, Wipers.OFF if pedestrian else wiper_mode, rain, speed)
	tick(dt)


func look(dx: float, dy: float):
	yaw = wrapf(yaw - dx, -PI, PI)
	pitch = clampf(pitch - dy, -1.25, 1.25)


# Car-local metres. As the driver turns in, lead with the chin before
# drawing the eye back over the near shoulder. Keep the outside road view.
func lean_eye(seat: Vector3, turn: float, tilt: float) -> Vector3:
	var gaze := Motor.forward(turn)
	var inward := smoothstep(-0.18, 0.85, gaze.x)
	var outside := Vector3(-1.145, 1.425, 0.132)
	var over := Vector3(-0.90, 1.47, -0.023 + 0.13 * gaze.z)
	var target := outside.lerp(over, inward)
	target.z = lerpf(outside.z, over.z, smoothstep(-0.52, 0.1, gaze.x))
	var eye := seat.lerp(target, lean)
	# Fit the shared collar arc from DriveSill through DriveReach to
	# DriveLean. Looking down pivots around it, clear of the headrest.
	var neck := Vector3(-0.394, 1.18, 0.18).lerp(Vector3(-0.798, 1.302, 0.022), lean)
	neck.y += 0.019 * sin(PI * lean)
	var down := smoothstep(0.0, 1.4, -tilt)
	var orbit := neck + Vector3.UP * 0.15 + gaze * (0.125 + 0.125 * down)
	orbit.z = minf(orbit.z, 0.22 + 0.09 * smoothstep(0.5, 0.8, lean))
	var onset := lerpf(0.22, 0.09 - 0.16 * inward, lean)
	return eye.lerp(orbit, smoothstep(0.0, 0.28, lean) * smoothstep(onset, 1.05, -tilt))


func driver_camera(look: Vector2) -> Transform3D:
	var turn := look.x + 0.58 * lean
	var at := Road.vector(route.vehicle.eye)
	var back := (1 - cos(look.x)) * 0.5
	var left := sin(look.x)
	var over := smoothstep(0.25, 0.75, back) * smoothstep(0, 0.32, left)
	at += Vector3(
		back * 0.376 - 0.09 * left - 0.58 * over * left * back,
		0.115 * over,
		0.12 * over - back * 0.061
	)
	var tilt := look.y - lerpf(0.168, 0.145, lean)
	if lean > 0:
		at = lean_eye(at, turn, tilt)
	# Looking down, the head tips forward over the collar.
	var bow := smoothstep(0.35, 1.1, -tilt) * (1.0 - lean)
	at += Motor.forward(turn) * (0.13 * bow) + Vector3.UP * (0.02 * bow)
	# The eye rides the sprung body. The neck takes half of the pitch.
	at = chassis.body() * (at + Vector3(chassis.sway, 0, chassis.surge))
	var angles := Vector3(
		tilt + chassis.pitch * 0.5, car.rotation.y + turn, chassis.roll * 0.41 + chassis.heave * 0.14
	)
	return Transform3D(Basis.from_euler(angles), car.transform * at)


# Walls and fittings, and the parked car up to its roof.
func camera_fits(q: Vector3) -> bool:
	if road.blocked(q, 0.12, foot_s, q.y > 1.1): return false
	return q.y >= route.vehicle.roof or not Flow.contains(car.transform, q)


func refresh():
	var angle := yaw + (car.rotation.y if driving else 0.0)
	var anchor:=feet
	if not driving and not seated and not boarding and is_finite(camera_ground) and absf(camera_ground-feet.y)<.4:
		anchor.y=camera_ground
	var eye := anchor + Vector3.UP * (1.14 if seated else 1.615)
	var tilt := pitch
	camera.fov = 66
	if driving and not driver_view:
		var distance := 7.6 + minf(0.78, absf(speed) * 0.019)
		var height := 2.91
		tilt -= 0.127
		if view == 2:
			distance = 10.0
			height = 4.6
			tilt = pitch - 0.245
		elif view == 3:
			distance = -0.56
			height = 1.76
			tilt = pitch - 0.117
		var orbit := clampf(pitch, -1.39, 0.36) if view != 3 else 0.0
		if view != 3:
			angle -= trail
		eye = car.position - Motor.forward(angle) * distance * cos(orbit)
		eye.y = maxf(0.26, height - distance * sin(orbit))
		camera.fov = 61 + minf(6.0, absf(speed) * 0.14)
	elif not driving and not first_person:
		camera.fov = 59
		# The boom follows most of a jump and dips with the knees.
		var focus := anchor + Vector3.UP * ((0.91 if seated else 1.18) - 0.18 * lift - 0.057 * foot.load)
		var reach := 1.99 if seated else 3.28
		tilt = clampf(pitch - 0.25, -1.36, 0.17)
		var ray := Vector3.BACK.rotated(Vector3.RIGHT, tilt).rotated(Vector3.UP, angle)
		var side := Vector3.RIGHT.rotated(Vector3.UP, angle)
		if seated:
			# A seated camera can look over the railing and past its own bench.
			eye = focus + ray * reach + side * 0.18
			boom.reset()
		else:
			# Indoors the arm is short enough to pass between the fittings.
			var within := feet * road.shop
			if absf(within.z) < 7.0: reach = lerpf(reach, 1.9, smoothstep(14.2, 15.4, within.x))
			eye = boom.place(camera_fits, focus, ray, reach, side, 0.47, camera_step)
		eye.y = maxf(feet.y + 0.32, eye.y)
	if driving or first_person: boom.reset()
	if driver_view:
		camera.transform = driver_camera(Vector2(yaw, pitch))
	else:
		camera.position = eye
		camera.rotation = Vector3(tilt, angle, 0)
	if not driving and not seated and not first_person and absf(foot_s - road.shop_s) < 5:
		# Ease past the receiving shoulder on approach. Turning away
		# hands the entire view back to the normal walking boom.
		var till := Road.local_point(road.shop, route.shop.counter)
		var close := 1.0 - smoothstep(0.55, 1.7, feet.distance_to(till))
		var turn := angle_difference(road.shop.basis.get_euler().y - PI / 2, angle)
		# Only for someone standing at it. Walking past keeps the wide view.
		var stay := 1.0 if pickup_time > 0 or serve_time > 0 or not walking else 0.0
		# Below zero after a cut. A key press redraws with no time passed.
		counter_view = stay if counter_view < 0 else move_toward(counter_view, stay, camera_step * 2.2)
		var weight := close * (1.0 - smoothstep(0.0, 1.3, absf(turn))) * smoothstep(0.0, 1.0, counter_view)
		if weight > 0:
			var side := Transform3D(Basis.IDENTITY, Road.vector(counter.eye))
			side = side.looking_at(Road.vector(counter.rest) + Vector3.UP * 0.15)
			side.basis = Basis(Vector3.UP, turn) * side.basis * Basis(Vector3.RIGHT, pitch + 0.11)
			camera.transform = camera.transform.interpolate_with(road.shop * side, weight)
	if boarding:
		if boarding.cockpit and withdrawal_start > 0 and reach > 0:
			var remaining := smoothstep(0, withdrawal_start, reach)
			boarding.from = driver_camera(Vector2(withdrawal_look.x, withdrawal_look.y * remaining))
		boarding.camera(self)
	hud.visible = not capture and not posing
	if hud.visible:
		hud.display(self)


func movement_key(code: Key) -> bool:
	var down := Input.is_physical_key_pressed(code)
	if boarding and boarding.held.has(code):
		if not down:
			boarding.held.erase(code)
		return false
	return down


# One rendered frame. Substeps stay at or under the 60 Hz interval the
# handling was calibrated at. The fixed physics tick is not used: it runs
# zero, one or two times per drawn frame and showed as judder in every view.
func advance(dt: float, forward := 0.0, right := 0.0, fast := false, brake := false):
	dt = minf(dt, MAX_FRAME)
	var n := maxi(1, ceili(dt * 60 - 0.0001))
	for i in n:
		step(dt / n, forward, right, fast, brake)
		if driving or boarding or seated or foot.air or traversal.roof:
			camera_ground=NAN
		else:
			camera_ground = follow_ground(camera_ground, feet.y, foot.step_offset, dt/n)
	camera_step = dt
	refresh()
	camera_step = 0.0


# A long grade can keep the step spring active. Release the rate limit
# progressively so it cannot accumulate enough lag to trigger a camera cut.
static func follow_ground(current: float, height: float, offset: float, dt: float) -> float:
	var lag := absf(height-current)
	if not is_finite(current) or lag>.38: return height
	var follow := lerpf(current, height, 1. - exp(-17. * dt))
	if absf(offset)<=.001: return follow
	var limited := move_toward(current, follow, STEP_EYE_SPEED * dt)
	return lerpf(limited, follow, smoothstep(.16,.29,lag))


# A key is all or nothing, hands are not. They start and stop softly, reach
# a held key in about a third of a second and move more slowly at speed.
# A day lasts 72 minutes, which would leave the best of a sunset 40 seconds.
# The clock runs at a third of its pace while the sun is near the horizon.
static func dusk_pace(at: float) -> float:
	var from_edge := minf(absf(at - 18.05), absf(at - 6.0))
	return lerpf(0.33, 1.0, smoothstep(0.35, 0.9, from_edge))


func grip(key: float, dt: float) -> float:
	var omega := lerpf(14.0, 9.0, smoothstep(8.0, 30.0, absf(speed)))
	var x := hands - key
	var push := (hands_rate + omega * x) * dt
	var fade := exp(-omega * dt)
	hands_rate = (hands_rate - omega * push) * fade
	hands = key + (x + push) * fade
	if key == 0.0 and absf(hands) < 0.02 and absf(hands_rate) < 0.2:
		hands = 0.0
		hands_rate = 0.0
	return hands


# The drawn wheel, radians to the left. The hands stay on the rim, so a
# quarter turn has to stand for the whole lock. Small angles at speed still
# show, and full lock is only reached at full lock.
func wheel_turn() -> float:
	var full := log(1.0 + 26.0 * float(route.vehicle.turn))
	return signf(wheel_angle) * 0.75 * minf(1.0, log(1.0 + 26.0 * absf(wheel_angle)) / full)


func is_waiting() -> bool:
	return not capture and road_is_here.is_valid() and not road_is_here.call()


func _process(dt: float):
	# Asked anew: a jump since the last frame must not be played or saved for a moment before the curtain falls.
	waiting = is_waiting() or veiled
	if not road or paused or capture or waiting:
		return
	var key := Input.is_physical_key_pressed
	look(
		(int(key.call(KEY_RIGHT)) - int(key.call(KEY_LEFT))) * dt * 1.85,
		(int(key.call(KEY_DOWN)) - int(key.call(KEY_UP))) * dt * 1.25
	)
	var f := float(movement_key(KEY_W)) - float(movement_key(KEY_S))
	var side := float(movement_key(KEY_D)) - float(movement_key(KEY_A))
	if driving and not boarding: side = grip(side, dt)
	else:
		hands = 0.0
		hands_rate = 0.0
	honking = driving and not boarding and bool(key.call(KEY_H))
	advance(dt, f, side, Input.is_key_pressed(KEY_SHIFT), movement_key(KEY_SPACE))
	save_timer += dt
	# What was paid for is written down at once.
	if autosave and (save_timer >= SAVE_EVERY or cash != saved_cash and save_timer >= 1.0):
		save_timer = 0
		saved_cash = cash
		if not save_trip("auto"):
			notify("Could not save trip")


func _unhandled_input(event: InputEvent):
	if not road or capture:
		return
	if waiting and not (event is InputEventKey and event.keycode in [KEY_ESCAPE, KEY_M]):
		return
	if (
		event is InputEventMouseMotion
		and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)
		and not paused
	):
		look(event.relative.x * 0.004, event.relative.y * 0.004)
	if event is InputEventKey and event.pressed and not event.echo:
		press(Keys.code(event), event.shift_pressed)


func press(code: int, shift := false):
	if code == KEY_ESCAPE:
		bag = false
		if guide and not paused: guide = false
		else: paused = not paused
	elif code == KEY_SLASH and shift:
		guide = not guide
		# Behind the guide the list of places is not to be seen, and its numbers mean what the guide says.
		choosing = 0.0
	elif code == KEY_M:
		muted = not muted
	elif code in [KEY_Y, KEY_U, KEY_BRACKETLEFT, KEY_BRACKETRIGHT]:
		# Keep driving prompts (especially reverse) visible during adjustments.
		music_hint_time = 3.0
		match code:
			KEY_Y:
				music_track = (music_track + 1) % MUSIC.size()
				music_paused = false
			KEY_U:
				if music_track:
					music_paused = not music_paused
			KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
				var change := 0.04 if code == KEY_BRACKETRIGHT else -0.04
				music_volume = clampf(snappedf(music_volume + change, 0.01), 0.0, 1.0)
	elif code == KEY_F5:
		notify("Saved on this device" if save_trip() else "Could not save trip")
	elif code == KEY_F9:
		notify("Trip resumed" if load_trip() else "No saved trip")
	elif code in [KEY_COMMA,KEY_PERIOD]:
		hour=fposmod(round(hour*60.)+(-1 if code==KEY_COMMA else 1)*(15 if shift else 1),1440.)/60.
		freeze_clock=true
		notify("Time held · O for lighting")
	elif code == KEY_O:
		hud.toggle_light(self)
	elif code == KEY_L and not shift:
		# Leave enough time to press L again as the simulation clock advances.
		var next_hour := 6.43
		for moment in [6.43, 8., 12., 17.5, 17.85, 18.35, 21.]:
			if hour < moment:
				next_hour = moment
				break
		hour = next_hour
	elif not paused:
		# Behind the closing veil the car or the driver is about to be moved.
		if recovery.closing: return
		if boarding and code in [KEY_F, KEY_E, KEY_C, KEY_R]:
			return
		if boarding and code in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_SPACE]:
			boarding = null
		if choosing > 0.0:
			var chosen := code - KEY_1
			if not shift and chosen >= 0 and chosen < route.destinations.size():
				travel(route.destinations.keys()[chosen])
				return
			if code in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_SPACE, KEY_F, KEY_E]: choosing = 0.0
		match code:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
				# Shift jumps to a place. Alone, the row is for what you carry.
				if shift:
					jump(code - KEY_1 + 1)
				elif SUPPLIES.has(code):
					consume(SUPPLIES[code])
				elif code == KEY_5 and driving:
					lamp_mode = (lamp_mode + 1) % LAMPS.size()
					notify("Headlights · " + LAMPS[lamp_mode])
			KEY_7:
				photographed.emit()
			KEY_Q:
				if driving: signal_turn(-1)
			KEY_BACKSLASH:
				if driving:
					hazard = not hazard
					signal_side = 0
					notify("Hazard lights · " + ("On" if hazard else "Off"))
			KEY_J, KEY_K, KEY_L:
				window_key(code)
			KEY_V:
				rain = 0.0 if rain>=.5 else 1.0
			KEY_SLASH:
				if not pedestrian and not shift:
					wiper_mode = (wiper_mode + 1) % Wipers.MODES.size()
					notify("Wipers · " + Wipers.MODES[wiper_mode])
			KEY_I:
				if not pedestrian and not shift:
					mirror_dip = not mirror_dip
					notify("Reverse mirror tilt · " + ("On" if mirror_dip else "Off"))
					if not capture:
						var prefs := ConfigFile.new()
						prefs.set_value("mirrors", "dip", mirror_dip)
						if prefs.save(MIRROR_PREFS) != OK:
							notify(toast + " · This session only")
			KEY_B:
				bag = not bag
			KEY_E:
				if driving: signal_turn(1)
				else: interact()
			KEY_F:
				board()
			KEY_G:
				pilot()
			KEY_X:
				if not pedestrian and not charging and absf(speed) <= 0.05:
					assist = false
					speed = 0
					gear = "D" if gear == "R" else "R"
					if gear == "R":
						view = 1
						yaw = 0
						pitch = 0
						rest = Rest.WHEEL
						notify("Reverse · S to back up · W to drive")
					else:
						notify("Drive")
			KEY_SPACE:
				if not driving and not seated and pickup_time == 0 and not road.home.indoors(feet):
					foot.press()
			KEY_C:
				if not driving and road.home.close_camera(feet):
					notify("First person inside the studio")
					return
				view = [2, 0, 3, 1][view] if driving else 1 - view
				if driving:
					yaw = 0
				pitch = 0
			KEY_MINUS, KEY_EQUAL, KEY_KP_ADD, KEY_KP_SUBTRACT:
				cruise_mph = clampf(
					cruise_mph + (5 if code in [KEY_EQUAL, KEY_KP_ADD] else -5), 20, 155
				)
				notify("Cruise set to %d mph" % cruise_mph)
			KEY_T:
				var ids: Array = route.destinations.keys()
				destination = ids[(ids.find(destination) + 1) % ids.size()]
				assist = false
				choosing = 6.0
				notify(place(destination) + " · G to drive")
			KEY_R:
				if pickup_time == 0: recovery.rescue(self)
			KEY_TAB:
				hud.hidden = not hud.hidden
				choosing = 0.0
	refresh()


# No object loading. Binary Variants preserve doubles, Vector3s and bases
# without changing a pose to rounded JSON or reconstructing it from station.
const FIELDS = [
	"feet",
	"facing",
	"driving",
	"walking",
	"seated",
	"sips",
	"hour",
	"rain",
	"gait",
	"speed",
	"heading",
	"quarters",
	"snacks",
	"bag",
	"running",
	"steer",
	"wheel_angle",
	"slide",
	"station",
	"foot_s",
	"assist",
	"direction",
	"turn_side",
	"rejoining",
	"thrust",
	"yaw_rate",
	"cruise_mph",
	"destination",
	"mileage",
	"food",
	"water",
	"comfort",
	"energy",
	"caffeine",
	"battery",
	"cash",
	"receipt",
	"order",
	"serve_time",
	"pickup_time",
	"sip_time",
	"charging",
	"charge_from",
	"charge_left",
	"charge_duration",
	"yaw",
	"pitch",
	"view",
	"stand_at",
	"lift",
	"vertical"
]


func snapshot() -> Dictionary:
	var state := {
		"version": 1,
		"car": car.transform,
		"actors": flow.actors.duplicate(true).map(func(a):
			a.erase("shove")
			return a),
		"driver": flow.driver.duplicate(),
		"aperture": float(window_down),
		"window_rest": rest,
		"wipers": wiper_mode,
		"character": character,
		"home": {"id":road.home.site.id,"lit":road.home.lit,"shades":road.home.shades},
		"density": flow.density,
		"serving": serving,
		"kerb": road.kerb,
		"lights": true
	}
	for field in FIELDS:
		state[field] = get(field)
	if traversal.active:
		state.feet=traversal.start
		state.foot_s=road.project(traversal.start,foot_s)
		state.lift=0.
		state.vertical=0.
	return state


# At the start: the newest trip that can be read, saved by hand or by itself, and otherwise the one before it.
func resume():
	var there := ["auto", "manual"].any(keeper().has)
	if keeper().all(["auto", "manual"]).any(_or_aside): notify("Trip resumed")
	elif there:
		autosave = false
		notify("Could not load trip · Auto-save off")
	elif not OS.is_userfs_persistent():
		notify("This browser keeps no trips · Is it a private window?")
	if not there: choosing = INF
	saved_cash = cash


# A trip that this game cannot go on with, such as one to a place that is not there today, is laid aside before anything is saved in its place.
func _or_aside(save: Dictionary) -> bool:
	if go_on(save.data): return true
	keeper().aside(save)
	return false


# Nobody looks any more, and may not come back (interface/away.gd).
func leave():
	if capture or not road: return
	if autosave: save_trip("auto")
	paused = true
	refresh()


func save_trip(slot := "manual") -> bool:
	if capture or is_waiting():
		return false
	return keeper().write(slot, snapshot())


# Trips from before this was the engine's are store_var's own files.
func keeper() -> Keep:
	if _keep == null or _keep.file("") != save_base + ".": _keep = _keeper(save_base)
	return _keep


static func _keeper(base: String) -> Keep:
	var keep := Keep.new(base)
	keep.foreign = Keep.stored_var
	return keep


# Where the last trip stands, or INF. Asked before anything is set up, so that the road there can travel meanwhile.
static func last_seen() -> Vector3:
	for save in _keeper(TRIPS).all(["auto", "manual"]):
		if save.data.get("car") is Transform3D and save.data.get("feet") is Vector3: return save.data.car.origin if save.data.get("driving") == true else save.data.feet
	return Vector3.INF


func load_trip(slot := "manual") -> bool:
	if capture: return false
	var state := keeper().read(slot)
	if go_on(state): return true
	if state: for save in keeper().all([slot]): keeper().aside(save)
	return false


# False if this is no trip, or one to a place that is not there any more.
func go_on(state: Dictionary) -> bool:
	if state.get("version") != 1 or not state.get("car") is Transform3D:
		return false
	# In the original v1 format a paid drink was already waiting and a
	# collected one was already held. Neither needs a replay.
	var lifting = state.get("serving", "coffee")
	state.merge({"serve_time": 0.0, "pickup_time": 0.0})
	for field in FIELDS:
		if not state.has(field) or typeof(state[field]) != typeof(get(field)):
			return false
	if (
		not state.get("actors") is Array
		or not state.get("driver", {}) is Dictionary
		or state.actors.size() != traffic.size()
		or not state.has("density")
	):
		return false
	for a in state.actors:
		if not a is Dictionary or not a.has_all(["s", "v", "lane", "dir", "target"]) or typeof(a.get("twist", 0.0)) != TYPE_FLOAT:
			return false
		a.erase("shove")
	if (
		not route.destinations.has(state.destination)
		or state.station < route.start
		or state.station > route.end
	):
		return false
	var moved := Older.is_other(state, road)
	if moved: Older.widen(state, road)
	boarding = null
	recovery.reset()
	foot.reset()
	traversal.reset()
	camera_ground=NAN
	boom.reset()
	counter_view = -1.0
	chassis.reset()
	trail = 0
	for field in FIELDS:
		set(field, state[field])
	# Until December 2026 the car drove 85 by itself, twice what is allowed there, and nobody had asked it to.
	if not state.has("lights") and cruise_mph == 85.0: cruise_mph = 45.0
	if seated:
		# Benches have been measured and moved since. Keep the player on one.
		var seat := road.seat_at(stand_at)
		if seat and seat.at.distance_to(feet) < 1.2:
			feet = seat.at
			facing = seat.facing
	# Whoever is there at the hour of the trip comes first, then the player finds a place among them.
	if bystanders: bystanders.sync(0.0, self, true)
	if not driving and not seated:
		var free := beside(feet)
		if free != feet: feet = Vector3(free.x, road.floor_y(free, foot_s) + lift, free.z)
	hands = 0.0
	hands_rate = 0.0
	serving = lifting if lifting is String and lifting in SUPPLIES.values() else "coffee"
	if sip_time > 0 and left(serving) <= 0: sip_time = 0.0
	signal_side = 0
	hazard = false
	# Before boarding was animated, Space then F in one tick could store
	# an unconsumed foot jump in a seated save. Driving never advances it.
	if driving:
		vertical = 0.0
		lift = 0.0
	var home_state = state.get("home",{})
	var known: bool = home_state is Dictionary and home_state.get("id")==road.home.site.id
	road.home.lit = known and home_state.get("lit")==true
	road.home.shades = known and home_state.get("shades")==true
	if not known and not driving and road.home.close_camera(feet):
		# Older trips could have stopped on sand now occupied by furniture.
		if road.home.blocked(feet,.245):
			feet = road.home.frame * Vector3(0,0,3.25)
			foot_s = road.project(feet,foot_s)
		feet.y = road.floor_y(feet,foot_s)+lift
	car.transform = state.car
	var local_feet:=feet*car.transform
	traversal.roof=not driving and absf(local_feet.y-route.vehicle.roof)<.01 and absf(local_feet.x)<.6 and absf(local_feet.z)<1.
	# The ground may have changed since: a trip from before the car park stood on sand there.
	var risen := road.car_y(car.position, station) - car.position.y
	car.position.y += risen
	if traversal.roof: feet.y += risen
	elif not driving and not seated and (not is_nan(road.lot_y(feet)) or road.kerbs and not is_nan(road.kerbs.height(feet.x, feet.z))): feet.y = road.floor_y(feet, foot_s) + lift
	gear = "P"
	update_gear(0)
	wipers = Wipers.new()
	var selection = state.get("wipers")
	wiper_mode = selection if selection is int and selection >= 0 and selection < Wipers.MODES.size() else 0
	window_down = state.get("aperture") == 1.0
	aperture = float(window_down)
	rest = Rest.WHEEL
	if driving and window_down and state.get("window_rest") in [Rest.SILL, Rest.LEAN]:
		rest = state.window_rest
	reach = float(rest) if sip_time == 0 else 0.0
	character = "pm" if state.get("character") == "pm" else "pf"
	flow.actors = state.actors
	# Until then the others drove 40 to 63.
	if not state.has("lights"): for i in flow.actors.size(): flow.actors[i].target = Flow.wanted(i)
	flow.driver = state.get("driver", {})
	flow.density = state.density
	flow.place(self)
	# A house may stand by now where somebody stood on the sand.
	var walled := not driving and not seated and not traversal.roof and road.blocked(feet, WALKER - 0.001, foot_s, false, feet, false)
	# And a wall or a tree where a way in was.
	var jammed := not road.body_clear(car.transform, station)
	if moved or walled or jammed: recovery.settle(self)
	resumed.emit()
	save_timer = 0
	paused = false
	refresh()
	return true


func _notification(what: int):
	if (
		what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED]
		and road
		and autosave
		and not capture
	):
		save_trip("auto")

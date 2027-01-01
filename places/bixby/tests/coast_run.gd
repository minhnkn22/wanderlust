extends SceneTree
## Long run separate from the short test list. No shortcuts after launch.
## -- coast 0    starts at the wheel on the California Incline.
## -- south 0    begins where Santa Monica meets the road.
## -- north 100  resumes the northern profile 100 km into it.
## -- big_sur gorda   begins on the detailed road. No invented odometer.
const Profile := preload("res://addons/anka_world/onward/profile_road.gd")
const Atmosphere := preload("res://addons/anka_world/lighting/atmosphere.gd")
const DT := .1
var game
var elapsed := 0.
var last := ""
var changed := 0
var km := 0
var stall := 0.
var worst := 0.
var previous := 0.
var resets := 0
var old_service := ""
var sunset_angle := INF


func _initialize() -> void: run.call_deferred()


func report() -> void:
	var ride = game.ride
	var place: String = game.road.here.id if game.road else game._mounted_scene
	var progress: float = game.road.station(ride.car.position) if game.road is Profile else 0.
	print("DRIVE %s %.1f s, %.3f km, %.1f m/s, %.2f h, %.1f%%, %s, %.2f m, %d cars, %s" % [
		place,elapsed, game.journey.driven_metres/1000.,ride.driver.speed(),game.journey.hour,
		game.journey.battery,ride.car.position,progress,ride.traffic.vehicles.size(),ride.driver.parking_state()])


func failure(why: String) -> void:
	report()
	push_error("%s. Next %s. Goal %s. %s" % [why,game.journey.active_pin(),game.ride.driver.goal,game.hud._notice])
	game.free()
	quit(1)


func run() -> void:
	game = load("res://story.tscn").instantiate()
	game.saves = OS.get_cache_dir().path_join("through-drive-%d" % OS.get_process_id())
	root.add_child(game)
	await process_frame
	game.journey.skip_opening()
	game.set_process(false)
	game.hud.curtain.seconds = .02
	var args := OS.get_cmdline_user_args()
	var leg := args[0] if args.size() else "south"
	var from_town := leg == "coast"
	if from_town: leg = "sm"
	var setup: Dictionary = game.journey.scene_spec(leg)
	if setup.is_empty():
		failure("Unknown road")
		return
	var from: String = setup.get("start_stretch","")
	var origin: Vector3 = game._vec3(setup.get("start_at",[]))
	if leg == "big_sur" and args.size()>1:
		from = args[1]
		if from == "big_sur": origin = Vector3(993.826,238.1027,1903.788)
		for pair in game.route.exits.south:
			if pair.to.get("stretch")==from: origin = game._vec3(pair.to.at)
	var trip = game.journey
	for cp in trip.checkpoints:
		if cp.get("scene") == leg: break
		trip.preview_stamps[cp.id] = true
		trip.line.complete_stop(cp.id,false)
	var ride = game.ride
	ride.enter()
	trip.active_scene = leg
	if from_town:
		game._begin_drive(trip.data.drives.coast)
		while game._restoring_road: await process_frame
	elif args.size()>1 and setup.has("profile") and float(args[1])>0.:
		var wanted := float(args[1])*1000.
		var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(setup.road))
		for row in book.segments:
			if row.from_m <= wanted and row.to_m > wanted: from = row.id
		for cp in trip.checkpoints:
			if cp.get("scene")==leg and cp.get("station_m", INF)<wanted: trip.preview_stamps[cp.id]=true
		game._mount_scene(leg,from,Vector3.ZERO)
		origin = game.road.pose_at(wanted).origin
		game._place_on_road(origin)
	else:
		game._enter_scene(leg,from,origin)
	if game._mounted_scene != leg:
		failure("No map")
		return
	trip.hour = 16.43 if leg == "big_sur" else 9.6
	if leg == "big_sur": trip.battery = 73.5
	# The car alone. What the whole autopilot does on foot is for tests/take_time.gd.
	game._drive_on()
	await drive_to_hotel(args)


func finish_visit() -> bool:
	return true


func drive_to_hotel(args: PackedStringArray) -> void:
	var trip = game.journey
	var ride = game.ride
	var sunset: Dictionary = trip.data.drives.sunset
	var sunset_at: Vector3 = game._vec3(sunset.at)
	var limit := float(args[2])*1000. if args.size()>2 else INF
	var tick := 0
	var driver = ride.driver
	while elapsed < 65000.:
		tick += 1
		if game.hud.curtain.busy:
			await process_frame
			continue
		var road = game.road
		var sid: String = road.here.id if road else game._mounted_scene
		if last!=sid:
			report()
			changed+=1
			last=sid
			stall=0.
		if args.size()>3 and trip.driven_metres>=float(args[3])*1000. and old_service=="":
			trip.comfort = 1.
			old_service = "urgent"
		if driver.parking_state() != "" and driver.parking_state() != old_service:
			old_service = driver.parking_state()
			print("SERVICE ",game._auto_stop.get("id")," ",game._auto_need," ",driver.parking_stop().get("lane")," -> ",driver.parking_stop().get("join_lane")," ",old_service," ",ride.car.position)
		if trip.driven_metres >= limit: break
		if not driver.driving_itself():
			if game._mounted_scene == "sf_bush" and ride.car.position.distance_to(game.venue_anchor("sf/golden-gate","door"))<100.:
				break
			failure("Driver released")
			return
		if tick%10 == 0:
			if sunset_angle == INF and sid == sunset.stretch and ride.car.position.distance_to(sunset_at) < 50.0:
				var sun: Vector3 = Atmosphere.sun_direction(game._where().x, trip.hour, game.clock.declination)
				sunset_angle = rad_to_deg(asin(sun.y))
				print("SUNSET VIEW %s %.3f h, %.2f degrees above the horizon" % [sid, trip.hour, sunset_angle])
			game.camera.position = ride.car.position+Vector3.UP*1.5
			if road:
				road.follow(1.,game.camera.position)
			else:
				game.town.follow(game.camera.position)
				game._show_places(ride.car.position)
			game._step_line(DT)
			await process_frame
		var old: Vector3 = ride.car.position
		ride.step(DT)
		game.walker.body = ride.car.position
		# Simulation advances ten driving ticks per drawn frame. Give the
		# streamer back its missing rendering budget before declaring a gap.
		if game._waiting_for_ground(ride.car.position):
			var missed := 0
			var cutoff := Time.get_ticks_msec() + 75000
			while game._waiting_for_ground(ride.car.position) and Time.get_ticks_msec() < cutoff:
				road.follow(1./60.,old)
				await process_frame
				missed += 1
			if game._waiting_for_ground(ride.car.position):
				failure("No ground after streaming " + str(road.stretches.keys()))
				return
			print("Catch-up frames ", missed, " from ",sid," in ", Time.get_ticks_msec()-cutoff+75000," ms")
		var moved := Vector2(old.x-ride.car.position.x,old.z-ride.car.position.z).length()
		if moved>11. or not is_finite(moved):
			failure("Unexpected step "+str(moved))
			return
		var result: Dictionary = trip.step_trip(DT,absf(driver.speed()),false,road!=null,moved)
		if driver.driving_itself():
			var before: float = trip.hour
			game._step_auto_service(DT, result.charge_done)
			if absf(before - trip.hour) > .001:
				print("STOP CLOCK %s %.3f to %.3f h" % [game._auto_stop.get("id"), before, trip.hour])
		if trip.battery <=0. and not trip.trip.is_charging():
			resets+=1
			failure("Travel would require a rescue charge")
			return
		if road:
			road.occupy([ride.car.position])
			road.cross(ride.car.position)
		var arrived: Dictionary = trip.check_proximity(game.walker.body,game.road.here.id if game.road else "")
		if arrived.get("ok",false):
			print("ARRIVAL ",arrived.id," at ",trip.driven_metres)
			game._keep_driving(arrived)
		if game._cross_scene():
			await process_frame
			continue
		elapsed+=DT
		if trip.driven_metres-previous>=4. or driver.parking_state()=="parked":
			previous=trip.driven_metres
			stall=0.
		else:
			stall+=DT
			worst=maxf(worst,stall)
			if stall>45.:
				failure("Stopped for 45 s")
				return
		if int(trip.driven_metres/50000.)>km:
			km+=1
			report()
	if elapsed>=65000.:
		failure("Out of time")
		return
	report()
	if not await finish_visit():
		failure("Could not finish the visit")
		return
	print("COAST RUN OK ",changed," sections, slowest four metres ",worst," s, rescues ",resets)
	await preload("close_drive.gd").finish(game)
	quit(0)

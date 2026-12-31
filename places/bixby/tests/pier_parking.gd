extends SceneTree
## The pier entry, both kerb cuts, parking, getting out and returning.
const Landing := preload("res://story/places/malibu_landing.gd")
const Parking := preload("res://story/places/pier_parking.gd")
var failures := 0
var checks := 0


func check(ok: bool, why: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("Pier parking: " + why)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var game = load("res://story.tscn").instantiate()
	game.saves = OS.get_cache_dir().path_join("pier-lot-%d" % OS.get_process_id())
	root.add_child(game)
	game.journey.skip_opening()
	game.set_process(false)
	await process_frame
	var spec: Dictionary = game.journey.data.drives.malibu
	game.journey.active_scene = spec.scene
	game._enter_scene(spec.scene,spec.stretch,game._vec3(spec.at))
	var part = game.road.here
	var lot = part.get_node_or_null("PierParking")
	check(lot != null and part.has_node("MalibuLanding"), "missing registered park or pier")
	if not lot:
		game.free()
		quit(1)
		return
	lot.all()
	var foot = part.town.footing
	var ride = game.ride
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Parking.DATA))
	check(lot.stalls.size()==86 and lot.things.size()==11,"lost the surveyed layout")
	check(lot._lamps.size() == 4, "four lamps")
	lot.light(1.)
	check(lot._lamps.all(func(l): return l.visible and l.light_energy > 0.), "lamps at dusk")
	check(lot.standing and lot.standing.cars.size() >= 16, "empty lot")
	if not lot.standing:
		game.free()
		quit(1)
		return
	var occupied := {}
	for car in lot.standing.cars:
		occupied[car.stall] = true
		check(not foot.body_clear(car.at,Vector2(.7,1.3)), "parked vehicle is not solid")
	var empty := {}
	for i in lot.stalls.size():
		var slot: Dictionary = lot.stalls[i]
		var p := Vector3(slot.at[0],slot.at[1],slot.at[2])
		var y: float = foot.floor_height_at(p)
		check(is_finite(y) and absf(y - p.y) < .15, "height of stall %d: %.2f vs %.2f" % [i,p.y,y])
		if not occupied.has(i) and foot.body_clear(lot.place(slot),ride._half): empty = slot
	check(not empty.is_empty(), "no usable space")
	if not ride.seated: ride.enter(game.camera)
	for ramp: Array in data.access:
		var first := Vector3(ramp[0][0],0.,ramp[0][1])
		first.y = foot.base(first.x,first.z)
		var to := Vector3(ramp[-1][0],0.,ramp[-1][1])
		var forward := (to - Vector3(first.x,0.,first.z)).normalized()
		ride.set_down(Transform3D(Basis.looking_at(forward),first))
		var worst := 0.
		for i in 260:
			var old: Vector3 = ride.car.position
			ride.step(.025,Vector2(0.,.38 if ride.driver.speed()<3.5 else 0.))
			worst = maxf(worst, absf(old.y-ride.car.position.y))
			if (ride.car.position-first).dot(forward) > 16.: break
		print("Access ",first," to ",ride.car.position," max step ",worst)
		check((ride.car.position-first).dot(forward)>15.5, "cannot drive through the kerb cut")
		check(worst < .24,"wheel drops at the road edge")
	if not empty.is_empty():
		ride.set_down(lot.place(empty))
		var out: Vector3 = ride.leave()
		check(out.is_finite() and foot.room(out) and ride.near(out), "cannot leave in a vacant stall")
		ride.enter(game.camera)
		check(ride.seated, "cannot return")
	print("Stalls ",lot.stalls.size()," occupied ",occupied.size())
	game.free()
	await process_frame
	await process_frame
	if failures == 0: print("PIER PARKING OK ",checks," checks")
	quit(1 if failures else 0)

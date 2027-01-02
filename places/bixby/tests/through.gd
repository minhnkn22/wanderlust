extends SceneTree
## Every change of survey, with an occupied car. The long uninterrupted
## sections between them are driven separately by drive_sections.gd.
const Profile := preload("res://addons/anka_world/onward/profile_road.gd")
var checks := 0
var failures := 0
var game


func check(value: bool, why: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(why)


func _initialize() -> void:
	run.call_deferred()


func settle() -> void:
	await process_frame
	var until := Time.get_ticks_msec() + 90000
	var drew_hud := false
	while game.hud.curtain.busy and Time.get_ticks_msec() < until:
		# The fixture pauses _process. Reproduce the first HUD frame after
		# mounting the new map, while the curtain is still opening.
		if not game._travelling and not drew_hud:
			game.hud.show_now(0.)
			drew_hud = true
		await process_frame
	check(drew_hud, "No frame during the road change")
	check(not game.hud.curtain.busy, "Stuck behind curtain")
	await process_frame


# A picture that took long can carry a fast car past the circle. It crosses all the same, and who turned round or stands beside the road does not.
func jumped_over(edge: Dictionary, way: Vector3, step: int) -> void:
	if edge.has("max_speed"): return
	var at: Vector3 = game._vec3(edge.at)
	var sid: String = edge.get("stretch", "")
	var out := Transform3D(Basis.looking_at(way), at + way * 50.0)
	var crosses := func(pose: Transform3D, speed: float) -> bool: return game.route.crossing(edge.scene, sid, pose, speed, step).get("from", {}) == edge
	if game.route._corridor._beyond(edge, way) > 50.0: check(crosses.call(out, 60.0), "Past the end of %s the road was over for good" % edge.scene)
	if not edge.has("target"): check(crosses.call(out, 0.0), "Who stands past the end of %s stands there for good" % edge.scene)
	check(not crosses.call(Transform3D(Basis.looking_at(-way), out.origin), 20.0), "Coming back from the end of %s crossed it" % edge.scene)
	check(not crosses.call(Transform3D(out.basis, out.origin + way.cross(Vector3.UP) * 60.0), 20.0), "Beside the end of %s crossed it" % edge.scene)
	check(not crosses.call(Transform3D(out.basis, at - way * 60.0), 20.0), "Before the end of %s crossed it" % edge.scene)


func move_near(gate: Dictionary) -> void:
	var edge: Dictionary = gate.from
	var p: Vector3 = game._vec3(edge.at)
	if game.road and edge.has("stretch") and game.road.here.id != edge.stretch:
		check(game.road.start(edge.stretch,p,0.0), "Cannot prepare " + edge.stretch)
		game._on_road_moved(Vector3.ZERO)
	var step: int = gate.step
	var direction: Vector3 = game._vec3(edge.forward) * step
	var pose: Transform3D
	if game.road is Profile:
		pose = game.road.pose_at(edge.station_m - step * 35.0, step)
	else:
		var net = game.ride.traffic.net
		var lane: Dictionary = net.nearest(p - 31.0*direction, direction, 45.0)
		check(not lane.is_empty(), "Missing entry lane at " + str(p))
		if lane.is_empty(): return
		pose = Transform3D(Basis.looking_at(net.way(lane.lane,lane.s)),net.point(lane.lane,lane.s))
	game.ride.set_down(pose)
	game.walker.body = game.ride.car.position
	check(game.route.crossing(edge.scene,edge.get("stretch",""),pose,0.,step).is_empty(), "Idle transition")
	jumped_over(edge, direction, step)
	# Travel under our own power toward the boundary. Curves and grades
	# are handled by the ordinary traffic controller.
	var goal: Vector3 = game.route.goal(edge.scene,edge.get("stretch",""),step)
	check(game.ride.go(goal), "No lane to " + str(goal))
	game._road_on = game.road != null
	var cash: int = game.journey.cash_cents
	var km: float = game.journey.driven_metres
	game.hud.set_hidden(true)
	check(game.hud.hidden, "Could not hide the panels before driving across")
	for i in 540:
		game.ride.step(1./30.)
		game.walker.body = game.ride.car.position
		if game._cross_scene(): break
	check(game.hud.curtain.busy, "Did not reach %s from %s at %s, goal %s, pose %s" % [gate.to.scene,edge.scene,p,goal,game.ride.car.transform])
	if not game.hud.curtain.busy: return
	await settle()
	var label := "%s -> %s" % [edge.scene,gate.to.scene]
	check(game.hud.hidden and not game.hud.driving_across, label+" lost the hidden view or kept the crossing open")
	game.hud.set_hidden(false)
	print(label, " ", game.ride.car.position, " speed ", game.ride.driver.speed(), " auto ",game.ride.driver.driving_itself())
	check(game.journey.active_scene == gate.to.scene and game._mounted_scene == gate.to.scene, label+" active")
	check(game.ride.seated and game.ride.car.position.is_finite(), label+" seated")
	check(game.journey.cash_cents == cash and absf(game.journey.driven_metres-km) < .01, label+" jump charged")
	check(game.ride.car.position.distance_to(game._vec3(gate.to.at)) < 14.,label+" placement")
	var stored: Dictionary = game.keep.read("auto")
	check(stored.journey.active_scene == gate.to.scene, label+" save")
	if game.road is Profile:
		var at: float = game.road.station(game.ride.car.position)
		check(absf(at-gate.to.station_m)<1., label+" own frame")
		check(game._where().is_finite(),label+" weather location")
		check(game.road.look.has("road_wear") and game.road.look.road_wear.sheet != null, label+" pavement survey loaded")
		check(game.road.clear(game.ride.car.transform,game.ride._half),label+" car clear")
		check(not game.hud_dict().coast.is_empty(),label+" directions")
		var ahead: Array = game._ahead_stretch_offsets(1)
		if game.road.list.size() > 1:
			check(ahead.size() == 1, label+" next section for service stops")
			if not ahead.is_empty():
				var next: Dictionary = game.road.row(ahead[0].id)
				check((next.from_m-at)*step > 0, label+" service search follows the driver")
		check(game.ride.driver.driving_itself(), label+" driver resumes")
	elif game.road != null:
		var look: Dictionary = game.road.look
		check(look.scans != null and look.finishes.has("road") and look.bridges.has("concrete"), label+" road surfaces loaded")
		for mat in look.finishes.values() + look.bridges.values():
			check(game.road.materials.count(mat) == 1, label+" moving origin reaches each surface once")
	game.ride.driver.release()


func run() -> void:
	game = load("res://story.tscn").instantiate()
	game.saves = OS.get_cache_dir().path_join("through-%d" % OS.get_process_id())
	root.add_child(game)
	await process_frame
	var bands := [[0, "Bay"], [42, "Hills"]]
	check(game._area_at(bands, 41.9, "") == "Bay" and game._area_at(bands, 42., "") == "Hills", "The map follows the surveyed station")
	check(game._area_at([], 42., "Town") == "Town", "A place without regions keeps its name")
	for spec: Dictionary in game.journey.data.scenes.values():
		var last_m := -1.
		for band: Array in spec.get("areas_m", []):
			check(band.size() == 2 and band[0] > last_m and not str(band[1]).is_empty(), "Increasing named areas")
			last_m = band[0]
	var southern: Dictionary = game.journey.scene_spec("south")
	check(game._area_at(southern.areas_m, 54312., "") == "Point Mugu", "The Mugu start has its own name")
	check(game._no_way(southern, true).contains("drive forward") and game._no_way(southern).contains("choose it again"),
			"Driving forward retries a boundary. A stop is chosen again")
	game._retry_restore = func() -> void: pass
	check(game._no_way(southern).contains("press R"), "R tries a saved place again")
	game._retry_restore = Callable()
	var ground := ["grass_ground"]
	for key in ["weathered_planks","weathered_brown_planks","sandstone_blocks_05","roof_slates_03"]:
		var row := {"scan":key,"keep_raw":true}
		check(not game._wants_scan(row,ground,false), "Profile downloaded " + key)
		check(game._wants_scan(row,ground,true), "House layer missing for " + key)
	check(game._wants_scan({"scan":"grass_ground","keep_raw":true},ground,false), "Missing ground layer")
	check(game._wants_scan({"scan":"clean_asphalt","keep_raw":false},ground,false), "Missing road surface")
	game.journey.skip_opening()
	game.set_process(false)
	game.hud.curtain.seconds = .01
	game.ride.enter()
	var path := ["sm","south"]
	var complete := FileAccess.file_exists("res://data/stretches/gorda/town/town.json")
	if not complete:
		path.append("central")
	else:
		# This landmark lies on a fork. Starting beside it must take
		# the highway and not turn into the uphill service road.
		var entry: Dictionary = game.journey.scene_spec("big_sur")
		game.journey.active_scene = "big_sur"
		game._enter_scene("big_sur",entry.start_stretch,game._vec3(entry.start_at))
		var start: Transform3D = game.ride.car.transform
		game.act("auto")
		for i in 540: game.ride.step(1./60.)
		var progress: float = (game.ride.car.position-start.origin).dot(-start.basis.z)
		check(progress > 30. and game.ride.driver.driving_itself(), "First assisted move led off Highway 1, progress %.2f m" % progress)
		game.ride.driver.release()
		# Start the handoff itinerary in its own coordinate frame.
		game.journey.active_scene = path[0]
		game._mount_scene(path[0])
		check(game.road == null and game._mounted_scene == path[0], "Town did not remount")
	path.append_array(["big_sur","north","sf","city","sf_bush"])
	for step in [1,-1]:
		if step < 0: path.reverse()
		for i in path.size()-1:
			var a: String = path[i]
			var b: String = path[i+1]
			var gate := {}
			for option in game.route.exits.get(a,[]):
				if option.to.scene == b and option.step == step: gate = option
			check(not gate.is_empty(), "Missing change " + a + " to " + b)
			if failures: break
			game._direction = step
			await move_near(gate)
			if failures: break
		if failures: break
	if not failures: await evening()
	await preload("close_drive.gd").finish(game)
	if not failures: print("THROUGH OK ",checks," checks")
	quit(1 if failures else 0)


func evening() -> void:
	check(is_equal_approx(game.rig.sun.directional_shadow_pancake_size, 20.), "Town keeps the original shadow depth")
	var start: Dictionary = game.journey.data.drives.get("night", {})
	check(not start.is_empty(), "There is a drive into the city after dark")
	if start.is_empty(): return
	var before: float = game.journey.driven_metres
	game._begin_drive(start)
	var until := Time.get_ticks_msec() + 90000
	while game._restoring_road and Time.get_ticks_msec() < until: await process_frame
	check(not game._restoring_road and game.road is Profile and game.road.here != null, "City drive opened")
	if failures: return
	check(game.road.here.id == start.stretch and absf(game.road.station(game.ride.car.position)-6980.)<.5,
			"Night start follows the Nob Hill survey")
	check(game.ride.seated and game.ride.view == start.view and game.journey.driven_metres == before,
			"At the wheel without driving credit")
	game.journey.hour = 18.44
	game._sync_clock_light(true)
	check(game.rig.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL and
			is_equal_approx(game.rig.sun.directional_shadow_pancake_size, 360.),
			"Low sun covers the long shadow without a split across the lane")
	check(game.road.options.get("window_light", 0.) > 0., "City has lights in windows")
	game.journey.hour = 12.
	game._sync_clock_light(true)
	check(is_equal_approx(game.rig.sun.directional_shadow_pancake_size, 20.), "High sun keeps the original depth")
	check(game.rig.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "High sun restores both cascades")

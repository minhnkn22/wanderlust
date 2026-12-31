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
	while game.hud.curtain.busy and Time.get_ticks_msec() < until: await process_frame
	check(not game.hud.curtain.busy, "Stuck behind curtain")
	await process_frame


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
	# Travel under our own power toward the boundary. Curves and grades
	# are handled by the ordinary traffic controller.
	var goal: Vector3 = game.route.goal(edge.scene,edge.get("stretch",""),step)
	check(game.ride.go(goal), "No lane to " + str(goal))
	game._road_on = game.road != null
	var cash: int = game.journey.cash_cents
	var km: float = game.journey.driven_metres
	for i in 540:
		game.ride.step(1./30.)
		game.walker.body = game.ride.car.position
		if game._cross_scene(): break
	check(game.hud.curtain.busy, "Did not reach %s from %s at %s, goal %s, pose %s" % [gate.to.scene,edge.scene,p,goal,game.ride.car.transform])
	if not game.hud.curtain.busy: return
	await settle()
	var label := "%s -> %s" % [edge.scene,gate.to.scene]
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
		check(game.ride.driver.driving_itself(), label+" driver resumes")
	game.ride.driver.release()


func run() -> void:
	game = load("res://story.tscn").instantiate()
	game.saves = OS.get_cache_dir().path_join("through-%d" % OS.get_process_id())
	root.add_child(game)
	await process_frame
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
	game.free()
	await process_frame
	await process_frame
	if not failures: print("THROUGH OK ",checks," checks")
	quit(1 if failures else 0)

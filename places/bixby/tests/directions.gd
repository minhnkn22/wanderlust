extends SceneTree
## GODOT --headless --path game --script ../tests/directions.gd
## GODOT --path game --script ../tests/directions.gd -- --turn-shot /tmp/turn.png
## Junctions checked against the mapped streets. Keep following Stewart round the bend.
const FIRST := ["right 23rd Street", "right Ocean Park Boulevard", "left 28th Street", "right Nebraska Avenue", "right Berkeley Street"]
const SECOND := ["right Olympic Boulevard", "right Lincoln Boulevard", "left Colorado Avenue", "right 7th Street", "left Santa Monica Boulevard", "right 2nd Street", "left California Avenue"]
const Driver := preload("res://addons/anka_world/streets/driver.gd")
const Traffic := preload("res://addons/anka_world/streets/traffic.gd")
const Network := preload("res://addons/anka_world/streets/network.gd")
const Town := preload("res://addons/anka_world/streets/town.gd")
const Directions := preload("res://addons/anka_world/streets/directions.gd")
const Shell := preload("res://story/shell.gd")
const Journey := preload("res://journey.gd")
const Hud := preload("res://story/hud.gd")
const Cue := preload("res://addons/anka_world/interface/cue.gd")

var ok := true
var net := Network.new()
var driver := Driver.new()
var sign := Directions.new()
var trip := Journey.new()


func check(good: bool, why: String) -> void:
	if good: return
	push_error("DIRECTIONS: " + why)
	ok = false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--turn-shot":
		turn_shot.call_deferred(args[1])
		return
	check(trip.open("res://data/journey.json"), "trip opens")
	var road: String = trip.data.scenes.sm.town
	check(net.open(road), "lanes")
	var traffic := Traffic.new()
	traffic.setup(net)
	var size: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/cars/model_y/sheet.json")).size
	driver.setup(Town.read(road).footing, traffic, {}, {"length": size[0], "width": size[1]})
	var bays := []
	for vid in [trip.data.origin, "sm/bubueys"]:
		var v: Dictionary = trip.venues[vid]
		var shell := Shell.new()
		check(shell.mount(null, vid, v.shell, Vector3(v.at[0], v.at[1], v.at[2]), v.get("yaw", 0)), "place " + vid)
		var p: Vector3 = shell.anchors.bay
		v.bay = [p.x, p.y, p.z]
		bays.append(Transform3D(Basis(Vector3.UP, shell.turn("bay")), p))
		shell.unmount()
	trip.skip_opening()
	trip.line.complete_stop("dewey")
	var early := trip.snapshot().duplicate(true)
	check(trip.town_goal(trip.active_pin()) == bays[1].origin, "G aims at the marked bay")
	leg(bays[0], FIRST, 2.1)
	trip.line.complete_stop("berkeley")
	var later := trip.snapshot().duplicate(true)
	trip.restore(early)
	check(trip.active_pin().id == "berkeley", "earlier pin after restore")
	trip.restore(later)
	check(trip.active_pin().id == "incline", "later pin after restore")
	leg(bays[1], SECOND, 3.3)
	trip.restore(early)
	driver.place(bays[0].origin, bays[0].basis.get_euler().y)
	check(sign.follow(driver, trip.town_goal(trip.active_pin()), 0).street == "23rd Street", "restore updates within a frame")
	miss_turn(trip.town_goal(trip.active_pin()))
	for pin in [{"elsewhere": true}, {"stretch": "coast"}, {}]:
		check(not trip.town_goal(pin).is_finite(), "local lanes only")
	if ok: print("DIRECTIONS OK")
	quit(0 if ok else 1)


func leg(bay: Transform3D, expected: Array, miles: float) -> void:
	driver.place(bay.origin, bay.basis.get_euler().y)
	var pin := trip.active_pin()
	var goal := trip.town_goal(pin)
	var first := sign.follow(driver, goal, 0)
	check(not first.is_empty(), "a road to " + pin.name)
	if first.is_empty(): return
	var path := sign.path.duplicate()
	check(driver.go(goal), "G accepts " + pin.name)
	var car := driver.me
	var join := net.project(car.loose.lane, bay.origin)
	driver.traffic._rejoin(car, join, 0)
	check(car.route == path, "all lanes agree with G")
	var guided := sign.follow(driver, goal, .1)
	check(guided.street == first.street and absf(guided.left - first.left) < .05, "the sign follows the car in traffic")
	var start: float = join.s
	var total: float = car.to_s - start
	for i in path.size() - 1: total += net.length(path[i])
	driver.release()
	check(absf(first.left - total) < .02 and absf(total / 1609.344 - miles) < .05, "distance by road")
	var cue := Cue.new()
	Hud.town_cue(cue, first, pin.name, "Drive on")
	check(cue.text.contains("%.1f mi" % miles) and cue.text.contains(first.street) and cue.text.contains("ft"), "initial sign")
	var i := 0
	var base := -start
	var last := total + 1
	var turns := []
	var worst := 0.0
	var count := ceili(total / 5.0)
	for k in count + 1:
		var s := minf(k * 5.0, total)
		while i < path.size() - 1 and s >= base + net.length(path[i]):
			base += net.length(path[i])
			i += 1
		var p := net.point(path[i], s - base)
		var way := net.way(path[i], s - base)
		driver.place(p, atan2(-way.x, -way.z))
		var now := sign.follow(driver, goal, .3)
		if now.is_empty() or path != sign.path or now.left > last:
			check(false, "lost the way at %.1f m: %s" % [s, now])
			break
		worst = maxf(worst, absf(now.left - (total - s)))
		last = now.left
		if now.side:
			var words: String = now.side + " " + now.street
			if not turns or turns[-1] != words: turns.append(words)
		Hud.town_cue(cue, now, pin.name, "Drive on")
		var icon: String = "arrive" if now.left < 160.0 else (now.side if now.distance < 160.0 else "straight")
		check(cue._parts[0] == icon, "arrow at %.1f m" % s)
	check(worst < .2 and last < .1, "within 20 cm of lane geometry, worst %.3f m" % worst)
	check(turns == expected, "mapped junctions: %s" % [turns])
	print("%s: %.1f m, %d samples, worst %.3f m, %s" % [pin.name, total, count + 1, worst, turns])
	cue.free()


func miss_turn(goal: Vector3) -> void:
	# Continue on 23rd instead of turning onto Ocean Park. Dewey beyond 23rd leaves the map.
	var old := sign.path.duplicate()
	var missed := -1
	for i in range(0, old.size() - 2, 2):
		if net.lanes[old[i]].name != "23rd Street" or net.lanes[old[i + 2]].name != "Ocean Park Boulevard": continue
		for via in net.lanes[old[i]].next:
			var lane: int = net.lanes[via].next[0]
			if net.lanes[lane].name == "23rd Street": missed = lane
	check(missed >= 0, "straight across Ocean Park")
	if missed < 0: return
	var way := net.way(missed, 17)
	var p := net.point(missed, 17)
	driver.place(p, atan2(-way.x, -way.z))
	sign.follow(driver, goal, .75)
	check(sign.path == old, "wait before recalculating")
	var new_way := sign.follow(driver, goal, .26)
	check(not new_way.is_empty() and sign.path[0] == missed and sign.path != old, "rejoin from the missed turn %d via %s" % [missed, sign.path.slice(0, 4)])
	var path := sign.path.duplicate()
	for i in 12:
		driver.place(p + way.cross(Vector3.UP) * (1.8 if i % 2 else -1.8), atan2(-way.x, -way.z))
		sign.follow(driver, goal, .25)
		check(sign.path == path, "no jumping to the next lane")
	check(driver.go(goal), "G follows the detour")
	driver.traffic._rejoin(driver.me, net.project(driver.me.loose.lane, p), 0)
	check(driver.me.route == path, "detour agrees with G")
	driver.release()


# Uses its own save, the real opening car and the sign the player sees.
func turn_shot(file: String) -> void:
	var scene = load("res://story.tscn").instantiate()
	scene.saves = OS.get_cache_dir().path_join("turn-view-%s" % Time.get_ticks_usec())
	root.add_child(scene)
	scene.journey.skip_opening()
	scene.journey.line.complete_stop("dewey", false)
	scene.ride.enter()
	var way: Dictionary = scene.ride.driver.route_to(scene.journey.town_goal(scene.journey.active_pin()))
	if way.is_empty():
		push_error("No route from the first parking bay")
		quit(1)
		return
	var lanes: Network = scene.ride.traffic.net
	var id: int = way.path[0]
	var s := maxf(lanes.length(id) - 32.0, 0.0)
	var heading := lanes.way(id, s)
	scene.ride.set_down(Transform3D(Basis(Vector3.UP, atan2(-heading.x, -heading.z)), lanes.point(id, s)))
	scene.walker.body = scene.ride.car.position
	scene.yaw = 0.0
	scene.pitch = 0.0
	scene.town.fill(scene.walker.body)
	for i in 12: await process_frame
	var cue: Cue = scene.hud.cue
	check(cue._parts[0] == "right" and cue.text.contains("23rd Street"), "before 23rd Street: " + cue.text)
	print(cue.text)
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw(false)
		check(root.get_texture().get_image().save_png(file) == OK, "write " + file)
	scene.queue_free()
	await process_frame
	quit(0 if ok else 1)

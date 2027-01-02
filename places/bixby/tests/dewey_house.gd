extends SceneTree
## The house on Dewey Street on foot, as the story mounts it: out of the bedroom, between the kitchen and the host, through the front door and down the
## shared passage to the car at the kerb, and the same way back. Nobody gets through a wall or a piece of furniture, the front door minds itself, the host
## is there and looks up, and the car stands along the kerb, out of the traffic's way, and gets out of its place by itself.
##   GODOT --headless --path GAME --script tests/dewey_house.gd [-- way,walls,host,car]     # GAME needs data/story/sm/{town,network}.json and its levels and walls
const Shell := preload("res://story/shell.gd")
const Footing := preload("res://addons/anka_world/streets/footing.gd")
const Network := preload("res://addons/anka_world/streets/network.gd")
const Traffic := preload("res://addons/anka_world/streets/traffic.gd")
const Driver := preload("res://addons/anka_world/streets/driver.gd")
const Walker := preload("res://addons/anka_world/walking/walker.gd")
const Ground := preload("res://addons/anka_world/walking/ground.gd")
const TOWN := "res://data/story/sm"
const DT := 1.0/30.0
## Length, width and axles of the traveller's car.
const CAR := {"length": 4.75, "width": 1.92, "axles": 2.89}

var failed := 0
var said: Dictionary
var shell := Shell.new()
var place: Node3D
var ground := Footing.new()
var net := Network.new()
var walker := Walker.new()
var back: Transform3D
## The way out as the venue tells it, in the room's metres: from beside the bedroom's shut door to the street.
var out: Array


func check(good: bool, what: String) -> void:
	if good: return
	failed += 1
	print("FAIL ", what)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	create_timer(100.0).timeout.connect(func(): print("FAIL it took too long"); quit(1))
	var only := PackedStringArray()
	for w in OS.get_cmdline_user_args(): only.append_array(w.split(","))
	said = JSON.parse_string(FileAccess.get_file_as_string("res://data/venues/sm_dewey.json"))
	out = said.way_out
	net.open(TOWN)
	ground.set_network(net)
	ground.open(JSON.parse_string(FileAccess.get_file_as_string(TOWN + "/town.json")), TOWN)
	var at := Vector3(said.at[0], said.at[1], said.at[2])
	var world := Node3D.new()
	root.add_child(world)
	check(shell.mount(world, said.id, said.shell, at, said.yaw, said.outside), "it does not mount")
	shell.attach_to(ground)
	shell.near(at)
	shell.near(at)
	place = shell.root
	back = shell.frame.affine_inverse()
	check(shell.drawn() and shell.outside != null, "it is not drawn")
	for id in ["spawn", "door", "bed", "desk", "window", "host", "kitchen", "living", "front_door", "corridor", "street", "bay"]: check(shell.anchors.has(id), "no anchor " + id)
	if failed: quit(1); return
	for part in ["way", "walls", "host", "car"]:
		if only.is_empty() or part in only: call(part)
	print("DEWEY HOUSE OK" if failed == 0 else "DEWEY HOUSE FAILED: %d" % failed)
	shell.detach_from(ground)
	shell.unmount()
	quit(mini(failed, 1))


func there(x: float, z: float) -> Vector3: return shell.frame*Vector3(x, 0, z)


func here() -> Vector3: return back*walker.body


## Deep in a box? The shut door is one too.
func stuck_in() -> String:
	for id in ground.blocks:
		var b: Dictionary = ground.blocks[id]
		if absf(b.at.y-walker.body.y-.9) > b.size.y*.5+.9: continue
		if Ground.inside(b, walker.body, .05) > 0.0: return id
	return ""


## Walks straight to a point and says how near it came.
func to(x: float, z: float, seconds := 12.0) -> float:
	var goal := there(x, z)
	var left := INF
	for i in int(seconds/DT):
		var d := goal-walker.body
		left = Vector2(d.x, d.z).length()
		if left < .08: break
		walker.step(DT, Vector2(0, minf(1.0, left/.3)), atan2(-d.x, -d.z), 1.4)
		_mind()
	return left


func _mind() -> void:
	var who: Node3D = place.who
	if who == null:
		who = Node3D.new()
		root.add_child(who)
		place.who = who
	who.position = walker.body+Vector3.UP*1.57
	# No camera looks on here, so the place is told by hand.
	place._mind_front(back*who.position)


func way() -> void:
	walker.setup(ground)
	walker.place(shell.anchors.spawn)
	check(walker.radius < .2 and absf(here().y) < .01, "the bedroom's floor is at %.3f" % here().y)
	var before: Array = out[0]
	check(to(before[0], before[1]) < .1, "from the bed it does not get to the door: %s" % here())
	to(out[1][0], out[1][1], 3.0)
	check(here().x > -.26, "it walks through the shut door")
	to(before[0], before[1])
	shell.toggle_door(ground, "sm/dewey:Door")
	check(not place.get_node("Solids/Door").visible, "the door does not open")
	check(not place.front_open(), "the front door stands open already")
	# Walk up to the shut front door: it must block the walker until opened.
	for p: Array in out.slice(0, 5): check(to(p[0], p[1]) < .12, "on the way to front door it stops at %s" % here())
	to(out[5][0], out[5][1], 3.0)
	check(here().x > -7.62, "it walks through the shut front door: %s" % here())
	shell.toggle_door(ground, "sm/dewey:FrontDoor")
	check(place.front_open(), "the front door did not open")
	var was := 0.0
	for turn in [out, _reversed(out)]:
		for p: Array in turn:
			var left := to(p[0], p[1])
			check(left < .12, "on the way to %s it stops at %s" % [p, here()])
			check(stuck_in() == "", "at %s it stands in %s" % [p, stuck_in()])
			var h := here()
			check(absf(h.y-was) < .9 and h.y > -.4 and h.y < 1.2, "at %s its feet are at %.2f" % [p, h.y])
			was = h.y
	shell.set_doors_open(ground, false)
	# The named places are where one can stand or look, and the last is beside the car.
	for id in ["kitchen", "living", "corridor", "street"]:
		walker.place(shell.anchors[id])
		check(stuck_in() == "" and absf(walker.body.y-shell.anchors[id].y) < .08, "at %s one does not stand: %s, %.3f off the ground" % [id, stuck_in(), shell.anchors[id].y-walker.body.y])
	var gap: Vector3 = back*shell.anchors.street-back*shell.anchors.bay
	check(Vector2(gap.x, gap.z).length() < 3.6, "the pavement is %.1f m from the car" % Vector2(gap.x, gap.z).length())
	print("way: %d points out and back" % out.size())


func _reversed(a: Array) -> Array:
	var b := a.duplicate()
	b.reverse()
	return b


## From many places in every direction, sliding along what comes: nobody leaves but through the doors.
func walls() -> void:
	shell.set_doors_open(ground, false)
	walker.setup(ground)
	var bedroom := func(p: Vector3) -> bool: return p.x > (-1.75 if p.z < 2.8 else -.27) and p.x < 3.5 and p.z > 0.0 and p.z < 3.96
	# The shared area and, as the front door opens by itself, what one reaches through it.
	var hall := func(p: Vector3) -> bool: return p.x > -7.6 and p.z < 9.65 and ((p.z > 3.05 and p.x < -.3) or (p.z > -.1 and p.x < -1.95))
	var passage := func(p: Vector3) -> bool: return p.x > -9.61 and p.x < -7.6
	var runs := 0
	for room in [[bedroom, [[2.05, 2.8], [.9, 1.3], [.15, 3.5], [-.6, 1.1], [1.95, 3.35]], false], [hall, [[-1.0, 3.6], [-3.6, 6.3], [-6.2, 7.6], [-3.2, 8.8], [-1.0, 6.0], [-4.3, 2.95], [-6.8, 1.2], [-2.2, 1.5], [-6.0, 4.6]], true], [passage, [[-8.6, 4.6], [-8.7, 1.0], [-8.6, .4]], false]]:
		for from: Array in room[1]:
			for k in 16:
				walker.place(there(from[0], from[1]))
				check(stuck_in() == "", "%s lies in %s" % [from, stuck_in()])
				runs += 1
				var yaw := (k+.3)*TAU/16.0
				for i in 100:
					walker.step(DT, Vector2(0, 1), yaw, 2.4)
					var p := here()
					var block := stuck_in()
					if block:
						check(false, "from %s it gets into %s at %s" % [from, block, p])
						break
					if room[0].call(p): continue
					# Through the front door, in its width, is no wall.
					if p.z > 4.36 and p.z < 5.24 and p.x > -7.8 and p.x < -7.4: break
					# The passage has an end, and lies open to the yard before the house.
					if room[0] == passage and p.z < -.1 and p.x > -9.7: break
					check(false, "from %s towards %.0f it gets out at %s" % [from, rad_to_deg(yaw), p])
					break
	print("walls: %d runs against them" % runs)


func host() -> void:
	var body: MeshInstance3D = place.get_node_or_null("Host")
	check(body != null and body.mesh != null, "nobody is at the desk")
	if body == null: return
	check(body.position.distance_to(back*shell.anchors.host) < .01, "the host stands at %s" % body.position)
	# His front looks back to the bedroom's door, and nothing higher than the desk is between.
	var door: Vector3 = back*shell.anchors.door
	var way_ := Vector2(door.x-body.position.x, door.z-body.position.z)
	check(way_.angle_to(Vector2(-body.basis.z.x, -body.basis.z.z)) < deg_to_rad(40) and way_.angle_to(Vector2(-body.basis.z.x, -body.basis.z.z)) > deg_to_rad(-40), "he does not face the bedroom's door")
	# One steps out towards -x: what is on the right has a smaller z.
	check(door.x-body.position.x > 3.0 and door.z-body.position.z > .5, "he is not on the right as the door opens")
	check((back*shell.anchors.kitchen).z > door.z+1.0 and (back*shell.anchors.living).z < door.z, "kitchen and living room have changed sides")
	var skin: ShaderMaterial = body.material_override
	place.get_node("Hall").visible = true
	var far := Vector3(2.0, 1.5, .5)
	for i in 60: place._mind_host(far, DT)
	var down: Vector2 = skin.get_shader_parameter("gaze")
	check(down.y < -.3 and absf(down.x) < .05, "left alone he looks %s" % down)
	var row: float = skin.get_shader_parameter("row")
	place._mind_host(far, DT)
	check(skin.get_shader_parameter("row") != row, "his hands do not move")
	place.host_look(shell.frame*Vector3(-3.6, 1.6, 4.4), true)
	for i in 60: place._mind_host(far, DT)
	var up: Vector2 = skin.get_shader_parameter("gaze")
	check(up.y > -.15 and up.x < -.25 and up.x > -.9, "asked to, he looks %s" % up)
	place.host_look(Vector3.ZERO, false)
	for i in 90: place._mind_host(far, DT)
	check(skin.get_shader_parameter("gaze").y < -.3, "he does not go back to his work")
	for i in 60: place._mind_host(Vector3(-4.4, 1.57, 3.2), DT)
	check(skin.get_shader_parameter("gaze").y > -.2, "he does not look at who stands before him")
	print("host: he works, looks up and goes on")


func car() -> void:
	var bay: Vector3 = shell.anchors.bay
	var yaw: float = shell.turn("bay")
	var half := Vector2(CAR.width, CAR.length)*.5
	var pose := Transform3D(Basis(Vector3.UP, yaw), Vector3(bay.x, 0, bay.z))
	var ahead := -pose.basis.z
	var right := pose.basis.x
	check(ground.body_clear(pose, half), "something stands in the bay")
	check(absf(ground.base(bay.x, bay.z)-bay.y) < .05, "the bay hangs %.2f m over the street" % (bay.y-ground.base(bay.x, bay.z)))
	# The kerb runs along its right side, a hand or two from the wheels: there the ground steps up.
	for s in [-1.45, 0.0, 1.45]:
		var edge := INF
		var o := .8
		while o < 2.2 and edge == INF:
			var a := pose*Vector3(o, 0, s)
			var b := pose*Vector3(o+.3, 0, s)
			if ground.base(b.x, b.z)-ground.base(a.x, a.z) > .06: edge = o+.15
			o += .05
		check(edge > half.x-.1 and edge < half.x+.75, "%.1f m from its middle the kerb is %.2f m from the side of the car" % [s, edge-half.x])
	# In the direction of its lane, and nobody who keeps to the lane touches it.
	var near: Dictionary = net.nearest(bay, ahead, 12.0)
	check(not near.is_empty(), "no lane goes its way past the bay")
	if near.is_empty(): return
	var way_: Vector3 = net.way(near.lane, near.s)
	var beside := (bay-net.point(near.lane, near.s)).dot(right)
	check(ahead.angle_to(way_) < deg_to_rad(15), "it stands %.0f degrees across its lane" % rad_to_deg(ahead.angle_to(way_)))
	check(beside-half.x > .96+.25, "traffic passes %.2f m from it" % (beside-half.x-.96))
	# And out, by itself, among others.
	var traffic := Traffic.new()
	traffic.setup(net, 3)
	var driver := Driver.new()
	driver.setup(ground, traffic, {}, CAR)
	driver.place(bay, yaw)
	var goal: Vector3 = net.point(near.lane, near.s)+ahead*90.0
	check(driver.go(goal), "no way out of the bay")
	traffic.fill(40, [Traffic.kind({"length": 4.6, "width": 1.85})])
	var seconds := 0.0
	var gone := 0.0
	while seconds < 75.0 and gone < 30.0 and driver.driving_itself():
		driver.step(DT)
		traffic.step(DT, driver.seen())
		seconds += DT
		gone = Vector2(driver.pose.origin.x-bay.x, driver.pose.origin.z-bay.z).length()
		if not ground.body_clear(driver.pose, half*.94):
			check(false, "pulling out it touches something at %s" % [back*driver.pose.origin])
			break
	check(gone >= 30.0, "after %.0f s it is %.1f m out of its bay" % [seconds, gone])
	driver.release()
	# At the wheel: full lock to the left and a little pedal bring it into the lane without the kerb.
	driver.place(bay, yaw)
	var far := 0.0
	for i in 240:
		driver.step(DT, .25, -1.0 if far < 5.0 else (.6 if far < 9.0 else 0.0))
		far = Vector2(driver.pose.origin.x-bay.x, driver.pose.origin.z-bay.z).length()
		if far > 11.0: break
	check(far > 11.0 or Vector2(driver.pose.origin.x-bay.x, driver.pose.origin.z-bay.z).length() > 11.0, "by hand it gets only %.1f m" % far)
	print("car: %.2f m beside its lane, 30 m away after %.0f s" % [beside, seconds])

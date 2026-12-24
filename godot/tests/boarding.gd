extends SceneTree
const Game = preload("res://game.gd")
const People = preload("res://people.gd")
const DT := 1.0/60
var g := Game.new()
var people := People.new()
var door := TriangleMesh.new()
# What faces the seat. A sleeve may brush its padding for a moment.
var lining := TriangleMesh.new()
var brushed := 0
var roof := TriangleMesh.new()
# The fixed side of the car behind the driver's door.
var flank := TriangleMesh.new()
# The padded top of the sill. Someone sitting sideways, one foot on the road,
# rests a calf against it.
var sill := TriangleMesh.new()
var resting := 0
const CarRig := preload("res://tests/car_rig.gd")
var scenery: Node3D
var driver_door: MeshInstance3D
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error(label)


func geometry():
	scenery = CarRig.build(root, g.car)
	driver_door = scenery.bodywork.parts["door-fl"][0]
	door = CarRig.solid(scenery, "door-fl", ["paint", "black", "trim", "tint", "pane-l"])
	lining = CarRig.solid(scenery, "door-fl", ["in-dash", "in-low", "in-leather", "in-white", "in-fabric", "in-mesh"])
	roof = CarRig.solid(scenery, "body", ["roof"])
	var side := PackedVector3Array()
	var step := PackedVector3Array()
	for part in scenery.bodywork.parts:
		if part == "door-fl" or part == "seat": continue
		var faces := CarRig.faces(scenery, part)
		for i in range(0,faces.size(),3):
			var mid := (faces[i]+faces[i+1]+faces[i+2])/3
			if mid.x < -0.8 and mid.z > 0.1 and mid.z < 1.3 and mid.y > 0.3 and mid.y < 1.3:
				(step if part == "cabin" and mid.y < 0.45 else side).append_array(faces.slice(i,i+3))
	assert(sill.create_from_faces(step))
	assert(flank.create_from_faces(side))


func sync():
	g.refresh()
	people.update_people(g,DT)
	scenery.animate(g, DT)


func joint(rig: Skeleton3D, part: String) -> Vector3:
	return g.car.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("Bip01_"+part)).origin))


# Weight-bearing shoes must not slide, the crown must clear the roof and
# each working hand must be on the part it moves. The contact times and the
# points on the door come from the same data the clips are baked from.
var planted := {}
var slide := 0.0
var held := {}


func contact(rig: Skeleton3D):
	var way: String = "enter" if g.boarding.enter else "exit"
	var facts: Dictionary = g.board_clip.contact[way]
	var t: float = g.boarding.fraction * g.boarding.clip.duration
	for side in ["L","R"]:
		var ball := joint(rig,side+"_Toe0")
		for i in facts.feet[side].size():
			var span: Array = facts.feet[side][i]
			if t < span[0] + .02 or t > span[1] - .02: continue
			var key: String = side + str(i)
			if not planted.has(key): planted[key] = ball
			var moved: Vector3 = ball - planted[key]
			slide = maxf(slide, Vector2(moved.x,moved.z).length())
	for row in facts.left:
		if t < row.t[1] or t > row.t[2]: continue
		var p: Array = g.board_clip.points[row.at]
		var part: Vector3 = driver_door.transform * Vector3(p[0],p[1],p[2])
		var tip := joint(rig,"L_Finger22")
		var got: Array = held.get_or_add(way+" "+row.at,[0,0,0.0,0.0])
		got[0] += 1
		got[1] += int(tip.distance_to(part) < .06)
		if tip.distance_to(part) > got[2]:
			got[2] = tip.distance_to(part)
			got[3] = t


# How far into the padding an edge of skin lies: the shortest way out of it.
var pressed := {"lining": 0.0, "sill": 0.0}
func depth(a: Vector3, b: Vector3, pad: TriangleMesh, out: Vector3, part: String):
	var far := 0.005
	while far < 0.2 and pad.intersect_segment(a + out * far, b + out * far): far += 0.005
	pressed[part] = maxf(pressed[part], far)


func measure(rig: Skeleton3D) -> float:
	# Test skinned triangle edges against the actual rendered hinge transform.
	var inverse := driver_door.transform.affine_inverse()
	var clearance := INF
	var cup: Node3D = people.player.cup
	if cup.visible:
		var frame := inverse*g.car.global_transform.affine_inverse()*cup.global_transform
		for j in 10:
			var off := Vector3(0.042,0,0).rotated(Vector3.UP,TAU*j/10)
			if door.intersect_segment(frame*(off+Vector3.UP*.091),frame*(off-Vector3.UP*.076)):
				check(false, "cup crosses door at " + str(g.boarding.fraction))
				break
	for mesh in rig.find_children("*","MeshInstance3D",true,false):
		var skin: Skin = mesh.skin
		var binds: Array[Transform3D] = []
		var car_frame := g.car.global_transform.affine_inverse()*rig.global_transform
		for i in skin.get_bind_count():
			var idx := skin.get_bind_bone(i)
			if idx < 0: idx = rig.find_bone(skin.get_bind_name(i))
			binds.append(car_frame*rig.get_bone_global_pose(idx)*skin.get_bind_pose(i))
		var surface = mesh.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var weights = surface[Mesh.ARRAY_WEIGHTS]
		var bones = surface[Mesh.ARRAY_BONES]
		var near := PackedByteArray()
		near.resize(points.size())
		for i in points.size():
			var p := Vector3.ZERO
			for j in 4:
				p += (binds[bones[i*4+j]]*points[i])*weights[i*4+j]
			if p.y > 1.15 and p.x > -0.92:
				var hit := roof.intersect_segment(Vector3(p.x,2,p.z),Vector3(p.x,1.15,p.z))
				if hit:
					# Below the shell this is headroom. Above it the point is
					# outside the car, and only a real crossing matters.
					if hit.position.y >= p.y: clearance = minf(clearance,hit.position.y-p.y)
					near[i] |= 2
			if p.x > -1.2 and p.x < -0.6 and p.z > 0.05 and p.z < 1.4 and p.y > 0.25 and p.y < 1.35:
				near[i] |= 4
			p = inverse*p
			points[i] = p
			if p.x > -1.12 and p.x < -0.65 and p.z < 0.33 and p.z > -1.13 and p.y < 1.61 and p.y > 0.21:
				near[i] |= 1
		var indices = surface[Mesh.ARRAY_INDEX]
		var brushing := false
		var leaning := false
		for i in range(0,indices.size(),3):
			for j in 3:
				var a: int = indices[i+j]
				if not near[a]: continue
				var b: int = indices[i+(j+1)%3]
				if near[a] & 2 and roof.intersect_segment(driver_door.transform*points[a],driver_door.transform*points[b]):
					check(false, "skin crosses roof at " + str(g.boarding.fraction))
					return clearance
				if near[a] & 4 and flank.intersect_segment(driver_door.transform*points[a],driver_door.transform*points[b]):
					check(false, "skin crosses the car side at " + str(g.boarding.fraction))
					return clearance
				if near[a] & 4 and sill.intersect_segment(driver_door.transform*points[a],driver_door.transform*points[b]):
					leaning = true
					depth(driver_door.transform*points[a],driver_door.transform*points[b],sill,Vector3.UP,"sill")
				if not near[a] & 1: continue
				if door.intersect_segment(points[a],points[b]):
					check(false, "skin crosses door at " + str(g.boarding.fraction))
					return clearance
				if lining.intersect_segment(points[a],points[b]):
					brushing = true
					depth(points[a],points[b],lining,Vector3.RIGHT,"lining")
		brushed += int(brushing)
		resting += int(leaning)
	return clearance


func film(enter: bool):
	var before := g.camera.transform
	var rig := people.player.root.find_child("Skeleton3D",true,false) as Skeleton3D
	var hips := joint(rig,"Pelvis")
	var head := joint(rig,"Head")
	var cup: Vector3 = people.player.cup.global_position
	var parked := g.car.transform
	g.press(KEY_F)
	check(g.boarding != null and g.driving == enter, "F " + g.toast)
	if not g.boarding: return
	check(before.is_equal_approx(g.camera.transform), "camera cut on F")
	var peak := 0.0
	var boom := 0.0
	var reach := 0.0
	var room := INF
	var n := 0
	var hands := [joint(rig,"L_Hand"),joint(rig,"R_Hand")]
	var max_wrist := 0.0
	var sips := g.sips
	var fast := []
	var rotation := 0.0
	var opened := false
	planted = {}
	slide = 0.0
	held = {}
	# Where one clip takes over from another the body must not jump, even by
	# less than it may travel in a frame of a real step.
	var seam := 0.0
	var clip_name: String = people.player.anim.current_animation
	while g.boarding and n < 720:
		if n > 0: g.step(DT)
		sync()
		for side in 2:
			var wrist := joint(rig,"L_Hand" if not side else "R_Hand")
			if wrist.distance_to(hands[side]) > max_wrist:
				max_wrist = wrist.distance_to(hands[side])
				if g.boarding: fast = [side,g.boarding.fraction*g.boarding.clip.duration]
			hands[side] = wrist
		var h := joint(rig,"Head")
		var p := joint(rig,"Pelvis")
		var moved := maxf(head.distance_to(h),hips.distance_to(p))
		peak = maxf(peak,moved)
		if people.player.anim.current_animation != clip_name:
			clip_name = people.player.anim.current_animation
			seam = maxf(seam,moved)
		boom = maxf(boom,before.origin.distance_to(g.camera.position))
		reach = maxf(reach,cup.distance_to(people.player.cup.global_position))
		cup = people.player.cup.global_position
		rotation = maxf(rotation, before.basis.get_rotation_quaternion().angle_to(g.camera.quaternion))
		before = g.camera.transform
		hips = p
		head = h
		if g.boarding:
			if g.boarding.approaching:
				check(g.clear_foot(g.boarding.point) and g.boarding.opening == 0, "approach")
			elif g.boarding.fraction < 1:
				opened = opened or driver_door.rotation.y < -1.1
				room = minf(room, measure(rig))
				if g.boarding.elapsed >= g.boarding.span + (g.boarding.ALIGN if enter else 0.0):
					contact(rig)
		if (enter and not g.boarding) or (not enter and n == 0):
			check(p.y > 0.52 and p.y < 0.68 and absf(p.z - 0.083) < 0.05, "cushion")
		check(g.sips == sips and people.player.cup.visible == (sips > 0), "cup ownership")
		n += 1
	print(g.character," ",g.station," enter ",enter," frames ",n," peak ",peak," boom ",boom," cup ",reach," roof ",room, " wrist ",max_wrist,fast," rotation ",rotation," seam ",seam," slide ",slide," hands ",held," brushed ",brushed," resting ",resting," pressed ",pressed)
	check(slide < 0.012, "a planted shoe slides")
	check(brushed <= 10, "an arm in the door's lining for %d frames" % brushed)
	for part in pressed:
		check(pressed[part] <= 0.03, "pressed %.0f mm into the %s" % [pressed[part] * 1000, part])
		pressed[part] = 0.0
	brushed = 0
	check(resting <= 24, "a leg in the sill for %d frames" % resting)
	resting = 0
	check(held.size() == 2, "the left hand never works the door")
	for part in held:
		check(held[part][1] > 0.8 * held[part][0], "the hand misses the " + part)
	check(opened and n > 150 and is_finite(room) and room > 0, "roof or incomplete motion")
	check(peak < 0.06 and max_wrist < 0.15 and (not sips or reach < 0.10), "body jump")
	check(seam < 0.035, "the body jumps between clips")
	check(boom < 0.34 and rotation < 0.22, "camera jump")
	check(not g.boarding and g.car.transform == parked,"stuck")
	check(driver_door.transform.is_equal_approx(Transform3D.IDENTITY), "door did not latch")


func run():
	g.autosave = false
	g.save_base = "user://boarding-"+str(OS.get_process_id())
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	root.add_child(people)
	people.setup(g)
	geometry()
	var args := OS.get_cmdline_user_args()
	for key in ["pf","pm"]:
		# One character each, so two processes can share the work.
		if args.has("--pf") and key != "pf" or args.has("--pm") and key != "pm": continue
		g.character = key
		for preset in [1,4]:
			g.preset(preset)
			g.driving = true
			g.view = 1
			g.sips = 2
			sync()
			film(false)
			g.feet = g.car.transform * Vector3(-2.65,0,1.73)
			g.feet.y = g.road.floor_y(g.feet,g.station)
			g.facing = g.car.rotation.y-0.55
			g.yaw = g.facing
			sync()
			film(true)
			if preset==1:
				g.sips = 0
				sync()
				film(false)
	controls()
	quit(1 if failed else 0)


func controls():
	g.preset(1)
	var parked := g.car.transform
	var blocker := g.traffic[0]
	blocker.visible = true
	blocker.transform = parked.translated_local(Vector3(-2.5,0,0))
	g.press(KEY_F)
	check(g.driving and not g.boarding, "blocked door")
	g.flow.reset(g)
	g.sips = 2
	g.press(KEY_F)
	g.step(0.4)
	g.press(KEY_ESCAPE)
	g.step(0.2)
	check(g.boarding and g.boarding.elapsed == 0.4, "pause")
	g.press(KEY_ESCAPE)
	g.press(KEY_F)
	g.press(KEY_4)
	check(not g.driving and not g.sip_time, "duplicate input")
	check(g.save_trip() and g.load_trip(), "save during exit")
	check(not g.boarding and not g.driving and g.sips == 2, "exit restore")
	g.charging = true
	g.press(KEY_F)
	check(not g.boarding and not g.driving, "charge lock")
	g.charging = false
	g.feet = parked * Vector3(1.55, 0, 0.6)
	g.view = 1
	g.refresh()
	g.press(KEY_F)
	check(g.boarding and g.boarding.path.size() >= 3, "route around bumper")
	if g.boarding:
		while g.boarding.approaching:
			check(g.clear_foot(g.boarding.point) and not g.boarding.opening, "bumper contact")
			g.step(DT)
			g.refresh()
			check(g.camera.transform.is_finite(), "approach camera")
	g.press(KEY_G)
	g.step(DT)
	check(g.boarding and g.assist and g.car.transform == parked, "early departure")
	g.step(DT,1)
	check(not g.boarding and not g.assist and g.driving and g.speed > 0, "manual takeover")
	g.speed = 0
	g.press(KEY_F)
	g.step(DT,1)
	check(not g.boarding and not g.driving and g.walking, "walk skip")
	g.press(KEY_F)
	check(g.boarding and g.save_trip() and g.load_trip(), "save during entry")
	check(not g.boarding and g.cupholder and g.sips == 2, "entry restore")
	DirAccess.remove_absolute(g.save_base + ".manual")
	g.press(KEY_F)
	g.preset(1)
	check(not g.boarding and g.driver_view, "preset")
	# Original v1 could save the pending jump before the first walking tick.
	g.vertical = 3.8
	check(g.save_trip() and g.load_trip(), "old seated jump save")
	check(g.vertical == 0 and g.lift == 0, "no jump while seated")
	g.press(KEY_F)
	check(not g.driving and g.boarding != null, "exit after old jump save")
	g.preset(1)
	old_rail_save()


# The earlier exit checked only the landing. Beside a guard rail the door swing
# does not fit, but a v1 trip already on foot must still reach its car. Malibu has
# no rail since its road has its true width, so this one is only here.
func old_rail_save():
	g.flow.density = 0
	g.flow.place(g)
	g.station = 15110.0
	for i in 40: g.route.samples[i][5] = 1
	g.car.transform = g.road.pose(g.station, 1.33 - g.road.rail, 1)
	g.heading = g.car.rotation.y
	var landing: Vector3 = g.Road.local_point(g.car.transform, g.route.vehicle.landing)
	check(g.clear_foot(landing) and not g.door_clear(landing), "rail fixture")
	g.press(KEY_F)
	check(g.driving and not g.boarding, "exit needs door room")
	g.driving = false
	g.feet = landing
	g.foot_s = g.station
	g.sips = 2
	g.cash = 4321
	check(g.save_trip() and g.load_trip(), "rail save")
	DirAccess.remove_absolute(g.save_base + ".manual")
	var parked := g.car.transform
	g.press(KEY_F)
	check(g.driving and not g.boarding, "old trip locked out")
	check(g.car.transform == parked and g.sips == 2 and g.cash == 4321, "old trip changed")
	g.feet = g.car.transform * Vector3(-6, 0, 0.36)
	g.driving = false
	g.press(KEY_F)
	check(not g.driving and not g.boarding, "distant entry")

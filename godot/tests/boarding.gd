extends SceneTree
const Game = preload("res://game.gd")
const People = preload("res://people.gd")
const DT := 1.0/60
var g := Game.new()
var people := People.new()
var door := TriangleMesh.new()
var roof := TriangleMesh.new()
var scenery := preload("res://scenery.gd").new()
var driver_door: MeshInstance3D
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok and not failed:
		failed = true
		push_error(label)


func geometry():
	root.add_child(scenery)
	var world = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var bytes := FileAccess.get_file_as_bytes("res://data/vehicle.glb.bin")
	assert(doc.append_from_buffer(bytes,"",state) == OK)
	var vehicle := doc.generate_scene(state)
	scenery.world = world
	g.car.add_child(vehicle)
	var panel := PackedVector3Array()
	var glass := PackedVector3Array()
	for mesh in vehicle.find_children("*","MeshInstance3D",true,false):
		var part = world.rig.get(str(mesh.name).get_slice("_",0))
		if not part: continue
		if part.role == "door" and part.angle < 0:
			scenery.register_part(mesh)
			driver_door = mesh
			panel.append_array(mesh.mesh.get_faces())
		if part.role == "roof":
			glass.append_array(mesh.mesh.get_faces())
	assert(door.create_from_faces(panel) and roof.create_from_faces(glass))


func sync():
	g.refresh()
	people.update_people(g,DT)
	scenery.animate(g, DT)


func joint(rig: Skeleton3D, part: String) -> Vector3:
	return g.car.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("Bip01_"+part)).origin))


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
					clearance = minf(clearance,hit.position.y-p.y)
			p = inverse*p
			points[i] = p
			if p.x > -1.12 and p.x < -0.65 and p.z < 0.33 and p.z > -1.13 and p.y < 1.61 and p.y > 0.21:
				near[i] = 1
		var indices = surface[Mesh.ARRAY_INDEX]
		for i in range(0,indices.size(),3):
			for j in 3:
				var a: int = indices[i+j]
				if not near[a]: continue
				var b: int = indices[i+(j+1)%3]
				if door.intersect_segment(points[a],points[b]):
					check(false, "skin crosses door at " + str(g.boarding.fraction))
					return clearance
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
	var rotation := 0.0
	var opened := false
	while g.boarding and n < 720:
		if n > 0: g.step(DT)
		sync()
		for side in 2:
			var wrist := joint(rig,"L_Hand" if not side else "R_Hand")
			if wrist.distance_to(hands[side]) > max_wrist:
				max_wrist = wrist.distance_to(hands[side])
			hands[side] = wrist
		var h := joint(rig,"Head")
		var p := joint(rig,"Pelvis")
		peak = maxf(peak,maxf(head.distance_to(h),hips.distance_to(p)))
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
		if (enter and not g.boarding) or (not enter and n == 0):
			check(p.y > 0.52 and p.y < 0.68 and absf(p.z - 0.083) < 0.05, "cushion")
		check(g.sips == sips and people.player.cup.visible == (sips > 0), "cup ownership")
		n += 1
	print(g.character," ",g.station," enter ",enter," frames ",n," peak ",peak," boom ",boom," cup ",reach," roof ",room, " wrist ",max_wrist," rotation ",rotation)
	check(opened and n > 150 and is_finite(room) and room > 0, "roof or incomplete motion")
	check(peak < 0.10 and max_wrist < 0.15 and (not sips or reach < 0.10), "body jump")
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
	for key in ["pf","pm"]:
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
	check(g.boarding.elapsed == 0.4, "pause")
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


# The earlier exit checked only the landing. At this rail the door swing
# does not fit, but a v1 trip already on foot must still reach its car.
func old_rail_save():
	g.flow.density = 0
	g.flow.place(g)
	g.station = 15110.0
	g.car.transform = g.road.pose(g.station, -5.25, 1)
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

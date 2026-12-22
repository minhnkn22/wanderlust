extends SceneTree
const DT := 1.0 / 60
var g := preload("res://game.gd").new()
var people := preload("res://people.gd").new()
var scenery := preload("res://scenery.gd").new()
var rim: MeshInstance3D
var pad: MeshInstance3D
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok and not failed:
		failed = true
		push_error(label)


func setup():
	g.autosave = false
	g.save_base = "user://window-" + str(OS.get_process_id())
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	root.add_child(people)
	people.setup(g)
	root.add_child(scenery)
	scenery.world = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/cabin.json"))
	scenery.world.rig.merge(data.rig)
	scenery.world.specs.merge(data.specs)
	for spec in scenery.world.specs.values(): spec.map = null
	var vehicle := scenery.model("vehicle")
	var cabin := scenery.model("cockpit")
	g.car.add_child(vehicle)
	g.car.add_child(cabin)
	scenery.setup_window(vehicle, cabin)
	for key in scenery.motion:
		var part = scenery.world.rig[key]
		for node in scenery.motion[key]:
			if part.role == "steering" and cabin.is_ancestor_of(node) and node.get_aabb().size.x > 0.37:
				rim = node
			if part.role == "door" and part.angle < 0 and node.get_child_count():
				pad = node.get_child(0)
	assert(rim and pad)


func sync():
	g.refresh()
	scenery.animate(g, DT)
	people.update_people(g, DT)
	for pane in scenery.panes:
		check(pane.visible == (g.aperture < 1), "glass visibility")
		check(is_equal_approx(pane.material_override.get_shader_parameter("aperture"), g.aperture), "glass edge")


func advance(n: int):
	for i in n:
		g.step(DT)
		check(not g.reach or g.aperture == 1, "glass crosses arm")
	sync()


func joint(rig: Skeleton3D, part: String) -> Vector3:
	return g.car.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("Bip01_" + part)).origin))


# Measure the actual imported skin near each hand against the padded ledge
# and the turned rim, independent of the three.js solver's palm targets.
func contact(rig: Skeleton3D, test_rim := true) -> Vector2:
	var left := joint(rig, "L_Hand")
	var right := joint(rig, "R_Hand")
	var ledge := (g.car.global_transform.affine_inverse() * pad.global_transform) * pad.get_aabb()
	var ring := PackedVector3Array()
	for v in rim.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if test_rim else []:
		var p: Vector3 = rim.transform * v
		if p.distance_squared_to(right) < 0.025:
			ring.append(p)
	var gap := Vector2(INF, INF)
	for mesh in rig.find_children("*","MeshInstance3D",true,false):
		if mesh in people.player.head: continue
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
		for i in points.size():
			var p := Vector3.ZERO
			for j in 4:
				p += (binds[bones[i*4+j]]*points[i])*weights[i*4+j]
			if (not test_rim or p.distance_squared_to(left) < 0.025) and p.x > ledge.position.x and p.x < ledge.end.x and p.z > ledge.position.z and p.z < ledge.end.z:
				gap.x = minf(gap.x, p.y - ledge.end.y)
			if test_rim and p.distance_squared_to(right) < 0.025:
				for v in ring:
					gap.y = minf(gap.y, p.distance_squared_to(v))
	gap.y = sqrt(gap.y)
	return gap


func run():
	setup()
	for key in ["pf", "pm"]:
		g.character = key
		g.preset(1 if key == "pf" else 4)
		g.driving = true
		g.yaw = 0
		g.sips = 2
		g.press(KEY_L)
		check(g.hour == 12 and not g.window_down, "L time")
		g.press(KEY_J)
		advance(19)
		check(g.aperture > 0.4 and g.aperture < 0.6, "half open")
		g.press(KEY_J)
		advance(20)
		check(g.aperture == 0, "reversed")
		g.press(KEY_K)
		advance(80)
		check(g.reach == 1 and g.driver_view, "arm")
		var rig := people.player.root.find_child("Skeleton3D", true, false) as Skeleton3D
		for pose in ["sill", "lean"]:
			if pose == "lean":
				g.press(KEY_L, true)
				advance(38)
				check(absf(g.hour - 12) < 0.1 and g.lean == 1 and g.car.to_local(g.camera.position).x < -1.1, "lean camera")
			for steering in [-0.4, 0.0, 0.4]:
				g.wheel_angle = steering
				sync()
				var gap := contact(rig)
				print(key, " ", pose, " steer ", steering, " gaps ", gap, " wrists ", joint(rig,"L_Hand"), " ", joint(rig,"R_Hand"), " hip ", joint(rig,"Pelvis"), " eye ", joint(rig,"LEye"))
				check(absf(gap.x) < 0.005 and gap.y < 0.004, "missing hand contact")
		g.wheel_angle = 0
		sync()
		var cup: Vector3 = people.player.cup.global_position
		var last := [joint(rig,"R_Hand"), joint(rig,"L_Hand"), joint(rig,"LEye")]
		var peak := 0.0
		var skin := INF
		g.press(KEY_J)
		for i in 70:
			g.step(DT)
			sync()
			check(cup.distance_to(people.player.cup.global_position) < 0.001, "cup moved")
			var joints := [joint(rig,"R_Hand"), joint(rig,"L_Hand"), joint(rig,"LEye")]
			for j in joints.size():
				peak = maxf(peak, last[j].distance_to(joints[j]))
			last = joints
			skin = minf(skin, contact(rig, false).x)
		print(key, " peak wrist/eye step ", peak, " lower skin ", skin)
		check(peak < 0.08 and skin > -0.01, "reach continuity")
		check(g.reach == 0 and g.aperture > 0.95, "close sequence")
		advance(45)
		check(g.aperture == 0, "closed")
		interactions()
	DirAccess.remove_absolute(g.save_base + ".manual")
	quit(int(failed))


func interactions():
	g.press(KEY_L, true)
	advance(60)
	var reached := g.reach
	g.press(KEY_ESCAPE)
	g.press(KEY_J)
	advance(15)
	check(g.reach == reached and g.window_down, "pause")
	g.press(KEY_ESCAPE)
	check(g.save_trip() and g.load_trip() and g.lean == 1, "lean restore")
	# Mouse dx is subtracted. Check both sides of the rearward turn.
	g.look(-2.5, 0.1)
	sync()
	var outward := g.car.transform.affine_inverse() * g.camera.transform
	check(is_equal_approx(g.yaw, 2.5) and outward.basis.z.x > 0 and outward.basis.z.z < -0.95, "look out and back")
	check(g.camera.transform.is_finite() and g.car.to_local(g.camera.position).x < -1.1, "outside eye")
	g.look(2.5, -0.1)
	g.look(2.5, 0.1)
	sync()
	var inward := g.car.transform.affine_inverse() * g.camera.transform
	check(is_equal_approx(g.yaw, -2.5) and inward.basis.z.x < -0.9 and inward.basis.z.z < -0.3, "look into cabin")
	check(inward.is_finite() and inward.origin.x > -0.91 and inward.origin.x < -0.81 and inward.origin.y > 1.44, "eye over shoulder")
	g.press(KEY_C)
	sync()
	check(not g.driver_view and people.player.head[0].visible, "external camera")
	g.press(KEY_4)
	advance(74)
	check(g.sip_time > 0 and g.reach == 0 and people.player.anim.current_animation == "DriveSip", "sip")
	advance(ceili(g.sip_time / DT) + 80)
	check(g.sips == 1 and g.lean == 1, "cup and lean resume")
	g.press(KEY_F)
	g.press(KEY_J)
	advance(18)
	check(g.boarding and g.boarding.opening == 0 and g.aperture == 1, "exit retract")
	advance(330)
	g.press(KEY_K)
	g.press(KEY_L, true)
	check(not g.driving and not g.boarding and g.reach == 0 and g.rest == 0, "on foot")
	g.press(KEY_F)
	advance(480)
	check(g.driving and not g.boarding and g.sips == 1 and g.aperture == 1, "return")
	var old := g.snapshot()
	old.erase("window_rest")
	for down in [true, false]:
		if not down: old.erase("aperture")
		var file := FileAccess.open(g.save_base + ".manual", FileAccess.WRITE)
		file.store_var(old)
		file.close()
		check(g.load_trip() and g.window_down == down and g.reach == 0 and g.sips == 1, "legacy v1")
	g.press(KEY_K)
	advance(70)
	g.press(KEY_K)
	advance(40)
	check(g.reach == 0 and g.aperture == 1, "arm in")
	g.press(KEY_L, true)
	advance(80)
	g.press(KEY_L, true)
	advance(40)
	check(g.reach == 1 and g.aperture == 1, "lean to sill")
	g.preset(1)
	check(g.reach == 0 and g.aperture == 0, "preset")
	g.preset(3)
	g.press(KEY_G)
	g.press(KEY_L, true)
	advance(120)
	check(g.assist and g.speed > 0 and g.lean == 1, "lean under assist")
	g.step(DT, 1, 1)
	sync()
	check(not g.assist and g.wheel_angle < 0 and g.lean == 1, "manual takeover")
	g.press(KEY_F)
	check(not g.boarding and g.lean == 1, "moving exit refused")
	print(g.character, " window, pause, legacy saves, cup, boarding and manual takeover at ", g.speed, " m/s")

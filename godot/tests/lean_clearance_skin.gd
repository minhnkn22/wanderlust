extends "window.gd"

# Weld UV seams before finding the open border of the shirt. Follow its
# vertices through the imported skin, independent of the camera fit.
func shirt(rig: Skeleton3D) -> Dictionary:
	for mesh in rig.find_children("*", "MeshInstance3D", true, false):
		if mesh in people.player.head: continue
		assert(mesh.is_visible_in_tree())
		var a = mesh.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var triangles: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var weld := {}
		var edges := {}
		for i in points.size():
			weld[points[i]] = i
		for i in triangles.size():
			var v: int = weld[points[triangles[i]]]
			var w: int = weld[points[triangles[i - 2 if i % 3 == 2 else i + 1]]]
			var edge := Vector2i(mini(v, w), maxi(v, w))
			edges[edge] = edges.get(edge, 0) + 1
		var border := {}
		for edge in edges:
			if edges[edge] == 1:
				border[edge.x] = true
				border[edge.y] = true
		var data := {"skin": mesh.skin, "arrays": a, "indices": border.keys()}
		var seated := vertices(data, rig)
		var collar := []
		for i in seated.size():
			if seated[i].y > 1.04:
				collar.append(data.indices[i])
		check(collar.size() >= 24, "Missing shirt opening")
		data.indices = collar
		return data
	assert(false)
	return {}


func vertices(data: Dictionary, rig: Skeleton3D) -> PackedVector3Array:
	var skin: Skin = data.skin
	var frame := g.car.global_transform.affine_inverse() * rig.global_transform
	var binds: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var idx := skin.get_bind_bone(i)
		if idx < 0: idx = rig.find_bone(skin.get_bind_name(i))
		binds.append(frame * rig.get_bone_global_pose(idx) * skin.get_bind_pose(i))
	var a: Array = data.arrays
	var result := PackedVector3Array()
	for i in data.indices:
		var p := Vector3.ZERO
		for j in range(4 * i, 4 * i + 4):
			p += (binds[a[Mesh.ARRAY_BONES][j]] * a[Mesh.ARRAY_VERTEX][i]) * a[Mesh.ARRAY_WEIGHTS][j]
		result.append(p)
	return result


func clear(collar: PackedVector3Array) -> bool:
	for v in collar:
		if g.camera.is_position_in_frustum(g.car.to_global(v)): return false
	return true


func sweep(rig: Skeleton3D, skin: Dictionary):
	var peak := 0.0
	var pitch_peak := 0.0
	var samples := 0
	g.reach = 2
	for wheel in [-0.4, 0.0, 0.4]:
		g.wheel_angle = wheel
		people.update_people(g, 0)
		var collar := vertices(skin, rig)
		var above := {}
		g.yaw = -2.1
		g.pitch = 0.1
		g.refresh()
		check(clear(collar), "Wet inward fixture " + g.character)
		for index in range(-25, 26):
			g.pitch = index * 0.05
			var start: Transform3D
			var prior: Vector3
			for angle in range(-180, 181, 3):
				g.yaw = deg_to_rad(angle)
				g.refresh()
				if above.has(angle):
					pitch_peak = maxf(pitch_peak, g.camera.position.distance_to(above[angle]))
				above[angle] = g.camera.position
				if angle == -180: start = g.camera.transform
				else: peak = maxf(peak, prior.distance_to(g.camera.position))
				prior = g.camera.position
				check(clear(collar), "Collar at %s %s %s" % [g.character, angle, g.pitch])
				samples += 1
			check(g.camera.transform.is_equal_approx(start), "Yaw wrap")
	check(peak < 0.05 and pitch_peak < 0.05, "Turn jumped")
	print(g.character, " border=", skin.indices.size(), " poses=", samples,
		" peak 3 degree step=", peak, " peak 0.05 rad pitch step=", pitch_peak)


func withdrawal(rig: Skeleton3D, skin: Dictionary, exit_car: bool):
	g.wheel_angle = 0
	g.window_down = true
	g.rest = g.Rest.LEAN
	g.reach = 2
	g.aperture = 1
	g.yaw = -2.1
	g.pitch = -0.65 if exit_car else 0.1
	g.refresh()
	var prior := g.camera.transform
	g.press(KEY_F if exit_car else KEY_J)
	var peak := 0.0
	for i in 70:
		g.step(DT)
		g.refresh()
		people.update_people(g, DT)
		check(clear(vertices(skin, rig)), "Collar during withdrawal at %s" % i)
		peak = maxf(peak, prior.origin.distance_to(g.camera.position))
		prior = g.camera.transform
	check(g.reach == 0 and peak < 0.08 and g.driving != exit_car, "Withdrawal")
	print(g.character, " exit=", exit_car, " peak withdrawal step=", peak)


func run():
	g.autosave = false
	scenery.free()
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	assert(g.capture)
	root.add_child(people)
	people.setup(g)
	for key in ["pf", "pm"]:
		g.character = key
		g.preset(1 if key == "pf" else 4)
		g.driving = true
		g.view = 1
		g.aperture = 1
		g.reach = 1
		people.update_people(g, 0)
		var rig := people.player.root.find_child("Skeleton3D", true, false) as Skeleton3D
		var skin := shirt(rig)
		sweep(rig, skin)
		withdrawal(rig, skin, false)
		withdrawal(rig, skin, true)
	quit(int(failed))

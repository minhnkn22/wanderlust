extends SceneTree
const DT := 1.0 / 60
var g := preload("res://game.gd").new()
var rig := preload("res://mirrors.gd").new()
var lenses := []
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok and not failed:
		failed = true
		push_error(label)


func sample(expected: float, cut := false, capture := true, dt := DT) -> int:
	g.refresh()
	# Headless viewports do not draw. Clear their cached requests between ticks.
	for v in rig.views:
		v.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	rig.update(g, g.driver_view, dt, cut, capture)
	var count := 0
	for i in rig.views.size():
		var v = rig.views[i]
		if v.viewport.render_target_update_mode != SubViewport.UPDATE_ONCE:
			continue
		count += 1
		var lens = lenses[i]
		var local: Transform3D = g.car.global_transform.affine_inverse() * v.camera.global_transform
		var ray := -local.basis.z
		var pitch := deg_to_rad(lens.tilt) - (expected if lens.yaw != 0 else 0.0)
		check(absf(asin(ray.y) - pitch) < 0.00001, "Pitch %s at %s" % [ray, expected])
		check(absf(atan2(ray.x, ray.z) - deg_to_rad(lens.yaw)) < 0.00001, "Yaw")
		check(local.origin.distance_to(g.Road.vector(lens.center)) < 0.001, "Mount moved")
	if capture and g.driver_view:
		check(count == 3, "Missing capture lens")
	return count


func run():
	if not OS.get_cmdline_user_args().has("--capture-trial"):
		quit(1)
		return
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	check(g.capture and g.mirror_dip and not g.snapshot().has("mirror_dip"), "Default and v1")
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/cabin.json"))
	for item in data.rig.values():
		if item.role == "mirror":
			lenses.push_front(item.lens)
	for lens in lenses:
		var vp := SubViewport.new()
		root.add_child(vp)
		var camera := Camera3D.new()
		vp.add_child(camera)
		rig.add(vp, camera, lens)
	check(lenses.size() == 3 and rig.views.filter(func(v): return v.side).size() == 2, "Rig")
	for site in [1, 4]:
		g.preset(site)
		g.driving = true
		g.view = 1
		g.yaw = 0
		check(sample(0, true, false) == 3, "Site cut")
		g.press(KEY_X)
		for tick in range(1, 13):
			sample(0.215 * (1 - exp(-8 * tick * DT)))
		g.press(KEY_ESCAPE)
		g.press(KEY_I)
		g.hud.display(g)
		check(g.mirror_dip and g.gear == "R" and "Tilt side mirrors" in g.hud.sheet.text, "Pause")
		g.press(KEY_ESCAPE)
		var before := g.snapshot()
		g.press(KEY_I)
		check(not g.mirror_dip and g.snapshot() == before and g.gear == "R", "Opt out")
		sample(0.215 * (1 - exp(-1.6)) * exp(-2.0), false, true, 0.25)
		sample(0, true)
		g.press(KEY_I)
		check(sample(0.215, true, false) == 3, "Reverse cut")
		g.press(KEY_X)
		sample(0.215 * exp(-8 * DT))
		sample(0, true)
		var draws := 0
		for tick in range(1, 13):
			g.step(DT, -1, -1 if site == 1 else 1)
			var count := sample(0.215 * (1 - exp(-8 * tick * DT)), false, false)
			check(count <= 1, "Refresh budget")
			draws += count
		check(draws > 0 and g.gear == "R" and g.speed < -0.05, "Backing")
		g.press(KEY_C)
		for tick in 16:
			g.step(DT, 1)
			check(sample(0, false, false) == 0, "Exterior")
		check(g.gear == "D" and g.speed > 0.05, "Forward")
		for i in 3: g.press(KEY_C)
		check(sample(0, false, false) == 3, "Cockpit return")
		g.press(KEY_G)
		g.step(DT)
		check(g.assist and g.gear == "D", "Assist")
		sample(0)
		print("Site ", site, " · moving reverse requests ", draws, "/12 · assist direction ", g.direction)
	g.preset(2)
	g.press(KEY_I)
	check(g.mirror_dip, "Pedestrian")
	if not failed: print("Side pitch, center, yaw, mounts, easing, cuts, gear, controls and budget passed")
	quit(1 if failed else 0)

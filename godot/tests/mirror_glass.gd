extends SceneTree
# The same 1280x720 rehearsal runs headless or writes matched Metal frames.
const DT := 1.0 / 60
const LOOK := {
	"left":   {"away": -0.48, "edge": -0.18, "face": 0.70},
	"center": {"away": 0.65, "edge": 0.36, "face": -0.47},
	"right":  {"away": 0.0, "edge": -0.20, "face": -1.10},
}
var scene
var g
var panes := {}
var output := ""
var report := {}
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error(label)


func inspect_glass():
	for v in scene.mirrors.views:
		var lens: Dictionary
		for row in scene.scenery.bodywork.sheet.cabin.mirrors:
			if g.Road.vector(row.center).is_equal_approx(v.mount.origin): lens = row
		var id := "center" if lens.toe == 0 else ("left" if lens.toe > 0 else "right")
		var center: Vector3 = v.mount.origin
		# The picture lies across the pane as a mirror has it, right way up.
		var arrays: Array = v.pane.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var across := Vector3.RIGHT.rotated(Vector3.UP, lens.toe)
		var least := Vector2.ONE
		var most := Vector2.ZERO
		for i in points.size():
			var from: Vector3 = v.pane.transform * points[i] - center
			var expected := Vector2(0.5 - from.dot(across) / lens.span[0], 0.5 + from.y / lens.span[1])
			check(uvs[i].distance_to(expected) < 0.08, "%s picture at %s, not %s" % [id, uvs[i], expected])
			least = least.min(uvs[i])
			most = most.max(uvs[i])
		check(least.length() < 0.001 and most.distance_to(Vector2.ONE) < 0.001, id + " whole picture")
		var mat = v.glass
		check(mat is ShaderMaterial and mat.shader.resource_path == "res://addons/anka_world/vehicles/mirror.gdshader", id + " glass")
		var size := Vector2i(320, roundi(320.0 * lens.span[1] / lens.span[0]))
		check(v.camera.fov == lens.fov and v.viewport.size == size, id + " viewport")
		check(mat.get_shader_parameter("rear_view") == v.viewport.get_texture(), id + " source")
		check(is_equal_approx(mat.get_shader_parameter("curvature"), 0.025 if id == "center" else 0.175), id + " curvature")
		panes[id] = {"view": v, "lens": lens, "center": center, "across": across}
	check(panes.size() == 3 and scene.mirrors.views.size() == 3, "Three rear targets")


func tick(cut := false, returning := false) -> Array:
	g.refresh()
	# Headless mode never consumes one-shot requests.
	if output.is_empty():
		for pane in panes.values():
			pane.view.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	scene.sync_world(DT, cut)
	var draws := []
	for id in panes:
		var p = panes[id]
		var v = p.view
		var requested: bool = v.viewport.render_target_update_mode == SubViewport.UPDATE_ONCE
		if not output.is_empty():
			var rid: RID = v.viewport.get_viewport_rid()
			requested = RenderingServer.viewport_get_update_mode(rid) == RenderingServer.VIEWPORT_UPDATE_ONCE
		if not requested: continue
		draws.append(id)
		var local: Transform3D = g.car.global_transform.affine_inverse() * v.camera.global_transform
		var ray := -local.basis.z
		var dip := 0.215 if id != "center" and g.gear == "R" and g.mirror_dip else 0.0
		check(local.origin.distance_to(p.center) < 0.001, id + " mount follows car")
		check(absf(atan2(ray.x, ray.z) - deg_to_rad(p.lens.yaw)) < 0.00001, id + " yaw")
		check(absf(asin(ray.y) - deg_to_rad(p.lens.tilt) + dip) < 0.00001, id + " pitch")
	if cut or returning:
		check(draws.size() == 3, "Cut or return")
	else:
		check(draws.size() <= int(g.driver_view), "Normal refresh budget")
	if not output.is_empty(): await RenderingServer.frame_post_draw
	return draws


func shot(label: String, pane: Dictionary):
	if output.is_empty(): return
	var raw: Image = pane.view.viewport.get_texture().get_image()
	check(raw.save_png(output.path_join(label + "-raw.png")) == OK, label + " rear")
	check(root.get_texture().get_image().save_png(output.path_join(label + ".png")) == OK, label)
	var center: Vector2 = g.camera.unproject_position(g.car.to_global(pane.center))
	report[label] = {
		"yaw": g.yaw, "pitch": g.pitch, "gear": g.gear, "center_px": [center.x, center.y],
		"calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	}


# Where the glass crosses the picture's side with its middle already outside.
func edge(p: Dictionary, sample: Vector3, pose: Dictionary) -> float:
	var found := []
	for i in 401:
		g.yaw = lerpf(pose.face, pose.away, i / 400.0)
		g.refresh()
		if g.camera.is_position_in_frustum(g.car.to_global(sample)) and not g.camera.is_position_in_frustum(g.car.to_global(p.center)):
			found.append(g.yaw)
		elif found: break
	check(found.size() > 3, "no edge view")
	return found[found.size() / 2] if found else pose.edge


func exercise(site: int, id: String):
	var label := ("shop-" if site == 1 else "pier-night-rain-") + id
	var pose = LOOK[id]
	var p = panes[id]
	g.preset(site)
	g.driving = true
	g.view = 1
	g.hour = 11.0 if site == 1 else 22.0
	if site == 4: g.press(KEY_V)
	g.press(KEY_X)
	g.yaw = pose.away
	await tick(true)
	# At the wheel the pane shows the camera's picture.
	check(p.view.pane.material_override == p.view.glass, label + " bound at the wheel")
	for i in 3:
		var hidden := await tick()
		check(not hidden.has(id), label + " offscreen")
	var side: Vector3 = p.center + p.across * (p.lens.span[0] * (0.35 if id == "left" else -0.35))
	var rim := edge(p, side, pose)
	var before: Vector3 = p.view.camera.global_position
	var requests := 0
	for i in 12:
		# Pan along a partially visible pane while reversing and steering.
		g.yaw = rim + sin(i * 0.5) * 0.004
		g.step(DT, -1, 1 if site == 1 else -1)
		var draws := await tick()
		var sample: Vector3 = p.center + p.across * (p.lens.span[0] * (0.35 if id == "left" else -0.35))
		check(not g.camera.is_position_in_frustum(g.car.to_global(p.center)), label + " center outside")
		check(g.camera.is_position_in_frustum(g.car.to_global(sample)), label + " glass inside")
		if draws.has(id): requests += 1
		if i == 0:
			check(draws.has(id), label + " stale on re-entry")
			shot(label + "-edge", p)
	var moved := before.distance_to(p.view.camera.global_position)
	check(requests >= 4 and moved > 0.005 and g.speed < 0, label + " stale during motion")
	shot(label + "-moving", p)
	g.yaw = pose.face
	g.pitch = 0.43 if id == "center" else 0.0
	await tick(true)
	check(g.camera.is_position_in_frustum(g.car.to_global(p.center)), label + " face")
	shot(label + "-reverse", p)
	g.press(KEY_I)
	await tick(true)
	check(p.view.glass.get_shader_parameter("night") == float(site == 4), label + " shadows lifted at night only")
	shot(label + "-off", p)
	# Look just above the mirror. Its upper half still crosses the bottom edge.
	var ray: Vector3 = g.camera.to_local(g.car.to_global(p.center))
	g.pitch += atan2(ray.y, -ray.z) + deg_to_rad(g.camera.fov * 0.5) + 0.01
	var upper: Vector3 = p.center + Vector3.UP * (p.lens.span[1] * 0.35)
	var seen := false
	for i in 3:
		var draws := await tick()
		seen = seen or draws.has(id)
	check(not g.camera.is_position_in_frustum(g.car.to_global(p.center)), label + " below")
	check(g.camera.is_position_in_frustum(g.car.to_global(upper)) and seen, label + " vertical edge")
	g.press(KEY_I)
	g.press(KEY_C)
	await tick()
	check(p.view.pane.material_override == p.view.plain, label + " plain glass from the street")
	for i in 3: g.press(KEY_C)
	await tick(false, true)
	print(label, " partial requests ", requests, "/12, motion m ", snappedf(moved, 0.0001))


func run():
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] != "--capture-trial":
		quit(1)
		return
	if args.size() == 2:
		output = args[1]
		if DisplayServer.get_name() == "headless" or not DirAccess.dir_exists_absolute(output):
			quit(1)
			return
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.pacific.set_muted(true)
	g = scene.game
	check(g.capture and not scene.capture, "Skip profiles and exercise normal scheduling")
	inspect_glass()
	for site in [1, 4]:
		for id in LOOK:
			await exercise(site, id)
	if not output.is_empty():
		FileAccess.open(output.path_join("glass.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	scene.queue_free()
	await process_frame
	await process_frame
	if not failed: print("Glass, UVs, partial visibility, motion, aim, opt-out, return and budget passed")
	quit(1 if failed else 0)

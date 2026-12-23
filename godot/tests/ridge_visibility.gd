extends SceneTree
# Compare the exact distant pixels visible with the shipping shader, with
# ordinary clipped camera depth and with only the survey mesh hidden.
var scene
var hills
var cameras := {}
var samples := {}
var report := {}
var failed := false


func _initialize():
	run.call_deferred()


func marker(rgb: String):
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
void fragment() {
	ALBEDO = length(VERTEX) > 450. ? vec3(%s) : vec3(.1);
}
""" % rgb
	return mat


func tag():
	var road = marker("2.,0.,0.")
	var wall = marker("0.,0.,2.")
	var car = marker("0.,2.,0.")
	for section in scene.scenery.all_sections.values():
		for node in section.find_children("*", "MeshInstance3D", true, false):
			for i in node.mesh.get_surface_count():
				var mat = node.mesh.surface_get_material(i)
				if not mat: continue
				match scene.scenery.world.specs[mat.resource_name].kind:
					"road", "stripe": node.set_surface_override_material(i, road)
					"wall": node.set_surface_override_material(i, wall)
	for vehicle in scene.game.traffic:
		for node in vehicle.find_children("*", "MeshInstance3D", true, false):
			node.material_override = car
	scene.pacific.env.glow_enabled = false
	scene.pacific.env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	for node in scene.pacific.get_children():
		if node is MeshInstance3D and node.material_override == scene.pacific.ranges:
			hills = node
	cameras["driver"] = scene.game.camera
	for v in scene.mirrors.views:
		var side := "left" if v.mount.origin.x < 0 else "right"
		cameras[side if v.side else "center"] = v.camera


func mask(camera: Camera3D) -> PackedByteArray:
	var image := camera.get_viewport().get_texture().get_image()
	var point := camera.global_position - camera.global_basis.z * 550.
	point.y = camera.global_position.y
	var y := roundi(camera.unproject_position(point).y)
	var data := image.get_region(Rect2i(0, y-20, image.get_width(), 40)).get_data()
	var ids := PackedByteArray()
	var stride := 4 if image.get_format() == Image.FORMAT_RGBA8 else 3
	ids.resize(data.size()/stride)
	for n in ids.size():
		var i := n * stride
		var r := data[i]
		var g := data[i+1]
		var b := data[i+2]
		if r > 195 and g < 65 and b < 65: ids[n] = 1
		if g > 195 and r < 65 and b < 65: ids[n] = 2
		if b > 195 and r < 65 and g < 65: ids[n] = 3
	return ids


func compare(key: String, yaw: int, mode: String, ids: PackedByteArray):
	var frame := "%s/%d" % [key, yaw]
	if mode == "actual":
		samples[frame] = ids
	if not report.has(key): report[key] = {}
	if not report[key].has(mode): report[key][mode] = [0,0,0]
	for k in 3:
		report[key][mode][k] += ids.count(k+1)
	if mode == "actual": return
	var actual: PackedByteArray = samples[frame]
	var lost := "lost_" + mode
	if not report[key].has(lost): report[key][lost] = [0,0,0]
	for n in ids.size():
		if ids[n] and ids[n] != actual[n]:
			report[key][lost][ids[n]-1] += 1


func measure(mode: String):
	var g = scene.game
	# Start every sweep with identical streaming hysteresis and warm shaders.
	for tile in scene.scenery.loaded.values(): tile.visible = false
	scene.scenery.loaded.clear()
	for station in [15800, 16100, 16600, 16800]:
		g.station = station
		# Reposition the existing fleet on both approaches to sample the
		# original compression threshold, the mirror far plane and beyond.
		for i in g.traffic.size():
			var dir := 1 if i % 2 == 0 else -1
			var distance: int = [485, 520, 555, 590, 625, 710][i/2]
			g.traffic[i].transform = g.road.pose(station + dir*distance, dir*g.route.mainLane, dir)
			g.traffic[i].visible = true
		for yaw in range(-24, 25, 4):
			g.car.transform = g.road.pose(station, g.route.mainLane)
			g.car.rotate_y(deg_to_rad(yaw))
			g.refresh()
			scene.sync_world(0.016, true)
			for i in (6 if yaw == -24 else 2):
				for v in scene.mirrors.views:
					scene.mirrors._refresh(v, g.car.global_transform, scene.pacific.daylight)
				await RenderingServer.frame_post_draw
			for id in cameras:
				compare("%d-%s" % [station, id], yaw, mode, mask(cameras[id]))


func run():
	if not OS.get_cmdline_user_args().has("--capture-trial") or DisplayServer.get_name() == "headless":
		quit(1)
		return
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.pacific.set_muted(true)
	scene.game.hour = 14
	tag()
	assert(scene.game.capture and hills and cameras.size() == 4)
	await measure("actual")
	var shader = scene.pacific.ranges.shader
	var code: String = shader.code
	const PROJECTION := "POSITION = PROJECTION_MATRIX*mv;"
	assert(code.contains(PROJECTION))
	var end := code.find(PROJECTION) + PROJECTION.length()
	# Remove the custom depth path from either generation of the PAC1 shader.
	code = code.left(end) + code.substr(code.find("\n}", end))
	shader.code = code.replace("DEPTH = ", "float ignored = ")
	await measure("clipped")
	hills.visible = false
	await measure("off")
	print("road, car, wall pixel counts per 13-heading sweep")
	var coverage := {"driver": [0,0,0], "mirrors": [0,0,0]}
	var occluded := 0
	for key in report:
		var row = report[key]
		print(key, " ", JSON.stringify(row))
		var group := "driver" if key.ends_with("driver") else "mirrors"
		for i in 3:
			coverage[group][i] += row.off[i]
			if row.lost_clipped[i] or (i < 2 and row.lost_off[i]): failed = true
		occluded += row.lost_off[2]
	if coverage.driver.has(0) or coverage.mirrors.has(0) or occluded == 0: failed = true
	scene.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)

extends SceneTree
## The starting town as the story shows it, its houses, trees and streets all round: for comparing one state of it with the next, and each with the real place.
##   GODOT --path GAME [--rendering-method gl_compatibility] --script tests/town_views.gd -- OUT [NAME,NAME] [hour=8.1]
## Prints for every view its draw calls, triangles, memory and the time of a frame. What is drawn twice for the sun's shadow counts twice, as it does for the player.
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
const Town := preload("res://addons/anka_world/streets/town.gd")
const Car := preload("res://addons/anka_world/vehicles/car.gd")
const Light := preload("res://story/pacific_light.gd")
## Name to the frame ("dewey": the guest room's, "cafe": the café's, x east and z south), eye over the ground, target over the ground, field of view.
const VIEWS := {
	"out": ["dewey", Vector3(-3.0, 1.62, -3.6), Vector3(-4.5, 1.9, -30.0), 64.0],
	"pavement": ["dewey", Vector3(-3.0, 1.62, -4.9), Vector3(16.0, 1.2, -10.5), 64.0],
	"kerb": ["dewey", Vector3(-3.2, 1.62, -5.4), Vector3(1.2, .9, -7.0), 60.0],
	"tank": ["dewey", Vector3(-2.5, 1.62, -5.2), Vector3(-12.0, 9.5, -60.0), 62.0],
	"west": ["dewey", Vector3(-2.5, 1.62, -5.4), Vector3(-30.0, 1.5, -8.0), 64.0],
	"wheel": ["dewey", Vector3.ZERO, Vector3.FORWARD, 70.0],
	"behind": ["dewey", Vector3(-7.0, 2.3, -7.4), Vector3(8.0, 1.2, -9.5), 62.0],
	"home": ["dewey", Vector3(-10.5, 1.62, -15.0), Vector3(-1.0, 1.3, 2.0), 60.0],
	"next": ["dewey", Vector3(-24.0, 1.62, -13.0), Vector3(-16.0, 1.6, 4.0), 64.0],
	"east": ["dewey", Vector3(20.0, 1.5, -18.0), Vector3(45.0, 2.0, -6.0), 64.0],
	"fence": ["dewey", Vector3(17.0, 1.62, 2.6), Vector3(6.5, 1.0, 4.4), 64.0],
	"corner": ["dewey", Vector3(25.9, 1.62, 12.9), Vector3(46.0, 2.0, 5.3), 64.0],
	"row": ["dewey", Vector3(-14.0, 1.62, -11.9), Vector3(-30.2, 2.0, -6.7), 64.0],
	"bank": ["dewey", Vector3(-23.5, 1.62, -15.5), Vector3(-38.0, 2.2, -33.9), 64.0],
	"uphill": ["dewey", Vector3(34.3, 1.62, -13.7), Vector3(67.9, 2.0, -18.7), 64.0],
	"back": ["dewey", Vector3(27.0, 1.62, -6.0), Vector3(2.0, 3.5, -22.0), 62.0],
	"above": ["dewey", Vector3(0, 95, -10), Vector3(0, 0, -10.01), 60.0],
	"cafe_street": ["cafe", Vector3(24.0, 1.62, -25.0), Vector3(2.0, 2.0, -2.0), 64.0],
	"cafe_car": ["cafe", Vector3(-6.0, 1.3, -48.0), Vector3(14.0, 1.6, -14.0), 64.0],
	"cafe_across": ["cafe", Vector3(12.0, 1.62, -13.0), Vector3(34.0, 2.2, -36.0), 64.0],
	"cafe_along": ["cafe", Vector3(24.0, 1.62, -25.0), Vector3(54.0, 2.0, 6.0), 64.0],
	"cafe_lane": ["cafe", Vector3(7.02, 1.62, -18.29), Vector3(24.97, 2.5, 11.67), 64.0],
	"cafe_front": ["cafe", Vector3(12.73, 1.62, -22.45), Vector3(7.24, 2, -4.57), 64.0],
	"cafe_fence": ["cafe", Vector3(9.07, 1.62, -13.31), Vector3(25.34, 1.2, -13.78), 64.0],
	"cafe_studio": ["cafe", Vector3(12.63, 1.62, -15.38), Vector3(-14.07, 2.6, -27.08), 64.0],
	"cafe_arrive": ["cafe", Vector3(-4.07, 1.25, -34.01), Vector3(15.70, 1.5, -7.20), 64.0],
	"cafe_hall": ["cafe", Vector3(20.24, 1.62, -3.25), Vector3(28.43, 3, 16.67), 64.0],
	"cafe_bins": ["cafe", Vector3(18.84, 1.62, -4.68), Vector3(37.88, 1.2, -0.87), 64.0],
	"between": ["town", Vector3(172.99, 1.25, 970.37), Vector3(153.6, 1.5, 947.5), 60.0],
	"park": ["town", Vector3(178.98, 1.25, 424.44), Vector3(203.6, 1.5, 407.3), 60.0],
	"nebraska": ["town", Vector3(-355.14, 1.25, -1081.05), Vector3(-333.8, 1.5, -1102.2), 60.0],
}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	# Whatever goes wrong, let go of the machine.
	create_timer(110.0).timeout.connect(func(): push_error("The views took too long"); quit(1))
	var words := OS.get_cmdline_user_args()
	var out: String = words[0]
	var names: Array = VIEWS.keys()
	var hour := 8.1
	for w in words.slice(1):
		if w.begins_with("hour="): hour = float(w.trim_prefix("hour="))
		else: names = Array(w.split(",")).filter(func(n): return VIEWS.has(n))
	root.size = Vector2i(1280, 720)
	var rig := Rig.new()
	root.add_child(rig)
	rig.setup(Light.profile())
	rig.sun.shadow_enabled = true
	rig.sun.directional_shadow_max_distance = 90.0
	rig.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	rig.sun.shadow_bias = .06
	rig.sun.shadow_normal_bias = 3.0
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	root.add_child(world)
	rig.sun_direction = Clock.new(34.02, 20.0, hour).sun()
	rig.update_light()
	rig.update_sky()
	var town := Town.new()
	root.add_child(town)
	town.open("res://data/story/sm")
	var streets: Node3D = load("res://story/places/sm_streets.tscn").instantiate()
	root.add_child(streets)
	streets.dress(town)
	streets.lit_by(rig)
	var frames := {"town": Transform3D.IDENTITY}
	var shown := {}
	for which in ["dewey", "cafe"]:
		var venue: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/venues/%s.json" % {"dewey": "sm_dewey", "cafe": "sm_bubueys"}[which]))
		frames[which] = Transform3D(Basis(Vector3.UP, venue.get("yaw", 0.0)), Vector3(venue.at[0], venue.at[1], venue.at[2]))
		if not names.any(func(n): return VIEWS[n][0] == which): continue
		var place: Node3D = load(venue.shell).instantiate()
		place.transform = frames[which]
		root.add_child(place)
		shown[which] = [place]
		if venue.has("outside"):
			var block: Node3D = load(venue.outside).new()
			block.transform = frames[which]
			root.add_child(block)
			shown[which].append(block)
		for one in shown[which]:
			if one.has_method("set_hour"): one.set_hour(hour)
			if one.has_method("lit_by"): one.lit_by(rig)
			if one.has_method("daylight"): one.daylight(rig.sky_light() + rig.sun_light()*.3)
	var car: Car
	var block: Node3D = shown.dewey[1] if shown.has("dewey") else null
	if block:
		car = Car.new()
		root.add_child(car)
		car.open("res://assets/cars/model_y", {"inside": names.has("wheel"), "probe": false})
	var camera := Camera3D.new()
	camera.near = .08
	camera.far = 20000.0
	root.add_child(camera)
	camera.make_current()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var tag := "gl" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "fp"
	for id: String in names:
		var v: Array = VIEWS[id]
		var ground := func(p: Vector3) -> Vector3:
			if v[0] == "dewey": return frames.dewey*Vector3(p.x, block.height(p.x, p.z)+p.y, p.z)
			if v[0] == "cafe": return frames.cafe*p
			return Vector3(p.x, town.footing.base(p.x, p.z)+p.y, p.z)
		if id == "above": camera.look_at_from_position(frames.dewey*v[1], frames.dewey*v[2], frames.dewey.basis*Vector3.FORWARD)
		else: camera.look_at_from_position(ground.call(v[1]), ground.call(v[2]), Vector3.UP)
		camera.fov = v[3]
		if car and v[0] == "dewey":
			var bay: Node3D = shown.dewey[0].get_node("Anchors/bay")
			# At the kerb. From behind the wheel it has just pulled out into its lane.
			car.transform = frames.dewey*block.stand(bay.position.x, bay.position.z, bay.rotation.y)
			if id == "wheel": car.transform = frames.dewey*block.stand(bay.position.x+1.0, bay.position.z-2.1, bay.rotation.y)
			block.carry(car, rig.sun)
			for i in 4:
				car.put(0.0)
				car.show_at(.05, camera, {"inside": id == "wheel", "daylight": rig.day, "awake": id == "wheel"})
				car.light(rig)
			if id == "wheel": camera.global_transform = car.global_transform*car.view()
		town.fill(camera.position)
		streets.arrive()
		for which in shown:
			for one in shown[which]:
				if one.has_method("arrive"): one.arrive()
				if one.has_method("level") and v[0] == which: rig.local_level = one.level(camera.global_position)
		for i in 12: await process_frame
		rig.update_light()
		rig.update_sky()
		for i in 4: await process_frame
		var from := Time.get_ticks_usec()
		for i in 30: await process_frame
		var spent := (Time.get_ticks_usec()-from)/30000.0
		var what := RenderingServer
		print("%s %s: %d draws, %d triangles, %.0f MB pictures, %.0f MB meshes, %.1f ms" % [tag, id,
			what.get_rendering_info(what.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), what.get_rendering_info(what.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			what.get_rendering_info(what.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.0, what.get_rendering_info(what.RENDERING_INFO_BUFFER_MEM_USED)/1048576.0, spent])
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out.path_join("%s_%s_%04d.jpg" % [id, tag, int(hour)*100+int(fposmod(hour, 1.0)*60.0+.5)]), .92)
		rig.local_level = 1.0
	quit()

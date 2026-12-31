extends SceneTree
const Road := preload("res://addons/anka_world/onward/profile_road.gd")

func _initialize() -> void:
	go.call_deferred()

func go() -> void:
	var args := OS.get_cmdline_user_args()
	var path := args[0].path_join("index.json")
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var road := Road.new()
	road.fetch = 0.
	road.options = {"side":"right","speed":10.,"aprons":book.aprons,"fronts":book.fronts}
	if args.size() > 2:
		road.look = {"plants":{"folder":args[2]}}
		road.options.plants = {"W":9.,"T":8.,"C":5.}
		road.options.growth = {"kinds":["cypress","alder","coyote"], "view":{"variants":1,"near":20.,"mid":70.,"far":430.,"tile":144.},
			"cover":{"W":{"kind":"cypress","height":[10.,19.],"breadth":[6.,10.],"clearance":4.},
			"T":{"kind":"alder","height":[6.,10.],"breadth":[4.,6.],"clearance":2.5},
			"C":{"kind":"coyote","height":[.7,1.5],"breadth":[.9,1.8]}}}
	root.add_child(road)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("a8c8e1")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fffcf2")
	env.ambient_light_energy = .55
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.environment = env
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees = Vector3(-43,35,0)
	light.shadow_enabled = true
	light.light_energy = 1.25
	if not road.open(path,args[0]):
		quit(2)
		return
	for station in [850.,2350.,4700.,6880.]:
		var key := road.locate(station)
		print("loading ",key)
		if road.here: road.trim_to_current()
		road.bring(key)
		for j in 300:
			if road.ready_stretch(key): break
			await process_frame
		if not road.start(key,Vector3.ZERO,0.):
			quit(3)
			return
		camera.transform = road.pose_at(station)
		camera.position += Vector3.UP*1.75
		camera.look_at(road.pose_at(station+36).origin + Vector3.UP*1.45)
		for i in 8:
			road.follow(.016,camera.position)
			await process_frame
		RenderingServer.force_draw(false)
		var img := root.get_texture().get_image()
		print(key, " ", img.get_size(), " ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if img.save_png(args[1].path_join(key+".png")) != OK:
			quit(4)
			return
	road.free()
	quit()

extends SceneTree
## Fixed pictures of the guest room and its street, for comparing one state of the work with the next:
##   GODOT --path GAME [--rendering-method gl_compatibility] --script tests/dewey_views.gd -- OUT [NAME,NAME] [hour=8.1] [open] [shut] [dark]
## Prints for every view its draw calls, triangles, texture and buffer memory, and frame time.
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
const Car := preload("res://addons/anka_world/vehicles/car.gd")
const PLACE := "res://story/places/sm_dewey.tscn"
const BLOCK := "res://story/places/sm_dewey_block.gd"
## Name to eye, target, vertical field of view. Metres in the room's own frame, outdoors is -x and -z.
const VIEWS := {
	"waking": [Vector3(3.08, .98, 1.62), Vector3(.4, .98, .75), 62.0],
	"rise": [Vector3(3.05, 1.42, .55), Vector3(.7, .92, 2.35), 66.0],
	"bed": [Vector3(.45, 1.5, 2.95), Vector3(2.9, .85, 1.15), 66.0],
	"closet": [Vector3(3.05, 1.48, 2.75), Vector3(.5, .98, 1.15), 66.0],
	"door": [Vector3(1.0, 1.55, 3.42), Vector3(-1.0, 1.2, 3.52), 62.0],
	"bath": [Vector3(.55, 1.55, 1.08), Vector3(-1.5, 1.15, 1.15), 62.0],
	"shower": [Vector3(-1.0, 1.6, .7), Vector3(-.75, 1.1, 2.4), 66.0],
	"desk": [Vector3(1.75, 1.35, 1.35), Vector3(.35, .85, .1), 50.0],
	"tray": [Vector3(2.45, 1.05, .95), Vector3(3.2, .66, .36), 42.0],
	"threshold": [Vector3(-.5, 1.6, 3.52), Vector3(-9.0, .9, 1.0), 62.0],
	"forecourt": [Vector3(-13.0, 1.5, 6.2), Vector3(-4.0, .8, 1.5), 50.0],
	"front": [Vector3(-9.5, 1.6, -7.5), Vector3(-1.0, 1.4, 1.0), 55.0],
	"bend": [Vector3(-14.5, 1.15, -9.5), Vector3(6.0, 1.3, -14.0), 62.0],
	"across": [Vector3(-3.0, 1.6, -4.5), Vector3(6.0, 3.5, -30.0), 62.0],
	"car": [Vector3(-11.6, 1.5, -2.6), Vector3(-4.6, .7, 3.0), 50.0],
	"wheel": [Vector3.ZERO, Vector3.FORWARD, 70.0],
	"above": [Vector3(0, 95, -10), Vector3(0, 0, -10.01), 60.0],
}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var words := OS.get_cmdline_user_args()
	var out: String = words[0]
	var names: Array = VIEWS.keys()
	var hour := 8.1
	for w in words.slice(1):
		if w.begins_with("hour="): hour = float(w.trim_prefix("hour="))
		elif not w in ["shut", "open", "dark"]: names = Array(w.split(",")).filter(func(n): return VIEWS.has(n))
	# Whatever goes wrong, let go of the machine.
	create_timer(75.0).timeout.connect(func(): push_error("The views took too long"); quit(1))
	root.size = Vector2i(1280, 720)
	var rig := Rig.new()
	root.add_child(rig)
	rig.setup({"atmosphere": {"aerosol_depth": .06}})
	rig.sun.shadow_enabled = false
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	root.add_child(world)
	var place: Node3D = load(PLACE).instantiate()
	root.add_child(place)
	place.set_hour(hour)
	var clock := Clock.new(34.01, -10.0, hour)
	var sun: Vector3 = clock.sun()
	var block: Node3D
	if ResourceLoader.exists(BLOCK):
		if not load(BLOCK).can_instantiate(): quit(1); return
		block = load(BLOCK).new()
		root.add_child(block)
		block.set_hour(hour)
		sun = sun.rotated(Vector3.UP, block.north())
	rig.sun_direction = sun
	rig.update_light()
	rig.update_sky()
	if block: block.lit_by(rig)
	var camera := Camera3D.new()
	camera.near = .05
	camera.far = 2000.0
	root.add_child(camera)
	camera.make_current()
	if words.has("open"): place.get_node("Solids/Door").visible = false
	if words.has("shut"): place.toggle_blinds()
	if words.has("dark"): place.toggle_lamps()
	var car: Car
	if names.has("car") or names.has("wheel"):
		car = Car.new()
		root.add_child(car)
		car.open("res://assets/cars/model_y", {"inside": names.has("wheel"), "probe": false})
		car.shadows(false)
	await create_timer(1.2).timeout
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var tag := "gl" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "fp"
	for id: String in names:
		var v: Array = VIEWS[id]
		camera.position = v[0]
		camera.fov = v[2]
		camera.look_at(v[1], Vector3.FORWARD if id == "above" else Vector3.UP)
		if car:
			# On the forecourt, and in the lane before the bend with the player at the wheel.
			var at := Vector3(-11.0, 0, -13.4) if id == "wheel" else Vector3(-6.6, 0, 2.7)
			car.transform = block.stand(at.x, at.z, -PI*.5 if id == "wheel" else 0.0)
			block.carry(car, rig.sun)
			for i in 4:
				car.put(0.0)
				car.show_at(.05, camera, {"inside": id == "wheel", "daylight": rig.day, "awake": id == "wheel"})
				car.light(rig)
			if id == "wheel":
				camera.global_transform = car.global_transform*car.view()
		place.arrive()
		for i in 6: await process_frame
		var from := Time.get_ticks_usec()
		for i in 30: await process_frame
		var spent := (Time.get_ticks_usec()-from)/30000.0
		var what := RenderingServer
		print("%s %s: %d draws, %d triangles, %.0f MB pictures, %.0f MB meshes, %.1f ms" % [tag, id,
			what.get_rendering_info(what.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), what.get_rendering_info(what.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			what.get_rendering_info(what.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.0, what.get_rendering_info(what.RENDERING_INFO_BUFFER_MEM_USED)/1048576.0, spent])
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out.path_join("%s_%s_%04d.jpg" % [id, tag, int(hour)*100+int(fposmod(hour, 1.0)*60.0+.5)]), .92)
	quit()

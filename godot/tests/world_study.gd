extends SceneTree
# Usage after --: --capture-trial <manifest> <empty directory or --verify>
# One deterministic 2.5 second sequence per view. Never opens a player save.
const Frame = preload("res://addons/anka_world/lab/frame.gd")
const DT := 1.0 / 60.0
var scene
var surface: Viewport
var capture_lab
var g
var output := ""
var report := {}
var failed := false
var tier := "cinematic"

func _initialize():
	run.call_deferred()

func prepare(v: Dictionary):
	g.preset(v.preset)
	g.hour = v.hour
	g.freeze_clock = true
	g.rain = v.get("rain", 0.0)
	g.view = v.get("view", g.view)
	g.flow.density = 0
	g.flow.place(g)
	if v.has("station"):
		var t: Transform3D = g.road.pose(v.station, v.offset)
		if g.driving:
			g.station = v.station
			g.car.transform = t
			g.heading = g.car.rotation.y
		else:
			g.foot_s = v.station
			g.feet = t.origin
			g.feet.y = g.road.floor_y(g.feet, g.foot_s)
			g.facing = t.basis.get_euler().y + v.yaw
	if v.has("yaw"):
		g.yaw = v.yaw if g.driving else g.facing
		g.pitch = v.pitch
	g.refresh()
	if v.has("eye"):
		g.camera.global_position = g.road.vector(v.eye)
		g.camera.look_at(g.road.vector(v.aim))
	if scene:
		scene.pacific.clock = 4.
		scene.sync_world(DT, true)

func sample(v: Dictionary, tick: int):
	var key := "%s-%03d" % [v.id,tick]
	if report.has(key) or not g.camera.global_transform.is_finite():
		failed = true
		return
	report[key] = {"hour": g.hour, "rain": g.rain, "tier":tier}
	var camera: Camera3D = g.camera
	print("pose ",key," ",camera.global_position," ",-camera.global_basis.z," fov ",camera.fov)
	if not scene: return
	var image := surface.get_texture().get_image()
	var lab := Frame.camera_record(g.camera, image)
	if lab.display.black_fraction >= .99 or lab.display.p95_y <= lab.display.p5_y:
		push_error("Blank or flat frame "+key)
		failed = true
	report[key].lab = lab
	report[key].calls = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	if image.save_png(output.path_join(key+".png")) != OK:
		failed = true

func run():
	var args := Array(OS.get_cmdline_user_args())
	if args.slice(-2) == ["-NSAppSleepDisabled", "YES"]:
		args.resize(args.size()-2)
	surface = root
	if args.has("--offscreen"):
		args.erase("--offscreen")
		capture_lab = load("res://addons/anka_world/lab/capture.gd")
		if not capture_lab:
			quit(1)
			return
	if args.size()<3 or args[0]!="--capture-trial":
		quit(1)
		return
	if args.size()==4 and args[3] in ["--economy","--reference"]:
		tier = "balanced" if args[3]=="--economy" else "reference"
	elif args.size()!=3:
		quit(1)
		return
	var views = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	output=args[2]
	if output=="--verify":
		g=load("res://game.gd").new()
		g.capture=true
		root.add_child(g)
		g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	else:
		if not DirAccess.dir_exists_absolute(output) or not DirAccess.get_files_at(output).is_empty():
			quit(1)
			return
		if tier=="reference":
			root.scaling_3d_scale=2.0
			root.msaa_3d=Viewport.MSAA_4X
		if capture_lab: surface = capture_lab.attach(root)
		scene=load("res://main.tscn").instantiate()
		surface.add_child(scene)
		scene.set_process(false)
		scene.capture=true
		g=scene.game
	if not g.capture or not views is Array or views.is_empty():
		quit(1)
		return
	for v in views:
		if not v.id.is_valid_filename():
			quit(1)
			return
		prepare(v)
		var start: Vector3=g.car.position if g.driving else g.feet
		var angle: float=g.yaw
		var initial: Transform3D=g.camera.transform
		if scene:
			if scene.scenery.has_method("environment_settling"):
				for i in 90:
					if not scene.scenery.environment_settling(): break
					if capture_lab: await capture_lab.draw(self)
					else: await RenderingServer.frame_post_draw
					scene.scenery.environment_sync(g.camera,scene.pacific.rig)
				if scene.scenery.environment_settling():
					push_error("Environment did not settle "+v.id)
					failed=true
			for i in 10:
				if capture_lab: await capture_lab.draw(self)
				else: await RenderingServer.frame_post_draw
		sample(v,0)
		for tick in range(1,151):
			g.step(DT,v.get("pedal",0.))
			var pan: float=v.get("look",0.)*smoothstep(0.,150.,tick)
			g.yaw=angle+pan
			g.refresh()
			if v.has("eye"):
				g.camera.transform=Transform3D(Basis(Vector3.UP,pan)*initial.basis,initial.origin)
			if scene and tick%2==0:
				scene.sync_world(2*DT,false)
				if capture_lab: await capture_lab.draw(self)
				else: await RenderingServer.frame_post_draw
			if tick in [60,150]: sample(v,tick)
		var distance:=start.distance_to(g.car.position if g.driving else g.feet)
		print(v.id," displacement_m=",snappedf(distance,.001)," hour=",g.hour)
		if distance<v.get("minimum_m",0.) or absf(g.hour-v.hour)>.0001: failed=true
	if scene:
		var file:=FileAccess.open(output.path_join("metrics.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify(report,"  "))
		file.close()
		scene.queue_free()
	else: g.queue_free()
	await process_frame
	await process_frame
	if failed or report.size()!=views.size()*3:
		quit(1)
		return
	print("Study passed ",report.size()," samples")
	quit()

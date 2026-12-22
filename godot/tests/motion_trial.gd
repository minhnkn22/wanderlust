extends SceneTree
# Real key events through the ordinary game loop in a real Metal window.
# Works on the previous build and the candidate. Isolated profile, no saves.
var log := []
var shots := {}

func _initialize():
	run.call_deferred()

func key(code: Key, down: bool):
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	e.shift_pressed = Input.is_key_pressed(KEY_SHIFT) or (code == KEY_SHIFT and down)
	Input.parse_input_event(e)

func stat(values: Array) -> Dictionary:
	if values.is_empty(): return {}
	var mean := 0.0
	for v in values: mean += v
	mean /= values.size()
	var sq := 0.0
	var lo: float = values[0]
	var hi: float = values[0]
	for v in values:
		sq += (v-mean)*(v-mean)
		lo = minf(lo,v)
		hi = maxf(hi,v)
	return {"n":values.size(),"mean":snappedf(mean,.0001),"cv":snappedf(sqrt(sq/values.size())/maxf(absf(mean),1e-9),.0001),"min":snappedf(lo,.0001),"max":snappedf(hi,.0001)}

func run():
	var args := OS.get_cmdline_user_args()
	var fps: int = int(args[args.find("--fps")+1])
	var mode: String = args[args.find("--mode")+1]
	var who: String = args[args.find("--who")+1] if args.has("--who") else "pf"
	var out: String = args[args.find("--out")+1]
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = fps
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	var g=scene.game
	assert(g.capture)
	g.autosave=false
	g.capture=false
	g.hud.hidden=true
	g.flow.density=0
	var events := []
	if mode == "foot":
		g.preset(3)
		g.driving=false
		g.view=0
		g.hour=8.22
		var t: Transform3D = g.road.pose(16860.,5.6,1)
		g.car.transform = g.road.pose(16800.,4.37,1)
		g.station = 16800.
		g.feet=t.origin
		g.foot_s=16860.
		g.feet.y=g.road.floor_y(g.feet,g.foot_s)
		g.yaw=t.basis.get_euler().y
		g.facing=g.yaw
		g.pitch=-.134
		events = [[.5,KEY_W,true],[3.5,KEY_SHIFT,true],[6.5,KEY_SHIFT,false],[7.5,KEY_SPACE,true],[7.6,KEY_SPACE,false],[9.,KEY_W,false],
			[9.6,KEY_SPACE,true],[9.7,KEY_SPACE,false],[11.,KEY_D,true],[12.,KEY_D,false],[12.,KEY_S,true],[13.,KEY_S,false],
			[13.2,KEY_W,true],[13.2,KEY_SHIFT,true],[14.4,KEY_SPACE,true],[14.5,KEY_SPACE,false],[15.6,KEY_W,false],[15.6,KEY_SHIFT,false],[16.4,KEY_W,false]]
	else:
		g.preset(3)
		g.hour=8.22
		g.station=16300.
		g.car.transform=g.road.pose(16300.,4.37,1)
		g.heading=g.car.rotation.y
		g.view=0
		events = [[.5,KEY_W,true],[4.,KEY_A,true],[4.9,KEY_A,false],[4.9,KEY_D,true],[5.8,KEY_D,false],[7.5,KEY_W,false],[7.5,KEY_SPACE,true],[10.5,KEY_SPACE,false],[11.,KEY_W,false]]
	g.flow.reset(g)
	g.flow.place(g)
	if who != g.character and scene.people: scene.people.select_avatar(who)
	g.refresh()
	scene.sync_world(.016,true)
	for i in 40: await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var last := start
	var prev_feet: Vector3 = g.feet
	var prev_car: Vector3 = g.car.position
	var prev_facing: float = g.facing
	var prev_anim := ""
	var next := 0
	var end_time: float = events[-1][0] + .6
	var frame := 0
	var capture_times: Array = [2.0,2.2,2.4,5.0,5.15,5.3,7.7,7.85,8.0,9.85,10.0,10.15,14.6,14.75] if mode=="foot" else [3.0,4.6,5.5,8.0,8.6]
	var cap := 0
	if not args.has("--shots"): capture_times = []
	var side: Camera3D
	if args.has("--side"):
		side = Camera3D.new()
		root.add_child(side)
		side.fov = 38
		side.current = true
		capture_times = [7.3,7.6,7.7,7.82,7.95,8.1,8.27,8.35,9.72,9.8,9.95,10.1,10.3,10.4,14.4,14.62,14.8,14.95,15.1,15.2,2.0] if mode=="foot" else [3.0,4.6,5.5,7.7,8.2]
		capture_times.sort()
	var clock := [0.0]
	# The engine's own frame delta: the interval the drawn frame represents.
	process_frame.connect(func(): clock[0] = root.get_process_delta_time())
	while true:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var t := (now-start)/1e6
		var dt: float = clock[0]
		last = now
		if side:
			var target: Vector3 = (g.feet if mode=="foot" else g.car.position)+Vector3.UP*.95
			var across: Vector3 = Vector3.LEFT.rotated(Vector3.UP,g.yaw if mode=="foot" else g.car.rotation.y)
			side.global_position = target+across*(5.2 if mode=="foot" else 9.5)+Vector3.UP*.2
			side.look_at(target)
		while next < events.size() and events[next][0] <= t:
			key(events[next][1], events[next][2])
			next += 1
		var anim: AnimationPlayer = scene.people.player.anim
		var row := {"t":t,"dt":dt,"anim":anim.current_animation,"pos":anim.current_animation_position}
		if mode == "foot":
			var d: Vector3 = g.feet-prev_feet
			row.dy = d.y
			d.y = 0
			row.move = d.length()
			row.turn = absf(angle_difference(prev_facing,g.facing))
			row.lift = g.lift
			row.y = g.feet.y
			row.body_y = scene.people.player.root.global_position.y
			prev_feet = g.feet
			prev_facing = g.facing
		else:
			var d: Vector3 = g.car.position-prev_car
			row.move = d.length()
			row.speed = g.speed
			prev_car = g.car.position
			row.bearing = angle_difference(g.camera.rotation.y,g.car.rotation.y)
			row.pitch = scene.car_model.transform.basis.get_euler().x
			row.roll = scene.car_model.transform.basis.get_euler().z
			row.fov = g.camera.fov
		log.append(row)
		if cap < capture_times.size() and t >= capture_times[cap]:
			root.get_texture().get_image().save_png(out.path_join("%s_%s_%d_%02d.png" % [mode,who,fps,cap]))
			cap += 1
		frame += 1
		if t > end_time: break
	var summary := {"mode":mode,"fps_cap":fps,"who":who,"frames":log.size()}
	var dts := []
	for r in log: dts.append(r.dt*1000.)
	var sorted := dts.duplicate()
	sorted.sort()
	var stalls := []
	for r in log:
		if r.dt > .05: stalls.append([snappedf(r.t,.01),snappedf(r.dt*1000.,.1)])
	summary.over_50ms = stalls
	summary.frame_ms = {"p50":snappedf(sorted[sorted.size()/2],.01),"p95":snappedf(sorted[int(sorted.size()*.95)],.01),"max":snappedf(sorted[-1],.01)}
	if mode == "foot":
		var walk := []
		var jog := []
		var changes_walk := 0
		var changes_run := 0
		var changes := 0
		var turn_max := 0.0
		var apex := 0.0
		var apexes := []
		var airtime := 0.0
		var airs := []
		var dy_max := 0.0
		for r in log:
			if r.anim != prev_anim: changes += 1
			if r.t > 1.5 and r.t < 3.4 and r.dt < .05:
				walk.append(r.move/r.dt)
				if r.anim != prev_anim: changes_walk += 1
			if r.t > 4.5 and r.t < 6.4 and r.dt < .05:
				jog.append(r.move/r.dt)
				if r.anim != prev_anim: changes_run += 1
			prev_anim = r.anim
			turn_max = maxf(turn_max,r.turn)
			if r.lift > 0:
				apex = maxf(apex,r.lift)
				airtime += r.dt
			elif apex > 0:
				apexes.append(snappedf(apex,.001))
				airs.append(snappedf(airtime,.001))
				apex = 0.
				airtime = 0.
		summary.walk_speed = stat(walk)
		summary.run_speed = stat(jog)
		summary.clip_changes_steady_walk = changes_walk
		summary.clip_changes_steady_run = changes_run
		summary.clip_changes_total = changes
		summary.max_turn_per_frame_rad = snappedf(turn_max,.001)
		summary.jump_apex_m = apexes
		summary.jump_air_s = airs
	else:
		var cruise := []
		var bearing := []
		var pitch := []
		var roll := []
		var top := 0.0
		var fov := []
		for r in log:
			if r.t > 1.5 and r.t < 3.9 and r.speed > 2. and r.dt < .05: cruise.append(r.move/r.dt/r.speed)
			bearing.append(r.bearing)
			pitch.append(r.pitch)
			roll.append(r.roll)
			fov.append(r.fov)
			top = maxf(top,r.speed)
		summary.frame_travel_over_speed = stat(cruise)
		summary.car_yaw_vs_camera_rad = stat(bearing)
		summary.body_pitch_rad = stat(pitch)
		summary.body_roll_rad = stat(roll)
		summary.fov = stat(fov)
		summary.top_speed = snappedf(top,.01)
		summary.end_speed = snappedf(g.speed,.01)
	print("SUMMARY ",JSON.stringify(summary))
	var f := FileAccess.open(out.path_join("%s_%s_%d.json" % [mode,who,fps]),FileAccess.WRITE)
	f.store_string(JSON.stringify({"summary":summary,"frames":log}))
	f.close()
	for k in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT,KEY_SPACE]: key(k,false)
	quit()

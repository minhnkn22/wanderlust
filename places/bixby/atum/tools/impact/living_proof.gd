extends SceneTree
## Run with fixed 60 Hz physics. Pass -- record DIRECTORY for a 30 fps take.
const Street:=preload("living_run.gd")
const Rig:=preload("living_camera.gd")
const TICKS:=1080
const STEP:=1./60.
var cam:=Rig.new()
var run:=Street.new()
var argv:=OS.get_cmdline_user_args()
var tick:=0
var duration:=TICKS
var view_name:="chase"
var frames:=[]
var folder:=""
var stamp:=0
var times:=[]
var finished:=false
var slowest:=0
var peak_tick:=0

func _initialize() -> void: build.call_deferred()

func build() -> void:
	cam.view=Rig.ROAD if argv.has("road") else Rig.CHASE
	root.add_child(cam)
	if cam.view==Rig.ROAD: view_name="road"
	if argv.has("brake100") or argv.has("brake120"):
		run.launch_kmh=100. if argv.has("brake100") else 120.
		run.brake_trial=true
		duration=312
		view_name="brake%d"%int(run.launch_kmh)
	run.sounds.enabled=false
	run.detail=not argv.has("low")
	root.add_child(run)
	cam.track(run,STEP)
	if argv.has("record"):
		folder=argv[argv.find("record")+1].path_join(view_name)
		DirAccess.make_dir_recursive_absolute(folder)
		RenderingServer.frame_post_draw.connect(capture)
	physics_frame.connect(step)

func step() -> void:
	if finished: return
	var now:=Time.get_ticks_usec()
	if stamp:
		var gap:=now-stamp
		times.append(gap)
		if gap>slowest:
			slowest=gap
			peak_tick=tick
	stamp=now
	tick+=1
	run.step(STEP,cam)
	cam.track(run,STEP)
	if folder.is_empty() and tick>=duration: finish()

func capture() -> void:
	if finished or tick<1: return
	var pic:=root.get_texture().get_image()
	pic.convert(Image.FORMAT_RGB8)
	if pic.save_jpg(folder+"/%04d.jpg"%frames.size(),.971)!=OK:
		finished=true
		quit(1)
		return
	var shell:=run.player
	var w=shell.car.wreck
	frames.append({"t":run.clock,"x":shell.position.x,"z":shell.position.z,"speed":shell.linear_velocity.length(),
		"reverse":shell.linear_velocity.dot(shell.global_basis.z)>.15,"traction":shell.mechanics.power,
		"glass":run.shop.panes.filter(func(g):return g.shattered).size(),"crush":w.depth[0],"flat":w.flat.size(),
		"turn":shell.steering,"brake":shell.brake,"drive":shell.drive_force,
		"evaded":run.reactions.avoided,"fires":run.heat._fires.size(),"phase":run.phase,"collapsed":run.shop.collapsed,
		"spent":run.spent,"secondary":run.secondary,"wheel":shell.mechanics.loose.size()})
	if frames.size()>=duration/2:
		var file:=FileAccess.open(folder+"/data.json",FileAccess.WRITE)
		file.store_string(JSON.stringify({"fps":30,"frames":frames,"events":run.events}))
		file.close()
		finish()

func finish() -> void:
	finished=true
	times.sort()
	var keys:=run.events.map(func(e):return e.id)
	var ok:=run.impacted.has(run.lead) and run.impacted.has(run.player) and run.blocked>=2 and run.reactions.avoided>0
	ok=ok and run.reached< -2. and run.withdrew>34. and run.shop.collapsed and run.phase==Street.PARK
	ok=ok and run.shorted and run.spent and run.secondary and keys.count("blast")==2 and run.player.mechanics.power<.995
	ok=ok and keys.find("glass")<keys.find("concrete") and keys.find("reverse")<keys.find("blast") and keys.find("blast")<keys.find("park")
	if run.brake_trial:
		ok=run.player.linear_velocity.length()<.5 and run.reached> -2.
		if run.launch_kmh==100.: ok=ok and run.player.position.z>10.
		ok=ok and not run.shorted and not run.spent and not run.shop.collapsed
		ok=ok and run.shop.panes[0].shattered==(run.launch_kmh>100.)
	print("MEASURE full ",run.detail," view ",cam.view," power ",run.player.mechanics.power," deepest ",run.reached," reverse ",run.withdrew," final ",run.player.position)
	print("INTERVAL ms median %.2f  p95 %.2f  p99 %.2f  peak %.2f at %.2f"%[times[times.size()/2]*.001,times[int(.95*times.size())]*.001,times[int(.99*times.size())]*.001,slowest*.001,peak_tick*STEP])
	if ok: print("ANKA LIVING OK")
	else: push_error("Living street missed the expected outcome")
	quit(int(not ok))

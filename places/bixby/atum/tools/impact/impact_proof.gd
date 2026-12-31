extends SceneTree
## 60 Hz close-up. Capture with --fixed-fps 60 and -- MODE DIRECTORY.
## Can also be run headlessly for the signed velocity and crush history.
const Street:=preload("living_run.gd")
const Rig:=preload("living_camera.gd")
const Barrier:=preload("barrier7.gd")
var run:=Street.new()
var camera:=Rig.new()
var rows:=[]
var mode:=1
var folder:=""
var tick:=0
var cabin:=false
var finish_tick:=94
var finished:=false

func _initialize() -> void: build.call_deferred()

func build() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()>0: mode=clampi(int(args[0]),1,3)
	if args.size()>1:
		folder=args[1]
		DirAccess.make_dir_recursive_absolute(folder)
		RenderingServer.frame_post_draw.connect(capture)
	cabin=args.has("cabin")
	root.add_child(camera)
	run.sounds.enabled=false
	run.detail=not args.has("low")
	run.launch_kmh=57.394 if mode==1 else 65.06
	run.barrier_mode=mode
	root.add_child(run)
	camera.view=Rig.BELT if cabin else Rig.ROAD
	camera.track(run,1./60.)
	physics_frame.connect(step)

func step() -> void:
	tick+=1
	run.step(1./60.,camera)
	camera.track(run,1./60.)
	var shell=run.player
	if cabin:
		var driver:MeshInstance3D=shell.car.driver
		camera.position=driver.global_position+shell.global_basis*Vector3(.74,-.09,-.39)
		camera.fov=59.
		camera.look_at(driver.global_position+shell.global_basis*Vector3(0.,-.15,-.19),shell.global_basis.y)
	else:
		var side:=1. if mode!=3 else -1.
		var eye:=Vector3(side*6.,2.26,-.94) if mode==1 else Vector3(side*5.3,4.15,-3.3)
		camera.position=Vector3(run.entry_x,0.,48.)+eye
		camera.fov=38. if mode==1 else 41.
		var target:Vector3=shell.position.lerp(Vector3(run.entry_x,0.,48.),.24)
		camera.look_at(target+Vector3.UP*.79)
	rows.append([tick,-shell.linear_velocity.z*3.6,shell.car.wreck.depth[0]*1000.,rad_to_deg(shell.rotation.y),shell.position.z])
	if not folder and tick>=finish_tick: finish()

func capture() -> void:
	if not tick or finished: return
	var image:=root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if image.save_jpg(folder+"/%04d.jpg"%tick,.975)!=OK: quit(1)
	if tick>=finish_tick: finish()

func finish() -> void:
	finished=true
	print("TRACE ",JSON.stringify(rows))
	if folder:
		var file:=FileAccess.open(folder+"/trace.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(rows))
		file.close()
	var ok:=run.player.car.wreck.depth[0]>.2 and run.impacted.has(run.player)
	if ok: print("ANKA IMPACT PROOF OK")
	else: push_error("Barrier was missed")
	quit(int(not ok))

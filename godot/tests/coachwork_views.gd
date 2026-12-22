extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or args[0]!="--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	var g=scene.game
	assert(g.capture)
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.current=true
	cam.fov=39
	for pose in [
		["shop",1,13.,0.,Vector3(-4.1,2.9,-4.8)],
		["open",1,13.,0.,Vector3(-4.1,2.9,-4.8)],
		["dusk",4,17.,0.,Vector3(-4.8,1.75,3.6)],
		["roof",4,14.,0.,Vector3(2.6,4.2,-3.5)],
		["wet",4,14.,.85,Vector3(2.6,4.2,-3.5)],
		["night",1,21.,.65,Vector3(-4.1,2.9,-4.8)],
		["street",3,9.,0.,Vector3(-4.1,1.48,-4.8)]]:
		g.preset(pose[1])
		g.view=0
		g.driving=true
		g.flow.density=0
		g.flow.place(g)
		g.hour=pose[2]
		g.rain=pose[3]
		g.aperture=1. if pose[0]=="open" else 0.
		cam.global_position=g.car.transform*pose[4]
		cam.look_at(g.car.transform*Vector3(0,.82,0))
		var times:=[]
		for i in 45:
			var start:=Time.get_ticks_usec()
			scene.sync_world(.016,i==0)
			await RenderingServer.frame_post_draw
			if i>=15: times.append(Time.get_ticks_usec()-start)
		times.sort()
		print(pose[0]," calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," median_us ",times[15]," max_us ",times.back())
		if root.get_texture().get_image().save_png(args[1].path_join(pose[0]+".png"))!=OK:
			quit(1)
			return
	scene.queue_free()
	cam.queue_free()
	await process_frame
	await process_frame
	quit()

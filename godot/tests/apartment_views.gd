extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture=true
	var g=scene.game
	assert(g.capture)
	g.preset(6)
	var h=g.road.home
	for v in [
		["wake",Vector3(1.65,1.62,-.25),Vector3(1.65,1,-4),7.25],
		["lounge",Vector3(.19,1.57,2.86),Vector3(-2,1.12,-2.6),8.],
		["bed",Vector3(1.62,1.62,-3.51),Vector3(3,.9,.08),8.],
		["kitchen",Vector3(-.32,1.58,.58),Vector3(-2.94,1.27,3.54),10.],
		["deck",Vector3(-3.1,1.53,-5.59),Vector3(0,1.24,-9),17.55],
		["wash",Vector3(1.55,1.64,1.61),Vector3(3.28,1.,3.37),11.],
		["outside",Vector3(5,1.65,12),Vector3(0,1.35,4),15.],
		["night",Vector3(.2,1.62,3.),Vector3(-1.4,1.3,-2.5),21.],
		["terrace",Vector3(-5.,1.76,-13.),Vector3(0,1.29,-3.),18.3],
		["closed",Vector3(.19,1.57,2.86),Vector3(-2,1.12,-2.6),14.]]:
		g.hour=v[3]
		h.lit=g.hour>18
		h.shades=v[0]=="closed"
		g.camera.global_position=h.frame*v[1]
		g.camera.look_at(h.frame*v[2])
		g.camera.fov=66.
		scene.sync_world(.016,true)
		scene.people.player.root.visible=false
		for j in 6: await RenderingServer.frame_post_draw
		var err:=root.get_texture().get_image().save_png(args[1].path_join(v[0]+".png"))
		if err!=OK:
			quit(1)
			return
		print(v[0]," calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	for key in ["pf","pm"]:
		g.preset(6)
		g.character=key
		g.feet=h.frame*Vector3(2.52,0,2.43)
		g.facing=h.angle+PI
		g.yaw=g.facing
		g.pitch=-.08
		g.refresh()
		scene.sync_world(.02,true)
		for j in 7: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[1].path_join("mirror-"+key+".png"))
	scene.queue_free()
	await process_frame
	await process_frame
	quit()

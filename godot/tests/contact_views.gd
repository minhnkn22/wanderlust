extends SceneTree
func _initialize():run.call_deferred()
func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or args[0]!="--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture=true
	var g=scene.game
	assert(g.capture)
	var film:=args.has("--film")
	var count:=0
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.current=true
	cam.fov=42.
	for mode in ["pier","rail","car","light"]:
		g.preset(4 if mode=="pier" else 2)
		g.flow.density=0
		g.flow.place(g)
		g.hour=8.22
		g.view=0
		var t:Transform3D
		if mode=="pier":
			t=g.road.deck
			var actor=scene.people.crew[0]
			g.feet=actor.root.global_position+t.basis.z*2.
			g.yaw=t.basis.get_euler().y
			actor.chat=scene.people.elapsed+5.
		else:
			g.station=15360. if mode=="rail" else 16872.
			t=g.road.frame(g.station)
			g.car.transform=g.road.pose(g.station,4.37)
			g.feet=t*Vector3(-4.86 if mode=="rail" else 2.2,0,0)
			g.yaw=t.basis.get_euler().y+(PI/2 if mode=="rail" else -PI/2)
		g.facing=g.yaw
		g.foot_s=g.road.project(g.feet)
		g.feet.y=g.road.floor_y(g.feet,g.foot_s)
		if mode=="light":
			g.press(KEY_O)
			g.hud.visible=true
			g.hud.trip.visible=false
			g.hud.hint.visible=false
			g.hud.stats.visible=false
		var base:Vector3=g.feet
		var limit:=120 if mode=="car" else 90
		for i in limit:
			if mode=="light":
				g.hud.clock_slider.value=roundi(960.+145.*i/limit)
				g.hud.update_light(g)
				cam.global_position=Vector3(978,.05,10)
				cam.look_at(Vector3(943,1,23))
			else:
				if i==14 and mode!="pier": g.press(KEY_SPACE)
				if i==76 and mode=="car":
					g.yaw+=PI
					g.press(KEY_SPACE)
				var move:=float(i<25 or (mode=="car" and i>=76 and i<85) or (mode=="pier" and i<64))
				g.advance(1./30.,move)
				var focus:=base+Vector3.UP*1.06
				if mode=="pier":
					focus-=t.basis.z*1.1
					cam.global_position=focus+t.basis.x*3.32+Vector3.UP*.60
				else:
					focus+=t.basis.x*(-1.75 if mode=="rail" else 1.75)
					cam.global_position=focus+t.basis.z*(6.7 if mode=="rail" else 8.2)+Vector3.UP*.7
				cam.look_at(focus)
			scene.sync_world(1./30.,i==0)
			for draw in (5 if i==0 else 1):await RenderingServer.frame_post_draw
			if film or i in [13,28,50,70,104]:
				var file: String=("%04d"%count) if film else mode+str(i)
				var err:=root.get_texture().get_image().save_jpg(args[1].path_join(file+".jpg"),.95)
				if err!=OK:
					quit(1)
					return
			count+=1
		print(mode," end ",g.feet*t," frames ",count)
	scene.queue_free()
	cam.queue_free()
	await process_frame
	await process_frame
	quit(0)

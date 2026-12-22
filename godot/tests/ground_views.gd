extends SceneTree
func _initialize():run.call_deferred()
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
	for v in [["lip",17740.,-8.90,0.],["edge",17740.,-8.97,0.],["side",17740.,-8.90,PI/2],["lower",17740.,-9.18,0.],["upper",17740.,-8.5,0.],["kerb",16872.,6.33,0.],["back",16872.,6.33,PI],["road",16872.,5.6,0.],["coast",17830.,-8.93,0.]]:
		for who in ["pf","pm"]:
			g.preset(3)
			g.hour=11.4
			g.driving=false
			g.character=who
			g.foot_s=v[1]
			var t:Transform3D=g.road.pose(v[1],v[2])
			g.feet=t.origin
			g.feet.y=g.road.floor_y(g.feet,g.foot_s)
			g.facing=t.basis.get_euler().y+PI/2+v[3]
			g.camera.global_position=t*Vector3(-3.8,1.83,.33)
			g.camera.look_at(t*Vector3(0,1.,0))
			g.camera.fov=44.
			scene.people.elapsed=0
			for i in 10:
				scene.sync_world(.016,i==0)
				await RenderingServer.frame_post_draw
			var shot: String=args[1].path_join(who+"-"+v[0]+".png")
			var err:=root.get_texture().get_image().save_png(shot)
			if err!=OK:
				quit(1)
				return
			print(who," ",v[0]," feet ",g.feet.y, " player ",scene.people.player.root.global_position.y)
	scene.queue_free()
	await process_frame
	await process_frame
	quit()

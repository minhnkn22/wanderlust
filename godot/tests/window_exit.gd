extends SceneTree
# Save-isolated regression for the pause before the door starts moving.
func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--capture-trial":
		quit(1)
		return
	var headless := args[1] == "--verify"
	if headless != (DisplayServer.get_name() == "headless") or (not headless and not DirAccess.dir_exists_absolute(args[1])):
		quit(1)
		return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture=true
	scene.pacific.set_muted(true)
	var g=scene.game
	assert(g.capture)
	for key in ["pf","pm"]:
		for site in [1, 4]:
			for lean in [false,true]:
				g.character=key
				g.preset(site)
				g.driving = true
				g.view = 1
				g.yaw = 0
				g.hour = 21.0
				g.press(KEY_L if lean else KEY_K,lean)
				for i in 130: g.step(1./60)
				if site == 4:
					g.yaw = -2.1 if lean else 1.52
					g.pitch = 0.1
				if g.aperture != 1.0 or g.reach != (2.0 if lean else 1.0):
					quit(1)
					return
				g.refresh()
				scene.sync_world(1./60,true)
				var start=g.camera.transform
				g.press(KEY_V)
				g.press(KEY_F)
				var held=0
				while g.reach>0 and held<90:
					g.refresh()
					scene.sync_world(1./60,false)
					if not scene.cabin.visible or scene.car_model.visible or not scene.pacific.sound.cabin or not g.camera.transform.is_equal_approx(start):
						push_error("Cabin changed before arm withdrawal: "+key)
						quit(1)
						return
					if not scene.vehicle_lights.bounce.visible or not scene.vehicle_lights.beam.visible:
						push_error("Lights switched off during withdrawal")
						quit(1)
						return
					if not scene.windshield.visible or scene.windshield.drawn != g.wipers.angle:
						push_error("Windshield stopped during arm withdrawal: "+key)
						quit(1)
						return
					if g.aperture != 1.0 or scene.windshield.driver_rain.is_visible_in_tree():
						push_error("Window closed during withdrawal")
						quit(1)
						return
					if held==10 and not headless:
						await RenderingServer.frame_post_draw
						var prefix := "pier-" if site == 4 else ""
						if root.get_texture().get_image().save_jpg(args[1].path_join(prefix + "%s-%s.jpg"%[key,lean]),.94) != OK:
							quit(1)
							return
					g.step(1./60)
					held+=1
				g.refresh()
				scene.sync_world(1./60,false)
				if held<30 or held>=90 or scene.cabin.visible or not scene.car_model.visible:
					quit(1)
					return
				print(key," site=",site," lean=",lean," cabin retained for ",held," frames")
	scene.queue_free()
	await process_frame
	await process_frame
	quit()

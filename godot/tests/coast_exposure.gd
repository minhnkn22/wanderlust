extends SceneTree
# Measure individual draws during the jump from inside to the coast.
func _initialize():
	run.call_deferred()

func run():
	if not OS.get_cmdline_user_args().has("--capture-trial"):
		quit(1)
		return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.capture=true
	var g=scene.game
	assert(g.capture)
	var shots=JSON.parse_string(FileAccess.get_file_as_string("res://data/views.json"))
	var inside=shots.filter(func(v):return v.id=="inside")[0]
	var failed:=false
	for glow in [true,false]:
		for hour in [14.3,14.4,14.5]:
			g.preset(inside.preset)
			g.hour=inside.hour
			g.camera.global_position=scene.scenery.vector(inside.eye)
			g.camera.look_at(scene.scenery.vector(inside.aim))
			g.camera.fov=inside.fov
			scene.sync_world(.016,true)
			for i in 5: await RenderingServer.frame_post_draw
			g.preset(3)
			g.hour=hour
			g.rain=0.
			scene.pacific.env.glow_enabled=glow
			var values:=[]
			for i in 20:
				scene.sync_world(.016,i==0)
				await RenderingServer.frame_post_draw
				var frame=root.get_texture().get_image()
				var stats=preload("res://addons/anka_world/lab/frame.gd").measure(frame,Rect2i(),8)
				if stats.is_empty() or stats.black_fraction>.99 or stats.p95_y<=stats.p5_y:
					failed=true
				values.append(snappedf(stats.mean_y,.1))
			print("glow=",glow," hour=",hour," mean_y=",values)
	scene.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)

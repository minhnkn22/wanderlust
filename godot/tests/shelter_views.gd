extends SceneTree
# Isolate the shipping rain geometry and shader. A roof must cut nearby
# streaks without disabling the exterior, irrespective of camera position.
const Capture=preload("res://addons/anka_world/lab/capture.gd")
func _initialize():
	run.call_deferred()

func run():
	var stage:=Capture.attach(root)
	var road=preload("res://road.gd").new(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var scene:=Node3D.new()
	stage.add_child(scene)
	var camera:=Camera3D.new()
	scene.add_child(camera)
	var pacific=preload("res://pacific.gd").new()
	scene.add_child(pacific)
	pacific.set_muted(true)
	pacific.setup()
	road.shelter.bind(pacific.rain_material)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color.BLACK
	camera.environment=env
	camera.cull_mask=1<<15
	pacific.drops.layers=camera.cull_mask
	pacific.drops.visible=true
	var count:int=pacific.rain_material.get_shader_parameter("shelter_count")
	var failed:=false
	for pose in [["cafe",road.shop,Vector3(19,1.5,0),Vector3.LEFT],
			["canopy",road.shop,Vector3(11,1.5,0),Vector3.FORWARD],
			["studio",road.home.frame,Vector3(0,1.5,2),Vector3.FORWARD],
			["outside",road.shop,Vector3(3,1.5,0),Vector3.LEFT]]:
		camera.global_position=pose[1]*pose[2]
		camera.look_at(camera.global_position+pose[1].basis*pose[3])
		pacific.drops.global_position=camera.global_position
		pacific.rain_material.set_shader_parameter("seconds",3.5)
		pacific.rain_material.set_shader_parameter("amount",1.)
		var values:=[]
		for n in [0,count,0]:
			pacific.rain_material.set_shader_parameter("shelter_count",n)
			for i in 4: await Capture.draw(self)
			var image:=stage.get_texture().get_image()
			image.convert(Image.FORMAT_L8)
			var bright:=0
			for code in image.get_data():
				if code>5: bright+=1
			values.append(bright)
		print(pose[0]," visible pixels before, under shelter, restored ",values)
		if values[1]<100 or values[0]!=values[2]: failed=true
		if pose[0]=="outside":
			if values[0]!=values[1]: failed=true
		elif values[0]<=values[1]: failed=true
	stage.queue_free()
	await process_frame
	await process_frame
	if not failed: print("Shelter rendering passed")
	quit(1 if failed else 0)

extends SceneTree
# Compare the same traffic body and camera under each signal, in isolation.
# Run against a fresh generated project with the normal Metal renderer.
func _initialize():
	run.call_deferred()

func run():
	var land = load("res://scenery.gd").new()
	root.add_child(land)
	land.setup()
	var car = land.model("traffic")
	root.add_child(car)
	var body = car.find_child("FleetBody", true, false)
	assert(body, "Rebuild the scenery cache to include fleet surface IDs")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://fleet.gdshader")
	body.material_override = mat
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 28
	camera.position = Vector3(0, 0.68, 6.1)
	var off = await shot(body, Vector3.ZERO)
	var left = await shot(body, Vector3(-1,0,0))
	var right = await shot(body, Vector3(1,0,0))
	var brake = await shot(body, Vector3(0,1,0))
	var a = brightened(off, left)
	var b = brightened(off, right)
	var stop = brightened(off, brake)
	print("Rear lamp pixel counts ",a," ",b," ",stop)
	if not (a.x > 20 and b.y > 20 and a.x > a.y * 3 and b.y > b.x * 3 and stop.x > 20 and stop.y > 20):
		push_error("Expected a separate turn lamp on each side and two brake lamps")
		quit(1)
		return
	quit()

func shot(body, lights):
	body.set_instance_shader_parameter("lights", lights)
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func brightened(before: Image, after: Image) -> Vector2i:
	var count := Vector2i.ZERO
	for y in range(before.get_height()):
		for x in range(before.get_width()):
			if after.get_pixel(x,y).r - before.get_pixel(x,y).r > 0.08:
				count[int(x >= before.get_width()/2)] += 1
	return count

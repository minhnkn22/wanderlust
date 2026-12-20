extends SceneTree
# Test the real baked cabin without starting a game or touching a profile.
func _initialize():
	run.call_deferred()


func run():
	quit(1)
	var scenery := preload("res://scenery.gd").new()
	root.add_child(scenery)
	scenery.world = JSON.parse_string(FileAccess.get_file_as_string("res://data/cabin.json"))
	var car := Node3D.new()
	root.add_child(car)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation = Vector3(-.63, -.24, 0.)
	sun.light_energy = 2.5
	var lights := preload("res://vehicle_lights.gd").new()
	car.add_child(lights)
	var cabin := scenery.model("cockpit")
	car.add_child(cabin)
	var glass := preload("res://windshield.gd").new()
	cabin.add_child(glass)
	glass.setup(cabin)
	var original := {}
	for part in cabin.find_children("*", "MeshInstance3D", true, false):
		original[part] = part.get_active_material(0)
	lights.setup_cabin(cabin, sun, scenery.motion, glass.parts)
	for group in scenery.motion.values():
		for part in group:
			assert(part.get_active_material(0) == original[part])
	assert(not glass.parts.is_empty())
	for blade in glass.parts:
		assert(blade.node.get_active_material(0) == original[blade.node])
	var mapped := 0
	var packed := 0
	var shared := {}
	for part in original:
		var src = original[part]
		var dst = part.get_active_material(0)
		if src == dst: continue
		assert(src is StandardMaterial3D and dst is ShaderMaterial and dst.shader)
		assert(not src.transparency and not src.emission_enabled)
		assert(src.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL)
		assert(shared.get(src, dst) == dst)
		shared[src] = dst
		assert(dst.get_shader_parameter("base_map") == src.albedo_texture)
		assert(dst.get_shader_parameter("rough_map") == src.roughness_texture)
		assert(dst.get_shader_parameter("normal_map") == src.normal_texture)
		if src.normal_enabled:
			mapped += 1
			assert(is_equal_approx(dst.get_shader_parameter("relief"), src.normal_scale))
		if src.roughness_texture: packed += 1
	assert(mapped > packed and packed > 0)
	assert(lights.cabin_materials.size() == shared.size())
	for yaw in [1.372, -1.82]:
		car.rotation.y = yaw
		sun.visible = true
		lights.update(true, true, 1., 0., .75)
		for mat in lights.cabin_materials:
			var ray: Vector4 = mat.get_shader_parameter("sun")
			assert((car.basis * Vector3(ray.x, ray.y, ray.z)).is_equal_approx(sun.basis.z))
			assert(ray.w == 1. and mat.get_shader_parameter("aperture") == .75)
		sun.visible = false
		lights.update(true, true, 0., 1.)
		for mat in lights.cabin_materials:
			assert(mat.get_shader_parameter("sun").w == 0.)
			assert(mat.get_shader_parameter("day") == 0. and mat.get_shader_parameter("aperture") == 0.)
	print(shared.size(), " trim materials, ", mapped, " normal-mapped and ", packed,
		" roughness-mapped parts. Moving parts, two headings, aperture and night passed.")
	quit(0)

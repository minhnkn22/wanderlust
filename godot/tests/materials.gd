extends SceneTree
# Compare glTF float inputs with actual ArrayMesh output before drawing.
var scenery := preload("res://scenery.gd").new()
var atlas: Texture2D


func _init():
	quit(1)
	scenery.world = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	for spec in scenery.world.specs.values():
		if spec.alpha == 0.31: assert(not scenery.is_canopy(spec), "palm")
		# Legacy wash detection also needs the map and tint.
		if spec.get("additive", false) or (spec.unlit and spec.transparent): continue
		if spec.kind != "road" and spec.alpha != .31 and not scenery.is_canopy(spec): spec.map = null
	check_walls("r53")
	check_walls("r61")
	check_cards("r53")
	check_cards("-91_-21")
	assert(scenery.paving.size() == 2)
	for wet in [0., 1., .25, 0.]:
		scenery.animate({"speed":0, "rain":wet, "hour":14, "feet":Vector3.ZERO, "driving":true}, 0.)
		scenery.breeze(9.,wet)
		assert(scenery.wind_materials.size()>=2)
		for leaves in scenery.wind_materials:
			assert(leaves.get_shader_parameter("seconds")==9.)
			assert(leaves.get_shader_parameter("storm")==wet)
		for finish in scenery.paving:
			assert(finish.get_shader_parameter("binder") != null)
			assert(finish.get_shader_parameter("aggregate") != null)
			assert(finish.get_shader_parameter("wet") == wet and finish.get_shader_parameter("falling") == wet)
			assert(finish.get_shader_parameter("puddles") < 1.0, "ponds between the lanes")
	print("Asphalt and paint shared the rain cycle")
	scenery.free()
	quit(0)


func check_walls(id: String):
	var model := scenery.model(id)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var source = node.mesh.surface_get_material(0)
		var mat = node.get_active_material(0)
		if mat is StandardMaterial3D and mat.has_meta("glow"):
			assert(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert(mat.blend_mode == BaseMaterial3D.BLEND_MODE_ADD and not node.visible)
			continue
		assert(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		if mat is StandardMaterial3D:
			var plaster = scenery.world.specs[source.resource_name].kind == "wall"
			assert(mat.normal_enabled == plaster)
			if plaster:
				assert(mat.uv1_world_triplanar and is_equal_approx(mat.normal_scale,.55))
				assert(mat.normal_texture == scenery.texture("white_stucco_nor_gl.webp"))
	model.free()


func check_cards(id: String):
	var state := GLTFState.new()
	var bytes := FileAccess.get_file_as_bytes("res://data/" + id + ".glb.bin")
	assert(GLTFDocument.new().append_from_buffer(bytes, "", state) == OK)
	var sources := []
	for entry in state.get_meshes():
		var key = entry.mesh.get_surface_material(0).resource_name
		if scenery.world.specs[key].alpha == 0.245:
			sources.append(entry.mesh.get_surface_arrays(0))
	assert(not sources.is_empty())
	var model := scenery.model(id)
	var hdr := 0
	var worst := 0.0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mat = node.get_active_material(0)
		if not mat is ShaderMaterial or mat.shader != scenery.canopy_shader: continue
		if mat.get_shader_parameter("palm"):
			assert(is_equal_approx(mat.get_shader_parameter("cutoff"), .31))
			continue
		assert(is_equal_approx(mat.get_shader_parameter("cutoff"), 0.245))
		if atlas == null: atlas = mat.get_shader_parameter("atlas")
		assert(atlas != null and mat.get_shader_parameter("atlas") == atlas)
		var source: Array = sources.pop_front()
		var dest: Array = node.mesh.surface_get_arrays(0)
		assert(source[Mesh.ARRAY_INDEX] == dest[Mesh.ARRAY_INDEX])
		for i in source[Mesh.ARRAY_COLOR].size():
			var ref: Color = source[Mesh.ARRAY_COLOR][i]
			var encoded: Color = dest[Mesh.ARRAY_COLOR][i]
			var decoded := encoded * roundf(1.0 / encoded.a)
			if ref.v > 1.0: hdr += 1
			var delta := ref - decoded
			worst = maxf(worst, maxf(absf(delta.r), maxf(absf(delta.g), absf(delta.b))))
			assert(source[Mesh.ARRAY_NORMAL][i].dot(dest[Mesh.ARRAY_NORMAL][i]) > 0.999)
	assert(sources.is_empty() and hdr > 0 and worst < 0.02)
	print(id, " HDR vertices ", hdr, ", max linear RGB error ", worst)
	model.free()

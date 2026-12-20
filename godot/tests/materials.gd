extends SceneTree
# Compare glTF float inputs with actual ArrayMesh output before drawing.
var scenery := preload("res://scenery.gd").new()
var atlas: Texture2D


func _init():
	quit(1)
	scenery.world = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	for spec in scenery.world.specs.values():
		if spec.alpha == 0.31: assert(not scenery.is_canopy(spec), "palm")
		if not scenery.is_canopy(spec): spec.map = null
	check_cards("r53")
	check_cards("-91_-21")
	check_cabin()
	scenery.free()
	quit(0)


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


func check_cabin():
	var cabin = JSON.parse_string(FileAccess.get_file_as_string("res://data/cabin.json"))
	scenery.world.specs.merge(cabin.specs)
	scenery.world.rig.merge(cabin.rig)
	var model := scenery.model("cockpit")
	var normals := 0
	var packed_maps := 0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mat = node.get_active_material(0)
		var spec = cabin.specs[mat.resource_name]
		if not spec.get("normalMap"): continue
		assert(mat.normal_enabled and mat.normal_texture and mat.albedo_texture)
		assert(is_equal_approx(mat.normal_scale, spec.normalScale))
		assert(node.mesh.surface_get_arrays(0)[Mesh.ARRAY_TANGENT] != null)
		normals += 1
		if spec.get("roughnessMap"):
			assert(mat.roughness_texture and mat.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_GREEN)
			packed_maps += 1
	if OS.get_cmdline_user_args().has("--expect-scans"):
		assert(normals > packed_maps and packed_maps >= 4, "refresh the cockpit")
	print("Cockpit meshes with normals ", normals, ", with roughness maps ", packed_maps)
	model.free()

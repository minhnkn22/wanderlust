extends SceneTree
# Compare glTF float inputs with actual ArrayMesh output before drawing.
var scenery := preload("res://scenery.gd").new()
var atlas: Texture2D
var reef: StandardMaterial3D


func _init():
	quit(1)
	scenery.world = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	var rocks := OS.get_cmdline_user_args().has("--expect-rocks")
	for spec in scenery.world.specs.values():
		if spec.alpha == 0.31: assert(not scenery.is_canopy(spec), "palm")
		if rocks and spec.kind == "coastalRock": continue
		# Legacy wash detection also needs the map and tint.
		if spec.get("additive", false) or (spec.unlit and spec.transparent): continue
		if spec.kind != "road" and spec.alpha != .31 and not scenery.is_canopy(spec): spec.map = null
	if rocks:
		check_rocks("r53")
		check_rocks("r61")
		assert(scenery.reef_materials.size() == 1)
		for hour in [12, 21]:
			scenery.update_rock_light(hour, 0.0)
			assert((reef.emission_energy_multiplier > 0) == (hour == 12))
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
		if rocks: assert(is_equal_approx(reef.roughness,lerpf(1.,.47,wet)))
		for finish in scenery.paving:
			assert(finish.get_shader_parameter("binder") != null)
			assert(finish.get_shader_parameter("aggregate") != null)
			assert(finish.get_shader_parameter("rain") == wet)
	print("Asphalt and paint shared the rain cycle")
	check_cabin()
	scenery.free()
	quit(0)


func check_rocks(id: String):
	var model := scenery.model(id)
	var count := 0
	var aligned := 0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var source = node.mesh.surface_get_material(0)
		var mat = node.get_active_material(0)
		if mat is StandardMaterial3D and mat.has_meta("glow"):
			assert(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert(mat.blend_mode == BaseMaterial3D.BLEND_MODE_ADD and not node.visible)
			continue
		if scenery.world.specs[source.resource_name].kind != "coastalRock":
			assert(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			if mat is StandardMaterial3D:
				var plaster = scenery.world.specs[source.resource_name].kind == "wall"
				assert(mat.normal_enabled == plaster)
				if plaster:
					assert(mat.uv1_world_triplanar and is_equal_approx(mat.normal_scale,.55))
					assert(mat.normal_texture == scenery.texture("white_stucco_nor_gl.webp"))
			continue
		if not reef: reef = mat
		assert(mat == reef and mat.normal_enabled and mat.normal_texture and mat.albedo_texture)
		assert(mat.normal_scale == 1.0 and mat.roughness == 1.0 and mat.metallic == 0.0)
		assert(mat.diffuse_mode == BaseMaterial3D.DIFFUSE_LAMBERT and not mat.texture_repeat)
		assert(mat.cull_mode == BaseMaterial3D.CULL_DISABLED)
		assert(mat.emission_texture == mat.albedo_texture and mat.emission_enabled)
		assert(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert(not mat.disable_receive_shadows and not mat.next_pass)
		assert(node.mesh.surface_get_array_len(0) == 3102)
		assert(node.mesh.surface_get_array_index_len(0) == 3699 * 3)
		aligned += check_binormal(node.mesh)
		count += 1
	assert(count > 0 and aligned > count * 500, "Missing scan or invalid tangents in " + id)
	print(id, " coastal rocks ", count, ", aligned triangles ", aligned)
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


func check_cabin():
	var cabin = JSON.parse_string(FileAccess.get_file_as_string("res://data/cabin.json"))
	scenery.world.specs.merge(cabin.specs)
	scenery.world.rig.merge(cabin.rig)
	var model := scenery.model("cockpit")
	var normals := 0
	var packed_maps := 0
	var aligned := 0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mat = node.get_active_material(0)
		var spec = cabin.specs[mat.resource_name]
		if not spec.get("normalMap"): continue
		assert(mat.normal_enabled and mat.normal_texture and mat.albedo_texture)
		assert(is_equal_approx(mat.normal_scale, spec.normalScale))
		assert(node.mesh.surface_get_arrays(0)[Mesh.ARRAY_TANGENT] != null)
		assert(not spec.get("flipRows", false), "Re-export cockpit with geometry UV flip")
		aligned += check_binormal(node.mesh)
		normals += 1
		if spec.get("roughnessMap"):
			assert(mat.roughness_texture and mat.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_GREEN)
			packed_maps += 1
	if OS.get_cmdline_user_args().has("--expect-scans"):
		assert(normals > packed_maps and packed_maps >= 4, "refresh the cockpit")
	if normals: assert(aligned > 0)
	print("Aligned triangles ", aligned)
	print("Cockpit meshes with normals ", normals, ", with roughness maps ", packed_maps)
	model.free()


# Godot generates the binormal along decreasing exported V. That must
# correspond to increasing Three.js V for the original unflipped scans.
func check_binormal(mesh: Mesh) -> int:
	var arrays := mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var measured := 0
	for k in range(0, indices.size(), 3):
		var i := indices[k]
		var j := indices[k+1]
		var l := indices[k+2]
		var a := uv[j] - uv[i]
		var b := uv[l] - uv[i]
		if absf(a.cross(b)) < 1e-9: continue
		var source_v := ((points[j]-points[i])*b.x - (points[l]-points[i])*a.x) / a.cross(b)
		var t := Vector3(tangents[4*i], tangents[4*i+1], tangents[4*i+2])
		var alignment := normals[i].cross(t).dot(source_v.normalized()) * tangents[4*i+3]
		if absf(alignment) < 0.99: continue
		assert(alignment > 0.0, "Inverted normal map V")
		measured += 1
	return measured

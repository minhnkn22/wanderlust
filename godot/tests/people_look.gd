extends SceneTree
# How the cast is dressed: the right tangents for their normal maps, the
# shared character shading with its bake, and real aprons on both members of
# staff. With --economy, the plain materials and the painted aprons.
var camera := Camera3D.new()
var car := Node3D.new()
var feet := Vector3(-1250, 0.019, 120)
var facing := 0.0
var driving := false
var driver_view := false
var walking := false
var seated := false
var sips := 0
var sip_time := 0.0


func _initialize():
	# A broken assertion stops this function before the last line.
	run.call_deferred()


func run():
	var args := OS.get_cmdline_user_args()
	if args.has("--compatibility"): assert(RenderingServer.get_current_rendering_method() == "gl_compatibility")
	var plain := args.has("--economy") or RenderingServer.get_current_rendering_method() != "forward_plus"
	for node in [camera, car]: root.add_child(node)
	camera.position = feet
	var people = load("res://people.gd").new()
	root.add_child(people)
	people.setup(self)
	people.select_avatar("pm")
	people.select_avatar("pf")
	var worst := 0.0
	var aprons := 0
	var heads := 0
	for actor in people.crew + people.actors.values():
		for mesh in actor.root.find_children("*", "MeshInstance3D", true, false):
			if not mesh.skin: continue
			if mesh.name == "Garment":
				aprons += 1
				assert(actor.spec.has("apron"))
				assert(mesh.get_node(mesh.skeleton) == actor.face.rig)
				continue
			var error := lean(mesh.mesh.surface_get_arrays(0))
			worst = maxf(worst, error)
			assert(error < 25.0, "%s %s: tangents lean %.1f degrees" % [actor.root.name, mesh.name, error])
			var material: Material = mesh.get_active_material(0)
			if plain:
				assert(material is StandardMaterial3D and material.albedo_texture != null)
				continue
			assert(material is ShaderMaterial)
			assert(material.get_shader_parameter("texture_albedo") != null)
			var arrays: Array = mesh.mesh.surface_get_arrays(0)
			assert(arrays[Mesh.ARRAY_COLOR].size() == arrays[Mesh.ARRAY_VERTEX].size())
			if material.resource_name.ends_with("_body") and not actor.get("spec", {}).has("apron"):
				assert(material.get_shader_parameter("tuck") == 0.0, "Tucked shirt without apron")
			if material.resource_name.ends_with("_head"):
				heads += 1
				assert(material.get_shader_parameter("has_normal"))
				assert(material.get_shader_parameter("iris") != Vector4.ZERO)
				# Two eyeballs, found on this face and nowhere else.
				var eyes := 0
				for c in arrays[Mesh.ARRAY_COLOR]: eyes += int(c.b > 0.5)
				assert(eyes > 80 and eyes < 400, "%d eye vertices" % eyes)
				assert(absf(material.get_shader_parameter("iris").z - 2.8) < 0.3)
	if not plain:
		var needed := {}
		for info in people.catalog.actors.values():
			for maps in info.maps.values():
				for file in maps.values(): needed[file] = true
		assert(people.textures.size() == needed.size(), "Loaded unused fallback textures")
	assert(heads == (0 if plain else people.crew.size() + people.actors.size()))
	assert(aprons == (0 if plain else 2), "%d aprons" % aprons)
	# An awake lid rests on the iris. A person out of sight costs nothing.
	var face = people.crew[0].face
	var lid: int = face.ids.LEyeBlinkTop
	var open: float = face.rig.get_bone_rest(lid).origin.x
	face.sample(people.crew[0].root, 3.0 - face.phase, 0.0, true, feet, false, false)
	var drop: float = open - face.rig.get_bone_pose_position(lid).x
	assert(drop > 0.002 and drop < 0.005, "The lid rests %.4f m down" % drop)
	print("People look passed. Tangents within %.1f degrees, %d aprons" % [worst, aprons])
	people.free()
	quit()


# Mean angle between the stored tangents and the direction the texture runs.
func lean(arrays: Array) -> float:
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var tangent: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var total := 0.0
	var sum := 0.0
	for t in range(0, index.size(), 3):
		var a := index[t]
		var e1 := at[index[t + 1]] - at[a]
		var e2 := at[index[t + 2]] - at[a]
		var d1 := uv[index[t + 1]] - uv[a]
		var d2 := uv[index[t + 2]] - uv[a]
		var det := d1.x * d2.y - d1.y * d2.x
		if absf(det) < 1e-10: continue
		var mean := Vector3.ZERO
		for k in 3: mean += Vector3(tangent[index[t + k] * 4], tangent[index[t + k] * 4 + 1], tangent[index[t + k] * 4 + 2])
		var weight := e1.cross(e2).length()
		total += weight
		sum += weight * rad_to_deg(((e1 * d2.y - e2 * d1.y) / det).angle_to(mean))
	return sum / total

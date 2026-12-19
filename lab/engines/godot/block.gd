extends Node3D

var host
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var sky := ProceduralSkyMaterial.new()
var env := Environment.new()
var walker: Node3D
var animation: AnimationPlayer
var idle := {}
var textures := {}
var car: Node3D
var block: Node3D
var light_index := -1
var lights
var crowd := []
var templates := []


func _ready():
	if OS.has_feature("web"):
		host = JavaScriptBridge.get_interface("window").parent
		lights = host.lights
	add_child(camera)
	add_child(sun)
	var lamp = OmniLight3D.new()
	lamp.light_color = Color.html("#ffdaaa")
	lamp.position = Vector3(6, 3.2, 0)
	lamp.omni_range = 6.5
	lamp.light_energy = 4.8
	add_child(lamp)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 52
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_normal_bias = 0.55
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment = env


func load_glb(bytes: PackedByteArray):
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var error := doc.append_from_buffer(bytes, "", state)
	if error != OK:
		if host:
			host.fail("godot", "GLB import failed (%d)" % error)
		push_error("GLB import failed (%d)" % error)
		set_process(false)
		return
	var root := doc.generate_scene(state)
	# The runtime importer leaves untextured vertex-painted batches white
	# on the compatibility renderer unless explicitly enabled.
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh = node.mesh
		for i in mesh.get_surface_count():
			var mat = mesh.surface_get_material(i)
			# Runtime GLB imports bypass the editor's mipmap generation.
			if mat and mat.albedo_texture:
				var texture = mat.albedo_texture
				if not textures.has(texture):
					var image = texture.get_image()
					if image and not image.has_mipmaps() and image.generate_mipmaps() == OK:
						textures[texture] = ImageTexture.create_from_image(image)
					else:
						textures[texture] = texture
				mat.albedo_texture = textures[texture]
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			if mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
				if not mat:
					mat = StandardMaterial3D.new()
					mesh.surface_set_material(i, mat)
				mat.vertex_color_use_as_albedo = true
				mat.vertex_color_is_srgb = false
	add_child(root)
	return root


func _process(_delta):
	if block == null:
		if not host.assetsReady:
			return
		if not import_scene(
			JavaScriptBridge.js_buffer_to_packed_byte_array(host.streetBytes),
			JavaScriptBridge.js_buffer_to_packed_byte_array(host.vehicleBytes),
			JavaScriptBridge.js_buffer_to_packed_byte_array(host.walkerBytes),
			JavaScriptBridge.js_buffer_to_packed_byte_array(host.guestBytes),
			JavaScriptBridge.js_buffer_to_packed_byte_array(host.localBytes)
		):
			return
	apply_pose(str(host.frameData).split_floats(","))
	host.tick("godot", get_viewport().size.x, get_viewport().size.y)


func import_scene(street_bytes, car_bytes, person_bytes, guest_bytes, local_bytes):
	block = load_glb(street_bytes)
	car = load_glb(car_bytes)
	walker = load_glb(person_bytes)
	var guest = load_glb(guest_bytes)
	var local = load_glb(local_bytes)
	if not car or not block or not walker or not guest or not local:
		return false
	guest.visible = false
	local.visible = false
	templates = [walker, guest, local, guest, walker, local, guest, local]
	var players = walker.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		animation = players[0]
		for rig in walker.find_children("*", "Skeleton3D", true, false):
			var transforms = []
			for bone in rig.get_bone_count():
				transforms.append(rig.get_bone_pose(bone))
			idle[rig] = transforms
	return animation != null


func apply_pose(p):
	var count = int((p.size() - 20) / 5.0)
	while crowd.size() < count:
		var actor = templates[crowd.size() % templates.size()].duplicate()
		add_child(actor)
		var player = actor.find_children("*", "AnimationPlayer", true, false)[0]
		player.play("Walk", -1, 0)
		crowd.append([actor, player])
	for i in crowd.size():
		var actor = crowd[i][0]
		actor.visible = i < count
		if i < count:
			var k = 20 + i * 5
			actor.position = Vector3(p[k], p[k + 1], p[k + 2])
			actor.rotation.y = p[k + 3]
			crowd[i][1].seek(p[k + 4], true)
	camera.position = Vector3(p[0], p[1], p[2])
	camera.look_at(Vector3(p[3], p[4], p[5]))
	camera.fov = p[6]
	car.position = Vector3(p[7], p[8], p[9])
	car.rotation = Vector3(p[10], p[11], p[12])
	walker.position = Vector3(p[14], p[15], p[16])
	walker.rotation.y = p[17]
	walker.visible = p[18] > 0
	if animation:
		if p[19] >= 0:
			if not animation.is_playing():
				animation.play("Walk", -1, 0)
			animation.seek(p[19], true)
		elif animation.is_playing():
			animation.stop(true)
			for rig in idle:
				for bone in rig.get_bone_count():
					rig.set_bone_pose(bone, idle[rig][bone])
	if light_index != int(p[13]):
		light_index = int(p[13])
		var lighting = lights[light_index]
		sun.look_at(-Vector3(lighting.x, lighting.y, lighting.z))
		sun.light_color = Color.html(lighting.sun)
		sun.light_energy = lighting.intensity * 0.72
		env.ambient_light_color = Color.html(lighting.ambient)
		env.ambient_light_energy = lighting.fill
		sky.sky_top_color = Color.html(lighting.top)
		sky.sky_horizon_color = Color.html(lighting.horizon)
		sky.sky_curve = 0.28
		sky.ground_horizon_color = sky.sky_horizon_color

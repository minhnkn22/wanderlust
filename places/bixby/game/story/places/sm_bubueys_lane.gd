extends Node3D
## The lane before Bubuey's, in the court's frame (plan.json): what sources/venues/sm_bubueys/street.py draws, and the trees behind it. sm_bubueys.gd mounts it under its court.
## Five draws and the trees: paints and signs in one, blades of grass, ivy, the mesh of the fence, the ground.
const Pictures := preload("res://addons/anka_world/pictures.gd")
const Grove := preload("res://addons/anka_world/planting/grove.gd")
const HERE := "res://data/story/sm_bubueys"
const TREES := "res://data/story/sm_bubueys/trees"

var told := {}
var grove: Node3D


## `asphalt` is a scanned ground, as sm_bubueys.gd has it: what has happened to it is multiplied over it.
func lay(asphalt: StandardMaterial3D) -> void:
	if not FileAccess.file_exists(HERE.path_join("lane.json")): return
	told = JSON.parse_string(FileAccess.get_file_as_string(HERE.path_join("lane.json")))
	_things()
	_ground(asphalt)
	_trees()


func _things() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(HERE.path_join("lane.glb.bin")), "", state) != OK:
		push_error("The lane cannot be read")
		return
	var scene := doc.generate_scene(state)
	add_child(scene)
	var sheet := _picture("lane.png")
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for i in node.mesh.get_surface_count(): node.set_surface_override_material(i, _material(node.mesh.surface_get_material(i).resource_name, sheet))


func _material(finish: String, sheet: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_texture = sheet
	m.roughness = 1.0
	m.metallic_specular = .4
	match finish:
		"things":
			m.roughness_texture = sheet
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
		"leaves":
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = .42
			m.metallic_specular = .25
			m.roughness = .7
		"blades":
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.metallic_specular = .2
		"link":
			m.albedo_texture = _picture("link.png")
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.texture_repeat = true
	return m


func _picture(name: String) -> Texture2D:
	var at := HERE.path_join(name)
	return load(at) if ResourceLoader.exists(at) else Pictures.load_texture(at)


func _ground(m: StandardMaterial3D) -> void:
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	m.detail_albedo = _picture("lot.jpg")
	var at := Rect2(told.lot[0], told.lot[1], told.lot[2], told.lot[3])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		var p := at.position + c * at.size
		st.set_uv(p)
		st.set_uv2(c)
		st.add_vertex(Vector3(p.x, .008, p.y))
	st.generate_tangents()
	var mesh := MeshInstance3D.new()
	mesh.name = "Lot"
	mesh.mesh = st.commit()
	mesh.material_override = m
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _trees() -> void:
	if not FileAccess.file_exists(TREES.path_join("planting.json")): return
	grove = Grove.new()
	grove.name = "Trees"
	add_child(grove)
	if not grove.open(TREES, {"near": 12.0, "mid": 60.0, "breeze": .06, "mid_shadows": false}): return
	var rows := {}
	for t: Array in told.trees:
		if not rows.has(t[0]): rows[t[0]] = PackedFloat32Array()
		rows[t[0]].append_array([t[1], 0.0, t[2], t[1] * 7.0, t[3]])
	for kind: String in rows: grove.plant(kind, rows[kind])
	grove.finish()


## As the court's own plants: the light on level ground, and where the eye is.
func light(day: Vector3) -> void:
	if grove: grove.light(day)


func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if grove and camera: grove.update(to_local(camera.global_position))

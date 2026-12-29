extends SceneTree
# see.gd -- FOLDER OUT x,y,z,tx,ty,tz ... : houses alone on their ground, in the light of a clear morning
const Homes := preload("res://addons/anka_world/architecture/homes.gd")
func _init() -> void: run.call_deferred()
func run() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(1280, 720)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); var e := env.environment
	e.background_mode = Environment.BG_SKY; e.sky = Sky.new(); var s := ProceduralSkyMaterial.new(); s.sky_top_color = Color(.2, .36, .66); s.sky_horizon_color = Color(.66, .74, .82); s.ground_horizon_color = Color(.5, .47, .42); s.ground_bottom_color = Color(.3, .28, .25); e.sky.sky_material = s
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.look_at_from_position(Vector3(-0.55, .62, -0.35) if a[0].ends_with("w") else Vector3(.6, .62, -.25), Vector3.ZERO); sun.light_energy = 1.5; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 160; root.add_child(sun)
	var homes := Homes.new(); root.add_child(homes)
	print(homes.open(a[0])); homes.light(Color(.2, .36, .7), Color(.6, .7, .8), 1.0, 0.0)
	var floor_ := MeshInstance3D.new(); var g := FileAccess.get_file_as_bytes(a[0]+"/ground.bin").to_float32_array(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := int(g[0]); var h := int(g[1]); var at := Vector2(g[2], g[3]); var step := g[4]
	for j in h: for i in w: st.set_normal(Vector3.UP); st.add_vertex(Vector3(at.x+i*step, g[5+j*w+i], at.y+j*step))
	for j in h-1: for i in w-1: for k in [0, 1, w, 1, w+1, w]: st.add_index(j*w+i+k)
	floor_.mesh = st.commit(); var m := StandardMaterial3D.new(); m.albedo_color = Color(.36, .35, .27); m.cull_mode = BaseMaterial3D.CULL_DISABLED; floor_.material_override = m; root.add_child(floor_)
	var cam := Camera3D.new(); cam.fov = 58; cam.far = 900; root.add_child(cam); cam.make_current()
	var k := 0
	for one in a.slice(2):
		var v := one.split_floats(","); cam.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
		for i in 6: await process_frame
		root.get_texture().get_image().save_png("%s_%d.png" % [a[1], k]); k += 1
	print(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " draws"); quit()

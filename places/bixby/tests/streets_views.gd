extends SceneTree
## The streets as whoever drives sees them, every 250 m from Dewey Street to Berkeley Street, and from high above each of these places:
##   GODOT --path GAME [--rendering-method gl_compatibility] --script tests/streets_views.gd -- OUT [NAME,NAME] [hour=9.5] [above] [eye=x,y,z,tx,ty,tz] [air=.06,0] (aerosol depth, haze)
## The names are those of streets_views.json: metres from Dewey Street. Judge the light in Forward+ or in a browser: this renderer on the desktop burns out in the sun.
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
const Town := preload("res://addons/anka_world/streets/town.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	create_timer(100.0).timeout.connect(func(): push_error("The views took too long"); quit(1))
	var words := OS.get_cmdline_user_args()
	var out: String = words[0]
	var spots: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path(get_script().resource_path).get_base_dir().path_join("streets_views.json")))
	var names: Array = spots.keys()
	var hour := 9.5
	var free := []
	var air := PackedFloat64Array([.06, 0.0])
	for w in words.slice(1):
		if w.begins_with("hour="): hour = float(w.trim_prefix("hour="))
		elif w.begins_with("air="): air = w.trim_prefix("air=").split_floats(",")
		elif w.begins_with("eye="): free.append(w.trim_prefix("eye=").split_floats(","))
		elif w != "above": names = Array(w.split(",")).filter(func(n): return spots.has(n))
	root.size = Vector2i(1280, 720)
	var rig := Rig.new()
	root.add_child(rig)
	rig.setup({"atmosphere": {"aerosol_depth": air[0]}})
	rig.haze = air[1]
	rig.sun.shadow_enabled = true
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	root.add_child(world)
	rig.sun_direction = Clock.new(34.02, 20.0, hour).sun()
	rig.update_light()
	rig.update_sky()
	var town := Town.new()
	root.add_child(town)
	town.open("res://data/story/sm")
	var streets: Node3D = load("res://story/places/sm_streets.tscn").instantiate()
	root.add_child(streets)
	streets.dress(town)
	if streets.has_method("lit_by"): streets.lit_by(rig)
	var venue: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/venues/sm_dewey.json"))
	var block: Node3D = load(venue.outside).new()
	block.transform = Transform3D(Basis(Vector3.UP, venue.yaw), Vector3(venue.at[0], venue.at[1], venue.at[2]))
	root.add_child(block)
	block.lit_by(rig)
	var camera := Camera3D.new()
	camera.near = .1
	camera.far = 3000.0
	camera.fov = 58.0
	root.add_child(camera)
	camera.make_current()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var tag := "gl" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "fp"
	var views := []
	for n in ([] if free else names):
		var s: Array = spots[n]
		var at := Vector3(s[0], s[1] if s[1] != null else town.footing.base(s[0], s[2]), s[2])
		var way := Vector3(s[3], 0, s[4])
		views.append([n, at + Vector3(0, 1.25, 0) - way.cross(Vector3.UP) * .35, at + way * 30.0 + Vector3(0, 1.0, 0)])
		if words.has("above"): views.append([n + "_above", at + way * 20.0 + Vector3(0, 90, 0), at + way * 20.01])
	for i in free.size():
		var f: PackedFloat64Array = free[i]
		var e := Vector3(f[0], 0, f[2])
		var t := Vector3(f[3], 0, f[5])
		views.append(["free%d" % i, e + Vector3(0, town.footing.base(e.x, e.z) + f[1], 0), t + Vector3(0, town.footing.base(t.x, t.z) + f[4], 0)])
	for v in views:
		var steep: bool = absf((v[2] - v[1]).normalized().y) > .98
		camera.look_at_from_position(v[1], v[2], Vector3.FORWARD if steep else Vector3.UP)
		town.fill(v[1])
		if streets.has_method("arrive"): streets.arrive()
		for i in 6: await process_frame
		var from := Time.get_ticks_usec()
		for i in 20: await process_frame
		var spent := (Time.get_ticks_usec() - from) / 20000.0
		var what := RenderingServer
		print("%s %s: %d draws, %d triangles, %.0f MB pictures, %.0f MB meshes, %.1f ms" % [tag, v[0], what.get_rendering_info(what.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), what.get_rendering_info(what.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			what.get_rendering_info(what.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, what.get_rendering_info(what.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0, spent])
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out.path_join("%s_%s.jpg" % [v[0], tag]), .92)
	quit()

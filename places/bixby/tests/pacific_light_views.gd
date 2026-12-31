extends SceneTree
## Draws Bixby, or the Golden Gate with FORT=1, by hour, from Git's own ground, sea, hills and bridges with plain stand-ins for the scans, which are not in Git. No plants, no traffic.
##   godot --path game --audio-driver Dummy --disable-render-loop --disable-vsync --script ../tests/pacific_light_views.gd -- OUT before|after|lean NAME:lat:lon:hour:x:y:z:yaw:pitch[:day] ...
## With TIME=1 it also prints the milliseconds that each view takes.
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
const Road := preload("res://addons/anka_world/onward/road.gd")
const Air := preload("res://story/pacific_light.gd")
class Scans extends RefCounted:
	var folder := "made"
	var rows := {}
	func _init() -> void:
		for one in ["grass_ground", "dry_ground_rocks", "rock_face_03", "aerial_rocks_02", "forest_leaves_04"]: rows[one] = {"metres": [3.0, 3.0]}
	func image(name: String, part: String) -> Image:
		var i := Image.create(256, 256, false, Image.FORMAT_RGBA8)
		i.fill(Color(0.5, 0.5, 1.0) if part == "nor_gl" else Color.WHITE)
		i.convert(Image.FORMAT_RGBA8)
		i.generate_mipmaps()
		return i
var FORT := OS.get_environment("FORT") != ""
func plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m
func steel(where: Dictionary) -> void:
	var bridge = load("res://addons/anka_world/streets/suspension.gd").new()
	root.add_child(bridge)
	print("bridge ", bridge.open("res://data/story/sf_fort/bridge"))
	bridge.position = Vector3(where.at[0], where.at[1], where.at[2])
	bridge.rotation.y = deg_to_rad(float(where.bearing))
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var after := args[1] != "before"
	var rig := Rig.new()
	root.add_child(rig)
	rig.setup(Air.profile() if after else {"atmosphere": {"aerosol_depth": 0.06}})
	rig.sun.directional_shadow_max_distance = 90.0
	rig.sun.shadow_enabled = true
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	root.add_child(world)
	var camera := Camera3D.new()
	camera.fov = 62
	camera.near = 0.05
	camera.far = 300000.0
	root.add_child(camera)
	var air := Air.new()
	if after:
		root.add_child(air)
		air.setup(rig)
		if args[1] == "lean": air.veiled = false
	var place: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(("res://data/story/sf_fort/place.json" if FORT else "res://data/place.json")))
	place.look.ground.erase("litter")
	var road := Road.new()
	var g := plain(Color(0.62, 0.6, 0.56))
	var r := plain(Color(0.2, 0.2, 0.21))
	var fin := {}
	for k in ["road", "concrete_road"]: fin[k] = r
	fin.line_centre = plain(Color(0.8, 0.6, 0.1)); fin.line_edge = plain(Color(0.8, 0.8, 0.78))
	var br := {}
	for k in ["concrete", "masonry", "pale_concrete", "ashlar", "slate", "cover", "steel"]: br[k] = g
	road.look = {"scans": Scans.new(), "ground": place.look.ground, "sea": place.sea, "bind": rig.bind, "finishes": fin, "bridges": br, "hills": place.look.get("hills", []), "scrub": 60.0}
	root.add_child(road)
	# That stretch alone.
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/sf_fort/road.json" if FORT else "res://data/road.json"))
	rows = [rows[0]]
	rows[0].ends = []
	var one_road := FileAccess.open("user://one_road.json", FileAccess.WRITE)
	one_road.store_string(JSON.stringify(rows))
	one_road.close()
	assert(road.open("user://one_road.json", "res://data/story/sf_fort" if FORT else "res://data/stretches"))
	camera.make_current()
	assert(road.start("fort_point" if FORT else "bixby", Vector3(410, 26.8, 398) if FORT else Vector3(-66, 87, -166), 1200.0))
	if FORT: steel(place.bridge)
	var clock := Clock.new(36.37, 20.0, 8.0)
	for one in args.slice(2):
		var p := one.split(":")
		var eye := Vector3(float(p[4]), float(p[5]), float(p[6]))
		var where: Vector2 = Air.place({"latitude": float(p[1]), "longitude": float(p[2])}, eye)
		clock.latitude = where.x
		clock.hour = float(p[3])
		camera.position = Vector3(float(p[4]), float(p[5]), float(p[6]))
		camera.rotation = Vector3(deg_to_rad(float(p[8])), deg_to_rad(float(p[7])), 0)
		if after:
			air.settle()
			print(p[0], " ", air.tell(where, clock.hour, camera.position.y, int(p[9]) if p.size() > 9 else 1, 20.0))
		rig.sun_direction = clock.sun()
		rig.update_light()
		rig.update_sky()
		road.light(rig.sky_light() + rig.sun_light() * 0.3, rig.sun_direction, 0.0)
		for i in 6:
			road.follow(0.016, camera.position)
			for k in 40:
				if road.hills == null or road.hills.complete(): break
				road.follow(0.016, camera.position)
				OS.delay_msec(5)
			if after: air.follow(0.016, camera.position, where)
			await process_frame
			RenderingServer.force_draw(false, 0.016)
		if after: air.follow(400.0, camera.position, where)
		else: rig.time = 400.0
		RenderingServer.global_shader_parameter_set("anka_cloud_clock", 400.0)
		for i in 3:
			await process_frame
			RenderingServer.force_draw(false, 0.016)
		root.get_texture().get_image().save_png(out.path_join(p[0] + ".png"))
		if OS.get_environment("TIME") != "":
			# Reading one point back makes the graphics card finish.
			var began := Time.get_ticks_usec()
			for i in 60: RenderingServer.force_draw(false, 0.016)
			root.get_texture().get_image()
			print("%s %s: %.2f ms a frame over 60" % [p[0], args[1], (Time.get_ticks_usec() - began) / 60000.0])
	quit()

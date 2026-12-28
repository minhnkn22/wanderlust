extends Node3D
## Fort Point as the story will show it, without the story: the stretch of data/story/sf_fort on the engine's road, and the place's own things.
##
##   godot --path VIEW res://place.tscn -- --capture FOLDER [--hours 8.1,18.4,22] [--only fort,under] [--haze 0.8] [--declination -21]
##
## VIEW is a folder with this script, place.tscn, Atum World's addons, the game's `data/story/sf_fort`, `story/places/sf_fort_point.gd` and `assets/scans` (place_page.sh makes it).
## In a browser the page may ask for a picture: `atumLook.show("fort", 18.4)`, then `atumLook.done` holds what it cost.
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
const Scanned := preload("res://addons/anka_world/environment/scanned.gd")
const Road := preload("res://addons/anka_world/onward/road.gd")
const Place := preload("res://story/places/sf_fort_point.gd")
const HERE := "res://data/story/sf_fort/"
const HOURS := [8.1, 18.4, 22.0]
## Where the eye stands and where it looks, as s along the bridge from the south tower, t across (east) and the height;
## with `eye` the height is that of the ground there and so much more.
const VIEWS := [
	# Where the two photographs of `photos/` were taken, on Marine Drive east of the fort.
	{"id": "shore", "at": [-585, 365, 0], "eye": 1.6, "look": [-190, 0, 74], "fov": 42},
	# On the asphalt behind the chain, as CaryXz5 stood, and on the heap below the wall, as David Ball did.
	# Both looked level, with a lens that sees some 45 degrees from top to bottom once the picture is cut to 16 by 10.
	{"id": "wall", "p": [188, -153.2], "eye": 1.5, "look": [-190, 0, 40], "fov": 46},
	{"id": "heap", "p": [300, -160.8], "eye": 1.7, "look": [-330, 0, 45], "fov": 46},
	# `p`: metres east and north of the fort's middle (37.8105 N, 122.4770 W), as grid.py has them.
	# Before the fort's long face, where the road turns round.
	{"id": "fort", "p": [62, -52], "eye": 1.6, "look": [-330, 20, 40], "fov": 70},
	# Where Marine Drive runs up to the fort, past the cars that stand there, to the cypresses on the bluff.
	{"id": "lot", "p": [85, -121.5], "eye": 1.6, "look": [-380, 30, 30], "fov": 65},
	# At the sea wall east of the fort, up to the arch and the tower.
	{"id": "under", "p": [48, 30], "eye": 1.6, "look": [-150, 0, 110], "fov": 75},
	{"id": "marin", "p": [40, 22], "eye": 1.6, "look": [900, 200, 60], "fov": 50},
	# Round the bend where Long Avenue meets Marine Drive, from the car.
	{"id": "bend", "p": [499, -236], "eye": 1.2, "look": [100, 0, 90], "fov": 55},
	{"id": "drive", "p": [262, -168], "eye": 1.2, "look": [0, 0, 100], "fov": 55},
	{"id": "above", "at": [-700, 500, 160], "look": [-380, 60, 0], "fov": 60},
]

var rig := Rig.new()
var clock := Clock.new(37.81, 10.0, 8.0)
var road := Road.new()
var place: Place
var camera := Camera3D.new()
var views := VIEWS
var _asked := PackedStringArray()
var _show: JavaScriptObject


func _ready() -> void:
	add_child(rig)
	rig.setup({"atmosphere": {"aerosol_depth": 0.08}})
	rig.sun.shadow_enabled = true
	rig.sun.directional_shadow_max_distance = 300.0
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	add_child(world)
	var args := _words()
	if args.has("--haze"): rig.haze = float(args[args.find("--haze") + 1])
	if args.has("--declination"): clock.declination = float(args[args.find("--declination") + 1])
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HERE + "place.json"))
	var scans := Scanned.open("res://assets/scans")
	var plain := func(colour: Color) -> StandardMaterial3D:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colour
		mat.roughness = 0.9
		return mat
	road.look = {"scans": scans, "ground": facts.look.ground, "sea": facts.sea, "bind": rig.bind, "reach": 4000.0,
		"finishes": {"road": scans.surface("clean_asphalt"), "line_centre": plain.call(Color(0.62, 0.40, 0.05)), "pavement": plain.call(Color(0.42, 0.41, 0.39)), "line_edge": plain.call(Color(0.66, 0.66, 0.63))}}
	for more: String in ["plants", "cars"]:
		if facts.look.has(more): road.look[more] = facts.look[more]
	add_child(road)
	if not road.open(HERE + "road.json", HERE.trim_suffix("/")):
		push_error("no road")
		get_tree().quit(1)
		return
	camera.near = 0.3
	camera.far = 60000.0
	add_child(camera)
	camera.current = true
	var first := Vector3(-157.5, 5.0, -139.0)
	if not road.start("fort_point", first, 4000.0):
		push_error("no stretch")
		get_tree().quit(1)
		return
	# After the road, whose ground the place's stones lie on, as the story mounts it.
	place = Place.new()
	add_child(place)
	place.lit_by(rig)
	show_view(0, HOURS[0])
	if args.has("--capture"): capture.call_deferred(args[args.find("--capture") + 1], args)
	if OS.has_feature("web"):
		_show = JavaScriptBridge.create_callback(func(asked_for: Array) -> void: _picture(str(asked_for[0]), float(asked_for[1])))
		var look: JavaScriptObject = JavaScriptBridge.create_object("Object")
		look.show = _show
		look.views = JSON.stringify(views.map(func(v): return v.id))
		JavaScriptBridge.get_interface("window").atumLook = look


func _process(dt: float) -> void:
	if road.here: road.follow(dt, camera.position)


func _words() -> PackedStringArray:
	if not _asked.is_empty() or not OS.has_feature("web"): return _asked if not _asked.is_empty() else OS.get_cmdline_user_args()
	for pair in str(JavaScriptBridge.eval("location.search.slice(1)", true)).split("&", false):
		_asked.append("--" + pair.get_slice("=", 0))
		if pair.contains("="): _asked.append(pair.get_slice("=", 1).uri_decode())
	if _asked.is_empty(): _asked.append("--")
	return _asked


func _eye(view: Dictionary) -> Vector3:
	var at := Vector3(view.p[0] - 202.536, 0.0, -110.993 - view.p[1]) if view.has("p") else place.along(view.at[0], view.at[1], view.at[2])
	if view.has("eye") and road.here: at.y = road.height_at(at.x, at.z) + float(view.eye)
	return at


func show_view(i: int, hour: float) -> void:
	var view: Dictionary = views[i]
	camera.fov = view.get("fov", 62.0)
	camera.look_at_from_position(_eye(view), place.along(view.look[0], view.look[1], view.look[2]))
	clock.hour = hour
	rig.sun_direction = clock.sun()
	rig.update_light()
	rig.update_sky()
	road.light(rig.sky_light() + rig.sun_light() * 0.3, rig.sun_direction, 0.45 * smoothstep(0.12, -0.08, rig.sun_direction.y))
	road.fill(camera.position, 4000.0)
	place.light()


func _cost() -> Dictionary:
	return {
		"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"triangles": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"video_mb": snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"frame_ms": snappedf(1000.0 / maxf(Engine.get_frames_per_second(), 1.0), 0.1),
	}


func _settle() -> void:
	for k in 14:
		rig.update_light()
		rig.update_sky()
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _picture(id: String, hour: float) -> void:
	var look: JavaScriptObject = JavaScriptBridge.get_interface("window").atumLook
	look.done = null
	for i in views.size():
		if views[i].id != id: continue
		show_view(i, hour)
		await _settle()
		var cost := _cost()
		cost.merge({"view": id, "hour": hour})
		look.done = JSON.stringify(cost)
		return
	look.done = JSON.stringify({"view": id, "missing": true})


func capture(folder: String, args: PackedStringArray) -> void:
	var hours := HOURS
	if args.has("--hours"): hours = Array(args[args.find("--hours") + 1].split(",")).map(func(h): return float(h))
	var only := args[args.find("--only") + 1].split(",") if args.has("--only") else PackedStringArray()
	DirAccess.make_dir_recursive_absolute(folder)
	var numbers := {}
	for i in views.size():
		if only.size() and not views[i].id in only: continue
		for hour: float in hours:
			show_view(i, hour)
			await _settle()
			var name := "%s_%s" % [views[i].id, str(hour).replace(".", "")]
			get_viewport().get_texture().get_image().save_png(folder.path_join(name + ".png"))
			numbers[name] = _cost()
	FileAccess.open(folder.path_join("numbers.json"), FileAccess.WRITE).store_string(JSON.stringify(numbers, " "))
	print("%d pictures in %s" % [numbers.size(), folder])
	get_tree().quit()

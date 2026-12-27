extends Node3D
## A place of the story and its block by themselves (Bubuey's, unless `--place` names another), to look at and to photograph: the town of data/story/sm_berkeley, the place, the sun.
##
##   godot --path game res://story/places/look.tscn -- --capture FOLDER [--hours 8,12,16.6,18.6] [--only seat,counter]
##
## draws every view of data/story/sm_bubueys/place.json at each hour into FOLDER/VIEW_HOUR.png and writes numbers.json beside
## them: draw calls, triangles, graphics memory and the time a frame takes. Without --capture it shows the first view and
## the arrow keys go through the others, H through the hours.
##
## In a browser the page's address says the same (`?place=sf_golden_gate&town=sf_bush&latitude=37.79`), and the page may ask
## for a picture: `atumLook.show("street", 18.5)`, then `atumLook.done` holds the view, the hour, draws and graphics memory.
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
const Town := preload("res://addons/anka_world/streets/town.gd")
const Scanned := preload("res://addons/anka_world/environment/scanned.gd")
const PLACE := "res://story/places/sm_bubueys.tscn"
const HOURS := [8.0, 12.0, 16.6, 18.6]

var rig := Rig.new()
var clock := Clock.new(34.01, -10.0, 8.0)
var town := Town.new()
var place: Node3D
var camera := Camera3D.new()
var views := []
var _view := 0
var _hour := 0
var _built := 0
var _asked := PackedStringArray()
var _show: JavaScriptObject


func _ready() -> void:
	add_child(rig)
	rig.setup({"atmosphere": {"aerosol_depth": 0.06}})
	rig.sun.shadow_enabled = true
	rig.sun.directional_shadow_max_distance = 90.0
	# Two steps of shadow are enough for a place of 60 m, and halve what the sun's shade costs in draws.
	rig.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	rig.sun.shadow_bias = 0.03
	rig.sun.shadow_normal_bias = 1.2
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	add_child(world)
	var scans := Scanned.open("res://assets/story/sm_bubueys/scans")
	town.materials = {"road": scans.surface("asphalt_04", Color(0.82, 0.82, 0.84))}
	add_child(town)
	var asked := _words()
	# `--place sf_golden_gate --town sf_bush --latitude 37.79` shows another place of story/places in its own town.
	var which := asked[asked.find("--place") + 1] if asked.has("--place") else ""
	if asked.has("--latitude"): clock.latitude = float(asked[asked.find("--latitude") + 1])
	var streets: String = asked[asked.find("--town") + 1] if asked.has("--town") else "sm_berkeley"
	# A town that says what its streets are made of: story/places/TOWN_looks.gd.
	if ResourceLoader.exists("res://story/places/%s_looks.gd" % streets):
		var looks: GDScript = load("res://story/places/%s_looks.gd" % streets)
		town.materials = looks.materials()
		if "REACH" in looks.get_script_constant_map(): town.reach = looks.get_script_constant_map().REACH
	if town.open("res://data/story/" + streets): town.fill(Vector3.ZERO)
	var began := Time.get_ticks_msec()
	place = load("res://story/places/%s.tscn" % which if which else PLACE).instantiate()
	add_child(place)
	_built = Time.get_ticks_msec() - began
	# A place that says where it stands in its town is set down there.
	if place.place.has("mount"):
		place.position = Vector3(place.place.mount.at[0], place.place.mount.at[1], place.place.mount.at[2])
		place.rotation.y = place.place.mount.yaw
		town.fill(place.position)
	# `--hdr` keeps light brighter than white until the picture is toned, which the Compatibility renderer otherwise cuts off at once.
	if asked.has("--hdr"): get_viewport().use_hdr_2d = true
	# The story sets the place down far from zero and high: `--at x,y,z` does the same, to see that everything comes along.
	if asked.has("--at"):
		var p := asked[asked.find("--at") + 1].split(",")
		place.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	# `--without Plants,Person,Guest` takes nodes out by the start of their names, to find what the first picture waits for.
	if asked.has("--without"):
		for name in asked[asked.find("--without") + 1].split(","):
			for node in place.find_children(name + "*", "", true, false): node.free()
	views = place.place.views
	camera.near = 0.05
	camera.far = 3000.0
	add_child(camera)
	camera.current = true
	show_view(0, HOURS[0])
	var args := _words()
	# Where the sun stands at noon over the equator's sky, in degrees: 23 at midsummer, -23 at midwinter, the story's -10.
	if args.has("--declination"): clock.declination = float(args[args.find("--declination") + 1])
	show_view(0, HOURS[0])
	if args.has("--capture"): capture.call_deferred(args[args.find("--capture") + 1], args)
	if OS.has_feature("web"):
		_show = JavaScriptBridge.create_callback(func(asked_for: Array) -> void: _picture(str(asked_for[0]), float(asked_for[1])))
		var look: JavaScriptObject = JavaScriptBridge.create_object("Object")
		look.show = _show
		look.views = JSON.stringify(views.map(func(v): return v.id))
		JavaScriptBridge.get_interface("window").atumLook = look


## What was asked for: after `--` on a command line, or in a page's address.
func _words() -> PackedStringArray:
	if not _asked.is_empty() or not OS.has_feature("web"): return _asked if not _asked.is_empty() else OS.get_cmdline_user_args()
	for pair in str(JavaScriptBridge.eval("location.search.slice(1)", true)).split("&", false):
		_asked.append("--" + pair.get_slice("=", 0))
		if pair.contains("="): _asked.append(pair.get_slice("=", 1).uri_decode())
	if _asked.is_empty(): _asked.append("--")
	return _asked


## One view at one hour for a page, with the eye opened to it as `capture` does, and what it cost.
func _picture(id: String, hour: float) -> void:
	var look: JavaScriptObject = JavaScriptBridge.get_interface("window").atumLook
	look.done = null
	for i in views.size():
		if views[i].id != id: continue
		show_view(i, hour)
		if "around" in place:
			while not place.around: await get_tree().process_frame
		for k in 14:
			rig.local_level = place.level(camera.global_position)
			rig.update_light()
			rig.update_sky()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		look.done = JSON.stringify({"view": id, "hour": hour,
			"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"triangles": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"video_mb": snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, 0.1),
			"frame_ms": snappedf(1000.0 / maxf(Engine.get_frames_per_second(), 1.0), 0.1)})
		return
	look.done = JSON.stringify({"view": id, "missing": true})


func show_view(i: int, hour: float) -> void:
	var view: Dictionary = views[i]
	camera.fov = view.get("fov", 62.0)
	camera.look_at_from_position(place.at(Vector3(view.at[0], view.at[1], view.at[2])), place.at(Vector3(view.look[0], view.look[1], view.look[2])))
	clock.hour = hour
	rig.sun_direction = clock.sun()
	rig.update_light()
	rig.update_sky()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed: return
	if event.keycode == KEY_RIGHT: _view = (_view + 1) % views.size()
	elif event.keycode == KEY_LEFT: _view = (_view + views.size() - 1) % views.size()
	elif event.keycode == KEY_H: _hour = (_hour + 1) % HOURS.size()
	else: return
	show_view(_view, HOURS[_hour])


func capture(folder: String, args: PackedStringArray) -> void:
	var hours := HOURS
	if args.has("--hours"): hours = Array(args[args.find("--hours") + 1].split(",")).map(func(h): return float(h))
	var only := args[args.find("--only") + 1].split(",") if args.has("--only") else PackedStringArray()
	DirAccess.make_dir_recursive_absolute(folder)
	var numbers := {}
	# How long the place takes to build, and how long the first picture of it holds everything up: shaders are made then.
	var began := Time.get_ticks_msec()
	await RenderingServer.frame_post_draw
	numbers["_start"] = {"build_ms": _built, "first_picture_ms": Time.get_ticks_msec() - began}
	# A place may bring what is round it some pictures later, and says so with `around`: wait for it, and note how long each part held things up.
	if "around" in place:
		while not place.around: await get_tree().process_frame
		numbers["_start"].merge(place.timing)
		# What came later goes out now, if it was to be left out.
		if args.has("--without"):
			for name in args[args.find("--without") + 1].split(","):
				for node in place.find_children(name + "*", "", true, false): node.free()
	for i in views.size():
		if only.size() and not views[i].id in only: continue
		for hour: float in hours:
			show_view(i, hour)
			for k in 14:
				# The eye opens in the shade: the place says how much of the day is round it.
				rig.local_level = place.level(camera.global_position)
				rig.update_light()
				rig.update_sky()
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var name := "%s_%s" % [views[i].id, str(hour).replace(".", "")]
			get_viewport().get_texture().get_image().save_png(folder.path_join(name + ".png"))
			numbers[name] = {
				"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				"triangles": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
				"video_mb": snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, 0.1),
				"frame_ms": snappedf(1000.0 / maxf(Engine.get_frames_per_second(), 1.0), 0.1),
			}
	FileAccess.open(folder.path_join("numbers.json"), FileAccess.WRITE).store_string(JSON.stringify(numbers, " "))
	print("%d pictures in %s" % [numbers.size(), folder])
	get_tree().quit()

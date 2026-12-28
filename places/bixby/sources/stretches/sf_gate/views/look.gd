extends Node3D
## The bridge by itself over a plain sea, to look at and to photograph before the place is built round it.
##
##   godot --path VIEW res://look.tscn -- --capture FOLDER [--hours 8.1,18.4,22] [--only fort,under] [--haze 0.8] [--declination -21]
##
## VIEW is a folder with this script, look.tscn, Atum World's addons and the built bridge in `bridge/` (page.sh makes it).
## In a browser the page may ask for a picture: `atumLook.show("fort", 18.4)`, then `atumLook.done` holds what it cost.
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
const Suspension := preload("res://addons/anka_world/streets/suspension.gd")
const HOURS := [8.1, 18.4, 22.0]
## Where the eye stands and where it looks, as s along the bridge from the south tower, t across (east) and the height.
## The first three are places one can stand at Fort Point; the last is the shore 1.5 km east.
const VIEWS := [
	{"id": "fort", "at": [-405, 115, 7.0], "look": [-40, 0, 120], "fov": 62},
	{"id": "under", "at": [-478, 46, 7.0], "look": [-330, -4, 62], "fov": 70},
	{"id": "drive", "at": [-560, 420, 6.5], "look": [330, 0, 95], "fov": 55},
	{"id": "far", "at": [-650, 1500, 3.0], "look": [640, 0, 85], "fov": 40},
	# Where the two photographs of `photos/` were taken, on Marine Drive east of the fort.
	{"id": "shore", "at": [-585, 365, 5.6], "look": [-190, 0, 74], "fov": 42},
	# The same a step to the side: what differs between the two pictures is what would flicker in walking.
	{"id": "far_step", "at": [-650.3, 1500.25, 3.0], "look": [640, 0, 85], "fov": 40},
]

var rig := Rig.new()
var clock := Clock.new(37.81, 10.0, 8.0)
var bridge := Suspension.new()
var camera := Camera3D.new()
var views := VIEWS
var floods: Array[SpotLight3D] = []
var _asked := PackedStringArray()
var _show: JavaScriptObject


func _ready() -> void:
	add_child(rig)
	rig.setup({"atmosphere": {"aerosol_depth": 0.08}})
	rig.sun.shadow_enabled = true
	rig.sun.directional_shadow_max_distance = 600.0
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	add_child(world)
	var args := _words()
	if args.has("--haze"): rig.haze = float(args[args.find("--haze") + 1])
	# Where the sun stands at noon over the equator's sky, in degrees: 23 at midsummer, -23 at midwinter.
	if args.has("--declination"): clock.declination = float(args[args.find("--declination") + 1])
	add_child(bridge)
	bridge.open("res://bridge")
	# The bridge runs 5.3 degrees west of north; x east, -z north.
	bridge.rotation.y = deg_to_rad(5.295)
	# Floodlights at the road beside each tower, shining up its legs, as the real ones do.
	var span: float = bridge.measures.main_span
	for tower in [0.0, span]:
		for off in [-48.0, 48.0]:
			var flood := SpotLight3D.new()
			flood.spot_range = 300.0
			flood.spot_angle = 44.0
			flood.spot_attenuation = 0.4
			flood.light_color = Color(1.0, 0.86, 0.66)
			flood.shadow_enabled = false
			bridge.add_child(flood)
			flood.look_at_from_position(_place([tower + off, 0.0, 77.0]), _place([tower, 0.0, 150.0]))
			floods.append(flood)
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12000, 12000)
	sea.mesh = plane
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.05, 0.11, 0.13)
	water.roughness = 0.12
	sea.material_override = water
	sea.position.y = 1.0
	add_child(sea)
	camera.near = 0.3
	camera.far = 9000.0
	add_child(camera)
	camera.current = true
	show_view(0, HOURS[0])
	if args.has("--capture"): capture.call_deferred(args[args.find("--capture") + 1], args)
	if OS.has_feature("web"):
		_show = JavaScriptBridge.create_callback(func(asked_for: Array) -> void: _picture(str(asked_for[0]), float(asked_for[1])))
		var look: JavaScriptObject = JavaScriptBridge.create_object("Object")
		look.show = _show
		look.views = JSON.stringify(views.map(func(v): return v.id))
		JavaScriptBridge.get_interface("window").atumLook = look


func _words() -> PackedStringArray:
	if not _asked.is_empty() or not OS.has_feature("web"): return _asked if not _asked.is_empty() else OS.get_cmdline_user_args()
	for pair in str(JavaScriptBridge.eval("location.search.slice(1)", true)).split("&", false):
		_asked.append("--" + pair.get_slice("=", 0))
		if pair.contains("="): _asked.append(pair.get_slice("=", 1).uri_decode())
	if _asked.is_empty(): _asked.append("--")
	return _asked


func _place(p: Array) -> Vector3:
	return bridge.to_global(Vector3(p[1], p[2], -p[0]))


func show_view(i: int, hour: float) -> void:
	var view: Dictionary = views[i]
	camera.fov = view.get("fov", 62.0)
	camera.look_at_from_position(_place(view.at), _place(view.look))
	clock.hour = hour
	rig.sun_direction = clock.sun()
	rig.update_light()
	rig.update_sky()
	# From dusk on the lamps burn and the towers stand in their floodlights.
	var night := 1.0 - smoothstep(0.02, 0.25, rig.day)
	bridge.strand.set_shader_parameter("lamps", 40.0 * night)
	for flood in floods:
		flood.visible = night > 0.01
		flood.light_energy = 22.0 * night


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

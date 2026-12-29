extends Node3D
## A stretch of the road as the story's page shows it, without the story: for pictures from named spots and for what a drive along it costs.
##
##   godot --path VIEW res://road_look.tscn -- --stretch bixby [--capture FOLDER] [--hours 10,17] [--only north] [--plants 0] [--verge 0] [--stones 0] [--lean 0] [--plan JSON] [--tune JSON] [--hour 13] [--declination -21]
##
## VIEW is a folder with this script, road_look.tscn, views.json, Atum World's addons and the game's `data` and `assets` (road_page.sh makes it).
## In a browser the words come from the address, `?stretch=bixby&plants=0`, and the page may ask:
##   atumLook.show("north", 10)      a picture; then atumLook.done holds what it cost
##   atumLook.drive("bixby", 55)     along the highway of that stretch at so many miles an hour; then atumLook.done holds the frames
## views.json: {"stretch id": [{"id", "eye": [x, y, z] or "on": [x, z] with "up": metres over the ground, "look": [x, y, z], "fov": degrees from top to bottom}]}, in the stretch's own metres.
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
const Scanned := preload("res://addons/anka_world/environment/scanned.gd")
const Road := preload("res://addons/anka_world/onward/road.gd")
const Roadside := preload("res://addons/anka_world/streets/roadside.gd")
const Sheet := preload("res://addons/anka_world/streets/sheet.gd")
const DATA := "res://data/"
const HOURS := [10.0, 17.0]
# Where a driver's eye is over the lane.
const SEAT := 1.2

var rig := Rig.new()
var clock: Clock
var road := Road.new()
var camera := Camera3D.new()
var views := []
var stretch := ""
var _asked := PackedStringArray()
var _show: JavaScriptObject
var _drive: JavaScriptObject
# The line that is driven, how far along it the eye is, and the frames so far.
var _line := PackedVector3Array()
var _gone := -1.0
var _speed := 0.0
var _frames := PackedFloat32Array()
var _most := {}
var _trail := PackedInt32Array()


func _words() -> PackedStringArray:
	if not _asked.is_empty() or not OS.has_feature("web"): return _asked if not _asked.is_empty() else OS.get_cmdline_user_args()
	for pair in str(JavaScriptBridge.eval("location.search.slice(1)", true)).split("&", false):
		_asked.append("--" + pair.get_slice("=", 0))
		if pair.contains("="): _asked.append(pair.get_slice("=", 1).uri_decode())
	if _asked.is_empty(): _asked.append("--")
	return _asked


func _word(args: PackedStringArray, name: String, otherwise: String) -> String:
	return args[args.find(name) + 1] if args.has(name) and args.find(name) + 1 < args.size() else otherwise


func _ready() -> void:
	var args := _words()
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + "place.json"))
	clock = Clock.new(float(facts.latitude.value), 10.0, 8.0)
	clock.declination = float(_word(args, "--declination", str(facts.declination.value)))
	add_child(rig)
	rig.setup({"atmosphere": {"aerosol_depth": float(facts.aerosol_depth.value)}})
	rig.sun.shadow_enabled = true
	rig.sun.directional_shadow_max_distance = 300.0
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	add_child(world)
	var scans := Scanned.open("res://assets/scans")
	var plain := func(colour: Color) -> StandardMaterial3D:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colour
		mat.roughness = 0.9
		return mat
	var look: Dictionary = facts.look
	# To try numbers that the data does not have yet: --tune '{"ground": {"green": [0.3, 0.3, 0.4]}, "sea": {"deep": [...]}, "concrete": [...]}' is laid over
	# the place's `look`, and "sea" over its sea.
	var tune = JSON.parse_string(_word(args, "--tune", "{}"))
	if tune is Dictionary:
		for key: String in tune:
			var onto: Dictionary = facts if key == "sea" else look
			if tune[key] is Dictionary and onto.get(key) is Dictionary: onto[key].merge(tune[key], true)
			else: onto[key] = tune[key]
	var concrete: Array = look.get("concrete", [1.0, 1.0, 1.0])
	var dirt: Array = look.get("dirt", [1.37, 1.68, 1.81])
	# As story.gd's _road_look has it for a browser, less the rain.
	road.look = {"scans": scans, "ground": look.ground, "sea": facts.sea, "bind": rig.bind, "reach": 1600.0 if OS.has_feature("web") else 4000.0, "hills": look.get("hills", []),
		"finishes": {"road": scans.surface("clean_asphalt"), "dirt": scans.surface("gravel_road", Color(dirt[0], dirt[1], dirt[2])), "concrete_road": scans.surface("concrete_wall_008", Color(0.81, 0.82, 0.86)),
			"line_centre": plain.call(Sheet.TINTS.line_yellow[1]), "line_edge": plain.call(Color(0.66, 0.66, 0.63)), "pavement": plain.call(Color(0.42, 0.41, 0.39)),
			"wall": scans.surface("weathered_plank_siding"), "roof": plain.call(Color(0.2, 0.18, 0.16))},
		"bridges": {"concrete": scans.surface("concrete_wall_008", Color(concrete[0], concrete[1], concrete[2])), "masonry": scans.surface("rustic_stone_wall_02"), "pale_concrete": scans.surface("concrete_wall_008", Color(1.2, 1.24, 1.39))}}
	if _word(args, "--plants", "1") != "0":
		for more: String in ["plants", "cars"]:
			if look.has(more): road.look[more] = look[more].duplicate(true) if look[more] is Dictionary else look[more]
		# As story.gd does it in a browser.
		if road.look.has("plants") and look.has("plants_web") and _word(args, "--lean", "1") != "0":
			for word: String in look.plants_web:
				if look.plants_web[word] is Dictionary and road.look.plants.get(word) is Dictionary: road.look.plants[word].merge(look.plants_web[word], true)
				else: road.look.plants[word] = look.plants_web[word]
		# To try what the data does not say yet: --plan '{"near": {"tile": 96}}' is laid over `plants`, word by word.
		var plan = JSON.parse_string(_word(args, "--plan", "{}"))
		if plan is Dictionary and road.look.has("plants"):
			for key: String in plan:
				if plan[key] is Dictionary and road.look.plants.get(key) is Dictionary: road.look.plants[key].merge(plan[key], true)
				elif plan[key] == null: road.look.plants.erase(key)
				else: road.look.plants[key] = plan[key]
	add_child(road)
	if not road.open(DATA + "road.json", DATA + "stretches"):
		push_error("no road")
		get_tree().quit(1)
		return
	# The road's edge, for every stretch that brings one: as the story has to do it.
	if _word(args, "--verge", "1") != "0":
		var edge: Dictionary = look.get("roadside", {}).duplicate(true)
		edge.gravel = scans.picture("gravel_road", "diff")
		if _word(args, "--stones", "1") == "0": edge.erase("stones")
		Roadside.along(road, edge)
	stretch = _word(args, "--stretch", road.list[0].id)
	var all = JSON.parse_string(FileAccess.get_file_as_string("res://views.json"))
	views = all.get(stretch, []) if all is Dictionary else []
	_line = _highway(stretch)
	camera.near = 0.3
	camera.far = 60000.0
	add_child(camera)
	camera.current = true
	var first: Vector3 = _line[0] if views.is_empty() else _spot(views[0])
	if not road.start(stretch, first, road.look.reach):
		push_error("no stretch")
		get_tree().quit(1)
		return
	if views.size(): show_view(0, HOURS[0])
	if args.has("--capture"): capture.call_deferred(_word(args, "--capture", ""), args)
	if OS.has_feature("web"):
		_show = JavaScriptBridge.create_callback(func(asked_for: Array) -> void: _picture(str(asked_for[0]), float(asked_for[1])))
		_drive = JavaScriptBridge.create_callback(func(asked_for: Array) -> void: drive(float(asked_for[1])))
		var page: JavaScriptObject = JavaScriptBridge.create_object("Object")
		page.show = _show
		page.drive = _drive
		page.views = JSON.stringify(views.map(func(v): return v.id))
		JavaScriptBridge.get_interface("window").atumLook = page


## The highway's lane through the stretch, in the way the trip goes: the longest that can be driven from where a lane of the widest kind comes in.
func _highway(id: String) -> PackedVector3Array:
	var sheet = JSON.parse_string(FileAccess.get_file_as_string(DATA + "stretches/%s/town/network.json" % id))
	var lanes := {}
	var rank := 0.0
	for lane: Dictionary in sheet.lanes:
		lanes[int(lane.id)] = lane
		rank = maxf(rank, lane.rank)
	var best := PackedVector3Array()
	var longest := 0.0
	for lane: Dictionary in sheet.lanes:
		if not lane.get("enter", false) or lane.rank < rank: continue
		var line := PackedVector3Array()
		var seen := {}
		var at := int(lane.id)
		while not seen.has(at):
			seen[at] = true
			var p: Array = lanes[at].points
			for i in range(0, p.size(), 3): line.append(Vector3(p[i], p[i + 1], p[i + 2]))
			var onward := -1
			for next in lanes[at].next:
				if onward < 0 or lanes[int(next)].get("turn", "") == "straight" or lanes[int(next)].has("road") and lanes[int(next)].rank >= rank: onward = int(next)
				if lanes[int(next)].get("turn", "") == "straight": break
			if onward < 0: break
			at = onward
		var far := 0.0
		for i in line.size() - 1: far += line[i].distance_to(line[i + 1])
		# Northward on a tie, as the trip goes.
		if far > longest + 1.0 or (absf(far - longest) <= 1.0 and line[-1].z < line[0].z):
			longest = far
			best = line
	return best


func _spot(view: Dictionary) -> Vector3:
	if view.has("eye"): return Vector3(view.eye[0], view.eye[1], view.eye[2])
	var at := Vector3(view.on[0], 0.0, view.on[1])
	if road.here: at.y = road.height_at(at.x, at.z) + float(view.get("up", 1.6))
	return at


func show_view(i: int, hour: float) -> void:
	var view: Dictionary = views[i]
	camera.fov = view.get("fov", 45.0)
	camera.look_at_from_position(_spot(view), Vector3(view.look[0], view.look[1], view.look[2]))
	_light(hour)
	road.fill(camera.position, road.look.reach)


func _light(hour: float) -> void:
	clock.hour = hour
	rig.sun_direction = clock.sun()
	rig.update_light()
	rig.update_sky()
	road.light(rig.sky_light() + rig.sun_light() * 0.3, rig.sun_direction, 0.45 * smoothstep(0.12, -0.08, rig.sun_direction.y))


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


func _tell(what: Dictionary) -> void:
	if OS.has_feature("web"): JavaScriptBridge.get_interface("window").atumLook.done = JSON.stringify(what)
	else: print(JSON.stringify(what))


func _picture(id: String, hour: float) -> void:
	JavaScriptBridge.get_interface("window").atumLook.done = null
	for i in views.size():
		if views[i].id != id: continue
		show_view(i, hour)
		await _settle()
		var cost := _cost()
		cost.merge({"view": id, "hour": hour})
		_tell(cost)
		return
	_tell({"view": id, "missing": true})


## From the stretch's first metre to its last at so many miles an hour, at the hour that is.
func drive(mph: float) -> void:
	if OS.has_feature("web"): JavaScriptBridge.get_interface("window").atumLook.done = null
	_speed = mph * 0.44704
	_frames.clear()
	_trail.clear()
	_most = {"draws": 0, "triangles": 0, "video_mb": 0.0}
	_gone = 0.0
	_light(float(_word(_words(), "--hour", "13")))
	_seat()
	road.fill(camera.position, road.look.reach)


func _seat() -> void:
	var left := _gone
	for i in _line.size() - 1:
		var step := _line[i].distance_to(_line[i + 1])
		if left > step and i < _line.size() - 2:
			left -= step
			continue
		var way := (_line[i + 1] - _line[i]).normalized()
		var at := _line[i] + way * minf(left, step)
		camera.fov = 55.0
		camera.look_at_from_position(at + Vector3.UP * SEAT, at + Vector3.UP * SEAT + way * 30.0 - Vector3.UP * 1.0)
		return


func _process(dt: float) -> void:
	if road.here: road.follow(dt, camera.position)
	if _gone < 0.0: return
	_frames.append(dt * 1000.0)
	var now := _cost()
	# What is drawn every 50 metres, to lay two drives beside each other place by place.
	if _trail.size() <= int(_gone / 50.0): _trail.append(int(now.draws))
	for key: String in _most: _most[key] = maxf(_most[key], now[key])
	_gone += _speed * dt
	var whole := 0.0
	for i in _line.size() - 1: whole += _line[i].distance_to(_line[i + 1])
	if _gone < whole:
		_seat()
		return
	_gone = -1.0
	var sorted := Array(_frames)
	# The first second is the curtain's.
	sorted = sorted.slice(mini(60, sorted.size() - 1))
	var over := sorted.filter(func(ms: float) -> bool: return ms > 50.0).size()
	sorted.sort()
	_tell({"drive": stretch, "metres": snappedf(whole, 1.0), "frames": sorted.size(), "median_ms": snappedf(sorted[sorted.size() / 2], 0.1), "p99_ms": snappedf(sorted[int(sorted.size() * 0.99)], 0.1),
		"worst_ms": snappedf(sorted[-1], 0.1), "over_50": over, "draws": _most.draws, "triangles": _most.triangles, "video_mb": _most.video_mb, "trail": Array(_trail)})


func capture(folder: String, args: PackedStringArray) -> void:
	var hours := HOURS
	if args.has("--hours"): hours = Array(_word(args, "--hours", "").split(",")).map(func(h): return float(h))
	var only := _word(args, "--only", "").split(",", false)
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
	get_tree().quit()

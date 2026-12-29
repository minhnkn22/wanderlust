extends Node
## The drive from Dewey Street to Berkeley Street in a real browser at 40 miles an hour, with nothing of the story: milliseconds a frame, the worst of them and where, the graphics card's memory, and pictures. As the main scene of a web
## export it posts what it finds to the server that it came from: /log and /shot/NAME. The page may say which stretch: ?from=0&to=600 in metres, ?speed=17.9 in metres a second, ?way=sea for the one from Berkeley Street to the Pacific Coast Highway, ?views=500,1000c for pictures alone, those with a c from behind the car, ?plants=0 for the way without its trees, hedges and shrubs, ?things=0 without poles, signals, cars and the bridge, ?record=1 to write the page's list of shaders (tools/play/web/ahead.js) to the server under /list, ?air=.2,.5 for another depth of aerosol and haze, ?late=40 to let the parcels of houses come only when the car has gone so far (?late=99999: never) and to be told the longest frame while each is fetched and built, and ?whole=0 without a whole parked car, whose model the story has for its player.
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
const Town := preload("res://addons/anka_world/streets/town.gd")
const Later := preload("res://addons/anka_world/onward/later.gd")
const SPEED := 17.9

var town: Town
var streets: Node3D
var camera := Camera3D.new()
var route := PackedVector2Array()
var web := OS.has_feature("web")


func tell(path: String, body: String) -> void:
	if web: JavaScriptBridge.eval("fetch('/%s',{method:'POST',body:%s})" % [path, JSON.stringify(body)])
	elif path == "log": print(body)


func asked(what: String, otherwise: String) -> String:
	if not web: return otherwise
	var got = JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s')" % what)
	return str(got) if got != null else otherwise


func stand(s: float) -> void:
	var k := clampi(int(s / 5.0), 0, route.size() - 2)
	var p := route[k].lerp(route[k + 1], clampf(s / 5.0 - k, 0, 1))
	var on := route[mini(k + 4, route.size() - 1)]
	var y := town.footing.base(p.x, p.y)
	camera.look_at_from_position(Vector3(p.x, y + 1.25, p.y), Vector3(on.x, town.footing.base(on.x, on.y) + 1.15, on.y))


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	if web: tell("shot/" + name, Marshalls.raw_to_base64(get_viewport().get_texture().get_image().save_jpg_to_buffer(.9)))


func memory() -> String:
	var r := RenderingServer
	return "%d draws, %d triangles, %.0f MB pictures, %.0f MB meshes" % [r.get_rendering_info(r.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), r.get_rendering_info(r.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), r.get_rendering_info(r.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, r.get_rendering_info(r.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0]


# All that is near, however long it travels.
func settle() -> void:
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 30000:
		town.follow(camera.position)
		streets._tend(camera.position)
		await get_tree().process_frame
		if not web or (town.complete(camera.position) and streets.parts.all(func(part): return part.whole() or part.away(camera.position) > part.comes)): break
	town.fill(camera.position)
	streets.arrive()
	if streets.coast: streets.coast.arrive(camera.position)


# What is drawn, to tell from two frames what came between them.
func there() -> Array:
	return [streets.parts.reduce(func(n, part): return n + (part.houses.shown.size() if part.houses else 0), 0), streets.trees._shown if streets.trees else 0, streets.hedges.counts().hedges if streets.hedges else 0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]


func _ready() -> void:
	var numbers: Array = JSON.parse_string(FileAccess.get_file_as_string("res://streets_route.json"))[asked("way", "at")]
	for i in range(0, numbers.size(), 2): route.append(Vector2(numbers[i], numbers[i + 1]))
	var rig := Rig.new()
	add_child(rig)
	var air: PackedFloat64Array = asked("air", ".06,0").split_floats(",")
	rig.setup({"atmosphere": {"aerosol_depth": air[0]}})
	rig.haze = air[1]
	rig.sun.shadow_enabled = true
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	add_child(world)
	rig.sun_direction = Clock.new(34.02, 20.0, 9.5).sun()
	rig.update_light()
	rig.update_sky()
	var t := Time.get_ticks_msec()
	town = Town.new()
	add_child(town)
	# What the page left out of its first download, as the story does it.
	if web:
		town.later = Later.new()
		add_child(town.later)
	town.open("res://data/story/sm")
	var opened := Time.get_ticks_msec() - t
	streets = load("res://story/places/sm_streets.tscn").instantiate()
	streets.whole_cars = int(asked("whole", "1"))
	streets.furnished = asked("things", "1") == "1"
	add_child(streets)
	streets.dress(town)
	streets.lit_by(rig)
	if asked("plants", "1") == "0":
		for one in ["trees", "shrubs", "hedges"]:
			streets[one].free()
			streets[one] = null
	var dressed := Time.get_ticks_msec() - t
	camera.near = .1
	camera.far = 3000.0
	camera.fov = 58.0
	add_child(camera)
	camera.make_current()
	# Parcels of houses that are kept away for now: [part, its way].
	var kept := []
	if asked("late", ""):
		for part in streets.parts:
			if part.brings != ["sm_homes"] or part.word == "": continue
			kept.append([part, part.way])
			part.way = PackedVector2Array([Vector2(1e6, 1e6)])
	var from := float(asked("from", "0"))
	var to := float(asked("to", "600"))
	stand(from)
	await settle()
	var filled := Time.get_ticks_msec() - t
	tell("log", "town open %d ms, dressed %d, sections within reach %d, houses %d" % [opened, dressed, filled, Time.get_ticks_msec() - t])
	for s in asked("views", "").split(",", false):
		stand(float(s))
		if s.ends_with("c"):
			# From behind the car, as the story has it.
			var before := camera.global_transform
			camera.look_at_from_position(before.origin + before.basis.z * 7.6 + Vector3.UP * 1.65, before.origin - before.basis.z * 6.0 + Vector3.DOWN * .1)
		await settle()
		for i in 6: await get_tree().process_frame
		await shot("%04d" % int(s) + ("c" if s.ends_with("c") else ""))
		tell("log", "%s: %s" % [s, memory()])
	if asked("cost", ""):
		if asked("half", ""):
			get_window().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			get_window().scaling_3d_scale = .5
		for one in asked("cost", "").split(",", false): await cost(float(one), rig)
		await get_tree().create_timer(1.0).timeout
		return tell("log", "END")
	if asked("views", ""):
		await get_tree().create_timer(1.0).timeout
		return tell("log", "END")
	if web: JavaScriptBridge.eval("atumAhead.seen()")
	for i in 40: await get_tree().process_frame
	var spans := PackedFloat32Array()
	var worst := []
	# Of every 500 m: all spans.
	var parts := {}
	var s := from
	var last := Time.get_ticks_usec()
	var had := there()
	var most := [0, 0]
	# How each parcel of houses came: where it was asked for, begun and whole, and the longest frame meanwhile.
	var comes := {}
	while s < to:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var span := (now - last) / 1000.0
		last = now
		spans.append(span)
		var part := int(s / 500.0) * 500
		if not parts.has(part): parts[part] = []
		parts[part].append(span)
		if span > 25.0: worst.append([span, int(s), town.shown.size(), had, there()])
		had = there()
		most = [maxi(most[0], had[3]), maxi(most[1], int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)))]
		if kept and s >= float(asked("late", "0")):
			for one in kept: one[0].way = one[1]
			kept.clear()
		for parcel in streets.parts:
			if parcel.brings != ["sm_homes"] or not (parcel._asked or parcel.begun): continue
			if not comes.has(parcel.word):
				if parcel.whole(): continue
				comes[parcel.word] = {"asked": int(s), "longest": 0.0}
			var its: Dictionary = comes[parcel.word]
			if parcel.begun and not its.has("begun"): its.begun = int(s)
			if not its.has("whole"): its.longest = maxf(its.longest, snappedf(span, .1))
			if parcel.whole() and not its.has("whole"): its.whole = int(s)
		s += float(asked("speed", str(SPEED))) * minf(span / 1000.0, .25)
		stand(s)
		town.follow(camera.position)
	worst.sort_custom(func(a, b): return a[0] > b[0])
	spans.sort()
	var n := spans.size()
	tell("log", "%d to %d m, %d frames: half within %.1f ms, 95 of 100 within %.1f, 99 within %.1f, worst %.0f; %d over 33 ms, %d over 50, %d over 100. %s" % [from, to, n, spans[n / 2], spans[int(n * .95)], spans[int(n * .99)], spans[n - 1],
		Array(spans).filter(func(x): return x > 33.4).size(), Array(spans).filter(func(x): return x > 50.0).size(), Array(spans).filter(func(x): return x > 100.0).size(), memory()])
	tell("log", "at the most %d draws, %d triangles" % most)
	tell("log", "the longest (ms, where, sections, and before and after them houses, trees, hedges, draws): " + str(worst.slice(0, 12)))
	tell("log", "parcels, metres and ms: " + str(comes))
	tell("log", "steps (ms): " + str(streets.took.map(func(one): return "%s %.0f" % one)))
	for part in parts:
		parts[part].sort()
		tell("log", "from %d m: half within %.1f, 95 of 100 within %.1f, worst %.0f ms" % [part, parts[part][parts[part].size() / 2], parts[part][int(parts[part].size() * .95)], parts[part][-1]])
	if asked("record", ""): JavaScriptBridge.eval("Promise.resolve(atumAhead.list()).then(l => fetch('/list', {method: 'POST', body: typeof l === 'string' ? l : JSON.stringify(l)}))")
	# What is told arrives in any order, and the server goes home at the last word.
	await get_tree().create_timer(1.0).timeout
	tell("log", "END")


func span(many := 60) -> float:
	for i in 8: await get_tree().process_frame
	var got := PackedFloat32Array()
	var last := Time.get_ticks_usec()
	for i in many:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		got.append((now - last) / 1000.0)
		last = now
	var sum := 0.0
	for one in got: sum += one
	return sum / many


func cost(at: float, rig) -> void:
	stand(at)
	await settle()
	for i in 30: await get_tree().process_frame
	var some := {"trees": [streets.trees], "shrubs": [streets.shrubs], "hedges": [streets.hedges], "blades": [streets.turf], "homes": [], "plain houses": [], "street things": [], "cars": [], "ground": town.shown.values()}
	for part in streets.parts:
		for pair in [["homes", part.homes], ["plain houses", part.houses], ["street things", part.things], ["street things", part.signals], ["cars", part.parked]]:
			if pair[1]: some[pair[0]].append(pair[1])
	var r := RenderingServer
	var window := get_window()
	var size: Vector2i = window.size
	var base := await span()
	var draws: int = r.get_rendering_info(r.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var tris: int = r.get_rendering_info(r.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	tell("log", "at %d m, %s times %.2f: %.1f ms, %d draws, %d triangles" % [at, size, window.scaling_3d_scale, base, draws, tris])
	var out := []
	for name in some:
		var nodes: Array = some[name].filter(func(one): return one is Node3D and one.visible)
		for one in nodes: one.visible = false
		var ms := await span()
		out.append("%s %.1f ms %d draws %d k" % [name, base - ms, draws - r.get_rendering_info(r.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), (tris - r.get_rendering_info(r.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)) / 1000])
		for one in nodes: one.visible = true
	rig.sun.shadow_enabled = false
	out.append("shadow of the sun %.1f ms %d draws %d k" % [base - await span(), draws - r.get_rendering_info(r.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), (tris - r.get_rendering_info(r.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)) / 1000])
	rig.sun.shadow_enabled = true
	var samples := window.msaa_3d
	window.msaa_3d = Viewport.MSAA_2X
	out.append("2 samples and not %d %.1f ms" % [1 << samples, base - await span()])
	window.msaa_3d = Viewport.MSAA_DISABLED
	out.append("1 sample %.1f ms" % (base - await span()))
	window.msaa_3d = samples
	out.append("again as at first %.1f ms" % await span())
	tell("log", "less without: " + ", ".join(out))

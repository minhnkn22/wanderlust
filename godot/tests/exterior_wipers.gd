extends SceneTree
const DT := 1.0 / 60
var g := preload("res://game.gd").new()
var scenery := preload("res://scenery.gd").new()
var blades := preload("res://exterior_wipers.gd").new()
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok and not failed:
		failed = true
		push_error(label)


func matrix(m: Array) -> Transform3D:
	return Transform3D(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]),
		Vector3(m[8], m[9], m[10]), Vector3(m[12], m[13], m[14]))


func drive(stop: String):
	g.wiper_mode = 0
	g.press(KEY_G)
	var cycles := 0
	for tick in 13000:
		var previous := g.car.position
		var phase := g.wipers.phase
		g.step(DT)
		blades.sync(g.wipers.angle)
		if g.wipers.phase < phase: cycles += 1
		check(previous.distance_to(g.car.position) < 1.2, "Discontinuous drive")
		if not g.assist: break
	check(absf(g.station - g.route.destinations[stop].s) < 0.65 and not g.assist
		and g.speed == 0 and cycles > 0, "Wet arrival at " + stop)
	print("Wet Auto to ", stop, " station ", g.station, ", cycles ", cycles)
	# Start each comparison from dry park.
	g.rain = 0
	for i in 80: g.step(DT)


func compare(ref: Dictionary):
	var vertices := PackedVector3Array()
	for point in ref.vertices: vertices.append(g.Road.vector(point))
	var baked := []
	for part in blades.parts:
		baked.append(part.node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	var max_gap := 0.0
	var peak := 0.0
	g.preset(1)
	g.press(KEY_C)
	for destination in ["pier", "shop"]:
		for frame in ref.frames:
			g.wiper_mode = int(frame.mode)
			g.rain = frame.rain
			g.step(DT)
			scenery.animate(g, DT)
			blades.sync(g.wipers.angle)
			check(absf(g.wipers.angle - frame.angle) < 0.000001, "Simulation angle")
			peak = maxf(peak, g.wipers.angle)
			for j in blades.parts.size():
				var node: MeshInstance3D = blades.parts[j].node
				check(node.is_visible_in_tree(), "Hidden blade")
				if g.wipers.angle == g.Wipers.PARK:
					check(node.transform == Transform3D.IDENTITY, "Exact park")
				var actual: PackedVector3Array = node.transform * baked[j]
				var expected := matrix(frame.transforms[j]) * vertices
				for i in vertices.size():
					max_gap = maxf(max_gap, actual[i].distance_to(expected[i]))
		check(g.wipers.phase == 0, "Off did not park")
		drive(destination)
	print("Shop and pier × ", ref.frames.size(), " steps × ", blades.parts.size(),
		" parts × ", vertices.size(), " vertices, peak rad ", peak, ", max gap m ", max_gap)
	check(peak > 1.511 and max_gap < 0.00001, "Browser sweep geometry")


func run():
	if not OS.get_cmdline_user_args().has("--capture-trial"):
		quit(1)
		return
	root.add_child(g)
	root.add_child(scenery)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	scenery.world = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	for spec in scenery.world.specs.values(): spec.map = null
	var car := scenery.model("vehicle")
	g.car.add_child(car)
	var count := car.find_children("*", "MeshInstance3D", true, false).size()
	var cylinders := 0
	for key in scenery.motion:
		scenery.motion[key].reverse()
		if scenery.world.rig[key].role == "roof":
			for node in scenery.motion[key]:
				if node.mesh.surface_get_array_len(0) == 46: cylinders += 1
	blades.setup(scenery)
	check(g.capture and cylinders == 24 and blades.parts.size() == cylinders, "Bind existing pair")
	check(count == car.find_children("*", "MeshInstance3D", true, false).size(), "Added duplicate meshes")
	if not failed:
		compare(JSON.parse_string(FileAccess.get_file_as_string("res://data/exterior_wipers.json")))
	quit(int(failed))

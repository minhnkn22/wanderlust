extends SceneTree
# The game's side of the architecture pass without a GPU: buildings.gd reads
# the records godot/architecture.mjs wrote, hangs frames and entrance
# lights on each section, lays wall coordinates over a wall surface and
# keeps the books scenery.buildings.counts() reports. Needs a project with
# data/architecture.json and its data/architecture folder; the section
# models themselves are not read.
#   godot --headless --path <project> --script buildings.gd -- [--expect-records]
# Without records the pass must stand aside; --expect-records makes their
# absence a failure.
const KEYS := ["sections", "runs", "panes", "members", "triangles", "fittings", "lights",
	"wall_vertices", "build_ms", "lit", "night", "plaster"]
var failed := false


# What buildings.gd asks of scenery.
class Site extends Node3D:
	var landscape = null
	var facade := ShaderMaterial.new()


func check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)


func found(name: String) -> String:
	return "res://" + name if ResourceLoader.exists("res://" + name) else "res://malibu/" + name


func _initialize():
	run.call_deferred()


func run():
	# Lights are counted where they show, which needs a running tree.
	await process_frame
	var site := Site.new()
	root.add_child(site)
	if ResourceLoader.exists("res://facade.gdshader"):
		site.facade.shader = load("res://facade.gdshader")
		var names := site.facade.shader.get_shader_uniform_list().map(func(u): return u.name)
		check(names.has("pane_optics") and names.has("night") and names.has("rain"), "the generated glass shader has no pane optics")
		check(site.facade.get_shader_parameter("pane_optics") == null, "pane optics start at the shader's default, off")
	if not ResourceLoader.exists(found("plaster.gdshader")) or not ResourceLoader.exists(found("buildings.gd")):
		push_error("This project has no buildings.gd and plaster.gdshader")
		quit(1)
		return
	var plaster: Shader = load(found("plaster.gdshader"))
	var uniforms := plaster.get_shader_uniform_list().map(func(u): return u.name)
	for name in ["texture_albedo", "joint_spacing", "runoff", "foot", "mottle", "rain"]:
		check(uniforms.has(name), "the wall finish has no " + name)

	var buildings = load(found("buildings.gd")).new()
	site.add_child(buildings)
	var ready: bool = buildings.setup(site)
	if not FileAccess.file_exists("res://data/architecture.json"):
		check(not ready and not OS.get_cmdline_user_args().has("--expect-records"), "no architecture records in this project")
		check(site.facade.get_shader_parameter("pane_optics") == null, "without records the glass is left as it was")
		if failed:
			quit(1)
			return
		print("Buildings passed without records")
		quit()
		return
	check(ready, "the records were not read")
	if site.facade.shader:
		check(site.facade.get_shader_parameter("pane_optics") == 1.0, "the glass was not told to use its optics")
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/architecture.json")).report
	check(buildings.counts().keys() == KEYS, "counts() keys are %s" % [buildings.counts().keys()])
	check(buildings.counts().sections == 0 and buildings.counts().night == -1.0, "nothing is counted before a section loads")

	# Every section's frames and fittings, as scenery hangs them on a model.
	var sections := 0
	var roots := {}
	for id in buildings.records:
		var section: Dictionary = buildings.records[id]
		var model := Node3D.new()
		site.add_child(model)
		buildings.attach(id, model)
		roots[id] = model
		check((model.get_node_or_null("Frames") != null) == (not section.runs.is_empty()), id + ": frames where there are runs")
		check((model.get_node_or_null("EntryLights") != null) == (not section.doors.is_empty()), id + ": fittings where there are doors")
		if not section.runs.is_empty():
			sections += 1
	var counts: Dictionary = buildings.counts()
	check(counts.sections == sections and counts.runs == report.runs and counts.panes == report.framed, "counts %s against report %s" % [counts, report])
	check(counts.fittings == report.doors and counts.lights > 0 and counts.lights <= counts.fittings, "%s fittings, %s lights, %s doors" % [counts.fittings, counts.lights, report.doors])
	check(counts.members > 4 * counts.runs and counts.triangles > 8 * counts.members, "%s members, %s triangles" % [counts.members, counts.triangles])
	check(counts.lit == 0 and not counts.plaster, "nothing burns before nightfall, and headless walls keep their material")

	# Day to night and back, as scenery.animate drives it.
	buildings.sync(0.0, 0.0)
	check(buildings.counts().lit == 0 and buildings.fitting.get_shader_parameter("night") == 0.0, "dark by day")
	buildings.sync(1.0, 0.6)
	check(buildings.counts().lit == counts.lights and buildings.counts().night == 1.0, "%s of %s lights burn at night" % [buildings.counts().lit, counts.lights])
	check(buildings.fitting.get_shader_parameter("night") == 1.0 and buildings.metal.get_shader_parameter("rain") == 0.6, "night and rain reach the materials")
	# A section that streams out stops counting; one that is freed is forgotten.
	var some: String = roots.keys().filter(func(id): return roots[id].get_node_or_null("EntryLights") != null)[0]
	var inside: int = roots[some].get_node("EntryLights").lit()
	roots[some].visible = false
	check(inside > 0 and buildings.counts().lit == counts.lights - inside, "a hidden section's lights are not counted")
	roots[some].free()
	check(buildings.counts().lit == counts.lights - inside, "a freed section is forgotten")
	buildings.sync(0.0, 0.0)
	check(buildings.counts().lit == 0, "dark again by day")

	# Wall coordinates go on a wall surface of the recorded size and no other.
	var walled: Array = buildings.records.keys().filter(func(id): return buildings.records[id].has("walls"))
	walled.sort_custom(func(a, b): return buildings.records[a].walls.vertices < buildings.records[b].walls.vertices)
	check(not walled.is_empty(), "no section has wall coordinates")
	if not walled.is_empty():
		var id: String = walled[0]
		var count := int(buildings.records[id].walls.vertices)
		var material := StandardMaterial3D.new()
		for size in [count, count + 3]:
			var points := PackedVector3Array()
			points.resize(size)
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = points
			var mesh := ImporterMesh.new()
			mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, material)
			var before: int = buildings.counts().wall_vertices
			var laid: bool = buildings.wall(id, mesh, material)
			if size != count:
				# This prints one warning: stale records are reported, not used.
				check(not laid and mesh.get_surface_arrays(0)[Mesh.ARRAY_CUSTOM0] == null and buildings.counts().wall_vertices == before, "stale records were laid over a changed wall")
				continue
			var out := mesh.get_surface_arrays(0)
			var place: PackedFloat32Array = out[Mesh.ARRAY_CUSTOM0]
			var seeds: PackedVector2Array = out[Mesh.ARRAY_TEX_UV]
			check(laid and place.size() == count * 4 and seeds.size() == count and mesh.get_surface_material(0) == material and buildings.counts().wall_vertices == before + count,
					"%s: wall coordinates were not laid" % id)
			var sane := true
			for i in count:
				var along := place[i * 4]
				var width := place[i * 4 + 2]
				sane = sane and width >= 0.0 and along >= -0.01 and along <= width + 0.01 and seeds[i].x >= 0.0 and seeds[i].x < 1.0 and seeds[i].y >= 0.0 and seeds[i].y < 1.0
			check(sane, "%s: a wall vertex sits outside its own face" % id)
	check(not buildings.wall("no-such-section", ImporterMesh.new(), null), "a section without records is left alone")

	if failed:
		quit(1)
		return
	print("Buildings passed: %d sections, %d runs, %d panes, %d fittings" % [counts.sections, counts.runs, counts.panes, counts.fittings])
	quit()

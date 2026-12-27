extends Node
# Openings, wall finish and entrance lights for the baked buildings.
# godot/architecture.mjs reads the baked sections back as boxes and writes
# the records; Atum World's architecture module builds from them. Nothing
# here collides, opens or is saved: it is what the massing looks like at
# arm's length. Absent records, scenery draws exactly as it did before.
const Frames := preload("res://addons/anka_world/architecture/frames.gd")
const EntryLights := preload("res://addons/anka_world/architecture/entry_lights.gd")
const WindowLight := preload("res://addons/anka_world/architecture/window_light.gd")
const DATA := "res://data/"

var records := {}
var style := {}
var metal := ShaderMaterial.new()
var fitting := ShaderMaterial.new()
# One finish for each wall material a world has, by its name.
var finishes := {}
var lamps := {}
# The light lit rooms give the street, by section. Absent with records
# that carry no rooms, a style without `windows` and --no-window-light.
var spill := {}
var facade: ShaderMaterial
var glow := -1.0
# Which room each pane shows, by section, from the glass layout until the
# section is attached: a cell of pane centres and the seed of each.
var rooms := {}
const CELL := 4.0
var totals := {
	"sections": 0, "runs": 0, "panes": 0, "members": 0, "triangles": 0,
	"fittings": 0, "lights": 0, "wall_vertices": 0, "build_ms": 0.0,
	"window_lights": 0, "window_glass_m2": 0.0,
}
var night := -1.0
var rain := -1.0

func setup(scenery, economy := false) -> bool:
	if not FileAccess.file_exists(DATA + "architecture.json"): return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA + "architecture.json"))
	if not parsed is Dictionary or parsed.get("version") != 1:
		push_warning("Unreadable architecture records")
		return false
	records = parsed.sections
	style = parsed.style
	if economy:
		# The same members, drawn and lit less far.
		style.frames.range = style.frames.range * 0.6
		style.frames.fine_range = 40.0
		style.lights.fade_begin = style.lights.fade_begin * 0.6
		style.lights.shadow_range = 0.0
		# Rooms light the ground floor only, nearer and without shadows.
		if style.has("windows"):
			style.windows.levels = 1
			style.windows.fade_begin = style.windows.get("fade_begin", 60.0) * 0.6
			style.windows.shadow_range = 0.0
	if OS.get_cmdline_user_args().has("--no-window-light"):
		# The pass as it was before rooms lit the street, for matched pairs.
		style.erase("windows")
		style.lights.shadow_range = 0.0
	metal.shader = load("res://addons/anka_world/architecture/frame.gdshader")
	fitting.shader = load("res://addons/anka_world/architecture/fitting.gdshader")
	fitting.set_shader_parameter("glow", Color.html(style.lights.color))
	fitting.set_shader_parameter("power", style.lights.glow)
	if scenery.landscape: scenery.landscape.bind(metal)
	# Each pane takes its own angle and the daylight balance (pane.gdshaderinc).
	if scenery.facade.shader: scenery.facade.set_shader_parameter("pane_optics", 1.0)
	facade = scenery.facade
	return true

# Give a section's wall surface its block coordinates before it is packed.
func wall(id: String, mesh: ImporterMesh, mat: Material) -> bool:
	var section = records.get(id)
	if section == null or not section.has("walls"): return false
	var arrays := mesh.get_surface_arrays(0)
	var count: int = arrays[Mesh.ARRAY_VERTEX].size()
	if count != int(section.walls.vertices):
		push_warning("Architecture records do not match " + id + ". Run godot/architecture.mjs again.")
		return false
	var bytes := FileAccess.get_file_as_bytes(DATA + "architecture/" + id + ".bin")
	bytes = bytes.decompress(int(section.walls.bytes), FileAccess.COMPRESSION_GZIP)
	if bytes.size() != count * 24: return false
	arrays[Mesh.ARRAY_CUSTOM0] = bytes.slice(0, count * 16).to_float32_array()
	arrays[Mesh.ARRAY_TEX_UV] = bytes.slice(count * 16).to_vector2_array()
	mesh.clear()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat, "",
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	totals.wall_vertices += count
	return true

# openings.gd has just decided which room each pane of a section shows.
# Keep its seeds by pane so the street is lit by the windows that glow.
func glass(id: String, points: PackedVector3Array, seeds: PackedColorArray, uv: PackedVector2Array) -> void:
	var section = records.get(id)
	if not style.has("windows") or section == null or section.runs.is_empty(): return
	if not rooms.has(id): rooms[id] = {}
	var found: Dictionary = rooms[id]
	for i in range(0, points.size(), 6):
		# The glass shader draws a room only behind a face with a width.
		if uv[i].y <= 0.32: continue
		var centre := (points[i] + points[i + 2]) * 0.5
		var key := Vector3i((centre * CELL).round())
		if not found.has(key): found[key] = []
		found[key].append([centre, seeds[i].r])

# The seed of the pane face centred here, or 0 where no room is drawn.
static func room_at(found: Dictionary, at: Vector3) -> float:
	var base := Vector3i((at * CELL).round())
	var best := 0.0
	var near := 0.03
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for pane in found.get(base + Vector3i(dx, dy, dz), []):
					var d: float = at.distance_to(pane[0])
					if d < near:
						near = d
						best = pane[1]
	return best

# The stucco the wall already wears, with the finish laid over it. Headless
# runs keep the standard material, which is what they inspect.
func wall_finish(source: BaseMaterial3D, landscape) -> Material:
	if DisplayServer.get_name() == "headless": return null
	var plaster: ShaderMaterial = finishes.get(source.resource_name)
	if plaster == null:
		plaster = ShaderMaterial.new()
		finishes[source.resource_name] = plaster
		plaster.shader = load("res://plaster.gdshader")
		plaster.resource_name = source.resource_name
		plaster.set_shader_parameter("texture_albedo", source.albedo_texture)
		plaster.set_shader_parameter("texture_normal", source.normal_texture)
		plaster.set_shader_parameter("albedo", source.albedo_color)
		plaster.set_shader_parameter("normal_scale", source.normal_scale)
		plaster.set_shader_parameter("roughness", source.roughness)
		plaster.set_shader_parameter("uv1_scale", source.uv1_scale)
		var finish: Dictionary = style.plaster
		plaster.set_shader_parameter("joint_spacing", Vector2(finish.joint_spacing, style.get("storey", 3.21)))
		plaster.set_shader_parameter("joint_width", finish.joint_width)
		plaster.set_shader_parameter("runoff", finish.runoff)
		plaster.set_shader_parameter("foot", finish.foot)
		plaster.set_shader_parameter("mottle", finish.mottle)
		# It may come while it is raining.
		if rain >= 0.0: plaster.set_shader_parameter("rain", rain)
		if landscape: landscape.bind(plaster)
	return plaster

# Frames and fittings stream with the section they belong to.
func attach(id: String, root: Node3D) -> void:
	var section = records.get(id)
	if section == null or section.runs.is_empty(): return
	var began := Time.get_ticks_usec()
	var frames := Frames.build(section.runs, style.frames, metal)
	root.add_child(frames)
	totals.sections += 1
	totals.runs += section.runs.size()
	for key in ["panes", "members", "triangles"]:
		totals[key] += frames.get_meta(key)
	if not section.doors.is_empty():
		var lights := EntryLights.new()
		lights.name = "EntryLights"
		root.add_child(lights)
		lights.setup(section.doors, style.lights, fitting)
		lamps[id] = lights
		totals.fittings += lights.fittings
		totals.lights += lights.lights.size()
		if night >= 0.0: lights.set_night(night)
	if style.has("windows"):
		# A section drawn again from memory keeps the rooms it was given.
		var found: Dictionary = rooms.get(id, {})
		rooms.erase(id)
		if not found.is_empty():
			for run in section.runs:
				var frame := Frames.frame_of(run)
				for e in run.elements:
					if e.kind == "glass":
						e["room"] = room_at(found, frame * Vector3((e.u[0] + e.u[1]) * 0.5, (e.v[0] + e.v[1]) * 0.5, 0.0))
		var light := WindowLight.new()
		light.name = "WindowLight"
		light.setup(section.runs, style.windows)
		if light.lights.is_empty():
			light.free()
		else:
			root.add_child(light)
			spill[id] = light
			totals.window_lights += light.lights.size()
			totals.window_glass_m2 += light.glass_area
			if glow >= 0.0: light.set_night(glow)
	totals.build_ms += (Time.get_ticks_usec() - began) / 1000.0

# level runs from 0 by day to 1 at night; rain from 0 to 1.
func sync(level: float, wet: float) -> void:
	if not is_equal_approx(wet, rain):
		rain = wet
		metal.set_shader_parameter("rain", wet)
		for plaster in finishes.values(): plaster.set_shader_parameter("rain", wet)
	level = snappedf(level, 0.01)
	# Rooms light the street by the level their own glass is drawn with.
	var shown = facade.get_shader_parameter("night") if facade else null
	var lamp_level := snappedf(shown if shown != null else level, 0.01)
	if not is_equal_approx(lamp_level, glow):
		glow = lamp_level
		for id in spill:
			if is_instance_valid(spill[id]): spill[id].set_night(lamp_level)
	if is_equal_approx(level, night): return
	night = level
	var dusk: Array = style.lights.dusk
	fitting.set_shader_parameter("night", smoothstep(dusk[0], dusk[1], level))
	for id in lamps:
		if is_instance_valid(lamps[id]): lamps[id].set_night(level)

# What is loaded, and how many entrance lights are burning in view range.
func counts() -> Dictionary:
	var out := totals.duplicate()
	out["lit"] = 0
	for id in lamps:
		if is_instance_valid(lamps[id]): out.lit += lamps[id].lit()
	out["window_lit"] = 0
	for id in spill:
		if is_instance_valid(spill[id]): out.window_lit += spill[id].lit()
	out["night"] = night
	out["plaster"] = not finishes.is_empty()
	return out

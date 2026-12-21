extends Node
# Openings, wall finish and entrance lights for the baked buildings.
# godot/architecture.mjs reads the baked sections back as boxes and writes
# the records; Anka World's architecture module builds from them. Nothing
# here collides, opens or is saved: it is what the massing looks like at
# arm's length. Absent records, scenery draws exactly as it did before.
const Frames := preload("res://addons/anka_world/architecture/frames.gd")
const EntryLights := preload("res://addons/anka_world/architecture/entry_lights.gd")
const DATA := "res://data/"

var records := {}
var style := {}
var metal := ShaderMaterial.new()
var fitting := ShaderMaterial.new()
# One finish for each wall material a world has, by its name.
var finishes := {}
var lamps := {}
var totals := {
	"sections": 0, "runs": 0, "panes": 0, "members": 0, "triangles": 0,
	"fittings": 0, "lights": 0, "wall_vertices": 0, "build_ms": 0.0,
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
	metal.shader = load("res://addons/anka_world/architecture/frame.gdshader")
	fitting.shader = load("res://addons/anka_world/architecture/fitting.gdshader")
	fitting.set_shader_parameter("glow", Color.html(style.lights.color))
	fitting.set_shader_parameter("power", style.lights.glow)
	if scenery.landscape: scenery.landscape.bind(metal)
	# Each pane takes its own angle and the daylight balance (pane.gdshaderinc).
	if scenery.facade.shader: scenery.facade.set_shader_parameter("pane_optics", 1.0)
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
	totals.build_ms += (Time.get_ticks_usec() - began) / 1000.0

# level runs from 0 by day to 1 at night; rain from 0 to 1.
func sync(level: float, wet: float) -> void:
	if not is_equal_approx(wet, rain):
		rain = wet
		metal.set_shader_parameter("rain", wet)
		for plaster in finishes.values(): plaster.set_shader_parameter("rain", wet)
	level = snappedf(level, 0.01)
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
	out["night"] = night
	out["plaster"] = not finishes.is_empty()
	return out

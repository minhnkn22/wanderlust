extends Node3D
## Lakes, canals and pools of a place, with sloping shores: made by tools/lagoon, dressed by a table of data.
##
##   var lakes := Lagoon.new()
##   add_child(lakes)
##   lakes.open("res://data/shores.glb.bin", kinds, "res://assets/scans")      # see README.md for the kinds
##   lakes.materials["lagoon"].set_shader_parameter("wind", 3.0)

const Paving := preload("../paving/paving.gd")
const Mirror := preload("../environment/mirror.gd")
const HERE := "res://addons/anka_world/lagoon/"

## Enable planar mirror + skyline/lamp open-air reflections, Cox-Munk sun/moon path, daylight-gated caustics and night desaturation on water. Set before open().
var reflections := false
## Enable uneven wet-wash waterline, shining film and optional trodden dry-sand transition with foam/grit line on shores. Set before open().
var detailed_shore := false
## Number of crossing wave octaves in still.gdshader (13 by default; e.g. 7 for WebGL 2). Set before open().
var ripple_octaves := 13
## Number of open-air reflection rays in still.gdshader when reflections is true (5 by default; e.g. 3 for WebGL 2). Set before open().
var sky_rays := 5

var materials := {}
var _kinds := {}
var _water_shader: Shader
var _shore_shader: Shader


static func _worded(file: String, defines: PackedStringArray) -> Shader:
	var header := "shader_type spatial;"
	for d in defines: header += "\n#define " + d
	var out := Shader.new()
	out.code = FileAccess.get_file_as_string(HERE + file) \
		.replace("shader_type spatial;", header) \
		.replace("#include \"../", "#include \"res://addons/anka_world/")
	return out


func open(path: String, kinds: Dictionary, scans: String) -> bool:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state) != OK:
		push_error("Unreadable shores " + path)
		return false
	var scene := doc.generate_scene(state)
	_kinds = kinds
	var water_defs := PackedStringArray()
	if reflections:
		water_defs.append("ANKA_LAGOON_REFLECT")
		if sky_rays != 5: water_defs.append("ANKA_WATER_RAYS %d" % clampi(sky_rays, 1, 5))
	if ripple_octaves != 13: water_defs.append("ANKA_WATER_RIPPLES %d" % clampi(ripple_octaves, 3, 13))
	var water_shader: Shader = _worded("still.gdshader", water_defs) if not water_defs.is_empty() else preload("still.gdshader")
	var shore_shader: Shader = _worded("strand.gdshader", PackedStringArray(["ANKA_SHORE_BEACH"])) if detailed_shore else preload("strand.gdshader")
	_water_shader = water_shader
	_shore_shader = shore_shader
	var read := {}
	for kind in kinds:
		var row: Dictionary = kinds[kind]
		for name in [row.bed.scan, row.shore.scan]:
			if not read.has(name): read[name] = Paving.picture(scans.path_join(name + ".scan.bin"))
		var water := ShaderMaterial.new()
		water.shader = water_shader
		water.set_shader_parameter("bed", read[row.bed.scan])
		water.set_shader_parameter("bed_metres", row.bed.metres)
		water.set_shader_parameter("bed_tone", Paving.linear(row.bed.tone))
		water.set_shader_parameter("tiles", row.bed.get("tiles", 0.0))
		water.set_shader_parameter("loss", Vector3(row.loss[0], row.loss[1], row.loss[2]))
		water.set_shader_parameter("body", Paving.linear(row.body))
		water.set_shader_parameter("wind", row.get("wind", 1.6))
		water.set_shader_parameter("lap", row.get("lap", 0.008))
		materials[kind] = water
		var shore := ShaderMaterial.new()
		shore.shader = shore_shader
		shore.set_shader_parameter("scan", read[row.shore.scan])
		shore.set_shader_parameter("metres", row.shore.metres)
		shore.set_shader_parameter("low", Paving.linear(row.shore.low))
		shore.set_shader_parameter("high", Paving.linear(row.shore.high))
		shore.set_shader_parameter("relief", row.shore.get("relief", 1.0))
		shore.set_shader_parameter("patches", row.shore.get("patches", 0.12))
		shore.set_shader_parameter("level", row.level)
		materials[kind + " shore"] = shore
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			node.mesh.surface_set_material(i, materials[node.mesh.surface_get_material(i).resource_name])
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(scene)
	return true


## Extract water surface triangles and levels for `environment/mirror.gd` `setup()`.
func water_places() -> Array:
	var places := []
	for node: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var xf := node.global_transform if node.is_inside_tree() else node.transform
		for i in node.mesh.get_surface_count():
			var look: Material = node.mesh.surface_get_material(i)
			for key: String in _kinds:
				if look == materials.get(key):
					places.append({"faces": xf * Mirror.surface_faces(node.mesh, i), "level": float(_kinds[key].level), "look": look})
	return places


## Put all water meshes on `layer` (e.g. `Mirror.SELF` / `Surroundings.MIRROR`) so water never mirrors itself.
func set_water_layer(layer: int) -> void:
	for node: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			var look: Material = node.mesh.surface_get_material(i)
			for key: String in _kinds:
				if look == materials.get(key):
					node.layers = layer
					break


## Bind a `lighting/light_rig.gd` to every water material (for open-air reflections with `reflections = true`).
func bind_rig(rig) -> void:
	for key: String in _kinds:
		if materials.has(key):
			rig.bind(materials[key])


## Bind an `environment/skyline.gd` horizon and lamp ring to every water material (with `reflections = true`).
func bind_skyline(skyline) -> void:
	for key: String in _kinds:
		if not materials.has(key):
			continue
		materials[key].set_shader_parameter("anka_water_skyline", skyline.picture)
		materials[key].set_shader_parameter("anka_water_lamps", skyline.lamps)


## Bind a `shore/sand_relief.gd` and dry beach tones to sandy shore materials (with `detailed_shore = true`).
## If `kind_names` is empty, applies to every kind whose `shore.scan == "sand"`.
func bind_sand(relief, low: Color, high: Color, kind_names := []) -> void:
	var l := low.srgb_to_linear()
	var h := high.srgb_to_linear()
	for key: String in _kinds:
		if not kind_names.is_empty() and not (key in kind_names):
			continue
		if kind_names.is_empty() and _kinds[key].shore.scan != "sand":
			continue
		var shore: ShaderMaterial = materials.get(key + " shore")
		if shore == null:
			continue
		shore.set_shader_parameter("beach", 1.0)
		shore.set_shader_parameter("beach_low", Vector3(l.r, l.g, l.b))
		shore.set_shader_parameter("beach_high", Vector3(h.r, h.g, h.b))
		if relief:
			relief.bind(shore)


## Update sun/moon glitter path, daylight caustics, night desaturation, open-air town colour, shore sun and optional evening calm.
## When `balance`, `city`, `city_way` or `dusk` are omitted, reads them from `rig` if present.
func light(rig, town_tone := Vector3(0.34, 0.33, 0.30), window_glow := Vector3(0.085, 0.06, 0.04), evening_wind := 1.0, balance := Vector3.INF, city := Vector3.INF, city_way := Vector2.INF, dusk := Vector3.INF) -> void:
	if not balance.is_finite():
		balance = rig.balance if "balance" in rig else Vector3.ONE
	if not city.is_finite():
		city = rig.city_glow if "city_glow" in rig else Vector3.ZERO
	if not city_way.is_finite():
		city_way = rig.city_way if "city_way" in rig else Vector2(1.0, 0.0)
	if not dusk.is_finite():
		dusk = rig.dusk_glow if "dusk_glow" in rig else Vector3.ZERO
	var has_moon: bool = "moon" in rig and rig.moon != null and rig.moon.visible
	var by_moon: bool = has_moon or rig.sun_direction.y <= 0.0
	var shines: Vector3
	if not by_moon:
		shines = rig.sun_light()
	elif has_moon:
		shines = Vector3(rig.moon.light_color.r, rig.moon.light_color.g, rig.moon.light_color.b) * rig.moon.light_energy
	else:
		var mc: Color = rig.profile.get("moon_color", Color(0.62, 0.76, 1.0))
		var ms: float = float(rig.profile.get("moon_sky", 0.05))
		shines = Vector3(mc.r, mc.g, mc.b) * ms
	var shines_from: Vector3 = rig.sun_direction if not by_moon else (rig.profile.moon_direction as Vector3).normalized()
	var sky: Vector3 = rig.sky_light() * balance
	var walls: Vector3 = town_tone * (sky * 0.62 + rig.sun_light() * 0.08) + window_glow * (1.0 - rig.day)
	var in_sun: Vector3 = town_tone * rig.sun_light() * 0.55 * sqrt(maxf(1.0 - rig.sun_direction.y * rig.sun_direction.y, 0.0))
	var calm: float = lerpf(1.0, evening_wind, smoothstep(0.0, -0.12, rig.sun_direction.y)) if evening_wind != 1.0 else 1.0
	for key: String in _kinds:
		if materials.has(key):
			var w: ShaderMaterial = materials[key]
			w.set_shader_parameter("shines_from", shines_from)
			w.set_shader_parameter("shines", shines)
			w.set_shader_parameter("day", rig.day * (1.0 - rig.cover))
			w.set_shader_parameter("night", 1.0 - rig.day)
			w.set_shader_parameter("town", walls)
			w.set_shader_parameter("town_in_sun", in_sun)
			w.set_shader_parameter("anka_water_balance", balance)
			w.set_shader_parameter("anka_water_city", city)
			w.set_shader_parameter("anka_water_city_way", city_way)
			w.set_shader_parameter("anka_water_dusk", dusk)
			if evening_wind != 1.0:
				w.set_shader_parameter("wind", float(_kinds[key].get("wind", 1.6)) * calm)
		if materials.has(key + " shore"):
			materials[key + " shore"].set_shader_parameter("sun", rig.sun_direction)

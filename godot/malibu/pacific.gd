extends Node3D

# All rendering is in the rebased scene. Restore survey coordinates only
# for sampling the coast, phase functions, panorama, and acoustic field.
const ORIGIN := Vector3(-15000.0, 0.0, -3000.0)
const DATUM := -2.4
const GRID := 352
var data_path := "res://data/pacific.bin"
var ocean := MeshInstance3D.new()
var drops := MeshInstance3D.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()
var sound := preload("pacific_sound.gd").new()
var sky := ShaderMaterial.new()
var water := ShaderMaterial.new()
var ranges := ShaderMaterial.new()
var terrain: ShaderMaterial
var rain_material := ShaderMaterial.new()
var clock := 0.0
var daylight := 1.0
var marine := 0.0
var sun_access := 1.0
const MORNING_HAZE := Color("a9bdce")
var stations: Array
var latitude: float
var ridges: PackedByteArray
var sky_stamp := Vector4(-1.0, -1.0, -1.0, -1.0)


func _chunk(file: FileAccess) -> PackedByteArray:
	return file.get_buffer(file.get_32())


func _array(file: FileAccess) -> PackedByteArray:
	var size := file.get_32()
	return _chunk(file).decompress(size, FileAccess.COMPRESSION_DEFLATE)


func _ranges(file: FileAccess):
	ranges.shader = Shader.new()
	ranges.shader.code = _chunk(file).get_string_from_utf8()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _array(file).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL] = _array(file).to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV] = _array(file).to_vector2_array()
	arrays[Mesh.ARRAY_INDEX] = _array(file).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var hills := MeshInstance3D.new()
	hills.mesh = mesh
	hills.position = -ORIGIN
	hills.material_override = ranges
	hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hills)
	sky.set_shader_parameter("fullRelief", true)


func _maps() -> bool:
	var file := FileAccess.open(data_path, FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii() != "PAC1":
		push_error("Regenerate %s with node godot/pacific.mjs" % data_path)
		return false
	var metadata: Dictionary = JSON.parse_string(_chunk(file).get_string_from_utf8())
	latitude = metadata.latitude
	stations = metadata.stations
	for material in [sky, water]:
		var shader := Shader.new()
		shader.code = _chunk(file).get_string_from_utf8()
		material.shader = shader
	var tide := _chunk(file)
	var field := Image.create_from_data(1621, 471, false, Image.FORMAT_R8, tide)
	var bed := Image.create_from_data(1621, 471, false, Image.FORMAT_R8, _chunk(file))
	ridges = _chunk(file)
	var horizon := Image.create_from_data(1536, 71, false, Image.FORMAT_RGBA8, ridges)
	water.set_shader_parameter("origin", ORIGIN)
	water.set_shader_parameter("tidalMap", ImageTexture.create_from_image(field))
	water.set_shader_parameter("beachMap", ImageTexture.create_from_image(bed))
	sky.set_shader_parameter("skyline", ImageTexture.create_from_image(horizon))
	for key in ["skyDay", "skyGold", "skyMoon", "skyDusk", "storm", "ripples", "bottom"]:
		var image := Image.new()
		if image.load_webp_from_buffer(_chunk(file)) != OK:
			push_error("Invalid Pacific texture %s" % key)
			return false
		# TextureLoader flips WebP rows. DataTexture preserves survey row order.
		image.flip_y()
		if key == "ripples" or key == "bottom":
			image.generate_mipmaps()
		var texture := ImageTexture.create_from_image(image)
		if key != "bottom":
			sky.set_shader_parameter(key, texture)
		if key != "storm":
			water.set_shader_parameter(key, texture)
	# Older PAC1 fixtures have only the economical four-band sky.
	if file.get_position() < file.get_length():
		_ranges(file)
	add_child(sound)
	sound.setup(tide)
	return true


func setup() -> void:
	if not _maps():
		return
	# The isolated ocean lab has no scenery. In Malibu the terrain material
	# already exists before any sections stream in.
	var scenery = get_parent().get("scenery")
	if scenery:
		terrain = scenery.terrain
		# Old fixtures and economy mode retain the procedural surface.
		var survey_path := data_path.get_base_dir().path_join("ground-survey.json")
		if FileAccess.file_exists(survey_path) and not OS.get_cmdline_user_args().has("--economy"):
			var survey = JSON.parse_string(FileAccess.get_file_as_string(survey_path))
			var rect: Array = survey.rect
			terrain.set_shader_parameter("groundSurvey",scenery.texture("ground-survey.webp"))
			terrain.set_shader_parameter("surveyRect",Vector4(rect[0],rect[1],rect[2],rect[3]))
			terrain.set_shader_parameter("surveyFade",Vector4(survey.vergeFade[0],survey.vergeFade[1],survey.distanceFade[0],survey.distanceFade[1]))
			terrain.set_shader_parameter("surveyStrength",Vector2(survey.strength[0],survey.strength[1]))
		terrain.set_shader_parameter("origin", ORIGIN)
		terrain.set_shader_parameter("tidalMap", water.get_shader_parameter("tidalMap"))
		terrain.set_shader_parameter("damp", water.get_shader_parameter("bottom"))
	var grid := PlaneMesh.new()
	grid.size = Vector2.ONE * GRID * 0.5
	grid.subdivide_width = GRID - 1
	grid.subdivide_depth = GRID - 1
	ocean.mesh = grid
	ocean.material_override = water
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ocean.custom_aabb = AABB(Vector3(-2000, -1.1, -2000), Vector3(4000, 2.2, 4000))
	add_child(ocean)
	_rain()
	add_child(sun)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 140.0
	sun.shadow_normal_bias = 1.15
	sun.shadow_bias = 0.08
	sun.shadow_blur = 1.45
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env.sky.sky_material = sky
	# Diffuse and specular both sample the existing Pacific radiance map.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.19
	env.ssao_enabled = true
	env.ssao_radius = 0.65
	env.ssao_intensity = 1.65
	env.ssao_detail = .8
	env.ssao_light_affect = .24
	var indirect := not OS.get_cmdline_user_args().has("--economy")
	env.ssil_enabled = indirect
	env.ssil_radius = 2.6
	env.ssil_intensity = 1.25
	env.ssr_enabled = indirect
	env.ssr_max_steps = 48
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_strength = 0.91
	env.glow_hdr_threshold = 1.05
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func set_muted(value: bool) -> void:
	sound.set_muted(value)


# A station every 100 m. X decreases monotonically along the Malibu highway.
func _row(x: float) -> float:
	for i in range(1, stations.size()):
		if x >= stations[i][0]:
			return i - 1 + clampf(inverse_lerp(stations[i-1][0], stations[i][0], x), 0, 1)
	return stations.size() - 1


func _climate(i: int) -> Vector4:
	var s: Array = stations[i]
	return Vector4(s[1], s[2], s[3], s[4])


func _ridge(row: float, dir: Vector3) -> float:
	var u := (0.5 + atan2(dir.x, dir.z) / TAU) * 1536.0 - 0.5
	var lo := posmod(floori(u), 1536)
	var hi := (lo + 1) % 1536
	var j := mini(int(row), 69)
	var peak := 0.0
	for band in 4:
		var k := (j*1536 + lo)*4 + band
		var l := (j*1536 + hi)*4 + band
		var a := lerpf(ridges[k], ridges[l], u - floor(u))
		var b := lerpf(ridges[k+6144], ridges[l+6144], u - floor(u))
		peak = maxf(peak, lerpf(a, b, row - j))
	return peak / 625.0


func update_world(camera: Camera3D, hour: float, rain: float) -> void:
	if not ocean.is_inside_tree():
		return
	var delta := get_process_delta_time()
	clock += delta
	var eye := camera.global_position
	var p := eye + ORIGIN
	ocean.global_position = Vector3(snappedf(eye.x, 0.5), DATUM, snappedf(eye.z, 0.5))
	var row := _row(p.x)
	var i := mini(int(row), 69)
	var h := (hour - 12.0) * PI / 12.0
	var lat := deg_to_rad(latitude - p.z / 110980.0)
	var dir := Vector3(-sin(h), cos(lat)*cos(h), sin(lat)*cos(h))
	var day := smoothstep(-0.188, 0.086, dir.y)
	daylight = day
	var dusk := 1.0 - smoothstep(0.072, 0.46, dir.y)
	_light(dir, day, dusk, rain, _ridge(row, dir))
	water.set_shader_parameter("seaState", _climate(i).lerp(_climate(i + 1), row - i))
	water.set_shader_parameter("time", clock)
	water.set_shader_parameter("seaWind", rain)
	# Compensate the clear-water response of native ACES once, on both
	# sides of the waterline. Leave storm and moonlight radiance alone.
	var gain := Vector3(.80, .81, .79).lerp(Vector3(.95, .96, .90), dusk)
	gain = Vector3.ONE.lerp(gain, day * (1.0 - rain))
	# Twilight cools the shaded breakers before the night shader takes over.
	var twilight := (1.-smoothstep(.012,.125,dir.y))*day*(1.-rain)
	gain *= Vector3.ONE.lerp(Vector3(.69,.43,.50),twilight)
	water.set_shader_parameter("coastGain", gain)
	if terrain:
		terrain.set_shader_parameter("coastGain", gain)
		terrain.set_shader_parameter("shoreClock", clock)
		terrain.set_shader_parameter("shoreDay", day)
		terrain.set_shader_parameter("sunAccess", sun_access)
		terrain.set_shader_parameter("shoreWind", rain)
		terrain.set_shader_parameter("shoreCloud", rain)
		terrain.set_shader_parameter("shoreSun", dir)
	_conditions(water, dir, day, dusk, rain)
	# Updating sky uniforms also refreshes the reflection cubemap. Skip
	# sub-pixel changes while the camera is stationary or slowly moving.
	if (absf(hour - sky_stamp.x) > 0.003 or absf(row - sky_stamp.y) > 0.01
			or absf(rain - sky_stamp.z) > 0.005 or ((rain > 0.0 or day > 0.0) and absf(clock - sky_stamp.w) > 0.2)):
		sky_stamp = Vector4(hour, row, rain, clock)
		_conditions(sky, dir, day, dusk, rain)
		sky.set_shader_parameter("ridgeRow", (row + 0.5) / 71.0)
	drops.visible = rain > 0.015
	if drops.visible:
		drops.global_position = eye
		rain_material.set_shader_parameter("seconds", clock)
		rain_material.set_shader_parameter("amount", rain * (0.22 + 0.78*day))
	sound.global_position = eye
	sound.mix_at(p, clock, rain, delta)


func _conditions(mat: ShaderMaterial, dir: Vector3, day: float, dusk: float, rain: float) -> void:
	mat.set_shader_parameter("marine",marine)
	mat.set_shader_parameter("sunAccess",sun_access)
	mat.set_shader_parameter("sun", dir)
	mat.set_shader_parameter("day", day)
	mat.set_shader_parameter("dusk", dusk)
	mat.set_shader_parameter("cover", rain)
	mat.set_shader_parameter("oceanTime", clock)


func _light(dir: Vector3, day: float, dusk: float, rain: float, peak: float) -> void:
	# dayArc.js ridgeLight and sunlight.js solarLight, with native fill and tone mapping.
	var elevation := asin(dir.y)
	var visibility := 1.0 - smoothstep(0, 0.038, peak) * (1.0 - smoothstep(peak-0.036, peak+0.032, elevation))
	var altitude := maxf(0.0, rad_to_deg(elevation))
	var air := 1.0 / (maxf(dir.y, 0.0) + 0.50572 * pow(altitude + 6.07995, -1.6364))
	var optical := minf(19.0, air - 1.0)
	# Morning marine layer lifts as the sun climbs. Rain owns its own haze.
	marine = smoothstep(0.0, .28, dir.x) * (1.0-smoothstep(.19,.71,dir.y)) * day * (1.-rain)
	sun_access = visibility * (1.-.38*marine)
	var direct := smoothstep(-0.019, 0.055, dir.y) * (1.0 - rain) * (1.0 - rain) * sun_access
	if ranges.shader:
		# environment.js local air in linear light, plus weather.js storm mix.
		var haze := Color("799dbe").srgb_to_linear().lerp(Color("d99b82").srgb_to_linear(), dusk)
		haze = Color("101d34").srgb_to_linear().lerp(haze, day)
		var storm := Color("142132").srgb_to_linear().lerp(Color("9db2c4").srgb_to_linear(), day)
		haze = haze.lerp(storm, rain)
		haze = haze.lerp(MORNING_HAZE.srgb_to_linear(), .72*marine)
		var density := 0.00149 + 0.00166*(1.0-day) + 0.00015*dusk + 0.005488*rain
		density *= 1.0 - 0.13*day*(1.0-rain)*(1.0-0.64*dusk)
		ranges.set_shader_parameter("air", Vector3(haze.r, haze.g, haze.b))
		ranges.set_shader_parameter("rangeSun", dir)
		ranges.set_shader_parameter("climate", Vector4(day, dusk, rain, direct))
		ranges.set_shader_parameter("extinction", density+.00185*marine)
	sun.look_at(sun.global_position - Vector3(dir.x, maxf(dir.y, 0.105), dir.z))
	sun.light_color = Color(1, 0.965*exp(-0.067*optical), 0.928*exp(-0.174*optical)).linear_to_srgb()
	sun.light_energy = direct * (2.65 + 0.25*dusk) * exp(-0.046 * optical)
	sun.visible = direct > 0.001
	# Blend the directional sky with a warm ground term. Back off the sky
	# toward sunset so the bright horizon does not wash out shaded sand.
	var fill := Color("eeca9e").lerp(Color("b3c5eb"), dusk).lerp(Color("bad2ec"), rain)
	var overhead:=smoothstep(.42,.88,dir.y)*(1.-rain)
	fill=fill.lerp(Color("c4d1e2"),.65*overhead)
	env.ambient_light_color = Color("a5b7dc").lerp(fill, day)
	env.ambient_light_sky_contribution = 0.08 + day * (0.53 - 0.46*dusk)
	env.ambient_light_energy = 0.14 + day * (0.425 - 0.15*dusk + 0.38*rain)
	env.tonemap_exposure = 1.22 - 0.29*day + .08*day*dusk
	var air_color := Color("718fa9").lerp(Color("a48679"), dusk).lerp(Color("9db2c4"), rain)
	env.fog_light_color = Color("293850").lerp(air_color, day).lerp(MORNING_HAZE,.42*marine)
	env.fog_sun_scatter = .19 + .08*dusk*day*(1.-rain)
	env.glow_intensity = .4 + .09*day*dusk*(1.-rain)
	env.fog_density = .00185*marine + 0.0015 - 0.0006*dusk + 0.00195*(1.0 - day) + 0.0055*rain


func _rain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var points := PackedVector3Array()
	for i in 1850:
		var p := Vector3(rng.randf_range(-19, 19), rng.randf()*18, rng.randf_range(-19, 19))
		points.append(p)
		points.append(p + Vector3(-0.043, 0.25, 0.014))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	rain_material.shader = Shader.new()
	rain_material.shader.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform float seconds;
uniform float amount;
varying float opacity;
void vertex() {
	vec3 p = VERTEX;
	float tip = float(VERTEX_ID % 2) * .25;
	p.y = mod(p.y - tip - 12.*seconds, 18.) - 3. + tip;
	p.x += sin(.62*seconds)*.4 - p.y*.092;
	opacity = smoothstep(2.2,3.1,length(p.xz))*clamp(1.-length(p.xz)/20.,0.,1.)*smoothstep(-2.,-.7,p.y);
	VERTEX = p;
}
void fragment() {
	ALBEDO = vec3(.85,.9,.98);
	ALPHA = .32*opacity*amount;
}
"""
	drops.mesh = mesh
	drops.material_override = rain_material
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.extra_cull_margin = 4.0
	drops.visible = false
	add_child(drops)

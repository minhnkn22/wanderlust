extends Node3D

# All rendering is in the rebased scene. Restore survey coordinates only
# for sampling the coast, phase functions, panorama, and acoustic field.
const ORIGIN := Vector3(-15000.0, 0.0, -3000.0)
const DATUM: float = preload("sea.gd").LEVEL
const GRID := 352
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Atmosphere := preload("res://addons/anka_world/lighting/atmosphere.gd")
const Simple := preload("res://addons/anka_world/display/simple.gd")
const Pictures := preload("res://addons/anka_world/pictures.gd")
# What is specific to this coast. Everything else is the shared light rig.
const LIGHT := {
	# Clean Pacific air. A hazy inland day is nearer 0.3.
	"atmosphere": {"aerosol_depth": 0.085, "stratosphere_depth": 0.03},
	"adaptation": 0.4,
	"glow_meter": 1.0,
	"twilight": 2,
	"cloud_amount": 0.92,
	"cloud_height": 1700.0,
	# An hour here passes in three minutes, so shadows cross the ground
	# twenty times too fast. Clouds at 2.5 times a fresh sea breeze sit
	# between that and the clock on the wall.
	"cloud_wind": Vector2(32.0, 10.0),
	"high_wind": Vector2(80.0, 30.0),
	# The morning marine layer cuts visibility to a few kilometres.
	"haze_extinction": 0.3,
	"moon_sky": 0.035,
	"overcast_tint": Color(0.74, 0.85, 1.0),
	"moon_direction": Vector3(-0.8457, 0.3725, 0.3826),
}
# The photographed storm deck in PAC1: u at azimuth zero, v at the horizon and v per
# radian of elevation, after the row flip in _maps.
const STORM_FRAME := Vector3(0.5, 0.01538, 0.6268)
# Chaparral, deep water and the clear-water response under the tone curve.
const RIDGE_ALBEDO := Vector3(0.085, 0.092, 0.07)
const WATER_GAIN := Vector3(0.80, 0.81, 0.79)
const NIGHT_WATER := Vector3(0.026, 0.049, 0.082)
# Light lost per metre near the water on a clear day, a visual range of
# about 16 km. The browser game hid its short view behind ten times that.
const CLEAR_AIR := 0.00025
var data_path := "res://data/pacific.bin"
var ocean := MeshInstance3D.new()
var drops := MeshInstance3D.new()
var rig := Rig.new()
var env: Environment = rig.environment
var sun: DirectionalLight3D = rig.sun
var sound := preload("pacific_sound.gd").new()
var sky: ShaderMaterial = rig.sky_material
var water := ShaderMaterial.new()
var ranges := ShaderMaterial.new()
var terrain: ShaderMaterial
var rain_material := ShaderMaterial.new()
var bounce := false
var clock := 0.0
var daylight := 1.0
var marine := 0.0
var sun_access := 1.0
var stations: Array
var latitude: float
var ridges: PackedByteArray
var sky_stamp := Vector4(-1.0, -1.0, -1.0, -1.0)
# False when a PAC1 shader no longer has the lines the adapter replaces.
var native_water := false
var native_ranges := false
var native_vessels := false
var native_surface := false
var skyline: ImageTexture
var cabin_sky := Vector3.ONE
var cabin_sun := Vector3.ZERO
var reference_light := 1.0

# Far water for the sky below the horizon and for the ocean mesh where it
# fades out. Rough water mirrors sky from well above the horizon, so the
# sea meets the sky as a darker line that distance then softens.
const COAST := """
uniform vec3 coastLight;
uniform vec3 coastSun;
vec3 coastFar(vec3 ray, float eye) {
	float down = max(-ray.y, 0.0);
	vec3 mirror = normalize(vec3(ray.x, down + 0.11, ray.z));
	vec3 reflected = min(anka_sky(mirror, true), vec3(6.0));
	float fresnel = 0.02 + 0.5 * pow(1.0 - min(down * 1.6, 1.0), 5.0);
	vec3 sea = mix(vec3(0.010, 0.040, 0.066) * coastLight, reflected, fresnel);
	vec2 level = anka_sun_dir.xz;
	float facing = max(0.0, dot(ray.xz, level) / max(0.001, length(ray.xz) * length(level)));
	float low = smoothstep(-0.024, 0.032, anka_sun_dir.y) * (1.0 - smoothstep(0.15, 0.44, anka_sun_dir.y));
	vec2 swell = 0.096 * ray.xz + ray.y * vec2(0.277, 0.715) + vec2(-0.0017, 0.0028) * oceanTime;
	vec2 glints = texture(ripples, swell).rb - 0.5;
	float sheen = dot(glints, vec2(0.058, 0.106)) * (1.0 - exp(-41.0 * down));
	float path = pow(facing, 17.0) * 0.18 + pow(facing, 264.0) * 0.51 + pow(facing, 1784.0) * 0.53;
	sea += coastSun * path * low * (1.0 + sheen);
	float lunar = pow(max(0.0, dot(normalize(ray.xz + 1.0e-5), normalize(anka_moon_dir.xz))), 56.0);
	sea += anka_moon_radiance * 0.006 * lunar * (1.0 + sheen);
	sea *= 1.0 + 0.34 * sheen;
	return anka_aerial(sea, ray, min(eye / max(down, 1.0e-4), 80000.0));
}
"""

# The shared sky with this coast's sea and surveyed ridge lines.
const SKY := """
shader_type sky;
render_mode disable_fog;
#include "res://addons/anka_world/lighting/sky.gdshaderinc"
uniform sampler2D ripples : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skyline : filter_linear, repeat_enable;
uniform float ridgeRow;
uniform bool fullRelief = false;
uniform float oceanTime;
// Not POSITION: reading it rebuilds the light probe whenever the camera moves.
uniform float skyEye = 3.0;
uniform vec3 ridgeLight;
%s
void sky() {
	vec3 d = EYEDIR;
	vec3 c = anka_sky(d, AT_CUBEMAP_PASS);
	float lift = asin(clamp(d.y, -1.0, 1.0));
	if (d.y < 0.002) {
		vec3 sea = coastFar(d, skyEye);
		c = mix(sea, c, smoothstep(-0.004, 0.001, d.y));
	}
	// Probes keep all four bands. In direct views only the outermost
	// silhouette lies beyond the relief mesh.
	vec4 peaks = textureLod(skyline, vec2(0.5 + atan(d.x, d.z) / TAU, ridgeRow), 0.0) * 0.408;
	for (int i = 3; i >= 0; i--) {
		if (fullRelief && !AT_CUBEMAP_PASS && i < 3) break;
		float mask = smoothstep(0.0, 0.005, peaks[i]) * (1.0 - smoothstep(peaks[i] - 0.001, peaks[i] + 0.0017, lift));
		vec3 land = anka_aerial(ridgeLight, d, 2400.0 + 3200.0 * float(i));
		c = mix(c, land, mask * smoothstep(-0.007, 0.0, lift));
	}
	COLOR = c;
}
"""

# Point the PAC1 water at the same sky. Its reflections and distant
# colour then follow the hour, cloud and haze without a second model.
const WATER_SKY := """
#include "res://addons/anka_world/lighting/sky.gdshaderinc"
uniform float coastEye = 3.0;
uniform sampler2D skyline : filter_linear, repeat_enable;
uniform float ridgeRow;
uniform vec3 ridgeLight;
%s
vec3 panorama(float yaw,float altitude,float solarY,float warm,float lit,float lunar){
	float azimuth = yaw + atan(sun.x, sun.z);
	float c = cos(altitude);
	vec3 d = vec3(sin(azimuth) * c, sin(altitude), cos(azimuth) * c);
	// The hills stand between the water and the glow behind them.
	vec4 peaks = textureLod(skyline, vec2(0.5 + atan(d.x, d.z) / TAU, ridgeRow), 0.0) * 0.408;
	float peak = max(max(peaks.x, peaks.y), max(peaks.z, peaks.w));
	float land = smoothstep(0.0, 0.01, peak) * (1.0 - smoothstep(peak - 0.03, peak + 0.03, altitude));
	return mix(anka_sky(d, true), ridgeLight, land);
}
vec3 horizonWater(vec3 ray,vec3 light,float daylight,float sunset){
	return coastFar(ray, coastEye);
}
"""

# The PAC1 water shader keeps its waves and foam. How it mirrors the sky is
# Atum World's, and the water's own colour is read off photographs beside
# the white pier buildings: clear bay water in sun returns about 0.02, 0.12
# and 0.17 of the light. Each pair is found once in the shader.
const WATER_EDITS := [
	["   vec3 r=reflect(-eye,n);\n", """   vec2 across=fwidth(p);
   float hidden=anka_water_hidden(anka_water_slope(3.5+7.*seaWind),max(across.x,across.y));
   n=anka_water_visible(n,eye,hidden);
   vec3 r=anka_water_mirror(n,eye,hidden);
"""],
	["vec3 shelf=mix(vec3(.01,.195,.218),", "vec3 shelf=mix(vec3(.016,.138,.188),"],
	["vec3 litBank=mix(vec3(.017,.255,.244),", "vec3 litBank=mix(vec3(.035,.185,.208),"],
	["body+=pool*vec3(.002,.139,.129)", "body+=pool*vec3(.008,.082,.088)"],
	["float fresnel=.021+mix(.55,.44,shallow)*glancing;", "float fresnel=anka_water_fresnel(dot(eye,n),hidden);"],
	["vec3 col=mix(body,skyColor*.77,fresnel);", "vec3 col=mix(body,skyColor/max(coastGain,vec3(.02)),fresnel);"],
	# Foam lies where its amount passes the height of a fine web, so it tears
	# into lace instead of thinning like mist.
	["col=mix(col,white*(.69+.38*lace.r),min(foam,1.));", """vec3 web=texture(ripples,transport*1.9+.05*lace.rg).rgb;
   float torn=.5+.8*(web.g-.5)+.75*(small.r-.5)+.6*(lace.g-.5);
   float much=clamp(foam,0.,1.);
   float blend=mix(.2,.6,smoothstep(.015,.35,max(across.x,across.y)));
   float lying=smoothstep(torn-blend,torn+blend,much*.8)*(.25+.75*much);
   col=mix(col,white*(.55+.36*lace.r+.26*web.r),lying);"""],
	# Near water never shows the distant sheet and far water shows nothing
	# else, so each pixel works out only the sky it uses.
	["vec3 distanceWater=horizonWater(-eye,sun,day,dusk);", "vec3 distanceWater=col; if(haze>0.||marine>0.)distanceWater=horizonWater(-eye,sun,day,dusk);"],
	["vec3 skyColor=min(vec3(2.5),panorama(yaw,lift,sun.y,dusk,day,moonYaw(r)));", """vec3 skyColor=vec3(0.); if(viewDist<757.)skyColor=panorama(yaw,lift,sun.y,dusk,day,moonYaw(r));
   skyColor*=min(1.,2.5/max(.001,max(skyColor.r,max(skyColor.g,skyColor.b))));"""],
	["   col=mix(col,skyColor*.56,smoothstep(103.,950.,viewDist)*.35);\n", ""],
]
const VESSELS := """
	vec4 vessel = anka_vessel_mirror(w, r, .04);
	col += (vessel.rgb - skyColor) / max(coastGain, vec3(.02)) * vessel.a * clamp(fresnel*1.3, 0., .8);
"""


func _chunk(file: FileAccess) -> PackedByteArray:
	return file.get_buffer(file.get_32())


func _array(file: FileAccess) -> PackedByteArray:
	var size := file.get_32()
	return _chunk(file).decompress(size, FileAccess.COMPRESSION_DEFLATE)


func _ranges(file: FileAccess):
	ranges.shader = Shader.new()
	var code := _chunk(file).get_string_from_utf8()
	# Keep the surveyed veil but take its colour from the sky behind it.
	var haze := "vec3 haze=air*(.88+.12*smoothstep(400.,3200.,d))+day*scatter*vec3(.106,.063,.035);"
	var mode := "render_mode unshaded, cull_disabled, fog_disabled;"
	native_ranges = code.contains(haze) and code.contains(mode)
	if native_ranges:
		code = code.replace(mode, mode + "\n#include \"res://addons/anka_world/lighting/sky.gdshaderinc\"")
		code = code.replace(haze, "vec3 haze=mix(air,anka_atmosphere(normalize(vec3(ray.x,max(ray.y,.012*d),ray.z))),climate.x*(1.-cloud));")
		rig.bind(ranges)
	ranges.shader.code = Simple.adapt(code)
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
	# PAC1 still carries the panorama sky of the browser game. The native
	# sky replaces it. Only the water shader is compiled from the pack.
	_chunk(file)
	rig.setup(LIGHT, _sky_shader())
	water.shader = Shader.new()
	water.shader.code = Simple.adapt(_water_code(_chunk(file).get_string_from_utf8()))
	if native_water:
		rig.bind(water)
	var tide := _chunk(file)
	var field := Image.create_from_data(1621, 471, false, Image.FORMAT_R8, tide)
	var bed := Image.create_from_data(1621, 471, false, Image.FORMAT_RG8, _chunk(file))
	ridges = _chunk(file)
	var horizon := Image.create_from_data(1536, 71, false, Image.FORMAT_RGBA8, ridges)
	water.set_shader_parameter("origin", ORIGIN)
	water.set_shader_parameter("tidalMap", ImageTexture.create_from_image(field))
	water.set_shader_parameter("beachMap", ImageTexture.create_from_image(bed))
	skyline = ImageTexture.create_from_image(horizon)
	sky.set_shader_parameter("skyline", skyline)
	water.set_shader_parameter("skyline", skyline)
	for key in ["skyDay", "skyGold", "skyMoon", "skyDusk", "storm", "ripples", "bottom"]:
		var chunk := _chunk(file)
		# The rewritten water reads the sky through the rig and no longer needs the four panoramas.
		if native_water and key in ["skyDay", "skyGold", "skyMoon", "skyDusk"]: continue
		var image := Image.new()
		if image.load_webp_from_buffer(chunk) != OK:
			push_error("Invalid Pacific texture %s" % key)
			return false
		# TextureLoader flips WebP rows. DataTexture preserves survey row order.
		image.flip_y()
		if key == "ripples" or key == "bottom":
			image.generate_mipmaps()
		var texture := ImageTexture.create_from_image(image)
		if key == "ripples":
			sky.set_shader_parameter(key, texture)
		if key == "storm":
			rig.set_overcast(texture, STORM_FRAME)
		elif not native_water or key in ["ripples", "bottom"]:
			water.set_shader_parameter(key, texture)
	rig.set_clouds(_deck("low"), _deck("high"))
	# Older PAC1 fixtures have only the economical four-band sky.
	if file.get_position() < file.get_length():
		_ranges(file)
	add_child(sound)
	sound.setup(tide)
	return true


# Cloud decks made from CC0 sky photographs by Atum World's tools/cloud_deck.py.
func _deck(which: String) -> Texture2D:
	var tex := Pictures.load_texture(data_path.get_base_dir() + "/sky-%s.webp.bin" % which)
	if tex == null:
		push_warning("No %s cloud deck. The sky stays clear." % which)
		return null
	return tex


func _sky_shader() -> Shader:
	var shader := Shader.new()
	shader.code = Simple.adapt(SKY % COAST)
	return shader


func _water_code(code: String) -> String:
	var sky_lookup := "vec3 panorama(float yaw,float altitude"
	var far_lookup := "vec3 horizonWater(vec3 ray,vec3 light"
	var anchor := "uniform float dusk;\n"
	native_water = code.contains(sky_lookup) and code.contains(far_lookup) and code.count(anchor) == 1
	if not native_water:
		push_warning("PAC1 water keeps its panorama sky. Regenerate %s." % data_path)
		return code
	code = code.replace(sky_lookup, "vec3 panoramaPhoto(float yaw,float altitude")
	code = code.replace(far_lookup, "vec3 horizonWaterPhoto(vec3 ray,vec3 light")
	# The overcast deck is already in the reflected sky.
	code = code.replace("skyColor=mix(skyColor,vec3(.32,.419,.52),cover);", "")
	native_surface = WATER_EDITS.all(func(edit): return code.count(edit[0]) == 1)
	if native_surface:
		for edit in WATER_EDITS: code = code.replace(edit[0], edit[1])
		code = code.replace(anchor, "#include \"res://addons/anka_world/water/surface.gdshaderinc\"\n" + anchor)
	else:
		push_warning("PAC1 water keeps its own reflections. Regenerate %s." % data_path)
	# Boats mirrored in the swell, in place of the sky they stand against.
	var wet := "vec2 pier=mat2("
	native_vessels = code.count(wet) == 1 and code.contains("fresnel=")
	if native_vessels:
		code = code.replace(wet, VESSELS + wet)
		code = code.replace(anchor, "#include \"res://addons/anka_world/water/vessels.gdshaderinc\"\n" + anchor)
	return code.replace(anchor, anchor + WATER_SKY % COAST)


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
		terrain.set_shader_parameter("skyline", skyline)
		terrain.set_shader_parameter("tidalMap", water.get_shader_parameter("tidalMap"))
		terrain.set_shader_parameter("damp", water.get_shader_parameter("bottom"))
		rig.bind(terrain)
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
	add_child(rig)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 140.0
	if Simple.needed():
		# Every split draws all it holds once more, and a browser has few draw calls to spare.
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_split_1 = 0.16
		sun.directional_shadow_max_distance = 90.0
	sun.shadow_normal_bias = 1.15
	sun.shadow_bias = 0.08
	sun.shadow_blur = 1.45
	if Simple.needed():
		# Half the texels lie twice as far apart, and its filter does not lean with the ground.
		sun.shadow_normal_bias = 2.6
		sun.shadow_bias = 0.12
	var noon := Atmosphere.sun_direction(latitude, 12.0)
	rig.sun_direction = noon
	rig.update_light()
	reference_light = Atmosphere.luminance(_flat_light(noon))
	env.fog_enabled = true
	env.fog_sun_scatter = 0.04
	env.ssao_enabled = true
	env.ssao_radius = 0.65
	env.ssao_intensity = 1.65
	env.ssao_detail = .8
	env.ssao_light_affect = .24
	var indirect := not OS.get_cmdline_user_args().has("--economy")
	env.ssil_enabled = indirect
	bounce = indirect
	env.ssil_radius = 2.6
	env.ssil_intensity = 1.25
	env.ssr_enabled = indirect
	env.ssr_max_steps = 48
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_strength = 0.91
	env.glow_hdr_threshold = 1.05
	if Simple.needed():
		# There each of these draws the picture into a store that holds nothing brighter than white before the tone curve sees it.
		env.glow_enabled = false
		env.ssao_enabled = false
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


# Bounce from what is on the screen. In the car it leaves dark specks where a
# bright window meets a dim lining, and the cabin has its own traced light.
func room(own_light: bool) -> void:
	var want := bounce and not own_light
	if env.ssil_enabled != want: env.ssil_enabled = want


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
	var dir := Atmosphere.sun_direction(latitude - p.z / 110980.0, hour)
	var day := smoothstep(-0.188, 0.086, dir.y)
	daylight = day
	var dusk := 1.0 - smoothstep(0.072, 0.46, dir.y)
	_light(dir, day, dusk, rain, _ridge(row, dir))
	water.set_shader_parameter("seaState", _climate(i).lerp(_climate(i + 1), row - i))
	rig.time = clock
	water.set_shader_parameter("time", clock)
	water.set_shader_parameter("seaWind", rain)
	water.set_shader_parameter("coastEye", maxf(eye.y - DATUM, 1.0))
	# Water and wet sand carry their own shading. Scale it by the light
	# now falling on them, relative to the clear noon they were made for.
	# They were drawn dimmer than a white surface in full sun, so they lose
	# less than the light does as it falls.
	var lit := _flat_light(dir) / reference_light
	var level := Atmosphere.luminance(lit)
	lit *= pow(maxf(level, 1e-6), -0.4) if level < 1.0 else 1.0
	lit *= WATER_GAIN.lerp(Vector3.ONE, rain)
	# PAC1 blends to a fixed moonlit tint and applies one gain to the sum.
	# Hand over where the fading light meets that tint, and solve the gain
	# so the lit share alone follows the sky.
	var sea_day := smoothstep(0.05, 0.2, Atmosphere.luminance(lit))
	var moonlit := NIGHT_WATER * (1.0 - sea_day)
	var gain := (moonlit + lit * sea_day) / (moonlit + Vector3.ONE * sea_day)
	water.set_shader_parameter("coastGain", gain)
	if terrain:
		terrain.set_shader_parameter("coastGain", gain)
		terrain.set_shader_parameter("shoreClock", clock)
		terrain.set_shader_parameter("shoreDay", sea_day)
		terrain.set_shader_parameter("sunAccess", sun_access)
		terrain.set_shader_parameter("shoreWind", rain)
		terrain.set_shader_parameter("shoreCloud", rain)
		terrain.set_shader_parameter("shoreSun", dir)
	# The native sky supplies the warmth the PAC1 water once added itself.
	_conditions(water, dir, sea_day, 0.0 if native_water else dusk, rain)
	# Updating sky uniforms also refreshes the reflection cubemap. Skip
	# sub-pixel changes while the camera is stationary or slowly moving.
	if (absf(hour - sky_stamp.x) > 0.003 or absf(row - sky_stamp.y) > 0.01
			or absf(rain - sky_stamp.z) > 0.005 or ((rain > 0.0 or day > 0.0) and absf(clock - sky_stamp.w) > 0.2)):
		sky_stamp = Vector4(hour, row, rain, clock)
		_conditions(sky, dir, day, dusk, rain)
		sky.set_shader_parameter("ridgeRow", (row + 0.5) / 71.0)
		water.set_shader_parameter("ridgeRow", (row + 0.5) / 71.0)
		if terrain: terrain.set_shader_parameter("ridgeRow", (row + 0.5) / 71.0)
		sky.set_shader_parameter("skyEye", maxf(eye.y - DATUM, 1.0))
		_sky(dir)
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


# Display radiance of a white surface lying roughly flat. Foam and wave
# faces also turn toward a low sun, so the direct share never reaches zero.
func _flat_light(dir: Vector3) -> Vector3:
	var level: float = rig.profile.sun_gain * rig.gain
	var open := (1.0 - rig.cover) * (1.0 - rig.cover)
	var facing := 0.6 + 0.4 * maxf(dir.y, 0.0)
	var deck: float = rig.cover * rig.profile.overcast_transmission * maxf(dir.y, 0.0)
	return (rig.direct * (open * rig.sun_access * facing + deck) + rig.skylight) * level


func _sky(dir: Vector3) -> void:
	rig.update_sky()
	var level: float = rig.profile.sun_gain * rig.gain
	var open := (1.0 - rig.cover) * (1.0 - rig.cover)
	var lit := rig.direct * (level * open * rig.sun_access)
	var flat := _flat_light(dir)
	# Diffuse and direct light on level white, for interiors.
	cabin_sun = lit
	cabin_sky = rig.skylight * level + rig.direct * (rig.cover * rig.profile.overcast_transmission * maxf(dir.y, 0.0) * level)
	water.set_shader_parameter("anka_vessel_light", flat)
	for material in [sky, water, terrain]:
		if material:
			material.set_shader_parameter("coastLight", flat)
			material.set_shader_parameter("coastSun", lit)
			material.set_shader_parameter("ridgeLight", RIDGE_ALBEDO * (lit * 0.4 + rig.skylight * level))


func _light(dir: Vector3, day: float, dusk: float, rain: float, peak: float) -> void:
	# Terrain shadow from the surveyed ridge line, as before.
	var elevation := asin(dir.y)
	var visibility := 1.0 - smoothstep(0, 0.038, peak) * (1.0 - smoothstep(peak-0.036, peak+0.032, elevation))
	# Morning marine layer lifts as the sun climbs. Rain owns its own haze.
	marine = smoothstep(0.0, .28, dir.x) * (1.0-smoothstep(.19,.71,dir.y)) * day * (1.-rain)
	sun_access = visibility * (1.-.38*marine)
	rig.sun_direction = dir
	rig.cover = rain
	rig.haze = marine
	rig.sun_access = sun_access
	# High cloud thickens ahead of the evening, when it takes the colour.
	rig.profile.high_amount = lerpf(0.26, 0.62, 1.0 - smoothstep(0.15, 0.62, dir.y)) if dir.x < 0.0 else 0.26
	rig.update_light()
	if ranges.shader:
		# Veil colour at night and under cloud, and at every hour for packs
		# whose relief shader predates the shared sky.
		var level: float = rig.profile.sun_gain * rig.gain
		var air := (rig.skylight * (level * 1.6)).lerp(rig.overcast_light * 0.86, rain)
		ranges.set_shader_parameter("air", air)
		ranges.set_shader_parameter("rangeSun", dir)
		ranges.set_shader_parameter("climate", Vector4(day, dusk, rain, clampf(rig.sun_energy / 2.6, 0.0, 1.0)))
		ranges.set_shader_parameter("extinction", CLEAR_AIR + .0055*rain + .00185*marine)
	env.glow_intensity = .4 + .09*day*dusk*(1.-rain)
	# The colour of the air comes from the sky behind each object.
	env.fog_density = CLEAR_AIR + .00185*marine + 0.0055*rain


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
	rain_material.shader.code = Simple.adapt("""
shader_type spatial;
render_mode unshaded, depth_draw_never;
#include "res://addons/anka_world/weather/shelter.gdshaderinc"
varying vec3 rain_position;
uniform float seconds;
uniform float amount;
varying float opacity;
void vertex() {
	vec3 p = VERTEX;
	float tip = float(VERTEX_ID % 2) * .25;
	p.y = mod(p.y - tip - 12.*seconds, 18.) - 3. + tip;
	p.x += sin(.62*seconds)*.4 - p.y*.092;
	opacity = smoothstep(2.2,3.1,length(p.xz))*clamp(1.-length(p.xz)/20.,0.,1.)*smoothstep(-2.,-.7,p.y);
	rain_position = (MODEL_MATRIX * vec4(p,1.)).xyz;
	VERTEX = p;
}
void fragment() {
	if (anka_sheltered(rain_position)) discard;
	ALBEDO = vec3(.85,.9,.98);
	ALPHA = .32*opacity*amount;
}
""")
	drops.mesh = mesh
	drops.material_override = rain_material
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.extra_cull_margin = 4.0
	drops.visible = false
	add_child(drops)

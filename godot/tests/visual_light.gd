extends SceneTree
# Run in a disposable generated project. No Game instance or profile is needed.
var failed := false


func check(condition: bool, message: String):
	if not condition:
		push_error(message)
		failed = true


func _initialize():
	run.call_deferred()


func run():
	var light = preload("res://pacific.gd").new()
	root.add_child(light)
	light.set_muted(true)
	light.setup()
	if not light.ocean.is_inside_tree():
		quit(1)
		return
	var camera := Camera3D.new()
	root.add_child(camera)
	var env: Environment = light.env
	var rig = light.rig
	var trial := OS.get_cmdline_user_args().has("--twilight-study")
	check(rig.profile.twilight == (2 if trial else 1), "Twilight profile selection")
	var high := not OS.get_cmdline_user_args().has("--economy")
	check(env.ssr_enabled == high and env.ssil_enabled == high, "Lighting quality selection")
	check(env.ambient_light_source == Environment.AMBIENT_SOURCE_SKY, "Missing directional sky")
	check(env == rig.environment and light.sun == rig.sun and light.sky == rig.sky_material, "Shared light rig")
	check(env.fog_enabled and env.fog_aerial_perspective == 1.0, "Air takes its colour from the sky")
	check(light.native_water and light.water.shader.code.contains("anka_sky("), "Water keeps its own sky")
	check(not light.ranges.shader or light.native_ranges, "Relief keeps its own haze colour")
	check(light.sky.get_shader_parameter("anka_cloud_map") and light.sky.get_shader_parameter("anka_overcast_map")
			and light.water.get_shader_parameter("anka_cloud_map") == light.sky.get_shader_parameter("anka_cloud_map"),
			"Cloud decks")
	# A pack whose water no longer has the replaced lines keeps working.
	var plain := "shader_type spatial;\nvoid fragment(){}\n"
	check(light._water_code(plain) == plain and not light.native_water, "Unknown water shader was rewritten")
	light.native_water = true
	for eye in [Vector3(924, 1.3, -54), Vector3(-1260, 1.67, 106)]:
		camera.position = eye
		light.update_world(camera, 14, 0)
		var clear := env.fog_density
		var sky := env.ambient_light_sky_contribution
		var energy := env.ambient_light_energy
		var gain: float = rig.gain
		var afternoon: Color = light.sun.light_color
		var power: float = light.sun.light_energy
		check(light.sun.visible and light.daylight == 1.0, "Clear afternoon")
		check(sky > 0 and sky < 1 and env.ambient_light_color.r > env.ambient_light_color.b,
			"Expected both sky and warm ground bounce")
		check(gain > 0.9 and gain < 1.2 and power > 2.0 and power < 3.2, "Afternoon exposure and sun")
		check(light.water.get_shader_parameter("day") == 1.0, "Water in daylight")
		var sea: Vector3 = light.water.get_shader_parameter("coastGain")
		check(sea.x > 0.6 and sea.x < 1.0 and sea.z > 0.6 and sea.z < 1.0, "Water was made for this light")
		light.update_world(camera, 6.43, 0)
		check(light.marine>.8 and env.fog_density>clear,"Expected morning sea mist")
		check(rig.haze == light.marine and rig.model.haze.x > 0.2, "Mist is missing from the sky")
		var morning: float = light.marine
		light.update_world(camera, 8., 0)
		check(light.marine>0 and light.marine<morning,"Morning mist did not lift")
		light.update_world(camera, 17.5, 0)
		check(light.marine==0 and light.sun_access>=0 and light.sun_access<=1,"Sun direction")
		check(light.water.get_shader_parameter("sunAccess")==light.sky.get_shader_parameter("sunAccess"),"Water and sky occlusion")
		check(rig.sun_access == light.sun_access, "Terrain shadow reaches the rig")
		var golden: Color = light.sun.light_color
		check(golden.g / golden.r < afternoon.g / afternoon.r and golden.b / golden.r < afternoon.b / afternoon.r,
			"Low sun is not warmer")
		check(rig.gain > gain and rig.day == 1.0, "Exposure did not open toward sunset")
		var low: Vector3 = light.water.get_shader_parameter("coastGain")
		check(low.y < sea.y and low.x / low.z > sea.x / sea.z, "Water ignores the low sun")
		check(light.water.get_shader_parameter("dusk") == 0.0, "Water adds its own sunset tint")
		var before: int = rig.lut_updates
		light.update_world(camera, 18.3, 0)
		check(rig.lut_updates == before + 1, "Sky table did not follow the sun")
		check(not light.sun.visible and light.daylight > 0.0 and light.daylight < 1.0, "Twilight")
		check(rig.gain > 4.0 and float(light.sky.get_shader_parameter("anka_sky_energy")) > 12.0, "Afterglow is underexposed")
		var twilight: float = light.water.get_shader_parameter("day")
		check(twilight > 0.0 and twilight < 1.0, "Water hands over to moonlight too early or late")
		light.update_world(camera, 21, 0)
		check(not light.sun.visible and light.daylight == 0.0, "Sun after dark")
		check(env.ambient_light_color.b > env.ambient_light_color.r, "Moonlit ground")
		check(env.ambient_light_energy > 0 and env.ambient_light_energy < energy, "Night fill")
		check(rig.day == 0.0 and light.water.get_shader_parameter("day") == 0.0
				and light.water.get_shader_parameter("coastGain") == Vector3.ONE, "Moonlit water")
		check(float(light.sky.get_shader_parameter("anka_star_energy")) > 0.0, "Stars")
		light.update_world(camera, 14, 1)
		check(light.marine == 0 and light.daylight == 1.0 and not light.sun.visible, "Clouds confused with night")
		check(env.fog_density > clear and rig.gain > gain, "Overcast scattering")
		check(light.sky.get_shader_parameter("anka_overcast") == 1.0 and rig.overcast_light.y > 0.1, "Cloud deck")

	var scenery = preload("res://scenery.gd").new()
	root.add_child(scenery)
	scenery.world = {"stations": [
		{"position": [8, 1, -42], "angle": 1.4},
		{"position": [-18, 3, 15], "angle": -0.2}
	]}
	scenery.station_lighting()
	check(scenery.lamps.size() == 4, "Two lamps per station")
	var game := {"speed": 0, "rain": 0, "hour": 21}
	scenery.animate(game, 0)
	for anchor in scenery.get_children():
		var spots := 0
		for lamp in anchor.get_children():
			check(lamp.light_energy > 0 and not lamp.shadow_enabled, "Night fixture")
			if lamp is SpotLight3D:
				spots += 1
				check((-lamp.global_basis.z).is_equal_approx(Vector3.DOWN) and lamp.spot_angle < 90,
					"Canopy light spills upward")
		check(spots == 1, "One downlight per canopy")
	game.hour = 12
	scenery.animate(game, 0)
	for lamp in scenery.lamps:
		check(lamp.light_energy == 0, "Station lit at noon")
	quit(1 if failed else 0)

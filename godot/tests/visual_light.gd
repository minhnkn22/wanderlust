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
	var high := not OS.get_cmdline_user_args().has("--economy")
	check(env.ssr_enabled == high and env.ssil_enabled == high, "Lighting quality selection")
	check(env.ambient_light_source == Environment.AMBIENT_SOURCE_SKY, "Missing directional sky")
	for eye in [Vector3(924, 1.3, -54), Vector3(-1260, 1.67, 106)]:
		camera.position = eye
		light.update_world(camera, 14, 0)
		var clear := env.fog_density
		var sky := env.ambient_light_sky_contribution
		var energy := env.ambient_light_energy
		check(light.sun.visible and light.daylight == 1.0, "Clear afternoon")
		check(sky > 0 and sky < 1 and env.ambient_light_color.r > env.ambient_light_color.b,
			"Expected both sky and warm ground bounce")
		light.update_world(camera, 6.43, 0)
		check(light.marine>.8 and env.fog_density>clear,"Expected morning sea mist")
		var morning: float = light.marine
		light.update_world(camera, 8., 0)
		check(light.marine>0 and light.marine<morning,"Morning mist did not lift")
		light.update_world(camera, 17.5, 0)
		check(light.marine==0 and light.sun_access>=0 and light.sun_access<=1,"Sun direction")
		check(light.water.get_shader_parameter("sunAccess")==light.sky.get_shader_parameter("sunAccess"),"Water and sky occlusion")
		check(env.ambient_light_sky_contribution < sky, "Expected reduced sky contribution at dusk")
		light.update_world(camera, 21, 0)
		check(not light.sun.visible and light.daylight == 0.0, "Sun after dark")
		check(env.ambient_light_color.b > env.ambient_light_color.r, "Moonlit ground")
		check(env.ambient_light_energy > 0 and env.ambient_light_energy < energy, "Night fill")
		light.update_world(camera, 14, 1)
		check(light.marine == 0 and light.daylight == 1.0 and not light.sun.visible, "Clouds confused with night")
		check(env.fog_density > clear and env.ambient_light_energy > energy, "Overcast scattering")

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

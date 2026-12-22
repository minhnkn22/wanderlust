extends SceneTree
# Frame time with the people shading, with standard materials and with softer
# sun shadows, alternated inside one run so drift cancels. Metal gives no GPU
# timestamps here, so this is the uncapped interval between drawn frames. Needs a display and an otherwise idle GPU:
#   godot --path PROJECT --script people_cost.gd -- --capture-trial
const PLACES := ["counter", "pier", "street"]
const ROUNDS := 4
const FRAMES := 24


func _initialize():
	run.call_deferred()


func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	var game = scene.game
	var people = scene.people
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var skins := []
	for actor in people.crew + [people.player]:
		for mesh in actor.root.find_children("*", "MeshInstance3D", true, false):
			if not mesh.skin: continue
			var rich: Material = mesh.get_surface_override_material(0)
			if mesh.name == "Garment":
				skins.append([mesh, null, null])
				continue
			var standard: StandardMaterial3D = mesh.mesh.surface_get_material(0)
			people.plain_textures(standard, actor.info)
			skins.append([mesh, rich, scene.scenery.landscape.grounded(standard)])
	for place in PLACES:
		var who: Node3D = people.crew[9 if place == "counter" else 1].root
		game.preset({"counter": 2, "pier": 4, "street": 3}[place])
		game.hour = 14.0
		if place != "street":
			game.feet = who.global_position + who.global_basis.z.normalized() * 1.6
		var times := {}
		for i in 70:
			_step(scene, place, who)
			await RenderingServer.frame_post_draw
		for turn in ROUNDS:
			for mode in ["people", "standard", "shadow3", "shadow4"]:
				RenderingServer.directional_soft_shadow_filter_set_quality({"shadow3": 3, "shadow4": 4}.get(mode, 2))
				for row in skins:
					if row[1] == null: row[0].visible = mode != "standard"
					else: row[0].set_surface_override_material(0, row[2] if mode == "standard" else row[1])
				var last := Time.get_ticks_usec()
				for i in FRAMES:
					_step(scene, place, who)
					await RenderingServer.frame_post_draw
					var now := Time.get_ticks_usec()
					# The change of materials takes a few frames to settle.
					if i >= 6: times.get_or_add(mode, []).append((now - last) / 1000.0)
					last = now
		var line: String = "COST " + place
		for mode in times:
			times[mode].sort()
			line += "  %s %.2f" % [mode, times[mode][times[mode].size() / 2]]
		print(line, " ms (median of ", ROUNDS * (FRAMES - 6), ")")
	scene.queue_free()
	await process_frame
	await process_frame
	quit()


func _step(scene, place: String, who: Node3D) -> void:
	if place != "street":
		var camera: Camera3D = scene.game.camera
		camera.global_position = who.global_position + who.global_basis.z.normalized() * 1.3 + Vector3.UP * 1.6
		camera.look_at(who.global_position + Vector3.UP * 1.45)
		camera.fov = 40.0
	scene.sync_world(0.0, false)

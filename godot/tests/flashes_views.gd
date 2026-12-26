extends SceneTree
# No plant may flash: 60 moments from each of four places on the pavement by the beach, looking up the hill. The finder is Atum World's.
# Needs a screen:  godot --path <native project> --script flashes_views.gd   (or node godot/check.mjs --metal)
const CaptureLab := preload("res://addons/anka_world/lab/capture.gd")
const Flashes := preload("res://addons/anka_world/lab/flashes.gd")
# The first, the second and the last had them until 26 December 2026.
const PLACES := [15900, 17000, 17300, 17900]


func _initialize():
	run.call_deferred()


func run():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await process_frame
	var target := CaptureLab.attach(root)
	var scene = load("res://main.tscn").instantiate()
	target.add_child(scene)
	scene.set_process(false)
	var g = scene.game
	g.set_process(false)
	g.preset(2)
	# No cars: glass and chrome that pass may shine for a moment.
	g.flow.density = 0
	g.flow.place(g)
	g.hour = 14.0
	g.rain = 0.0
	g.camera.fov = 58
	var wrong := 0
	for s in PLACES:
		g.camera.global_position = g.road.pose(s, -14.3, 1).origin + Vector3.UP * 1.7
		g.camera.look_at(g.road.pose(s + 14.0, 12.0, 1).origin + Vector3.UP * 4.0)
		for pass_ in 2:
			scene.sync_world(0.016, pass_ == 0)
			for i in 60:
				if not scene.scenery.environment_settling(): break
				await CaptureLab.draw(self)
				scene.scenery.environment_sync(g.camera, scene.pacific.rig)
			await CaptureLab.draw(self)
		var flashes := Flashes.new()
		for t in 60:
			scene.sync_world(0.05, false)
			await CaptureLab.draw(self)
			flashes.add(target.get_texture().get_image())
		print("%d: %d flashes in %d moments, the worst %d of 255" % [s, flashes.count, flashes.moments, flashes.worst])
		wrong += flashes.count
	# The names over the shops are drawn once a screen is there, and this is the one test that has the whole game before one.
	if scene.scenery.hill_houses.fronts.materials()[0].get_shader_parameter("anka_front_word_rows") != 24.0:
		wrong += 1
		push_error("no names over the shops")
	print("ANKA FLASHES VIEWS OK" if not wrong else "FLASHES")
	quit(1 if wrong else 0)

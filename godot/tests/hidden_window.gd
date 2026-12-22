extends SceneTree
# A hidden window keeps the game running and draws nothing. Whatever is
# prepared over several drawn frames must wait, or the ground comes back
# black. Needs a graphics device. Runs before anything has been drawn, and
# again after the car has moved while hidden.
var scene


func ground() -> float:
	var image := root.get_texture().get_image()
	var sum := 0.0
	for x in 16:
		sum += image.get_pixel(image.get_width() * (x + 1) / 18, image.get_height() * 9 / 10).get_luminance()
	return sum / 16.0


func hide(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < end:
		await process_frame
		scene.sync_world(1.0 / 60.0, false)
	RenderingServer.render_loop_enabled = true


func show_frames(count: int) -> void:
	for i in count:
		scene.sync_world(1.0 / 60.0, false)
		await RenderingServer.frame_post_draw


func _initialize(): run.call_deferred()


func run():
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.capture = true
	scene.set_process(false)
	var game = scene.game
	# Hold the clock. A moving sun redraws the light and hides the fault.
	game.set_process(false)
	game.set_physics_process(false)
	var failed := false
	for place in [[4, "launch at the pier"], [2, "return at the café"], [4, "return at the pier"]]:
		game.preset(place[0])
		game.hour = 14.0
		game.view = 1
		await hide(2.0)
		var track := []
		for wait in [2, 8, 20, 60]:
			await show_frames(wait)
			track.append(snappedf(ground(), 0.001))
		var hidden: float = track[-1]
		# The same place, prepared again with every frame drawn.
		for level in scene.scenery.landscape.field.levels: level.dirty = true
		await show_frames(90)
		var drawn := ground()
		print("%s: ground %.3f after hiding, %.3f drawn, track %s" % [place[1], hidden, drawn, track])
		if drawn < 0.03 or absf(hidden - drawn) > 0.02:
			push_error("Ground differs after a hidden window: " + place[1])
			failed = true
	if failed:
		quit(1)
		return
	print("HIDDEN WINDOW OK")
	quit()

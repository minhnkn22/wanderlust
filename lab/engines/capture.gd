extends SceneTree
# Use a real Forward+ viewport. These fixed-view captures do not measure FPS.
var game
var out = OS.get_environment("OUT")


func _initialize():
	run.call_deferred()


func capture(name, index, seconds):
	game.render_sample(index, seconds)
	for i in 2:
		await RenderingServer.frame_post_draw
	var path = out.path_join(name + ".jpg")
	var saved = root.get_texture().get_image().save_jpg(path, .92)
	if saved != OK:
		push_error("Cannot save " + path)
		quit(1)
		return
	print(
		name,
		" actors=",
		game.crowd.size(),
		" primitives=",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	)


func run():
	if out.is_empty() or not DirAccess.dir_exists_absolute(out):
		push_error("Set OUT to an existing absolute directory")
		quit(1)
		return
	game = load("res://block.tscn").instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	if (
		not game.loaded
		or RenderingServer.get_current_rendering_method() != "forward_plus"
		or DisplayServer.get_name() == "headless"
	):
		push_error("Use the native project and a Forward+ display")
		quit(1)
		return
	game.set_process(false)
	game.hud.hide()
	game.configure(true)
	await capture("hotel", 0, 4.)
	await capture("walk", 1, 1.45)
	await capture("drive", 2, 5.)
	await capture("crowd", 3, 6.)
	await capture("lobby", 1, 6.)
	for i in game.SWEEP.size():
		game.next_pass()
		for frame in 2:
			await process_frame
		game.begin()
		print("Pass ", i + 1, " ", game.profile(), " framebuffer ", game.size_now())
		if game.stage != 0 or game.sweep != i or game.size_now().y != game.SWEEP[i][0]:
			push_error("Preset or resolution mismatch")
			quit(1)
			return
	game.queue_free()
	await process_frame
	quit()

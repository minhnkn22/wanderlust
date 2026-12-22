extends SceneTree
# The window a player gets, with its HUD, not a capture target. Give it a
# throwaway HOME: the game opens as it would for a player.
#   godot --path PROJECT --script player_window.gd -- OUT.png


func _initialize():
	run.call_deferred()


func run():
	var out := OS.get_cmdline_user_args()[0]
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var game = scene.game
	assert(not game.capture)
	game.autosave = false
	game.preset(2)
	# A locked or covered window is not drawn, so draw it here.
	RenderingServer.render_loop_enabled = false
	for i in 90:
		await process_frame
		RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	assert(image.save_png(out) == OK)
	var density := DisplayServer.screen_get_scale(root.current_screen)
	print("PLAYER WINDOW pixels ", image.get_size(), " density ", density,
		" max density ", DisplayServer.screen_get_max_scale(), " canvas ", root.get_visible_rect().size,
		" 3D ", root.scaling_3d_scale, " mode ", root.scaling_3d_mode)
	quit()

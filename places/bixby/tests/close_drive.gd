extends RefCounted
## The audio mixer keeps its own clock. With --fixed-fps, two frames after
## freeing the game can pass before even one mix has released the WAV voices.
## Keep pumping the main loop briefly after the last assertion. The car and
## its clocks no longer exist, so this interval never counts as driving time.
static func finish(game: Node) -> void:
	var tree := game.get_tree()
	game.free()
	var until := Time.get_ticks_msec() + 220
	while Time.get_ticks_msec() < until:
		OS.delay_msec(6)
		await tree.process_frame

extends SceneTree
# Run with --headless against the generated native project, using a scratch
# user directory. Deliberately simulated frame times exercise report plumbing.
var game
var failed := false


func _initialize():
	run.call_deferred()


func check(value, label):
	if not value:
		failed = true
		push_error(label)


func run():
	game = load("res://block.tscn").instantiate()
	root.add_child(game)
	for i in 4:
		await process_frame
	game.set_process(false)
	check(game.loaded, "block and animation")
	var d = game.motion
	for i in 5:
		d.start(i)
		for v in d.frame():
			check(is_finite(v), "camera")
	d.start(1)
	for i in 500:
		d.update(1. / 90., 1., 0., false, false)
	check(d.feet.x > 1., "walk into lobby")
	d.start(2)
	for i in 180:
		d.update(1. / 90., 1., 0., false, false)
	check(d.vehicle.y < 24 and d.speed > 5., "drive")
	d.board()
	check(d.driving, "moving car")
	for i in 120:
		d.update(1. / 90., 0., 0., false, true)
	d.board()
	check(not d.driving, "exit")
	d.board()
	check(d.driving, "board")
	var key = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_Q
	game._input(key)
	check(game.quality and game.env.ssao_enabled, "quality switch")
	game.extras = 48
	game.render_sample(3, 5.)
	check(game.crowd.size() == 48, "48 walkers")
	check(game.crowd[1][1].current_animation == "Walk", "walk clip")
	game.begin()
	print("Test setup ", game.status, " target ", game.size_now())
	check(game.stage == 0, "start field test")
	if game.stage == 0:
		game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		check(game.stage == -1, "interrupt")
		game.begin()
		for i in range(600):
			game.measure(100000 + i * 100000)
			if game.stage < 0:
				break
		check(game.last_path != "" and game.report.stages.size() == 4, "complete replay")
		for row in game.report.stages:
			check(row.frames == 120 and row.p95 == 100. and row.over50 == 120, "sample accounting")
	key.keycode = KEY_M
	game._input(key)
	for i in 3600:
		if game.waiting:
			await process_frame
			game.begin()
		if game.stage < 0:
			break
		game.measure(100000 + i * 100000)
	check(game.passes.size() == 6 and game.stage < 0, "entire M2 sweep")
	for i in game.passes.size():
		var pass_data = game.passes[i]
		check(
			(
				pass_data.height == game.SWEEP[i][0]
				and pass_data.extras == game.SWEEP[i][1]
				and pass_data.stages.size() == 4
			),
			"preset"
		)
	game.queue_free()
	await process_frame
	if not failed:
		print("Native logic and synthetic replay checks passed")
	quit(1 if failed else 0)

extends SceneTree
const Game = preload("../malibu/game.gd")


func _initialize():
	call_deferred("test")


func test():
	var g := Game.new()
	root.add_child(g)
	g.autosave = false
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var frames: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/handling.json"))
	var worst := 0.0
	var last := -1.0
	for frame in frames:
		if last != frame.rain:
			g.preset(3)
			g.car.transform = Transform3D.IDENTITY
			g.heading = 0
			last = frame.rain
			g.rain = last
		g.car.transform = g.Motor.manual(g, 1.0 / 60, frame.pedal, frame.turn, frame.hand)
		worst = maxf(worst, absf(g.speed - frame.speed))
		worst = maxf(worst, absf(g.wheel_angle - frame.wheel))
		worst = maxf(worst, absf(angle_difference(g.heading, frame.heading)))
		worst = maxf(worst, absf(angle_difference(g.car.rotation.y, frame.angle)))
	print(frames.size(), " production handling comparisons · max absolute error ", worst)
	quit(0 if frames.size() == 954 and worst < 0.0001 else 1)

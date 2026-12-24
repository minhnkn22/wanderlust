extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false); scene.game.set_process(false); scene.sync_world(0.016, true)
	var b = scene.boulders
	for zone in [Rect2(-1270, -80, 260, 220), Rect2(1150, -80, 230, 220)]:
		b._dig(scene.scenery, zone)
		var x = zone.position.x + 10
		while x < zone.end.x:
			var line := []
			for k in range(-60, 100, 4): line.append(snappedf(b.ground(x, k), 0.01))
			var at := Vector3(x, 0, 0)
			var s: float = scene.game.road.project(at)
			print("P %d road z %.1f | %s" % [x, scene.game.road.frame(s).origin.z, ",".join(line)])
			x += 40
	quit()

extends SceneTree
## A two-level step beside the story. Exercises the pinned skin, textures
## and floor callback without opening a venue or touching a player's save.
const Player := preload("res://addons/anka_world/people/player.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var figure := Player.new()
	root.add_child(figure)
	var curb := func(p: Vector3): return 1.0 if p.x < 3.0 else 1.12
	var here := Transform3D(Basis.IDENTITY, Vector3(3, 1, 7))
	for who in ["pf", "pm"]:
		if not figure.open("res://assets/people/players/" + who):
			quit(1)
			return
		for i in 30:
			figure.step(1.0/60, {"how":"foot", "at":here, "floor":curb})
		for side in ["L", "R"]:
			var bone := figure.rig.find_bone("Bip01_" + side + "_Toe0")
			var toe := figure.rig.to_global(figure.rig.get_bone_global_pose(bone).origin)
			if absf(toe.y - curb.call(toe)) > 0.01 or (side == "L") != (toe.x < 3.0):
				printerr(who, " ", side, " off curb ", toe)
				quit(1)
				return
	print("TRAVELLER OK")
	quit()

extends SceneTree
## The Golden Gate Hotel as the story's shell hands it to the walking ground: from the pavement through the door to the desk, down the
## hall, up the stair, into the guest room and to the bed, without a wall in the way and without a step higher than a stair's;
## walls, the desk and the storeys hold. Twice: where the house stands in its town, and set down askew somewhere else.
##
##   godot --headless --path game --script res://../tests/sf_hotel.gd
##
## With an engine that keeps storeys apart (Ground.STOREYS) the whole way is walked. With an older one the way ends at the stair's foot,
## and the upper storey must not have been handed over at all.
const Shell := preload("res://story/shell.gd")
const Ground := preload("res://addons/anka_world/walking/ground.gd")
const SCENE := "res://story/places/sf_golden_gate.tscn"
const RADIUS := 0.25
const STEP := 0.35

var failed := 0


func _init() -> void:
	var place: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/sf_golden_gate/place.json"))
	var at: Array = place.mount.at
	for where in [[Vector3(at[0], at[1], at[2]), place.mount.yaw], [Vector3(512.0, 12.5, -300.0), 2.1]]:
		walk(place, where[0], where[1])
	print("SF HOTEL OK" if failed == 0 else "SF HOTEL FAILED: %d" % failed)
	quit(1 if failed else 0)


func check(ok: bool, what: String) -> void:
	if ok: return
	failed += 1
	printerr("  " + what)


func walk(place: Dictionary, at: Vector3, yaw: float) -> void:
	var shell := Shell.new()
	var parent := Node3D.new()
	check(shell.mount(parent, "sf/golden-gate", SCENE, at, yaw), "the scene does not mount")
	var ground := Ground.new()
	shell.attach_to(ground)
	var script: Script = Ground
	var storeys: bool = script.get_script_constant_map().has("STOREYS")
	var frame := Transform3D(Basis(Vector3.UP, yaw), at)
	var a: Dictionary = place.anchors
	var p := func(v: Array, y = null) -> Vector3: return frame * Vector3(v[0], v[1] if y == null else y, v[2])
	for name in ["spawn", "bay", "door", "desk", "checkin", "staff", "lift", "stairs", "stairs_top", "room_door", "room", "bed", "bedside", "window"]:
		check(shell.anchors.has(name) and shell.anchors[name].distance_to(p.call(a[name])) < 0.01, "anchor %s is not where place.json has it" % name)
	check(shell.root != null and shell.root.has_method("level"), "the scene's script did not load")
	var up: float = place.upper
	var way := [p.call([a.door[0], 0.0, -0.2]), p.call([a.door[0], 0.0, 1.2]), p.call(a.lobby), p.call(a.checkin), p.call([4.3, 0.0, a.checkin[2]]), p.call([4.4, 0.0, 7.4]), p.call([4.4, 0.0, a.stairs[2]]), p.call(a.stairs)]
	if storeys: way.append_array([p.call(a.stairs_top), p.call([a.room_door[0], up, 7.4]), p.call(a.room), p.call(a.bedside), p.call([a.bedside[0], up, 1.7]), p.call([4.9, up, 1.7])])
	var here: Vector3 = way[0]
	here.y = ground.floor_height_at(here)
	check(not is_nan(here.y), "no floor on the threshold")
	var gone := 0.0
	for goal: Vector3 in way.slice(1):
		while Vector2(goal.x - here.x, goal.z - here.z).length() > 0.02:
			var flat := Vector3(goal.x - here.x, 0.0, goal.z - here.z)
			var next := here + flat.limit_length(0.1)
			var y := ground.floor_height_at(next)
			if is_nan(y) or absf(y - here.y) > STEP:
				check(false, "no floor, or a step of %s, at %s on the way to %s" % [y - here.y, frame.affine_inverse() * next, frame.affine_inverse() * goal])
				return
			next.y = y
			if not ground.opens(here, next, RADIUS, STEP):
				check(false, "something stands in the way at %s on the way to %s" % [frame.affine_inverse() * next, frame.affine_inverse() * goal])
				return
			gone += 0.1
			here = next
		check(absf(here.y - goal.y) < 0.06, "the way to %s ends %s m off its height" % [frame.affine_inverse() * goal, here.y - goal.y])
	# What holds: the west wall, the desk between guest and staff, the front wall beside the door.
	for pair in [[[1.0, 0.0, 3.0], [-1.0, 0.0, 3.0]], [a.checkin, a.staff], [[2.0, 0.0, 1.0], [2.0, 0.0, -1.0]], [[6.2, 0.0, 4.0], [8.0, 0.0, 4.0]]]:
		check(not ground.opens(p.call(pair[0], 0.0), p.call(pair[1], 0.0), RADIUS, STEP), "one walks from %s to %s" % pair)
	if storeys:
		# The guest room lies over the lobby: the same spot is one floor for feet below and another for feet above.
		check(is_equal_approx(ground.floor_height_at(p.call(a.room, 0.0)), at.y) and absf(ground.floor_height_at(p.call(a.room, up)) - at.y - up) < 0.001, "the storeys are not kept apart over the lobby")
		for pair in [[[6.2, up, 4.0], [8.0, up, 4.0]], [[4.1, up, 5.0], [2.6, up, 5.0]], [[5.9, up, 4.9], [5.9, up, 6.5]]]:
			check(not ground.opens(p.call(pair[0], up), p.call(pair[1], up), RADIUS, STEP), "upstairs one walks from %s to %s" % pair)
		# Nobody steps off the stair through its walls, half way up.
		var half: Vector3 = p.call([a.stairs[0], 0.0, (a.stairs[2] + a.stairs_top[2]) * 0.5])
		half.y = at.y + up * 0.5
		var on := ground.floor_height_at(half)
		check(not is_nan(on), "no tread half way up the stair")
		half.y = on
		for side in [-1.5, 1.5]: check(not ground.opens(half, half + frame.basis * Vector3(side, 0, 0), RADIUS, STEP), "one leaves the stair sideways, half way up")
	else:
		check(is_nan(ground.floor_height_at(p.call(a.room, up))) or is_equal_approx(ground.floor_height_at(p.call(a.room, up)), at.y), "an engine without storeys got the upper floor")
	print("  %s at %s: %d m walked, %d floors, %d blocks" % ["all storeys" if storeys else "the ground storey", at, int(gone), ground.floors.size(), ground.blocks.size()])
	shell.detach_from(ground)
	check(ground.floors.is_empty() and ground.blocks.is_empty(), "the place leaves floors or blocks behind")
	var made := shell.root
	shell.unmount()
	if is_instance_valid(made): made.free()
	parent.free()

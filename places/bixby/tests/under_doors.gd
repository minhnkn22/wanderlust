extends SceneTree
## The camera behind somebody who walks through the doors of the café and of the house on Dewey Street, looking level, down and steeply down: it is
## never in a wall, in the wall over a door or in a ceiling. Without what the places tell of that it would be, so the test sees it.
##   GODOT --headless --path GAME --script tests/under_doors.gd
const Shell := preload("res://story/shell.gd")
const Ground := preload("res://addons/anka_world/walking/ground.gd")
const Walker := preload("res://addons/anka_world/walking/walker.gd")
const Shoulder := preload("res://addons/anka_world/camera/shoulder.gd")
const DT := 1.0 / 60.0
const PACE := 1.5
const LOOKS := [0.0, -0.3, -0.7]

var checks := 0
var failed := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good: return
	failed += 1
	print("FAIL ", what)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var home: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/venues/sm_dewey.json"))
	var out: Array = home.way_out.slice(0, 6).map(func(p): return Vector3(p[0], 0, p[1]))
	var cafe: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/venues/sm_bubueys.json"))
	through("sm_dewey", home, out, true)
	# From the yard through the door, along the counter and into the room beside it.
	through("sm_bubueys", cafe, ["yard", "door", "order", "pickup"], false)
	print("UNDER DOORS OK, %d checks" % checks if failed == 0 else "UNDER DOORS FAILED: %d" % failed)
	quit(mini(failed, 1))


func through(title: String, venue: Dictionary, way: Array, floors: bool) -> void:
	var world := Node3D.new()
	root.add_child(world)
	var shell := Shell.new()
	var at := Vector3(venue.at[0], venue.at[1], venue.at[2])
	check(shell.mount(world, venue.id, venue.shell, at, float(venue.get("yaw", 0.0))), title + " does not mount")
	var ground := Ground.new()
	shell.attach_to(ground)
	shell.set_doors_open(ground, true)
	# The story leaves out the one floor over the café's whole block.
	if not floors: ground.floors = []
	check(ground.overheads.size() >= 3, "%s tells of %d things over a head" % [title, ground.overheads.size()])
	var points := way.map(func(p): return shell.anchors[p] * Vector3(1, 0, 1) + Vector3.UP * at.y if p is String else shell.frame * p)
	var all := ground.overheads
	for told in [false, true]:
		ground.overheads = all if told else {}
		var inside := 0
		var where := ""
		for look: float in LOOKS:
			for turn in [points, _reversed(points)]:
				var seen := _walk(ground, turn, look, all)
				inside += seen.count
				if seen.count: where = seen.where
		if told: check(inside == 0, "%s: the camera is in something for %d frames, %s" % [title, inside, where])
		else: check(inside > 0, "%s: nothing is in the way of the camera, so this proves nothing" % title)
	ground.overheads = all
	shell.detach_from(ground)
	check(ground.overheads.is_empty() and ground.blocks.is_empty(), title + " takes away what it told")
	shell.unmount()
	world.free()


func _walk(ground, points: Array, look: float, overheads: Dictionary) -> Dictionary:
	var walker := Walker.new()
	walker.setup(ground)
	walker.body = points[0]
	var shoulder := Shoulder.new()
	var out := {"count": 0, "where": ""}
	var yaw := INF
	for i in range(1, points.size()):
		var from: Vector3 = points[i - 1]
		var to: Vector3 = points[i]
		var heading := atan2(from.x - to.x, from.z - to.z)
		if yaw == INF: yaw = heading
		for k in ceili(from.distance_to(to) / (PACE * DT)) + 1:
			walker.body = from.move_toward(to, k * PACE * DT)
			yaw = rotate_toward(yaw, heading, 2.5 * DT)
			var eye := shoulder.eye(walker, yaw, look, DT).origin
			for id in overheads:
				if _in(overheads[id], eye):
					out.count += 1
					out.where = "%s with the look at %.1f" % [id, look]
	return out


func _in(b: Dictionary, p: Vector3) -> bool:
	var q: Vector3 = (p - b.at).rotated(Vector3.UP, -b.get("rotation", 0.0))
	return absf(q.x) < b.size.x * 0.5 and absf(q.y) < b.size.y * 0.5 and absf(q.z) < b.size.z * 0.5


func _reversed(a: Array) -> Array:
	var b := a.duplicate()
	b.reverse()
	return b

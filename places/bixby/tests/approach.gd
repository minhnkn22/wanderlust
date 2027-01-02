extends SceneTree
## Each measurement must start inside its own stretch, driving towards the neighbour.
const Network := preload("res://addons/anka_world/streets/network.gd")
const Parking := preload("res://addons/anka_world/streets/parking.gd")


func _init() -> void:
	var total := 0
	var bad := 0
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/road.json"))
	for i in rows.size():
		var row: Dictionary = rows[i]
		var folder := "res://data/stretches/%s/town" % row.id
		if not FileAccess.file_exists(folder + "/network.json"): continue
		var net := Network.new()
		if not net.open(folder):
			bad += 1
			continue
		var bounds: Array = row.own
		var own := Rect2(bounds[0], bounds[1], bounds[2] - bounds[0], bounds[3] - bounds[1])
		for north in [true, false]:
			if (north and i == 0) or (not north and i == rows.size() - 1): continue
			var p: Array = row.on[0 if north else -1]
			var goal := Vector3(p[0], 0, p[1])
			var closest := net.nearest(goal, Vector3.ZERO, 400.0)
			goal.y = net.point(closest.lane, closest.s).y
			for length in [700.0, 1200.0]:
				total += 1
				var run := Parking.approach_before(net, own, goal, length)
				if run.is_empty() or not own.has_point(Vector2(run.at.x, run.at.z)):
					push_error("Bad approach at %s %s, %.0f m" % [row.id, "north" if north else "south", length])
					bad += 1
					continue
				var from: Vector3 = run.at
				var travel := 0.0
				for lane in run.route:
					if net.lanes[lane].kind == "service":
						push_error("Approach through a driveway at %s" % row.id)
						bad += 1
					var start := float(run.s) if lane == run.route[0] else 0.0
					while start < net.length(lane):
						var pt := net.point(lane, start)
						travel += from.distance_to(pt)
						from = pt
						if not own.has_point(Vector2(pt.x, pt.z)): break
						start += 4.0
					if not own.has_point(Vector2(from.x, from.z)): break
				if absf(travel - length) > 10.0:
					push_error("%s %s travelled %.1f m to boundary, expected %.0f" % [row.id, "north" if north else "south", travel, length])
					bad += 1
	if total > 0 and not bad: print("APPROACH OK, %d runs" % total)
	quit(0 if total > 0 and not bad else 1)

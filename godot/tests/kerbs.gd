extends SceneTree
# The kerbs of the highway: lowered wherever cars go in and people cross, red where nobody parks, with the road up to their gutter, and walked and driven over without a jump.
const Road := preload("res://road.gd")
var road
var failed := 0


func check(ok: bool, what: String) -> void:
	if ok: return
	failed += 1
	if failed < 12: push_error(what)


func at(s: float, u: float) -> Vector3: return road.frame(s) * Vector3(u, 0, 0)


func high(s: float, u: float) -> float:
	var p := at(s, u)
	return road.kerbs.height(p.x, p.z)


func _initialize():
	road = Road.new(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/kerb.json"))
	check(road.kerbs != null, "there are none")
	if failed: quit(1); return
	var beside := func(rows: Array, s: float) -> float: return rows.reduce(func(near, row): return minf(near, maxf(row[0] - s, s - row[1])), INF)
	var kerb: float = road.kerb
	var tested := 0
	for name in plan.sides:
		var hand := -1.0 if name == "left" else 1.0
		var row: Dictionary = plan.sides[name]
		check(row.at == kerb, "the %s kerb is %.2f out, and the road ends at %.2f" % [name, row.at, kerb])
		for run in row.runs:
			for i in range(int(run[0]) + 8, mini(int(run[1]), int(road.data.end)) - 8):
				var s := i + 0.5
				var top := high(s, hand * (kerb + 0.1))
				var aside: float = beside.call(row.drops, s)
				tested += 1
				# The line is measured along its chords, and that is a few centimetres off after three kilometres.
				if aside < -0.4: check(top < 0.02 and top > -0.03, "the kerb is %.3f high in a drop at %.1f %s" % [top, s, name])
				elif aside > 1.3: check(absf(top - 0.1216) < 0.003, "the kerb is %.3f high at %.1f %s" % [top, s, name])
				check(absf(high(s, hand * (kerb + 2.5)) - 0.09) < 0.006, "the pavement's back is at %.3f, %.1f %s" % [high(s, hand * (kerb + 2.5)), s, name])
				# The road goes up to the gutter and not on.
				check(absf(road.footing_y(s, hand * (kerb - 0.75))) < 0.05, "no road before the gutter at %.1f %s" % [s, name])
				check(high(s, hand * (kerb - 0.1)) < -0.015 and not road.footing_y(s, hand * (kerb - 0.3)) > -0.02, "the road lies over the gutter at %.1f %s" % [s, name])
				# Feet and wheels, from the road to the back.
				var before := 0.0
				var tyre := 0.0
				if i % 5: continue
				for step in 41:
					var p := at(s, hand * (kerb - 1.6 + step * 0.1))
					var foot: float = road.floor_y(p, s) - road.SOLE
					check(absf(foot - before) < 0.155 and foot > -0.04 and foot < 0.13, "one steps from %.3f to %.3f at %.1f %s" % [before, foot, s, name])
					before = foot
					var up: float = road.car_y(p)
					check(absf(up - tyre) < 0.02 and up >= 0.0, "a car jumps from %.3f to %.3f at %.1f %s" % [tyre, up, s, name])
					tyre = up
		# Nobody stands before red, nor before a yard.
		var red: Array = row.paint.filter(func(run): return run.colour == "red").map(func(run): return [run.from, run.to])
		check(red.size() > 10, "%d red runs %s" % [red.size(), name])
		for car in road.kerbside.cars:
			var s: float = road.project(car.body.origin)
			if (car.body.origin * road.frame(s)).x * hand < 0.0: continue
			for run in red: check(minf(run[1], s + car.half.y) - maxf(run[0], s - car.half.y) < 1.5, "somebody parks at the red kerb at %.0f %s" % [s, name])
	check(tested > 4500, "%d metres of kerb" % tested)
	# Every yard is driven into over a lowered kerb.
	var ways := 0
	for i in 27400:
		var s := 15240.0 + i * 0.1
		var p := at(s, 14.0)
		if not road.yards.drives(p.x, p.z): continue
		ways += 1
		# But for its corners, over whose wings the car's side goes.
		check(high(s, kerb + 0.06) < 0.06, "a way in over a kerb of %.2f at %.1f" % [high(s, kerb + 0.06), s])
	check(ways > 1500, "%d decimetres of ways in" % ways)
	# And every crossing begins and ends at one, with bumps.
	for ends in JSON.parse_string(FileAccess.get_file_as_string("res://data/highway.json")).crossings:
		for hand in [-1.0, 1.0]:
			var s: float = lerpf(ends[0][0], ends[1][0], inverse_lerp(ends[0][1], ends[1][1], hand * kerb))
			if is_nan(high(s, hand * (kerb + 0.1))): continue
			check(high(s, hand * (kerb + 0.1)) < 0.03, "a step of %.2f m at the crossing at %.0f" % [high(s, hand * (kerb + 0.1)), s])
	print("KERBS OK, %d metres" % tested if not failed else "KERBS FAILED: %d" % failed)
	quit(1 if failed else 0)

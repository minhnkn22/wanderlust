extends SceneTree
# Motion feel at the frame rates players actually get. Every case goes
# through Game.advance or Game._process, the same entry a drawn frame uses,
# so a regression in the substep, momentum, jump, kerb or chassis code
# shows here as a number rather than as "it feels wrong".
const Game = preload("../malibu/game.gd")
const Stride = preload("res://addons/anka_world/walking/stride.gd")
const RATES := [30.0, 45.0, 60.0, 90.0, 144.0]
# The frozen version 1 save. New transient state must not join it.
const SAVED := [
	"feet", "facing", "driving", "walking", "seated", "sips", "hour", "rain", "gait", "speed",
	"heading", "quarters", "snacks", "bag", "running", "steer", "wheel_angle", "slide", "station",
	"foot_s", "assist", "direction", "turn_side", "rejoining", "thrust", "yaw_rate", "cruise_mph",
	"destination", "mileage", "food", "water", "comfort", "energy", "caffeine", "battery", "cash",
	"receipt", "order", "serve_time", "pickup_time", "sip_time", "charging", "charge_from",
	"charge_left", "charge_duration", "yaw", "pitch", "view", "stand_at", "lift", "vertical",
	"version", "car", "actors", "driver", "aperture", "window_rest", "wipers", "character", "home", "kerb",
	"density", "serving", "lights",
]
var data: Dictionary
var g: Game
var failed := false
var base := "user://test-locomotion-" + str(OS.get_process_id())


func _initialize():
	call_deferred("test")


func check(ok: bool, label: String):
	if not ok and not failed:
		push_error(label)
		failed = true
		quit(1)


func fresh():
	if g:
		g.free()
	g = Game.new()
	g.autosave = false
	g.save_base = base
	root.add_child(g)
	g.setup(data)


# Frame intervals for `seconds` of play. Rate 0 is an uneven 38 to 75 fps.
func frames(rate: float, seconds: float) -> Array:
	var list := []
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var left := seconds
	while left > 0.000001:
		var dt := 1.0 / rate if rate > 0 else random.randf_range(1.0 / 75, 1.0 / 38)
		dt = minf(dt, left)
		list.append(dt)
		left -= dt
	return list


func stand(s: float, x: float, toward := 0.0):
	g.preset(2)
	for actor in g.traffic:
		actor.visible = false
	var at := g.road.pose(s, x)
	g.feet = at.origin
	g.foot_s = s
	g.feet.y = g.road.floor_y(g.feet, s)
	g.yaw = at.basis.get_euler().y + toward
	g.facing = g.yaw
	g.foot.reset()
	g.lift = 0
	g.vertical = 0


func on_foot():
	var report := []
	for fast in [false, true]:
		var pace := 4.38 if fast else 1.48
		var reference := 0.0
		for rate in RATES + [0.0]:
			stand(16400, 5.6)
			var start := g.feet
			var flips := 0
			var was := false
			var elapsed := 0.0
			var settled := 0.0
			for dt in frames(rate, 4.0):
				var before := g.feet
				g.advance(dt, 1.0, 0.0, fast)
				elapsed += dt
				if g.foot.jogging != was:
					flips += 1
					was = g.foot.jogging
				if elapsed > 1.0:
					var v: float = (g.feet - before).length() / dt
					settled = maxf(settled, absf(v - pace))
			var travelled := Vector2(g.feet.x - start.x, g.feet.z - start.z).length()
			if rate == 60.0 or reference == 0.0:
				reference = travelled if reference == 0.0 else reference
			check(settled < 0.02 * pace, "pace ripple %.4f at %s fps" % [settled, rate])
			check(flips == (1 if fast else 0), "gait changed %d times at %s fps" % [flips, rate])
			check(g.running == fast, "running flag at %s fps" % rate)
			check(absf(travelled - reference) < 0.012 * reference,
				"distance %.3f against %.3f at %s fps" % [travelled, reference, rate])
		report.append(snappedf(reference, 0.001))
	# One long frame cannot throw the walker further than the frame clamp.
	stand(16400, 5.6)
	for dt in frames(60, 1.5):
		g.advance(dt, 1.0, 0.0, true)
	var before_stall := g.feet
	g.advance(0.75, 1.0, 0.0, true)
	check((g.feet - before_stall).length() < 4.38 * Game.MAX_FRAME * 1.02, "stall travel")
	print("On foot 4 s at 30-144 fps and uneven frames: walk ", report[0], " m, run ", report[1], " m")


func turning():
	stand(16400, 5.6)
	for dt in frames(60, 1.0):
		g.advance(dt, 1.0)
	g.yaw += PI
	var sharpest := 0.0
	for dt in frames(60, 1.5):
		var before := g.facing
		g.advance(dt, 1.0)
		sharpest = maxf(sharpest, absf(angle_difference(before, g.facing)))
	check(sharpest < 0.13, "turned %.3f rad in one frame" % sharpest)
	check(absf(angle_difference(g.facing, g.yaw)) < 0.05, "did not finish the turn")
	# Releasing the key stops in a short, bounded slide instead of at once.
	var at := g.feet
	g.advance(1.0 / 60)
	var first := (g.feet - at).length()
	for dt in frames(60, 1.0):
		g.advance(dt)
	var slid := (g.feet - at).length()
	check(first > 0.005 and slid < 0.12 and g.foot.velocity == Vector3.ZERO, "stop slide %.3f" % slid)
	print("Reversal peaks at ", snappedf(sharpest, 0.001), " rad a frame, stop slides ", snappedf(slid, 0.001), " m")


func jump(rate: float, fast: bool, taps := []) -> Dictionary:
	stand(16400, 5.6)
	for dt in frames(60, 1.2):
		g.advance(dt, 1.0 if fast else 0.0, 0.0, fast)
	check(g.foot.press(), "jump refused")
	var apex := 0.0
	var air := 0.0
	var age := 0.0
	var launches := 0
	var flying := false
	var crouch := 0.0
	for dt in frames(rate, 2.4):
		for tap in taps:
			if age < tap and age + dt >= tap:
				g.foot.press()
		g.advance(dt, 1.0 if fast else 0.0, 0.0, fast)
		age += dt
		apex = maxf(apex, g.lift)
		crouch = maxf(crouch, g.foot.load)
		if g.foot.air:
			air += dt
		if g.foot.air and not flying:
			launches += 1
		flying = g.foot.air
	check(g.foot.state == Stride.READY and g.lift == 0 and g.vertical == 0, "did not land")
	check(absf(g.feet.y - g.road.floor_y(g.feet, g.foot_s)) < 0.001, "landed off the ground")
	return {"apex": apex, "air": air, "launches": launches, "crouch": crouch}


func jumping():
	var report := []
	for fast in [false, true]:
		var reference := jump(60, fast)
		check(reference.launches == 1, "one press, one jump")
		check(reference.crouch > 0.3, "no crouch before or after the jump")
		var low := 0.45 if fast else 0.36
		check(reference.apex > low and reference.apex < low + 0.14, "apex %.3f" % reference.apex)
		check(reference.air > 0.5 and reference.air < 0.72, "air time %.3f" % reference.air)
		for rate in [30.0, 144.0, 0.0]:
			var other := jump(rate, fast)
			check(absf(other.apex - reference.apex) < 0.025, "apex %.3f at %s fps" % [other.apex, rate])
			check(absf(other.air - reference.air) < 0.045, "air %.3f at %s fps" % [other.air, rate])
		report.append(snappedf(reference.apex, 0.001))
	# A press in the air is ignored. A press while landing queues exactly one.
	check(jump(60, false, [0.3, 0.45]).launches == 1, "double jump in the air")
	# (leap.js keeps a press for 0.16 s, so it must come late in the landing.)
	check(jump(60, false, [0.9]).launches == 2, "buffered second jump")
	# A trip saved in mid-air resumes its fall and lands.
	stand(16400, 5.6)
	g.foot.press()
	for dt in frames(60, 0.42):
		g.advance(dt)
	check(g.lift > 0.2, "not airborne for the save")
	var saved := g.snapshot()
	check(saved.keys().size() == SAVED.size(), "save gained or lost a field")
	for field in SAVED:
		check(saved.has(field), "save lacks " + field)
	check(g.save_trip("air"), "save in the air")
	fresh()
	check(g.load_trip("air"), "load in the air")
	check(is_equal_approx(g.lift, saved.lift) and g.foot.state == Stride.READY, "air restore")
	for dt in frames(60, 1.2):
		g.advance(dt)
	check(g.lift == 0 and g.foot.state == Stride.READY, "resumed jump did not land")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(base + ".air"))
	print("Jump apex ", report[0], " m standing and ", report[1], " m running at 30-144 fps, no double jump, mid-air save lands")


# The pavement that is drawn: streets/kerb.gd's.
func pavement(s: float, out: float) -> float:
	var p: Vector3 = g.road.frame(s) * Vector3(out, 0, 0)
	return g.road.kerbs.height(p.x, p.z)


func terrain():
	check(not g.road.footing.is_empty(), "the build lacks data/footing.json")
	# Road, kerb face and sidewalk at the reported station, walked inland.
	var top: float = pavement(16926, g.road.kerb + 1.2)
	check(top > 0.08 and top < 0.13, "sidewalk slab height %.3f" % top)
	for rate in [30.0, 60.0, 144.0]:
		stand(16926, g.road.kerb - 2.3, -PI / 2)
		check(is_equal_approx(g.feet.y, 0.019), "lane height")
		var jolt := 0.0
		var sunk := 0.0
		for dt in frames(rate, 3.4):
			var before := g.feet.y
			g.advance(dt, 1.0)
			jolt = maxf(jolt, absf(g.feet.y - before) / dt)
			sunk = maxf(sunk, g.road.floor_y(g.feet, g.foot_s) - g.feet.y)
		var x: float = (g.feet * g.road.frame(g.foot_s)).x
		check(x > g.road.kerb + 0.7 and x < g.road.kerb + 2.7, "did not reach the sidewalk: %.2f" % x)
		check(is_equal_approx(g.feet.y, pavement(g.foot_s, x) + g.road.SOLE), "not on the slab")
		# The kerb is 12 cm. An instant snap at 60 fps would be 7 m/s; the
		# eased step starts at 16 times its height a second.
		check(jolt < 2.2, "kerb jolt %.2f m/s at %s fps" % [jolt, rate])
		check(sunk < 0.125, "sank %.3f below the kerb" % sunk)
	# The same sidewalk where a beach band lies under it.
	var out := -g.road.kerb - 1.7
	var beach := g.road.pose(15750, out).origin
	var sand: float = g.road.beach_y(15750, out)
	var slab: float = pavement(15750, out)
	check(is_finite(sand) and slab > sand + 0.1, "expected a slab over the beach band")
	check(is_equal_approx(g.road.floor_y(beach, 15750), slab + g.road.SOLE), "sunk into the ocean sidewalk")
	# Sand is a slope, followed exactly with no step easing.
	for s in [15360.0, 17830.0]:
		stand(s, -36.0)
		var worst := 0.0
		for dt in frames(0, 3.0):
			g.advance(dt, 1.0, 0.0, true)
			worst = maxf(worst, absf(g.feet.y - g.road.floor_y(g.feet, g.foot_s)))
		check(worst < 0.004, "left the sand by %.3f at %s" % [worst, s])
	# A moved, data-only footing grid: same code, different numbers.
	var kept: Dictionary = g.road.footing
	var stones = g.road.kerbs
	g.road.kerbs = null
	var samples := PackedByteArray()
	samples.resize(3 * 4 * 2)
	for i in 12:
		samples.encode_s16(i * 2, [0, 0, 150, -32768][i % 4])
	var near: float = g.road.kerb - 1.3
	g.road.footing = {"start": 16000.0, "step": 2.0, "rows": 3, "lateral": near, "pitch": 1.0, "width": 4, "samples": samples}
	check(is_nan(g.road.footing_y(15990, near + 1)) and is_nan(g.road.footing_y(16002, near + 3)), "outside the fixture")
	check(is_equal_approx(g.road.footing_y(16003.2, near + 2.3), 0.15), "fixture lookup")
	var on_fixture := g.road.pose(16004, near + 2).origin
	check(is_equal_approx(g.road.floor_y(on_fixture, 16004), 0.169), "fixture floor")
	check(is_equal_approx(g.road.floor_y(g.road.pose(16004, near + 3).origin, 16004), 0.071), "unbaked cell keeps the rule")
	check(is_equal_approx(g.road.floor_y(g.road.pose(16004, near).origin, 16004), 0.019), "paint keeps the rule")
	g.road.footing = {}
	check(is_equal_approx(g.road.floor_y(on_fixture, 16004), 0.071), "a build without footing keeps the rule")
	g.road.footing = kept
	g.road.kerbs = stones
	print("Kerb, slab, ocean sidewalk and sand hold the feet; a moved footing fixture needs no code")


func real_keys():
	stand(16400, 5.6)
	var start := g.feet
	key(KEY_W, true)
	for dt in frames(0, 2.0):
		g._process(dt)
	var walked := (g.feet - start).length()
	check(absf(walked - 1.48 * 2.0) < 0.25 and not g.running, "W walked %.2f m" % walked)
	key(KEY_SHIFT, true)
	for dt in frames(0, 2.0):
		g._process(dt)
	check(g.running and g.foot.velocity.length() > 4.2, "Shift did not run")
	var reserves:=[g.water,g.food,g.energy]
	g.water=0
	for dt in frames(0, 1.0): g._process(dt)
	check(g.running and absf(g.foot.velocity.length()-3.35)<.03, "empty water disabled run")
	g.food=0
	g.energy=0
	for dt in frames(0, 1.0): g._process(dt)
	check(g.running and g.foot.velocity.length()>3.3, "empty reserves disabled run")
	g.water=reserves[0]
	g.food=reserves[1]
	g.energy=reserves[2]
	print("Shift held at 3.35 m/s with zero water and depleted supplies")
	key(KEY_SPACE, true)
	g._process(1.0 / 60)
	key(KEY_SPACE, false)
	check(g.foot.state != Stride.READY, "Space did not jump")
	var apex := 0.0
	for dt in frames(0, 1.4):
		g._process(dt)
		apex = maxf(apex, g.lift)
	check(apex > 0.45 and g.lift == 0, "keyboard jump apex %.2f" % apex)
	key(KEY_SHIFT, false)
	key(KEY_W, false)
	for dt in frames(0, 1.0):
		g._process(dt)
	check(g.foot.velocity == Vector3.ZERO and not g.walking, "released keys did not stop")
	print("Real key events walk, run, jump ", snappedf(apex, 0.001), " m and stop")


func key(code: Key, down: bool):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func driving():
	var reference := {}
	var report := {}
	for rate in RATES + [0.0]:
		g.preset(3)
		for actor in g.traffic:
			actor.visible = false
		# Nobody steers for some seconds, so there has to be room on both sides.
		g.car.transform = g.road.pose(g.station, 1.75)
		var start := g.station
		var squat := 0.0
		var dive := 0.0
		var lean := 0.0
		var ripple := 0.0
		var elapsed := 0.0
		for dt in frames(rate, 6.0):
			var before := g.speed
			g.advance(dt, 1.0)
			elapsed += dt
			squat = maxf(squat, g.chassis.pitch)
			# Past the launch, speed climbs evenly: no frame-sized surges.
			if elapsed > 1.0:
				ripple = maxf(ripple, absf((g.speed - before) / dt - 7.76) if g.speed < 20 else 0.0)
		var reached := g.speed
		var covered := g.station - start
		for dt in frames(rate, 1.5):
			g.advance(dt, -1.0)
			dive = minf(dive, g.chassis.pitch)
		# Steer toward the centreline, away from whichever edge is nearer.
		var side := -signf((g.car.position * g.road.frame(g.station)).x)
		for dt in frames(rate, 0.7):
			g.advance(dt, 0.0, side)
			lean = maxf(lean, absf(g.chassis.roll))
		for dt in frames(rate, 6.0):
			g.advance(dt, 0.0, 0.0, false, true)
		check(g.speed == 0, "did not stop")
		check(absf(g.chassis.pitch) < 0.002 and absf(g.chassis.roll) < 0.002, "body did not settle")
		var run := {"covered": covered, "reached": reached, "squat": squat, "dive": dive, "lean": lean}
		if reference.is_empty():
			reference = run
		if rate == 60.0:
			report = run
		check(squat > 0.008 and squat <= 0.074, "squat %.4f at %s fps" % [squat, rate])
		check(dive < -0.012 and dive >= -0.074, "dive %.4f at %s fps" % [dive, rate])
		check(lean > 0.01 and lean <= 0.095, "lean %.4f at %s fps" % [lean, rate])
		check(ripple < 0.4, "acceleration ripple %.2f at %s fps" % [ripple, rate])
		check(absf(covered - reference.covered) < 0.006 * reference.covered,
			"covered %.2f against %.2f at %s fps" % [covered, reference.covered, rate])
		check(absf(reached - reference.reached) < 0.006 * reference.reached, "speed at %s fps" % rate)
		check(absf(squat - reference.squat) < 0.2 * reference.squat, "squat differs at %s fps" % rate)
	print("Driving 6 s at 30-144 fps: ", snappedf(report.covered, 0.01), " m, ", snappedf(report.reached, 0.01),
		" m/s, squat ", snappedf(report.squat, 0.0001), ", dive ", snappedf(report.dive, 0.0001),
		", lean ", snappedf(report.lean, 0.0001), " rad")


# Put the moving car against the inland boundary at an angle to the road.
func strike(angle: float) -> Dictionary:
	g.preset(3)
	for actor in g.traffic:
		actor.visible = false
	var s := 16400.0
	var x: float = g.route.mainLane
	while g.road.body_clear(g.road.pose(s, x + 0.05), s):
		x += 0.05
	# Start clear of it, nose toward it, as a driver would arrive.
	var at := g.road.pose(s, x - 1.5 * sin(angle) - 0.3)
	at.basis = at.basis.rotated(Vector3.UP, -angle)
	check(g.road.body_clear(at, s), "strike setup")
	g.car.transform = at
	g.station = s
	g.heading = g.car.rotation.y
	g.speed = 24.0
	g.gear = "D"
	g.toast = ""
	var slowest := INF
	var struck := 0
	for dt in frames(0, 1.5):
		var before := g.speed
		g.advance(dt, 1.0)
		slowest = minf(slowest, g.speed)
		if g.speed < before:
			struck += 1
		check(g.road.body_clear(g.car.transform, g.station), "car left the road")
	var tangent := -g.road.frame(g.station).basis.z
	var nose := -g.car.transform.basis.z
	return {"slowest": slowest, "aligned": nose.dot(tangent), "toast": g.toast, "advanced": g.station - s, "struck": struck}


func contact():
	# Exactly parallel contact can round the forward dot above one on
	# single-precision builds, poisoning speed and both springs.
	g.preset(3)
	for actor in g.traffic:
		actor.visible = false
	g.station = 15120.1
	g.car.transform = g.road.pose(g.station, 7.98)
	g.heading = g.car.rotation.y
	g.speed = 24.0
	g.drive(1.0 / 60, 1.0, 0.0, false, 40.0)
	check(is_finite(g.speed) and is_finite(g.chassis.roll_rate) and is_finite(g.chassis.pitch_rate),
		"parallel kerb contact corrupted speed or suspension")

	var graze := strike(0.12)
	# This run also meets a post standing in from the edge near 16430.
	check(graze.struck >= 3, "the car never touched the edge")
	check(graze.slowest > 15.0, "a graze cost too much speed: %.1f" % graze.slowest)
	check(graze.advanced > 25.0 and graze.aligned > 0.995, "a graze did not slide along the kerb")
	check(not graze.toast.begins_with("Path blocked"), "a graze reported a blocked path")
	var clip := strike(0.5)
	check(clip.slowest > 12.0 and clip.slowest < 20.0, "a 29 degree hit kept %.1f m/s" % clip.slowest)
	var square := strike(1.25)
	check(square.slowest < 14 and square.advanced > 3.0, "a square hit must cost speed and come round: %s" % square)
	# The assisted driver never slides: it stops and hands back control.
	g.assist = true
	g.speed = 20
	check(g.glance(1.0 / 60) == g.car.transform, "assist slid along the kerb")
	print("Kerb graze keeps ", snappedf(graze.slowest, 0.1), " m/s, a 29 degree hit ", snappedf(clip.slowest, 0.1),
		" m/s, a square hit ", snappedf(square.slowest, 0.1), " m/s and turns along it")


func test():
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json"))
	fresh()
	on_foot()
	turning()
	jumping()
	terrain()
	real_keys()
	driving()
	contact()
	if not failed:
		print("Locomotion passed")
		quit(0)

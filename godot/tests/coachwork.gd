extends SceneTree
# The car built from photographs, checked against its published sizes and
# moved the way the game moves it.
const Rig := preload("res://tests/car_rig.gd")
const DT := 1.0 / 60
# Tesla's figures for the Model Y Performance, metres.
const LENGTH := 4.796
const HEIGHT := 1.611
const WIDTH := 1.921
const WITH_MIRRORS := 2.129
const WHEELBASE := 2.89
# 255/35 R21 in front and 275/35 R21 behind: rim, then two sidewalls.
const TYRES := {"wheel-fl": [0.255, 0.35, 21], "wheel-fr": [0.255, 0.35, 21], "wheel-rl": [0.275, 0.35, 21], "wheel-rr": [0.275, 0.35, 21]}
var g := preload("res://game.gd").new()
var failed := false


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error(label)


func spread(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for p in points: box = box.expand(p)
	return box


func run():
	g.autosave = false
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	g.preset(1)
	var scenery = Rig.build(root, g.car)
	var body = scenery.bodywork
	scenery.animate(g, 0.0)

	var shell := PackedVector3Array()
	var triangles := 0
	for part in body.parts:
		var all := Rig.faces(scenery, part)
		for p in all: check(p.is_finite(), part + " has a broken point")
		triangles += all.size() / 3
		if part in ["body", "door-fl", "door-fr"]: shell.append_array(all)
	var box := spread(shell)
	check(absf(box.size.z - LENGTH) < 0.04, "length %.3f" % box.size.z)
	check(absf(box.size.x - WITH_MIRRORS) < 0.03, "width over the mirrors %.3f" % box.size.x)
	check(absf(box.end.y - HEIGHT) < 0.04, "height %.3f" % box.end.y)
	check(absf(box.get_center().x) < 0.004, "sits %.3f off its centre" % box.get_center().x)
	var flank := spread(Rig.faces(scenery, "body", ["paint"]))
	check(absf(flank.size.x - WIDTH) < 0.04, "width %.3f" % flank.size.x)
	check(triangles < 750000, "%d triangles" % triangles)

	for finish in body.finishes:
		check(body.finishes[finish].shader != null, "Finish " + finish)
	for part in body.sheet.parts:
		check(body.parts.has(part) and scenery.motion.has(part), "Part " + part)
	check(body.parts["door-fl"].any(func(n): return n.get_parent().name == "body")
		and body.parts["door-fl"].any(func(n): return n.get_parent().name == "cabin"), "A door has two sides")
	check(body.parts.body.any(func(n): return n.name == "body_plate") or g.car.find_child("body_plate", true, false) != null, "Plate")

	# Tyres stand on the road and roll with it. Calipers only steer.
	for part in ["wheel-fl", "wheel-fr", "wheel-rl", "wheel-rr"]:
		var low := spread(Rig.faces(scenery, part)).position.y
		check(absf(low) < 0.012, "%s stands at %.3f" % [part, low])
		var tyre := spread(Rig.faces(scenery, part, ["rubber"]))
		var across: float = TYRES[part][2] * 0.0254 + 2 * TYRES[part][0] * TYRES[part][1]
		check(absf(tyre.size.y - across) < 0.012 and absf(tyre.size.z - across) < 0.012, "%s is %.3f tall" % [part, tyre.size.y])
		check(absf(tyre.size.x - TYRES[part][0]) < 0.03, "%s is %.3f wide" % [part, tyre.size.x])
	for side in ["l", "r"]:
		var base := spread(Rig.faces(scenery, "wheel-r" + side)).get_center().z - spread(Rig.faces(scenery, "wheel-f" + side)).get_center().z
		check(absf(base - WHEELBASE) < 0.008, "wheelbase %.3f" % base)
	g.speed = 6.0
	g.wheel_angle = 0.3
	var before: Transform3D = body.parts["wheel-fl"][0].transform
	var hub: Transform3D = body.parts["hub-fl"][0].transform
	for i in 9: scenery.animate(g, DT)
	check(before.basis.get_rotation_quaternion().angle_to(body.parts["wheel-fl"][0].transform.basis.get_rotation_quaternion()) > 0.5, "Wheels roll")
	check(absf(hub.basis.x.y - body.parts["hub-fl"][0].transform.basis.x.y) < 0.001 and body.parts["hub-fl"][0].transform.basis.x.z != 0.0, "Calipers steer only")
	check(absf(spread(Rig.faces(scenery, "steer")).get_center().x - body.sheet.parts.steer.pivot[0]) < 0.02, "Steering wheel on its column")

	# The pane in the driver's door sinks. The small one before it is fixed.
	var pane = body.finishes["pane-l"]
	for open in [0.0, 0.4, 1.0]:
		g.aperture = open
		scenery.animate(g, DT)
		check(is_equal_approx(pane.get_shader_parameter("open"), open), "Window")
	check(body.node("door-fl", "pane-l") != null and body.node("door-fl", "tint") != null, "Main and quarter pane")

	# Mirror glass where the mirrors' cameras are.
	for lens in body.sheet.cabin.mirrors:
		var glass := spread(Rig.faces(scenery, lens.part, ["mirror"]))
		check(glass.grow(0.02).has_point(scenery.vector(lens.center)), "Lens in " + lens.part)
		check(absf(glass.size.y - lens.span[1]) < 0.02, "Lens height in " + lens.part)

	# Lamps: indicators are amber on their own side only.
	var lights = preload("res://vehicle_lights.gd").new()
	g.car.add_child(lights)
	lights.lamps(body, true, true, -1)
	check(lights.lit["turn-fl"] != lights.lit["turn-fr"] and lights.lit["turn-rl"][1] == lights.AMBER, "Left signal")
	check(lights.lit.tail[0] > 2.0, "Brake lamps")
	for lamp in ["turn-fl", "turn-fr", "turn-rl", "turn-rr", "tail", "drl", "beam"]:
		check(body.finishes.has(lamp), "Lamp " + lamp)

	# The driver's side opens inside and out, about the same hinge.
	g.speed = 0.0
	g.press(KEY_F)
	for i in 400:
		g.step(DT)
		if g.boarding and g.boarding.opening > 0.95: break
	check(g.boarding != null and g.boarding.opening > 0.95, "The door never opened")
	scenery.animate(g, DT)
	var swung := spread(Rig.faces(scenery, "door-fl"))
	check(swung.position.x < -1.5 and spread(Rig.faces(scenery, "door-fr")).end.x < 1.1, "Only the driver's door opens")
	if not failed: print("Car %.3f long, %.3f wide, %.3f high, %d triangles; doors, wheels, glass, lamps and mirrors passed" % [
		box.size.z, box.size.x, box.end.y, triangles])
	quit(int(failed))

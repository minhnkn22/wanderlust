extends SceneTree
# The pumps and charging posts of the station: where they stand, what keeps people out of them, their light, and the cable to the car.
var failed := false


func _initialize():
	run.call_deferred()


func check(good: bool, what: String):
	if good: return
	push_error(what)
	failed = true


func run():
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var g = scene.game
	g.set_process(false)
	g.capture = false
	g.autosave = false
	g.preset(2)
	var place = scene.forecourt
	var shop: Transform3D = g.road.shop
	check(place.things.size() == 4 * scene.scenery.world.stations.size(), "two pumps and two posts at every station")
	var seen := {}
	for thing in place.things:
		var at: Vector3 = shop.affine_inverse() * thing.position
		var kind: String = thing.get_meta("kind_of")
		seen[kind] = seen.get(kind, 0) + 1
		check(absf(absf(at.z) - (g.route.shop.chargerZ if kind == "charging_post" else g.route.shop.pumpZ)) < 0.01, "%s stands where the game has it" % thing.name)
		check((shop.basis.inverse() * -thing.basis.z).is_equal_approx(Vector3.LEFT), "%s faces the lane" % thing.name)
		# Nobody, 10 cm slim, walks into what is drawn, and nobody is stopped far from it: at most by the island.
		var low: Vector3 = scene.scenery.vector(thing.sheet.solid[0])
		var high: Vector3 = scene.scenery.vector(thing.sheet.solid[1])
		for i in 9:
			for k in 5:
				var p: Vector3 = shop.affine_inverse() * (thing.transform * Vector3(lerpf(low.x, high.x, i / 8.0), 1.0, lerpf(low.z, high.z, k / 4.0)))
				check(g.road.kiosk(p, 0.1), "one can stand in %s" % thing.name)
		check(not g.road.kiosk(at + Vector3(-1.1, 0, 0), 0.25), "one can stand in front of %s" % thing.name)
	check(seen == {"charging_post": 2, "fuel_dispenser": 2}, "%s" % seen)
	# Screens are lit by day and lower at night, and the lamp in a post comes on.
	place.sync(0.0, 0.0, null)
	var pump = place.things.filter(func(t): return t.get_meta("kind_of") == "fuel_dispenser")[0]
	var post = place.things.filter(func(t): return t.get_meta("kind_of") == "charging_post")[0]
	check(pump.body.finishes.face.get_shader_parameter("power") > 0.3, "prices can be read by day")
	check(post.body.finishes.lamp.get_shader_parameter("power") == 0.0, "no lamp by day")
	place.sync(1.0, 0.0, null)
	check(post.body.finishes.lamp.get_shader_parameter("power") > 1.0, "a lamp at night")
	check(pump.body.parts["lead-back"].all(func(n): return not n.visible), "no hose on the side of the wall")
	# The car charges at either end of the bay, facing either way.
	var port: Dictionary = scene.scenery.bodywork.sheet.port
	var longest := 0.0
	for z in [-0.6, 0.6]:
		for turn in [0.0, PI]:
			g.car.transform = shop * Transform3D(Basis(Vector3.UP, turn), Vector3(g.route.shop.get("bayX", 8.0), 0, z))
			g.charging = true
			scene.lead.update_lead(g, port, place, 0.0, true)
			place.sync(0.0, 0.0, scene.lead.post)
			check(scene.lead.visible and scene.lead.post != null, "a cable")
			var idle := func(thing): return thing.body.parts.lead[0].visible and thing.body.parts.plug[0].visible
			var posts: Array = place.things.filter(func(t): return t.get_meta("kind_of") == "charging_post")
			check(posts.filter(idle).size() == 1 and not idle.call(scene.lead.post), "the plug is at the car and not in its holster as well")
			var beads: PackedVector3Array = scene.lead.cable.beads()
			longest = maxf(longest, scene.lead.cable.length())
			check(beads[0].distance_to(scene.lead.post.point("outlet")) < 0.001, "from the post")
			check(beads[-1].distance_to(g.car.transform * scene.lead._vector(port.at)) < 0.35, "to the port")
			var into: Transform3D = g.car.transform.affine_inverse()
			for i in range(3, beads.size() - 3):
				var p := into * beads[i]
				check(not (absf(p.x) < 0.8 and absf(p.z) < 2.2), "bead %d lies under the car at %s" % [i, p])
				check(beads[i].y > shop.origin.y, "bead %d is in the ground" % i)
	g.charging = false
	scene.lead.update_lead(g, port, place, 0.0, true)
	place.sync(0.0, 0.0, scene.lead.post)
	check(not scene.lead.visible and post.body.parts.plug[0].visible, "hung up again")
	scene.free()
	await process_frame
	if not failed: print("FORECOURT OK, 4 things at each station, a cable of at most %.1f m" % longest)
	quit(1 if failed else 0)

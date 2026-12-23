extends SceneTree
# The pumps and charging posts of the station: where they stand, what keeps people out of them, their light, and the cable to the car.
var failed := false


func _initialize():
	run.call_deferred()


func check(good: bool, what: String):
	if good: return
	push_error(what)
	failed = true


# The four things of one station, in its frame.
func standing(scene, things: Array, shop: Transform3D) -> void:
	var g = scene.game
	var seen := {}
	for thing in things:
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


# How far the body is from a point in the car's frame, along `way`: what is drawn there, not what a sheet says.
func body_at(scene, from: Vector3, way: Vector3) -> float:
	var nearest := INF
	var car: Node3D = scene.car_model
	for part: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		if part in scene.scenery.contact_patches: continue
		var at := Transform3D.IDENTITY
		var node: Node = part
		while node != car:
			at = node.transform * at
			node = node.get_parent()
		if not (at * part.get_aabb()).grow(0.01).intersects_segment(from, from + way): continue
		for surface in part.mesh.get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = at * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in range(0, corners.size(), 3):
				var hit = Geometry3D.segment_intersects_triangle(from, from + way, points[corners[i]], points[corners[i + 1]], points[corners[i + 2]])
				if hit != null: nearest = minf(nearest, from.distance_to(hit))
	return nearest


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
	var stations: Array = scene.scenery.world.stations
	check(place.things.size() == 4 * stations.size(), "two pumps and two posts at every station")
	for s in stations.size():
		var frame := Transform3D(Basis(Vector3.UP, stations[s].angle), scene.scenery.vector(stations[s].position))
		standing(scene, place.things.slice(s * 4, s * 4 + 4), frame)
	# Another two, one turned the other way round: the same things in their own frames, and the post by the car is the one that is used.
	var many = load("res://forecourt.gd").new()
	root.add_child(many)
	var pair := [{"position": [0.0, 0.0, 0.0], "angle": 0.0}, {"position": [100.0, 2.0, 30.0], "angle": -2.4}]
	many.setup(scene.scenery, pair)
	for s in 2:
		var frame := Transform3D(Basis(Vector3.UP, pair[s].angle), scene.scenery.vector(pair[s].position))
		standing(scene, many.things.slice(s * 4, s * 4 + 4), frame)
		for end in [-1, 1]: check(many.post(frame * Vector3(8, 0.9, end * 2.0)) == many.things[s * 4 + (0 if end < 0 else 1)], "the nearest post of station %d" % s)
	many.free()
	# Screens are lit by day and lower at night, and the lamp in a post comes on.
	place.sync(0.0, 0.0, null)
	var pump = place.things.filter(func(t): return t.get_meta("kind_of") == "fuel_dispenser")[0]
	var post = place.things.filter(func(t): return t.get_meta("kind_of") == "charging_post")[0]
	check(pump.body.finishes.face.get_shader_parameter("power") > 0.3, "prices can be read by day")
	check(post.body.finishes.lamp.get_shader_parameter("power") == 0.0, "no lamp by day")
	place.sync(1.0, 0.0, null)
	check(post.body.finishes.lamp.get_shader_parameter("power") > 1.0, "a lamp at night")
	check(pump.body.parts["lead-back"].all(func(n): return not n.visible), "no hose on the side of the wall")
	# The plug's tip is just inside the body, and not hanging beside it.
	var port: Dictionary = scene.scenery.bodywork.sheet.port
	var out: Vector3 = scene.lead._vector(port.out).normalized()
	var skin := body_at(scene, scene.lead._vector(port.at) + out * 0.5, -out)
	check(absf(skin - 0.5) < 0.015, "the port is %.3f m off the body" % (0.5 - skin))
	# The car charges wherever game.gd lets it: within 1.7 m of the bay and 4.2 m of its middle, at any angle.
	var sheet: Dictionary = scene.scenery.bodywork.sheet
	var longest := 0.0
	for stands in [[8.0, -0.6, 0.0], [8.0, 0.6, 0.0], [8.0, -0.6, PI], [8.0, 0.6, PI], [7.5, 2.9, -PI / 2], [7.5, 2.9, PI / 2], [6.6, -3.6, -PI / 2], [7.4, 0.0, 0.8], [7.4, 0.0, -2.2], [6.4, 4.0, PI]]:
		g.car.transform = shop * Transform3D(Basis(Vector3.UP, stands[2]), Vector3(stands[0], 0, stands[1]))
		g.charging = true
		scene.lead.update_lead(g, sheet, place, 0.0, true)
		place.sync(0.0, 0.0, scene.lead.post)
		check(scene.lead.visible and scene.lead.post != null, "a cable")
		var idle := func(thing): return thing.body.parts.lead[0].visible and thing.body.parts.plug[0].visible
		var posts: Array = place.things.filter(func(t): return t.get_meta("kind_of") == "charging_post")
		check(posts.filter(idle).size() == posts.size() - 1 and not idle.call(scene.lead.post), "the plug is at the car and not in its holster as well")
		var beads: PackedVector3Array = scene.lead.cable.beads()
		longest = maxf(longest, scene.lead.cable.length())
		var into: Transform3D = g.car.transform.affine_inverse()
		var tip: Vector3 = into * (scene.lead.plug.transform * scene.lead.post.spot("tip"))
		check(tip.distance_to(scene.lead._vector(port.at) - out * 0.03) < 0.001, "the plug is in the port")
		check(beads[0].distance_to(scene.lead.post.point("outlet")) < 0.001, "from the post")
		check(beads[-1].distance_to(scene.lead.plug.transform * scene.lead.post.spot("grip")) < 0.001, "to the plug")
		for i in range(3, beads.size() - 3):
			var p := into * beads[i]
			check(not (absf(p.x) < 0.85 and absf(p.z) < 2.3), "bead %d lies under the car that stands at %s: %s" % [i, stands, p])
			check(beads[i].y > shop.origin.y, "bead %d is in the ground" % i)
	g.charging = false
	scene.lead.update_lead(g, sheet, place, 0.0, true)
	place.sync(0.0, 0.0, scene.lead.post)
	check(not scene.lead.visible and post.body.parts.plug[0].visible, "hung up again")
	scene.free()
	await process_frame
	if not failed: print("FORECOURT OK, 4 things at each station, a cable of at most %.1f m" % longest)
	quit(1 if failed else 0)

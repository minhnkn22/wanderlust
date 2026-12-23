extends SceneTree
# Run against a generated project. No normal profile reads or writes.
const Game = preload("res://game.gd")
const People = preload("res://people.gd")
const DT := 1.0 / 60
var g: Game
var people: People
var worker: Dictionary
var failed := false
var max_gap := {}


func _initialize():
	test.call_deferred()


func check(ok: bool, label: String):
	if not ok and not failed:
		push_error(label)
		failed = true


func sync(dt := 0.0):
	g.camera_step = dt
	g.refresh()
	people.update_people(g, dt)


func fresh():
	if g:
		people.free()
		g.free()
	g = Game.new()
	g.autosave = false
	g.save_base = "user://counter-test-" + str(OS.get_process_id())
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	people = People.new()
	root.add_child(people)
	people.setup(g)
	for actor in people.crew:
		if actor.spec.get("serve", false):
			worker = actor


func restart(legacy := false):
	var state := g.snapshot()
	if legacy:
		state.erase("serve_time")
		state.erase("pickup_time")
		state.erase("serving")
		var file := FileAccess.open(g.save_base + ".manual", FileAccess.WRITE)
		file.store_var(state)
		file.close()
	else:
		check(g.save_trip(), "save")
	fresh()
	check(g.load_trip(), "load")
	sync()
	if legacy: check(g.serving == "coffee", "older trips only ever held coffee")
	var after := g.snapshot()
	for field in state:
		check(after[field] == state[field], "restore " + field)


# Reconstruct the original hold.js right palm from the imported skeleton.
# Measure it against the visible cup in metres, including both actor scales.
func measure(actor: Dictionary):
	var rig := actor.root.find_child("Skeleton3D", true, false) as Skeleton3D
	var hand := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("Bip01_R_Hand"))
	var middle := rig.get_bone_rest(rig.find_bone("Bip01_R_Finger2")).origin
	var index := rig.get_bone_rest(rig.find_bone("Bip01_R_Finger1")).origin
	var little := rig.get_bone_rest(rig.find_bone("Bip01_R_Finger4")).origin
	var normal := (index - little).cross(middle).normalized()
	var palm := hand * (middle * 0.74 + normal * 0.017 * middle.length() / 0.095)
	var local: Vector3 = actor.cup.to_local(palm)
	var error := Vector2(Vector2(local.x, local.z).length() - 0.039, local.y + 0.004)
	var gap: float = error.length() * actor.cup.global_basis.x.length()
	var key: String = actor.root.name
	max_gap[key] = maxf(max_gap.get(key, 0.0), gap)


# The original walking camera could hide the entire drink behind the
# receiving shoulder. Test the ray to the lid against the player's skin.
func check_view(cup: Node3D):
	var eye := g.camera.global_position
	var lid := cup.to_global(Vector3(0, 0.09, 0))
	check(g.camera.is_position_in_frustum(lid), "cup in frame")
	var rig := people.player.root.find_child("Skeleton3D", true, false) as Skeleton3D
	for mesh in rig.find_children("*", "MeshInstance3D", true, false):
		var skin: Skin = mesh.skin
		var binds: Array[Transform3D] = []
		for i in skin.get_bind_count():
			var idx := skin.get_bind_bone(i)
			if idx < 0:
				idx = rig.find_bone(skin.get_bind_name(i))
			binds.append(rig.global_transform * rig.get_bone_global_pose(idx) * skin.get_bind_pose(i))
		var surface = mesh.mesh.surface_get_arrays(0)
		var points = surface[Mesh.ARRAY_VERTEX]
		var weights = surface[Mesh.ARRAY_WEIGHTS]
		var bones = surface[Mesh.ARRAY_BONES]
		for i in points.size():
			var p := Vector3.ZERO
			for j in 4:
				p += (binds[bones[i * 4 + j]] * points[i]) * weights[i * 4 + j]
			points[i] = p
		var indices = surface[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var hit = Geometry3D.segment_intersects_triangle(
				eye, lid, points[indices[i]], points[indices[i + 1]], points[indices[i + 2]]
			)
			check(hit == null, "lid hidden by player")


func at_till():
	g.preset(2)
	for i in 205:
		g.step(DT, 1)
	# Stand a moment, as anyone reading the prompt does. The view settles.
	for i in 30:
		g.step(DT)
		sync(DT)
	check(g.interaction() == "order", "walk through the shop entrance")


func exchange(key: String, early: bool):
	g.character = key
	at_till()
	g.press(KEY_E)
	g.cash = 0
	g.press(KEY_E)
	check(g.order == "cart" and not g.serve_time and not g.sips, "insufficient funds")
	g.cash = 5000
	g.press(KEY_E)
	var receipt := g.receipt
	var rest := g.Road.vector(g.counter.rest)
	check(g.cash == 4650 and receipt != "" and g.order == "paid", "one charge")
	if early:
		g.press(KEY_E)
		g.press(KEY_E)
	var last := Vector3.ZERO
	var peak := 0.0
	for i in 75:
		g.step(DT)
		sync(DT)
		if i == 25:
			var before := g.snapshot()
			g.press(KEY_ESCAPE)
			g.step(1)
			g.press(KEY_ESCAPE)
			check(before == g.snapshot(), "pause")
			restart()
		var t: float = 1.0 - g.serve_time / g.counter.serve
		var cup: Node3D = people.player.cup if g.taking_cup else worker.cup
		if i % 6 == 0:
			check_view(cup)
		check(worker.cup.is_visible_in_tree() != people.player.cup.is_visible_in_tree(), "single cup")
		var position: Vector3 = cup.global_position * g.road.shop
		if i > 0:
			check(position.distance_to(last) < 0.05, "discontinuous transfer")
		last = position
		peak = maxf(peak, position.y)
		if t >= 0.17 and t <= g.counter.settled:
			measure(worker)
		if t >= g.counter.settled and t < 0.93:
			check(position.distance_to(rest) < 0.001, "cup rests on slab")
	check(peak > rest.y + 0.118, "lift")
	if not early:
		for i in 75:
			g.step(DT, -1)
		check(g.interaction().is_empty(), "leave paid drink")
		restart(true)
		check(worker.cup.visible and not people.player.cup.visible, "legacy paid")
		check((worker.cup.global_position * g.road.shop).distance_to(rest) < 0.001, "restored cup")
		for i in 75:
			g.step(DT, 1)
		check(g.interaction() == "pickup", "return to paid drink")
		g.facing += PI
		g.press(KEY_E)
		restart()
	for i in 120:
		if not g.pickup_time:
			break
		g.press(KEY_E)
		g.press(KEY_4)
		g.step(DT)
		sync(DT)
		check(g.clear_foot(g.feet) and not g.sip_time, "safe approach and no early sip")
		if g.taking_cup:
			check(not worker.cup.visible and people.player.cup.visible, "one receiving cup")
			if i % 6 == 0:
				check_view(people.player.cup)
			var t: float = 1.0 - g.pickup_time / g.counter.pickup
			if t > 0.4:
				if t < 0.425:
					restart()
				measure(people.player)
	check(g.pickup_time == 0 and g.sips == 3 and g.order == "", "one pickup")
	check(g.cash == 4650 and g.receipt == receipt, "unchanged receipt")
	g.press(KEY_4)
	g.step(DT)
	restart(true)
	g.step(3)
	check(g.sips == 2 and not g.sip_time, "legacy sip in progress")
	restart()
	check(g.sips == 2 and people.player.cup.visible and g.cash == 4650, "two sips left")


func test():
	fresh()
	exchange("pf", true)
	exchange("pm", false)
	print("Peak palm gap in metres ", max_gap)
	check(max_gap.size() == 3, "both players and worker sampled")
	for gap in max_gap.values():
		check(gap < 0.002, "palm contact")
	DirAccess.remove_absolute(g.save_base + ".manual")
	print("Counter passed" if not failed else "Counter failed")
	quit(1 if failed else 0)

extends SceneTree
# Ten minutes of streets around somebody who stands still in Sapphire, then around the lagoon. Nobody may wait for good, run into each other
# or over anybody, and buses must get to their stops. `--minutes N` for less.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var minutes := float(args[args.find("--minutes") + 1]) if args.has("--minutes") else 10.0
	var scene: Node3D = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	var part = scene.parts.driving
	var life = scene.parts.life
	var good := true
	part.hands = {KEY_0: true}
	part.start()
	const DT := 1.0 / 20
	# The player's car is left out of town, so that what waits here waits for the town.
	part.put(Vector3(1316, 0, 880), Vector3(0, 0, 1))
	part.press(KEY_F)
	for i in 60: scene.advance(DT)
	for spot in [Vector3(-470, 0, 30), Vector3(900, 0, 40)]:
		# On a pavement: whoever stands in the street is waited for.
		var here: Vector3 = spot
		for i in 400:
			var p: Vector3 = spot + Vector3(i * 0.06, 0, 0).rotated(Vector3.UP, i * 2.4)
			if scene.town.footing.kind(p.x, p.z) == 2 and scene.town.footing.hit(p, p, 0.3) < 0:
				here = p
				break
		scene.walker.place(here)
		scene.camera.position = scene.walker.body + Vector3.UP * 1.6
		var eye: Vector3 = scene.camera.position
		life.fill(eye)
		var waits := 0
		var longest := 0.0
		var worst := {}
		var standing := 0
		var seen := 0
		var hits := {}
		var run_over := {}
		var served := 0
		var walked := 0.0
		var next: Array = life.buses.map(func(b): return b.next)
		var been := {}
		for i in int(minutes * 30.0 / DT):
			life.think(DT, eye)
			scene.traffic.step(DT, scene.on_the_road())
			for one in life.strollers.people: walked += one.speed * DT
			if i % 20: continue
			for k in life.buses.size():
				if life.buses[k].next != next[k]:
					served += 1
					next[k] = life.buses[k].next
			var all: Array = scene.traffic.vehicles.filter(func(v): return not v.away)
			for v in all:
				seen += 1
				var still: float = v.get("still", 0.0)
				if v.kind.as == "bus" and v.stop < INF and absf(v.stop - v.s) < 4.0: continue
				if still > 0.0: standing += 1
				if still > 30.0 and not been.has(v.id):
					been[v.id] = true
					waits += 1
				elif still == 0.0: been.erase(v.id)
				if still > longest:
					longest = still
					worst = {"at": scene.traffic.pose(v).origin.round(), "street": scene.traffic.net.lanes[v.lane].get("name", ""), "way": v.lane, "as": v.kind.as}
			for a in all.size():
				var pa: Transform3D = scene.traffic.pose(all[a])
				for b in range(a + 1, all.size()):
					var pb: Transform3D = scene.traffic.pose(all[b])
					if pa.origin.distance_squared_to(pb.origin) > 144.0: continue
					var touch: Dictionary = scene.traffic.Contact.overlap(scene.traffic.flat(pa), scene.traffic.flat(pb), scene.traffic._half(all[a]) * 0.96, scene.traffic._half(all[b]) * 0.96)
					if touch.depth > 0.05: hits["%d %d" % [all[a].id, all[b].id]] = [touch.depth, pa.origin.round(), all[a].kind.as, all[b].kind.as]
				for one in life.strollers.people:
					var q: Vector3 = pa.affine_inverse() * one.body
					if all[a].v > 0.5 and absf(q.x) < all[a].kind.width * 0.5 and absf(q.z) < all[a].kind.length * 0.5: run_over["%d %d" % [all[a].id, one.id]] = one.body.round()
		var n: int = life.strollers.people.size()
		print("%s: %d vehicles, %d of them cars at the kerb nearby, %d on foot. %.0f %% stand. %d waited over 30 s, the longest %.0f s %s. %d pairs touched %s, %d walked through %s, %d stops served, %.2f m/s on foot" % [spot, scene.traffic.vehicles.size(),
			life.parked.cars.size(), n, 100.0 * standing / maxi(seen, 1), waits, longest, worst, hits.size(), hits.values().slice(0, 4), run_over.size(), run_over.values().slice(0, 4), served, walked / maxf(n * minutes * 30.0, 1.0)])
		if longest > 120.0 or hits.size() > 3 or run_over.size() > 3 or served == 0: good = false
	if good: print("TRAFFIC OK")
	quit(0 if good else 1)

extends SceneTree
## A real street graph, town footing and gathering. The same walk with or without an external wardrobe.
## Run with --parts life. --dressed and --plain also require a specific outcome.

var failed := false


func check(ok: bool, message: String) -> void:
	if not ok:
		print("FAIL ", message)
		failed = true


func _initialize() -> void:
	run.call_deferred()


# Visit each neighbourhood independently. Nothing from the last group should be kept.
func visit(visitors, eye: Vector3, rows: Array, args: PackedStringArray) -> int:
	var expected := {}
	for row in rows:
		if not row.has("like"): continue
		var at := Vector2(row.at[0], row.at[1])
		if Vector2(eye.x, eye.z).distance_to(at) < 30: expected[row.like] = at
	visitors.step(0.02, eye)
	while visitors.loading:
		for i in visitors.people.size():
			check(visitors.people[i].mesh != null or visitors._close.has(visitors._solid[i]), "a hole during a wardrobe change")
		await process_frame
		visitors.step(0.02, eye)
	var count := 0
	for i in visitors.people.size():
		var person = visitors.people[i]
		var detail = visitors._close.get(visitors._solid[i])
		if not detail: continue
		var actor = detail.actor
		var at := Vector2(person.position.x, person.position.z)
		var here: bool = actor.is_visible_in_tree()
		check(here and actor.can_process() and person.mesh == null, "one close figure, no distant outfit still loaded")
		check(person.global_position.is_equal_approx(actor.global_position), "visitor moved")
		check(scene_block(visitors, i), "no block for a dressed visitor")
		check(actor.global_basis.z.dot(-person.global_basis.z) > 0.99, "visitor reversed")
		check(actor.player.is_playing(), "frozen close view")
		check(expected.values().any(func(v): return v.distance_to(at) < 0.01), "unexpected close figure")
		count += 1
	if args.has("--plain"): check(count == 0, "the public game is self-contained")
	if args.has("--dressed"): check(count == expected.size(), "missing close visitor")
	return count


func scene_block(visitors, i: int) -> bool:
	return visitors._footing.blocks.has(visitors._solid[i])


func run() -> void:
	var scene: Node3D = load("res://main.tscn").instantiate()
	scene.saves = "user://test-shore"
	root.add_child(scene)
	scene.set_process(false)
	var visitors = scene.parts.life.visitors
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/people.json")).rows
	var pair := []
	for row in rows:
		if row.get("like", "") not in ["nell", "grant"]: continue
		var at := Vector2(row.at[0], row.at[1])
		for i in visitors.people.size():
			var p: Vector3 = visitors.people[i].position
			if Vector2(p.x, p.z).distance_to(at) < 0.01: pair.append(i)
	check(pair.size() == 2 and pair[0] != pair[1], "two people stand on the shore")
	if failed:
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var near := Vector3(864.15, 1.54, 154.19)
	var far := near + Vector3.RIGHT * 60
	var count := await visit(visitors, near, rows, args)
	for eye in [near, far, near]:
		visitors.step(0.02, eye)
		for i in pair:
			var person = visitors.people[i]
			var key: String = visitors._solid[i]
			var other = visitors.people[pair[1] if i == pair[0] else pair[0]]
			var to: Vector3 = person.position.direction_to(other.position)
			check(person.visible and -person.basis.z.dot(to) > 0.98, "the pair face one another")
			check(scene.town.footing.blocks.has(key), "walking into either person is blocked")
			var detail = visitors._close.get(key)
			var dressed: bool = detail != null and eye == near
			check((person.mesh == null) == dressed, "exactly one figure at each distance")
			if not detail: continue
			var actor = detail.actor
			check(actor.is_visible_in_tree() == dressed and actor.can_process() == dressed, "only the close view animates the full outfit")
			if not dressed: continue
			check(actor.global_position.is_equal_approx(person.global_position), "feet stay on the same patch")
			check(actor.global_basis.z.dot(to) > 0.98, "same facing in the close view")
			var before: float = actor.player.current_animation_position
			for frame in 6: await process_frame
			check(actor.player.is_playing() and before != actor.player.current_animation_position, "the conversation moves")
	for eye in [Vector3(1193, 1.62, 77), Vector3(-741, 1.62, 656)]:
		count += await visit(visitors, eye, rows, args)
	if args.has("--dressed"): check(count == 10, "all ten library looks")
	await visit(visitors, Vector3(0, 1.6, 0), rows, args)
	check(visitors._close.is_empty(), "kept outfits a long way away")
	if visitors._book:
		check(visitors._book._parts.is_empty() and visitors._book._textures.is_empty(), "cache still holds the cast")
	print("SHORE PEOPLE ", count, " detailed over three groups")
	scene.free()
	if not failed: print("SHORE PEOPLE OK")
	quit(1 if failed else 0)

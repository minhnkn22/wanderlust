# Copy beside people.gd and run with --headless --script crew_activation.gd -- --capture-trial.
extends SceneTree

const DT := 1.0 / 60
const Game = preload("res://game.gd")
const People = preload("res://people.gd")
var game := Game.new()
var people := People.new()
var poses := HashingContext.new()
var failed := false

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	if not ok:
		push_error(label)
		failed = true

func run():
	if not OS.get_cmdline_user_args().has("--capture-trial"):
		quit(1)
		return
	root.add_child(game)
	game.autosave = false
	game.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	game.preset(3) # Midway between the two sites, all actors out of range.
	# As in play.gd, exercise normal blending after isolated setup.
	game.capture = false
	root.add_child(people)
	var start := Time.get_ticks_usec()
	people.setup(game)
	print("setup_us=", Time.get_ticks_usec() - start)
	poses.start(HashingContext.HASH_SHA256)
	check(people.crew.size() == 12, "Expected the complete Malibu crew")
	for actor in people.crew:
		check(not actor.root.visible and not actor.anim.is_playing(), actor.spec.name + " started early")
		check(actor.anim.assigned_animation.is_empty(), actor.spec.name + " has a prior clip")
		measure(actor)
	print("crew=", people.crew.size(), " pose_sha256=", poses.finish().hex_encode())
	quit(1 if failed else 0)

func measure(actor: Dictionary):
	var rig := actor.root.find_child("Skeleton3D", true, false) as Skeleton3D
	var anim: AnimationPlayer = actor.anim
	var radius: float = people.catalog.walk.range
	var expected := "Walk" if actor.spec.has("lane") else "Idle"
	# An approaching camera can catch a walker during a turnaround pause.
	if actor.spec.has("lane") and OS.get_cmdline_user_args().has("--waiting"):
		actor.wait = actor.spec.pause
		expected = "Idle"
	if actor.spec.has("period"):
		expected = "SitSip" # Both guests start in their sip window.
	var times := []
	for inside in [true, true, false, true]:
		var offset := radius - 0.25 if inside else radius + 0.25
		var eye: Vector3 = actor.root.global_position + Vector3.RIGHT * offset
		var previous := anim.current_animation_position if anim.is_playing() else 0.0
		people.elapsed += DT
		var start := Time.get_ticks_usec()
		people._update_crew(actor, eye, game.feet, DT)
		times.append(Time.get_ticks_usec() - start)
		check(actor.root.is_visible_in_tree() == inside, actor.spec.name + " visibility")
		if not inside:
			check(anim.current_animation_position == previous, actor.spec.name + " advanced while hidden")
			continue
		check(anim.current_animation == expected, actor.spec.name + " expected " + expected)
		check(anim.is_playing() and anim.current_animation_position != previous, actor.spec.name + " stalled")
		# Compare these samples across revisions on the same engine and fixture.
		poses.update(var_to_bytes([actor.root.transform, anim.current_animation, anim.current_animation_position]))
		for i in rig.get_bone_count():
			poses.update(var_to_bytes(rig.get_bone_pose(i)))
		if actor.cup:
			poses.update(var_to_bytes([actor.cup.visible, actor.cup.transform]))
	print(actor.spec.name, " ", anim.current_animation, " first/next/hidden/return_us=", times)

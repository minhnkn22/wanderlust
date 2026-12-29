extends SceneTree
## The walk to the counter is in story.gd. Here we eat, save part way through,
## and take the same cup to the car. Uses its own save directory.
var slot := OS.get_cache_dir().path_join("story-breakfast-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
const VENUE := "sm/bubueys"
const DT := 1.0 / 30.0
var ok := true
var checks := 0


func _initialize() -> void: run.call_deferred()


func check(good: bool, what: String) -> void:
	checks += 1
	if good: return
	ok = false
	push_error("SERVINGS FAIL " + what)


func _open() -> Node3D:
	var game: Node3D = load("res://story.tscn").instantiate()
	game.saves = slot
	root.add_child(game)
	game.set_process(false)
	if game.journey.opening_active(): game.journey.skip_opening()
	return game


func _time(game, seconds: float) -> void:
	for i in roundi(seconds / DT): game._process(DT)


func _tap(game, key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	game._process(DT)


func run() -> void:
	var game := _open()
	game.journey.line.complete_stop("dewey", false)
	game._place_in_town(VENUE, Vector3.INF)
	var room = game.shells[VENUE].root
	game._step_line(0.05)
	var order: Vector3 = game.venue_anchor(VENUE, "order")
	game.walker.place(order)
	game.journey.food = 25.0
	game.journey.water = 39.0
	var before: int = game.journey.cash_cents
	_tap(game, KEY_Q)
	_tap(game, KEY_Q)
	check(game.journey.cash_cents == before - 2013, "Q pays exactly once")
	check(game.hands.answers("ordered") and game.journey.food < 26.0, "the meal is packed")
	if not ok:
		game.free()
		quit(1)
		return
	check(game.journey.line.current_step_key() == "berkeley/sit", "paying still leaves a seat and a meal")
	check(not game.journey.stamps.has("berkeley"), "no stamp for the receipt alone")
	check(game.hands.prop("sip").visible and not game.hands.prop("eat").visible, "one hand carries the cup")
	check(room.seats.size() == 29, "32 picnic places less the three other guests")
	var approach: Vector3 = room.at(Vector3(3.12, 0.0, 1.48))
	game.walker.place(approach)
	_time(game, 0.15)
	var safe: Vector3 = game.walker.body
	_tap(game, KEY_E)
	check(game.hands.answers("seated_at_table"), "E seats the traveller")
	_time(game, 0.35)
	check(game.journey.line.current_step_key() == "berkeley/eat", "the court bench advances breakfast")
	check(game.you._how == "seat" and game.hands.prop("eat").visible, "the figure sits down to breakfast")
	var at: Vector3 = game.hands.prop("eat").global_position
	check(at.distance_to(room.at(Vector3(3.12, 0.8, 0.05))) < 0.10, "sandwich on the real tabletop at %s" % at)
	_tap(game, KEY_3)
	_time(game, 1.0)
	check(not game.hands.answers("ate") and game.journey.food < 26.0, "no food effect before contact")
	_tap(game, KEY_3)
	_time(game, 0.5)
	check(game.journey.line.has_fact("ate."+VENUE) and not game.journey.line.is_stop_done("berkeley"), "a bite alone does not finish breakfast")
	check(game.hands.answers("ate") and absf(game.journey.food - 49.0) < 0.3, "first bite on contact once")
	game.keep.write("auto", game.snapshot())
	game.free()
	game = _open()
	_time(game, 0.2)
	check(game.hands.answers("seated_at_table") and game.you._how == "seat", "back on the same bench")
	check(game.journey.trip.serving("eat").get("remaining") == 2, "the same half-eaten sandwich")
	# On a page the tables may come after the player. Autosaves in between
	# keep the address, not an old transform or a second serving.
	var old_seat: Dictionary = game.snapshot().hands.chair
	game.hands.stand()
	game.shells[VENUE].near(safe + Vector3(900, 0, 0))
	game._sit(VENUE, old_seat.key, true)
	check(not game.hands.answers("seated_at_table") and game.snapshot().hands.get("chair") == old_seat, "wait for a streamed seat and save its address")
	game._show_places(safe)
	check(game.hands.answers("seated_at_table"), "the seat returns when the tables do")
	_tap(game, KEY_4)
	_time(game, 3.0)
	check(game.journey.line.is_stop_done("berkeley") and game.journey.stamps.has("berkeley"), "finish the meal after reopening the seat")
	check(not game.journey.line.has_fact("sipped.cross-creek") and not game.journey.line.has_fact("ate.king-city"), "the next lunch belongs to its own table")
	check(game.hands.answers("sipped") and game.journey.trip.serving("sip").get("remaining") == 2, "sips in the chair")
	_tap(game, KEY_E)
	check(not game.hands.answers("seated_at_table") and game.walker.body.distance_to(safe) < 0.1, "stands on the safe approach")
	game.ride.enter(game.camera)
	game.ride.view = "seat"
	_time(game, 0.2)
	var rest: Vector3 = game.ride.car.global_transform.affine_inverse() * game.hands.prop("sip").global_position
	check(rest.distance_to(Vector3(-0.0475, 0.814, -0.236)) < 0.02, "cup in the holder at %s" % rest)
	_tap(game, KEY_K)
	_time(game, 3.0)
	check(not game.journey.line.is_step_done("pch", "arm") and not game.journey.line.is_step_done("incline", "window"), "a window at the café is not yet the Incline")
	check(game.hands.answers("arm_out"), "arm out")
	_tap(game, KEY_4)
	_time(game, 0.55)
	check(game.hands.phase == 0.0, "the left hand comes back first")
	_time(game, 4.0)
	check(not game.hands.answers("arm_out") and game.journey.trip.serving("sip").get("remaining") == 1, "a sip en route")
	_tap(game, KEY_4)
	_time(game, 1.55)
	game._let_go()
	_time(game, 0.1)
	_tap(game, KEY_4)
	check(game.journey.trip.serving("sip").is_empty() and not game.hands.prop("sip").visible, "the cup is empty")
	game.free()
	print("SERVINGS OK, %d checks" % checks if ok else "SERVINGS FAIL")
	quit(0 if ok else 1)

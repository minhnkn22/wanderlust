extends RefCounted
## Runner for mission steps written in code: one active run at a time, cancellable waiting words
## (`near`, `press`, `talk`, `barks`, `rest`, `later`) that answer false if the step ended meanwhile,
## and `resume()` to replay standing world setup after loading a save.
## Knows no person, prop, place or HUD of a game: the host hands in the callables it needs.

const Spots := preload("../interface/spots.gd")
const FLAT := Vector3(1, 0, 1)

signal ticked

var line
var spots
var spot_prefix := "step."

## Host callables:
##   position() -> Vector3
##   resolve_point(place) -> Vector3
##   converse(rows: Array, where, stands: Dictionary)   # may be async
##   show_bark(row) -> void
##   bark_busy() -> bool
##   reading_time(row) -> float
##   on_clear() -> void
##   on_resume(standing: Array, stop: Dictionary, step: Dictionary) -> void
var position: Callable
var resolve_point: Callable
var converse: Callable
var show_bark: Callable
var bark_busy: Callable
var reading_time: Callable
var on_clear: Callable
var on_resume: Callable

## Optional rules for `resume()` / `standing_lines()`, e.g.
## `{"set": ["scene", "lead", "with"], "clear": ["strike", "home"]}`.
var standing_rules := {}

## Registered step handlers: `"stop_id/step_id"` or `"step_id"` -> `func(run: int) -> void`.
var handlers := {}

var _run := 0
var _key := ""
var _stop := {}
var _step := {}
var _dt := 0.0


func _init(campaign = null, opts := {}) -> void:
	line = campaign
	spots = opts.get("spots", Spots.new())
	if opts.has("spot_prefix"):
		spot_prefix = str(opts.spot_prefix)
	for name in ["position", "resolve_point", "converse", "show_bark", "bark_busy", "reading_time", "on_clear", "on_resume"]:
		if opts.has(name) and opts[name] is Callable:
			set(name, opts[name])
	if opts.get("standing_rules") is Dictionary:
		standing_rules = opts.standing_rules.duplicate(true)
	if opts.get("handlers") is Dictionary:
		handlers = opts.handlers.duplicate()


func register(key: String, handler: Callable) -> void:
	if key != "" and handler.is_valid():
		handlers[key] = handler


func unregister(key: String) -> void:
	handlers.erase(key)


func run_id() -> int:
	return _run


func is_live(run: int) -> bool:
	return run == _run


func current_key() -> String:
	return _key


func current_stop() -> Dictionary:
	return _stop


func current_step() -> Dictionary:
	return _step


## Ends the current run, clears its prompts and wakes every waiting coroutine so it returns false.
func clear() -> void:
	_run += 1
	_key = ""
	_stop = {}
	_step = {}
	if spots != null:
		spots.clear(spot_prefix)
	if on_clear.is_valid():
		on_clear.call()
	ticked.emit()


## Ends any active run and releases registered handlers and host callables to break closure cycles on teardown.
func dispose() -> void:
	clear()
	handlers.clear()
	position = Callable()
	resolve_point = Callable()
	converse = Callable()
	show_bark = Callable()
	bark_busy = Callable()
	reading_time = Callable()
	on_clear = Callable()
	on_resume = Callable()
	line = null
	spots = null


## Starts one run explicitly (outside or alongside `line`), clearing any previous run first.
func start(key: String, handler := Callable(), stop := {}, step := {}) -> int:
	clear()
	_key = key
	_stop = stop
	_step = step
	var run := _run
	var fn := handler if handler.is_valid() else _handler_for(stop, step, key)
	if fn.is_valid():
		fn.call(run)
	return run


func _handler_for(stop: Dictionary, step: Dictionary, key: String) -> Callable:
	if handlers.has(key):
		return handlers[key]
	var sid := str(step.get("id", ""))
	if sid != "" and handlers.has(sid):
		return handlers[sid]
	if stop.has("id") and sid != "":
		var full := "%s/%s" % [str(stop.id), sid]
		if handlers.has(full):
			return handlers[full]
	var kind := str(step.get("kind", ""))
	if kind != "" and handlers.has("kind:" + kind):
		return handlers["kind:" + kind]
	return Callable()


## Tracks `line`'s active step while unblocked, switching runs when the step changes, then ticks waiters.
func tick(dt: float) -> void:
	_dt = maxf(0.0, dt)
	if line != null:
		var key := ""
		var stop := {}
		var step := {}
		if not line.blocked():
			stop = line.current_stop()
			if not stop.is_empty() and line.holds(stop.get("when", [])):
				step = line.current_step(str(stop.id))
				if not step.is_empty():
					key = "%s/%s" % [str(stop.id), str(step.id)]
		if key != _key:
			clear()
			_key = key
			_stop = stop
			_step = step
			if key != "":
				var fn := _handler_for(stop, step, key)
				if fn.is_valid():
					fn.call(_run)
	ticked.emit()


## Resolves a Vector3, Node3D, or host-defined place identifier to a world point.
func point(place) -> Vector3:
	if place is Vector3:
		return place
	if typeof(place) == TYPE_OBJECT and not is_instance_valid(place):
		return Vector3.INF
	if place is Node3D:
		return place.global_position
	if resolve_point.is_valid():
		return resolve_point.call(place)
	return Vector3.INF


## Flat XZ distance from the host's player position to `to`.
func gap(to: Vector3) -> float:
	if not to.is_finite() or not position.is_valid():
		return INF
	return ((position.call() - to) * FLAT).length()


## Waits one tick. Returns false if the step ended meanwhile.
func later(run: int) -> bool:
	if run != _run:
		return false
	await ticked
	return run == _run


## Waits `seconds` of ticked time. Returns false if the step ended meanwhile.
func rest(run: int, seconds: float) -> bool:
	if run != _run:
		return false
	while seconds > 1e-5:
		await ticked
		if run != _run:
			return false
		seconds -= _dt
	return run == _run


## Waits until the player is within `radius` metres (XZ) of `place`. Returns false if the step ended meanwhile.
func near(run: int, place, radius: float) -> bool:
	if run != _run:
		return false
	while true:
		if typeof(place) == TYPE_OBJECT and not is_instance_valid(place):
			return false
		var spot := point(place)
		if spot.is_finite() and gap(spot) <= radius:
			return true
		await ticked
		if run != _run:
			return false
	return false


## Offers a prompt through `interface/spots.gd` and waits until the player uses it.
## Returns false if the step ended meanwhile.
func press(run: int, id: String, spot, radius: float, label, vars := {}, more := {}) -> bool:
	if run != _run or spots == null:
		return false
	if typeof(spot) == TYPE_OBJECT and not is_instance_valid(spot):
		return false
	var target = spot if (spot is Vector3 or spot is Node3D) else point(spot)
	var did := [false]
	var full_id := spot_prefix + id
	var opts := {"first": true}.merged(more, true)
	spots.offer(full_id, target, radius, label, func() -> void: did[0] = true, vars, opts)
	while not did[0]:
		await ticked
		if run != _run:
			return false
		if not did[0] and typeof(target) == TYPE_OBJECT and not is_instance_valid(target):
			spots.drop(full_id)
			return false
	if run != _run:
		return false
	spots.drop(full_id)
	return true


## Plays a conversation via the host's `converse` callable and waits one tick after it finishes.
## Returns false if the step ended meanwhile.
func talk(run: int, rows: Array, where = "", stands := {}) -> bool:
	if run != _run:
		return false
	if converse.is_valid():
		await converse.call(rows, where, stands)
	if run != _run:
		return false
	await ticked
	return run == _run


## Displays bark lines one after another while the game runs, waiting if `bark_busy` holds.
## Returns false if the step ended meanwhile.
func barks(run: int, rows: Array, pause := 1.5) -> bool:
	if run != _run:
		return false
	for row in rows:
		while bark_busy.is_valid() and bool(bark_busy.call()):
			await ticked
			if run != _run:
				return false
		if show_bark.is_valid():
			show_bark.call(row)
		var dur := float(reading_time.call(row)) if reading_time.is_valid() else 0.0
		if not await rest(run, maxf(0.0, dur + pause)):
			return false
	return run == _run


## Collects standing world setup lines from `stop_id` up through its current undone step,
## applying `standing_rules` (`set` / `clear` pairs) when configured.
func standing_lines(stop_id: String) -> Array:
	if line == null:
		return []
	var stop: Dictionary = line.stop_by_id(stop_id)
	if stop.is_empty() or line.is_stop_done(stop_id):
		return []
	var cur: Dictionary = line.current_step(stop_id)
	var cur_id := str(cur.get("id", ""))
	var collected: Array = []
	for st in stop.get("steps", []):
		if not st is Dictionary or not st.has("id"):
			continue
		var sid := str(st.id)
		if line.is_step_done(stop_id, sid):
			collected.append_array(st.get("on", []))
			collected.append_array(st.get("then", []))
		elif line.is_step_lost(stop_id, sid):
			collected.append_array(st.get("on", []))
			collected.append_array(st.get("else", []))
		elif sid == cur_id:
			collected.append_array(st.get("on", []))
	var set_words: Array = standing_rules.get("set", [])
	var clear_words: Array = standing_rules.get("clear", [])
	if set_words.is_empty():
		return collected
	var out: Array = []
	for raw in collected:
		var text := str(raw).strip_edges()
		var w := text.split(" ", false)
		if w.size() < 2:
			continue
		if w[0] in set_words:
			out.append(text)
		elif w[0] in clear_words:
			var subject := w[1]
			out = out.filter(func(item: String) -> bool:
				var parts := item.split(" ", false)
				return parts.size() < 2 or parts[1] != subject)
	return out


## Clears any live run and invokes `on_resume` with the standing world lines of in-progress stops
## so the host can put actors, props and stages back after loading a save.
func resume(stop_ids := []) -> Array:
	clear()
	if line == null:
		return []
	var ids: Array = []
	if not stop_ids.is_empty():
		ids = stop_ids.duplicate()
	else:
		var cur_stop: Dictionary = line.current_stop()
		var cur_id := str(cur_stop.get("id", ""))
		for s: Dictionary in line.stops:
			var sid := str(s.id)
			if line.is_stop_done(sid) or not bool(s.get("playable", true)):
				continue
			var sw = s.get("when", [])
			if sw is Array and not sw.is_empty() and not line.holds(sw):
				continue
			var has_progress: bool = sid == cur_id or bool(line.is_stop_started(sid))
			if not has_progress:
				for st in s.get("steps", []):
					if st is Dictionary and st.has("id") and line.is_step_over(sid, str(st.id)):
						has_progress = true
						break
			if has_progress:
				ids.append(sid)
	var standing: Array = []
	for sid in ids:
		standing.append_array(standing_lines(str(sid)))
	var stop: Dictionary = line.current_stop()
	var step: Dictionary = line.current_step() if not stop.is_empty() else {}
	if on_resume.is_valid():
		on_resume.call(standing, stop, step)
	return standing

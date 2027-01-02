extends RefCounted
## Data-driven line of stops, out-of-order steps, and contextual lessons.
## Conditions and results are plain-word lines answered by the game through `ask` and `perform`.
## Holds no drawing, place names, or key names: texts refer to `{action}` names that the game draws as keys.
##
## Stop entry:
##   id, name, playable (default true), when (optional conditions), open? ([from, to] or {from, to}),
##   then (optional results), beats? ([{at: "start"|"end", after?: step_id, after_lost?: step_id,
##     kind: "scene"|"card"|"paper"|"reward", id, when?, then?, data?, token?, once?}]),
##   steps: [{id, text, help?, action?, playable (default true), requires?, when?, open?,
##     done?, any?, lost?, else?, on?, then?}]
##
## Lesson entry:
##   id, text, after?, at? (["stop/step"] or ["stop"]), when?, now?, while?, done?, secs?, priority?, action?

signal step_entered(stop: Dictionary, step: Dictionary)
## Which alternative actually matched, before results and transient actions disappear.
signal way_matched(key: String, index: int)
signal step_done(stop: Dictionary, step: Dictionary)
signal step_lost(stop: Dictionary, step: Dictionary)
signal stop_started(stop: Dictionary)
signal stop_done(stop: Dictionary)
signal lesson_changed(lesson: Dictionary)
signal noted(text: String)
signal presentation_queued(item: Dictionary)
signal presentation_finished(item: Dictionary)

var stops: Array = []
var lessons: Array = []
var _by_id := {}
var _left_open := {}
var _revisit := ""

## Set by the game: func(words: PackedStringArray) -> bool.
var ask: Callable
## Set by the game: func(words: PackedStringArray) -> void.
var perform: Callable
## Set by the game: func() -> float returning monotonic total hours (e.g. `trip.total_hours`).
var clock: Callable
var hours_per_day := 24.0
## Hours before a window opens at which `is_shut()` turns false so guidance can lead the player in time.
var early_hours := 1.5

var facts := {}
var done_stops := {}
var done_steps := {}
var lost_steps := {}
var known_lessons := {}
var lessons_enabled := true
var pending: Array = []

var lesson := {}
var lesson_age := 0.0
var lesson_over := -1.0
var over_secs := 0.55
var rest_secs := 0.35

var _rest := 0.0
var _did := {}
var _entered_key := ""
var _later: Array = []
var _later_seq := 0
var _queued_tokens := {}
var _finished_tokens := {}
var _started_stops := {}
var _queue_seq := 0


func _init(data := {}) -> void:
	if not data.is_empty():
		configure(data)


func configure(data: Dictionary) -> bool:
	stops = []
	_by_id = {}
	for raw in data.get("stops", []):
		if not raw is Dictionary or not raw.has("id"):
			continue
		var s: Dictionary = raw.duplicate(true)
		s["id"] = str(s.id)
		if not s.has("name"):
			s["name"] = s.id
		if not s.has("playable"):
			s["playable"] = true
		if not (s.get("steps") is Array):
			s["steps"] = []
		stops.append(s)
		_by_id[s.id] = s
	lessons = []
	var order := 0
	for raw in data.get("lessons", []):
		if not raw is Dictionary or not raw.has("id"):
			continue
		var l: Dictionary = raw.duplicate(true)
		l["id"] = str(l.id)
		l["_order"] = order
		order += 1
		lessons.append(l)
	lessons.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa := int(a.get("priority", 0))
		var pb := int(b.get("priority", 0))
		return pa > pb if pa != pb else int(a._order) < int(b._order))
	reset()
	return not stops.is_empty()


func reset() -> void:
	facts = {}
	_left_open = {}
	_revisit = ""
	done_stops = {}
	done_steps = {}
	lost_steps = {}
	known_lessons = {}
	lessons_enabled = true
	pending = []
	_later = []
	_later_seq = 0
	_queued_tokens = {}
	_finished_tokens = {}
	_started_stops = {}
	_queue_seq = 0
	_did = {}
	_entered_key = ""
	_clear_lesson(false)


## Connects this line to a `Trip` instance without creating a second clock.
func bind_trip(trip) -> void:
	if trip == null:
		return
	hours_per_day = maxf(1.0, float(trip.rules.get("clock", {}).get("hours_per_day", 24.0)))
	clock = trip.total_hours


func now_hours() -> float:
	return float(clock.call()) if clock.is_valid() else 0.0


func hour_of_day() -> float:
	if not clock.is_valid():
		return NAN
	return fposmod(now_hours(), maxf(1.0, hours_per_day))


## True when `hour` lies inside half-open `[from, to)`, wrapping cleanly over midnight.
static func hour_in_window(hour: float, from: float, to: float, day_hours := 24.0) -> bool:
	var period := maxf(1.0, day_hours)
	var span := fposmod(to - from, period)
	if is_zero_approx(span):
		return true
	return fposmod(hour - from, period) < span


static func hours_until(hour: float, target: float, day_hours := 24.0) -> float:
	return fposmod(target - hour, maxf(1.0, day_hours))


static func _raw_window(entry: Dictionary) -> Vector2:
	if entry.is_empty() or not entry.has("open"):
		return Vector2(-1.0, -1.0)
	var raw = entry.open
	if raw is Array and raw.size() >= 2:
		return Vector2(float(raw[0]), float(raw[1]))
	if raw is Dictionary and raw.has("from") and raw.has("to"):
		return Vector2(float(raw.from), float(raw.to))
	return Vector2(-1.0, -1.0)


func _entry_open(entry: Dictionary) -> bool:
	if not clock.is_valid():
		return true
	var win := _raw_window(entry)
	if win.x < 0.0:
		return true
	return hour_in_window(hour_of_day(), win.x, win.y, hours_per_day)


## Returns opening-hours status for a stop/step (defaults to current stop and step):
## `{has_window, open, from, to, opens_in, closes_in, shut}`.
func open_window(stop_id := "", step_id := "") -> Dictionary:
	var stop := current_stop() if stop_id == "" else stop_by_id(stop_id)
	var step := {}
	if not stop.is_empty():
		if step_id != "":
			for st in stop.get("steps", []):
				if st is Dictionary and str(st.get("id", "")) == step_id:
					step = st
					break
		elif stop_id == "":
			step = current_step(str(stop.id))
	var wins: Array[Vector2] = []
	var sw := _raw_window(stop)
	if sw.x >= 0.0:
		wins.append(sw)
	var tw := _raw_window(step)
	if tw.x >= 0.0:
		wins.append(tw)
	if wins.is_empty():
		return {"has_window": false, "open": true, "from": 0.0, "to": 0.0, "opens_in": 0.0, "closes_in": 0.0, "shut": false}
	var period := maxf(1.0, hours_per_day)
	if not clock.is_valid():
		return {"has_window": true, "open": true, "from": fposmod(wins[-1].x, period), "to": fposmod(wins[-1].y, period), "opens_in": 0.0, "closes_in": 0.0, "shut": false}
	var h := hour_of_day()
	var all_open := true
	for w in wins:
		if not hour_in_window(h, w.x, w.y, period):
			all_open = false
			break
	if all_open:
		var closes := period
		var close_at := wins[0].y
		var open_from := wins[0].x
		var since := INF
		for w in wins:
			var span := fposmod(w.y - w.x, period)
			var rem := period if is_zero_approx(span) else fposmod(w.y - h, period)
			if rem < closes:
				closes = rem
				close_at = w.y
			var age := fposmod(h - w.x, period)
			if age < since:
				since = age
				open_from = w.x
		return {
			"has_window": true,
			"open": true,
			"from": fposmod(open_from, period),
			"to": fposmod(close_at, period),
			"opens_in": 0.0,
			"closes_in": closes,
			"shut": false,
		}
	var best_wait := INF
	var best_from := wins[-1].x
	var best_to := wins[-1].y
	for cand in wins:
		var start := fposmod(cand.x, period)
		var valid := true
		for w in wins:
			if not hour_in_window(start, w.x, w.y, period):
				valid = false
				break
		if not valid:
			continue
		var wait := hours_until(h, start, period)
		if wait < best_wait:
			best_wait = wait
			best_from = start
			var min_span := period
			for w in wins:
				var span := fposmod(w.y - w.x, period)
				var rem := period if is_zero_approx(span) else fposmod(w.y - start, period)
				if rem < min_span:
					min_span = rem
					best_to = w.y
	return {
		"has_window": true,
		"open": false,
		"from": fposmod(best_from, period),
		"to": fposmod(best_to, period),
		"opens_in": best_wait,
		"closes_in": 0.0,
		"shut": best_wait > early_hours,
	}


func is_open(stop_id := "", step_id := "") -> bool:
	return bool(open_window(stop_id, step_id).open)


func opens_in(stop_id := "", step_id := "") -> float:
	return float(open_window(stop_id, step_id).opens_in)


func is_shut(stop_id := "", step_id := "", lead := -1.0) -> bool:
	var threshold := early_hours if lead < 0.0 else lead
	return opens_in(stop_id, step_id) > threshold


## Records a transient action or event word for the current tick.
func did(word: String) -> void:
	if word != "":
		_did[word] = true


func set_fact(name: String, on := true) -> void:
	if name == "":
		return
	if on:
		facts[name] = true
	else:
		facts.erase(name)


func has_fact(name: String) -> bool:
	return bool(facts.get(name, false))


func stop_by_id(stop_id: String) -> Dictionary:
	return _by_id.get(stop_id, {})


func is_stop_playable(stop_id: String) -> bool:
	var s := stop_by_id(stop_id)
	return not s.is_empty() and bool(s.get("playable", true))


func is_stop_done(stop_id: String) -> bool:
	return bool(done_stops.get(stop_id, false))


func is_stop_started(stop_id: String) -> bool:
	return bool(_started_stops.get(stop_id, false))


func is_step_lost(stop_id: String, step_id: String) -> bool:
	return bool(lost_steps.get(stop_id + "/" + step_id, false))


func is_step_done(stop_id: String, step_id: String) -> bool:
	if is_step_lost(stop_id, step_id):
		return false
	return is_stop_done(stop_id) or bool(done_steps.get(stop_id + "/" + step_id, false))


func is_step_over(stop_id: String, step_id: String) -> bool:
	return is_step_done(stop_id, step_id) or is_step_lost(stop_id, step_id)


func knows_lesson(lesson_id: String) -> bool:
	return bool(known_lessons.get(lesson_id, false))


func set_lessons_enabled(on: bool) -> void:
	lessons_enabled = on
	if not on:
		_clear_lesson(true)


func current_lesson() -> Dictionary:
	return lesson if lessons_enabled else {}


## Returns all steps of `stop_id` that are currently playable and whose `requires` hold.
func active_steps(stop_id: String) -> Array:
	var s := stop_by_id(stop_id)
	if s.is_empty() or not bool(s.get("playable", true)):
		return []
	var out := []
	for st in s.get("steps", []):
		if not st is Dictionary or not st.has("id"):
			continue
		if not bool(st.get("playable", true)):
			continue
		var req = st.get("requires", [])
		if req is Array and not req.is_empty() and not holds(req):
			continue
		out.append(st)
	return out


func _in_guidance(id: String) -> bool:
	return id != "" and _by_id.has(id) and not is_stop_done(id) and not left_open(id)


## Leave a stop out of default guidance without awarding its steps or results.
func leave_open(id: String) -> bool:
	if not _in_guidance(id):
		return false
	_left_open[id] = true
	if _revisit == id:
		_revisit = ""
	_drop_stale_lesson()
	return true


## Guide the player back to this stop before resuming the usual order.
func revisit(id: String) -> bool:
	if not _left_open.erase(id):
		return false
	_revisit = id
	_drop_stale_lesson()
	return true


func left_open(id: String) -> bool:
	return _left_open.has(id)


func _drop_stale_lesson() -> void:
	if not lesson.is_empty() and not _lesson_applies(lesson):
		_clear_lesson()


## Chosen return stop, then the first unfinished stop in guidance, or `{}` if none remain.
func current_stop() -> Dictionary:
	if _revisit != "":
		return stop_by_id(_revisit)
	for s: Dictionary in stops:
		if not is_stop_done(s.id) and not left_open(s.id):
			return s
	return {}


## First undone active step of `stop_id` (or of `current_stop()` if omitted), or `{}`.
func current_step(stop_id := "") -> Dictionary:
	var target_id := stop_id
	if target_id == "":
		var cur := current_stop()
		if cur.is_empty():
			return {}
		target_id = str(cur.id)
	if is_stop_done(target_id):
		return {}
	for st: Dictionary in active_steps(target_id):
		if not is_step_over(target_id, str(st.id)):
			return st
	return {}


func current_step_key() -> String:
	var cur := current_stop()
	if cur.is_empty():
		return ""
	var st := current_step(str(cur.id))
	if st.is_empty():
		return ""
	return "%s/%s" % [str(cur.id), str(st.id)]


func done_stop_count() -> int:
	var n := 0
	for s: Dictionary in stops:
		if is_stop_done(s.id):
			n += 1
	return n


func playable_stop_count() -> int:
	var n := 0
	for s: Dictionary in stops:
		if bool(s.get("playable", true)):
			n += 1
	return n


## Returns true if every condition line in `list` holds. Prefix `!` negates one line.
func holds(list: Array) -> bool:
	for raw in list:
		var line := str(raw).strip_edges()
		if line == "":
			continue
		var negated := line.begins_with("!")
		var body := line.substr(1).strip_edges() if negated else line
		if _one(body) == negated:
			return false
	return true


func _one(line: String) -> bool:
	var words := line.split(" ", false)
	if words.is_empty():
		return true
	match words[0]:
		"done":
			return words.size() >= 2 and is_stop_done(words[1])
		"step":
			if words.size() < 2:
				return false
			var parts := words[1].split("/", false)
			return parts.size() >= 2 and is_step_done(parts[0], parts[1])
		"lost":
			if words.size() < 2:
				return false
			var parts := words[1].split("/", false)
			return parts.size() >= 2 and is_step_lost(parts[0], parts[1])
		"past":
			if words.size() < 2:
				return false
			var parts := words[1].split("/", false)
			return parts.size() >= 2 and is_step_over(parts[0], parts[1])
		"hour":
			if clock.is_valid() and words.size() >= 2:
				var h := hour_of_day()
				var bounds := words[1].split("-", false)
				if bounds.size() >= 2:
					return hour_in_window(h, float(bounds[0]), float(bounds[1]), hours_per_day)
				return floori(h) == int(words[1])
		"doing":
			var cur := current_stop()
			return words.size() >= 2 and not cur.is_empty() and str(cur.id) == words[1]
		"lesson":
			return words.size() >= 2 and knows_lesson(words[1])
		"fact":
			return words.size() >= 2 and has_fact(words[1])
	if has_fact(line) or _did.has(line):
		return true
	if ask.is_valid():
		return bool(ask.call(words))
	return false


## Applies plain-word result lines: `fact`, `unfact`, `complete`, `learn`, `note`,
## `in <hours> [unless <cond>:] <res>`, `drop <target>`, `once k: res`, `if cond: res`, or `perform`.
func apply(list: Array) -> void:
	for raw in list:
		var line := str(raw).strip_edges()
		if line == "":
			continue
		if line.begins_with("once "):
			var colon := line.find(":")
			if colon > 5:
				var key := "once." + line.substr(5, colon - 5).strip_edges()
				if not has_fact(key):
					facts[key] = true
					apply([line.substr(colon + 1).strip_edges()])
			continue
		if line.begins_with("if "):
			var colon := line.find(":")
			if colon > 3:
				var cond := line.substr(3, colon - 3).strip_edges()
				if holds([cond]):
					apply([line.substr(colon + 1).strip_edges()])
			continue
		var words := line.split(" ", false)
		if words.is_empty():
			continue
		match words[0]:
			"fact":
				if words.size() >= 2:
					facts[words[1]] = true
			"unfact":
				if words.size() >= 2:
					facts.erase(words[1])
			"complete":
				if words.size() >= 2:
					complete_stop(words[1])
			"learn":
				if words.size() >= 2:
					known_lessons[words[1]] = true
			"note":
				var msg := line.substr(4).strip_edges()
				if msg != "":
					noted.emit(msg)
			"in":
				if words.size() >= 3:
					var delay := float(words[1])
					var rest := line.substr(line.find(words[1], 2) + words[1].length()).strip_edges()
					var drop_if: Array = []
					if rest.begins_with("unless "):
						var colon := rest.find(":")
						if colon > 7:
							drop_if = [rest.substr(7, colon - 7).strip_edges()]
							rest = rest.substr(colon + 1).strip_edges()
					if rest != "":
						schedule_later(delay, [rest], drop_if, rest)
			"drop":
				var target := line.substr(4).strip_edges()
				if target != "":
					drop_later(target)
			_:
				if perform.is_valid():
					perform.call(words)


## Schedules `results` to run after `delay_hours`. Dropped early if `drop_if` holds or `drop_later` matches.
func schedule_later(delay_hours: float, results: Array, drop_if: Array = [], id := "") -> void:
	if results.is_empty():
		return
	var lines: Array = []
	for r in results:
		var s := str(r).strip_edges()
		if s != "":
			lines.append(s)
	if lines.is_empty():
		return
	var tag := id if id != "" else str(lines[0])
	_later.append({
		"at": now_hours() + maxf(0.0, delay_hours),
		"then": lines,
		"drop_if": drop_if.duplicate(true),
		"id": tag,
		"order": _later_seq,
	})
	_later_seq += 1


func drop_later(target: String) -> int:
	if target == "":
		return 0
	var kept: Array = []
	var dropped := 0
	for entry: Dictionary in _later:
		if str(entry.get("id", "")) == target or target in entry.get("then", []):
			dropped += 1
		else:
			kept.append(entry)
	_later = kept
	return dropped


func pending_later() -> Array:
	return _later.duplicate(true)


## Hours until the earliest pending delayed consequence matching `target`, or -1 if none.
func time_left(target: String) -> float:
	if target == "":
		return -1.0
	var best := INF
	var now := now_hours()
	for entry: Dictionary in _later:
		if str(entry.get("id", "")) == target or target in entry.get("then", []):
			best = minf(best, maxf(0.0, float(entry.at) - now))
	return -1.0 if best == INF else best


func _prune_later() -> void:
	if _later.is_empty():
		return
	var kept: Array = []
	for entry: Dictionary in _later:
		var cond: Array = entry.get("drop_if", [])
		if not cond.is_empty() and holds(cond):
			continue
		kept.append(entry)
	_later = kept


## Drops consequences whose `drop_if` holds, then executes any due consequences in chronological order.
func run_later() -> int:
	_prune_later()
	if _later.is_empty() or not clock.is_valid():
		return 0
	var ran := 0
	while true:
		_prune_later()
		var now := now_hours()
		var best_idx := -1
		for i in _later.size():
			var e: Dictionary = _later[i]
			if float(e.at) > now:
				continue
			if best_idx < 0:
				best_idx = i
			else:
				var b: Dictionary = _later[best_idx]
				if float(e.at) < float(b.at) or (is_equal_approx(float(e.at), float(b.at)) and int(e.order) < int(b.order)):
					best_idx = i
		if best_idx < 0:
			break
		var due: Dictionary = _later[best_idx]
		_later.remove_at(best_idx)
		apply(due.get("then", []))
		ran += 1
	return ran


## True while a blocking presentation (scene, card, paper, reward) is waiting for `finish(token)`.
func blocked() -> bool:
	return not pending.is_empty()


## The front blocking presentation, or `{}` when the game is free.
func presentation() -> Dictionary:
	return {} if pending.is_empty() else pending.front().duplicate(true)


func has_queued(token: String) -> bool:
	return bool(_queued_tokens.get(token, false))


func has_finished(token: String) -> bool:
	return bool(_finished_tokens.get(token, false))


## Queues a blocking presentation item (`scene`, `card`, `paper`, `reward`, ...).
## Returns its token, or `""` when `once` (default true) already queued that token.
func enqueue(kind: String, id: String, opts := {}) -> String:
	var once := bool(opts.get("once", true))
	var token := str(opts.get("token", ""))
	var base := token if token != "" else "%s:%s" % [kind, id]
	if once:
		token = base
		if _token_used(token):
			return ""
	else:
		# A previous skip must never finish a new occurrence, even after loading
		# an older save with only finished tokens and an empty queue.
		while token == "" or _token_used(token):
			token = "%s#%d" % [base, _queue_seq]
			_queue_seq += 1
	_queued_tokens[token] = true
	var item := {
		"kind": kind,
		"id": id,
		"token": token,
		"stop": str(opts.get("stop", "")),
		"step": str(opts.get("step", "")),
		"then": (opts.get("then", []) as Array).duplicate(true) if opts.get("then") is Array else [],
		"data": (opts.get("data", {}) as Dictionary).duplicate(true) if opts.get("data") is Dictionary else {},
	}
	pending.append(item)
	presentation_queued.emit(item.duplicate(true))
	return token


func _token_used(token: String) -> bool:
	return has_queued(token) or has_finished(token) or pending.any(func(ev): return ev.token == token)


## Ends the front blocking presentation when `token` matches, applying its `then` results exactly once.
func finish(token: String) -> bool:
	if token == "" or pending.is_empty() or str(pending.front().get("token", "")) != token:
		return false
	var ev: Dictionary = pending.pop_front()
	if not _finished_tokens.has(token):
		_finished_tokens[token] = true
		apply(ev.get("then", []))
		presentation_finished.emit(ev.duplicate(true))
	return true


func _queue_beats(stop: Dictionary, trigger: String, step_id := "") -> void:
	var beats = stop.get("beats", [])
	if not beats is Array or beats.is_empty():
		return
	var sid := str(stop.id)
	for i in beats.size():
		var b = beats[i]
		if not b is Dictionary:
			continue
		var matched := false
		if trigger == "start" or trigger == "end":
			matched = str(b.get("at", "")) == trigger
		elif trigger == "after":
			matched = str(b.get("after", "")) == step_id
		elif trigger == "after_lost":
			matched = str(b.get("after_lost", "")) == step_id
		if not matched:
			continue
		var when_list = b.get("when", [])
		if when_list is Array and not when_list.is_empty() and not holds(when_list):
			continue
		var kind := str(b.get("kind", "scene"))
		var bid := str(b.get("id", "%s/%d" % [sid, i]))
		var opts := {
			"stop": sid,
			"step": step_id,
			"once": bool(b.get("once", true)),
			"then": b.get("then", []),
			"data": b.get("data", {}),
		}
		if b.has("token"):
			opts["token"] = str(b.token)
		enqueue(kind, bid, opts)


func _maybe_start_current() -> void:
	var cur := current_stop()
	if cur.is_empty() or not bool(cur.get("playable", true)):
		return
	var sid := str(cur.id)
	if _started_stops.has(sid):
		return
	var sw = cur.get("when", [])
	if sw is Array and not sw.is_empty() and not holds(sw):
		return
	_started_stops[sid] = true
	_queue_beats(cur, "start")
	stop_started.emit(cur)


func _matched_way(st: Dictionary) -> int:
	var index := 0
	if st.has("done") and st.done is Array and not st.done.is_empty():
		if holds(st.done):
			return index
		index += 1
	if st.has("any") and st.any is Array:
		for way in st.any:
			if way is Array and not way.is_empty():
				if holds(way):
					return index
				index += 1
	return -1


func _step_lost(st: Dictionary) -> bool:
	return st.has("lost") and st.lost is Array and not st.lost.is_empty() and holds(st.lost)


## Marks a single step done immediately and finishes its stop if all active steps are over.
func complete_step(stop_id: String, step_id: String) -> bool:
	var s := stop_by_id(stop_id)
	if s.is_empty() or is_step_over(stop_id, step_id):
		return false
	var found := {}
	for st in s.get("steps", []):
		if st is Dictionary and str(st.get("id", "")) == step_id:
			found = st
			break
	if found.is_empty():
		return false
	done_steps[stop_id + "/" + step_id] = true
	apply(found.get("then", []))
	_queue_beats(s, "after", step_id)
	step_done.emit(s, found)
	_check_stop_finished(s)
	return true


## Marks a single step lost, applies its `else` results, and finishes its stop if no active steps remain.
func lose_step(stop_id: String, step_id: String) -> bool:
	var s := stop_by_id(stop_id)
	if s.is_empty() or is_step_over(stop_id, step_id):
		return false
	var found := {}
	for st in s.get("steps", []):
		if st is Dictionary and str(st.get("id", "")) == step_id:
			found = st
			break
	if found.is_empty():
		return false
	lost_steps[stop_id + "/" + step_id] = true
	apply(found.get("else", []))
	_queue_beats(s, "after_lost", step_id)
	step_lost.emit(s, found)
	_check_stop_finished(s)
	return true


func _mark_done(id: String) -> void:
	done_stops[id] = true
	_left_open.erase(id)
	if _revisit == id:
		_revisit = ""


## Marks a stop done, for example when already earned in an older save.
func complete_stop(stop_id: String, emit := true) -> bool:
	var s := stop_by_id(stop_id)
	if s.is_empty() or is_stop_done(stop_id):
		return false
	_mark_done(stop_id)
	for st in s.get("steps", []):
		if st is Dictionary and st.has("id"):
			var key := stop_id + "/" + str(st.id)
			if not bool(lost_steps.get(key, false)):
				done_steps[key] = true
	if emit:
		apply(s.get("then", []))
		_queue_beats(s, "end")
		stop_done.emit(s)
	return true


func _check_stop_finished(s: Dictionary) -> bool:
	if is_stop_done(s.id):
		return false
	var active := active_steps(s.id)
	if active.is_empty():
		return false
	for st: Dictionary in active:
		if not is_step_over(s.id, str(st.id)):
			return false
	_mark_done(s.id)
	apply(s.get("then", []))
	_queue_beats(s, "end")
	stop_done.emit(s)
	return true


## Evaluates delayed consequences, every playable undone stop and its active steps in any order of arrival.
## Pauses progression while a blocking presentation is waiting for `finish(token)`.
func look() -> void:
	if blocked():
		return
	run_later()
	if blocked():
		return
	_maybe_start_current()
	if blocked():
		return
	for _pass in 8:
		var progressed := false
		for s: Dictionary in stops:
			if blocked():
				break
			if is_stop_done(s.id) or not bool(s.get("playable", true)):
				continue
			var sw = s.get("when", [])
			if sw is Array and not sw.is_empty() and not holds(sw):
				continue
			var stop_open := _entry_open(s)
			var active := active_steps(s.id)
			if active.is_empty():
				continue
			for st: Dictionary in active:
				if blocked():
					break
				var sid := str(st.id)
				var key := str(s.id) + "/" + sid
				if is_step_over(s.id, sid):
					continue
				var st_when = st.get("when", [])
				if st_when is Array and not st_when.is_empty() and not holds(st_when):
					continue
				var way := _matched_way(st) if stop_open and _entry_open(st) else -1
				if way >= 0:
					done_steps[key] = true
					way_matched.emit(key, way)
					progressed = true
					apply(st.get("then", []))
					_queue_beats(s, "after", sid)
					step_done.emit(s, st)
				elif _step_lost(st):
					lost_steps[key] = true
					progressed = true
					apply(st.get("else", []))
					_queue_beats(s, "after_lost", sid)
					step_lost.emit(s, st)
			if _check_stop_finished(s):
				progressed = true
			if blocked():
				break
			if is_stop_done(s.id):
				# The next stop can already meet its last condition in this pass.
				_maybe_start_current()
		if blocked():
			return
		if run_later() > 0:
			progressed = true
		if blocked():
			return
		if not progressed:
			break
	_maybe_start_current()
	if blocked():
		return
	var cur_stop := current_stop()
	var cur_ready := not cur_stop.is_empty() and holds(cur_stop.get("when", []))
	var cur_step := current_step() if cur_ready else {}
	var next_key := ("%s/%s" % [str(cur_stop.id), str(cur_step.id)]) if not cur_step.is_empty() else ""
	if next_key != "" and next_key != _entered_key:
		_entered_key = next_key
		apply(cur_step.get("on", []))
		step_entered.emit(cur_stop, cur_step)
	elif next_key == "" and current_step().is_empty():
		# A stop that is only waiting keeps its step begun, so `on` is never applied twice.
		_entered_key = ""


## Advances stop/step checks and lesson lifecycle, then clears transient `did()` words.
func tick(dt: float) -> void:
	if blocked():
		_did.clear()
		return
	look()
	if not blocked():
		_step_lessons(maxf(0.0, dt))
	_did.clear()


func _lesson_done(r: Dictionary) -> bool:
	var list = r.get("done", [])
	if not list is Array:
		return false
	for item in list:
		if item is Array:
			if not item.is_empty() and holds(item):
				return true
		elif holds([str(item)]):
			return true
	return false


func _lesson_applies(r: Dictionary) -> bool:
	var at_list = r.get("at", [])
	if at_list is Array and not at_list.is_empty():
		var cur_stop := current_stop()
		var stop_id := str(cur_stop.id) if not cur_stop.is_empty() else ""
		var step_key := current_step_key()
		var matched := false
		for entry in at_list:
			var s := str(entry)
			if s == step_key or (stop_id != "" and s == stop_id):
				matched = true
				break
		if not matched:
			return false
	var when_list = r.get("when", [])
	if when_list is Array and not when_list.is_empty() and not holds(when_list):
		return false
	return true


func _clear_lesson(emit := true) -> void:
	var had := not lesson.is_empty()
	lesson = {}
	lesson_age = 0.0
	lesson_over = -1.0
	_rest = 0.0
	if emit and had:
		lesson_changed.emit({})


func _step_lessons(dt: float) -> void:
	if not lessons_enabled:
		if not lesson.is_empty():
			_clear_lesson(true)
		return
	if not lesson.is_empty() and lesson_over < 0.0 and _lesson_done(lesson):
		known_lessons[str(lesson.id)] = true
		if over_secs > 0.0:
			lesson_over = over_secs
		else:
			_clear_lesson(true)
			_rest = rest_secs
	if not lesson.is_empty():
		lesson_age += dt
		if lesson_over >= 0.0:
			lesson_over -= dt
			if lesson_over <= 0.0:
				_clear_lesson(true)
				_rest = rest_secs
		elif not _lesson_applies(lesson):
			_clear_lesson(true)
		elif bool(lesson.get("while", false)) and not holds(lesson.get("now", [])):
			_clear_lesson(true)
		elif float(lesson.get("secs", 0.0)) > 0.0 and lesson_age >= float(lesson.secs):
			known_lessons[str(lesson.id)] = true
			_clear_lesson(true)
			_rest = rest_secs
	_rest = maxf(0.0, _rest - dt)
	_next_lesson()


func _next_lesson() -> void:
	for r: Dictionary in lessons:
		var pri := int(r.get("priority", 0))
		if not lesson.is_empty() and pri <= int(lesson.get("priority", 0)):
			break
		if _rest > 0.0 and pri <= 0:
			break
		var rid := str(r.id)
		if knows_lesson(rid):
			continue
		var after_id := str(r.get("after", ""))
		if after_id != "" and not knows_lesson(after_id):
			continue
		if not _lesson_applies(r) or not holds(r.get("now", [])):
			continue
		if _lesson_done(r):
			known_lessons[rid] = true
			continue
		lesson = r
		lesson_age = 0.0
		lesson_over = -1.0
		_rest = 0.0
		lesson_changed.emit(r)
		return


## Replaces `{action}` placeholders using the caller's resolver (`func(action_id: String) -> String`).
static func format_actions(text: String, resolver: Callable) -> String:
	if text == "" or not text.contains("{") or not resolver.is_valid():
		return text
	var out := ""
	var i := 0
	var n := text.length()
	while i < n:
		var open := text.find("{", i)
		if open < 0:
			out += text.substr(i)
			break
		var close := text.find("}", open + 1)
		if close < 0:
			out += text.substr(i)
			break
		out += text.substr(i, open - i)
		var token := text.substr(open + 1, close - open - 1).strip_edges()
		var rep := str(resolver.call(token))
		out += rep if rep != "" else token
		i = close + 1
	return out


func snapshot() -> Dictionary:
	return {
		"facts": facts.duplicate(true),
		"done_stops": done_stops.duplicate(true),
		"left_open": _left_open.duplicate(),
		"revisit": _revisit,
		"done_steps": done_steps.duplicate(true),
		"lost_steps": lost_steps.duplicate(true),
		"known_lessons": known_lessons.duplicate(true),
		"lessons_enabled": lessons_enabled,
		"later": _later.duplicate(true),
		"pending": pending.duplicate(true),
		"queue_seq": _queue_seq,
		"queued_tokens": _queued_tokens.duplicate(true),
		"finished_tokens": _finished_tokens.duplicate(true),
		"started_stops": _started_stops.duplicate(true),
		"entered_key": _entered_key,
	}


func restore(from: Dictionary) -> void:
	if from.is_empty():
		return
	# Fields absent from an older slot belong to a fresh line, never the last slot.
	reset()
	if from.get("facts") is Dictionary:
		facts = from.facts.duplicate(true)
	if from.get("done_stops") is Dictionary:
		for k in from.done_stops:
			if bool(from.done_stops[k]):
				done_stops[str(k)] = true
	if from.get("left_open") is Dictionary:
		for k in from.left_open:
			if k is String and from.left_open[k] is bool and from.left_open[k]:
				leave_open(k)
	var chosen = from.get("revisit", "")
	if chosen is String and _in_guidance(chosen):
		_revisit = chosen
	if from.get("done_steps") is Dictionary:
		for k in from.done_steps:
			if bool(from.done_steps[k]):
				done_steps[str(k)] = true
	if from.get("lost_steps") is Dictionary:
		for k in from.lost_steps:
			if bool(from.lost_steps[k]):
				lost_steps[str(k)] = true
	if from.get("known_lessons") is Dictionary:
		for k in from.known_lessons:
			if bool(from.known_lessons[k]):
				known_lessons[str(k)] = true
	if from.has("lessons_enabled"):
		lessons_enabled = bool(from.lessons_enabled)
	if from.get("later") is Array:
		for raw in from.later:
			if not raw is Dictionary or not (raw.get("then") is Array):
				continue
			if not (raw.get("at") is int or raw.get("at") is float) or not is_finite(raw.at): continue
			var order := int(raw.order) if raw.get("order") is int or raw.get("order") is float else _later_seq
			_later.append({
				"at": float(raw.at),
				"then": (raw.then as Array).duplicate(true),
				"drop_if": (raw.get("drop_if", []) as Array).duplicate(true) if raw.get("drop_if") is Array else [],
				"id": str(raw.get("id", "")),
				"order": order,
			})
			_later_seq = maxi(_later_seq, order + 1)
	if from.get("queue_seq") is int or from.get("queue_seq") is float:
		_queue_seq = int(from.queue_seq)
	if from.get("pending") is Array:
		for raw in from.pending:
			if not raw is Dictionary or not raw.get("token") is String or raw.token == "":
				continue
			var tok := str(raw.token)
			var hash_at := tok.rfind("#")
			if hash_at >= 0:
				_queue_seq = maxi(_queue_seq, int(tok.substr(hash_at + 1)) + 1)
			pending.append({
				"kind": str(raw.get("kind", "scene")),
				"id": str(raw.get("id", "")),
				"token": tok,
				"stop": str(raw.get("stop", "")),
				"step": str(raw.get("step", "")),
				"then": (raw.get("then", []) as Array).duplicate(true) if raw.get("then") is Array else [],
				"data": (raw.get("data", {}) as Dictionary).duplicate(true) if raw.get("data") is Dictionary else {},
			})
	if from.get("queued_tokens") is Dictionary:
		for k in from.queued_tokens:
			if bool(from.queued_tokens[k]):
				_queued_tokens[str(k)] = true
	if from.get("finished_tokens") is Dictionary:
		for k in from.finished_tokens:
			if bool(from.finished_tokens[k]):
				_finished_tokens[str(k)] = true
	if from.get("started_stops") is Dictionary:
		for k in from.started_stops:
			if bool(from.started_stops[k]):
				_started_stops[str(k)] = true
	else:
		# Older saves had no `started_stops`: treat stops with progress as already started.
		for s: Dictionary in stops:
			if is_stop_done(s.id):
				_started_stops[s.id] = true
				continue
			for st in s.get("steps", []):
				if st is Dictionary and st.has("id") and is_step_over(s.id, str(st.id)):
					_started_stops[s.id] = true
					break
	# Keep stop completion consistent if all active steps of a stop were already saved done.
	for s: Dictionary in stops:
		if is_stop_done(s.id):
			for st in s.get("steps", []):
				if st is Dictionary and st.has("id"):
					var key := str(s.id) + "/" + str(st.id)
					if not bool(lost_steps.get(key, false)):
						done_steps[key] = true
	_entered_key = str(from.entered_key) if from.has("entered_key") else current_step_key()

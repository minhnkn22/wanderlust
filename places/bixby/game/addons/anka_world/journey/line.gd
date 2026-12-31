extends RefCounted
## Data-driven line of stops, out-of-order steps, and contextual lessons.
## Conditions and results are plain-word lines answered by the game through `ask` and `perform`.
## Holds no drawing, place names, or key names: texts refer to `{action}` names that the game draws as keys.
##
## Stop entry:
##   id, name, playable (default true), when (optional conditions), then (optional results),
##   steps: [{id, text, help?, action?, playable (default true), requires?, when?, done?, any?, on?, then?}]
##
## Lesson entry:
##   id, text, after?, at? (["stop/step"] or ["stop"]), when?, now?, while?, done?, secs?, priority?, action?

signal step_entered(stop: Dictionary, step: Dictionary)
signal step_done(stop: Dictionary, step: Dictionary)
signal stop_done(stop: Dictionary)
signal lesson_changed(lesson: Dictionary)
signal noted(text: String)

var stops: Array = []
var lessons: Array = []
var _by_id := {}
var _left_open := {}
var _revisit := ""

## Set by the game: func(words: PackedStringArray) -> bool.
var ask: Callable
## Set by the game: func(words: PackedStringArray) -> void.
var perform: Callable

var facts := {}
var done_stops := {}
var done_steps := {}
var known_lessons := {}
var lessons_enabled := true

var lesson := {}
var lesson_age := 0.0
var lesson_over := -1.0
var over_secs := 0.55
var rest_secs := 0.35

var _rest := 0.0
var _did := {}
var _entered_key := ""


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
	known_lessons = {}
	lessons_enabled = true
	_did = {}
	_entered_key = ""
	_clear_lesson(false)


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


func is_step_done(stop_id: String, step_id: String) -> bool:
	return is_stop_done(stop_id) or bool(done_steps.get(stop_id + "/" + step_id, false))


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
		if not is_step_done(target_id, str(st.id)):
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


## Applies plain-word result lines: `fact`, `unfact`, `complete`, `learn`, `note`, `once k: res`, `if cond: res`, or `perform`.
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
			_:
				if perform.is_valid():
					perform.call(words)


func _step_met(st: Dictionary) -> bool:
	if st.has("done") and st.done is Array and not st.done.is_empty():
		if holds(st.done):
			return true
	if st.has("any") and st.any is Array:
		for way in st.any:
			if way is Array and not way.is_empty() and holds(way):
				return true
	return false


## Marks a single step done immediately and finishes its stop if all active steps are done.
func complete_step(stop_id: String, step_id: String) -> bool:
	var s := stop_by_id(stop_id)
	if s.is_empty() or is_step_done(stop_id, step_id):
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
	step_done.emit(s, found)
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
			done_steps[stop_id + "/" + str(st.id)] = true
	if emit:
		apply(s.get("then", []))
		stop_done.emit(s)
	return true


func _check_stop_finished(s: Dictionary) -> bool:
	if is_stop_done(s.id):
		return false
	var active := active_steps(s.id)
	if active.is_empty():
		return false
	for st: Dictionary in active:
		if not bool(done_steps.get(s.id + "/" + str(st.id), false)):
			return false
	_mark_done(s.id)
	apply(s.get("then", []))
	stop_done.emit(s)
	return true


## Evaluates every playable undone stop and its active steps in any order of arrival.
func look() -> void:
	for _pass in 8:
		var progressed := false
		for s: Dictionary in stops:
			if is_stop_done(s.id) or not bool(s.get("playable", true)):
				continue
			var sw = s.get("when", [])
			if sw is Array and not sw.is_empty() and not holds(sw):
				continue
			var active := active_steps(s.id)
			if active.is_empty():
				continue
			for st: Dictionary in active:
				var sid := str(st.id)
				var key := str(s.id) + "/" + sid
				if bool(done_steps.get(key, false)):
					continue
				var st_when = st.get("when", [])
				if st_when is Array and not st_when.is_empty() and not holds(st_when):
					continue
				if _step_met(st):
					done_steps[key] = true
					progressed = true
					apply(st.get("then", []))
					step_done.emit(s, st)
			if _check_stop_finished(s):
				progressed = true
		if not progressed:
			break
	var cur_stop := current_stop()
	var cur_step := current_step()
	var next_key := ("%s/%s" % [str(cur_stop.id), str(cur_step.id)]) if not cur_step.is_empty() else ""
	if next_key != "" and next_key != _entered_key:
		_entered_key = next_key
		apply(cur_step.get("on", []))
		step_entered.emit(cur_stop, cur_step)
	elif next_key == "":
		_entered_key = ""


## Advances stop/step checks and lesson lifecycle, then clears transient `did()` words.
func tick(dt: float) -> void:
	look()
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
		"known_lessons": known_lessons.duplicate(true),
		"lessons_enabled": lessons_enabled,
	}


func restore(from: Dictionary) -> void:
	if from.is_empty():
		return
	_did.clear()
	_entered_key = ""
	_clear_lesson(false)
	if from.get("facts") is Dictionary:
		facts = from.facts.duplicate(true)
	if from.get("done_stops") is Dictionary:
		done_stops = {}
		for k in from.done_stops:
			if bool(from.done_stops[k]):
				done_stops[str(k)] = true
	_left_open = {}
	_revisit = ""
	if from.get("left_open") is Dictionary:
		for k in from.left_open:
			if k is String and from.left_open[k] is bool and from.left_open[k]:
				leave_open(k)
	var chosen = from.get("revisit", "")
	if chosen is String and _in_guidance(chosen):
		_revisit = chosen
	if from.get("done_steps") is Dictionary:
		done_steps = {}
		for k in from.done_steps:
			if bool(from.done_steps[k]):
				done_steps[str(k)] = true
	if from.get("known_lessons") is Dictionary:
		known_lessons = {}
		for k in from.known_lessons:
			if bool(from.known_lessons[k]):
				known_lessons[str(k)] = true
	if from.has("lessons_enabled"):
		lessons_enabled = bool(from.lessons_enabled)
	# Keep stop completion consistent if all active steps of a stop were already saved done.
	for s: Dictionary in stops:
		if is_stop_done(s.id):
			for st in s.get("steps", []):
				if st is Dictionary and st.has("id"):
					done_steps[s.id + "/" + str(st.id)] = true
	_entered_key = current_step_key()

extends RefCounted
## One relationship (and `Circle` for a cast of them). Caller owns the saved state dictionary;
## older saves without new keys load cleanly. Holds no game names, places, or prose.

var _rules: Dictionary
var _state: Dictionary


func _init(rules: Dictionary = {}, state: Dictionary = {}) -> void:
	_rules = rules
	_state = state


func _reason_limit() -> int:
	return maxi(0, int(_rules.get("reason_limit", 12)))


func _record(scale: String, by: int, to: int, reason: String, at: float) -> void:
	var cap := _reason_limit()
	if cap <= 0 or by == 0:
		return
	var log: Array = _state.get_or_add("reasons", [])
	var row := {"scale": scale, "by": by, "to": to, "reason": reason}
	if is_finite(at):
		row["at"] = at
	log.append(row)
	while log.size() > cap:
		log.pop_front()


func raw_bond() -> int:
	return int(_state.get("bond", 0))


func move(by: int, reason := "", at := NAN) -> void:
	var before := raw_bond()
	var after := clampi(before + by, int(_rules.get("min", -10)), int(_rules.get("max", 10)))
	_state["bond"] = after
	_record("bond", after - before, after, reason, at)


func chapter() -> int:
	return int(_state.get("chapter", 0))


func _holds_ok(conds: Variant, holds: Callable) -> bool:
	if not (conds is Array) or conds.is_empty():
		return true
	return holds.is_valid() and bool(holds.call(conds))


func bond(holds := Callable()) -> int:
	var raw := raw_bond()
	var uncap: Variant = _rules.get("uncap_when", [])
	if uncap is Array and not uncap.is_empty() and _holds_ok(uncap, holds):
		return raw
	var caps: Array = _rules.get("caps", [])
	return mini(raw, int(caps[chapter()])) if chapter() < caps.size() else raw


## Multiple feelings on named scales (e.g. trust, warmth, fear) defined under `rules.scales`.
func _scale_rule(scale: String) -> Dictionary:
	var all: Variant = _rules.get("scales", {})
	return all[scale] if all is Dictionary and all.has(scale) and all[scale] is Dictionary else {}


func feeling(scale: String, holds := Callable()) -> int:
	if scale == "bond":
		return bond(holds)
	var saved: Variant = _state.get("scales", {})
	if saved is Dictionary and saved.has(scale):
		return int(saved[scale])
	return int(_scale_rule(scale).get("start", 0))


func feelings(holds := Callable()) -> Dictionary:
	var out := {"bond": bond(holds)}
	var defs: Variant = _rules.get("scales", {})
	if defs is Dictionary:
		for k in defs:
			var name := str(k)
			out[name] = feeling(name, holds)
	var saved: Variant = _state.get("scales", {})
	if saved is Dictionary:
		for k in saved:
			var name := str(k)
			if not out.has(name):
				out[name] = int(saved[k])
	return out


func shift(scale: String, by: int, reason := "", at := NAN) -> int:
	if scale == "bond":
		move(by, reason, at)
		return raw_bond()
	var rule := _scale_rule(scale)
	var lo := int(rule.get("min", -10))
	var hi := int(rule.get("max", 10))
	var before := feeling(scale)
	var after := clampi(before + by, lo, hi)
	var box: Dictionary = _state.get_or_add("scales", {})
	box[scale] = after
	_record(scale, after - before, after, reason, at)
	return after


func reasons(limit := -1, scale := "") -> Array:
	var log: Variant = _state.get("reasons", [])
	if not (log is Array) or log.is_empty():
		return []
	var out: Array = []
	for row in log:
		if row is Dictionary and (scale == "" or str(row.get("scale", "")) == scale):
			out.append(row.duplicate(true))
	if limit > 0 and out.size() > limit:
		out = out.slice(out.size() - limit)
	return out


func last_reason(scale := "") -> Dictionary:
	var list := reasons(1, scale)
	return {} if list.is_empty() else list[-1]


## Named standing steps from `rules.steps`:
##   [{"id": "gone", "override": true, "when": ["dead"]},
##    {"id": "wary", "from": -5}, {"id": "knows", "from": 0}, {"id": "close", "from": 6}]
func step(holds := Callable()) -> Dictionary:
	var rows: Variant = _rules.get("steps", [])
	if not (rows is Array) or rows.is_empty():
		return {}
	# First matching override step wins (e.g. dead, married, estranged).
	for raw in rows:
		if not (raw is Dictionary) or not bool(raw.get("override", false)):
			continue
		if _step_matches(raw, holds):
			return raw.duplicate(true)
	# Otherwise the last matching threshold step wins.
	var best: Dictionary = {}
	for raw in rows:
		if not (raw is Dictionary) or bool(raw.get("override", false)):
			continue
		if _step_matches(raw, holds):
			best = raw
	return best.duplicate(true) if not best.is_empty() else {}


func step_id(holds := Callable()) -> String:
	return str(step(holds).get("id", ""))


func _step_matches(row: Dictionary, holds: Callable) -> bool:
	var scale := str(row.get("scale", "bond"))
	var val := feeling(scale, holds)
	if row.has("from") and val < int(row.from):
		return false
	if row.has("through") and val > int(row.through):
		return false
	if row.has("chapter") and chapter() < int(row.chapter):
		return false
	if row.has("when") and not _holds_ok(row.when, holds):
		return false
	return true


func _chapter_spec(index: int) -> Dictionary:
	var path: Array = _rules.get("chapters", [])
	if index < 0 or index >= path.size():
		return {}
	var item: Variant = path[index]
	return item if item is Dictionary else {"id": str(item)}


func _after_ok(after_raw: Variant, holds: Callable) -> bool:
	var text := str(after_raw).strip_edges()
	if text == "":
		return true
	if not holds.is_valid():
		return false
	if text.contains(" "):
		return bool(holds.call([text]))
	return bool(holds.call(["done " + text])) or bool(holds.call([text]))


## Progress counts distinct milestones reached, never repeat completions.
func _ready(last: Dictionary, day: int, progress: int, days: int, advance: bool, holds := Callable()) -> bool:
	if last.is_empty():
		return true
	var gap := day - int(last.day)
	if gap < maxi(days, int(advance)):
		return false
	if not advance or progress > int(last.progress):
		return true
	var post_when: Variant = _rules.get("post_story_when", [])
	if post_when is Array and not post_when.is_empty() and _holds_ok(post_when, holds):
		return gap >= maxi(1, int(_rules.get("post_story_days", 2)))
	return false


func visit(event: String, day: int, progress: int, opts := {}) -> bool:
	var path: Array = _rules.get("chapters", [])
	var index := chapter()
	if index >= path.size():
		return false
	var spec := _chapter_spec(index)
	var holds: Callable = opts.get("holds", Callable()) if opts is Dictionary else Callable()
	if event != str(spec.get("id", "")):
		return false
	var min_bond := int(spec.get("min_bond", 0))
	if bond(holds) < min_bond:
		return false
	if spec.has("after") and not _after_ok(spec.after, holds):
		return false
	if spec.has("when") and not _holds_ok(spec.when, holds):
		return false
	var req_days := int(spec.get("days", 1))
	var req_prog := bool(spec.get("progress", true))
	if not _ready(_state.get("visit", {}), day, progress, req_days, req_prog, holds):
		return false
	_state["chapter"] = index + 1
	_state["visit"] = {"day": day, "progress": progress}
	var at := float(opts.get("hours", opts.get("at", NAN))) if opts is Dictionary else NAN
	var reason := str(opts.get("reason", "visit:" + event)) if opts is Dictionary else "visit:" + event
	if spec.has("floor") and raw_bond() < int(spec.floor):
		move(int(spec.floor) - raw_bond(), reason, at)
	var gain := int(spec.get("gain", 0))
	if gain != 0:
		move(gain, reason, at)
	return true


## Returns a token dictionary explaining what brings the next step, for UI display without hardcoded prose.
## Kinds: `blocked`, `amends`, `story`, `bond`, `wait`, `visit`, `milestone`, `grow`, `max`.
func next_step(day: int, progress: int, holds := Callable()) -> Dictionary:
	# 1. Explicit blocking rules (e.g. dead, estranged, angry).
	var blocks: Variant = _rules.get("blocks", [])
	if blocks is Array:
		for raw in blocks:
			if raw is Dictionary and _holds_ok(raw.get("when", []), holds):
				return {"kind": "blocked", "id": str(raw.get("id", ""))}
	# 2. Negative standing always asks for amends first.
	var cur_bond := bond(holds)
	if cur_bond < 0:
		return {"kind": "amends", "bond": cur_bond, "need": 0}
	# 3. Check the next chapter visit, if any remain.
	var path: Array = _rules.get("chapters", [])
	var idx := chapter()
	if idx < path.size():
		var spec := _chapter_spec(idx)
		var ev_id := str(spec.get("id", ""))
		if spec.has("after") and not _after_ok(spec.after, holds):
			return {"kind": "story", "event": ev_id, "chapter": idx, "after": str(spec.after)}
		if spec.has("when") and not _holds_ok(spec.when, holds):
			return {"kind": "story", "event": ev_id, "chapter": idx, "when": (spec.when as Array).duplicate(true)}
		var min_b := int(spec.get("min_bond", 0))
		if cur_bond < min_b:
			return {"kind": "bond", "event": ev_id, "chapter": idx, "bond": cur_bond, "need": min_b, "missing": min_b - cur_bond}
		var req_days := int(spec.get("days", 1))
		var req_prog := bool(spec.get("progress", true))
		var last: Dictionary = _state.get("visit", {})
		if not _ready(last, day, progress, req_days, req_prog, holds):
			var min_gap := maxi(req_days, int(req_prog))
			var days_left := maxi(0, int(last.day) + min_gap - day)
			var need_prog := req_prog and progress <= int(last.progress)
			return {
				"kind": "wait",
				"event": ev_id,
				"chapter": idx,
				"days_left": days_left,
				"need_progress": need_prog,
			}
		var out := {"kind": "visit", "event": ev_id, "chapter": idx}
		if spec.has("topic"):
			out["topic"] = spec.topic
		return out
	# 4. Optional post-chapter milestones (e.g. invitation, proposal, promotion).
	var milestones: Variant = _rules.get("milestones", [])
	if milestones is Array:
		for raw in milestones:
			if not (raw is Dictionary):
				continue
			if raw.has("done_when") and _holds_ok(raw.done_when, holds):
				continue
			var missing: Array = []
			var m_ch := int(raw.get("chapter", 0))
			if idx < m_ch:
				missing.append("chapter")
			var m_bond := int(raw.get("min_bond", 0))
			if cur_bond < m_bond:
				missing.append("bond")
			if raw.has("when") and not _holds_ok(raw.when, holds):
				missing.append("when")
			if bool(raw.get("after_visit", false)):
				var last_v: Dictionary = _state.get("visit", {})
				if not _ready(last_v, day, progress, 1, true, holds):
					missing.append("wait")
			return {
				"kind": "milestone",
				"id": str(raw.get("id", "")),
				"ready": missing.is_empty(),
				"missing": missing,
				"need_bond": m_bond,
				"bond": cur_bond,
			}
	# 5. Next higher numeric standing step in `rules.steps`.
	var rows: Variant = _rules.get("steps", [])
	if rows is Array:
		var best_from := 2147483647
		var best_id := ""
		for raw in rows:
			if not (raw is Dictionary) or bool(raw.get("override", false)):
				continue
			if str(raw.get("scale", "bond")) != "bond" or not raw.has("from"):
				continue
			var f := int(raw.from)
			if f > cur_bond and f < best_from:
				best_from = f
				best_id = str(raw.get("id", ""))
		if best_id != "":
			return {"kind": "grow", "step": best_id, "bond": cur_bond, "need": best_from, "missing": best_from - cur_bond}
	return {"kind": "max", "step": step_id(holds), "bond": cur_bond, "chapter": idx}


func _check_scales(row: Dictionary, holds: Callable) -> bool:
	var mins: Variant = row.get("min_scales", {})
	if mins is Dictionary:
		for k in mins:
			if feeling(str(k), holds) < int(mins[k]):
				return false
	var maxs: Variant = row.get("max_scales", {})
	if maxs is Dictionary:
		for k in maxs:
			if feeling(str(k), holds) > int(maxs[k]):
				return false
	return true


func _wear_count(wkey: String, row: Dictionary, day: int, now_hours: float) -> int:
	var box: Variant = _state.get("wear", {})
	if not (box is Dictionary) or not box.has(wkey):
		return 0
	var rec: Variant = box[wkey]
	if not (rec is Dictionary):
		return 0
	var count := int(rec.get("count", 0))
	if count <= 0:
		return 0
	var wear_days := int(row.get("wear_days", 0))
	var wear_hours := float(row.get("wear_hours", 0.0))
	if wear_hours > 0.0 and is_finite(now_hours) and rec.has("hours"):
		var passed_h := maxf(0.0, now_hours - float(rec.hours))
		count = maxi(0, count - int(floor(passed_h / wear_hours)))
	elif wear_days > 0 and rec.has("day"):
		var passed_d := maxi(0, day - int(rec.day))
		count = maxi(0, count - (passed_d / wear_days))
	return count


func _bump_wear(wkey: String, next_count: int, day: int, now_hours: float) -> void:
	var box: Dictionary = _state.get_or_add("wear", {})
	var rec := {"count": next_count, "day": day}
	if is_finite(now_hours):
		rec["hours"] = now_hours
	box[wkey] = rec


## Check inventory before offering a gift. Spend it only on a nonempty result.
func act(action: String, day: int, progress: int, item := "", opts := {}) -> Dictionary:
	var actions: Variant = _rules.get("actions", {})
	if not (actions is Dictionary) or not actions.has(action):
		return {}
	var row: Dictionary = actions[action]
	var holds: Callable = opts.get("holds", Callable()) if opts is Dictionary else Callable()
	var now_hours := float(opts.get("hours", opts.get("at", NAN))) if opts is Dictionary else NAN
	var before := bond(holds)
	if before < int(row.get("from", _rules.get("min", -10))) or before > int(row.get("through", _rules.get("max", 10))):
		return {}
	if chapter() < int(row.get("chapter", 0)):
		return {}
	if not _check_scales(row, holds):
		return {}
	if row.has("when") and not _holds_ok(row.when, holds):
		return {}
	var group: String = str(row.get("group", action))
	var last: Dictionary = _state.get("actions", {}).get(group, {})
	if not _ready(last, day, progress, int(row.get("days", 0)), bool(row.get("progress", false)), holds):
		return {}
	var lim := int(row.get("limit", 0))
	var uses := int(last.get("uses", 0 if last.is_empty() else 1))
	if lim > 0 and uses >= lim:
		return {}
	var per_day := int(row.get("per_day", 0))
	var day_uses := int(last.get("day_uses", 1)) if (not last.is_empty() and int(last.get("day", -999999)) == day) else 0
	if per_day > 0 and day_uses >= per_day:
		return {}
	var cd_hours := float(row.get("cooldown_hours", 0.0))
	if cd_hours > 0.0 and is_finite(now_hours) and last.has("hours"):
		if now_hours - float(last.hours) < cd_hours - 1e-6:
			return {}

	var gain := int(row.get("gain", 0))
	var scale_deltas := {}
	if row.get("scales") is Dictionary:
		for k in row.scales:
			scale_deltas[str(k)] = int(row.scales[k])
	var liked := false
	if row.has("items"):
		var raw_item: Variant = null
		if row.items.has(item):
			liked = true
			raw_item = row.items[item]
		elif row.has("default_gain") and item != "":
			liked = false
			raw_item = row.default_gain
		else:
			return {}
		if raw_item is Dictionary:
			gain = int(raw_item.get("bond", 0))
			for k in raw_item:
				var sk := str(k)
				if sk != "bond":
					scale_deltas[sk] = int(scale_deltas.get(sk, 0)) + int(raw_item[k])
		else:
			gain = int(raw_item)
	if opts is Dictionary and opts.has("bonus"):
		gain += int(opts.bonus)

	var wear_mult := 1.0
	var wear_seen := 0
	if row.get("wear") is Array and not (row.wear as Array).is_empty():
		var wkey := (action + ":" + item) if item != "" else action
		wear_seen = _wear_count(wkey, row, day, now_hours)
		var table: Array = row.wear
		wear_mult = float(table[mini(wear_seen, table.size() - 1)])
		gain = int(float(gain) * wear_mult)
		for k in scale_deltas.keys():
			scale_deltas[k] = int(float(scale_deltas[k]) * wear_mult)
		_bump_wear(wkey, wear_seen + 1, day, now_hours)

	var tier := ""
	for step_row: Array in row.get("tiers", []):
		if before >= int(step_row[0]):
			tier = str(step_row[1])

	var reason := str(opts.get("reason", "")) if opts is Dictionary else ""
	if reason == "":
		reason = (action + ":" + item) if item != "" else action
	move(gain, reason, now_hours)
	var applied_scales := {}
	for k in scale_deltas:
		var d := int(scale_deltas[k])
		applied_scales[k] = shift(str(k), d, reason, now_hours)

	var stamp := {
		"day": day,
		"progress": progress,
		"uses": uses + 1,
		"day_uses": day_uses + 1,
	}
	if is_finite(now_hours):
		stamp["hours"] = now_hours
	_state.get_or_add("actions", {})[group] = stamp
	return {
		"bond": bond(holds),
		"tier": tier,
		"gain": gain,
		"liked": liked,
		"scales": applied_scales,
		"wear": wear_seen,
	}


## Records a dialogue or world choice with optional limits, wearing off, scale shifts, and memory.
## Looks up `rules.choices[topic]` when present, or accepts direct fields in `opts`.
func choose(topic: String, option: String, day := 0, progress := 0, opts := {}) -> Dictionary:
	var all_choices: Variant = _rules.get("choices", {})
	var spec: Dictionary = all_choices[topic] if (all_choices is Dictionary and all_choices.has(topic) and all_choices[topic] is Dictionary) else {}
	var holds: Callable = opts.get("holds", Callable()) if opts is Dictionary else Callable()
	var now_hours := float(opts.get("hours", opts.get("at", NAN))) if opts is Dictionary else NAN
	var opt_spec: Dictionary = {}
	if spec.get("options") is Dictionary:
		if not spec.options.has(option):
			return {}
		if spec.options[option] is Dictionary:
			opt_spec = spec.options[option]
	if spec.has("when") and not _holds_ok(spec.when, holds):
		return {}
	if opt_spec.has("when") and not _holds_ok(opt_spec.when, holds):
		return {}

	var group := "choice:" + str(spec.get("group", topic))
	var last: Dictionary = _state.get("actions", {}).get(group, {})
	var once := bool(opts.get("once", spec.get("once", false)))
	var lim := 1 if once else int(opts.get("limit", spec.get("limit", 0)))
	var uses := int(last.get("uses", 0))
	if lim > 0 and uses >= lim:
		return {}
	var per_day := int(opts.get("per_day", spec.get("per_day", 0)))
	var day_uses := int(last.get("day_uses", 0)) if (not last.is_empty() and int(last.get("day", -999999)) == day) else 0
	if per_day > 0 and day_uses >= per_day:
		return {}
	var req_days := int(opts.get("days", spec.get("days", 0)))
	if not _ready(last, day, progress, req_days, bool(spec.get("progress", false)), holds):
		return {}
	var cd_hours := float(opts.get("cooldown_hours", spec.get("cooldown_hours", 0.0)))
	if cd_hours > 0.0 and is_finite(now_hours) and last.has("hours"):
		if now_hours - float(last.hours) < cd_hours - 1e-6:
			return {}

	var gain := int(opts.get("bond", opt_spec.get("bond", 0)))
	var scale_deltas := {}
	if opt_spec.get("scales") is Dictionary:
		for k in opt_spec.scales:
			scale_deltas[str(k)] = int(opt_spec.scales[k])
	if opts is Dictionary and opts.get("scales") is Dictionary:
		for k in opts.scales:
			scale_deltas[str(k)] = int(scale_deltas.get(str(k), 0)) + int(opts.scales[k])

	var wear_seen := 0
	var wear_cfg: Variant = opts.get("wear", spec.get("wear", null))
	if wear_cfg is Array and not (wear_cfg as Array).is_empty():
		var wear_row := {
			"wear": wear_cfg,
			"wear_days": int(opts.get("wear_days", spec.get("wear_days", 0))),
			"wear_hours": float(opts.get("wear_hours", spec.get("wear_hours", 0.0))),
		}
		var wkey := "choice:" + topic + ":" + option
		wear_seen = _wear_count(wkey, wear_row, day, now_hours)
		var mult := float((wear_cfg as Array)[mini(wear_seen, (wear_cfg as Array).size() - 1)])
		gain = int(float(gain) * mult)
		for k in scale_deltas.keys():
			scale_deltas[k] = int(float(scale_deltas[k]) * mult)
		_bump_wear(wkey, wear_seen + 1, day, now_hours)

	var reason := str(opts.get("reason", "choice:%s:%s" % [topic, option]))
	move(gain, reason, now_hours)
	var applied_scales := {}
	for k in scale_deltas:
		applied_scales[k] = shift(str(k), int(scale_deltas[k]), reason, now_hours)

	var mem_key := str(opts.get("remember", opt_spec.get("remember", spec.get("remember", topic))))
	if mem_key != "":
		remember(mem_key, option, now_hours)

	var stamp := {
		"day": day,
		"progress": progress,
		"uses": uses + 1,
		"day_uses": day_uses + 1,
		"option": option,
	}
	if is_finite(now_hours):
		stamp["hours"] = now_hours
	_state.get_or_add("actions", {})[group] = stamp
	return {
		"topic": topic,
		"option": option,
		"bond": bond(holds),
		"gain": gain,
		"scales": applied_scales,
		"wear": wear_seen,
	}


## Memories kept on this relationship (e.g. chosen replies, promises, heard rumours).
func remember(key: String, value = true, at := NAN) -> void:
	if key == "":
		return
	var box: Dictionary = _state.get_or_add("memories", {})
	var rec := {"v": value}
	if is_finite(at):
		rec["at"] = at
	box[key] = rec


func knows(key: String) -> bool:
	var box: Variant = _state.get("memories", {})
	return box is Dictionary and box.has(key)


func memory(key: String, default_val = null) -> Variant:
	var box: Variant = _state.get("memories", {})
	if not (box is Dictionary) or not box.has(key):
		return default_val
	var rec: Variant = box[key]
	if rec is Dictionary and rec.has("v"):
		return rec.v
	return rec


func forget(key: String) -> bool:
	var box: Variant = _state.get("memories", {})
	return box is Dictionary and box.erase(key)


func memories() -> Dictionary:
	var box: Variant = _state.get("memories", {})
	var out := {}
	if box is Dictionary:
		for k in box:
			out[str(k)] = memory(str(k))
	return out


## Plain-word condition check for a single relationship:
##   `bond [op] <n>`, `feeling <scale> [op] <n>`, `standing <step_id>`,
##   `chapter [op] <n>`, `knows <key> [value]`
func ask(words: PackedStringArray, holds := Callable()) -> bool:
	if words.size() < 2:
		return false
	match words[0]:
		"bond":
			return _cmp_tail(bond(holds), words, 1)
		"feeling":
			return words.size() >= 3 and _cmp_tail(feeling(words[1], holds), words, 2)
		"standing":
			return step_id(holds) == words[1]
		"chapter":
			return _cmp_tail(chapter(), words, 1)
		"knows":
			if not knows(words[1]):
				return false
			return words.size() < 3 or str(memory(words[1])) == words[2]
	return false


## Plain-word result handler for a single relationship:
##   `bond <delta> [reason...]`, `feeling <scale> <delta> [reason...]`,
##   `remember <key> [value]`, `forget <key>`
func perform(words: PackedStringArray, at := NAN) -> bool:
	if words.size() < 2:
		return false
	match words[0]:
		"bond":
			var reason := " ".join(words.slice(2)) if words.size() > 2 else ""
			move(int(words[1]), reason, at)
			return true
		"feeling":
			if words.size() < 3:
				return false
			var reason := " ".join(words.slice(3)) if words.size() > 3 else ""
			shift(words[1], int(words[2]), reason, at)
			return true
		"remember":
			var val: Variant = words[2] if words.size() > 2 else true
			remember(words[1], val, at)
			return true
		"forget":
			forget(words[1])
			return true
	return false


static func _cmp_tail(lhs: int, words: PackedStringArray, idx: int) -> bool:
	if idx >= words.size():
		return false
	if idx + 1 < words.size():
		var op := words[idx]
		var rhs := int(words[idx + 1])
		match op:
			">=": return lhs >= rhs
			"<=": return lhs <= rhs
			">": return lhs > rhs
			"<": return lhs < rhs
			"==", "=": return lhs == rhs
			"!=": return lhs != rhs
	return lhs >= int(words[idx])


## Convenience constructor for a multi-person circle sharing one caller-owned state dictionary.
static func circle(rules_by_id: Dictionary, state: Dictionary, opts := {}) -> Circle:
	return Circle.new(rules_by_id, state, opts, func(r: Dictionary, s: Dictionary): return new(r, s))


## A group of relationships sharing one caller-owned saved state dictionary, with delayed
## word-of-mouth telling and direct `journey/line.gd` `ask`/`perform` integration.
class Circle extends RefCounted:
	signal heard(who: String, entry: Dictionary)

	var clock: Callable
	var holds: Callable

	var _rules: Dictionary
	var _state: Dictionary
	var _make: Callable
	var _cache := {}

	func _init(rules_by_id: Dictionary = {}, state: Dictionary = {}, opts := {}, make := Callable()) -> void:
		_rules = rules_by_id
		rebind(state)
		_make = make
		if opts is Dictionary:
			if opts.get("clock") is Callable:
				clock = opts.clock
			if opts.get("holds") is Callable:
				holds = opts.holds

	## Duck-typed helper to share a `journey/line.gd` instance's clock and condition checker without coupling modules.
	func bind_line(line) -> void:
		if line == null:
			return
		clock = line.now_hours
		holds = line.holds

	func now_hours() -> float:
		return float(clock.call()) if clock.is_valid() else 0.0

	func ids() -> Array:
		var out := []
		var seen := {}
		for k in _rules:
			var s := str(k)
			seen[s] = true
			out.append(s)
		var people: Variant = _state.get("people", {})
		if people is Dictionary:
			for k in people:
				var s := str(k)
				if not seen.has(s):
					seen[s] = true
					out.append(s)
		return out

	func has(who: String) -> bool:
		var people: Variant = _state.get("people", {})
		return _rules.has(who) or (people is Dictionary and people.has(who))

	func person(who: String):
		var people: Dictionary = _state.get_or_add("people", {})
		if not people.has(who) or not (people[who] is Dictionary):
			people[who] = {}
			_cache.erase(who)
		if not _cache.has(who):
			var rule: Dictionary = _rules.get(who, {})
			if _make.is_valid():
				_cache[who] = _make.call(rule, people[who])
			else:
				_cache[who] = load("res://addons/anka_world/regard/regard.gd").new(rule, people[who])
		return _cache[who]

	## Rebinds this circle to a newly loaded state dictionary (caller still owns the dictionary).
	func rebind(new_state: Dictionary) -> void:
		_state = new_state
		_cache.clear()
		if _state.has("people") and not _state.people is Dictionary: _state.erase("people")
		if _state.has("pending") and not _state.pending is Array: _state.erase("pending")
		# A damaged time must not stop delivery of every later message.
		if _state.has("pending"):
			_state.pending = _state.pending.filter(func(row):
				return row is Dictionary and (row.get("at") is float or row.get("at") is int) and is_finite(row.at))

	## Tells `who` directly: remembers `key` on them, applies optional shifts, and cancels any
	## pending delayed rumour about `key` bound for `who`. Returns how many rumours were cancelled.
	func tell(who: String, key: String, value = true, opts := {}) -> int:
		var p = person(who)
		var now := float(opts.get("hours", opts.get("at", now_hours()))) if opts is Dictionary else now_hours()
		p.remember(key, value, now)
		if opts is Dictionary:
			var reason := str(opts.get("reason", "told:" + key))
			if int(opts.get("bond", 0)) != 0:
				p.move(int(opts.bond), reason, now)
			if opts.get("scales") is Dictionary:
				for k in opts.scales:
					p.shift(str(k), int(opts.scales[k]), reason, now)
		return cancel_spread(key, who)

	## Queues a remembered thing to reach other people after `delay_hours`.
	## Frame-rate independent: stored with absolute `at = now + delay_hours` in `_state.pending`.
	func spread(from_id: String, key: String, delay_hours: float, opts := {}) -> Array:
		if key == "":
			return []
		var now := float(opts.get("now", now_hours())) if opts is Dictionary else now_hours()
		var targets: Array = []
		if opts is Dictionary and opts.get("to") is Array:
			for t in opts.to:
				var tid := str(t)
				if tid != "" and tid != from_id:
					targets.append(tid)
		else:
			var only_met := bool(opts.get("only_met", false)) if opts is Dictionary else false
			var tag := str(opts.get("tag", "")) if opts is Dictionary else ""
			var people: Variant = _state.get("people", {})
			for tid: String in ids():
				if tid == from_id:
					continue
				if tag != "":
					var tags: Variant = _rules.get(tid, {}).get("tags", [])
					if not (tags is Array) or not (tag in tags):
						continue
				if only_met:
					var has_row: bool = people is Dictionary and people.has(tid) and not (people[tid] as Dictionary).is_empty()
					if not has_row:
						continue
				targets.append(tid)
		var skip_known := bool(opts.get("skip_if_known", true)) if opts is Dictionary else true
		var queue: Array = _state.get_or_add("pending", [])
		var seq := int(_state.get("seq", 0))
		var created := []
		var val: Variant = opts.get("value", true) if opts is Dictionary else true
		var d_bond := int(opts.get("bond", 0)) if opts is Dictionary else 0
		var d_scales: Dictionary = (opts.get("scales", {}) as Dictionary).duplicate(true) if (opts is Dictionary and opts.get("scales") is Dictionary) else {}
		var reason := str(opts.get("reason", "heard:" + key)) if opts is Dictionary else "heard:" + key
		var unless_list: Array = (opts.get("unless", []) as Array).duplicate(true) if (opts is Dictionary and opts.get("unless") is Array) else []
		for tid: String in targets:
			if skip_known and person(tid).knows(key):
				continue
			var entry := {
				"id": "%s:%s:%d" % [tid, key, seq],
				"from": from_id,
				"to": tid,
				"key": key,
				"value": val,
				"at": now + maxf(0.0, delay_hours),
				"order": seq,
				"bond": d_bond,
				"scales": d_scales.duplicate(true),
				"reason": reason,
				"unless": unless_list.duplicate(true),
				"skip_if_known": skip_known,
			}
			seq += 1
			queue.append(entry)
			created.append(entry.duplicate(true))
		_state["seq"] = seq
		return created

	func cancel_spread(key: String, to := "") -> int:
		var queue: Variant = _state.get("pending", [])
		if not (queue is Array) or queue.is_empty():
			return 0
		var kept := []
		var dropped := 0
		for row in queue:
			if row is Dictionary and str(row.get("key", "")) == key and (to == "" or str(row.get("to", "")) == to):
				dropped += 1
			else:
				kept.append(row)
		_state["pending"] = kept
		return dropped

	func pending_spread(to := "") -> Array:
		var queue: Variant = _state.get("pending", [])
		if not (queue is Array):
			return []
		var out := []
		for row in queue:
			if row is Dictionary and (to == "" or str(row.get("to", "")) == to):
				out.append(row.duplicate(true))
		return out

	func _prune_pending() -> void:
		var queue: Variant = _state.get("pending", [])
		if not (queue is Array) or queue.is_empty():
			return
		var kept := []
		for row in queue:
			if not (row is Dictionary):
				continue
			var to_id := str(row.get("to", ""))
			var key := str(row.get("key", ""))
			if bool(row.get("skip_if_known", true)) and person(to_id).knows(key):
				continue
			var unl: Variant = row.get("unless", [])
			if unl is Array and not unl.is_empty() and holds.is_valid() and bool(holds.call(unl)):
				continue
			kept.append(row)
		_state["pending"] = kept

	## Processes all due delayed tellings up to `now_h` (or `clock.call()`), in deterministic `(at, order)` order.
	func advance(now_h := NAN) -> Array:
		var now := now_h if is_finite(now_h) else now_hours()
		_prune_pending()
		var delivered := []
		while true:
			_prune_pending()
			var queue: Variant = _state.get("pending", [])
			if not (queue is Array) or queue.is_empty():
				break
			var best := -1
			for i in queue.size():
				var e: Dictionary = queue[i]
				if float(e.get("at", INF)) > now + 1e-6:
					continue
				if best < 0:
					best = i
				else:
					var b: Dictionary = queue[best]
					var ea := float(e.at)
					var ba := float(b.at)
					if ea < ba - 1e-6 or (absf(ea - ba) <= 1e-6 and int(e.get("order", 0)) < int(b.get("order", 0))):
						best = i
			if best < 0:
				break
			var due: Dictionary = queue[best]
			queue.remove_at(best)
			var to_id := str(due.get("to", ""))
			var key := str(due.get("key", ""))
			var p = person(to_id)
			var at_h := float(due.get("at", now))
			var reason := str(due.get("reason", "heard:" + key))
			p.remember(key, due.get("value", true), at_h)
			if int(due.get("bond", 0)) != 0:
				p.move(int(due.bond), reason, at_h)
			var sc: Variant = due.get("scales", {})
			if sc is Dictionary:
				for k in sc:
					p.shift(str(k), int(sc[k]), reason, at_h)
			var snap := due.duplicate(true)
			delivered.append(snap)
			heard.emit(to_id, snap)
		return delivered

	func tick(now_h := NAN) -> Array:
		return advance(now_h)

	## Plugs straight into `journey/line.gd`'s `ask` callable:
	##   `bond <who> [op] <n>`, `feeling <who> <scale> [op] <n>`,
	##   `standing <who> <step_id>`, `chapter <who> [op] <n>`, `knows <who> <key> [value]`
	func ask(words: PackedStringArray) -> bool:
		if words.size() < 3:
			return false
		var head := words[0]
		if not (head in ["bond", "feeling", "standing", "chapter", "knows"]):
			return false
		var who := words[1]
		if not has(who):
			return false
		var tail := PackedStringArray([head])
		for i in range(2, words.size()):
			tail.append(words[i])
		return person(who).ask(tail, holds)

	## Plugs straight into `journey/line.gd`'s `perform` callable.
	## Returns true when handled (so callers can chain fallback handlers).
	##   `bond <who> <delta> [reason...]`, `feeling <who> <scale> <delta> [reason...]`,
	##   `remember <who> <key> [value]`, `forget <who> <key>`,
	##   `tell <who> <key> [value]`,
	##   `spread <from> <key> <delay_hours> [bond:<d>] [<scale>:<d>...]`
	func perform(words: PackedStringArray) -> bool:
		if words.size() < 3:
			return false
		var head := words[0]
		var now := now_hours()
		match head:
			"bond", "feeling", "remember", "forget":
				var who := words[1]
				var tail := PackedStringArray([head])
				for i in range(2, words.size()):
					tail.append(words[i])
				return person(who).perform(tail, now)
			"tell":
				var who := words[1]
				var key := words[2]
				var val: Variant = words[3] if words.size() > 3 else true
				tell(who, key, val, {"at": now})
				return true
			"spread":
				if words.size() < 4:
					return false
				var from_id := words[1]
				var key := words[2]
				var delay := float(words[3])
				var opts := {"now": now, "scales": {}}
				for i in range(4, words.size()):
					var tok := words[i]
					var sep := tok.find(":")
					if sep <= 0:
						continue
					var k := tok.substr(0, sep)
					var v := tok.substr(sep + 1)
					if k == "bond":
						opts["bond"] = int(v)
					elif k == "tag":
						opts["tag"] = v
					elif k == "reason":
						opts["reason"] = v
					elif k == "to":
						opts["to"] = Array(v.split(",", false))
					else:
						opts["scales"][k] = int(v)
				spread(from_id, key, delay, opts)
				return true
		return false

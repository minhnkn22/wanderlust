extends RefCounted
## Hourly whereabouts and arranged meetings from data: over midnight, on certain days or after facts,
## giving way when a mission claims a person so nobody is in two places, tracking what the player
## can do there, arriving on time or late, and standing somebody up.
## Answers questions and emits signals; does not spawn, place, or draw. Holds no game names or prose.

signal moved(who: String, from_place: String, to_place: String, info: Dictionary)
signal yielded(who: String, owner: String)
signal released(who: String, owner: String)
signal meeting_arranged(meeting: Dictionary)
signal meeting_ready(meeting: Dictionary)
signal meeting_late(meeting: Dictionary)
signal meeting_attended(meeting: Dictionary, result: Dictionary)
signal meeting_stood_up(meeting: Dictionary)
signal meeting_yielded(meeting: Dictionary, owner: String)
signal meeting_cancelled(meeting: Dictionary, reason: String)

## Optional callables wired by the game (or via `bind_line` / `bind_trip`):
##   clock() -> float               monotonic total hours (day 1 00:00 = 0.0)
##   holds(conds: Array) -> bool    plain-word condition evaluator (e.g. `line.holds`)
##   apply(results: Array) -> void  result runner for meeting hooks (e.g. `line.apply`)
var clock: Callable
var holds: Callable
var apply: Callable

var hours_per_day := 24.0
## 0 = exact day numbers; > 0 = repeating cycle of days (1..days_per_cycle, e.g. 7 for a week).
var days_per_cycle := 0
var default_early := 0.25
var default_grace := 0.5
var default_late := 1.0

var _people := {} # id -> {id, when: Array, slots: Array[Dictionary], extra: Dictionary}
var _claims := {} # who -> {owner, place}
var _meetings: Array = [] # active arranged meetings
var _last_place := {} # who -> place string emitted on last tick
var _seq := 0


func _init(data = null, opts := {}) -> void:
	if opts is Dictionary:
		if opts.has("hours_per_day"):
			hours_per_day = maxf(1.0, float(opts.hours_per_day))
		if opts.has("days_per_cycle"):
			days_per_cycle = maxi(0, int(opts.days_per_cycle))
		if opts.get("clock") is Callable:
			clock = opts.clock
		if opts.get("holds") is Callable:
			holds = opts.holds
		if opts.get("apply") is Callable:
			apply = opts.apply
		elif opts.get("perform") is Callable:
			apply = opts.perform
	if data != null:
		configure(data)


## Duck-typed binding to a `journey/trip.gd` instance without cross-module preload.
func bind_trip(trip) -> void:
	if trip == null:
		return
	hours_per_day = maxf(1.0, float(trip.rules.get("clock", {}).get("hours_per_day", 24.0)))
	clock = trip.total_hours


## Duck-typed binding to a `journey/line.gd` instance without cross-module preload.
func bind_line(line) -> void:
	if line == null:
		return
	hours_per_day = maxf(1.0, float(line.hours_per_day))
	if line.clock.is_valid():
		clock = line.now_hours
	holds = line.holds
	apply = line.apply


## Configures schedules from any of the formats understood by `tools/story/check.py`:
##   - `{ "who": [ {from, to, place, days?, when?, do?, away?, priority?}, ... ] }`
##   - `{ "who": { "schedule": [...], "when"?: [...], "unlock"?: "..." } }`
##   - `[ { "id": "who", "schedule": [...], "when"?: [...], "unlock"?: "..." } ]`
##   - `{ "days_per_cycle"?: 7, "hours_per_day"?: 24, "people": <any of above> }`
func configure(data) -> bool:
	_people = {}
	reset()
	if data is Dictionary and data.has("people") and (data.people is Dictionary or data.people is Array):
		if data.has("hours_per_day"):
			hours_per_day = maxf(1.0, float(data.hours_per_day))
		if data.has("days_per_cycle"):
			days_per_cycle = maxi(0, int(data.days_per_cycle))
		data = data.people
	if data is Dictionary:
		for raw_id in data:
			var who := str(raw_id)
			var val: Variant = data[raw_id]
			if val is Array:
				_add_person(who, val, [], {})
			elif val is Dictionary:
				var slots: Variant = val.get("schedule", val.get("day", []))
				var pwhen := _collect_when(val)
				_add_person(who, slots if slots is Array else [], pwhen, val)
	elif data is Array:
		for item in data:
			if not (item is Dictionary):
				continue
			var who := str(item.get("who", item.get("id", "")))
			if who == "":
				continue
			var slots: Variant = item.get("schedule", item.get("day", []))
			var pwhen := _collect_when(item)
			_add_person(who, slots if slots is Array else [], pwhen, item)
	return not _people.is_empty()


func reset() -> void:
	_claims = {}
	_meetings = []
	_last_place = {}
	_seq = 0


static func _collect_when(obj: Dictionary) -> Array:
	var out := []
	if obj.get("when") is Array:
		for c in obj.when:
			var s := str(c).strip_edges()
			if s != "":
				out.append(s)
	elif obj.get("when") is String and str(obj.when).strip_edges() != "":
		out.append(str(obj.when).strip_edges())
	if obj.get("unlock") is String and str(obj.unlock).strip_edges() != "":
		out.append(str(obj.unlock).strip_edges())
	elif obj.get("unlock") is Array:
		for c in obj.unlock:
			var s := str(c).strip_edges()
			if s != "":
				out.append(s)
	return out


func _add_person(who: String, raw_slots: Array, person_when: Array, meta: Dictionary) -> void:
	var slots: Array = []
	for i in raw_slots.size():
		var raw: Variant = raw_slots[i]
		if not (raw is Dictionary):
			continue
		var place := str(raw.get("place", ""))
		var win := _parse_window(raw)
		if not win.ok:
			continue
		var days: Array = []
		if raw.get("days") is Array:
			for d in raw.days:
				days.append(int(d))
		var actions: Array = []
		if raw.get("do") is Array:
			actions = (raw.do as Array).duplicate(true)
		var slot: Dictionary = (raw as Dictionary).duplicate(true)
		slot["from"] = win.from
		slot["to"] = win.to
		slot["place"] = place
		slot["days"] = days
		slot["when"] = _collect_when(raw)
		slot["do"] = actions
		slot["away"] = bool(raw.get("away", false))
		slot["priority"] = int(raw.get("priority", 0))
		slot["_idx"] = i
		slots.append(slot)
	_people[who] = {
		"id": who,
		"when": person_when,
		"slots": slots,
		"cycle": int(meta.get("days_per_cycle", 0)),
	}


func _parse_window(raw: Dictionary) -> Dictionary:
	if raw.has("open"):
		var o: Variant = raw.open
		if o is Array and o.size() >= 2:
			return {"ok": true, "from": float(o[0]), "to": float(o[1])}
		if o is Dictionary and o.has("from") and o.has("to"):
			return {"ok": true, "from": float(o.from), "to": float(o.to)}
	if raw.has("from") and raw.has("to"):
		return {"ok": true, "from": float(raw.from), "to": float(raw.to)}
	return {"ok": false}


func now_hours() -> float:
	return float(clock.call()) if clock.is_valid() else 0.0


func _resolve_now(now_h: float) -> float:
	return now_h if is_finite(now_h) else now_hours()


func day_of(total_h: float) -> int:
	return floori(total_h / maxf(1.0, hours_per_day)) + 1


func hour_of(total_h: float) -> float:
	return fposmod(total_h, maxf(1.0, hours_per_day))


## Half-open `[from, to)` modulo `period`, wrapping cleanly over midnight.
static func hour_in_window(hour: float, from: float, to: float, period := 24.0) -> bool:
	var p := maxf(1.0, period)
	var span := fposmod(to - from, p)
	if is_zero_approx(span):
		return true
	return fposmod(hour - from, p) < span


## Monotonic total hours of the next occurrence of `target_hour` at or after `now_h`.
func next_hour(target_hour: float, now_h := NAN) -> float:
	var now := _resolve_now(now_h)
	var p := maxf(1.0, hours_per_day)
	var h := hour_of(now)
	var delta := fposmod(target_hour - h, p)
	return now + delta


func ids() -> Array:
	return _people.keys()


func _holds_ok(conds: Array) -> bool:
	if conds.is_empty():
		return true
	return holds.is_valid() and bool(holds.call(conds))


func _slot_matches(person: Dictionary, slot: Dictionary, total_h: float) -> bool:
	var p := maxf(1.0, hours_per_day)
	var h := hour_of(total_h)
	var f := float(slot.from)
	var t := float(slot.to)
	if not hour_in_window(h, f, t, p):
		return false
	var days: Array = slot.days
	if not days.is_empty():
		var d := day_of(total_h)
		# An overnight shift starting before midnight belongs to the day it started on.
		var wraps := fposmod(f, p) > fposmod(t, p) and not is_zero_approx(fposmod(t - f, p))
		var shift_day := d - 1 if (wraps and h < fposmod(t, p)) else d
		var cyc := int(slot.get("cycle", person.get("cycle", 0)))
		if cyc <= 0:
			cyc = days_per_cycle
		if cyc > 0:
			var d_idx := posmod(shift_day - 1, cyc) + 1
			if not (d_idx in days):
				return false
		else:
			if shift_day < 1 or not (shift_day in days):
				return false
	if not _holds_ok(slot.when):
		return false
	return true


func _scheduled_slot(who: String, total_h: float) -> Dictionary:
	if not _people.has(who):
		return {}
	var person: Dictionary = _people[who]
	if not _holds_ok(person.when):
		return {}
	var best: Dictionary = {}
	var best_pri := -2147483648
	for slot: Dictionary in person.slots:
		if not _slot_matches(person, slot, total_h):
			continue
		var pri := int(slot.priority)
		if best.is_empty() or pri >= best_pri:
			best = slot
			best_pri = pri
	return best


func _filter_actions(raw_do: Array) -> Array:
	var out := []
	for item in raw_do:
		if item is Dictionary:
			var conds := _collect_when(item)
			if _holds_ok(conds):
				out.append(item.duplicate(true))
		else:
			var s := str(item)
			if s != "":
				out.append(s)
	return out


func _active_meeting_now(who: String, total_h: float) -> Dictionary:
	for m: Dictionary in _meetings:
		if str(m.who) != who:
			continue
		var start_h := float(m.at) - float(m.early)
		var end_h := float(m.at) + float(m.grace) + float(m.late)
		if total_h >= start_h - 1e-6 and total_h <= end_h + 1e-6:
			return m
	return {}


## Where `who` is right now (from an active arranged meeting or their hourly schedule).
## Returns `{}` if claimed by a mission, locked, away, or off-hours — never places anyone in two places.
func where(who: String, now_h := NAN) -> Dictionary:
	if _claims.has(who):
		return {}
	var now := _resolve_now(now_h)
	var m := _active_meeting_now(who, now)
	if not m.is_empty():
		var is_late := now > float(m.at) + float(m.grace) + 1e-6
		return {
			"who": who,
			"place": str(m.place),
			"source": "meeting",
			"meeting_id": str(m.id),
			"late": is_late,
			"late_by": maxf(0.0, now - (float(m.at) + float(m.grace))) if is_late else 0.0,
			"do": _filter_actions(m.do),
			"meeting": m.duplicate(true),
		}
	var slot := _scheduled_slot(who, now)
	if slot.is_empty() or bool(slot.away) or str(slot.place) == "":
		return {}
	return {
		"who": who,
		"place": str(slot.place),
		"source": "schedule",
		"from": float(slot.from),
		"to": float(slot.to),
		"late": false,
		"do": _filter_actions(slot.do),
		"slot": slot.duplicate(true),
	}


## All unclaimed people currently present at `place`.
func who_at(place: String, now_h := NAN) -> Array:
	var now := _resolve_now(now_h)
	var seen := {}
	var out := []
	for who: String in _people:
		seen[who] = true
		var info := where(who, now)
		if not info.is_empty() and str(info.place) == place:
			out.append(info)
	for m: Dictionary in _meetings:
		var who := str(m.who)
		if seen.has(who):
			continue
		seen[who] = true
		var info := where(who, now)
		if not info.is_empty() and str(info.place) == place:
			out.append(info)
	return out


## What the player can do with `who` right now (filtered by each action's optional `when`).
func activities(who: String, now_h := NAN) -> Array:
	var info := where(who, now_h)
	return info.get("do", []) if not info.is_empty() else []


func can_do(who: String, action: String, now_h := NAN) -> bool:
	for item in activities(who, now_h):
		if item is Dictionary and str(item.get("id", "")) == action:
			return true
		if not (item is Dictionary) and str(item) == action:
			return true
	return false


## Next time and place `who` is scheduled to be available (searching across days and over midnight).
func next_open(who: String, now_h := NAN) -> Dictionary:
	if not _people.has(who):
		return {}
	var person: Dictionary = _people[who]
	if not _holds_ok(person.when):
		return {}
	var now := _resolve_now(now_h)
	var cur := where(who, now)
	if not cur.is_empty():
		return {
			"who": who,
			"place": cur.place,
			"source": cur.source,
			"in_hours": 0.0,
			"at_hours": now,
			"day": day_of(now),
			"from": cur.get("from", hour_of(now)),
			"to": cur.get("to", hour_of(now)),
		}
	var p := maxf(1.0, hours_per_day)
	var cyc := int(person.get("cycle", 0))
	if cyc <= 0:
		cyc = days_per_cycle
	var horizon_days := maxi(cyc, 7) + 1
	var start_day := day_of(now)
	var best_at := INF
	var best_info := {}
	var edges := {}
	for slot: Dictionary in person.slots:
		edges[fposmod(float(slot.from), p)] = true
		edges[fposmod(float(slot.to), p)] = true
	for d_off in range(0, horizon_days):
		var d := start_day + d_off
		var day_base := float(d - 1) * p
		# Somebody appears when a slot begins, and when one that hid another ends.
		for edge: float in edges:
			var cand_h := day_base + edge
			if cand_h <= now + 1e-6 or cand_h >= best_at:
				continue
			# Verify this slot actually wins at `cand_h` (e.g. not shadowed by higher-priority away slot).
			var winning := _scheduled_slot(who, cand_h + 1e-4)
			if winning.is_empty() or bool(winning.away) or str(winning.place) == "":
				continue
			best_at = cand_h
			best_info = {
				"who": who,
				"place": str(winning.place),
				"source": "schedule",
				"in_hours": cand_h - now,
				"at_hours": cand_h,
				"day": day_of(cand_h),
				"from": float(winning.from),
				"to": float(winning.to),
			}
	return best_info


# -- Mission claims (preventing bilocation) --

## Claims `who` for a mission/scene so their hourly schedule gives way and nobody is in two places.
## Any active meeting currently waiting for `who` yields cleanly without blaming the player.
func claim(who: String, owner: String, place := "") -> bool:
	if who == "" or owner == "":
		return false
	var prev_place := str(_last_place.get(who, ""))
	_claims[who] = {"owner": owner, "place": place}
	if prev_place != "":
		_last_place[who] = ""
		moved.emit(who, prev_place, "", {})
	yielded.emit(who, owner)
	var now := now_hours()
	_yield_active_meetings(who, owner, now)
	return true


func _yield_active_meetings(who: String, owner: String, now: float) -> void:
	for i in range(_meetings.size() - 1, -1, -1):
		var m: Dictionary = _meetings[i]
		if str(m.who) != who:
			continue
		var start_h := float(m.at) - float(m.early)
		if now >= start_h - 1e-6 or str(m.status) in ["waiting", "late"]:
			_meetings.remove_at(i)
			meeting_yielded.emit(m.duplicate(true), owner)


func release(who: String, owner := "") -> bool:
	if not _claims.has(who):
		return false
	var cur_owner := str(_claims[who].owner)
	if owner != "" and cur_owner != owner:
		return false
	_claims.erase(who)
	released.emit(who, cur_owner)
	return true


func claimed_by(who: String) -> String:
	return str(_claims[who].owner) if _claims.has(who) else ""


func is_claimed(who: String) -> bool:
	return _claims.has(who)


## Syncs a live set of mission-claimed cast IDs (Array or Dictionary keys) under `owner`.
func sync_claims(claimed, owner := "mission") -> void:
	var wanted := {}
	if claimed is Dictionary:
		for k in claimed:
			wanted[str(k)] = true
	elif claimed is Array:
		for k in claimed:
			wanted[str(k)] = true
	for who: String in _claims.keys():
		if str(_claims[who].owner) == owner and not wanted.has(who):
			release(who, owner)
	for who: String in wanted:
		if not _claims.has(who):
			claim(who, owner)


# -- Arranged meetings (early, on time, late, stood up) --

## Arranges a meeting with `who` at `place` at monotonic hour `at_hours`.
## `opts`: `id`, `early`, `grace`, `late`, `do`, `on_attend`, `on_late`, `on_stood_up`, `data`, `now`.
func arrange(who: String, place: String, at_hours: float, opts := {}) -> Dictionary:
	if who == "" or place == "" or not is_finite(at_hours):
		return {}
	var early := maxf(0.0, float(opts.get("early", default_early)))
	var grace := maxf(0.0, float(opts.get("grace", default_grace)))
	var late := maxf(0.0, float(opts.get("late", default_late)))
	var now := _resolve_now(float(opts.get("now", NAN)))
	var win_start := at_hours - early
	var win_end := at_hours + grace + late
	# Do not double-book someone currently claimed during the meeting window or already booked.
	if _claims.has(who) and now >= win_start - 1e-6:
		return {}
	for other: Dictionary in _meetings:
		if str(other.who) != who:
			continue
		var o_start := float(other.at) - float(other.early)
		var o_end := float(other.at) + float(other.grace) + float(other.late)
		if win_start <= o_end + 1e-6 and o_start <= win_end + 1e-6:
			return {}
	var mid := str(opts.get("id", ""))
	if mid == "":
		mid = "%s@%s#%d" % [who, place, _seq]
	var meeting := {
		"id": mid,
		"who": who,
		"place": place,
		"at": at_hours,
		"early": early,
		"grace": grace,
		"late": late,
		"do": (opts.get("do", []) as Array).duplicate(true) if opts.get("do") is Array else [],
		"on_attend": (opts.get("on_attend", []) as Array).duplicate(true) if opts.get("on_attend") is Array else [],
		"on_late": (opts.get("on_late", []) as Array).duplicate(true) if opts.get("on_late") is Array else [],
		"on_stood_up": (opts.get("on_stood_up", []) as Array).duplicate(true) if opts.get("on_stood_up") is Array else [],
		"data": (opts.get("data", {}) as Dictionary).duplicate(true) if opts.get("data") is Dictionary else {},
		"status": "scheduled",
		"order": _seq,
	}
	_seq += 1
	_meetings.append(meeting)
	var snap := meeting.duplicate(true)
	meeting_arranged.emit(snap)
	return snap


func _find_meeting_index(who_or_id: String, place := "") -> int:
	for i in _meetings.size():
		var m: Dictionary = _meetings[i]
		if str(m.id) == who_or_id:
			return i
	var best := -1
	var best_at := INF
	for i in _meetings.size():
		var m: Dictionary = _meetings[i]
		if str(m.who) != who_or_id:
			continue
		if place != "" and str(m.place) != place:
			continue
		if float(m.at) < best_at:
			best_at = float(m.at)
			best = i
	return best


func meetings(who := "") -> Array:
	var out := []
	for m: Dictionary in _meetings:
		if who == "" or str(m.who) == who:
			out.append(m.duplicate(true))
	return out


func meeting_status(who_or_id: String, now_h := NAN) -> Dictionary:
	var idx := _find_meeting_index(who_or_id)
	if idx < 0:
		return {"status": "none"}
	var m: Dictionary = _meetings[idx]
	var now := _resolve_now(now_h)
	var start_h := float(m.at) - float(m.early)
	var grace_end := float(m.at) + float(m.grace)
	var late_end := grace_end + float(m.late)
	var st := "scheduled"
	if now > late_end + 1e-6:
		st = "stood_up"
	elif now > grace_end + 1e-6:
		st = "late"
	elif now >= start_h - 1e-6:
		st = "waiting"
	return {
		"status": st,
		"id": str(m.id),
		"who": str(m.who),
		"place": str(m.place),
		"at": float(m.at),
		"wait_hours": maxf(0.0, start_h - now),
		"late_by": maxf(0.0, now - grace_end) if st == "late" else 0.0,
		"left_hours": maxf(0.0, late_end - now),
	}


func _apply_results(lines: Array) -> void:
	if not lines.is_empty() and apply.is_valid():
		apply.call(lines)


func _slot_of(meeting: Dictionary) -> int:
	for i in _meetings.size():
		if is_same(_meetings[i], meeting):
			return i
	return -1


## Player arrives for an arranged meeting (by person ID or meeting ID).
## Returns `{ok, status: "on_time"|"late"|"early"|"stood_up"|"claimed"|"none", late_by?, wait_hours?, do?, meeting?}`.
func arrive(who_or_id: String, place := "", now_h := NAN) -> Dictionary:
	var idx := _find_meeting_index(who_or_id, place)
	if idx < 0:
		return {"ok": false, "status": "none"}
	var m: Dictionary = _meetings[idx]
	var who := str(m.who)
	if _claims.has(who):
		return {"ok": false, "status": "claimed", "owner": str(_claims[who].owner), "meeting": m.duplicate(true)}
	var now := _resolve_now(now_h)
	var start_h := float(m.at) - float(m.early)
	var grace_end := float(m.at) + float(m.grace)
	var late_end := grace_end + float(m.late)
	if now < start_h - 1e-6:
		return {"ok": false, "status": "early", "wait_hours": start_h - now, "meeting": m.duplicate(true)}
	if now > late_end + 1e-6:
		_meetings.remove_at(idx)
		m["status"] = "stood_up"
		var stood_snap := m.duplicate(true)
		meeting_stood_up.emit(stood_snap)
		_apply_results(m.on_stood_up)
		return {"ok": false, "status": "stood_up", "meeting": stood_snap}
	_meetings.remove_at(idx)
	var is_late := now > grace_end + 1e-6
	var late_by := maxf(0.0, now - grace_end) if is_late else 0.0
	m["status"] = "late" if is_late else "on_time"
	var snap := m.duplicate(true)
	var result := {
		"ok": true,
		"status": "late" if is_late else "on_time",
		"late_by": late_by,
		"do": _filter_actions(m.do),
		"meeting": snap,
	}
	meeting_attended.emit(snap, result.duplicate(true))
	_apply_results(m.on_late if is_late else m.on_attend)
	return result


func cancel_meeting(who_or_id: String, reason := "cancelled") -> bool:
	var idx := _find_meeting_index(who_or_id)
	if idx < 0:
		return false
	var m: Dictionary = _meetings[idx]
	_meetings.remove_at(idx)
	meeting_cancelled.emit(m.duplicate(true), reason)
	return true


## Frame-rate independent update: advances arranged meetings (ready / late / stood up / mission yield)
## and emits `moved` whenever any person's effective place changes.
func tick(now_h := NAN) -> void:
	var now := _resolve_now(now_h)
	# In the order of their hours, so that the outcome does not hang on the size of a step. Over a copy, and each
	# asked for again: whoever hears a signal may arrive, cancel or arrange at once.
	var due := _meetings.duplicate()
	due.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a.at), float(b.at)):
			return float(a.at) < float(b.at)
		return int(a.order) < int(b.order))
	for m: Dictionary in due:
		if _slot_of(m) < 0:
			continue
		var who := str(m.who)
		var start_h := float(m.at) - float(m.early)
		var grace_end := float(m.at) + float(m.grace)
		var late_end := grace_end + float(m.late)
		if now < start_h - 1e-6:
			continue
		if _claims.has(who):
			_meetings.remove_at(_slot_of(m))
			meeting_yielded.emit(m.duplicate(true), str(_claims[who].owner))
			continue
		if now > late_end + 1e-6:
			m["status"] = "stood_up"
			_meetings.remove_at(_slot_of(m))
			meeting_stood_up.emit(m.duplicate(true))
			_apply_results(m.on_stood_up)
			continue
		if str(m.status) == "scheduled":
			m["status"] = "waiting"
			meeting_ready.emit(m.duplicate(true))
		if _slot_of(m) >= 0 and now > grace_end + 1e-6 and float(m.late) > 0.0 and str(m.status) != "late":
			m["status"] = "late"
			meeting_late.emit(m.duplicate(true))

	# Emit `moved` when any tracked person changes their current place.
	var tracked := {}
	for who: String in _people:
		tracked[who] = true
	for who: String in _last_place:
		tracked[who] = true
	for m: Dictionary in _meetings:
		tracked[str(m.who)] = true
	for who: String in tracked:
		var info := where(who, now)
		var cur_place := str(info.get("place", ""))
		var prev_place := str(_last_place.get(who, ""))
		if cur_place != prev_place:
			_last_place[who] = cur_place
			moved.emit(who, prev_place, cur_place, info)


# -- Plain-word integration with `journey/line.gd` (`ask` / `perform`) --

## Plain-word conditions:
##   `at <who> <place>`, `available <who>`, `can_do <who> <action>`,
##   `claimed <who> [owner]`, `meeting <who> [status]`
func ask(words: PackedStringArray) -> bool:
	if words.size() < 2:
		return false
	match words[0]:
		"at":
			return words.size() >= 3 and str(where(words[1]).get("place", "")) == words[2]
		"available":
			return not where(words[1]).is_empty()
		"can_do":
			return words.size() >= 3 and can_do(words[1], words[2])
		"claimed":
			if not _claims.has(words[1]):
				return false
			return words.size() < 3 or str(_claims[words[1]].owner) == words[2]
		"meeting":
			var st := meeting_status(words[1])
			if str(st.status) == "none":
				return false
			return words.size() < 3 or str(st.status) == words[2]
	return false


## Plain-word results:
##   `claim <who> <owner> [place]`, `release <who> [owner]`,
##   `meet <who> <place> <in_hours> [grace] [late]`, `cancel_meeting <who>`
func perform(words: PackedStringArray) -> bool:
	if words.size() < 2:
		return false
	match words[0]:
		"claim":
			if words.size() < 3:
				return false
			claim(words[1], words[2], words[3] if words.size() > 3 else "")
			return true
		"release":
			release(words[1], words[2] if words.size() > 2 else "")
			return true
		"meet":
			if words.size() < 4:
				return false
			var opts := {}
			if words.size() > 4:
				opts["grace"] = float(words[4])
			if words.size() > 5:
				opts["late"] = float(words[5])
			arrange(words[1], words[2], now_hours() + float(words[3]), opts)
			return true
		"cancel_meeting":
			cancel_meeting(words[1])
			return true
	return false


func snapshot() -> Dictionary:
	return {
		"claims": _claims.duplicate(true),
		"meetings": _meetings.duplicate(true),
		"last_place": _last_place.duplicate(true),
		"seq": _seq,
	}


func restore(from: Dictionary) -> void:
	reset()
	if from.is_empty():
		return
	if from.get("claims") is Dictionary:
		for k in from.claims:
			var row: Variant = from.claims[k]
			if row is Dictionary and row.has("owner"):
				_claims[str(k)] = {"owner": str(row.owner), "place": str(row.get("place", ""))}
	if from.get("meetings") is Array:
		for raw in from.meetings:
			if not (raw is Dictionary) or not raw.has("who") or not raw.has("place") or not raw.has("at"):
				continue
			if not (raw.at is int or raw.at is float) or not is_finite(raw.at): continue
			var order := int(raw.order) if raw.get("order") is int or raw.get("order") is float else _seq
			_meetings.append({
				"id": str(raw.get("id", "%s@%s#%d" % [str(raw.who), str(raw.place), order])),
				"who": str(raw.who),
				"place": str(raw.place),
				"at": float(raw.at),
				"early": _window(raw.get("early"), default_early),
				"grace": _window(raw.get("grace"), default_grace),
				"late": _window(raw.get("late"), default_late),
				"do": (raw.get("do", []) as Array).duplicate(true) if raw.get("do") is Array else [],
				"on_attend": (raw.get("on_attend", []) as Array).duplicate(true) if raw.get("on_attend") is Array else [],
				"on_late": (raw.get("on_late", []) as Array).duplicate(true) if raw.get("on_late") is Array else [],
				"on_stood_up": (raw.get("on_stood_up", []) as Array).duplicate(true) if raw.get("on_stood_up") is Array else [],
				"data": (raw.get("data", {}) as Dictionary).duplicate(true) if raw.get("data") is Dictionary else {},
				"status": str(raw.get("status", "scheduled")),
				"order": order,
			})
			_seq = maxi(_seq, order + 1)
	if from.get("last_place") is Dictionary:
		for k in from.last_place:
			_last_place[str(k)] = str(from.last_place[k])
	if from.get("seq") is int or from.get("seq") is float:
		_seq = maxi(_seq, int(from.seq))


static func _window(value, fallback: float) -> float:
	return maxf(0.0, value) if (value is float or value is int) and is_finite(value) else fallback

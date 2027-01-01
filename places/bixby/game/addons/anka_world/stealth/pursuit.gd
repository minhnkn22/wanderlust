extends RefCounted
## One search: the single authority for stars, heat, cooling, disguise/suspicion
## evaluation, data-driven zones and data-driven offences.
## Feed the same evaluation to guards and to the player display.

const DEFAULT_VERDICTS := [0.08, 0.20, 0.68]

var _rules: Dictionary
var _peak := 0
var _duration := 0.0
var _left := 0.0
var _described := {}
var _outfit := ""
var _wanted := 0.0
var _zones: Array[Dictionary] = []
var _offence_counts := {}
var _offence_times := {}


func _init(rules: Dictionary) -> void:
	_rules = rules
	_compile_zones(rules.get("zones", []))


func _compile_zones(raw: Variant) -> void:
	_zones.clear()
	var list: Array = []
	if raw is Array:
		for item in raw:
			if item is Dictionary:
				list.append(item.duplicate(true))
	elif raw is Dictionary:
		for id in raw:
			if raw[id] is Dictionary:
				var z: Dictionary = raw[id].duplicate(true)
				if not z.has("id"):
					z["id"] = str(id)
				list.append(z)
	for i in list.size():
		var z: Dictionary = list[i]
		var poly := PackedVector2Array()
		if z.has("polygon") and z.polygon is Array:
			for pt in z.polygon:
				if pt is Vector2:
					poly.append(pt)
				elif pt is Array and pt.size() >= 2:
					poly.append(Vector2(float(pt[0]), float(pt[1])))
		elif z.has("box") and z.box is Array and z.box.size() >= 4:
			var x0 := float(z.box[0])
			var z0 := float(z.box[1])
			var x1 := float(z.box[2])
			var z1 := float(z.box[3])
			poly.append(Vector2(x0, z0))
			poly.append(Vector2(x1, z0))
			poly.append(Vector2(x1, z1))
			poly.append(Vector2(x0, z1))
		if poly.size() < 3:
			continue
		var min_x := INF
		var min_z := INF
		var max_x := -INF
		var max_z := -INF
		for p in poly:
			min_x = minf(min_x, p.x)
			min_z = minf(min_z, p.y)
			max_x = maxf(max_x, p.x)
			max_z = maxf(max_z, p.y)
		_zones.append({
			"id": str(z.get("id", "zone_%d" % i)),
			"poly": poly,
			"bounds": Rect2(Vector2(min_x, min_z), Vector2(max_x - min_x, max_z - min_z)),
			"min_y": float(z.get("min_y", -INF)),
			"max_y": float(z.get("max_y", INF)),
			"priority": int(z.get("priority", 0)),
			"order": i,
			"data": z,
		})
	_zones.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.priority != b.priority:
			return a.priority > b.priority
		return a.order < b.order
	)


## Whether `hour` (0..24) falls inside `[from, to]`, wrapping cleanly over midnight.
static func in_hours(hour: float, window: Array) -> bool:
	if window.size() < 2:
		return true
	var h := fposmod(hour, 24.0)
	var start := fposmod(float(window[0]), 24.0)
	var stop := fposmod(float(window[1]), 24.0)
	if is_equal_approx(start, stop):
		return true
	if start < stop:
		return h >= start and h < stop
	return h >= start or h < stop


## All data-defined zones containing `pos` (Vector3 or Vector2 XZ), in priority order.
func zones_at(pos: Variant, hour := -1.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _zones.is_empty():
		return out
	var p2: Vector2
	var py := 0.0
	var check_y := false
	if pos is Vector3:
		p2 = Vector2(pos.x, pos.z)
		py = pos.y
		check_y = true
	elif pos is Vector2:
		p2 = pos
	else:
		return out
	for z in _zones:
		if check_y and (py < z.min_y or py > z.max_y):
			continue
		var b: Rect2 = z.bounds
		if p2.x < b.position.x or p2.y < b.position.y or p2.x > b.end.x or p2.y > b.end.y:
			continue
		if not Geometry2D.is_point_in_polygon(p2, z.poly):
			continue
		var data: Dictionary = z.data
		if hour >= 0.0 and data.has("hours") and data.hours is Array and not in_hours(hour, data.hours):
			continue
		out.append(data)
	return out


## Highest-priority data-defined zone at `pos`, or `{}`.
func zone_at(pos: Variant, hour := -1.0) -> Dictionary:
	var hits := zones_at(pos, hour)
	return hits[0] if not hits.is_empty() else {}


## Whether `outfit` and `passes` (Array of ids or Dictionary of id -> bool) are allowed in `zone`.
static func zone_allowed(zone: Dictionary, outfit: String, passes: Variant = [], hour := -1.0) -> bool:
	if zone.is_empty():
		return true
	if float(zone.get("weight", 0.0)) <= 0.0:
		return true
	if hour >= 0.0 and zone.has("open_hours") and zone.open_hours is Array:
		if in_hours(hour, zone.open_hours):
			return true
	if hour >= 0.0 and zone.has("hours") and zone.hours is Array:
		if not in_hours(hour, zone.hours):
			return true
	var allowed_outfits: Array = zone.get("allowed_outfits", [])
	if outfit != "" and outfit in allowed_outfits:
		return true
	var allowed_passes: Array = zone.get("allowed_passes", [])
	if not allowed_passes.is_empty():
		if passes is Array:
			for p in allowed_passes:
				if p in passes:
					return true
		elif passes is Dictionary:
			for p in allowed_passes:
				if bool(passes.get(p, false)):
					return true
	return false


## Never above the stars given: 3 * t / t can come out a hair above 3 and round up.
func level() -> int:
	return mini(_peak, ceili(_peak * _left / _duration)) if _left > 0.0 else 0


## Whether this outfit is still remembered from an earlier sighting.
func recognised(outfit: String) -> bool:
	return _described.get(outfit, 0) > 0


func alert(stars: int, seconds: float, outfit := "", chapter := 0) -> void:
	if stars <= 0 or seconds <= 0.0:
		return
	var cap: int = int(_rules.get("max_stars", 0))
	var capped: int = mini(cap, stars) if cap > 0 else stars
	_peak = maxi(capped, level())
	_duration = maxf(seconds, _left)
	_left = _duration
	if outfit == "":
		return
	var remember: float = float(_rules.get("remember_seconds", 0))
	if remember > 0.0:
		_described[outfit] = remember
	if chapter >= int(_rules.get("wanted_from", 0)):
		_outfit = outfit
		_wanted = float(_rules.get("wanted_seconds", 0))


func wanted(outfit: String) -> bool:
	return _wanted > 0 and outfit == _outfit and level() >= int(_rules.get("wanted_level", 2))


func tick(dt: float, seen: bool, outfit := "", cover := "", cooling_scale := 1.0) -> void:
	if dt <= 0.0:
		return
	var elapsed := dt
	if seen and _left > 0.0:
		_left = _duration
	elif not seen:
		elapsed *= maxf(0.0, float(_rules.get("cooling", {}).get(cover, 1.0)) * maxf(0.0, cooling_scale))
		_left = maxf(0.0, _left - elapsed)
	if level() < int(_rules.get("wanted_level", 2)):
		_wanted = 0.0
	elif seen and outfit == _outfit and _wanted > 0.0:
		_wanted = float(_rules.get("wanted_seconds", 0.0))
	else:
		_wanted = maxf(0.0, _wanted - elapsed)
	if level() == 0 and not _offence_counts.is_empty():
		_offence_counts.clear()
	if _described.is_empty():
		return
	for id: String in _described.keys():
		if seen and id == outfit:
			_described[id] = float(_rules.get("remember_seconds", 0))
		else:
			_described[id] -= elapsed
		if _described[id] <= 0:
			_described.erase(id)


## Report a witnessed offence by data table id (`event` or `group.event`).
## Supports windowed sprees (`escalate.window_seconds`) and per-pursuit counts (`escalate.count`).
func report_offence(event_id: String, witnessed: bool, outfit := "", chapter := 0,
		now_s := 0.0, at := Vector3.ZERO, hour := -1.0) -> Dictionary:
	var zone := zone_at(at, hour)
	if not witnessed:
		return {"reported": false, "event": event_id, "stars": 0, "seconds": 0.0,
			"level": level(), "zone": zone, "rule": {}, "group": ""}
	var found := _lookup_offence(event_id)
	if found.is_empty():
		return {"reported": false, "event": event_id, "stars": 0, "seconds": 0.0,
			"level": level(), "zone": zone, "rule": {}, "group": ""}
	var rule: Dictionary = found.rule
	var effective_id: String = found.id
	var group: String = found.group
	if rule.has("escalate") and rule.escalate is Dictionary:
		var esc: Dictionary = rule.escalate
		var need: int = int(esc.get("count", 2))
		var key: String = group + "." + effective_id if group != "" else effective_id
		if esc.has("window_seconds"):
			var win: float = float(esc.window_seconds)
			var times: Array = _offence_times.get(key, [])
			while not times.is_empty() and now_s - float(times.front()) > win:
				times.pop_front()
			times.append(now_s)
			if times.size() > need:
				times.pop_front()
			_offence_times[key] = times
			if times.size() >= need:
				rule = esc
				effective_id = str(esc.get("id", effective_id))
		else:
			var count: int = int(_offence_counts.get(key, 0)) + 1
			_offence_counts[key] = count
			if count >= need:
				rule = esc
				effective_id = str(esc.get("id", effective_id))
	var stars: int = int(rule.get("stars", level() + int(rule.get("add_stars", 0))))
	var cap: int = int(_rules.get("max_stars", 0))
	if cap > 0:
		stars = mini(cap, stars)
	var seconds: float = float(rule.get("seconds", 0.0))
	if stars > 0 and seconds > 0.0:
		alert(stars, seconds, outfit, chapter)
	return {
		"reported": stars > 0 and seconds > 0.0,
		"event": effective_id,
		"stars": stars,
		"seconds": seconds,
		"level": level(),
		"zone": zone,
		"rule": rule,
		"group": group,
	}


func _lookup_offence(event_id: String) -> Dictionary:
	var table: Dictionary = _rules.get("offences", {})
	if table.is_empty():
		return {}
	if table.has(event_id) and table[event_id] is Dictionary and (
			table[event_id].has("seconds") or table[event_id].has("stars") or table[event_id].has("add_stars")):
		return {"id": event_id, "group": "", "rule": table[event_id]}
	var group := ""
	var event := event_id
	if event_id.contains("."):
		group = event_id.get_slice(".", 0)
		event = event_id.get_slice(".", event_id.get_slice_count(".") - 1)
	for key: String in table:
		if group != "" and group != key:
			continue
		var entry = table[key]
		if entry is Dictionary and entry.has(event) and entry[event] is Dictionary:
			return {"id": event, "group": key, "rule": entry[event]}
	return {}


## Crowd and pace-matched company blending, 0 (exposed) to 1 (blended).
## `neighbours`: Array of `{"pos": Vector3, "vel": Vector3}` (or Vector3 positions).
static func blend_in(pos: Vector3, vel: Vector3, neighbours: Array, context := {}, cfg := {}) -> Dictionary:
	if bool(context.get("blend_blocked", false)):
		return {"blend": 0.0, "blended": false, "company_pace": 0.0, "companions": 0}
	var goes_under: float = float(cfg.get("threshold", 0.6))
	if bool(context.get("cover_action", false)):
		return {"blend": 1.0, "blended": true, "company_pace": 0.0, "companions": 0}
	var close_r: float = float(cfg.get("close_radius", 4.5))
	var edge_r: float = float(cfg.get("edge_radius", 7.0))
	var company_r: float = float(cfg.get("company_radius", 3.2))
	var edge_cap: float = float(cfg.get("edge_cap", 1.8))
	var max_blend_speed: float = float(cfg.get("max_speed", 3.6))
	var pace_tol: float = float(cfg.get("pace_tolerance", 0.8))
	var pace_ratio: float = float(cfg.get("pace_ratio", 0.45))
	var going := Vector3(vel.x, 0.0, vel.z)
	var speed := going.length()
	if speed > max_blend_speed:
		return {"blend": 0.0, "blended": false, "company_pace": 0.0, "companions": 0}
	var moving := speed > 0.5
	var dir := going / speed if moving else Vector3.ZERO
	var close_r2 := close_r * close_r
	var edge_r2 := edge_r * edge_r
	var company_r2 := company_r * company_r
	var close_sum := 0.0
	var edge_sum := 0.0
	var along := 0
	var company_pace := 0.0
	for n in neighbours:
		var n_pos: Vector3
		var n_vel := Vector3.ZERO
		if n is Dictionary:
			n_pos = n.get("pos", Vector3.ZERO)
			n_vel = n.get("vel", Vector3.ZERO)
		elif n is Vector3:
			n_pos = n
		else:
			continue
		var dx := n_pos.x - pos.x
		var dz := n_pos.z - pos.z
		var d2 := dx * dx + dz * dz
		if d2 > edge_r2:
			continue
		var much := 1.0
		var nv := Vector3(n_vel.x, 0.0, n_vel.z)
		var n_speed := nv.length()
		if moving:
			if n_speed > 0.5:
				var same_dir := dir.dot(nv / n_speed) > 0.75
				var pace_diff := absf(speed - n_speed)
				var allowed_diff := maxf(pace_tol, n_speed * pace_ratio)
				if same_dir and pace_diff <= allowed_diff:
					much = 1.4
					if d2 <= company_r2:
						along += 1
						company_pace += n_speed
				elif pace_diff > allowed_diff * 1.5:
					much = 0.35
			elif speed > 2.2:
				# Briskly moving past stationary bystanders stands out.
				much = 0.35
		if d2 <= close_r2:
			close_sum += much
		else:
			edge_sum += 0.6 * much
	if along > 0:
		company_pace /= float(along)
	var total := (close_sum + minf(edge_sum, edge_cap)) * maxf(0.0, float(context.get("crowd_scale", 1.0)))
	var value := clampf((total - 0.75) / 2.25, 0.0, 1.0)
	return {
		"blend": value,
		"blended": value >= goes_under,
		"company_pace": company_pace,
		"companions": along,
	}


## Combine independent signs, zones, weapon range, and crowd blending into one
## result shared by every guard and by the player display.
## Existing callers using `evaluate(outfit, signs, blend)` see identical score & reason.
func evaluate(outfit: String, signs: Array, blend := 0.0, context := {}) -> Dictionary:
	var entries := {}
	var sign_defs: Dictionary = _rules.get("signs", {})
	var weight_defs: Dictionary = _rules.get("weights", {})
	for item in signs:
		if item is String:
			_add_sign(entries, item, _sign_weight(item, sign_defs, weight_defs),
				_sign_why(item, sign_defs), _sign_help(item, sign_defs), _sign_range(item, sign_defs))
		elif item is Dictionary:
			var sid := str(item.get("id", item.get("why", "")))
			if sid == "":
				continue
			var w: float = float(item.get("weight", _sign_weight(sid, sign_defs, weight_defs)))
			var why: String = str(item.get("why", _sign_why(sid, sign_defs)))
			var help: String = str(item.get("help", _sign_help(sid, sign_defs)))
			var r: float = float(item.get("range", _sign_range(sid, sign_defs)))
			_add_sign(entries, sid, w, why, help, r)
	if recognised(outfit):
		_add_sign(entries, "recognised", _sign_weight("recognised", sign_defs, weight_defs),
			_sign_why("recognised", sign_defs), _sign_help("recognised", sign_defs), -1.0)
	if wanted(outfit):
		_add_sign(entries, "wanted", _sign_weight("wanted", sign_defs, weight_defs),
			_sign_why("wanted", sign_defs), _sign_help("wanted", sign_defs), -1.0)
	var matched_zone := {}
	var trespassing := false
	if context.has("pos"):
		var hour := float(context.get("hour", -1.0))
		var passes = context.get("passes", [])
		var hits := zones_at(context.pos, hour)
		if not hits.is_empty():
			matched_zone = hits[0]
		for z in hits:
			if not zone_allowed(z, outfit, passes, hour):
				trespassing = true
				var z_id := str(z.get("sign_id", z.get("id", "zone")))
				var z_w := float(z.get("weight", _sign_weight(z_id, sign_defs, weight_defs)))
				var z_why := str(z.get("why", _sign_why(z_id, sign_defs)))
				var z_help := str(z.get("help", _zone_help(z, context.get("owned_outfits", []))))
				_add_sign(entries, z_id, z_w, z_why, z_help, -1.0)
				break
	var weapon_range := 0.0
	if context.has("weapon") and context.weapon is Dictionary and not context.weapon.is_empty():
		var w_info: Dictionary = context.weapon
		var w_id := str(w_info.get("id", "weapon"))
		var w_r := float(w_info.get("range", INF))
		var w_weight := float(w_info.get("weight", _sign_weight(w_id, sign_defs, weight_defs)))
		if w_weight <= 0.0:
			w_weight = 1.0
		if w_r > 0.0:
			weapon_range = maxf(weapon_range, w_r)
			_add_sign(entries, w_id, w_weight,
				str(w_info.get("why", _sign_why(w_id, sign_defs))),
				str(w_info.get("help", _sign_help(w_id, sign_defs))), w_r)
	for entry: Dictionary in entries.values():
		var r: float = entry.range
		if r > 0.0:
			weapon_range = maxf(weapon_range, r)
	var blend_info := {"blend": clampf(blend, 0.0, 1.0), "blended": false, "company_pace": 0.0, "companions": 0}
	if context.has("neighbours") and context.neighbours is Array:
		var blend_cfg: Dictionary = _rules.get("blend", {})
		var max_w_range := float(blend_cfg.get("max_weapon_range", 10.0))
		var blocked := bool(context.get("blend_blocked", false)) or trespassing or weapon_range > max_w_range
		var b_ctx: Dictionary = context.duplicate()
		b_ctx["blend_blocked"] = blocked
		blend_info = blend_in(context.get("pos", Vector3.ZERO), context.get("vel", Vector3.ZERO),
			context.neighbours, b_ctx, blend_cfg)
		blend_info.blend = maxf(blend_info.blend, clampf(blend, 0.0, 1.0)) if not blocked else clampf(blend, 0.0, 1.0)
	else:
		var goes_under := float(_rules.get("blend", {}).get("threshold", 0.6))
		blend_info.blended = blend_info.blend >= goes_under
	var base_clear := 1.0
	var base_worst := 0.0
	var base_reason := ""
	var tokens: Array[Dictionary] = []
	var ranged: Array[Dictionary] = []
	for entry: Dictionary in entries.values():
		var w := clampf(float(entry.weight), 0.0, 1.0)
		var r: float = float(entry.range)
		var token := {"id": entry.id, "weight": w, "why": entry.why, "help": entry.help}
		if r > 0.0:
			token["range"] = r
		if w > 0.0:
			tokens.append(token)
		if r > 0.0 and not is_inf(r):
			ranged.append(token)
		else:
			base_clear *= 1.0 - w
			if w > base_worst:
				base_worst = w
				base_reason = entry.id
	tokens.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.weight != b.weight:
			return a.weight > b.weight
		return a.id < b.id
	)
	var unmistakable := float(_rules.get("unmistakable", 0.9))
	var blend_cap := clampf(float(_rules.get("blend_cap", 1.0)), 0.0, 1.0)
	var base_score := 1.0 - base_clear
	if base_worst < unmistakable:
		base_score *= 1.0 - clampf(blend_info.blend, 0.0, 1.0) * blend_cap
	var report := {
		"score": base_score,
		"base_score": base_score,
		"base_clear": base_clear,
		"base_worst": base_worst,
		"reason": base_reason,
		"tokens": tokens,
		"ranged": ranged,
		"blend": blend_info.blend,
		"blended": blend_info.blended,
		"company_pace": blend_info.company_pace,
		"zone": matched_zone,
		"trespassing": trespassing,
		"weapon_range": weapon_range,
		"unmistakable": unmistakable,
		"blend_cap": blend_cap,
		"verdicts": _rules.get("verdicts", DEFAULT_VERDICTS),
	}
	if context.has("distance"):
		var dist := float(context.distance)
		var at_d := _combine_at(report, dist, base_clear, base_worst, base_reason)
		report.score = at_d.score
		report.reason = at_d.reason
	report["verdict"] = verdict_of(report.score, report.verdicts)
	return report


static func _combine_at(report: Dictionary, distance: float, base_clear: float,
		base_worst: float, base_reason: String) -> Dictionary:
	var clear := base_clear
	var worst := base_worst
	var reason := base_reason
	for tok: Dictionary in report.get("ranged", []):
		if distance <= float(tok.get("range", 0.0)):
			var w := float(tok.weight)
			clear *= 1.0 - w
			if w > worst:
				worst = w
				reason = tok.id
	var score := 1.0 - clear
	if worst < float(report.get("unmistakable", 0.9)):
		score *= 1.0 - clampf(float(report.get("blend", 0.0)), 0.0, 1.0) * float(report.get("blend_cap", 1.0))
	return {"score": score, "reason": reason}


## Exact suspicion score seen by an observer `distance` metres away, from the
## same `evaluate()` report shown on the player display.
static func score_at(report: Dictionary, distance: float) -> float:
	var ranged: Array = report.get("ranged", [])
	if ranged.is_empty():
		return float(report.get("base_score", report.get("score", 0.0)))
	var any_near := false
	for tok: Dictionary in ranged:
		if distance <= float(tok.get("range", 0.0)):
			any_near = true
			break
	if not any_near:
		return float(report.get("base_score", report.get("score", 0.0)))
	var base_clear := float(report.get("base_clear", 1.0 - float(report.get("base_score", report.get("score", 0.0)))))
	var base_worst := float(report.get("base_worst", 0.0))
	return _combine_at(report, distance, base_clear, base_worst, str(report.get("reason", ""))).score


## Discrete observer verdict for a score: 0 ignore, 1 curious, 2 challenge, 3 hostile.
static func verdict_of(score: float, thresholds: Array = DEFAULT_VERDICTS) -> int:
	if thresholds.size() < 3:
		thresholds = DEFAULT_VERDICTS
	if score < float(thresholds[0]):
		return 0
	if score < float(thresholds[1]):
		return 1
	if score < float(thresholds[2]):
		return 2
	return 3


static func verdict_at(report: Dictionary, distance: float) -> int:
	return verdict_of(score_at(report, distance), report.get("verdicts", DEFAULT_VERDICTS))


static func _add_sign(entries: Dictionary, id: String, weight: float, why: String, help: String, rng_m: float) -> void:
	if entries.has(id):
		var cur: Dictionary = entries[id]
		if weight > cur.weight:
			cur.weight = weight
			cur.why = why
			cur.help = help
		if rng_m > cur.range:
			cur.range = rng_m
		return
	entries[id] = {"id": id, "weight": weight, "why": why, "help": help, "range": rng_m}


static func _sign_weight(id: String, sign_defs: Dictionary, weight_defs: Dictionary) -> float:
	if sign_defs.has(id) and sign_defs[id] is Dictionary and sign_defs[id].has("weight"):
		return float(sign_defs[id].weight)
	return float(weight_defs.get(id, 0.0))


static func _sign_why(id: String, sign_defs: Dictionary) -> String:
	if sign_defs.has(id) and sign_defs[id] is Dictionary and sign_defs[id].has("why"):
		return str(sign_defs[id].why)
	return id


static func _sign_help(id: String, sign_defs: Dictionary) -> String:
	if sign_defs.has(id) and sign_defs[id] is Dictionary and sign_defs[id].has("help"):
		return str(sign_defs[id].help)
	return ""


static func _sign_range(id: String, sign_defs: Dictionary) -> float:
	if sign_defs.has(id) and sign_defs[id] is Dictionary and sign_defs[id].has("range"):
		return float(sign_defs[id].range)
	return -1.0


static func _zone_help(zone: Dictionary, owned_outfits: Array) -> String:
	var allowed: Array = zone.get("allowed_outfits", [])
	for id in owned_outfits:
		if id in allowed:
			return "wear:" + str(id)
	var passes: Array = zone.get("allowed_passes", [])
	if not passes.is_empty():
		return "pass:" + str(passes[0])
	return "leave"


func state() -> Dictionary:
	var out := {"peak": _peak, "duration": _duration, "left": _left,
		"described": _described.duplicate(), "outfit": _outfit, "wanted": _wanted}
	if not _offence_counts.is_empty():
		out["offence_counts"] = _offence_counts.duplicate()
	if not _offence_times.is_empty():
		out["offence_times"] = _offence_times.duplicate(true)
	return out


func restore(data: Dictionary) -> void:
	capture()
	_peak = maxi(0, int(data.get("peak", 0)))
	_duration = maxf(0, float(data.get("duration", 0)))
	_left = clampf(float(data.get("left", 0)), 0, _duration)
	_outfit = str(data.get("outfit", ""))
	if _outfit != "":
		_wanted = maxf(0, float(data.get("wanted", 0)))
	var timers: Dictionary = data.get("described", {})
	for id: String in timers:
		_described[id] = maxf(0, float(timers[id]))
	var counts: Dictionary = data.get("offence_counts", {})
	for k: String in counts:
		_offence_counts[k] = maxi(0, int(counts[k]))
	var times: Dictionary = data.get("offence_times", {})
	for k: String in times:
		if times[k] is Array:
			var arr: Array = []
			for t in times[k]:
				arr.append(float(t))
			_offence_times[k] = arr


func capture() -> void:
	_left = 0
	_duration = 0
	_peak = 0
	_described.clear()
	_outfit = ""
	_wanted = 0
	_offence_counts.clear()
	_offence_times.clear()

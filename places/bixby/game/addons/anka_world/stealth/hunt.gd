extends RefCounted
## What a group of guards knows: last seen place, search places that spread with
## time, finding a shooter from shot lines and bangs, oddities (doors, bodies,
## missing colleagues), delayed telling between guards, and giving up.
## Works WITH pursuit.gd, which stays the single authority for stars and cooling.

const Senses := preload("senses.gd")

const DEFAULT_INITIAL_RADIUS := 8.0
const DEFAULT_SPREAD_RATE := 1.2
const DEFAULT_MAX_RADIUS := 42.0
const DEFAULT_SPOT_COOLDOWN := 60.0
const DEFAULT_MIN_SEPARATION := 5.0
const DEFAULT_MUZZLE_RADIUS := 75.0
const DEFAULT_CRACK_RADIUS := 170.0
const DEFAULT_SHOT_FAR := 240.0
const DEFAULT_SHOT_STRETCH := 35.0
const DEFAULT_SAME_ORIGIN := 22.0
const DEFAULT_SAME_WINDOW := 90.0
const DEFAULT_SHOT_DURATION := 180.0
const DEFAULT_BODY_GROUP_RADIUS := 14.0
const DEFAULT_RELAY_DELAY := 0.5
const DEFAULT_RELAY_SPEED := 60.0
const DEFAULT_MAX_ODDITIES := 32

var pursuit: RefCounted
var rules: Dictionary
var rng := RandomNumberGenerator.new()

var clock := 0.0
var active := false
var last_seen := Vector3.INF
var last_seen_at := -INF
var last_velocity := Vector3.ZERO
var last_seen_by := ""

## Pending delayed deliveries: [{delay, type, to, at, how, kind, from}]
var pending: Array[Dictionary] = []
## Things out of place: [{id, at, kind, seen, hidden, lethal, found_at, found_by, since}]
var oddities: Array[Dictionary] = []
## Guard ids already reported missing so each triggers once.
var reported_missing := {}
## Active shot-line search: {} when idle, else {to, back, shots, origin, left, sectors}
var shot_line := {}
## Remembered shooting origins: [{at, count, when}]
var remembered_origins: Array[Dictionary] = []
## Known high perches (roofs/platforms) for shot attribution: Array[Vector3]
var perches: Array[Vector3] = []
## Known hiding spots for search sweeps: [{id, at, looked}]
var hiding_spots: Array[Dictionary] = []
## Active search claims by guard id: guard_id -> {at, kind, sector_index}
var claims := {}

var _oddity_undo := {} # id -> Callable (runtime only, not persisted)
var _was_hot := false


func _init(pursuit_ref: RefCounted = null, config := {}) -> void:
	pursuit = pursuit_ref
	rules = config
	rng.seed = int(config.get("seed", 77))


func has_last_seen() -> bool:
	return last_seen.is_finite() and last_seen_at > -1e12


func note_sighting(at: Vector3, velocity := Vector3.ZERO, by_id := "") -> void:
	last_seen = at
	last_seen_at = clock
	last_velocity = velocity
	last_seen_by = by_id
	active = true
	claims.clear()


## Current search radius around `last_seen`, expanding with elapsed time since sighting.
func search_radius(now := -1.0) -> float:
	var initial := float(rules.get("initial_radius", DEFAULT_INITIAL_RADIUS))
	if not has_last_seen():
		return initial
	var t := clock if now < 0.0 else now
	var age := maxf(0.0, t - last_seen_at)
	var rate := float(rules.get("spread_rate", DEFAULT_SPREAD_RATE))
	var cap := float(rules.get("max_radius", DEFAULT_MAX_RADIUS))
	return minf(cap, initial + age * rate)


func register_hiding_spot(id: String, at: Vector3) -> void:
	for s in hiding_spots:
		if s.id == id:
			s.at = at
			return
	hiding_spots.append({"id": id, "at": at, "looked": -9999.0})


func clear_hiding_spots() -> void:
	hiding_spots.clear()


func register_perch(at: Vector3) -> void:
	for p in perches:
		if p.distance_squared_to(at) < 1.0:
			return
	perches.append(at)


## Claim the next search point for `guard_id`:
## 1) unclaimed shot-line sector, 2) unvisited hiding spot within current search radius,
## 3) expanding ring sample around `last_seen` (snapped via optional `floor_cb`).
func next_search_point(guard_id: String, guard_pos: Vector3, floor_cb := Callable()) -> Dictionary:
	# 1. Active shot-line sectors first.
	if not shot_line.is_empty():
		var sectors: Array = shot_line.get("sectors", [])
		for i in sectors.size():
			var s: Dictionary = sectors[i]
			if s.done or (s.by != "" and s.by != guard_id):
				continue
			s.by = guard_id
			var goal: Vector3 = s.high if s.high != null else s.at
			goal = _snap_floor(goal, floor_cb)
			var claim := {"at": goal, "kind": "shot_sector", "sector_index": i, "spot_id": ""}
			claims[guard_id] = claim
			return claim
	if not has_last_seen():
		return {}
	var radius := search_radius()
	var cooldown := float(rules.get("spot_cooldown", DEFAULT_SPOT_COOLDOWN))
	# 2. Unchecked hiding spots within current search radius.
	var best_spot: Dictionary = {}
	var best_score := INF
	for s in hiding_spots:
		if clock - float(s.looked) < cooldown:
			continue
		var s_at: Vector3 = s.at
		var d_last: float = s_at.distance_to(last_seen)
		if d_last > radius:
			continue
		var score: float = d_last + 0.4 * s_at.distance_to(guard_pos)
		if score < best_score:
			best_score = score
			best_spot = s
	if not best_spot.is_empty():
		best_spot.looked = clock
		var at: Vector3 = _snap_floor(best_spot.at, floor_cb)
		var claim := {"at": at, "kind": "hiding_spot", "sector_index": -1, "spot_id": best_spot.id}
		claims[guard_id] = claim
		return claim
	# 3. Expanding ring sample around `last_seen`, separated from other guards' claims.
	var min_sep := float(rules.get("min_separation", DEFAULT_MIN_SEPARATION))
	var min_sep2 := min_sep * min_sep
	var age := maxf(0.0, clock - last_seen_at)
	var lead := Vector3(last_velocity.x, 0.0, last_velocity.z) * clampf(age * 0.5, 0.0, 2.5)
	var center := last_seen + lead
	var inner := maxf(2.0, radius * 0.35)
	var picked := Vector3.INF
	for _try in 12:
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(inner, radius)
		var cand := Vector3(center.x + cos(ang) * dist, last_seen.y, center.z + sin(ang) * dist)
		if floor_cb.is_valid():
			var fy: float = float(floor_cb.call(cand))
			if is_nan(fy):
				continue
			cand.y = fy
		var crowded := false
		for other_id: String in claims:
			if other_id == guard_id:
				continue
			var other_at: Vector3 = claims[other_id].at
			if other_at.distance_squared_to(cand) < min_sep2:
				crowded = true
				break
		if not crowded:
			picked = cand
			break
	if not picked.is_finite():
		picked = _snap_floor(last_seen, floor_cb)
	var ring_claim := {"at": picked, "kind": "sweep", "sector_index": -1, "spot_id": ""}
	claims[guard_id] = ring_claim
	return ring_claim


func complete_search_point(guard_id: String) -> void:
	if not claims.has(guard_id):
		return
	var claim: Dictionary = claims[guard_id]
	claims.erase(guard_id)
	var idx := int(claim.get("sector_index", -1))
	if idx >= 0 and not shot_line.is_empty():
		var sectors: Array = shot_line.get("sectors", [])
		if idx < sectors.size() and sectors[idx].by == guard_id:
			sectors[idx].done = true
			sectors[idx].by = ""


func release_guard(guard_id: String) -> void:
	if not claims.has(guard_id):
		return
	var claim: Dictionary = claims[guard_id]
	claims.erase(guard_id)
	var idx := int(claim.get("sector_index", -1))
	if idx >= 0 and not shot_line.is_empty():
		var sectors: Array = shot_line.get("sectors", [])
		if idx < sectors.size() and sectors[idx].by == guard_id and not sectors[idx].done:
			sectors[idx].by = ""


## Report a noise/bang to a list of listeners (`[{id, pos, eye}]` or Guard objects).
## Queues delayed arrivals based on sound travel time.
func report_noise(at: Vector3, loud: float, kind: String, listeners: Array,
		ray := Callable(), rain := 0.0, source_id := "") -> Array[String]:
	var heard_ids: Array[String] = []
	var senses_cfg: Dictionary = rules.get("senses", {})
	var spread := float(rules.get("noise_spread", 0.08))
	var check_walls := loud < float(rules.get("wall_check_max_loud", 60.0))
	for item in listeners:
		var l := _listener_of(item)
		if l.id == "" or l.id == source_id:
			continue
		var how: float
		if check_walls and ray.is_valid():
			how = Senses.hear_ray(l.eye, at, loud, ray, rain, senses_cfg)
		else:
			how = Senses.heard(l.eye, at, loud, false, rain, senses_cfg)
		if how > 0.02:
			var delay := Senses.sound_delay(l.eye, at, senses_cfg)
			var guessed := Senses.guess(l.pos, at, spread, rng)
			pending.append({
				"delay": delay,
				"type": "noise",
				"to": l.id,
				"at": guessed,
				"how": how,
				"kind": kind,
				"from": source_id,
			})
			heard_ids.append(l.id)
	return heard_ids


## Report a shot along segment `from -> to`. Listeners near `from` hear the
## muzzle; listeners along the bullet path hear the supersonic crack and misjudge
## back along the line. Repeated shots from the same area narrow the search line.
func report_shot(from: Vector3, to: Vector3, listeners: Array,
		floor_cb := Callable()) -> Dictionary:
	var muzzle_r := float(rules.get("muzzle_radius", DEFAULT_MUZZLE_RADIUS))
	var crack_r := float(rules.get("crack_radius", DEFAULT_CRACK_RADIUS))
	var muzzle_r2 := muzzle_r * muzzle_r
	var crack_r2 := crack_r * crack_r
	var senses_cfg: Dictionary = rules.get("senses", {})
	var heard_ids: Array[String] = []
	var near_guess: Variant = null
	var near_d2 := INF
	for item in listeners:
		var l := _listener_of(item)
		if l.id == "":
			continue
		var ear: Vector3 = l.eye
		var home2 := ear.distance_squared_to(from)
		var passed := Geometry3D.get_closest_point_to_segment(ear, from, to)
		var off2 := ear.distance_squared_to(passed)
		if home2 < muzzle_r2:
			var guess := _likely_perch(Senses.guess(ear, from, 0.18, rng), floor_cb)
			var delay := Senses.sound_delay(ear, from, senses_cfg)
			pending.append({
				"delay": delay, "type": "noise", "to": l.id,
				"at": guess, "how": 1.0, "kind": "shot", "from": "",
			})
			heard_ids.append(l.id)
			var gd2 := guess.distance_squared_to(from)
			if gd2 < near_d2:
				near_d2 = gd2
				near_guess = guess
		elif off2 < crack_r2:
			var back_pt := passed.lerp(from, rng.randf_range(0.25, 0.6))
			var guess := Senses.guess(ear, back_pt, 0.30, rng)
			var delay := sqrt(off2) / maxf(1.0, float(senses_cfg.get("speed_of_sound", Senses.SPEED_OF_SOUND))) + 0.15
			pending.append({
				"delay": delay, "type": "noise", "to": l.id,
				"at": guess, "how": 1.0, "kind": "shot", "from": "",
			})
			heard_ids.append(l.id)
	if heard_ids.is_empty():
		return {"heard_ids": heard_ids, "sectors": [], "shots": 0, "near": null}
	_remember_origin(from)
	var same_r := float(rules.get("same_origin_radius", DEFAULT_SAME_ORIGIN))
	var shots := 1
	if not shot_line.is_empty() and Vector3(shot_line.origin).distance_to(from) < same_r:
		shots = int(shot_line.shots) + 1
	var back := from - to
	back.y = 0.0
	if back.length_squared() < 1.0:
		back = Vector3.FORWARD
	else:
		back = back.normalized()
	var err_deg := rng.randf_range(5.0, 14.0) / float(shots)
	var sign_ := 1.0 if rng.randf() < 0.5 else -1.0
	back = back.rotated(Vector3.UP, deg_to_rad(err_deg * sign_))
	var sectors: Array[Dictionary] = []
	if near_guess != null:
		sectors.append(_make_sector(near_guess, floor_cb))
	var far_m := float(rules.get("shot_far", DEFAULT_SHOT_FAR))
	var stretch := float(rules.get("shot_stretch", DEFAULT_SHOT_STRETCH))
	var begin := _snap_floor(to, floor_cb)
	var steps := maxi(1, int(far_m / maxf(1.0, stretch)))
	for k in range(1, steps + 1):
		var pt := _snap_floor(begin + back * (stretch * float(k)), floor_cb)
		sectors.append(_make_sector(pt, floor_cb))
	if near_guess != null and sectors.size() > 1:
		var rest := sectors.slice(1)
		rest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.at.distance_squared_to(near_guess) < b.at.distance_squared_to(near_guess)
		)
		sectors = [sectors[0]]
		sectors.append_array(rest)
	var duration := float(rules.get("shot_duration", DEFAULT_SHOT_DURATION))
	shot_line = {
		"to": to,
		"back": back,
		"shots": shots,
		"origin": from,
		"left": duration,
		"sectors": sectors,
		"error_deg": err_deg,
	}
	note_sighting(near_guess if near_guess != null else begin, Vector3.ZERO, "")
	return {"heard_ids": heard_ids, "sectors": sectors, "shots": shots, "near": near_guess, "error_deg": err_deg}


func _make_sector(at: Vector3, floor_cb: Callable) -> Dictionary:
	return {"at": _snap_floor(at, floor_cb), "high": _perch_near(at, 20.0), "by": "", "done": false}


func _perch_near(at: Vector3, reach: float) -> Variant:
	var best: Variant = null
	var best_d := reach
	for m in remembered_origins:
		var p: Vector3 = m.at
		if p.y > at.y + 2.0:
			var d := Vector2(p.x - at.x, p.z - at.z).length()
			if d < best_d:
				best_d = d
				best = p
	for p in perches:
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d < best_d:
			best_d = d
			best = p
	return best


func _likely_perch(at: Vector3, floor_cb: Callable) -> Vector3:
	var ground_y := float(floor_cb.call(at)) if floor_cb.is_valid() else 0.0
	if is_nan(ground_y):
		ground_y = 0.0
	if at.y - ground_y < 3.0:
		return at
	var perch: Variant = _perch_near(at, 14.0)
	if perch != null and absf(perch.y - at.y) < 4.0:
		return perch
	return at


func _remember_origin(at: Vector3) -> void:
	var same_r := float(rules.get("same_origin_radius", DEFAULT_SAME_ORIGIN))
	var same_win := float(rules.get("same_origin_window", DEFAULT_SAME_WINDOW))
	for m in remembered_origins:
		if m.at.distance_to(at) <= same_r:
			if clock - float(m.when) > same_win:
				m.count = float(m.count) + 1.0
			m.when = clock
			return
	remembered_origins.append({"at": at, "count": 1.0, "when": clock})


## Decay remembered shooter origins over game hours (0.5 per 24 h by default).
func fade_memory(hours: float) -> void:
	if hours <= 0.0:
		return
	var kept: Array[Dictionary] = []
	for m in remembered_origins:
		m.count = float(m.count) - hours / 48.0
		if m.count > 0.0:
			kept.append(m)
	remembered_origins = kept


## Suspicion 0..1 attached to a location from repeated shots or active sectors.
func suspicion_of(at: Vector3) -> float:
	var same_r := float(rules.get("same_origin_radius", DEFAULT_SAME_ORIGIN))
	var much := 0.0
	for m in remembered_origins:
		if m.at.distance_to(at) < same_r:
			much = maxf(much, clampf(float(m.count) * 0.4, 0.0, 1.0))
	if not shot_line.is_empty():
		for s: Dictionary in shot_line.get("sectors", []):
			if not s.done and s.at.distance_to(at) < 30.0:
				much = minf(1.0, much + 0.3)
				break
	return much


# ------------------------------------------------------------------- oddities

## Register something out of place: an open door, a doused lamp, a body, etc.
func add_oddity(id: String, at: Vector3, kind: String, extra := {}) -> void:
	for o in oddities:
		if o.id == id:
			o.at = at
			o.kind = kind
			o.hidden = bool(extra.get("hidden", o.hidden))
			if extra.has("undo") and extra.undo is Callable:
				_oddity_undo[id] = extra.undo
			return
	var entry := {
		"id": id,
		"at": at,
		"kind": kind,
		"seen": bool(extra.get("seen", false)),
		"hidden": bool(extra.get("hidden", false)),
		"lethal": bool(extra.get("lethal", false)),
		"since": float(extra.get("since", clock)),
		"found_at": -INF,
		"found_by": "",
	}
	if extra.has("undo") and extra.undo is Callable:
		_oddity_undo[id] = extra.undo
	oddities.append(entry)
	var limit := int(rules.get("max_oddities", DEFAULT_MAX_ODDITIES))
	while oddities.size() > limit:
		var dropped: Dictionary = oddities.pop_front()
		_oddity_undo.erase(dropped.id)


func hide_oddity(id: String, hidden := true) -> void:
	for o in oddities:
		if o.id == id:
			o.hidden = hidden
			return


func remove_oddity(id: String) -> void:
	_oddity_undo.erase(id)
	for i in range(oddities.size() - 1, -1, -1):
		if oddities[i].id == id:
			oddities.remove_at(i)


## Resolve an oddity (e.g. a guard shuts an open door or relights a lamp).
func resolve_oddity(id: String) -> bool:
	var undo: Variant = _oddity_undo.get(id)
	if undo is Callable and undo.is_valid():
		undo.call()
	var existed := false
	for i in range(oddities.size() - 1, -1, -1):
		if oddities[i].id == id:
			oddities.remove_at(i)
			existed = true
	_oddity_undo.erase(id)
	return existed


## Check whether a guard looking from `eye` along `forward` spots an unseen oddity.
## Bodies within `body_group_radius` are grouped into one discovery.
func check_oddities(guard_id: String, eye: Vector3, forward: Vector3,
		ray := Callable(), light_cb := Callable()) -> Dictionary:
	if oddities.is_empty():
		return {}
	var body_reach := float(rules.get("body_reach", 24.0))
	var other_reach := float(rules.get("oddity_reach", 15.0))
	var group_r := float(rules.get("body_group_radius", DEFAULT_BODY_GROUP_RADIUS))
	var group_r2 := group_r * group_r
	for o in oddities:
		if o.seen or o.hidden:
			continue
		var reach := body_reach if o.kind == "body" else other_reach
		var p: Vector3 = o.at + Vector3(0.0, 0.3, 0.0)
		var diff := p - eye
		var d2 := diff.length_squared()
		var max_r := reach + 2.0
		if d2 > max_r * max_r:
			continue
		var d := sqrt(d2)
		if d > 2.0:
			var f_len := forward.length()
			if f_len <= 1e-6 or diff.dot(forward) < 0.35 * d * f_len:
				continue
		var light := clampf(float(light_cb.call(p)), 0.0, 1.0) if light_cb.is_valid() else 1.0
		if d > reach * lerpf(0.35, 1.0, light) + 2.0:
			continue
		if ray.is_valid() and not Senses.is_clear(ray.call(eye, p)):
			continue
		o.seen = true
		o.found_at = clock
		o.found_by = guard_id
		var count := 1
		var lethal_count := 1 if o.lethal else 0
		if o.kind == "body":
			for other in oddities:
				if other == o or other.kind != "body" or other.hidden or other.seen:
					continue
				if other.at.distance_squared_to(o.at) <= group_r2:
					other.seen = true
					other.found_at = clock
					other.found_by = guard_id
					count += 1
					if other.lethal:
						lethal_count += 1
			note_sighting(o.at, Vector3.ZERO, guard_id)
		return {"oddity": o, "count": count, "lethal_count": lethal_count}
	return {}


## Report a missing colleague once; returns true the first time that colleague is missed.
func report_missing(guard_id: String, mate_id: String, last_pos: Vector3) -> bool:
	if mate_id == "" or reported_missing.has(mate_id):
		return false
	reported_missing[mate_id] = clock
	add_oddity("missing:" + mate_id, last_pos, "missing", {"seen": true})
	note_sighting(last_pos, Vector3.ZERO, guard_id)
	return true


# ----------------------------------------------------------- telling & tick

## Relay a call from `from_id` to nearby listeners with a realistic delay.
func tell(from_id: String, from_pos: Vector3, target_pos: Vector3, kind: String,
		listeners: Array, range_m := 30.0) -> int:
	var base_delay := float(rules.get("relay_delay", DEFAULT_RELAY_DELAY))
	var relay_speed := maxf(1.0, float(rules.get("relay_speed", DEFAULT_RELAY_SPEED)))
	var r2 := range_m * range_m
	var sent := 0
	for item in listeners:
		var l := _listener_of(item)
		if l.id == "" or l.id == from_id:
			continue
		var l_pos: Vector3 = l.pos
		var d2: float = l_pos.distance_squared_to(from_pos)
		if d2 > r2:
			continue
		var delay := base_delay + sqrt(d2) / relay_speed
		pending.append({
			"delay": delay,
			"type": "tell",
			"to": l.id,
			"at": target_pos,
			"how": 1.0,
			"kind": kind,
			"from": from_id,
		})
		sent += 1
	return sent


## Advance hunt timers, deliver due delayed noises/relays, and give up when
## pursuit cools to 0 or the shot search expires.
func tick(dt: float, on_event := Callable()) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if dt <= 0.0:
		return events
	clock += dt
	var i := 0
	while i < pending.size():
		var row: Dictionary = pending[i]
		row.delay = float(row.delay) - dt
		if row.delay <= 0.0:
			pending.remove_at(i)
			events.append(row)
			if on_event.is_valid():
				on_event.call(row)
		else:
			i += 1
	if not shot_line.is_empty():
		shot_line.left = float(shot_line.left) - dt
		var all_done := true
		for s: Dictionary in shot_line.get("sectors", []):
			if not s.done:
				all_done = false
				break
		if shot_line.left <= 0.0 or all_done:
			shot_line = {}
			if not _is_pursuit_hot():
				give_up()
				var ev := {"type": "give_up", "to": "", "at": last_seen, "how": 0.0, "kind": "shot_expired", "from": ""}
				events.append(ev)
				if on_event.is_valid():
					on_event.call(ev)
	var hot := _is_pursuit_hot()
	if _was_hot and not hot and active:
		give_up()
		var ev := {"type": "give_up", "to": "", "at": last_seen, "how": 0.0, "kind": "pursuit_cold", "from": ""}
		events.append(ev)
		if on_event.is_valid():
			on_event.call(ev)
	_was_hot = hot
	return events


func give_up() -> void:
	active = false
	shot_line = {}
	claims.clear()
	pending.clear()


func _is_pursuit_hot() -> bool:
	return pursuit != null and pursuit.has_method("level") and int(pursuit.level()) > 0


static func _snap_floor(at: Vector3, floor_cb: Callable) -> Vector3:
	if not floor_cb.is_valid():
		return at
	var y: float = float(floor_cb.call(at))
	return at if is_nan(y) else Vector3(at.x, y, at.z)


static func _listener_of(item: Variant) -> Dictionary:
	if item is Dictionary:
		var pos: Vector3 = item.get("pos", Vector3.ZERO)
		var eye: Vector3 = item.get("eye", pos + Vector3.UP * 1.55)
		return {"id": str(item.get("id", "")), "pos": pos, "eye": eye}
	if item is Object:
		var id := str(item.get("id"))
		var pos: Vector3 = item.get("pos") if item.get("pos") is Vector3 else Vector3.ZERO
		var eye: Vector3 = item.eye() if item.has_method("eye") else pos + Vector3.UP * 1.55
		return {"id": id, "pos": pos, "eye": eye}
	return {"id": "", "pos": Vector3.ZERO, "eye": Vector3.ZERO}


# ----------------------------------------------------------- save & restore

static func _v3_out(v: Vector3) -> Variant:
	return null if not v.is_finite() else [v.x, v.y, v.z]


static func _v3_in(v: Variant, fallback := Vector3.ZERO) -> Vector3:
	if v is Vector3:
		return v
	if v is Array and v.size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return fallback


func state() -> Dictionary:
	var p_out: Array = []
	for row in pending:
		p_out.append({
			"delay": row.delay, "type": row.type, "to": row.to,
			"at": _v3_out(row.at), "how": row.how, "kind": row.kind, "from": row.from,
		})
	var o_out: Array = []
	for o in oddities:
		o_out.append({
			"id": o.id, "at": _v3_out(o.at), "kind": o.kind, "seen": o.seen,
			"hidden": o.hidden, "lethal": o.lethal, "since": o.since,
			"found_at": o.found_at if is_finite(o.found_at) else null, "found_by": o.found_by,
		})
	var sl_out := {}
	if not shot_line.is_empty():
		var s_out: Array = []
		for s: Dictionary in shot_line.sectors:
			s_out.append({
				"at": _v3_out(s.at),
				"high": _v3_out(s.high) if s.high is Vector3 else null,
				"by": s.by, "done": s.done,
			})
		sl_out = {
			"to": _v3_out(shot_line.to), "back": _v3_out(shot_line.back),
			"shots": shot_line.shots, "origin": _v3_out(shot_line.origin),
			"left": shot_line.left, "error_deg": shot_line.get("error_deg", 0.0),
			"sectors": s_out,
		}
	var rem_out: Array = []
	for m in remembered_origins:
		rem_out.append({"at": _v3_out(m.at), "count": m.count, "when": m.when})
	var spots_out: Array = []
	for s in hiding_spots:
		spots_out.append({"id": s.id, "at": _v3_out(s.at), "looked": s.looked})
	var claims_out := {}
	for k: String in claims:
		var c: Dictionary = claims[k]
		claims_out[k] = {"at": _v3_out(c.at), "kind": c.kind, "sector_index": c.sector_index, "spot_id": c.spot_id}
	var perches_out: Array = []
	for p in perches:
		perches_out.append(_v3_out(p))
	return {
		"clock": clock,
		"active": active,
		"was_hot": _was_hot,
		"last_seen": _v3_out(last_seen),
		"last_seen_at": last_seen_at if is_finite(last_seen_at) else null,
		"last_velocity": _v3_out(last_velocity),
		"last_seen_by": last_seen_by,
		"pending": p_out,
		"oddities": o_out,
		"reported_missing": reported_missing.duplicate(),
		"shot_line": sl_out,
		"remembered_origins": rem_out,
		"hiding_spots": spots_out,
		"claims": claims_out,
		"perches": perches_out,
		"rng_state": str(rng.state),
	}


func restore(data: Dictionary) -> void:
	clock = float(data.get("clock", 0.0))
	active = bool(data.get("active", false))
	_was_hot = bool(data.get("was_hot", false))
	last_seen = _v3_in(data.get("last_seen"), Vector3.INF)
	var lsa: Variant = data.get("last_seen_at", null)
	last_seen_at = -INF if lsa == null else float(lsa)
	last_velocity = _v3_in(data.get("last_velocity"), Vector3.ZERO)
	last_seen_by = str(data.get("last_seen_by", ""))
	pending.clear()
	for row in data.get("pending", []):
		if row is Dictionary:
			pending.append({
				"delay": float(row.get("delay", 0.0)), "type": str(row.get("type", "noise")),
				"to": str(row.get("to", "")), "at": _v3_in(row.get("at")),
				"how": float(row.get("how", 1.0)), "kind": str(row.get("kind", "")),
				"from": str(row.get("from", "")),
			})
	oddities.clear()
	for o in data.get("oddities", []):
		if o is Dictionary:
			var fa: Variant = o.get("found_at", null)
			oddities.append({
				"id": str(o.get("id", "")), "at": _v3_in(o.get("at")),
				"kind": str(o.get("kind", "")), "seen": bool(o.get("seen", false)),
				"hidden": bool(o.get("hidden", false)), "lethal": bool(o.get("lethal", false)),
				"since": float(o.get("since", 0.0)),
				"found_at": -INF if fa == null else float(fa),
				"found_by": str(o.get("found_by", "")),
			})
	reported_missing = data.get("reported_missing", {}).duplicate()
	shot_line = {}
	var sl: Variant = data.get("shot_line", {})
	if sl is Dictionary and not sl.is_empty():
		var sectors: Array[Dictionary] = []
		for s in sl.get("sectors", []):
			if s is Dictionary:
				var hi: Variant = s.get("high", null)
				sectors.append({
					"at": _v3_in(s.get("at")),
					"high": null if hi == null else _v3_in(hi),
					"by": str(s.get("by", "")), "done": bool(s.get("done", false)),
				})
		shot_line = {
			"to": _v3_in(sl.get("to")), "back": _v3_in(sl.get("back"), Vector3.FORWARD),
			"shots": int(sl.get("shots", 1)), "origin": _v3_in(sl.get("origin")),
			"left": float(sl.get("left", 0.0)), "error_deg": float(sl.get("error_deg", 0.0)),
			"sectors": sectors,
		}
	remembered_origins.clear()
	for m in data.get("remembered_origins", []):
		if m is Dictionary:
			remembered_origins.append({
				"at": _v3_in(m.get("at")), "count": float(m.get("count", 1.0)),
				"when": float(m.get("when", 0.0)),
			})
	hiding_spots.clear()
	for s in data.get("hiding_spots", []):
		if s is Dictionary:
			hiding_spots.append({
				"id": str(s.get("id", "")), "at": _v3_in(s.get("at")),
				"looked": float(s.get("looked", -9999.0)),
			})
	claims.clear()
	var c_in: Dictionary = data.get("claims", {})
	for k: String in c_in:
		var c: Dictionary = c_in[k]
		claims[k] = {
			"at": _v3_in(c.get("at")), "kind": str(c.get("kind", "sweep")),
			"sector_index": int(c.get("sector_index", -1)), "spot_id": str(c.get("spot_id", "")),
		}
	perches.clear()
	for p in data.get("perches", []):
		perches.append(_v3_in(p))
	var rs: Variant = data.get("rng_state", "")
	if rs is String and rs.is_valid_int():
		rng.state = int(rs)
	elif rs is int:
		rng.state = rs

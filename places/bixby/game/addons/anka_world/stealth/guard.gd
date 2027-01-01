extends RefCounted
## Single-guard state machine driven by game callbacks (ray, floor, path, move,
## say, zones, noises). Decides state, facing, speed, vehicle dismount, and
## barks; never draws or moves scene nodes itself.
## Metres, seconds, radians, Y up, forward is -Z.

const Senses := preload("senses.gd")
const Pursuit := preload("pursuit.gd")
const Hunt := preload("hunt.gd")

enum State { PATROL, CURIOUS, INVESTIGATE, LURED, SEARCH, CHASE, RETURN }
const STATE_NAMES := ["patrol", "curious", "investigate", "lured", "search", "chase", "return"]
const LOUD_KINDS := {"shot": true, "bang": true, "boom": true, "scream": true, "shout": true}
const LURE_KINDS := {"lure": true, "whistle": true, "stone": true, "throw": true}
const DEFAULT_SPEEDS := {
	"patrol": 1.35, "curious": 1.55, "investigate": 1.8,
	"lured": 1.8, "search": 2.4, "chase": 3.5, "return": 1.4, "vehicle": 10.0,
}
const URGENT_BARKS := {"chase": true, "caught": true, "dismount": true}

var id := ""
var config: Dictionary
var callbacks: Dictionary
var hunt: RefCounted
var pursuit: RefCounted

var mode: State = State.PATROL
var pos := Vector3.ZERO
var yaw := 0.0
var meter := 0.0
var seen := false
var known_pos := Vector3.INF
var known_vel := Vector3.ZERO
var catch_progress := 0.0

## Optional vehicle slot: {"id": ..., "mounted": bool, "speed": float,
## "dismount_distance": float, "allow_zone_key": String}.
var vehicle := {}
## Duty: {"kind": "post"|"beat"|"roadblock"|"reserve", ...}
var duty := {"kind": "post", "at": Vector3.ZERO, "yaw": 0.0}

var _state_time := 0.0
var _unseen_time := 0.0
var _lure_pos := Vector3.ZERO
var _lure_left := 0.0
var _search_left := 0.0
var _search_look := 0.0
var _search_goal := Vector3.INF
var _investigate_look := 0.0
var _oddity_id := ""
var _waypoint_idx := 0
var _beat_back := false
var _beat_pause := 0.0
var _goal := Vector3.INF
var _path: Array[Vector3] = []
var _path_idx := 0
var _path_goal := Vector3.INF
var _repath_cd := 0.0
var _stuck_anchor := Vector3.ZERO
var _stuck_time := 0.0
var _stuck_stage := 0
var _sidestep_sign := 1.0
var _search_stuck_skips := 0
var _bark_cd := 0.0
var _oddity_cd := 0.0
var _zone_give_up := 0.0
var _missing_time := 0.0
var _active_speed := 0.0
var _next_point := Vector3.ZERO
var _look_at := Vector3.INF
var _events: Array[Dictionary] = []
var _caught_now := false


func _init(cfg := {}, cbs := {}, hunt_ref: RefCounted = null, pursuit_ref: RefCounted = null) -> void:
	config = cfg
	callbacks = cbs
	hunt = hunt_ref
	pursuit = pursuit_ref
	id = str(cfg.get("id", "guard"))
	pos = cfg.get("pos", Vector3.ZERO)
	yaw = float(cfg.get("yaw", 0.0))
	_stuck_anchor = pos
	if cfg.has("duty") and cfg.duty is Dictionary:
		duty = _normalize_duty(cfg.duty, pos, yaw)
	else:
		duty = {"kind": "post", "at": pos, "yaw": yaw}
	if cfg.has("vehicle") and cfg.vehicle is Dictionary and not cfg.vehicle.is_empty():
		vehicle = cfg.vehicle.duplicate(true)
		if not vehicle.has("mounted"):
			vehicle["mounted"] = true


static func _normalize_duty(raw: Dictionary, fallback_pos: Vector3, fallback_yaw: float) -> Dictionary:
	var out := raw.duplicate(true)
	var kind := str(out.get("kind", "post"))
	out["kind"] = kind
	if kind == "beat":
		var pts: Array[Vector3] = []
		for p in out.get("points", []):
			if p is Vector3:
				pts.append(p)
			elif p is Array and p.size() >= 3:
				pts.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
		if pts.is_empty():
			pts.append(fallback_pos)
		out["points"] = pts
		out["loop"] = bool(out.get("loop", true))
		out["pause"] = float(out.get("pause", 1.5))
	else:
		out["at"] = out.get("at", fallback_pos)
		out["yaw"] = float(out.get("yaw", fallback_yaw))
	return out


func eye() -> Vector3:
	return pos + Vector3.UP * float(config.get("eye_height", 1.55))


## Forward direction in Y-up right-handed coordinates: yaw 0 faces -Z.
func forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func is_mounted() -> bool:
	return bool(vehicle.get("mounted", false))


func dismount(reason := "dismount") -> bool:
	if not is_mounted():
		return false
	vehicle["mounted"] = false
	_path.clear()
	_path_goal = Vector3.INF
	_push_event("dismount", {"reason": reason, "at": pos})
	_say("dismount", {"reason": reason})
	return true


## Assign or clear a roadblock post.
func assign_roadblock(at: Vector3, facing_yaw: float, clearance_width := 2.2) -> void:
	duty = {"kind": "roadblock", "at": at, "yaw": facing_yaw, "clearance_width": clearance_width}
	if mode == State.PATROL:
		_goal = at


## Pure geometry helper for a roadblock that always leaves a passable clearance gap.
static func roadblock_layout(center: Vector3, dir: Vector3, lane_half_width := 2.4,
		clearance_width := 2.2, bay_offset := 3.5) -> Dictionary:
	var flat := Vector3(dir.x, 0.0, dir.z)
	var fwd := flat.normalized() if flat.length_squared() > 1e-6 else Vector3.FORWARD
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var cones: Array[Vector3] = []
	var steps := 5
	for i in steps:
		var t := lerpf(-lane_half_width, lane_half_width, float(i) / float(steps - 1))
		cones.append(center + right * t)
	var vehicle_half_w := 0.95
	var bay_side := maxf(lane_half_width - vehicle_half_w, clearance_width * 0.5 + vehicle_half_w)
	var bay_pos := center + fwd * bay_offset + right * bay_side
	var gap_center := center + fwd * bay_offset - right * (clearance_width * 0.5)
	return {
		"cones": cones,
		"bay_pos": bay_pos,
		"bay_yaw": atan2(-fwd.x, -fwd.z),
		"gap_center": gap_center,
		"gap_width": clearance_width,
	}


# --------------------------------------------------------------- external stimuli

## Feed a heard sound into this guard.
func hear(at: Vector3, how: float, kind: String) -> void:
	if how <= 0.02:
		return
	if LURE_KINDS.has(kind):
		if mode == State.CHASE:
			return
		lure(at)
		return
	if LOUD_KINDS.has(kind):
		if mode == State.CHASE:
			if not seen:
				known_pos = at
			return
		alert_to(at, "search")
		return
	# Soft sounds (footsteps, landings): draw curiosity, then investigation.
	if mode == State.CHASE or mode == State.SEARCH:
		return
	known_pos = at
	if mode == State.PATROL or mode == State.RETURN:
		meter = maxf(meter, clampf(0.25 + how * 0.3, 0.0, 0.65))
		_enter(State.CURIOUS)
		_say("curious", {"kind": kind})
	elif mode == State.CURIOUS and how > 0.25:
		_enter(State.INVESTIGATE)
		_say("investigate", {"kind": kind})


## Lure a non-chasing guard to inspect `at` for `duration` seconds.
func lure(at: Vector3, duration := -1.0) -> bool:
	if mode == State.CHASE:
		return false
	_lure_pos = at
	_lure_left = duration if duration > 0.0 else float(config.get("lure_seconds", 10.0))
	known_pos = at
	_enter(State.LURED)
	_say("lured", {"at": at})
	return true


## Direct order to search or chase at `at` (e.g. from Hunt relay or witness).
func alert_to(at: Vector3, kind := "search", duration := -1.0) -> void:
	known_pos = at
	_unseen_time = 0.0
	if kind == "chase":
		meter = 1.0
		_enter(State.CHASE)
		_say("chase", {"at": at})
		return
	_search_left = duration if duration > 0.0 else float(config.get("search_seconds", 30.0))
	_search_goal = at
	_search_look = 0.0
	if mode != State.SEARCH:
		_enter(State.SEARCH)
		_say("search", {"at": at})
	else:
		_goal = at
		_path.clear()


## Apply a single event dictionary emitted by `Hunt.tick()`.
func handle_hunt_event(ev: Dictionary) -> void:
	var ev_type := str(ev.get("type", ""))
	if ev_type == "give_up":
		if mode == State.SEARCH or (mode == State.CHASE and not seen):
			_enter(State.RETURN)
			_say("lost", {"reason": ev.get("kind", "")})
		return
	var to_id := str(ev.get("to", ""))
	if to_id != "" and to_id != id:
		return
	var at: Vector3 = ev.get("at", Vector3.ZERO)
	var kind := str(ev.get("kind", ""))
	var how := float(ev.get("how", 1.0))
	if ev_type == "noise":
		hear(at, how, kind)
	elif ev_type == "tell":
		if mode == State.CHASE:
			if not seen:
				known_pos = at
			return
		alert_to(at, "search")


## Notice a missing colleague after `missing_grace` seconds of absence.
func check_missing_mate(mate_id: String, mate_pos: Vector3, mate_up: bool, dt: float) -> bool:
	if mate_up or mate_id == "":
		_missing_time = 0.0
		return false
	if mode != State.PATROL:
		return false
	_missing_time += maxf(0.0, dt)
	var grace := float(config.get("missing_grace", 6.0))
	if _missing_time < grace:
		return false
	_missing_time = 0.0
	var fresh := true
	if hunt != null and hunt.has_method("report_missing"):
		fresh = hunt.report_missing(id, mate_id, mate_pos)
	if not fresh:
		return false
	_push_event("missing_mate", {"mate_id": mate_id, "at": mate_pos})
	_say("missing_mate", {"mate_id": mate_id})
	alert_to(mate_pos, "search")
	return true


# ---------------------------------------------------------------------- tick

func tick(dt: float, target := {}) -> Dictionary:
	_events.clear()
	_caught_now = false
	_active_speed = 0.0
	_look_at = Vector3.INF
	if dt <= 0.0:
		return intent()
	_state_time += dt
	_bark_cd = maxf(0.0, _bark_cd - dt)
	_repath_cd = maxf(0.0, _repath_cd - dt)
	_oddity_cd = maxf(0.0, _oddity_cd - dt)
	_pull_noises(target)
	_update_sight(dt, target)
	_update_zone_give_up(dt, target)
	_update_oddities()
	match mode:
		State.PATROL:
			_tick_patrol(dt)
		State.CURIOUS:
			_tick_curious(dt)
		State.INVESTIGATE:
			_tick_investigate(dt)
		State.LURED:
			_tick_lured(dt)
		State.SEARCH:
			_tick_search(dt)
		State.CHASE:
			_tick_chase(dt, target)
		State.RETURN:
			_tick_return(dt)
	return intent()


func intent() -> Dictionary:
	return {
		"id": id,
		"state": mode,
		"state_name": STATE_NAMES[mode],
		"pos": pos,
		"yaw": yaw,
		"facing": forward(),
		"goal": _goal,
		"next_point": _next_point,
		"look_at": _look_at,
		"speed": _active_speed,
		"meter": meter,
		"seen": seen,
		"mounted": is_mounted(),
		"catch_progress": catch_progress,
		"caught": _caught_now,
		"events": _events.duplicate(),
	}


func _pull_noises(target: Dictionary) -> void:
	var noises_cb: Variant = callbacks.get("noises")
	if not (noises_cb is Callable and noises_cb.is_valid()):
		return
	var rows: Variant = noises_cb.call(self)
	if not (rows is Array):
		return
	var ray_cb := _cb("ray")
	var rain := float(target.get("rain", 0.0))
	var senses_cfg: Dictionary = config.get("senses", {})
	var my_eye := eye()
	for n in rows:
		if not (n is Dictionary):
			continue
		if str(n.get("source", "")) == id:
			continue
		var at: Vector3 = n.get("at", Vector3.ZERO)
		var loud := float(n.get("loud", 0.0))
		var kind := str(n.get("kind", "noise"))
		var how := Senses.hear_ray(my_eye, at, loud, ray_cb, rain, senses_cfg)
		if how > 0.02:
			hear(at, how, kind)


func _update_sight(dt: float, target: Dictionary) -> void:
	var ray_cb := _cb("ray")
	var decay := float(config.get("decay_chase", 0.06)) if mode == State.CHASE else float(config.get("decay_calm", 0.18))
	var hidden := bool(target.get("hidden", false)) or bool(target.get("gone", false))
	if target.is_empty() or hidden:
		seen = false
		_unseen_time += dt
		meter = Senses.advance(meter, dt, 0.0, 1.0, decay)
		return
	var t_pos: Vector3 = target.get("pos", Vector3.ZERO)
	var t_vel: Vector3 = target.get("vel", Vector3.ZERO)
	var dist := pos.distance_to(t_pos)
	var score := 0.0
	if target.has("report") and target.report is Dictionary and not target.report.is_empty():
		score = Pursuit.score_at(target.report, dist)
	else:
		score = float(target.get("suspicion", 0.0))
	if mode == State.CHASE and pursuit != null and pursuit.has_method("level") and int(pursuit.level()) > 0:
		score = maxf(score, 0.72)
	var points: Variant = target.get("points", t_pos + Vector3.UP * 1.25)
	var light := float(target.get("light", 1.0))
	var crouched := bool(target.get("crouched", false))
	var speed := Vector3(t_vel.x, 0.0, t_vel.z).length()
	var alert_val := 1.0 if (mode == State.SEARCH or mode == State.CHASE) else (0.5 if (mode == State.CURIOUS or mode == State.INVESTIGATE) else 0.0)
	var senses_cfg: Dictionary = config.get("senses", {})
	var quality := 0.0
	if score > 0.0:
		quality = Senses.see(eye(), forward(), points, ray_cb, light, crouched, speed, alert_val, senses_cfg)
	var sight_scale := float(config.get("sight_scale", 2.2))
	var max_rate := float(config.get("max_notice_rate", 1.6))
	var rate := minf(max_rate, quality * score * sight_scale) if quality > 0.0 else 0.0
	var challenge_th := float(config.get("challenge_threshold", 0.20))
	var hostile_th := float(config.get("hostile_threshold", 0.68))
	var curious_th := float(config.get("curious_threshold", 0.30))
	var ceiling := 0.55 if (score < challenge_th and mode != State.CHASE) else 1.0
	meter = Senses.advance(meter, dt, rate, ceiling, decay)
	if quality > 0.0 and rate > 0.03:
		_unseen_time = 0.0
		if meter >= curious_th:
			seen = (meter >= 1.0 or mode == State.CHASE)
			known_pos = t_pos
			known_vel = t_vel
			if seen and hunt != null and hunt.has_method("note_sighting"):
				hunt.note_sighting(t_pos, t_vel, id)
		else:
			seen = false
	else:
		seen = false
		_unseen_time += dt
	if meter >= 1.0 and mode != State.CHASE:
		if score >= hostile_th or (mode == State.SEARCH and score >= challenge_th):
			_enter(State.CHASE)
			_push_event("spotted", {"at": t_pos, "score": score})
			_say("chase", {"at": t_pos})
		elif mode != State.INVESTIGATE:
			known_pos = t_pos
			_enter(State.INVESTIGATE)
			_say("warn", {"at": t_pos})
	elif meter >= curious_th and (mode == State.PATROL or mode == State.RETURN):
		known_pos = t_pos
		_enter(State.CURIOUS)
		_say("curious", {"at": t_pos})


func _update_zone_give_up(dt: float, target: Dictionary) -> void:
	if mode != State.CHASE and mode != State.SEARCH:
		_zone_give_up = 0.0
		return
	if target.is_empty():
		return
	var z := _query_zone(target.get("pos", Vector3.ZERO), float(target.get("hour", -1.0)))
	var limit := float(z.get("foot_give_up_seconds", 0.0))
	if limit > 0.0 and not seen:
		_zone_give_up += dt
		if _zone_give_up >= limit:
			_zone_give_up = 0.0
			_enter(State.RETURN)
			_push_event("zone_give_up", {"zone": z.get("id", "")})
			_say("lost", {"reason": "zone_give_up"})
	else:
		_zone_give_up = 0.0


func _update_oddities() -> void:
	if hunt == null or not hunt.has_method("check_oddities"):
		return
	if _oddity_cd > 0.0 or not (mode == State.PATROL or mode == State.RETURN or mode == State.CURIOUS):
		return
	_oddity_cd = 0.4
	var found: Dictionary = hunt.check_oddities(id, eye(), forward(), _cb("ray"), _cb("light"))
	if found.is_empty():
		return
	var odd: Dictionary = found.oddity
	known_pos = odd.at
	if odd.kind == "body":
		_push_event("found_body", {"id": odd.id, "at": odd.at, "count": found.count, "lethal_count": found.lethal_count})
		_say("body", {"count": found.count})
		alert_to(odd.at, "search")
	else:
		_oddity_id = str(odd.id)
		_push_event("found_oddity", {"id": odd.id, "kind": odd.kind, "at": odd.at})
		_say("oddity", {"kind": odd.kind})
		_enter(State.INVESTIGATE)


# --------------------------------------------------------------- state ticks

func _tick_patrol(dt: float) -> void:
	var kind := str(duty.get("kind", "post"))
	if kind == "beat":
		var pts: Array = duty.get("points", [])
		if pts.is_empty():
			return
		var dest: Vector3 = pts[_waypoint_idx]
		if _flat_dist(pos, dest) <= _arrive_radius():
			_beat_pause -= dt
			if _beat_pause <= 0.0:
				_advance_waypoint()
				_beat_pause = float(duty.get("pause", 1.5))
		else:
			_move_toward(dt, dest, _speed("patrol"))
	else:
		var post_at: Vector3 = duty.get("at", pos)
		if _flat_dist(pos, post_at) > _arrive_radius():
			_move_toward(dt, post_at, _speed("patrol"))
		else:
			var base_yaw := float(duty.get("yaw", yaw))
			var scan := sin(_state_time * 0.45) * 0.6
			_turn_toward_yaw(dt, base_yaw + scan)


func _tick_curious(dt: float) -> void:
	if known_pos.is_finite():
		_look_at = known_pos + Vector3.UP * 1.2
		_turn_toward_point(dt, known_pos)
	var pause := float(config.get("curious_pause", 1.1))
	if _state_time >= pause:
		if meter >= float(config.get("curious_threshold", 0.30)) or known_pos.is_finite():
			_enter(State.INVESTIGATE)
			_say("investigate", {"at": known_pos})
		else:
			_enter(State.RETURN)


func _tick_investigate(dt: float) -> void:
	if not known_pos.is_finite():
		_enter(State.RETURN)
		return
	if _investigate_look > 0.0:
		_investigate_look -= dt
		var sweep := sin(_state_time * 1.6) * 0.9
		_turn_toward_yaw(dt, yaw + sweep * dt * 2.0)
		if _investigate_look <= 0.0:
			if meter >= float(config.get("curious_threshold", 0.30)):
				alert_to(known_pos, "search")
			else:
				_enter(State.RETURN)
				_say("lost", {"reason": "clear"})
		return
	if _flat_dist(pos, known_pos) <= _arrive_radius() + 0.5:
		if _oddity_id != "" and hunt != null and hunt.has_method("resolve_oddity"):
			hunt.resolve_oddity(_oddity_id)
			_push_event("resolved_oddity", {"id": _oddity_id, "at": known_pos})
			_oddity_id = ""
		_investigate_look = float(config.get("investigate_look", 3.5))
		return
	_move_toward(dt, known_pos, _speed("investigate"))


func _tick_lured(dt: float) -> void:
	_lure_left -= dt
	if _lure_left <= 0.0:
		_enter(State.RETURN)
		_say("lost", {"reason": "lure_over"})
		return
	_look_at = _lure_pos
	if _flat_dist(pos, _lure_pos) <= _arrive_radius() + 0.4:
		_turn_toward_point(dt, _lure_pos)
	else:
		_move_toward(dt, _lure_pos, _speed("lured"))


func _tick_search(dt: float) -> void:
	_search_left -= dt
	if _search_left <= 0.0:
		if hunt != null and hunt.has_method("release_guard"):
			hunt.release_guard(id)
		_enter(State.RETURN)
		_say("lost", {"reason": "search_expired"})
		return
	if _search_look > 0.0:
		_search_look -= dt
		var sweep := sin(_state_time * 1.8) * 1.1
		_turn_toward_yaw(dt, yaw + sweep * dt * 2.2)
		if _search_look <= 0.0:
			_pick_next_search_point()
		return
	if not _search_goal.is_finite():
		_pick_next_search_point()
		if not _search_goal.is_finite():
			_enter(State.RETURN)
			return
	if _flat_dist(pos, _search_goal) <= _arrive_radius() + 0.6:
		if hunt != null and hunt.has_method("complete_search_point"):
			hunt.complete_search_point(id)
		_search_look = float(config.get("search_look", 2.2))
		_search_stuck_skips = 0
		return
	_move_toward(dt, _search_goal, _speed("search"))


func _tick_chase(dt: float, target: Dictionary) -> void:
	var catch_r := float(config.get("catch_radius", 1.7))
	var catch_s := maxf(0.1, float(config.get("catch_seconds", 1.2)))
	var lose_s := float(config.get("lose_sight_seconds", 4.0))
	if seen and not target.is_empty():
		var t_pos: Vector3 = target.get("pos", known_pos)
		var dist := pos.distance_to(t_pos)
		_look_at = t_pos + Vector3.UP * 1.2
		if dist <= catch_r and not is_mounted():
			_turn_toward_point(dt, t_pos)
			if catch_progress >= 1.0:
				return
			catch_progress = minf(1.0, catch_progress + dt / catch_s)
			if catch_progress >= 1.0:
				_caught_now = true
				_push_event("caught", {"at": t_pos})
				_say("caught", {"at": t_pos})
			return
		catch_progress = maxf(0.0, catch_progress - dt / catch_s)
		var lead := known_pos + Vector3(known_vel.x, 0.0, known_vel.z) * clampf(dist / 9.0, 0.0, 1.2)
		_move_toward(dt, lead, _speed("chase"))
		return
	catch_progress = maxf(0.0, catch_progress - dt / catch_s)
	if not known_pos.is_finite():
		_enter(State.RETURN)
		return
	var at_last := _flat_dist(pos, known_pos) <= _arrive_radius() + 0.8
	if _unseen_time >= lose_s and (at_last or _unseen_time >= lose_s * 2.5):
		_say("lost", {"reason": "lost_sight"})
		alert_to(known_pos, "search")
		return
	if not at_last:
		_move_toward(dt, known_pos, _speed("chase"))
	else:
		_turn_toward_yaw(dt, yaw + dt * 1.6)


func _tick_return(dt: float) -> void:
	var home := _duty_pos()
	if _flat_dist(pos, home) <= _arrive_radius():
		_enter(State.PATROL)
		return
	_move_toward(dt, home, _speed("return"))


# ------------------------------------------------------- movement & recovery

func _move_toward(dt: float, goal: Vector3, speed: float) -> void:
	_goal = goal
	if is_mounted():
		var dismount_d := float(vehicle.get("dismount_distance", 10.0))
		var active_state := mode == State.CHASE or mode == State.SEARCH or mode == State.INVESTIGATE
		if active_state and _flat_dist(pos, goal) <= dismount_d:
			dismount("close_to_target")
	var move_speed := float(vehicle.get("speed", _speed("vehicle"))) if is_mounted() else speed
	_active_speed = move_speed
	_ensure_path(goal)
	var remaining := move_speed * dt
	var floor_cb := _cb("floor")
	var move_cb := _cb("move")
	var any_blocked := false
	var allow_key_v := str(vehicle.get("allow_zone_key", "allow_vehicle"))
	var safety := 0
	while remaining > 1e-4 and safety < 8:
		safety += 1
		var wp: Vector3 = _path[_path_idx] if _path_idx < _path.size() else goal
		_next_point = wp
		var delta := Vector3(wp.x - pos.x, 0.0, wp.z - pos.z)
		var dist := delta.length()
		if dist <= 1e-4:
			if _path_idx < _path.size() - 1:
				_path_idx += 1
				continue
			break
		var dir := delta / dist
		var step := minf(remaining, dist)
		var desired := pos + dir * step
		if is_mounted() and _vehicle_zone_forbids(desired, dir, allow_key_v):
			dismount("zone_forbids_vehicle")
			break
		var before := pos
		var stepped := _apply_step(desired, dir, move_speed, step / maxf(0.001, move_speed), floor_cb, move_cb)
		pos = stepped.pos
		if stepped.blocked:
			any_blocked = true
			if is_mounted():
				dismount("vehicle_blocked")
			break
		var moved := _flat_dist(before, pos)
		if moved > 1e-4:
			var move_dir := Vector3(pos.x - before.x, 0.0, pos.z - before.z)
			_turn_toward_yaw(dt, atan2(-move_dir.x, -move_dir.z))
		remaining = maxf(0.0, remaining - maxf(moved, step * 0.5))
		if _flat_dist(pos, wp) <= 0.15 and _path_idx < _path.size() - 1:
			_path_idx += 1
		else:
			break
	_check_stuck(dt, goal, any_blocked)


func _apply_step(desired: Vector3, dir: Vector3, speed: float, step_dt: float,
		floor_cb: Callable, move_cb: Callable) -> Dictionary:
	var candidate := desired
	var blocked := false
	if floor_cb.is_valid():
		var fy: float = float(floor_cb.call(candidate))
		if is_nan(fy):
			blocked = true
			var step_len := _flat_dist(pos, desired)
			for turn in [0.85, -0.85, 1.65, -1.65]:
				var alt_dir := dir.rotated(Vector3.UP, turn * _sidestep_sign)
				var alt := pos + alt_dir * step_len
				var afy: float = float(floor_cb.call(alt))
				if not is_nan(afy):
					candidate = Vector3(alt.x, afy, alt.z)
					blocked = false
					break
		else:
			candidate.y = fy
	if blocked:
		return {"pos": pos, "blocked": true}
	if move_cb.is_valid():
		var res: Variant = move_cb.call(self, candidate, dir, speed, step_dt)
		if res is Vector3:
			var moved_d := _flat_dist(pos, res)
			var want_d := _flat_dist(pos, candidate)
			return {"pos": res, "blocked": want_d > 0.01 and moved_d < want_d * 0.2}
		if res is Dictionary:
			var out_pos: Vector3 = res.get("pos", candidate)
			return {"pos": out_pos, "blocked": bool(res.get("blocked", false))}
	return {"pos": candidate, "blocked": false}


func _check_stuck(dt: float, goal: Vector3, blocked: bool) -> void:
	var min_move := float(config.get("stuck_min_move", 0.25))
	if _flat_dist(pos, _stuck_anchor) >= min_move and not blocked:
		_stuck_anchor = pos
		_stuck_time = 0.0
		_stuck_stage = 0
		return
	_stuck_time += dt
	var repath_t := float(config.get("stuck_repath_seconds", 1.0))
	var turn_t := float(config.get("stuck_turn_seconds", 2.5))
	if _stuck_stage == 0 and _stuck_time >= repath_t:
		_stuck_stage = 1
		_sidestep_sign = -_sidestep_sign
		_path.clear()
		_path_goal = Vector3.INF
		_repath_cd = 0.0
		_ensure_path(goal)
	elif _stuck_time >= turn_t:
		_recover_stuck()


func _recover_stuck() -> void:
	_stuck_time = 0.0
	_stuck_stage = 0
	_stuck_anchor = pos
	_sidestep_sign = -_sidestep_sign
	_path.clear()
	_path_goal = Vector3.INF
	_push_event("stuck_recovered", {"state": STATE_NAMES[mode], "at": pos})
	if is_mounted():
		dismount("stuck")
		return
	match mode:
		State.LURED, State.INVESTIGATE:
			_oddity_id = ""
			_enter(State.RETURN)
		State.SEARCH:
			_search_stuck_skips += 1
			if hunt != null and hunt.has_method("complete_search_point"):
				hunt.complete_search_point(id)
			if _search_stuck_skips >= 2:
				_search_stuck_skips = 0
				_enter(State.RETURN)
			else:
				_pick_next_search_point()
		State.CHASE:
			if not seen:
				alert_to(known_pos, "search")
		State.RETURN:
			if duty.kind == "beat":
				_advance_waypoint()
			else:
				_enter(State.PATROL)
		State.PATROL:
			if duty.kind == "beat":
				_advance_waypoint()


func _ensure_path(goal: Vector3) -> void:
	if not _path.is_empty() and _path_goal.is_finite() and _flat_dist(_path_goal, goal) < 1.0 and _repath_cd > 0.0:
		return
	_path_goal = goal
	_repath_cd = float(config.get("repath_seconds", 0.65))
	_path.clear()
	_path_idx = 0
	var path_cb := _cb("path")
	if path_cb.is_valid():
		var raw: Variant = path_cb.call(pos, goal)
		if raw is Array or raw is PackedVector3Array:
			for pt in raw:
				if pt is Vector3:
					_path.append(pt)
	if _path.is_empty():
		_path.append(goal)


func _pick_next_search_point() -> void:
	if hunt != null and hunt.has_method("next_search_point"):
		var claim: Dictionary = hunt.next_search_point(id, pos, _cb("floor"))
		if not claim.is_empty():
			_search_goal = claim.at
			_path.clear()
			return
	if known_pos.is_finite():
		var ang := _state_time * 2.3 + float(hash(id) % 17)
		_search_goal = known_pos + Vector3(cos(ang) * 5.0, 0.0, sin(ang) * 5.0)
		_path.clear()


# --------------------------------------------------------------- helpers

func _enter(next: State) -> void:
	if mode == next:
		return
	var prev := mode
	mode = next
	_state_time = 0.0
	_stuck_time = 0.0
	_stuck_stage = 0
	_stuck_anchor = pos
	_path.clear()
	_path_goal = Vector3.INF
	if next != State.CHASE:
		catch_progress = 0.0
	if next == State.PATROL:
		meter = 0.0
		seen = false
		_oddity_id = ""
	elif next == State.INVESTIGATE:
		_investigate_look = 0.0
	elif next == State.RETURN:
		_oddity_id = ""
	_push_event("state_changed", {"from": STATE_NAMES[prev], "to": STATE_NAMES[next]})


func _advance_waypoint() -> void:
	var pts: Array = duty.get("points", [])
	var n := pts.size()
	if n <= 1:
		_waypoint_idx = 0
		return
	if bool(duty.get("loop", true)):
		_waypoint_idx = (_waypoint_idx + 1) % n
		return
	if _waypoint_idx >= n - 1:
		_beat_back = true
	elif _waypoint_idx <= 0:
		_beat_back = false
	_waypoint_idx = clampi(_waypoint_idx + (-1 if _beat_back else 1), 0, n - 1)


func _duty_pos() -> Vector3:
	if duty.kind == "beat":
		var pts: Array = duty.get("points", [])
		if not pts.is_empty():
			return pts[clampi(_waypoint_idx, 0, pts.size() - 1)]
	return duty.get("at", pos)


func _speed(name: String) -> float:
	if config.has("speeds"):
		var table: Dictionary = config.speeds
		if table.has(name):
			return float(table[name])
	return float(DEFAULT_SPEEDS.get(name, 1.5))


func _arrive_radius() -> float:
	return float(config.get("arrive_radius", 0.65))


func _turn_toward_point(dt: float, at: Vector3) -> void:
	var dx := at.x - pos.x
	var dz := at.z - pos.z
	if dx * dx + dz * dz <= 1e-8:
		return
	_turn_toward_yaw(dt, atan2(-dx, -dz))


func _turn_toward_yaw(dt: float, want: float) -> void:
	var rate := float(config.get("turn_rate", 6.0))
	yaw = lerp_angle(yaw, want, 1.0 - exp(-rate * dt))


func _vehicle_zone_forbids(at: Vector3, dir: Vector3, allow_key: String) -> bool:
	var bumper := float(vehicle.get("bumper", 1.5))
	for pt in [at, at + dir * bumper]:
		var z := _query_zone(pt, -1.0)
		if not z.is_empty() and not bool(z.get(allow_key, true)):
			return true
	return false


func _query_zone(at: Vector3, hour: float) -> Dictionary:
	var z_cb := _cb("zones")
	if z_cb.is_valid():
		var res: Variant = z_cb.call(at, hour)
		return res if res is Dictionary else {}
	if pursuit != null and pursuit.has_method("zone_at"):
		return pursuit.zone_at(at, hour)
	return {}


func _say(line_key: String, info := {}) -> void:
	if _bark_cd > 0.0 and not URGENT_BARKS.has(line_key):
		return
	_bark_cd = float(config.get("bark_cooldown", 2.5))
	var say_cb := _cb("say")
	if say_cb.is_valid():
		say_cb.call(self, line_key, info)


func _cb(name: String) -> Callable:
	var c: Variant = callbacks.get(name)
	return c if c is Callable else Callable()


func _push_event(kind: String, data := {}) -> void:
	var ev := {"kind": kind}
	ev.merge(data)
	_events.append(ev)


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	var dx := a.x - b.x
	var dz := a.z - b.z
	return sqrt(dx * dx + dz * dz)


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
	return {
		"id": id,
		"state": int(mode),
		"pos": _v3_out(pos),
		"yaw": yaw,
		"meter": meter,
		"seen": seen,
		"known_pos": _v3_out(known_pos),
		"known_vel": _v3_out(known_vel),
		"catch_progress": catch_progress,
		"vehicle": vehicle.duplicate(true),
		"state_time": _state_time,
		"unseen_time": _unseen_time,
		"lure_pos": _v3_out(_lure_pos),
		"lure_left": _lure_left,
		"search_left": _search_left,
		"search_look": _search_look,
		"search_goal": _v3_out(_search_goal),
		"investigate_look": _investigate_look,
		"oddity_id": _oddity_id,
		"waypoint_idx": _waypoint_idx,
		"beat_back": _beat_back,
		"beat_pause": _beat_pause,
		"stuck_anchor": _v3_out(_stuck_anchor),
		"stuck_time": _stuck_time,
		"stuck_stage": _stuck_stage,
		"sidestep_sign": _sidestep_sign,
		"search_stuck_skips": _search_stuck_skips,
		"bark_cd": _bark_cd,
		"oddity_cd": _oddity_cd,
		"zone_give_up": _zone_give_up,
		"missing_time": _missing_time,
	}


func restore(data: Dictionary) -> void:
	id = str(data.get("id", id))
	mode = clampi(int(data.get("state", 0)), 0, State.RETURN) as State
	pos = _v3_in(data.get("pos"), pos)
	yaw = float(data.get("yaw", yaw))
	meter = clampf(float(data.get("meter", 0.0)), 0.0, 1.0)
	seen = bool(data.get("seen", false))
	known_pos = _v3_in(data.get("known_pos"), Vector3.INF)
	known_vel = _v3_in(data.get("known_vel"), Vector3.ZERO)
	catch_progress = clampf(float(data.get("catch_progress", 0.0)), 0.0, 1.0)
	if data.has("vehicle") and data.vehicle is Dictionary:
		vehicle = data.vehicle.duplicate(true)
	_state_time = float(data.get("state_time", 0.0))
	_unseen_time = float(data.get("unseen_time", 0.0))
	_lure_pos = _v3_in(data.get("lure_pos"), Vector3.ZERO)
	_lure_left = float(data.get("lure_left", 0.0))
	_search_left = float(data.get("search_left", 0.0))
	_search_look = float(data.get("search_look", 0.0))
	_search_goal = _v3_in(data.get("search_goal"), Vector3.INF)
	_investigate_look = float(data.get("investigate_look", 0.0))
	_oddity_id = str(data.get("oddity_id", ""))
	_waypoint_idx = maxi(0, int(data.get("waypoint_idx", 0)))
	_beat_back = bool(data.get("beat_back", false))
	_beat_pause = float(data.get("beat_pause", 0.0))
	_stuck_anchor = _v3_in(data.get("stuck_anchor"), pos)
	_stuck_time = float(data.get("stuck_time", 0.0))
	_stuck_stage = int(data.get("stuck_stage", 0))
	_sidestep_sign = float(data.get("sidestep_sign", 1.0))
	_search_stuck_skips = int(data.get("search_stuck_skips", 0))
	_bark_cd = float(data.get("bark_cd", 0.0))
	_oddity_cd = float(data.get("oddity_cd", 0.0))
	_zone_give_up = float(data.get("zone_give_up", 0.0))
	_missing_time = float(data.get("missing_time", 0.0))
	_path.clear()
	_path_goal = Vector3.INF
	_repath_cd = 0.0

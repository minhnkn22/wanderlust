extends RefCounted
## Climbing, ledges, ladders, pipes and ropes over walking/ground.gd and/or Godot 3D physics,
## driving any people/controller.gd figure through `person.seat` so hands and feet meet the hold.
##
## Plain numeric input only (no key names, no story or place names, no absolute heights):
##   var climb := Climb.new(person, ground)
##   var found := climb.find_hold(person.global_position, forward)
##   if found.ok: climb.start(found.hold, person.global_position, yaw, velocity)
##   climb.step(dt, climb_input, strafe_input, fast)
##
## Metres, seconds, radians, +Y up, forward -Z.

const Ground := preload("ground.gd")
const Rope := preload("rope.gd")

enum { IDLE, APPROACH, HANG, CLIMB, PULL_UP, CLIMB_DOWN, DROP }

const GRAVITY := 9.81
const MAX_SUBSTEP := 1.0 / 60.0
const STAND_HEIGHT := 1.78
const LOW_HEIGHT := 1.15
const BODY_RADIUS := 0.28
## Reach limits from Veil player.gd (REACH_UP = 2.25, SCRAMBLE = 2.95, STEP = 0.45 min climb).
const MIN_RISE := 0.45
const REACH_UP := 2.25
const MAX_REACH := 2.95
const SHIMMY_SPEED := 0.85
const LADDER_UP := 1.5
const LADDER_DOWN := 2.0
const LADDER_FAST_DOWN := 3.4
const PIPE_UP := 1.15
const PIPE_DOWN := 2.4
const ROPE_UP := 1.25
const ROPE_DOWN := 2.2
const ROPE_FAST_DOWN := 3.8
const MANTLE_BASE := 0.34
const MANTLE_PER_M := 0.24
const RELEASE_TIME := 0.20
const Near := preload("near.gd")
const DEFAULT_RUNG_SPACING := 0.29
const DEFAULT_LADDER_WIDTH := 0.44

signal started(hold: Dictionary)
signal finished(at: Vector3, crouched: bool)
signal dropped(at: Vector3)
signal cancelled(at: Vector3)
signal refused(reason: String)

var person: Node3D = null
var ground: Object = null
var space: PhysicsDirectSpaceState3D = null
var use_physics := true
var wall_mask := 1
var exclude: Array[RID] = []
## Declared holds of the place: ladders, pipes, ledges, ropes.
var climbs: Array[Dictionary] = []
## Shared occupancy & cooldown registry across climbers: {"claims": {}, "cooldown": {}}.
var registry: Dictionary = {}
## Unique climber id for occupancy claims.
var climber_id := ""
## Optional func(hold: Dictionary) -> bool to forbid specific climbs (e.g. watchtower legs).
var allow_hold := Callable()
## Optional func() -> String returning "" if climber is free to climb, else refusal reason.
var can_climb := Callable()
## Optional func(world: Vector3) -> bool checking if a standing spot is valid.
var spot_clear := Callable()
## Optional func(world: Vector3) -> float returning floor height or NAN.
var floor_at := Callable()
## Optional func(kind: String, at: Vector3) for audio cues ("grab", "rung", "mantle", "drop").
var on_step := Callable()
## Optional func(reason: String) when a climb is refused.
var on_refuse := Callable()

var tires := false
var stamina := 1.0
var scramble_stamina := 0.3
var allow_crouch_mantle := true
var auto_step_person := true
var fall_on_drop := true

var state := IDLE
var hold := {}
var position := Vector3.ZERO
var yaw := 0.0
var velocity := Vector3.ZERO
var last_refusal := ""
var ended_crouched := false
## Current lateral offset along a ledge (metres from hold centre) or height on ladder/pipe/rope.
var along := 0.0
var high := 0.0

var _prev_seat := Callable()
var _bound := false
var _blend := 0.0
var _reversing := false
var _phase := 0.0
var _duration := 0.3
var _from_pos := Vector3.ZERO
var _from_vel := Vector3.ZERO
var _to_pos := Vector3.ZERO
var _from_yaw := 0.0
var _target_yaw := 0.0
var _hold_out := Vector3.BACK
var _step_accum := 0.0
var _shimmy_phase := 0.0
var _drop_ground_y := NAN
var _drop_offsets := {}
## Seconds by which a hold is free again, the same for all who share a `registry`. A game that stops or hurries its time gives its own;
## otherwise it is the computer's.
var now := Callable()
var _quiet := false
# The floor under the ledge they hang from, or NAN if there is none near. A low wall is leaned over, not hung from.
var _foot_y := NAN

# Measured body geometry from person.skeleton (defaults match Fixture scale 1.0).
var _body_scale := 1.0
var _hip_h := 0.87
var _shoulder_above_hip := 0.48
var _arm_reach := 0.62
var _leg_reach := 0.80
var _ankle_h := 0.07
var _shoulder_half_w := 0.20
var _measured_rig: Skeleton3D = null

var _near := Near.new(18.0, 4.0)

# Current computed limb targets (world space) for pose().
var _pose_hip := Vector3.ZERO
var _pose_lh := Vector3.ZERO
var _pose_rh := Vector3.ZERO
var _pose_lf := Vector3.ZERO
var _pose_rf := Vector3.ZERO
var _pose_l_palm := [Vector3.DOWN, Vector3.FORWARD]
var _pose_r_palm := [Vector3.DOWN, Vector3.FORWARD]
var _pose_lean := 0.08
var _pose_nod := 0.0
var _pose_turn := 0.0
var _pose_le := Vector3(0.55, -0.7, -0.65)
var _pose_re := Vector3(-0.55, -0.7, -0.65)
var _pose_lk := Vector3(0.72, 0.2, 0.65)
var _pose_rk := Vector3(-0.72, 0.2, 0.65)


func _init(of_person: Node3D = null, of_ground: Object = null) -> void:
	person = of_person
	ground = of_ground
	climber_id = str(get_instance_id())
	if is_instance_valid(person):
		position = person.global_position
		yaw = person.global_rotation.y
		_measure_body()


func active() -> bool:
	return state != IDLE


func add_collision_exception_with(body: CollisionObject3D) -> void:
	if body == null: return
	var rid := body.get_rid()
	if rid not in exclude: exclude.append(rid)


func remove_collision_exception_with(body: CollisionObject3D) -> void:
	if body == null: return
	exclude.erase(body.get_rid())


func invalidate_blocks() -> void:
	_near.forget()


## Registers a declared climb hold (ladder, pipe, ledge, or rope) and returns it.
func add_climb(spec: Dictionary) -> Dictionary:
	var h := _normalize_hold(spec)
	climbs.append(h)
	return h


func clear_climbs() -> void:
	climbs.clear()


## Marks a hold as on cooldown (e.g. after someone fell off it, matching Veil climbs.gd).
func set_cooldown(hold_id: String, seconds: float) -> void:
	if hold_id.is_empty(): return
	if not registry.has("cooldown"): registry["cooldown"] = {}
	registry["cooldown"][hold_id] = _time() + seconds


func _time() -> float: return now.call() if now.is_valid() else Time.get_ticks_msec() / 1000.0


func _measure_body() -> void:
	if not is_instance_valid(person): return
	var rig: Skeleton3D = person.get("skeleton")
	if rig == null or rig == _measured_rig: return
	_measured_rig = rig
	var hips := rig.find_bone("Hips")
	var sh_l := rig.find_bone("LeftUpperArm")
	var el_l := rig.find_bone("LeftLowerArm")
	var ha_l := rig.find_bone("LeftHand")
	var up_l := rig.find_bone("LeftUpperLeg")
	var lo_l := rig.find_bone("LeftLowerLeg")
	var fo_l := rig.find_bone("LeftFoot")
	if hips < 0 or sh_l < 0 or el_l < 0 or ha_l < 0 or up_l < 0 or lo_l < 0 or fo_l < 0:
		return
	var p_hip := rig.get_bone_global_rest(hips).origin
	var p_sh := rig.get_bone_global_rest(sh_l).origin
	var p_el := rig.get_bone_global_rest(el_l).origin
	var p_ha := rig.get_bone_global_rest(ha_l).origin
	var p_up := rig.get_bone_global_rest(up_l).origin
	var p_lo := rig.get_bone_global_rest(lo_l).origin
	var p_fo := rig.get_bone_global_rest(fo_l).origin
	_hip_h = maxf(0.35, p_hip.y)
	_body_scale = _hip_h / 0.87
	_shoulder_above_hip = maxf(0.2, p_sh.y - p_hip.y)
	_shoulder_half_w = clampf(absf(p_sh.x), 0.12, 0.30)
	var upper_len := p_sh.distance_to(p_el)
	var fore_len := p_el.distance_to(p_ha)
	_arm_reach = upper_len + fore_len + 0.075 * _body_scale
	_leg_reach = p_up.distance_to(p_lo) + p_lo.distance_to(p_fo)
	_ankle_h = clampf(p_fo.y, 0.03, 0.16)


func _space() -> PhysicsDirectSpaceState3D:
	if not use_physics: return null
	if space != null: return space
	if is_instance_valid(person) and person.is_inside_tree():
		return person.get_world_3d().direct_space_state
	return null


func _near_blocks(at: Vector3) -> Dictionary: return _near.of(ground, at)


func _refuse(reason: String) -> Dictionary:
	last_refusal = reason
	if _quiet: return {"ok": false, "reason": reason, "hold": {}}
	refused.emit(reason)
	if on_refuse.is_valid(): on_refuse.call(reason)
	return {"ok": false, "reason": reason, "hold": {}}


static func _normalize_hold(spec: Dictionary) -> Dictionary:
	var h := spec.duplicate()
	var kind: String = str(h.get("kind", "ledge"))
	h["kind"] = kind
	if h.has("normal"):
		var n: Vector3 = h.normal
		var out := Vector3(n.x, 0.0, n.z)
		out = out.normalized() if out.length_squared() > 1e-6 else Vector3.BACK
		h["normal"] = out
		h["yaw"] = atan2(out.x, out.z)
	else:
		var yw: float = float(h.get("yaw", 0.0))
		h["yaw"] = yw
		h["normal"] = Vector3(sin(yw), 0.0, cos(yw))
	if kind == "ladder":
		h["width"] = float(h.get("width", DEFAULT_LADDER_WIDTH))
		h["rung_spacing"] = maxf(0.14, float(h.get("rung_spacing", DEFAULT_RUNG_SPACING)))
		h["lean"] = float(h.get("lean", 0.0))
		h["height"] = maxf(0.5, float(h.get("height", 3.0)))
	elif kind == "pipe":
		h["radius"] = maxf(0.02, float(h.get("radius", 0.045)))
		h["height"] = maxf(0.5, float(h.get("height", 3.0)))
	elif kind == "ledge":
		if not h.has("edge") and h.has("at"): h["edge"] = h.at
		h["left"] = float(h.get("left", -0.6))
		h["right"] = float(h.get("right", 0.6))
	return h


# ----------------------------------------------------------- hold discovery

## Finds a climbable hold ahead of `feet` along `forward_dir`.
## Checks declared climbs (ladders, pipes, ledges, ropes), then automatic wall/ledge edges
## from `ground.blocks` (near-cache) and/or Godot 3D physics (`space`).
## `opts`: {"kind": "", "down": false, "max_dist": 2.2, "auto_pull_up": false, "quiet": false}. `quiet` is for a game that asks in
## every picture whether to show a prompt: no `refused` is sent then.
## Returns `{ok: bool, reason: String, hold: Dictionary}`.
func find_hold(feet: Vector3, forward_dir: Vector3, opts := {}) -> Dictionary:
	_quiet = opts.get("quiet", false)
	var found := _find_hold(feet, forward_dir, opts)
	_quiet = false
	return found


func _find_hold(feet: Vector3, forward_dir: Vector3, opts: Dictionary) -> Dictionary:
	last_refusal = ""
	if state != IDLE: return _refuse("busy")
	if can_climb.is_valid():
		var why: String = str(can_climb.call())
		if not why.is_empty(): return _refuse(why)
	var dir := Vector3(forward_dir.x, 0.0, forward_dir.z)
	dir = dir.normalized() if dir.length_squared() > 1e-6 else Vector3.FORWARD
	var want_kind: String = str(opts.get("kind", ""))
	var want_down: bool = bool(opts.get("down", false))
	var max_dist: float = float(opts.get("max_dist", 2.0))
	var near := _near_blocks(feet)
	var sp := _space()

	var fail := "no_hold"
	# 1. Declared climbs (ladders, pipes, ropes, declared ledges).
	var best_declared := {}
	var best_d := 1e9
	for raw: Dictionary in climbs:
		var h := _normalize_hold(raw)
		if not want_kind.is_empty() and h.kind != want_kind: continue
		var check_res := _check_declared(h, feet, dir, max_dist, want_down, near, sp)
		if not check_res.ok:
			if check_res.reason != "too_far" and check_res.reason != "no_hold":
				fail = check_res.reason
			continue
		var d: float = float(check_res.dist)
		if d < best_d:
			best_d = d
			best_declared = check_res.hold
	if not best_declared.is_empty():
		return {"ok": true, "reason": "", "hold": best_declared}

	# 2. Automatic ledge / wall-top edge discovery (up or climb-down).
	if want_kind.is_empty() or want_kind == "ledge":
		var ledge_res := _find_climb_down(feet, dir, near, sp) if want_down else _find_ledge(feet, dir, near, sp, opts)
		if ledge_res.ok:
			return ledge_res
		if ledge_res.reason != "no_hold":
			fail = ledge_res.reason

	# 3. Automatic rope anchor if specifically requested.
	if want_kind == "rope":
		var rope_res := Rope.find_anchor(feet, dir, ground, sp, {
			"mask": wall_mask, "exclude": exclude, "near_blocks": near, "allow_hold": allow_hold
		})
		if rope_res.ok:
			return {"ok": true, "reason": "", "hold": rope_res.anchor}
		if rope_res.reason != "no_hold": fail = rope_res.reason

	return _refuse(fail)


## Convenience wrapper to find a climb-down hold over an edge ahead.
func find_climb_down(feet: Vector3, forward_dir: Vector3, opts := {}) -> Dictionary:
	var o := opts.duplicate()
	o["down"] = true
	return find_hold(feet, forward_dir, o)


static func _lost_rope(h: Dictionary) -> bool:
	if h.get("kind") != "rope" or not h.has("rope"): return false
	return not is_instance_valid(h.rope) or (h.rope.has_method("anchored") and not h.rope.anchored())


func _check_declared(h: Dictionary, feet: Vector3, dir: Vector3, max_dist: float,
		want_down: bool, near: Dictionary, sp: PhysicsDirectSpaceState3D) -> Dictionary:
	var hid: String = str(h.get("id", ""))
	if not hid.is_empty():
		if registry.has("cooldown") and float(registry["cooldown"].get(hid, -INF)) > _time():
			return {"ok": false, "reason": "cooldown"}
		if registry.has("claims"):
			var owner: String = str(registry["claims"].get(hid, ""))
			if not owner.is_empty() and owner != climber_id:
				return {"ok": false, "reason": "occupied"}
	if _lost_rope(h): return {"ok": false, "reason": "no_hold"}
	if h.kind == "rope":
		var rope_node: Node3D = h.get("rope")
		if is_instance_valid(rope_node) and rope_node.has_method("anchored"):
			var anch: Dictionary = rope_node.anchor
			h = h.duplicate()
			h.merge(anch, false)
			h["rope"] = rope_node
			h["at"] = anch.foot
			h["top"] = anch.top
			h["height"] = maxf(0.5, (anch.top as Vector3).y - (anch.foot as Vector3).y)
	var out: Vector3 = h.normal
	if h.kind in ["ladder", "pipe", "rope"]:
		var bot: Vector3 = h.at
		var height_m: float = float(h.height)
		var lean_m: float = float(h.get("lean", 0.0))
		var top_rung: Vector3 = _vertical_point(bot, out, lean_m, height_m)
		var land: Vector3 = h.land if h.has("land") else (top_rung - out * 0.95)
		var d_bot := feet.distance_to(bot)
		var d_top := feet.distance_to(land)
		var from_top := false
		var dist := d_bot
		if want_down:
			if d_top > max_dist + 0.6: return {"ok": false, "reason": "too_far"}
			from_top = true
			dist = d_top
		else:
			if d_top < d_bot and feet.y > bot.y + height_m * 0.55 and d_top <= max_dist + 0.6:
				from_top = true
				dist = d_top
			elif d_bot <= max_dist:
				from_top = false
				dist = d_bot
			elif h.kind == "rope" and feet.y >= bot.y - 0.5 and feet.y <= top_rung.y + 0.5:
				# Mid-rope grab (e.g. jumping to a hanging rope).
				var on_rope: Vector3 = h.rope.point_at_height(feet.y + 1.2) if h.has("rope") and is_instance_valid(h.rope) else bot.lerp(top_rung, clampf((feet.y - bot.y) / height_m, 0.0, 1.0))
				var d_mid := Vector2(feet.x - on_rope.x, feet.z - on_rope.z).length()
				if d_mid <= max_dist:
					dist = d_mid
					from_top = false
				else:
					return {"ok": false, "reason": "too_far"}
			else:
				return {"ok": false, "reason": "too_far"}
		if not from_top and not Rope._room_clear(land, STAND_HEIGHT, near, sp, wall_mask, exclude):
			# Allow climbing partway even if top is blocked, UNLESS caller requires full climb;
			# top pull-up will re-check and refuse "no_room".
			pass
		if allow_hold.is_valid() and not bool(allow_hold.call(h)):
			return {"ok": false, "reason": "forbidden"}
		var out_h := h.duplicate()
		out_h["from_top"] = from_top
		out_h["land"] = land
		return {"ok": true, "dist": dist, "hold": out_h}
	if h.kind == "ledge":
		var edge: Vector3 = h.edge
		var right := (-out).cross(Vector3.UP).normalized()
		var rel := feet - edge
		var proj := clampf(rel.dot(right), float(h.left), float(h.right))
		var nearest := edge + right * proj
		var horiz := Vector2(feet.x - nearest.x, feet.z - nearest.z).length()
		if horiz > max_dist: return {"ok": false, "reason": "too_far"}
		var rise := edge.y - feet.y
		if want_down:
			if absf(rise) > 0.65: return {"ok": false, "reason": "too_far"}
			var out_h := h.duplicate()
			out_h["from_top"] = true
			out_h["along"] = proj
			out_h["land"] = nearest - out * 0.65
			return {"ok": true, "dist": horiz, "hold": out_h}
		if rise < MIN_RISE: return {"ok": false, "reason": "too_low"}
		if rise > MAX_REACH: return {"ok": false, "reason": "too_high"}
		if dir.dot(-out) < 0.1: return {"ok": false, "reason": "too_far"}
		var land: Vector3 = h.land if h.has("land") else (nearest - out * 0.62 + Vector3(0, 0.03, 0))
		if allow_hold.is_valid() and not bool(allow_hold.call(h)):
			return {"ok": false, "reason": "forbidden"}
		var out_h := h.duplicate()
		out_h["from_top"] = false
		out_h["along"] = proj
		out_h["land"] = land
		return {"ok": true, "dist": horiz, "hold": out_h}
	return {"ok": false, "reason": "no_hold"}


func _find_ledge(feet: Vector3, dir: Vector3, near: Dictionary, sp: PhysicsDirectSpaceState3D, opts: Dictionary) -> Dictionary:
	var best_reason := "no_hold"
	var wall_normal := -dir
	var wall_pos := Vector3.INF
	var wall_block: Dictionary = {}
	# First probe horizontal face ahead to get accurate wall outward normal.
	for probe_h: float in [0.9, 1.45, 0.55]:
		var orig := feet + Vector3(0, probe_h, 0)
		var wh := Rope._ray_world(orig, orig + dir * 1.45, near, sp, wall_mask, exclude)
		if not wh.is_empty() and absf((wh.normal as Vector3).y) < 0.35:
			wall_normal = Vector3((wh.normal as Vector3).x, 0.0, (wh.normal as Vector3).z).normalized()
			wall_pos = wh.position
			if wh.get("source") == "block": wall_block = wh.block
			break

	var probe_dir := -wall_normal if wall_pos.is_finite() else dir
	var base_xz := Vector3(wall_pos.x, feet.y, wall_pos.z) if wall_pos.is_finite() else feet
	var offsets: Array = [0.22, 0.45, 0.72, 1.0] if wall_pos.is_finite() else [0.55, 0.80, 1.05, 1.30]
	for off: float in offsets:
		var over := base_xz + probe_dir * off
		# Probe higher than MAX_REACH so we can distinguish "too_high" from "no_hold",
		# AND if that hits an overhang/roof above MAX_REACH, probe again beneath it so
		# low-headroom ledges under balconies or eaves are still found.
		var top := Rope._ray_world(over + Vector3(0, MAX_REACH + 2.2, 0), over + Vector3(0, 0.25, 0), near, sp, wall_mask, exclude, ground)
		if not top.is_empty() and (top.position as Vector3).y - feet.y > MAX_REACH:
			for probe_top: float in [MAX_REACH - 0.05, REACH_UP - 0.05]:
				var under := Rope._ray_world(over + Vector3(0, probe_top, 0), over + Vector3(0, 0.25, 0), near, sp, wall_mask, exclude, ground)
				if not under.is_empty() and (under.normal as Vector3).y >= 0.7:
					top = under
					break
		if top.is_empty(): continue
		var tn: Vector3 = top.normal
		if tn.y < 0.7:
			best_reason = "too_steep"
			continue
		var rise: float = (top.position as Vector3).y - feet.y
		if rise < MIN_RISE:
			if best_reason == "no_hold": best_reason = "too_low"
			continue
		if rise > MAX_REACH:
			best_reason = "too_high"
			continue
		if tires and rise > REACH_UP and stamina < scramble_stamina:
			best_reason = "low_stamina"
			continue
		var land: Vector3 = (top.position as Vector3) + Vector3(0, 0.03, 0)
		var out := wall_normal
		var edge_pt := Vector3(wall_pos.x, (top.position as Vector3).y, wall_pos.z) if wall_pos.is_finite() else Vector3(over.x, (top.position as Vector3).y, over.z) + out * 0.25
		# Ensure hang position in front of wall is clear.
		var hang_foot := Vector3(edge_pt.x, feet.y, edge_pt.z) + out * _standoff()
		if not Rope._corridor_clear(hang_foot, land, near, sp, wall_mask, exclude, 0.0):
			best_reason = "blocked_overhead"
			continue
		var low_only := not Rope._room_clear(land, STAND_HEIGHT, near, sp, wall_mask, exclude)
		if low_only:
			if not allow_crouch_mantle or not Rope._room_clear(land, LOW_HEIGHT, near, sp, wall_mask, exclude):
				best_reason = "no_room"
				continue
		if spot_clear.is_valid() and not bool(spot_clear.call(land)):
			best_reason = "no_room"
			continue
		var span := _measure_ledge_span(edge_pt, out, wall_block, near, sp)
		var cand := {
			"kind": "ledge",
			"edge": edge_pt,
			"at": edge_pt,
			"normal": out,
			"yaw": atan2(out.x, out.z),
			"left": span.x,
			"right": span.y,
			"along": 0.0,
			"land": land,
			"low": low_only,
			"rise": rise,
			"from_top": false,
			"auto_pull_up": bool(opts.get("auto_pull_up", false)),
		}
		if allow_hold.is_valid() and not bool(allow_hold.call(cand)):
			best_reason = "forbidden"
			continue
		return {"ok": true, "reason": "", "hold": cand}
	return {"ok": false, "reason": best_reason, "hold": {}}


func _find_climb_down(feet: Vector3, dir: Vector3, near: Dictionary, sp: PhysicsDirectSpaceState3D) -> Dictionary:
	var best_reason := "no_hold"
	# Step forward over the edge we stand on to detect a drop-off.
	for off: float in [0.55, 0.85, 1.15]:
		var over := feet + dir * off
		if not Rope._segment_clear(feet + Vector3(0, 0.9, 0), over + Vector3(0, 0.9, 0), near, sp, wall_mask, exclude):
			best_reason = "wall_in_way"
			continue
		var drop_hit := Rope._ray_world(over + Vector3(0, 0.3, 0), over - Vector3(0, 8.0, 0), near, sp, wall_mask, exclude, ground)
		var floor_y: float = (drop_hit.position as Vector3).y if not drop_hit.is_empty() else feet.y - 4.0
		var drop := feet.y - floor_y
		if drop < MIN_RISE + 0.35:
			best_reason = "too_low"
			continue
		# Ray backward just below the top edge to find the exact outer wall face and normal.
		var face := Rope._ray_world(over + Vector3(0, -0.35, 0), feet + Vector3(0, -0.35, 0), near, sp, wall_mask, exclude)
		var out := dir
		var edge_pt := feet + dir * (off - 0.25)
		var blk := {}
		if not face.is_empty() and absf((face.normal as Vector3).y) < 0.35:
			out = Vector3((face.normal as Vector3).x, 0.0, (face.normal as Vector3).z).normalized()
			edge_pt = Vector3((face.position as Vector3).x, feet.y, (face.position as Vector3).z)
			if face.get("source") == "block": blk = face.block
		# Make sure there is room to hang in front of the edge without probing below the floor.
		var hang_y := maxf(floor_y + 0.06, edge_pt.y - _hang_drop())
		var hang_h := clampf(edge_pt.y - hang_y, 0.7, 1.35)
		var hang_check := Vector3(edge_pt.x, hang_y, edge_pt.z) + out * _standoff()
		if not Rope._room_clear(hang_check, hang_h, near, sp, wall_mask, exclude, _hang_radius()):
			best_reason = "no_room"
			continue
		var span := _measure_ledge_span(edge_pt, out, blk, near, sp)
		var cand := {
			"kind": "ledge",
			"edge": edge_pt,
			"at": edge_pt,
			"normal": out,
			"yaw": atan2(out.x, out.z),
			"left": span.x,
			"right": span.y,
			"along": 0.0,
			"land": feet,
			"low": false,
			"from_top": true,
		}
		if allow_hold.is_valid() and not bool(allow_hold.call(cand)):
			best_reason = "forbidden"
			continue
		return {"ok": true, "reason": "", "hold": cand}
	return {"ok": false, "reason": best_reason, "hold": {}}


## Measures how far left (negative) and right (positive) a ledge continues along the wall.
func _measure_ledge_span(edge_pt: Vector3, out: Vector3, wall_block: Dictionary,
		near: Dictionary, sp: PhysicsDirectSpaceState3D) -> Vector2:
	var right := (-out).cross(Vector3.UP).normalized()
	if not wall_block.is_empty():
		var rot: float = float(wall_block.get("rotation", 0.0))
		var local_p := (edge_pt - (wall_block.at as Vector3)).rotated(Vector3.UP, -rot)
		var local_r := right.rotated(Vector3.UP, -rot)
		var half: Vector3 = (wall_block.size as Vector3) * 0.5
		var lo := -4.0
		var hi := 4.0
		for axis in [0, 2]:
			if absf(local_r[axis]) < 1e-4: continue
			var t0 := (-half[axis] - local_p[axis]) / local_r[axis]
			var t1 := (half[axis] - local_p[axis]) / local_r[axis]
			lo = maxf(lo, minf(t0, t1))
			hi = minf(hi, maxf(t0, t1))
		return Vector2(minf(lo, -0.25), maxf(hi, 0.25))
	# Physics-only wall: trace left and right along the wall face.
	var limits := [0.0, 0.0]
	for idx in 2:
		var s := -1.0 if idx == 0 else 1.0
		var far := 0.0
		for step_i in range(1, 17):
			var d := 0.25 * float(step_i)
			var probe := edge_pt + right * (s * d)
			# Verify wall still exists just below edge, top exists just behind, and open space above.
			var face := Rope._ray_world(probe + out * 0.45 + Vector3(0, -0.25, 0), probe - out * 0.35 + Vector3(0, -0.25, 0), near, sp, wall_mask, exclude)
			if face.is_empty(): break
			var above := Rope._ray_world(probe - out * 0.25 + Vector3(0, 0.45, 0), probe - out * 0.25 + Vector3(0, -0.25, 0), near, sp, wall_mask, exclude)
			if above.is_empty() or absf((above.position as Vector3).y - edge_pt.y) > 0.15: break
			if not Rope._segment_clear(edge_pt + out * _standoff() + Vector3(0, -0.25, 0), probe + out * _standoff() + Vector3(0, -0.25, 0), near, sp, wall_mask, exclude):
				break
			far = d
		limits[idx] = s * far
	return Vector2(limits[0], limits[1])


# ----------------------------------------------------------- state transitions

## Begins climbing `target_hold`. Smoothly brakes from `start_velocity` without snapping.
func start(target_hold: Dictionary, start_pos := Vector3.INF, start_yaw := NAN, start_velocity := Vector3.ZERO) -> bool:
	if state != IDLE:
		_refuse("busy")
		return false
	if target_hold.is_empty() or _lost_rope(target_hold):
		_refuse("no_hold")
		return false
	if can_climb.is_valid():
		var why: String = str(can_climb.call())
		if not why.is_empty():
			_refuse(why)
			return false
	hold = _normalize_hold(target_hold)
	var hid: String = str(hold.get("id", ""))
	if not hid.is_empty():
		if registry.has("cooldown") and float(registry["cooldown"].get(hid, -INF)) > _time():
			_refuse("cooldown")
			return false
		if registry.has("claims"):
			var owner: String = str(registry["claims"].get(hid, ""))
			if not owner.is_empty() and owner != climber_id:
				_refuse("occupied")
				return false
		else:
			registry["claims"] = {}
		registry["claims"][hid] = climber_id
	_measure_body()
	if start_pos.is_finite(): position = start_pos
	elif is_instance_valid(person): position = person.global_position
	if is_finite(start_yaw): yaw = start_yaw
	elif is_instance_valid(person): yaw = person.global_rotation.y
	velocity = start_velocity
	ended_crouched = false
	_reversing = false
	_hold_out = hold.normal
	_target_yaw = float(hold.yaw)
	along = float(hold.get("along", 0.0))
	_step_accum = 0.0
	_shimmy_phase = 0.0
	_bind_person()

	_foot_y = _foot_of(_near_blocks(position)) if hold.kind == "ledge" else NAN
	var from_top: bool = bool(hold.get("from_top", false))
	_from_pos = position
	_from_vel = start_velocity
	_from_yaw = yaw
	_phase = 0.0

	if from_top:
		if hold.kind in ["ladder", "pipe", "rope"]:
			high = maxf(0.0, float(hold.height) - _top_climb_margin())
			_to_pos = _vertical_body_pos(high)
		else:
			_to_pos = _ledge_body_pos(along)
		var dist := _from_pos.distance_to(_to_pos)
		_duration = clampf(0.45 + dist * 0.25 + start_velocity.length() * 0.04, 0.35, 1.1)
		state = CLIMB_DOWN
	else:
		if hold.kind in ["ladder", "pipe", "rope"]:
			var bot_y: float = (hold.at as Vector3).y
			high = clampf(position.y - bot_y, 0.0, maxf(0.0, float(hold.height) - _top_climb_margin()))
			_to_pos = _vertical_body_pos(high)
		else:
			_to_pos = _ledge_body_pos(along)
		var dist := _from_pos.distance_to(_to_pos)
		_duration = clampf(0.16 + dist / 3.2 + start_velocity.length() * 0.045, 0.16, 0.65)
		state = APPROACH
	_blend = 0.0
	_compute_pose(0.0)
	_emit_step("grab")
	started.emit(hold)
	return true


## Initiates pull-up / mantle onto the top surface from HANG or top of CLIMB.
func pull_up() -> bool:
	if state == PULL_UP and _reversing:
		_reversing = false
		return true
	if state != HANG and state != CLIMB:
		_refuse("not_hanging")
		return false
	var land := _resolve_landing()
	var near := _near_blocks(land)
	var sp := _space()
	var low_only := not Rope._room_clear(land, STAND_HEIGHT, near, sp, wall_mask, exclude)
	if low_only:
		if not allow_crouch_mantle or not Rope._room_clear(land, LOW_HEIGHT, near, sp, wall_mask, exclude):
			_refuse("no_room")
			return false
	if spot_clear.is_valid() and not bool(spot_clear.call(land)):
		_refuse("no_room")
		return false
	if not Rope._corridor_clear(position, land, near, sp, wall_mask, exclude, 0.0):
		_refuse("blocked_overhead")
		return false
	hold["land"] = land
	hold["low"] = low_only
	if tires and hold.kind == "ledge" and float(hold.get("rise", 0.0)) > REACH_UP:
		stamina = maxf(0.0, stamina - 0.3)
	_from_pos = position
	_to_pos = land
	_phase = 0.0
	_reversing = false
	var rise := maxf(0.3, land.y - position.y)
	_duration = clampf(MANTLE_BASE + rise * MANTLE_PER_M, 0.48, 1.05)
	state = PULL_UP
	_emit_step("mantle")
	return true


## Safely disengages and drops clear of the wall (never jumps, never inside a wall, never stuck).
func drop() -> bool:
	if state == IDLE or state == DROP: return false
	var near := _near_blocks(position)
	var sp := _space()
	var clear_pos := _safe_drop_pos(position, _hold_out, near, sp)
	_from_pos = position
	_to_pos = clear_pos
	_drop_offsets = {
		"hip": _pose_hip - position,
		"lh": _pose_lh - position,
		"rh": _pose_rh - position,
		"lf": _pose_lf - position,
		"rf": _pose_rf - position,
	}
	_drop_ground_y = _floor_below(clear_pos, near, sp)
	if is_nan(_drop_ground_y): _drop_ground_y = clear_pos.y
	velocity = Vector3.ZERO
	_phase = 0.0
	_duration = RELEASE_TIME
	_release_rope_grip()
	state = DROP
	_emit_step("drop")
	return true


## Cancels halfway without jumping: reverses PULL_UP/CLIMB_DOWN smoothly, aborts APPROACH cleanly,
## or drops safely from HANG/CLIMB.
func cancel() -> bool:
	if state == IDLE: return false
	if state == PULL_UP:
		_reversing = true
		return true
	if state == CLIMB_DOWN:
		_reversing = true
		return true
	if state == APPROACH:
		# Stop right where we are safely (already near ground) and blend w -> 0.
		var near := _near_blocks(position)
		var sp := _space()
		var safe := _safe_drop_pos(position, _hold_out, near, sp)
		_from_pos = position
		_to_pos = safe
		_drop_offsets = {
			"hip": _pose_hip - position,
			"lh": _pose_lh - position,
			"rh": _pose_rh - position,
			"lf": _pose_lf - position,
			"rf": _pose_rf - position,
		}
		_drop_ground_y = _floor_below(safe, near, sp)
		if is_nan(_drop_ground_y): _drop_ground_y = safe.y
		velocity = Vector3.ZERO
		_phase = 0.0
		_duration = maxf(0.10, _blend * RELEASE_TIME)
		_release_rope_grip()
		state = DROP
		return true
	if state == DROP:
		return true
	return drop()


# ----------------------------------------------------------- simulation tick

## Advances climbing state with plain numeric inputs:
##   climb_input [-1, 1]: +1 up, -1 down (on ledge: >0.5 pulls up)
##   strafe_input [-1, 1]: +1 right, -1 left along a ledge (or swing pump on a free rope)
##   fast [0, 1]: fast climb / slide down
func step(dt: float, climb_input := 0.0, strafe_input := 0.0, fast := 0.0) -> Dictionary:
	if dt <= 0.0:
		return _status()
	climb_input = clampf(climb_input, -1.0, 1.0)
	strafe_input = clampf(strafe_input, -1.0, 1.0)
	fast = clampf(fast, 0.0, 1.0)
	if state == IDLE:
		if auto_step_person and is_instance_valid(person):
			person.step(dt)
		return _status()
	if state != DROP and _lost_rope(hold): drop()
	var left := dt
	while left > 1e-9 and state != IDLE:
		var h := minf(left, MAX_SUBSTEP)
		left -= h
		_step_sub(h, climb_input, strafe_input, fast)
	if state != IDLE: _compute_pose(dt)
	if is_instance_valid(person):
		person.global_position = position
		person.global_rotation = Vector3(0.0, yaw, 0.0)
		if auto_step_person:
			person.step(dt)
	return _status()


func _step_sub(h: float, climb_in: float, strafe_in: float, fast: float) -> void:
	match state:
		APPROACH:
			_phase = minf(1.0, _phase + h / maxf(_duration, 0.05))
			var u := smoothstep(0.0, 1.0, _phase)
			# Hermite blend with initial velocity smoothly damped to zero (no jerk at high speed).
			var h10 := _phase * (1.0 - _phase) * (1.0 - _phase) * _duration * 0.35
			var candidate := _from_pos.lerp(_to_pos, u) + Vector3(_from_vel.x, 0.0, _from_vel.z) * h10
			position = candidate
			yaw = lerp_angle(_from_yaw, _target_yaw, u)
			velocity = (position - _from_pos) * 0.0
			_blend = smoothstep(0.0, 0.85, _phase)
			if _phase >= 1.0:
				position = _to_pos
				yaw = _target_yaw
				_blend = 1.0
				if hold.kind == "ledge":
					if bool(hold.get("auto_pull_up", false)):
						state = HANG
						pull_up()
					else:
						state = HANG
				else:
					state = CLIMB
		HANG:
			_blend = 1.0
			yaw = _target_yaw
			if absf(strafe_in) > 0.05:
				var hand_margin := _hand_half_width() + 0.06
				var lo := float(hold.left) + hand_margin
				var hi := float(hold.right) - hand_margin
				if hi < lo:
					var mid := (float(hold.left) + float(hold.right)) * 0.5
					lo = mid
					hi = mid
				var target_along := clampf(along + strafe_in * SHIMMY_SPEED * h, lo, hi)
				if absf(target_along - along) > 1e-5:
					var cand_pos := _ledge_body_pos(target_along)
					var near := _near_blocks(cand_pos)
					var sp := _space()
					if _hang_spot_clear(cand_pos, position, near, sp):
						var moved := absf(target_along - along)
						along = target_along
						position = cand_pos
						_shimmy_phase += moved * 4.5
						_step_accum += moved
						if _step_accum > 0.45:
							_step_accum = 0.0
							_emit_step("grab")
			else:
				position = _ledge_body_pos(along)
			if climb_in > 0.5:
				pull_up()
			elif climb_in < -0.5:
				drop()
		CLIMB:
			_blend = 1.0
			yaw = _target_yaw
			var max_h := maxf(0.0, float(hold.height) - _top_climb_margin())
			var speed_up := LADDER_UP if hold.kind == "ladder" else (PIPE_UP if hold.kind == "pipe" else ROPE_UP)
			var speed_dn := lerpf(LADDER_DOWN, LADDER_FAST_DOWN, fast) if hold.kind == "ladder" else (
				PIPE_DOWN if hold.kind == "pipe" else lerpf(ROPE_DOWN, ROPE_FAST_DOWN, fast))
			var rate := climb_in * (speed_up if climb_in >= 0.0 else speed_dn)
			var prev_h := high
			high += rate * h
			if hold.kind == "ladder" and absf(climb_in) < 0.05:
				# Settle gently onto the nearest exact rung when paused so all 4 limbs rest on rungs.
				var spacing: float = float(hold.rung_spacing)
				var snapped := clampf(roundf(high / spacing) * spacing, 0.0, max_h)
				high = move_toward(high, snapped, 0.85 * h)
			# Step a live free-swinging rope if attached.
			if hold.kind == "rope" and hold.has("rope") and is_instance_valid(hold.rope):
				var rope_node: Node3D = hold.rope
				if rope_node.free_hang:
					rope_node.step(h, strafe_in)
			_step_accum += absf(high - prev_h)
			if _step_accum > (float(hold.get("rung_spacing", 0.35)) * 1.8):
				_step_accum = 0.0
				_emit_step("rung" if hold.kind == "ladder" else "grab")
			if high >= max_h and climb_in > 0.15:
				high = max_h
				position = _vertical_body_pos(high)
				if not (hold.kind == "rope" and hold.get("free_swing", false)):
					pull_up()
				return
			if high <= 0.0 and climb_in < -0.15:
				high = 0.0
				position = _vertical_body_pos(0.0)
				drop()
				return
			high = clampf(high, 0.0, max_h)
			position = _vertical_body_pos(high)
		PULL_UP:
			var dir_sign := -1.0 if _reversing else 1.0
			_phase = clampf(_phase + dir_sign * h / maxf(_duration, 0.08), 0.0, 1.0)
			# Rise clear of the edge while hands press down, then shift forward onto the landing.
			var up_u := smoothstep(0.0, 0.80, _phase)
			var over_u := smoothstep(0.32, 1.0, _phase)
			position = Vector3(
				lerpf(_from_pos.x, _to_pos.x, over_u),
				lerpf(_from_pos.y, _to_pos.y, up_u),
				lerpf(_from_pos.z, _to_pos.z, over_u)
			)
			yaw = _target_yaw
			_blend = 1.0 - smoothstep(0.76, 1.0, _phase)
			if _reversing and _phase <= 0.0:
				_reversing = false
				_blend = 1.0
				position = _from_pos
				state = HANG if hold.kind == "ledge" else CLIMB
				cancelled.emit(position)
			elif not _reversing and _phase >= 1.0:
				position = _to_pos
				ended_crouched = bool(hold.get("low", false))
				_finish(false)
		CLIMB_DOWN:
			var dir_sign := -1.0 if _reversing else 1.0
			_phase = clampf(_phase + dir_sign * h / maxf(_duration, 0.08), 0.0, 1.0)
			# Forward to edge first, then lower down cleanly.
			var over_u := smoothstep(0.0, 0.55, _phase)
			var dn_u := smoothstep(0.35, 1.0, _phase)
			position = Vector3(
				lerpf(_from_pos.x, _to_pos.x, over_u),
				lerpf(_from_pos.y, _to_pos.y, dn_u),
				lerpf(_from_pos.z, _to_pos.z, over_u)
			)
			yaw = lerp_angle(_from_yaw, _target_yaw, smoothstep(0.0, 0.65, _phase))
			_blend = smoothstep(0.10, 0.80, _phase)
			if _reversing and _phase <= 0.0:
				_reversing = false
				position = _from_pos
				_finish(true)
			elif not _reversing and _phase >= 1.0:
				position = _to_pos
				yaw = _target_yaw
				_blend = 1.0
				state = HANG if hold.kind == "ledge" else CLIMB
		DROP:
			_phase = minf(1.0, _phase + h / maxf(_duration, 0.05))
			var horiz_u := smoothstep(0.0, 1.0, _phase)
			position.x = lerpf(_from_pos.x, _to_pos.x, horiz_u)
			position.z = lerpf(_from_pos.z, _to_pos.z, horiz_u)
			_blend = maxf(0.0, 1.0 - _phase)
			if is_instance_valid(person) and "air" in person:
				person.air = position.y > _drop_ground_y + 0.06
			if fall_on_drop and position.y > _drop_ground_y + 1e-4:
				velocity.y -= GRAVITY * h
				position.y = maxf(_drop_ground_y, position.y + velocity.y * h)
				if position.y <= _drop_ground_y + 1e-4:
					velocity.y = 0.0
			if _phase >= 1.0 and (not fall_on_drop or position.y <= _drop_ground_y + 0.01):
				position.y = _drop_ground_y if fall_on_drop else position.y
				velocity = Vector3.ZERO
				if is_instance_valid(person) and "air" in person:
					person.air = false
				_finish_drop()


func _finish(was_cancelled: bool) -> void:
	_release_claim()
	_release_rope_grip()
	_unbind_person()
	state = IDLE
	velocity = Vector3.ZERO
	_blend = 0.0
	if was_cancelled:
		cancelled.emit(position)
	else:
		finished.emit(position, ended_crouched)


## Immediately stops climbing and releases `person.seat` (for reset, scene handover or load).
func abort() -> void:
	if state == IDLE: return
	if is_instance_valid(person) and "air" in person:
		person.air = false
	var near := _near_blocks(position)
	var sp := _space()
	var safe := _safe_drop_pos(position, _hold_out, near, sp)
	var gy := _floor_below(safe, near, sp)
	if is_finite(gy): position = Vector3(safe.x, gy, safe.z)
	_finish(true)


func _finish_drop() -> void:
	_release_claim()
	_release_rope_grip()
	_unbind_person()
	state = IDLE
	velocity = Vector3.ZERO
	_blend = 0.0
	dropped.emit(position)


func _release_claim() -> void:
	var hid: String = str(hold.get("id", ""))
	if not hid.is_empty() and registry.has("claims") and str(registry["claims"].get(hid, "")) == climber_id:
		registry["claims"].erase(hid)


func _release_rope_grip() -> void:
	if hold.get("kind") == "rope" and hold.has("rope") and is_instance_valid(hold.rope):
		hold.rope.climber_grip = Vector3.INF


func _bind_person() -> void:
	if not is_instance_valid(person) or _bound: return
	_prev_seat = person.seat
	person.seat = pose
	person.tree_exiting.connect(_climber_left)
	_bound = true


func _climber_left() -> void:
	_finish(true)


func _unbind_person() -> void:
	if not is_instance_valid(person) or not _bound: return
	person.tree_exiting.disconnect(_climber_left)
	person.seat = _prev_seat
	_prev_seat = Callable()
	_bound = false


func _emit_step(kind: String) -> void:
	if on_step.is_valid(): on_step.call(kind, position)


func _status() -> Dictionary:
	return {
		"state": state,
		"active": state != IDLE,
		"position": position,
		"yaw": yaw,
		"velocity": velocity,
		"hold_kind": str(hold.get("kind", "")),
	}


# ----------------------------------------------------------- pose solver (`person.seat`)

## Bound to `person.seat`. Returns world-space contacts so hands and feet meet the hold.
func pose() -> Dictionary:
	if state == IDLE or _blend <= 0.001:
		return {}
	return {
		"hip": _pose_hip,
		"ahead": yaw,
		"slope": Basis.IDENTITY,
		"turn": _pose_turn,
		"lean": _pose_lean,
		"twist": 0.0,
		"nod": _pose_nod,
		"w": _blend,
		"L": _pose_lh,
		"R": _pose_rh,
		"grips": [_pose_lh, _pose_rh],
		"palms": [_pose_l_palm, _pose_r_palm],
		"lf": _pose_lf,
		"rf": _pose_rf,
		"le": _pose_le,
		"re": _pose_re,
		"lk": _pose_lk,
		"rk": _pose_rk,
		"fist": 0.88,
	}


func _compute_pose(_dt: float) -> void:
	if hold.is_empty(): return
	if state == DROP and not _drop_offsets.is_empty():
		_pose_hip = position + (_drop_offsets.hip as Vector3)
		_pose_lh = position + (_drop_offsets.lh as Vector3)
		_pose_rh = position + (_drop_offsets.rh as Vector3)
		_pose_lf = position + (_drop_offsets.lf as Vector3)
		_pose_rf = position + (_drop_offsets.rf as Vector3)
		return
	var out := _hold_out
	var right := (-out).cross(Vector3.UP).normalized()
	_pose_turn = 0.0
	_pose_nod = -0.15
	_pose_le = Vector3(0.55, -0.70, -0.65)
	_pose_re = Vector3(-0.55, -0.70, -0.65)
	_pose_lk = Vector3(0.75, 0.18, 0.65)
	_pose_rk = Vector3(-0.75, 0.18, 0.65)

	match hold.kind:
		"ledge":
			_pose_ledge(out, right)
		"ladder":
			_pose_ladder(out, right)
		"pipe":
			_pose_vertical_bar(out, right, float(hold.radius))
		"rope":
			_pose_rope(out, right)


func _pose_ledge(out: Vector3, right: Vector3) -> void:
	var edge_center: Vector3 = (hold.edge as Vector3) + right * along
	var hw := _hand_half_width()
	var l_off := 0.0
	var r_off := 0.0
	if state == HANG:
		var s := sin(_shimmy_phase)
		l_off = maxf(0.0, s) * 0.035
		r_off = maxf(0.0, -s) * 0.035
	var lh := edge_center - right * hw + Vector3(0, l_off, 0)
	var rh := edge_center + right * hw + Vector3(0, r_off, 0)
	var palm_dn := (-out * 0.45 - Vector3.UP * 0.89).normalized()
	var fingers_in := (-out).slide(palm_dn).normalized()
	_pose_l_palm = [palm_dn, fingers_in]
	_pose_r_palm = [palm_dn, fingers_in]

	if state == PULL_UP:
		var u := _phase
		# Keep hips crouched over the edge while hands press down on the top surface (u 0..0.65),
		# then stand upright onto the landing as knees/feet tuck up and clear the wall face.
		var press_u := smoothstep(0.0, 0.55, u)
		var stand_u := smoothstep(0.55, 1.0, u)
		var land_pt: Vector3 = hold.land
		var hang_hip_y := _hang_hip_y(edge_center.y)
		var crouch_hip_y := edge_center.y + _hip_h * 0.42
		var end_hip_y := land_pt.y + _hip_h
		var hip_y := lerpf(hang_hip_y, crouch_hip_y, smoothstep(0.0, 0.58, u))
		hip_y = lerpf(hip_y, end_hip_y, stand_u)
		_pose_hip = Vector3(position.x, hip_y, position.z)
		_pose_lh = lh - out * (0.09 * press_u) + Vector3(0, 0.02 + 0.35 * stand_u, 0)
		_pose_rh = rh - out * (0.09 * press_u) + Vector3(0, 0.02 + 0.35 * stand_u, 0)
		var foot_up := smoothstep(0.18, 0.85, u)
		var wall_face_xz := Vector3(edge_center.x, 0.0, edge_center.z) + out * 0.14
		var wall_lf := Vector3(wall_face_xz.x, hang_hip_y - _leg_reach * 0.78, wall_face_xz.z) - right * (hw * 0.65)
		var wall_rf := Vector3(wall_face_xz.x, hang_hip_y - _leg_reach * 0.72, wall_face_xz.z) + right * (hw * 0.65)
		var end_lf := land_pt - right * (hw * 0.55) + Vector3(0, _ankle_h, 0)
		var end_rf := land_pt + right * (hw * 0.55) + Vector3(0, _ankle_h, 0)
		# Tuck knees/feet outward and upward so shins clear the wall edge without penetrating it.
		var clear_arc := out * (0.20 * sin(PI * foot_up)) + Vector3(0, 0.24 * sin(PI * foot_up), 0)
		_pose_lf = _on_floor(wall_lf).lerp(end_lf, foot_up) + clear_arc
		_pose_rf = _on_floor(wall_rf).lerp(end_rf, foot_up) + clear_arc * 1.15
		_pose_lean = 0.10 + 0.45 * sin(PI * u)
		return

	# Hanging (or approaching/climbing down to hang): place hip strictly within comfortable arm reach of edge.
	_pose_lh = lh
	_pose_rh = rh
	var hip_y := _hang_hip_y(edge_center.y)
	_pose_hip = Vector3(position.x, hip_y, position.z)
	if state == APPROACH or state == CLIMB_DOWN or state == DROP:
		_pose_hip = position + Vector3(0, _hip_h, 0)
		if state == APPROACH:
			_pose_hip = _pose_hip.lerp(Vector3(position.x, hip_y, position.z), smoothstep(0.25, 1.0, _phase))
		elif state == CLIMB_DOWN:
			_pose_hip = _pose_hip.lerp(Vector3(position.x, hip_y, position.z), smoothstep(0.25, 1.0, _phase))
	# Feet braced on wall face below hips, inside leg reach.
	var foot_drop := minf(_leg_reach * 0.84, maxf(0.42, _hip_h * 0.86))
	var wall_face_xz := Vector3(edge_center.x, 0.0, edge_center.z) + out * 0.12
	_pose_lf = Vector3(wall_face_xz.x, _pose_hip.y - foot_drop, wall_face_xz.z) - right * (hw * 0.55)
	_pose_rf = Vector3(wall_face_xz.x, _pose_hip.y - foot_drop + 0.06, wall_face_xz.z) + right * (hw * 0.55)
	_pose_lf = _on_floor(_pose_lf)
	_pose_rf = _on_floor(_pose_rf)
	_pose_lean = 0.06
	# The lower the wall, the more they bend to it.
	if is_finite(_foot_y): _pose_lean = lerpf(0.06, 0.60, clampf(1.0 - (hip_y - _foot_y) / _hip_h, 0.0, 0.55) / 0.55)


func _pose_ladder(out: Vector3, right: Vector3) -> void:
	var bot: Vector3 = hold.at
	var spacing: float = float(hold.rung_spacing)
	var lean_m: float = float(hold.lean)
	var height_m: float = float(hold.height)
	var max_rung := maxi(1, int(floor(height_m / spacing)))
	var hw := minf(_hand_half_width(), float(hold.width) * 0.42)
	var fw := minf(_shoulder_half_w * 0.62, float(hold.width) * 0.34)
	var palm_dn := (-out * 0.48 - Vector3.UP * 0.88).normalized()
	var fingers_in := (-out).slide(palm_dn).normalized()
	_pose_l_palm = [palm_dn, fingers_in]
	_pose_r_palm = [palm_dn, fingers_in]

	if state == PULL_UP:
		var top_edge := _vertical_point(bot, out, lean_m, height_m)
		var u := _phase
		_pose_lh = top_edge - right * hw - out * (0.08 * smoothstep(0.0, 0.6, u))
		_pose_rh = top_edge + right * hw - out * (0.08 * smoothstep(0.0, 0.6, u))
		_pose_hip = position + Vector3(0, _hip_h * lerpf(0.86, 0.96, u), 0)
		var land_pt: Vector3 = hold.land
		var f_start_l := _rung_pt(bot, out, right, lean_m, spacing, maxi(0, max_rung - 2), -fw) + Vector3(0, _ankle_h, 0) + out * 0.04
		var f_start_r := _rung_pt(bot, out, right, lean_m, spacing, maxi(0, max_rung - 1), fw) + Vector3(0, _ankle_h, 0) + out * 0.04
		var foot_u := smoothstep(0.30, 0.92, u)
		_pose_lf = f_start_l.lerp(land_pt - right * fw + Vector3(0, _ankle_h, 0), foot_u) + Vector3(0, 0.14 * sin(PI * foot_u), 0)
		_pose_rf = f_start_r.lerp(land_pt + right * fw + Vector3(0, _ankle_h, 0), foot_u) + Vector3(0, 0.18 * sin(PI * foot_u), 0)
		_pose_lean = 0.14 + 0.38 * sin(PI * u)
		return

	# Choose integer rung offset between feet and hands that fits this body size and rung spacing.
	# Diagonal climbing spans (hand_rungs + 1) rungs between the lowest foot and the highest hand.
	var standoff := _standoff()
	var max_leg_dy := sqrt(maxf(0.04, (_leg_reach * 0.88) * (_leg_reach * 0.88) - standoff * standoff * 0.5))
	var max_arm_dy := sqrt(maxf(0.04, (_arm_reach * 0.86) * (_arm_reach * 0.86) - standoff * standoff))
	var max_total_span := max_leg_dy + _shoulder_above_hip + max_arm_dy - _ankle_h - 0.04
	var desired_span := _hip_h + _shoulder_above_hip + 0.04 * _body_scale
	var hand_rungs := maxi(2, roundi(desired_span / spacing))
	while hand_rungs > 1 and float(hand_rungs + 1) * spacing > max_total_span:
		hand_rungs -= 1

	var u := high / spacing
	var cycle := int(floor(u * 0.5))
	var frac := fposmod(u, 2.0)

	var lf_pos: Vector3
	var rf_pos: Vector3
	var lh_pos: Vector3
	var rh_pos: Vector3
	var out_lift_f := out * 0.08
	var out_lift_h := out * 0.07

	if frac < 1.0:
		# Right foot & left hand PLANTED solidly on rungs; left foot & right hand stepping up 2 rungs.
		var t := smoothstep(0.12, 0.88, frac)
		var rf_k := clampi(2 * cycle, 0, max_rung)
		var lf_a := clampi(2 * cycle - 1, 0, max_rung)
		var lf_b := clampi(2 * cycle + 1, 0, max_rung)
		var lh_k := clampi(2 * cycle + hand_rungs, 0, max_rung)
		var rh_a := clampi(2 * cycle - 1 + hand_rungs, 0, max_rung)
		var rh_b := clampi(2 * cycle + 1 + hand_rungs, 0, max_rung)
		rf_pos = _rung_pt(bot, out, right, lean_m, spacing, rf_k, fw)
		lf_pos = _rung_pt(bot, out, right, lean_m, spacing, lf_a, -fw).lerp(
			_rung_pt(bot, out, right, lean_m, spacing, lf_b, -fw), t) + out_lift_f * sin(PI * t)
		lh_pos = _rung_pt(bot, out, right, lean_m, spacing, lh_k, -hw)
		rh_pos = _rung_pt(bot, out, right, lean_m, spacing, rh_a, hw).lerp(
			_rung_pt(bot, out, right, lean_m, spacing, rh_b, hw), t) + out_lift_h * sin(PI * t)
	else:
		# Left foot & right hand PLANTED solidly on rungs; right foot & left hand stepping up 2 rungs.
		var t := smoothstep(0.12, 0.88, frac - 1.0)
		var lf_k := clampi(2 * cycle + 1, 0, max_rung)
		var rf_a := clampi(2 * cycle, 0, max_rung)
		var rf_b := clampi(2 * cycle + 2, 0, max_rung)
		var rh_k := clampi(2 * cycle + 1 + hand_rungs, 0, max_rung)
		var lh_a := clampi(2 * cycle + hand_rungs, 0, max_rung)
		var lh_b := clampi(2 * cycle + 2 + hand_rungs, 0, max_rung)
		lf_pos = _rung_pt(bot, out, right, lean_m, spacing, lf_k, -fw)
		rf_pos = _rung_pt(bot, out, right, lean_m, spacing, rf_a, fw).lerp(
			_rung_pt(bot, out, right, lean_m, spacing, rf_b, fw), t) + out_lift_f * sin(PI * t)
		rh_pos = _rung_pt(bot, out, right, lean_m, spacing, rh_k, hw)
		lh_pos = _rung_pt(bot, out, right, lean_m, spacing, lh_a, -hw).lerp(
			_rung_pt(bot, out, right, lean_m, spacing, lh_b, -hw), t) + out_lift_h * sin(PI * t)

	# Ankle sits ankle_h above the rung top surface; palms grip the rung bar directly.
	_pose_lf = lf_pos + Vector3(0, _ankle_h, 0) + out * 0.03
	_pose_rf = rf_pos + Vector3(0, _ankle_h, 0) + out * 0.03
	_pose_lh = lh_pos
	_pose_rh = rh_pos

	# Place hips at the geometric sweet spot that keeps BOTH lowest foot inside leg reach
	# and highest hand inside arm reach for any rung spacing or body size.
	var low_foot_y := minf(_pose_lf.y, _pose_rf.y)
	var high_hand_y := maxf(_pose_lh.y, _pose_rh.y)
	var hip_lo := high_hand_y - _shoulder_above_hip - max_arm_dy
	var hip_hi := low_foot_y + max_leg_dy
	var mean_foot_y := 0.5 * (_pose_lf.y + _pose_rf.y)
	var desired_hip_y := mean_foot_y + _hip_h * 0.78
	var hip_y := clampf(desired_hip_y, minf(hip_lo, hip_hi), maxf(hip_lo, hip_hi))
	var ladder_at_hip := _vertical_point(bot, out, lean_m, clampf(hip_y - bot.y, 0.0, height_m))
	_pose_hip = Vector3(ladder_at_hip.x, hip_y, ladder_at_hip.z) + out * standoff
	_pose_lean = 0.08 + atan(lean_m) * 0.45


func _pose_vertical_bar(out: Vector3, right: Vector3, radius: float) -> void:
	var bot: Vector3 = hold.at
	var height_m: float = float(hold.height)
	var step_h := 0.36 * _body_scale
	var cycle := high / step_h
	var l_phase := sin(cycle * PI) * 0.14 * _body_scale
	var r_phase := -l_phase
	var grip_base_y := clampf(bot.y + high + _hip_h + _shoulder_above_hip + 0.12 * _body_scale, bot.y + 0.5, bot.y + height_m)
	var lh_y := clampf(grip_base_y + l_phase, bot.y + 0.4, bot.y + height_m)
	var rh_y := clampf(grip_base_y + r_phase, bot.y + 0.4, bot.y + height_m)
	var c_l := Vector3(bot.x, lh_y, bot.z)
	var c_r := Vector3(bot.x, rh_y, bot.z)
	_pose_lh = c_l - right * (radius + 0.005) + out * (radius * 0.35)
	_pose_rh = c_r + right * (radius + 0.005) + out * (radius * 0.35)
	# Thumbs up gripping a vertical pipe: left palm faces +right/-out, right palm faces -right/-out.
	var lp := (right * 0.90 - out * 0.44).normalized()
	var rp := (-right * 0.90 - out * 0.44).normalized()
	_pose_l_palm = [lp, Vector3.UP.cross(lp).normalized()]
	_pose_r_palm = [rp, rp.cross(Vector3.UP).normalized()]
	var standoff := _standoff() + radius
	var hip_y := 0.5 * (lh_y + rh_y) - _shoulder_above_hip - 0.14 * _body_scale
	_pose_hip = Vector3(bot.x, hip_y, bot.z) + out * standoff
	var foot_drop := minf(_leg_reach * 0.80, _hip_h * 0.84)
	_pose_lf = Vector3(bot.x, maxf(bot.y + _ankle_h, hip_y - foot_drop + r_phase * 0.7), bot.z) - right * (radius + 0.06) + out * (radius + 0.05)
	_pose_rf = Vector3(bot.x, maxf(bot.y + _ankle_h, hip_y - foot_drop + l_phase * 0.7), bot.z) + right * (radius + 0.06) + out * (radius + 0.05)
	_pose_lean = 0.06


func _pose_rope(out: Vector3, right: Vector3) -> void:
	var rope_node: Node3D = hold.get("rope")
	var bot: Vector3 = hold.at
	var top: Vector3 = hold.get("top", bot + Vector3(0, float(hold.height), 0))
	var step_h := 0.34 * _body_scale
	var osc := sin((high / step_h) * PI) * 0.12 * _body_scale
	var grip_base_y := clampf(bot.y + high + _hip_h + _shoulder_above_hip + 0.10 * _body_scale, bot.y + 0.5, top.y - 0.08)
	var lh_y := clampf(grip_base_y + osc, bot.y + 0.4, top.y - 0.06)
	var rh_y := clampf(grip_base_y - osc, bot.y + 0.4, top.y - 0.06)

	var p_mid: Vector3
	var p_l: Vector3
	var p_r: Vector3
	var tang := Vector3.UP
	if is_instance_valid(rope_node) and rope_node.has_method("point_at_height"):
		if rope_node.free_hang:
			var frac := clampf((top.y - grip_base_y) / maxf(rope_node.rope_length, 0.5), 0.08, 0.85)
			p_mid = rope_node.point_at(frac)
			p_l = rope_node.point_at(clampf(frac - 0.025, 0.04, 0.88))
			p_r = rope_node.point_at(clampf(frac + 0.025, 0.06, 0.90))
			tang = (p_l - p_r).normalized() if p_l.distance_to(p_r) > 1e-4 else Vector3.UP
		else:
			p_mid = rope_node.point_at_height(grip_base_y)
			# Deflect live rope smoothly to meet climber grip, then read exact points on the live curve.
			rope_node.climber_grip = p_mid
			rope_node._update_visual(0.0)
			p_l = rope_node.point_at_height(lh_y)
			p_r = rope_node.point_at_height(rh_y)
			tang = rope_node.tangent_at_height(grip_base_y)
	else:
		var span := maxf(0.1, top.y - bot.y)
		p_mid = bot.lerp(top, clampf((grip_base_y - bot.y) / span, 0.0, 1.0))
		p_l = bot.lerp(top, clampf((lh_y - bot.y) / span, 0.0, 1.0))
		p_r = bot.lerp(top, clampf((rh_y - bot.y) / span, 0.0, 1.0))

	if state == PULL_UP:
		var land_pt: Vector3 = hold.land
		var u := _phase
		_pose_lh = top - right * (_hand_half_width() * 0.7)
		_pose_rh = top + right * (_hand_half_width() * 0.7)
		_pose_hip = position + Vector3(0, _hip_h * lerpf(0.86, 0.96, u), 0)
		var foot_u := smoothstep(0.3, 0.92, u)
		_pose_lf = (p_mid - Vector3(0, _hip_h + 0.3, 0)).lerp(land_pt - right * 0.14 + Vector3(0, _ankle_h, 0), foot_u)
		_pose_rf = (p_mid - Vector3(0, _hip_h + 0.25, 0)).lerp(land_pt + right * 0.14 + Vector3(0, _ankle_h, 0), foot_u)
		var palm_dn := (-out * 0.45 - Vector3.UP * 0.89).normalized()
		_pose_l_palm = [palm_dn, (-out).slide(palm_dn).normalized()]
		_pose_r_palm = [palm_dn, (-out).slide(palm_dn).normalized()]
		_pose_lean = 0.14 + 0.38 * sin(PI * u)
		return

	# Palms sit directly ON the rope curve; leaving finger direction zero lets Wrists.place()
	# align the hand neutrally along the forearm so Wrists.limit() keeps < 2 mm contact.
	_pose_lh = p_l
	_pose_rh = p_r
	var lp := (right * 0.70 - out * 0.71).normalized()
	var rp := (-right * 0.70 - out * 0.71).normalized()
	_pose_l_palm = [lp, Vector3.ZERO]
	_pose_r_palm = [rp, Vector3.ZERO]
	var standoff := _standoff() * 0.85
	_pose_hip = p_mid + out * standoff - tang * (_shoulder_above_hip + 0.10 * _body_scale)
	var foot_drop := minf(_leg_reach * 0.78, _hip_h * 0.82)
	var foot_center := p_mid - tang * (_shoulder_above_hip + 0.12 * _body_scale + foot_drop)
	_pose_lf = foot_center - right * 0.05 + out * 0.06
	_pose_rf = foot_center + right * 0.05 + out * 0.06
	_pose_lean = 0.08


# ----------------------------------------------------------- geometry helpers

## Exact world position of rung `rung_index` on a ladder, at lateral offset `lat` along its width.
static func rung_world(ladder_hold: Dictionary, rung_index: int, lat := 0.0) -> Vector3:
	var h := _normalize_hold(ladder_hold)
	var out: Vector3 = h.normal
	var right := (-out).cross(Vector3.UP).normalized()
	return _rung_pt(h.at, out, right, float(h.lean), float(h.rung_spacing), rung_index, lat)


static func _rung_pt(bot: Vector3, out: Vector3, right: Vector3, lean_m: float, spacing: float, idx: int, lat: float) -> Vector3:
	var y_off := float(idx) * spacing
	return _vertical_point(bot, out, lean_m, y_off) + right * lat


static func _vertical_point(bot: Vector3, out: Vector3, lean_m: float, y_off: float) -> Vector3:
	return bot + Vector3(-out.x * lean_m * y_off, y_off, -out.z * lean_m * y_off)


func _standoff() -> float:
	return clampf(0.32 * _body_scale, 0.24, 0.38)


func _hand_half_width() -> float:
	return clampf(_shoulder_half_w * 1.05, 0.16, 0.26)


func _shoulder_drop_for_reach(standoff: float) -> float:
	var r := _arm_reach * 0.82
	return sqrt(maxf(0.04, r * r - standoff * standoff))


func _hang_drop() -> float:
	return _shoulder_drop_for_reach(_standoff()) + _shoulder_above_hip + _hip_h


func _top_climb_margin() -> float:
	return clampf(0.35 * _body_scale, 0.25, 0.45)


func _ledge_body_pos(lat: float) -> Vector3:
	var out := _hold_out
	var right := (-out).cross(Vector3.UP).normalized()
	var edge_pt: Vector3 = (hold.edge as Vector3) + right * lat
	var at := Vector3(edge_pt.x, edge_pt.y - _hang_drop(), edge_pt.z) + out * _standoff()
	if is_finite(_foot_y): at.y = maxf(at.y, _foot_y)
	return at


# Somebody short hangs closer to the wall, and is slighter.
func _hang_radius() -> float: return minf(BODY_RADIUS * 0.85, _standoff() * 0.9)


# The floor below where they hang, if they would reach it.
func _foot_of(near: Dictionary) -> float:
	var at: Vector3 = (hold.edge as Vector3) + _hold_out * _standoff()
	var y := _floor_below(at - Vector3(0, MIN_RISE, 0), near, _space())
	return y if is_finite(y) and y > at.y - _hang_drop() - 0.02 else NAN


# The hips of somebody who hangs, or who stands before a lower wall: upright as far as the hands still reach the edge, and then bent.
func _hang_hip_y(edge_y: float) -> float:
	var hangs := edge_y - _shoulder_drop_for_reach(_standoff()) - _shoulder_above_hip
	if not is_finite(_foot_y): return hangs
	var reaches := edge_y + _shoulder_drop_for_reach(_standoff()) - _shoulder_above_hip
	return maxf(hangs, maxf(_foot_y + _hip_h * 0.42, minf(_foot_y + _hip_h * 0.97, reaches)))


# No foot goes through the floor that they stand on.
func _on_floor(foot: Vector3) -> Vector3:
	return foot if not is_finite(_foot_y) else Vector3(foot.x, maxf(foot.y, _foot_y + _ankle_h), foot.z)


func _vertical_body_pos(h_val: float) -> Vector3:
	if hold.kind == "rope" and hold.has("rope") and is_instance_valid(hold.rope) and hold.rope.free_hang:
		var rope_node: Node3D = hold.rope
		var top: Vector3 = rope_node.anchor.top
		var frac := clampf((float(hold.height) - h_val) / maxf(rope_node.rope_length, 0.5), 0.1, 0.9)
		var p: Vector3 = rope_node.point_at(frac)
		return p + _hold_out * _standoff() - Vector3(0, _hip_h + _shoulder_above_hip, 0)
	var bot: Vector3 = hold.at
	var lean_m: float = float(hold.get("lean", 0.0))
	var pt := _vertical_point(bot, _hold_out, lean_m, h_val)
	return pt + _hold_out * _standoff()


func _resolve_landing() -> Vector3:
	if hold.kind == "ledge":
		var out := _hold_out
		var right := (-out).cross(Vector3.UP).normalized()
		var edge_pt: Vector3 = (hold.edge as Vector3) + right * along
		return edge_pt - out * 0.62 + Vector3(0, 0.03, 0)
	if hold.has("land"):
		return hold.land
	var top_pt := _vertical_point(hold.at, _hold_out, float(hold.get("lean", 0.0)), float(hold.height))
	return top_pt - _hold_out * 0.95 + Vector3(0, 0.03, 0)


func _hang_spot_clear(cand: Vector3, from: Vector3, near: Dictionary, sp: PhysicsDirectSpaceState3D) -> bool:
	# Check horizontal travel between current hang torso and candidate hang torso so arms/body
	# never clip through a perpendicular side wall while shimmying.
	var chest_y := _hip_h + _shoulder_above_hip * 0.5
	if not Rope._segment_clear(from + Vector3(0, chest_y, 0), cand + Vector3(0, chest_y, 0), near, sp, wall_mask, exclude):
		return false
	if not Rope._segment_clear(from + Vector3(0, _hip_h, 0), cand + Vector3(0, _hip_h, 0), near, sp, wall_mask, exclude):
		return false
	return Rope._room_clear(cand, 1.35 * _body_scale, near, sp, wall_mask, exclude, _hang_radius())


func _safe_drop_pos(at: Vector3, out: Vector3, near: Dictionary, sp: PhysicsDirectSpaceState3D) -> Vector3:
	for push: float in [0.22, 0.38, 0.08, 0.0]:
		var cand := at + out * push
		if (Rope._segment_clear(at + Vector3(0, 0.9, 0), cand + Vector3(0, 0.9, 0), near, sp, wall_mask, exclude)
				and Rope._room_clear(cand, STAND_HEIGHT * 0.85, near, sp, wall_mask, exclude)):
			return cand
	return at


func _floor_below(at: Vector3, near: Dictionary, sp: PhysicsDirectSpaceState3D) -> float:
	var best_y := -INF
	if floor_at.is_valid():
		var fy: float = float(floor_at.call(at))
		if is_finite(fy) and fy <= at.y + 0.35:
			best_y = maxf(best_y, fy)
	# Probe downward against blocks, ground floors/meshes, and 3D physics (no absolute floor limit!).
	var hit := Rope._ray_world(at + Vector3(0, 0.35, 0), at - Vector3(0, 60.0, 0), near, sp, wall_mask, exclude, ground)
	if not hit.is_empty():
		var hy: float = (hit.position as Vector3).y
		if hy <= at.y + 0.35:
			best_y = maxf(best_y, hy)
	return best_y if best_y > -INF else NAN

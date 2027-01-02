extends RefCounted
## Sustained grappling (front/rear grab, optional human shield, bounded break-free,
## throw, release, non-lethal subdue) and weapon disarm + mid-air weapon catch.
## Non-lethal by default; every capability can be switched off independently.

const Wrists := preload("../people/wrists.gd")
const FLAT := Vector3(1, 0, 1)

## Stand-in gameplay tuning (seconds, metres, m/s).
const REAR_HOLD_S := 10.0
const FRONT_HOLD_S := 6.0
const PLAYER_HELD_MAX_S := 2.4
const HOLD_GAP := 0.46
const MIN_WALL_GAP := 0.30
const GRAB_REACH := 1.75
const DISARM_REACH := 1.85
const CATCH_REACH := 1.95
const CATCH_WINDOW_S := 0.55
const CATCH_GRACE_S := 0.32
const THROW_SPEED := 6.8

signal grabbed(holder: Node3D, target: Node3D, from_behind: bool, shield: bool)
signal resisted(holder: Node3D, target: Node3D)
signal released(holder: Node3D, target: Node3D, reason: String)
signal thrown(holder: Node3D, target: Node3D, way: Vector3)
signal subdued(holder: Node3D, target: Node3D, lethal: bool)
signal disarmed(by: Node3D, target: Node3D, prop_kind: String, loose_body: RigidBody3D)
signal caught(by: Node3D, from: Node3D, prop_kind: String)

## Per-game feature switches.
var allow_grab := true
var allow_shield := true
var allow_throw := true
var allow_disarm := true
var allow_catch := true
var allow_lethal := false

var rear_hold_s := REAR_HOLD_S
var front_hold_s := FRONT_HOLD_S
var player_held_max_s := PLAYER_HELD_MAX_S
var hold_gap := HOLD_GAP
var min_wall_gap := MIN_WALL_GAP
var catch_window_s := CATCH_WINDOW_S
var catch_grace_s := CATCH_GRACE_S
var throw_speed := THROW_SPEED

## Active sustained hold state.
var holder: Node3D
var held: Node3D
var shield_active := false
var from_behind := false
var time_left := 0.0
var max_time := 0.0

## Active mid-air disarmed weapon catch offer.
var offer_kind := ""
var offer_source: Node3D
var offer_body: RigidBody3D
var offer_left := 0.0
var offer_from_hold := false
var catch_grace := 0.0

var _rng := RandomNumberGenerator.new()


func _init(seed_value := 17) -> void:
	_rng.seed = seed_value


func active() -> bool:
	return is_instance_valid(holder) and is_instance_valid(held)


func holding(who: Node3D) -> bool:
	return active() and holder == who


func is_held(who: Node3D) -> bool:
	return active() and held == who


func shielding(who: Node3D) -> bool:
	return holding(who) and shield_active and allow_shield


func in_grace() -> bool:
	return catch_grace > 0.0


func catch_ready(actor: Node3D, host) -> bool:
	if not allow_catch or offer_left <= 0.0: return false
	if not is_instance_valid(actor) or not is_instance_valid(offer_source) or not is_instance_valid(offer_body): return false
	if offer_body.is_queued_for_deletion() or offer_source.is_queued_for_deletion(): return false
	if host.fighter_prop(actor) != null: return false
	if not host.fighter_can_act(actor): return false
	return host.hand_world(actor, "right").distance_to(offer_body.global_position) <= CATCH_REACH


## Begins a sustained grab on `target`. Front grabs test resistance unless `target` is staggered.
## Pass `roll` in [0, 1] for deterministic testing, or < 0 to sample the internal RNG.
func begin_grab(host, who: Node3D, target: Node3D, behind := false, use_shield := true, roll := -1.0) -> Dictionary:
	if not allow_grab:
		return {"ok": false, "reason": "disabled"}
	if active():
		return {"ok": false, "reason": "busy"}
	if not is_instance_valid(who) or not is_instance_valid(target) or who == target:
		return {"ok": false, "reason": "invalid"}
	if not host.eligible(who) or not host.eligible(target):
		return {"ok": false, "reason": "ineligible"}
	if host.is_screen_open():
		return {"ok": false, "reason": "screen_open"}
	var delta := (target.global_position - who.global_position) * FLAT
	if delta.length() > GRAB_REACH:
		return {"ok": false, "reason": "too_far"}
	if host.ray(who.global_position + Vector3.UP, target.global_position + Vector3.UP):
		return {"ok": false, "reason": "blocked"}
	var target_staggered: bool = host.fighter_staggered(target) > 0.0
	var rear := behind
	if not rear:
		var t_fwd: Vector3 = host.facing(target)
		var to_holder := (who.global_position - target.global_position) * FLAT
		if to_holder.length_squared() > 1e-4 and t_fwd.dot(to_holder.normalized()) < -0.35:
			rear = true
	if not rear and not target_staggered:
		var wind_share: float = host.fighter_wind_share(target)
		var flow: float = float(host.fighter_flow(who))
		var odds := clampf(0.35 + 0.5 * (1.0 - wind_share) + 0.05 * flow, 0.15, 1.0)
		odds *= float(host.fighter_grab_factor(target))
		var sample := roll if roll >= 0.0 else _rng.randf()
		if sample >= odds:
			var push_dir: Vector3 = -delta.normalized() if delta.length_squared() > 1e-4 else -host.facing(who)
			host.on_grab_resisted(who, target, push_dir)
			resisted.emit(who, target)
			return {"ok": false, "reason": "resisted", "resisted": true}
	var did_disarm := false
	if not rear and allow_disarm and host.fighter_prop(target) != null:
		var d_res := disarm(host, who, target, false, true)
		did_disarm = bool(d_res.get("ok", false))
	holder = who
	held = target
	from_behind = rear
	shield_active = use_shield and allow_shield
	var base_time := rear_hold_s if rear else front_hold_s
	base_time *= float(host.fighter_hold_factor(target))
	if host.is_player(target):
		base_time = minf(base_time, player_held_max_s)
	max_time = maxf(base_time, 0.5)
	time_left = max_time
	if delta.length_squared() > 1e-4:
		host.face_towards(who, target.global_position)
	host.on_grab_started(who, target, rear, shield_active)
	_place_held(host)
	grabbed.emit(who, target, rear, shield_active)
	return {"ok": true, "from_behind": rear, "shield": shield_active, "disarmed": did_disarm}


func set_shield(on: bool) -> bool:
	if not active(): return false
	if on and not allow_shield: return false
	shield_active = on
	return true


## Returns the held fighter if `holder_node` is shielding against an attack coming from `from_world`.
func intercepts(holder_node: Node3D, from_world: Vector3, host) -> Node3D:
	if not shielding(holder_node): return null
	var to_attacker := (from_world - holder_node.global_position) * FLAT
	if to_attacker.length_squared() < 1e-4: return null
	var fwd: Vector3 = host.facing(holder_node)
	return held if fwd.dot(to_attacker.normalized()) >= 0.15 else null


func step(host, dt: float) -> void:
	if dt <= 0.0: return
	catch_grace = maxf(0.0, catch_grace - dt)
	if offer_left > 0.0:
		offer_left = maxf(0.0, offer_left - dt)
		if offer_left <= 0.0 or not is_instance_valid(offer_body) or not is_instance_valid(offer_source):
			clear_offer()
	if not active(): return
	if not is_instance_valid(holder) or not is_instance_valid(held) or not host.fighter_can_hold(holder) or not host.fighter_can_be_held(held):
		release(host, "interrupted")
		return
	_place_held(host)
	if not host.is_screen_open():
		time_left -= dt
	if time_left <= 0.0:
		release(host, "broke_free")


func _place_held(host) -> void:
	if not active(): return
	var fwd: Vector3 = host.facing(holder)
	var gap := hold_gap
	var chest := holder.global_position + Vector3.UP * 1.15
	var hit: Dictionary = host.ray(chest, chest + fwd * (hold_gap + 0.35))
	if not hit.is_empty():
		var room := chest.distance_to(hit.position) - 0.24
		gap = clampf(room, min_wall_gap, hold_gap)
	var at := holder.global_position + fwd * gap
	var ground_y: float = host.floor_height(at)
	if is_finite(ground_y):
		at.y = ground_y
	var yaw := atan2(-fwd.x, -fwd.z) if (from_behind or shield_active) else atan2(fwd.x, fwd.z)
	host.position_held_fighter(held, at, yaw)


## Live hand-to-body contact IK so the holder's hands physically grip the held person's
## shoulders/collar and the held person's hands reactively grip the holder's forearms.
## Call after Footwork.apply() and before Footwork.finish_wrists().
func apply_contacts(holder_rig: Skeleton3D, holder_wrists: Wrists, held_rig: Skeleton3D, held_wrists: Wrists) -> void:
	if not active(): return
	if not is_instance_valid(holder_rig) or holder_wrists == null or not is_instance_valid(held_rig): return
	var h_into := holder_rig.global_transform.affine_inverse()
	var h_rot := h_into.basis.orthonormalized()
	var held_xform := held_rig.global_transform
	var l_sh_i := held_rig.find_bone("LeftUpperArm")
	var r_sh_i := held_rig.find_bone("RightUpperArm")
	var chest_i := held_rig.find_bone("UpperChest")
	if l_sh_i < 0 or r_sh_i < 0 or chest_i < 0: return
	var held_l_sh := held_xform * held_rig.get_bone_global_pose(l_sh_i).origin
	var held_r_sh := held_xform * held_rig.get_bone_global_pose(r_sh_i).origin
	var held_chest := held_xform * held_rig.get_bone_global_pose(chest_i).origin
	var held_fwd := (held_xform.basis * Vector3.BACK).normalized() # +Z model forward
	var held_up := (held_xform.basis * Vector3.UP).normalized()
	var target_l: Vector3
	var target_r: Vector3
	var palm_l: Vector3
	var palm_r: Vector3
	if from_behind or shield_active:
		# Left arm around left collar/shoulder, right arm gripping upper chest / right shoulder.
		target_l = held_l_sh.lerp(held_chest, 0.28) + held_fwd * 0.04 + held_up * 0.03
		target_r = held_r_sh.lerp(held_chest, 0.28) + held_fwd * 0.05 - held_up * 0.01
		palm_l = -held_fwd
		palm_r = -held_fwd
	else:
		# Facing each other: holder's left hand on target's right shoulder, right hand on target's left shoulder.
		target_l = held_r_sh.lerp(held_chest, 0.22) + held_fwd * 0.06 + held_up * 0.02
		target_r = held_l_sh.lerp(held_chest, 0.22) + held_fwd * 0.06 + held_up * 0.02
		palm_l = -held_fwd
		palm_r = -held_fwd
	holder_wrists.place("left", h_into * target_l, Vector3(0.65, -0.75, -0.2), h_rot * palm_l, Vector3.ZERO, 0.0, 1.0)
	holder_wrists.place("right", h_into * target_r, Vector3(-0.65, -0.75, -0.2), h_rot * palm_r, Vector3.ZERO, 0.0, 1.0)
	holder_wrists.shape("left", Wrists.SHAPES.grip, 1.0)
	holder_wrists.shape("right", Wrists.SHAPES.grip, 1.0)
	if held_wrists == null: return
	# Held fighter's hands reach to the holder's forearms (resisting grip).
	var hl_fore_i := holder_rig.find_bone("LeftLowerArm")
	var hr_fore_i := holder_rig.find_bone("RightLowerArm")
	var hl_hand_i := holder_rig.find_bone("LeftHand")
	var hr_hand_i := holder_rig.find_bone("RightHand")
	if hl_fore_i < 0 or hr_fore_i < 0 or hl_hand_i < 0 or hr_hand_i < 0: return
	var h_xform := holder_rig.global_transform
	var h_l_mid := (h_xform * holder_rig.get_bone_global_pose(hl_fore_i).origin).lerp(h_xform * holder_rig.get_bone_global_pose(hl_hand_i).origin, 0.65)
	var h_r_mid := (h_xform * holder_rig.get_bone_global_pose(hr_fore_i).origin).lerp(h_xform * holder_rig.get_bone_global_pose(hr_hand_i).origin, 0.65)
	var t_into := held_xform.affine_inverse()
	var t_rot := t_into.basis.orthonormalized()
	var goal_l := h_l_mid if (from_behind or shield_active) else h_r_mid
	var goal_r := h_r_mid if (from_behind or shield_active) else h_l_mid
	held_wrists.place("left", t_into * goal_l, Vector3(0.6, -0.8, 0.1), t_rot * (-held_fwd if (from_behind or shield_active) else held_fwd), Vector3.ZERO, 0.0, 0.85)
	held_wrists.place("right", t_into * goal_r, Vector3(-0.6, -0.8, 0.1), t_rot * (-held_fwd if (from_behind or shield_active) else held_fwd), Vector3.ZERO, 0.0, 0.85)
	held_wrists.shape("left", Wrists.SHAPES.grip, 0.85)
	held_wrists.shape("right", Wrists.SHAPES.grip, 0.85)


func release(host, reason := "released") -> bool:
	if not active(): return false
	var h := holder
	var t := held
	holder = null
	held = null
	shield_active = false
	from_behind = false
	time_left = 0.0
	max_time = 0.0
	host.on_grab_released(h, t, reason)
	released.emit(h, t, reason)
	return true


func throw_held(host, aim_dir := Vector3.ZERO, speed := -1.0) -> Dictionary:
	if not allow_throw:
		return {"ok": false, "reason": "disabled"}
	if not active():
		return {"ok": false, "reason": "no_hold"}
	var h := holder
	var t := held
	var way := (aim_dir * FLAT).normalized()
	if way.is_zero_approx():
		way = host.facing(h)
	release(host, "thrown")
	var spd := speed if speed > 0.0 else throw_speed
	host.on_grab_thrown(h, t, way, spd)
	thrown.emit(h, t, way)
	return {"ok": true, "way": way, "speed": spd}


func subdue(host, lethal := false) -> Dictionary:
	if lethal and not allow_lethal:
		return {"ok": false, "reason": "lethal_disabled"}
	if not active():
		return {"ok": false, "reason": "no_hold"}
	var h := holder
	var t := held
	release(host, "subdued")
	host.on_grab_subdued(h, t, lethal)
	subdued.emit(h, t, lethal)
	return {"ok": true, "lethal": lethal}


## Takes a held prop out of `target`'s hand. When `direct_take` is true, places it straight
## into `actor`'s hand; otherwise tosses it up between both fighters and opens a catch window.
func disarm(host, actor: Node3D, target: Node3D, direct_take := false, from_hold := false) -> Dictionary:
	if not allow_disarm:
		return {"ok": false, "reason": "disabled"}
	if not is_instance_valid(actor) or not is_instance_valid(target) or actor == target:
		return {"ok": false, "reason": "invalid"}
	if host.is_screen_open():
		return {"ok": false, "reason": "screen_open"}
	var prop: Node3D = host.fighter_prop(target)
	if prop == null:
		return {"ok": false, "reason": "unarmed"}
	var delta := (target.global_position - actor.global_position) * FLAT
	if delta.length() > DISARM_REACH:
		return {"ok": false, "reason": "too_far"}
	if host.ray(actor.global_position + Vector3.UP, target.global_position + Vector3.UP):
		return {"ok": false, "reason": "blocked"}
	var kind: String = prop.kind if "kind" in prop else str(prop.get_meta("prop", ""))
	if kind == "":
		return {"ok": false, "reason": "unknown_prop"}
	clear_offer()
	host.face_towards(actor, target.global_position)
	if direct_take and host.fighter_prop(actor) == null:
		host.transfer_prop(target, actor)
		catch_grace = catch_grace_s
		host.on_disarmed(actor, target, kind, null, true)
		disarmed.emit(actor, target, kind, null)
		caught.emit(actor, target, kind)
		return {"ok": true, "kind": kind, "caught": true, "body": null}
	var hand_pos: Vector3 = host.hand_world(actor, "right")
	var prop_pos := prop.global_position
	var across := (hand_pos - prop_pos) * FLAT
	var toss_vel := across.limit_length(0.39) * 2.05 + Vector3.UP * 1.59
	var body: RigidBody3D = host.drop_prop(target, toss_vel)
	if body != null:
		body.angular_velocity *= 0.35
	if allow_catch and body != null and host.fighter_prop(actor) == null:
		offer_kind = kind
		offer_source = target
		offer_body = body
		offer_left = catch_window_s
		offer_from_hold = from_hold
	host.on_disarmed(actor, target, kind, body, false)
	disarmed.emit(actor, target, kind, body)
	return {"ok": true, "kind": kind, "caught": false, "body": body}


## Snatches the offered mid-air disarmed prop into `actor`'s hand atomically.
func catch_disarmed(host, actor: Node3D) -> bool:
	if not catch_ready(actor, host): return false
	var kind := offer_kind
	var src := offer_source
	var body := offer_body
	var was_hold := offer_from_hold
	# Clear before mutating state so a second press can never duplicate the prop.
	clear_offer()
	catch_grace = catch_grace_s
	if was_hold and holding(actor) and held == src:
		release(host, "caught_weapon")
	host.consume_loose_prop(body, actor, kind)
	caught.emit(actor, src, kind)
	return true


func clear_offer() -> void:
	offer_kind = ""
	offer_source = null
	offer_body = null
	offer_left = 0.0
	offer_from_hold = false


func clear_all(host) -> void:
	clear_offer()
	catch_grace = 0.0
	if active():
		release(host, "ended")

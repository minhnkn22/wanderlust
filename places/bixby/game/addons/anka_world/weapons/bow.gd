extends Node3D
## Bow and crossbow draw mechanics, aiming sway & tiring, 3D flexed bow/string/arrow rig,
## archer stance contacts for people/controller.gd (`person.seat`), and sticky retrievable
## arrows/bolts running directly on weapons/flight.gd (never a second projectile integrator).
##
## Plain numeric inputs only (no key names, no game/place names):
##   var bow := Bow.new()
##   add_child(bow)
##   bow.setup(sheet, flight)   # recurve_bow.json or crossbow.json
##   bow.step(dt, draw_input, aim_dir, space, mask, exclude)
##
## Metres, seconds, kilograms, radians, +Y up, forward -Z.

const Flight := preload("flight.gd")

enum { IDLE, NOCKING, NOCKED, DRAWING, HOLDING, LOOSING, LETTING_DOWN, WINDING, WOUND }

const MAX_SUBSTEP := 1.0 / 60.0
const Near := preload("../walking/near.gd")

signal nocked
signal wound_ready
signal loosed(shot: Dictionary, draw_fraction: float)
signal let_down_finished
signal struck(arrow: Dictionary, hit: Dictionary)
signal stuck(arrow: Dictionary, hit: Dictionary)
signal picked_up(arrow: Dictionary)
signal refused(reason: String)

var sheet: Dictionary = {}
## Shared weapons/flight.gd projectile system (created automatically if not supplied).
var flight: Flight = null
## Optional walking/ground.gd for non-physics walls (uses spatial near-cache).
var ground: Object = null
## Optional func() -> String returning "" if archer can draw/loose, else refusal reason.
var can_shoot := Callable()
## Optional func(kind: String, at: Vector3) for sound hooks ("nock", "draw", "loose", "wind", "click", "hit", "pick").
var on_sound := Callable()

## Ammo in quiver (-1 means unlimited).
var ammo := -1
var auto_nock := true
## What happens when full-draw hold stamina reaches 0: "let_down" (default) or "loose".
var on_exhaust := "let_down"
## Crossbow: require weapon raised before loosing while aiming (matches Veil bow.gd).
var require_raised := true
## Maximum number of stuck arrows kept in the world before oldest is freed.
var max_stuck := 48
## Optional arrow lifetime in seconds once stuck (<= 0 keeps until max_stuck).
var stuck_lifetime := 240.0
## Set true for a crossbow sheet (`feed` without `bow`), false for a hand bow.
var is_crossbow := false

var state := IDLE
## Current string draw fraction [0, 1].
var draw := 0.0
## Remaining arm hold stamina [0, 1] (hand bow).
var hold_stamina := 1.0
## Crossbow shoulder-raise fraction [0, 1].
var raised := 0.0
var aiming := false
var wound := false
var last_refusal := ""
## Current aiming sway offset (yaw right, pitch up) in radians.
var sway := Vector2.ZERO
## Flying arrows/bolts tracked by this Bow (backed by `flight.shots`).
var flying_arrows: Array[Dictionary] = []
## Arrows/bolts currently stuck in geometry or moving bodies, eligible for pickup.
var stuck_arrows: Array[Dictionary] = []

var _bow_cfg: Dictionary = {}
var _clock := 0.0
var _phase := 0.0
var _owns_flight := false
var _connected_flight: Flight = null
var _next_arrow_id := 1
var _last_aim_dir := Vector3.FORWARD
var _last_space: PhysicsDirectSpaceState3D = null
var _last_mask := 0xFFFFFFFF
var _last_exclude: Array[RID] = []
var _last_safe := Vector3.INF
var _last_carried := Vector3.ZERO
var _draw_held := false

# Live bow rig geometry (local & world).
var _bow_root := Node3D.new()
var _limb_mesh := ImmediateMesh.new()
var _limb_view := MeshInstance3D.new()
var _string_mesh := ImmediateMesh.new()
var _string_view := MeshInstance3D.new()
var _nocked_arrow := Node3D.new()
var _wood_mat := StandardMaterial3D.new()
var _string_mat := StandardMaterial3D.new()
var _shaft_mat := StandardMaterial3D.new()
var _fletch_mat := StandardMaterial3D.new()
var _tip_mat := StandardMaterial3D.new()

var _tip_top_local := Vector3.ZERO
var _tip_bot_local := Vector3.ZERO
var _nock_local := Vector3.ZERO
var _rest_local := Vector3(0.012, 0.025, 0.0)
var _arrow_tip_local := Vector3.ZERO
var _effective_draw_len := 0.711
var _string_points := PackedVector3Array()

# Measured archer skeleton cache.
var _measured_rig: Skeleton3D = null
var _body_scale := 1.0
var _hip_h := 0.87
var _shoulder_above_hip := 0.48
var _arm_reach := 0.62
var _shoulder_half_w := 0.20
var _ankle_h := 0.07

# The walls round the bow. Each arrow has its own, since it is soon elsewhere.
var _near := Near.new(8.0, 3.0)


func _init() -> void:
	top_level = true
	_wood_mat.albedo_color = Color(0.36, 0.22, 0.11)
	_wood_mat.roughness = 0.68
	_wood_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_string_mat.albedo_color = Color(0.84, 0.80, 0.70)
	_string_mat.roughness = 0.9
	_string_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shaft_mat.albedo_color = Color(0.48, 0.34, 0.19)
	_shaft_mat.roughness = 0.72
	_fletch_mat.albedo_color = Color(0.76, 0.18, 0.14)
	_fletch_mat.roughness = 0.85
	_tip_mat.albedo_color = Color(0.24, 0.25, 0.28)
	_tip_mat.metallic = 0.85
	_tip_mat.roughness = 0.38

	_limb_view.mesh = _limb_mesh
	_limb_view.material_override = _wood_mat
	_string_view.mesh = _string_mesh
	_string_view.material_override = _string_mat
	_string_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bow_root.add_child(_limb_view)
	_bow_root.add_child(_string_view)
	_bow_root.add_child(_nocked_arrow)
	add_child(_bow_root)
	_build_arrow_visual(_nocked_arrow, 0.762)
	_nocked_arrow.visible = false


# Putting a bow away can take it out of the tree while arrows still fly.
# Disconnect only when changing flight systems. Godot disconnects a freed bow.
func _disconnect_flight() -> void:
	if _connected_flight != null:
		if _connected_flight.struck.is_connected(_on_flight_struck):
			_connected_flight.struck.disconnect(_on_flight_struck)
		if _connected_flight.spent.is_connected(_on_flight_spent):
			_connected_flight.spent.disconnect(_on_flight_spent)
		_connected_flight = null


## Configures the bow or crossbow from a `weapons/sheets/*.json` dictionary and an optional
## shared `weapons/flight.gd` instance.
func setup(data: Dictionary, shared_flight: Flight = null, of_ground: Object = null) -> void:
	sheet = data
	ground = of_ground
	_disconnect_flight()
	if shared_flight != null:
		flight = shared_flight
		_owns_flight = false
	else:
		flight = Flight.new()
		_owns_flight = true
	flight.struck.connect(_on_flight_struck)
	flight.spent.connect(_on_flight_spent)
	_connected_flight = flight

	is_crossbow = not sheet.has("bow") and sheet.has("feed")
	var raw_bow: Dictionary = sheet.get("bow", {})
	var length_m: float = float(sheet.get("body", {}).get("length", 0.86 if is_crossbow else 1.524))
	_bow_cfg = {
		"draw_weight": float(raw_bow.get("draw_weight", 400.0 if is_crossbow else 200.0)),
		"draw_length": float(raw_bow.get("draw_length", 0.32 if is_crossbow else 0.711)),
		"brace_height": float(raw_bow.get("brace_height", 0.14 if is_crossbow else 0.195)),
		"arrow_length": float(raw_bow.get("arrow_length", 0.42 if is_crossbow else 0.762)),
		"arrow_radius": float(raw_bow.get("arrow_radius", 0.005 if is_crossbow else 0.004)),
		"embed_depth": float(raw_bow.get("embed_depth", 0.14)),
		"nock_time": float(raw_bow.get("nock_time", 0.42)),
		"draw_time": float(raw_bow.get("draw_time", float(sheet.get("feed", {}).get("reload_time", 2.4)) if is_crossbow else 0.85)),
		"raise_time": float(raw_bow.get("raise_time", 0.28)),
		"min_draw": float(raw_bow.get("min_draw", 0.99 if is_crossbow else 0.25)),
		"hold_time": float(raw_bow.get("hold_time", INF if is_crossbow else 5.5)),
		"recover_time": float(raw_bow.get("recover_time", 4.0)),
		"loose_time": float(raw_bow.get("loose_time", 0.25)),
		"let_down_time": float(raw_bow.get("let_down_time", 0.40)),
		"sway_base_deg": float(raw_bow.get("sway_base_deg", 0.12 if is_crossbow else 0.28)),
		"sway_tired_deg": float(raw_bow.get("sway_tired_deg", 0.24 if is_crossbow else 1.65)),
		"limb_flex_z": float(raw_bow.get("limb_flex_z", 0.06 if is_crossbow else 0.12)),
		"limb_flex_y": float(raw_bow.get("limb_flex_y", 0.03 if is_crossbow else 0.055)),
		"bow_length": length_m,
	}
	_effective_draw_len = float(_bow_cfg.draw_length)
	state = IDLE
	draw = 0.0
	hold_stamina = 1.0
	raised = 0.0
	aiming = false
	wound = false
	sway = Vector2.ZERO
	_phase = 0.0
	for child in _nocked_arrow.get_children():
		child.free()
	_build_arrow_visual(_nocked_arrow, float(_bow_cfg.arrow_length))
	_update_bow_geometry()


func _refuse(reason: String) -> bool:
	last_refusal = reason
	refused.emit(reason)
	return false


func _sound(kind: String, at: Vector3) -> void:
	if on_sound.is_valid(): on_sound.call(kind, at)


func _check_able() -> String:
	if can_shoot.is_valid():
		return str(can_shoot.call())
	return ""


## True if an arrow/bolt is currently on the string (nocked, drawing, holding, letting down, or wound).
func has_arrow_nocked() -> bool:
	return state in [NOCKED, DRAWING, HOLDING, LETTING_DOWN, WOUND]


## Launch speed (m/s) at draw fraction `u` in [0, 1].
## Recurve force-draw energy curve: v(u) = v_full * sqrt(u * (1.25 - 0.25 * u)).
func launch_speed(u := -1.0) -> float:
	var full: float = float(sheet.get("load", {}).get("speed", 58.0))
	var d := clampf(draw if u < 0.0 else u, 0.0, 1.0)
	if is_crossbow:
		return full if wound else 0.0
	if d <= 0.0: return 0.0
	return full * sqrt(d * (1.25 - 0.25 * d))


## Nocks an arrow (hand bow) or begins winding/spanning (crossbow).
func nock() -> bool:
	if is_crossbow:
		return wind()
	last_refusal = ""
	var why := _check_able()
	if not why.is_empty(): return _refuse(why)
	if ammo == 0: return _refuse("no_ammo")
	if state == NOCKED or state == DRAWING or state == HOLDING: return true
	if state != IDLE: return _refuse("busy")
	state = NOCKING
	_phase = 0.0
	_sound("nock", _bow_root.global_position)
	return true


## Crossbow: winds the string back onto the nut.
func wind() -> bool:
	last_refusal = ""
	var why := _check_able()
	if not why.is_empty(): return _refuse(why)
	if wound or state == WOUND: return true
	if state == WINDING: return true
	if state != IDLE: return _refuse("busy")
	if ammo == 0: return _refuse("no_ammo")
	aiming = false
	state = WINDING
	_phase = 0.0
	_sound("wind", _bow_root.global_position)
	return true


## Crossbow: raises or lowers to the shoulder.
func raise(on: bool) -> bool:
	if on:
		var why := _check_able()
		if not why.is_empty(): return _refuse(why)
		if state == WINDING: return _refuse("winding")
	aiming = on
	return true


## Hand bow: starts pulling the string back. Auto-nocks if `auto_nock` is true.
func begin_draw() -> bool:
	if is_crossbow:
		return raise(true)
	last_refusal = ""
	var why := _check_able()
	if not why.is_empty(): return _refuse(why)
	if state == DRAWING or state == HOLDING: return true
	if state == IDLE:
		if not auto_nock: return _refuse("not_nocked")
		if not nock(): return false
		_draw_held = true
		return true
	if state == NOCKING:
		_draw_held = true
		return true
	if state == NOCKED or state == LETTING_DOWN:
		state = DRAWING
		_draw_held = true
		_sound("draw", _bow_root.global_position)
		return true
	return _refuse("busy")


## Hand bow: eases the string back to brace height without firing (keeps arrow nocked).
func let_down() -> bool:
	_draw_held = false
	if is_crossbow:
		aiming = false
		return true
	if state == DRAWING or state == HOLDING:
		state = LETTING_DOWN
		return true
	if state == NOCKING:
		state = IDLE
		_phase = 0.0
		return true
	return false


## Cancels any active draw, nock, or crossbow wind cleanly without firing or snapping.
func cancel() -> void:
	_draw_held = false
	aiming = false
	if is_crossbow:
		if state == WINDING:
			state = IDLE
			draw = 0.0
			_phase = 0.0
		return
	if state == DRAWING or state == HOLDING:
		state = LETTING_DOWN
	elif state == NOCKING:
		state = IDLE
		_phase = 0.0


## Looses the drawn arrow or wound bolt via `weapons/flight.gd`.
## Returns the fired `Flight` shot dictionary, or `{}` if refused.
func loose(aim_dir := Vector3.ZERO, space: PhysicsDirectSpaceState3D = null,
		mask := 0xFFFFFFFF, exclude: Array[RID] = [], carried := Vector3.ZERO,
		safe_origin := Vector3.INF) -> Dictionary:
	last_refusal = ""
	_draw_held = false
	var why := _check_able()
	if not why.is_empty():
		_refuse(why)
		return {}
	if is_crossbow:
		if state == WINDING:
			_refuse("winding")
			return {}
		if not wound or state != WOUND:
			_refuse("not_wound")
			return {}
		if require_raised and aiming and raised < 0.9:
			_refuse("not_raised")
			return {}
		if ammo == 0:
			wound = false
			state = IDLE
			draw = 0.0
			_refuse("no_ammo")
			return {}
	else:
		if state != DRAWING and state != HOLDING:
			_refuse("not_drawn")
			return {}
		if draw < float(_bow_cfg.min_draw):
			let_down()
			_refuse("under_drawn")
			return {}
		if ammo == 0:
			let_down()
			_refuse("no_ammo")
			return {}

	var dir := aim_dir.normalized() if aim_dir.length_squared() > 1e-6 else _last_aim_dir
	if dir.length_squared() < 1e-6: dir = -_bow_root.global_basis.z
	var swayed := _apply_sway(dir, sway)
	var launch_from := rest_world()
	# Between-ends wall guard: never spawn an arrow on the far side of a wall between safe_origin and bow rest.
	var sp := space if space != null else _last_space
	if safe_origin.is_finite():
		launch_from = _safe_launch_point(safe_origin, launch_from, sp, mask, exclude)

	var draw_used := 1.0 if is_crossbow else draw
	var speed_now := launch_speed(draw_used)
	var shot_load: Dictionary = sheet.load.duplicate()
	shot_load["speed"] = speed_now
	var shot := flight.fire(launch_from, swayed, shot_load, mask, exclude, carried)
	if ammo > 0: ammo -= 1

	var visual := Node3D.new()
	_build_arrow_visual(visual, float(_bow_cfg.arrow_length))
	add_child(visual)
	visual.global_position = launch_from
	_orient_arrow(visual, shot.velocity)
	var rec := {
		"id": _next_arrow_id,
		"shot": shot,
		"node": visual,
		"prev_pos": launch_from,
		"near": Near.new(45.0, 30.0, 1.0),
		"draw": draw_used,
		"mask": mask,
		"exclude": exclude.duplicate(),
	}
	_next_arrow_id += 1
	flying_arrows.append(rec)

	draw = 0.0
	wound = false
	state = LOOSING
	_phase = 0.0
	_update_bow_geometry()
	_sound("loose", launch_from)
	loosed.emit(shot, draw_used)
	return shot


## Advances bow/crossbow state, sway, tiring, `Flight` arrows (when owned), ground.blocks hits,
## and stuck arrow carrier tracking. Plain numeric `draw_input` in [0, 1].
func step(dt: float, draw_input := 0.0, aim_dir := Vector3.ZERO,
		space: PhysicsDirectSpaceState3D = null, mask := 0xFFFFFFFF,
		exclude: Array[RID] = [], carried := Vector3.ZERO, safe_origin := Vector3.INF) -> void:
	if dt <= 0.0: return
	if aim_dir.length_squared() > 1e-6: _last_aim_dir = aim_dir.normalized()
	if space != null: _last_space = space
	_last_mask = mask
	_last_exclude = exclude
	_last_carried = carried
	_last_safe = safe_origin

	if is_crossbow:
		aiming = draw_input > 0.5
	else:
		var want_draw := draw_input > 0.5
		if want_draw and not _draw_held and state in [IDLE, NOCKED, LETTING_DOWN]:
			begin_draw()
		elif not want_draw and _draw_held:
			if state in [DRAWING, HOLDING]:
				loose(_last_aim_dir, space, mask, exclude, carried, safe_origin)
			elif state == NOCKING:
				_draw_held = false
				state = IDLE
				_phase = 0.0
		_draw_held = want_draw

	var left := dt
	while left > 1e-9:
		var h := minf(left, MAX_SUBSTEP)
		left -= h
		_step_state(h)

	if _owns_flight and flight != null:
		var sp := space if space != null else _fallback_space()
		if sp != null:
			flight.tick(dt, sp)
		else:
			_tick_flight_no_space(dt)

	_update_flying_arrows(dt, space)
	_update_stuck_arrows(dt)
	_update_bow_geometry()


func _step_state(h: float) -> void:
	_clock += h
	var able_why := _check_able()
	if not able_why.is_empty() and state in [NOCKING, DRAWING, HOLDING, WINDING]:
		cancel()

	if is_crossbow:
		var raise_t: float = maxf(0.05, float(_bow_cfg.raise_time))
		raised = move_toward(raised, 1.0 if aiming and state != WINDING else 0.0, h / raise_t)
		match state:
			WINDING:
				var wind_t: float = maxf(0.1, float(_bow_cfg.draw_time))
				_phase = minf(1.0, _phase + h / wind_t)
				draw = _phase
				if _phase >= 1.0:
					wound = true
					draw = 1.0
					state = WOUND
					_sound("click", _bow_root.global_position)
					wound_ready.emit()
			LOOSING:
				_phase += h / maxf(0.05, float(_bow_cfg.loose_time))
				if _phase >= 1.0:
					state = IDLE
					_phase = 0.0
		_update_sway()
		return

	# Hand bow state machine.
	var recover_t: float = maxf(0.1, float(_bow_cfg.recover_time))
	var hold_t: float = maxf(0.2, float(_bow_cfg.hold_time))
	match state:
		IDLE, NOCKED:
			hold_stamina = minf(1.0, hold_stamina + h / recover_t)
			draw = 0.0
		NOCKING:
			hold_stamina = minf(1.0, hold_stamina + h / recover_t)
			_phase = minf(1.0, _phase + h / maxf(0.05, float(_bow_cfg.nock_time)))
			if _phase >= 1.0:
				state = NOCKED
				_phase = 0.0
				nocked.emit()
				if _draw_held:
					state = DRAWING
					_sound("draw", _bow_root.global_position)
		DRAWING:
			draw = minf(1.0, draw + h / maxf(0.05, float(_bow_cfg.draw_time)))
			hold_stamina = maxf(0.0, hold_stamina - (h / hold_t) * draw * 0.45)
			if draw >= 1.0:
				state = HOLDING
		HOLDING:
			hold_stamina = maxf(0.0, hold_stamina - (h / hold_t) * draw)
			if hold_stamina <= 0.0:
				if on_exhaust == "loose":
					loose(_last_aim_dir, _last_space, _last_mask, _last_exclude, _last_carried, _last_safe)
				else:
					let_down()
		LETTING_DOWN:
			draw = maxf(0.0, draw - h / maxf(0.05, float(_bow_cfg.let_down_time)))
			hold_stamina = minf(1.0, hold_stamina + h / recover_t * 0.5)
			if draw <= 0.0:
				draw = 0.0
				state = NOCKED
				let_down_finished.emit()
		LOOSING:
			hold_stamina = minf(1.0, hold_stamina + h / recover_t)
			_phase += h / maxf(0.05, float(_bow_cfg.loose_time))
			if _phase >= 1.0:
				state = IDLE
				_phase = 0.0
	_update_sway()


func _update_sway() -> void:
	if is_crossbow:
		if not aiming and state != WOUND:
			sway = Vector2.ZERO
			return
		var amp := deg_to_rad(float(_bow_cfg.sway_base_deg)) * lerpf(1.5, 1.0, raised)
		sway = Vector2(
			sin(_clock * 1.45) * 0.65 + sin(_clock * 3.1 + 0.8) * 0.35,
			sin(_clock * 1.15 + 1.4) * 0.70 + sin(_clock * 2.7 + 2.1) * 0.30
		) * amp
		return
	if state != DRAWING and state != HOLDING:
		sway = Vector2.ZERO
		return
	var fatigue := 1.0 - hold_stamina
	var base_rad := deg_to_rad(float(_bow_cfg.sway_base_deg))
	var tired_rad := deg_to_rad(float(_bow_cfg.sway_tired_deg))
	var amp := lerpf(base_rad, tired_rad, fatigue * fatigue) * clampf(draw, 0.2, 1.0)
	var tremor := fatigue * fatigue
	var sx := (0.45 * sin(_clock * 1.35) + 0.35 * sin(_clock * 3.2 + 0.7) + 0.45 * tremor * sin(_clock * 9.8 + 1.1))
	var sy := (0.55 * sin(_clock * 1.12 + 1.7) + 0.30 * sin(_clock * 2.85 + 2.4) + 0.50 * tremor * sin(_clock * 11.4 + 0.4))
	sway = Vector2(sx, sy) * amp


static func _apply_sway(dir: Vector3, sw: Vector2) -> Vector3:
	if sw.length_squared() < 1e-12: return dir.normalized()
	var d := dir.normalized()
	var right := d.cross(Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT).normalized()
	var up := right.cross(d).normalized()
	return (d + right * tan(sw.x) + up * tan(sw.y)).normalized()


# -------------------------------------------- 3D rig & archer seat pose

## Places the bow in world space at `grip_world` aimed along `aim_dir`, updates limb flex,
## string points, and nocked arrow transform.
func update_rig(grip_world: Vector3, aim_dir: Vector3, up_hint := Vector3.UP, cant_rad := 0.08) -> void:
	var fwd := aim_dir.normalized() if aim_dir.length_squared() > 1e-6 else Vector3.FORWARD
	var swayed := _apply_sway(fwd, sway)
	var right := swayed.cross(up_hint if absf(swayed.dot(up_hint)) < 0.98 else Vector3.RIGHT).normalized()
	var up := right.cross(swayed).normalized()
	var basis := Basis(right, up, -swayed) * Basis(Vector3.BACK, cant_rad)
	_bow_root.global_transform = Transform3D(basis.orthonormalized(), grip_world)
	_update_bow_geometry()


## World position of the bow grip (bow hand palm target).
func grip_world() -> Vector3:
	return _bow_root.global_position


## World position of the string nock point (draw hand palm target & arrow nock).
func nock_world() -> Vector3:
	return _bow_root.global_transform * _nock_local


## World position of the arrow rest on the bow riser.
func rest_world() -> Vector3:
	return _bow_root.global_transform * _rest_local


## World position of the upper limb string nock.
func tip_top_world() -> Vector3:
	return _bow_root.global_transform * _tip_top_local


## World position of the lower limb string nock.
func tip_bot_world() -> Vector3:
	return _bow_root.global_transform * _tip_bot_local


## World position of the nocked arrow's tail/nock (meets `nock_world()` exactly).
func arrow_nock_world() -> Vector3:
	return _bow_root.global_transform * _nock_local


## World position of the nocked arrow's tip.
func arrow_tip_world() -> Vector3:
	return _bow_root.global_transform * _arrow_tip_local


## World-space polyline of the live bowstring: [tip_top, nock, tip_bot].
func string_points_world() -> PackedVector3Array:
	return PackedVector3Array([tip_top_world(), nock_world(), tip_bot_world()])


## Computes a `people/controller.gd` `person.seat` dictionary for an archer standing at
## `feet_pos` aiming along `aim_dir`, placing the bow in the left palm and the right palm
## directly on the string nock point so draw hand, string, and arrow meet.
func archer_pose(person: Node3D, feet_pos: Vector3, aim_dir: Vector3, weight := 1.0) -> Dictionary:
	_measure_archer(person)
	var dir := aim_dir.normalized() if aim_dir.length_squared() > 1e-6 else Vector3.FORWARD
	var flat_dir := Vector3(dir.x, 0.0, dir.z)
	flat_dir = flat_dir.normalized() if flat_dir.length_squared() > 1e-6 else Vector3.FORWARD
	var aim_yaw := atan2(-flat_dir.x, -flat_dir.z)
	var right_aim := flat_dir.cross(Vector3.UP).normalized()

	# Progressive right-handed archery stance: turns clockwise (-Y) as draw increases so the
	# left (bow) shoulder leads toward the target and the right (draw) shoulder pulls back
	# with shoulders aligned along the draw line (zero spine twist, clear of chest and head).
	var d := clampf(draw, 0.0, 1.0)
	var stance_turn := -lerpf(0.45, 1.25, d) if not is_crossbow else -0.35
	var body_basis := Basis(Vector3.UP, aim_yaw + stance_turn)
	var hip := feet_pos + Vector3(0.0, _hip_h, 0.0)
	# Left shoulder (-X in -Z body frame) leads toward target; right shoulder (+X) is back.
	var left_sh := hip + Vector3(0.0, _shoulder_above_hip, 0.0) + body_basis * Vector3(-_shoulder_half_w, 0.0, 0.0)
	var right_sh := hip + Vector3(0.0, _shoulder_above_hip, 0.0) + body_basis * Vector3(_shoulder_half_w, 0.0, 0.0)

	# Keep the bow/string plane cleanly in front of the turned chest (+right_aim side) so the string
	# and arrow never clip the chest or head at any draw fraction.
	var bow_ext := lerpf(_arm_reach * 0.62, _arm_reach * 0.88, d)
	var side_clear := right_aim * (0.16 * _body_scale)
	var bow_grip := left_sh + dir * bow_ext + side_clear

	# Scale draw length to the archer's arm span so the draw hand anchors cleanly in front of
	# the right shoulder/cheek without collapsing the elbow or clipping the head.
	var sh_to_grip := (bow_grip - right_sh).dot(dir)
	var max_body_draw := maxf(float(_bow_cfg.brace_height) + 0.14, sh_to_grip - 0.24 * _body_scale)
	_effective_draw_len = minf(float(_bow_cfg.draw_length), max_body_draw)

	update_rig(bow_grip, dir, Vector3.UP, 0.0 if is_crossbow else 0.06)

	var draw_palm := nock_world()
	if state == IDLE or state == LOOSING:
		draw_palm = right_sh + dir * (0.24 * _body_scale) + right_aim * (0.10 * _body_scale) + Vector3(0, -0.10 * _body_scale, 0)
	elif state == NOCKING:
		var rest_hand := right_sh + dir * (0.22 * _body_scale) + right_aim * (0.10 * _body_scale) + Vector3(0, -0.14 * _body_scale, 0)
		draw_palm = rest_hand.lerp(nock_world(), smoothstep(0.0, 1.0, _phase))

	# Zero-strain palm orientations: leaving finger direction zero aligns the hand along the forearm
	# so Wrists.limit() keeps both bow grip and string nock contact within millimetres.
	var l_palm := right_aim
	var r_palm := -right_aim

	var stance_w := 0.20 * _body_scale
	var lf := feet_pos + flat_dir * stance_w - right_aim * (0.06 * _body_scale) + Vector3(0, _ankle_h, 0)
	var rf := feet_pos - flat_dir * stance_w + right_aim * (0.06 * _body_scale) + Vector3(0, _ankle_h, 0)
	var pitch := asin(clampf(dir.y, -0.75, 0.75))

	# Draw elbow hangs relaxed at brace and lifts smoothly to arrow height at full draw.
	var re_pole := Vector3(-0.65, -0.78, -0.22).lerp(Vector3(-0.96, -0.12, -0.32), d).normalized()

	return {
		"hip": hip,
		"ahead": aim_yaw,
		"slope": Basis.IDENTITY,
		"turn": stance_turn,
		"lean": 0.0,
		"twist": 0.0,
		"nod": -pitch * 0.75,
		"w": clampf(weight, 0.0, 1.0),
		"L": bow_grip,
		"R": draw_palm,
		"grips": [bow_grip, draw_palm],
		"palms": [[l_palm, Vector3.ZERO], [r_palm, Vector3.ZERO]],
		"lf": lf,
		"rf": rf,
		"le": Vector3(0.45, -0.85, -0.25),
		"re": re_pole,
		"lk": Vector3(0.18, 0.1, 1.0),
		"rk": Vector3(-0.18, 0.1, 1.0),
		"fist": 0.85,
	}


func _measure_archer(person: Node3D) -> void:
	if not is_instance_valid(person): return
	var rig: Skeleton3D = person.get("skeleton")
	if rig == null or rig == _measured_rig: return
	_measured_rig = rig
	var hips := rig.find_bone("Hips")
	var sh_l := rig.find_bone("LeftUpperArm")
	var el_l := rig.find_bone("LeftLowerArm")
	var ha_l := rig.find_bone("LeftHand")
	var fo_l := rig.find_bone("LeftFoot")
	if hips < 0 or sh_l < 0 or el_l < 0 or ha_l < 0 or fo_l < 0: return
	var p_hip := rig.get_bone_global_rest(hips).origin
	var p_sh := rig.get_bone_global_rest(sh_l).origin
	var p_el := rig.get_bone_global_rest(el_l).origin
	var p_ha := rig.get_bone_global_rest(ha_l).origin
	_hip_h = maxf(0.35, p_hip.y)
	_body_scale = _hip_h / 0.87
	_shoulder_above_hip = maxf(0.2, p_sh.y - p_hip.y)
	_shoulder_half_w = clampf(absf(p_sh.x), 0.12, 0.30)
	_arm_reach = p_sh.distance_to(p_el) + p_el.distance_to(p_ha) + 0.075 * _body_scale
	_ankle_h = clampf(rig.get_bone_global_rest(fo_l).origin.y, 0.03, 0.16)


func _update_bow_geometry() -> void:
	if _bow_cfg.is_empty(): return
	var half_len: float = float(_bow_cfg.bow_length) * 0.5
	var brace: float = float(_bow_cfg.brace_height)
	var flex_z: float = float(_bow_cfg.limb_flex_z) * draw
	var flex_y: float = float(_bow_cfg.limb_flex_y) * draw
	var arrow_len: float = float(_bow_cfg.arrow_length)
	var draw_travel := maxf(0.05, _effective_draw_len - brace)
	var nock_z := brace + draw_travel * draw

	if is_crossbow:
		# Horizontal prod limbs (along ±X) + central tiller along ±Z.
		var prod_half := 0.38
		_tip_top_local = Vector3(-prod_half + flex_y, 0.02, -0.28 + brace * 0.5 + flex_z)
		_tip_bot_local = Vector3(prod_half - flex_y, 0.02, -0.28 + brace * 0.5 + flex_z)
		_rest_local = Vector3(0.0, 0.025, -0.28)
		_nock_local = Vector3(0.0, 0.025, -0.28 + nock_z)
	else:
		# Vertical recurve limbs (along ±Y) flexing backward (+Z) as draw grows.
		_tip_top_local = Vector3(0.0, half_len - flex_y, brace + flex_z)
		_tip_bot_local = Vector3(0.0, -(half_len - flex_y), brace + flex_z)
		_rest_local = Vector3(0.012, 0.025, 0.0)
		_nock_local = Vector3(0.0, 0.025, nock_z)

	var arrow_dir := (_rest_local - _nock_local).normalized()
	_arrow_tip_local = _nock_local + arrow_dir * arrow_len

	# Rebuild limb mesh (curved stave) and string mesh (exact 2-segment taut string).
	_rebuild_limbs(half_len, brace, flex_z, flex_y)
	_rebuild_string()

	var show_arrow := has_arrow_nocked() or state == NOCKING
	_nocked_arrow.visible = show_arrow
	if show_arrow:
		var arrow_mid := _nock_local + arrow_dir * (arrow_len * 0.5)
		var b := _basis_along(arrow_dir)
		_nocked_arrow.transform = Transform3D(b, arrow_mid)


func _rebuild_limbs(half_len: float, brace: float, flex_z: float, flex_y: float) -> void:
	_limb_mesh.clear_surfaces()
	var pts := PackedVector3Array()
	if is_crossbow:
		var n := 10
		for i in n + 1:
			var s := lerpf(-1.0, 1.0, float(i) / float(n))
			var u := absf(s)
			var x := s * (0.38 - flex_y * u * u)
			var z := -0.28 + (brace * 0.5 + flex_z) * (u * u)
			pts.append(Vector3(x, 0.02, z))
		_emit_tube(_limb_mesh, pts, 0.014)
		# Stock / tiller bar.
		_emit_tube(_limb_mesh, PackedVector3Array([Vector3(0, 0, -0.32), Vector3(0, 0, 0.34)]), 0.018)
	else:
		var n := 14
		for i in n + 1:
			var s := lerpf(-1.0, 1.0, float(i) / float(n))
			var u := absf(s)
			var y := s * (half_len - flex_y * u * u)
			# Recurve profile: sweeps slightly forward near mid-limb, then curves back to tips.
			var z := (brace + flex_z) * pow(u, 1.7) - 0.025 * sin(PI * u) * (1.0 - 0.5 * draw)
			pts.append(Vector3(0.0, y, z))
		_emit_tube(_limb_mesh, pts, 0.013)


func _rebuild_string() -> void:
	_string_mesh.clear_surfaces()
	_string_points = PackedVector3Array([_tip_top_local, _nock_local, _tip_bot_local])
	_emit_tube(_string_mesh, _string_points, 0.0025)


static func _emit_tube(mesh: ImmediateMesh, pts: PackedVector3Array, radius: float) -> void:
	var n := pts.size()
	if n < 2: return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_ring: Array[Vector3] = []
	var prev_norms: Array[Vector3] = []
	for i in n:
		var t := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		t = t.normalized() if t.length_squared() > 1e-8 else Vector3.UP
		var ref := Vector3.RIGHT if absf(t.x) < 0.85 else Vector3.FORWARD
		var u := t.cross(ref).normalized()
		var v := t.cross(u).normalized()
		var norms: Array[Vector3] = [u, v, -u, -v]
		var ring: Array[Vector3] = [pts[i] + u * radius, pts[i] + v * radius, pts[i] - u * radius, pts[i] - v * radius]
		if i > 0:
			for k in 4:
				var kn := (k + 1) % 4
				mesh.surface_set_normal(prev_norms[k])
				mesh.surface_add_vertex(prev_ring[k])
				mesh.surface_set_normal(prev_norms[kn])
				mesh.surface_add_vertex(prev_ring[kn])
				mesh.surface_set_normal(norms[k])
				mesh.surface_add_vertex(ring[k])
				mesh.surface_set_normal(prev_norms[kn])
				mesh.surface_add_vertex(prev_ring[kn])
				mesh.surface_set_normal(norms[kn])
				mesh.surface_add_vertex(ring[kn])
				mesh.surface_set_normal(norms[k])
				mesh.surface_add_vertex(ring[k])
		prev_ring = ring
		prev_norms = norms
	mesh.surface_end()


func _build_arrow_visual(parent: Node3D, length_m: float) -> void:
	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = float(_bow_cfg.get("arrow_radius", 0.004))
	cyl.bottom_radius = cyl.top_radius
	cyl.height = length_m
	cyl.radial_segments = 6
	shaft.mesh = cyl
	shaft.material_override = _shaft_mat
	shaft.rotation.x = PI * 0.5
	parent.add_child(shaft)

	# Steel arrowhead at -Z tip.
	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0005
	cone.bottom_radius = cyl.top_radius * 2.1
	cone.height = 0.045
	cone.radial_segments = 4
	tip.mesh = cone
	tip.material_override = _tip_mat
	tip.rotation.x = -PI * 0.5
	tip.position = Vector3(0, 0, -length_m * 0.5 - 0.018)
	parent.add_child(tip)

	# Three fletching vanes near +Z nock.
	for i in 3:
		var vane := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.002, 0.018, 0.085)
		vane.mesh = box
		vane.material_override = _fletch_mat
		var ang := float(i) * TAU / 3.0
		vane.rotation.z = ang
		vane.position = Vector3(-sin(ang) * 0.010, cos(ang) * 0.010, length_m * 0.5 - 0.07)
		parent.add_child(vane)


static func _basis_along(dir: Vector3) -> Basis:
	var fwd := dir.normalized() if dir.length_squared() > 1e-8 else Vector3.FORWARD
	var ref := Vector3.UP if absf(fwd.y) < 0.98 else Vector3.RIGHT
	var right := fwd.cross(ref).normalized()
	var up := right.cross(fwd).normalized()
	return Basis(right, up, -fwd)


static func _orient_arrow(node: Node3D, vel: Vector3) -> void:
	if vel.length_squared() < 1e-6: return
	node.global_basis = _basis_along(vel)


# -------------------------------------------- Flight arrows, ground.blocks hits & pickup

func _fallback_space() -> PhysicsDirectSpaceState3D:
	if is_inside_tree(): return get_world_3d().direct_space_state
	return null


func _tick_flight_no_space(dt: float) -> void:
	for shot: Dictionary in flight.shots.duplicate():
		var left := dt
		while left > 1e-9:
			var h := minf(left, Flight.TICK)
			left -= h
			var most: float = float(shot.load.get("reach", flight.reach))
			if shot.travelled >= most or shot.time >= flight.life:
				flight.shots.erase(shot)
				flight.spent.emit(shot)
				break
			var next := Flight.step(shot.load, shot.position, shot.velocity, h, flight.air, flight.wind, flight.gravity)
			shot.travelled += (shot.position as Vector3).distance_to(next[0])
			shot.position = next[0]
			shot.velocity = next[1]
			shot.time += h


func _update_flying_arrows(_dt: float, _space: PhysicsDirectSpaceState3D) -> void:
	for rec: Dictionary in flying_arrows.duplicate():
		var shot: Dictionary = rec.shot
		var prev_pos: Vector3 = rec.prev_pos
		var cur_pos: Vector3 = shot.position
		# Also check non-physics ground.blocks walls (using spatial near-cache).
		# What stands or lies there without being in the physics.
		if ground != null and prev_pos.distance_squared_to(cur_pos) > 1e-10:
			var bh := _ray_ground_blocks(prev_pos, cur_pos, rec.near)
			var earth := Near.ray_ground(ground, prev_pos, cur_pos)
			if not earth.is_empty() and (bh.is_empty() or earth.t < bh.t): bh = earth
			if not bh.is_empty():
				var v: Vector3 = shot.velocity
				var hit := {
					"position": bh.position,
					"normal": bh.normal,
					"collider": null,
					"block_id": bh.get("id"),
					"speed": v.length(),
					"energy": Flight.energy(shot.load, v.length()),
					"direction": v.normalized() if v.length_squared() > 1e-8 else Vector3.FORWARD,
					"distance": shot.travelled,
					"time": shot.time,
				}
				flight.shots.erase(shot)
				_stick_record(rec, hit)
				continue
		rec.prev_pos = cur_pos
		if is_instance_valid(rec.node):
			rec.node.global_position = cur_pos
			_orient_arrow(rec.node, shot.velocity)


func _on_flight_struck(shot: Dictionary, hit: Dictionary) -> void:
	for rec: Dictionary in flying_arrows.duplicate():
		if is_same(rec.shot, shot):
			_stick_record(rec, hit)
			return


func _on_flight_spent(shot: Dictionary) -> void:
	for rec: Dictionary in flying_arrows.duplicate():
		if is_same(rec.shot, shot):
			flying_arrows.erase(rec)
			if is_instance_valid(rec.node): rec.node.queue_free()
			return


func _stick_record(rec: Dictionary, hit: Dictionary) -> void:
	flying_arrows.erase(rec)
	var dir: Vector3 = hit.get("direction", Vector3.FORWARD)
	if dir.length_squared() < 1e-8: dir = Vector3.FORWARD
	else: dir = dir.normalized()
	var pos: Vector3 = hit.position
	var arrow_len: float = float(_bow_cfg.get("arrow_length", 0.762))
	var embed: float = clampf(float(_bow_cfg.get("embed_depth", 0.14)), 0.02, arrow_len * 0.45)
	var center := pos - dir * (arrow_len * 0.5 - embed)
	var basis := _basis_along(dir)
	var node: Node3D = rec.node
	if is_instance_valid(node):
		node.global_transform = Transform3D(basis, center)

	var holder_node := hit.get("collider") as Node3D
	var holder_id := holder_node.get_instance_id() if holder_node != null else 0
	var local_xf := Transform3D.IDENTITY
	if holder_node != null and holder_node.is_inside_tree():
		local_xf = holder_node.global_transform.orthonormalized().affine_inverse() * Transform3D(basis, center)

	var arrow := {
		"id": rec.id,
		"position": pos,
		"center": center,
		"direction": dir,
		"normal": hit.get("normal", Vector3.UP),
		"hit": hit,
		"collider": holder_node,
		"holder": holder_id,
		"local": local_xf,
		"node": node,
		"age": 0.0,
		"retrievable": true,
	}
	stuck_arrows.append(arrow)
	while stuck_arrows.size() > max_stuck:
		var old: Dictionary = stuck_arrows.pop_front()
		if is_instance_valid(old.node): old.node.queue_free()
	_sound("hit", pos)
	struck.emit(arrow, hit)
	stuck.emit(arrow, hit)


func _update_stuck_arrows(dt: float) -> void:
	var arrow_len: float = float(_bow_cfg.get("arrow_length", 0.762))
	var embed: float = clampf(float(_bow_cfg.get("embed_depth", 0.14)), 0.02, arrow_len * 0.45)
	for a: Dictionary in stuck_arrows.duplicate():
		a.age += dt
		if stuck_lifetime > 0.0 and a.age > stuck_lifetime:
			_remove_stuck(a)
			continue
		if int(a.holder) != 0:
			var carrier := instance_from_id(int(a.holder)) as Node3D
			if carrier != null and carrier.is_inside_tree():
				var world_xf := carrier.global_transform.orthonormalized() * (a.local as Transform3D)
				a.center = world_xf.origin
				a.direction = -world_xf.basis.z
				a.position = a.center + (a.direction as Vector3) * (arrow_len * 0.5 - embed)
				if is_instance_valid(a.node):
					a.node.global_transform = world_xf


## Returns all stuck retrievable arrows within `radius` metres of `at`.
func nearby_arrows(at: Vector3, radius := 2.2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r2 := radius * radius
	for a: Dictionary in stuck_arrows:
		if a.get("retrievable", true) and (a.position as Vector3).distance_squared_to(at) <= r2:
			out.append(a)
	return out


## Picks up a stuck arrow, freeing its visual and returning +1 to `ammo` (if ammo >= 0).
func pick_up(arrow: Dictionary) -> bool:
	if arrow not in stuck_arrows: return false
	_remove_stuck(arrow)
	if ammo >= 0: ammo += 1
	_sound("pick", arrow.position)
	picked_up.emit(arrow)
	return true


func _remove_stuck(arrow: Dictionary) -> void:
	stuck_arrows.erase(arrow)
	if is_instance_valid(arrow.node):
		arrow.node.queue_free()


## Checks that the bow string and nocked arrow do not pass through any wall between their ends.
func verify_rig_clear(space: PhysicsDirectSpaceState3D = null, mask := 1, exclude: Array[RID] = []) -> bool:
	var segs: Array[Array] = [
		[tip_top_world(), nock_world()],
		[nock_world(), tip_bot_world()],
		[arrow_nock_world(), arrow_tip_world()],
	]
	for pair in segs:
		var a: Vector3 = pair[0]
		var b: Vector3 = pair[1]
		if a.distance_squared_to(b) < 1e-8: continue
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(a, b, mask, exclude)
			if not space.intersect_ray(q).is_empty(): return false
		if ground != null and "blocks" in ground:
			if not _ray_ground_blocks(a, b).is_empty(): return false
	return true


func _safe_launch_point(safe: Vector3, from: Vector3, space: PhysicsDirectSpaceState3D,
		mask: int, exclude: Array[RID]) -> Vector3:
	var d := from - safe
	var dist := d.length()
	if dist < 1e-4: return from
	var dir := d / dist
	var best_d := dist
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(safe, from + dir * 0.04, mask, exclude)
		var ph := space.intersect_ray(q)
		if not ph.is_empty():
			best_d = minf(best_d, maxf(0.0, safe.distance_to(ph.position) - 0.04))
	if ground != null and "blocks" in ground:
		var bh := _ray_ground_blocks(safe, from + dir * 0.04)
		if not bh.is_empty():
			best_d = minf(best_d, maxf(0.0, safe.distance_to(bh.position) - 0.04))
	return safe + dir * best_d


func _ray_ground_blocks(a: Vector3, b: Vector3, near: Near = null) -> Dictionary:
	return Near.ray(a, b, (near if near else _near).of(ground, (a + b) * 0.5))

extends RefCounted
## One data-driven camera that moves smoothly between walking, fighting, riding,
## driving, aiming and talking without cuts, swings through the person or FOV jumps.
##
##   var view := View.new()
##   view.apply_settings(settings)
##   view.set_mode("walk")
##   view.turn_mouse(mouse_rel)                  # or turn_stick / turn_touch / turn_from_keys
##   view.step(dt, {"subject": player, "velocity": vel, "clear": sight, "opponents": foes})
##   view.apply(camera)
##   figure.visible_only_as_shadow = view.close()
##
## Modes are plain dictionaries (`add_mode()` registers new ones or tunes existing ones).
## The camera loads no game file and asks no story: the game passes live world state each frame.
## Metres, seconds, radians, Y up, forward is -Z.

const Boom := preload("boom.gd")

const DEFAULT_FOV := 62.0
const MAX_SUBSTEP := 1.0 / 60.0
const PERSON_RADIUS := 0.58
const FIGHT_YAW_CANDIDATES := [-1.2, -0.9, -0.6, -0.3, 0.0, 0.3, 0.6, 0.9, 1.2]
const AIM_SIDE_PROBES := [1.0, 0.55, 0.15, 0.0, -0.35, -0.75]
const TALK_SIDE_PROBES := [0.56, 0.9, -0.56, -0.9]
const MODE_DEFAULTS := {
	"distance": 3.1,
	"height": 1.48,
	"side": 0.48,
	"fov": 62.0,
	"follow": 7.5,
	"tilt": Vector2(-1.35, 1.05),
	"down": 0.14,
	"arm_tilt": Vector2(-1.3, 0.22),
	"frame": "subject",
	"speed_distance": 0.0,
	"max_speed_distance": 0.0,
	"speed_fov": 0.0,
	"speed_ref": 6.0,
	"auto_yaw": 0.0,
	"turn_lead": 0.0,
	"max_turn_lead": 0.0,
	"look_ahead": 0.0,
	"aside": 0.78,
	"crowd_distance": 0.0,
	"crowd_pitch": 0.0,
	"bob": 0.0,
	"roll": 0.0,
	"eye_lift": 0.08,
	"vertical_follow": 14.0,
	"use_shoulder_side": false,
	"close_distance": 0.72,
	"aim_zoom": 0.0,
	"indoor_distance": 1.95,
}
const BUILTIN_MODES := {
	"walk": {
		"distance": 3.1,
		"height": 1.48,
		"side": 0.48,
		"fov": 62.0,
		"follow": 7.5,
		"tilt": Vector2(-1.35, 1.05),
		"down": 0.14,
		"arm_tilt": Vector2(-1.3, 0.22),
		"frame": "subject",
		"speed_fov": 4.5,
		"speed_ref": 5.5,
		"bob": 0.014,
		"eye_lift": 0.08,
		"vertical_follow": 14.0,
		"use_shoulder_side": true,
		"close_distance": 0.72,
		"indoor_distance": 1.95,
	},
	"fight": {
		"distance": 4.0,
		"height": 1.02,
		"side": 0.34,
		"fov": 56.0,
		"follow": 6.5,
		"tilt": Vector2(-0.85, 0.35),
		"down": 0.22,
		"arm_tilt": Vector2(-0.85, 0.2),
		"frame": "fight",
		"auto_yaw": 2.8,
		"aside": 0.78,
		"crowd_distance": 1.5,
		"crowd_pitch": 0.12,
		"eye_lift": 0.1,
		"vertical_follow": 12.0,
		"use_shoulder_side": false,
		"close_distance": 0.72,
		"indoor_distance": 3.4,
	},
	"ride": {
		"distance": 4.6,
		"height": 1.65,
		"side": 0.0,
		"fov": 65.0,
		"follow": 5.5,
		"tilt": Vector2(-1.15, 0.55),
		"down": 0.18,
		"arm_tilt": Vector2(-1.1, 0.25),
		"frame": "move",
		"speed_distance": 0.15,
		"max_speed_distance": 1.8,
		"speed_fov": 8.0,
		"speed_ref": 13.0,
		"auto_yaw": 3.2,
		"turn_lead": 0.28,
		"max_turn_lead": 0.36,
		"look_ahead": 0.85,
		"roll": 0.035,
		"eye_lift": 0.22,
		"vertical_follow": 10.0,
		"use_shoulder_side": false,
		"close_distance": 0.72,
		"indoor_distance": 3.0,
	},
	"drive": {
		"distance": 5.8,
		"height": 1.55,
		"side": 0.0,
		"fov": 66.0,
		"follow": 5.0,
		"tilt": Vector2(-1.0, 0.45),
		"down": 0.15,
		"arm_tilt": Vector2(-1.0, 0.25),
		"frame": "move",
		"speed_distance": 0.06,
		"max_speed_distance": 1.2,
		"speed_fov": 6.5,
		"speed_ref": 28.0,
		"auto_yaw": 4.0,
		"turn_lead": 0.24,
		"max_turn_lead": 0.32,
		"look_ahead": 1.1,
		"roll": 0.02,
		"eye_lift": 0.28,
		"vertical_follow": 8.5,
		"use_shoulder_side": false,
		"close_distance": 0.9,
		"indoor_distance": 4.2,
	},
	"aim": {
		"distance": 1.35,
		"height": 1.56,
		"side": 0.52,
		"fov": 42.0,
		"follow": 11.0,
		"tilt": Vector2(-1.35, 1.25),
		"down": 0.0,
		"arm_tilt": Vector2(-1.35, 1.25),
		"frame": "aim",
		"bob": 0.003,
		"eye_lift": 0.04,
		"vertical_follow": 22.0,
		"use_shoulder_side": true,
		"close_distance": 0.45,
		"aim_zoom": 14.0,
		"indoor_distance": 1.35,
	},
	"talk": {
		"distance": 1.65,
		"height": 1.52,
		"side": 0.56,
		"fov": 38.0,
		"follow": 6.5,
		"tilt": Vector2(-0.6, 0.5),
		"down": 0.04,
		"arm_tilt": Vector2(-0.6, 0.5),
		"frame": "talk",
		"auto_yaw": 4.5,
		"eye_lift": 0.0,
		"vertical_follow": 14.0,
		"use_shoulder_side": false,
		"close_distance": 0.5,
		"indoor_distance": 1.65,
	},
}

## Active mode name. Use `set_mode()` to validate and check success.
var mode := "walk":
	set(value):
		if _modes.has(value): mode = value
## Look angles in radians: yaw 0 faces -Z (+ left), pitch - looks down (+ up).
var yaw := 0.0
var pitch := 0.0
## Active shoulder side: +1.0 right, -1.0 left.
var shoulder_side := 1.0
## Player's base vertical FOV in degrees.
var base_fov := DEFAULT_FOV
## Output of the latest `step()`: world transform and vertical FOV.
var transform := Transform3D.IDENTITY
var fov := DEFAULT_FOV
## Latest unobstructed aim ray from the camera.
var aim_origin := Vector3.ZERO
var aim_direction := Vector3.FORWARD
var aim_distance := 0.0
## Underlying wall-aware arm (`camera/boom.gd`).
var boom := Boom.new()

## Per-device turn rates and sensitivity.
var sensitivity := 1.0
var mouse_rate := 0.0022
var mouse_sensitivity := 1.0
var stick_rate := Vector2(2.6, 1.8)
var stick_sensitivity := 1.0
var stick_deadzone := 0.2
var touch_rate := 0.0045
var touch_sensitivity := 1.0
var fov_turn_scaling := true
var invert_y := false
var invert_x := false
## Seconds after player input during which automatic turns yield completely.
var manual_hold := 0.85

## Comfort controls (0.0 turns each effect down to nothing).
var shake_scale := 1.0:
	set(v): shake_scale = clampf(v, 0.0, 1.0)
var sway_scale := 1.0:
	set(v): sway_scale = clampf(v, 0.0, 1.0)
var fov_scale := 1.0:
	set(v): fov_scale = clampf(v, 0.0, 1.0)

## Wall, ground, and crowd clearance tuning.
var ground_clearance := 0.22
var wall_margin := 0.14
var wall_grace := 0.08
var bystander_radius := 0.36
var head_clearance := 0.65
var teleport_distance := 4.0
## Seconds for smooth handover into / take-back from `staging/cinema.gd`.
var handoff_seconds := 0.42
var return_seconds := 0.52

var _modes := {}
var _ready := false
var _time := 0.0
var _manual_timer := 9.0
var _manual_this_step := false

# Smoothed mode parameters (critically damped: value + rate) for C1 mid-flight interruption.
var _cur_dist := 3.1
var _vel_dist := 0.0
var _cur_height := 1.48
var _vel_height := 0.0
var _cur_side := 0.48
var _vel_side := 0.0
var _cur_fov := DEFAULT_FOV
var _vel_fov := 0.0
var _cur_down := 0.14
var _vel_down := 0.0
var _cur_lift := 0.08
var _vel_lift := 0.0
var _cur_tilt_min := -1.35
var _vel_tilt_min := 0.0
var _cur_tilt_max := 1.05
var _vel_tilt_max := 0.0
var _cur_arm_min := -1.3
var _vel_arm_min := 0.0
var _cur_arm_max := 0.22
var _vel_arm_max := 0.0
var _cur_close := 0.72

# Focus & framing state.
var _focus_y := 0.0
var _focus_vy := 0.0
var _focus_off := Vector3.ZERO
var _focus_voff := Vector3.ZERO
var _prev_subject_pos := Vector3.INF
var _prev_subject_eyes := Vector3.INF
var _prev_heading := 0.0
var _has_heading := false
var _yaw_rate := 0.0
var _slope := 0.0
var _turn_lead := 0.0
var _fight_fov_extra := 0.0
var _fight_dist_extra := 0.0
var _fight_yaw_rate := 0.0
var _fight_best_yaw := 0.0
var _fight_scan_age := 1.0
var _talk_side := 0.56
var _bob_phase := 0.0
var _cur_roll := 0.0
var _wall_blocked_time := 0.0
var _aim_side_scale := 1.0

# Impact shake / knock / zoom (all scaled by shake_scale / fov_scale).
var _jolt := 0.0
var _knock := Vector2.ZERO
var _punch := 0.0

# Cinema handover / take-back state.
var _cinema_active := false
var _handoff_progress := 1.0
var _handoff_from_xf := Transform3D.IDENTITY
var _handoff_from_fov := DEFAULT_FOV
var _handoff_orbit_sign := 1.0
var _cinema_raw_xf := Transform3D.IDENTITY
var _cinema_raw_fov := DEFAULT_FOV
var _cinema_last_xf := Transform3D.IDENTITY
var _cinema_last_fov := DEFAULT_FOV
var _return_active := false
var _return_progress := 1.0
var _return_from_xf := Transform3D.IDENTITY
var _return_from_fov := DEFAULT_FOV
var _return_orbit_sign := 1.0

# Reusable zero-allocation scratch buffers.
var _clearance := _Clearance.new()
var _opp_pos := PackedVector3Array()
var _opp_eye := PackedVector3Array()
var _opp_weight := PackedFloat32Array()
var _opp_count := 0
var _bys_pos := PackedVector3Array()
var _bys_eye := PackedVector3Array()
var _bys_rad := PackedFloat32Array()
var _bys_count := 0


## Reusable world + ground + crowd clearance adapter passed to `boom.gd` with zero per-frame allocations.
class _Clearance extends RefCounted:
	var world: Variant = null
	var ground_at: Callable
	var ground_y := -INF
	var ground_margin := 0.22
	var bys_pos: PackedVector3Array
	var bys_eye: PackedVector3Array
	var bys_rad: PackedFloat32Array
	var bys_count := 0
	var opp_pos: PackedVector3Array
	var opp_eye: PackedVector3Array
	var opp_count := 0
	var head_clear := 0.65
	var opp_body_radius := 0.36
	var ignore_bystanders := false

	func world_fits(p: Vector3) -> bool:
		if world != null:
			if world is Callable:
				if world.is_valid():
					if world.get_argument_count() == 1:
						if not bool(world.call(p)): return false
			elif world.has_method("fits"):
				if not bool(world.fits(p)): return false
		var gy := _ground_height(p)
		if gy > -1e20 and p.y < gy + ground_margin: return false
		return true

	func fits(p: Vector3) -> bool:
		if not world_fits(p): return false
		if not ignore_bystanders:
			for i in bys_count:
				if _in_person(p, bys_pos[i], bys_eye[i], bys_rad[i], head_clear): return false
			for i in opp_count:
				if _in_person(p, opp_pos[i], opp_eye[i], opp_body_radius, head_clear * 0.85): return false
		return true

	func world_reach(from: Vector3, ray: Vector3, most: float) -> float:
		var best := most
		if world != null and most > 1e-5:
			if world is Callable:
				if world.is_valid():
					if world.get_argument_count() == 3:
						best = clampf(float(world.call(from, ray, most)), 0.0, most)
					else:
						best = Boom.reach(world, from, ray, most)
			else:
				best = clampf(float(world.reach(from, ray, most)), 0.0, most)
		if best > 0.05:
			if ground_at.is_valid():
				var steps := maxi(1, ceili(best / 0.6))
				for i in range(1, steps + 1):
					var t := best * float(i) / float(steps)
					var p := from + ray * t
					var gy := _ground_height(p)
					if gy > -1e20 and p.y < gy + ground_margin:
						var low := best * float(i - 1) / float(steps)
						var high := t
						for _k in 4:
							var mid := (low + high) * 0.5
							var mp := from + ray * mid
							if mp.y < _ground_height(mp) + ground_margin: high = mid
							else: low = mid
						best = low
						break
			elif ground_y > -1e20:
				var plane_y := ground_y + ground_margin
				if from.y < plane_y:
					return 0.0
				if ray.y < -1e-6:
					var t_plane := (plane_y - from.y) / ray.y
					if t_plane >= 0.0 and t_plane < best:
						best = t_plane
		return best

	func reach(from: Vector3, ray: Vector3, most: float) -> float:
		var best := world_reach(from, ray, most)
		if ignore_bystanders or best <= 0.05: return best
		for i in bys_count:
			var hit := _ray_person(from, ray, best, bys_pos[i], bys_eye[i], bys_rad[i], head_clear)
			if hit < best: best = hit
		for i in opp_count:
			var hit := _ray_person(from, ray, best, opp_pos[i], opp_eye[i], opp_body_radius, head_clear * 0.85)
			if hit < best: best = hit
		return best

	func _ground_height(p: Vector3) -> float:
		if ground_at.is_valid():
			var y := float(ground_at.call(p.x, p.z))
			if not is_nan(y): return y
		return ground_y

	static func _in_person(p: Vector3, feet: Vector3, eye: Vector3, body_r: float, head_r: float) -> bool:
		if p.distance_squared_to(eye) < head_r * head_r: return true
		var top := eye.y + 0.22
		if p.y >= feet.y - 0.1 and p.y <= top:
			var dx := p.x - feet.x
			var dz := p.z - feet.z
			if dx * dx + dz * dz < body_r * body_r: return true
		return false

	static func _ray_person(from: Vector3, ray: Vector3, most: float, feet: Vector3, eye: Vector3, body_r: float, head_r: float) -> float:
		var best := most
		# Head exclusion sphere so no bystander's head fills the lens.
		var oc := from - eye
		var b := oc.dot(ray)
		var c := oc.dot(oc) - head_r * head_r
		var disc := b * b - c
		if disc >= 0.0:
			var t := -b - sqrt(disc)
			if t > 0.25 and t < best: best = t
		# Body cylinder in XZ over [feet.y, eye.y + 0.22].
		var rx := ray.x
		var rz := ray.z
		var a := rx * rx + rz * rz
		if a > 1e-6:
			var ox := from.x - feet.x
			var oz := from.z - feet.z
			var hb := ox * rx + oz * rz
			var hc := ox * ox + oz * oz - body_r * body_r
			var hdisc := hb * hb - a * hc
			if hdisc >= 0.0:
				var ht := (-hb - sqrt(hdisc)) / a
				if ht > 0.25 and ht < best:
					var hy := from.y + ray.y * ht
					if hy >= feet.y - 0.1 and hy <= eye.y + 0.22:
						best = ht
		return best


func _init(custom_modes := {}) -> void:
	for k: String in BUILTIN_MODES:
		_modes[k] = MODE_DEFAULTS.merged(BUILTIN_MODES[k], true)
	for k in custom_modes:
		if custom_modes[k] is Dictionary:
			add_mode(str(k), custom_modes[k])
	boom.shortest = 0.08


## Returns all registered mode names.
func modes() -> PackedStringArray:
	var out := PackedStringArray()
	for k: String in _modes: out.append(k)
	return out


func has_mode(name: String) -> bool:
	return _modes.has(name)


## Returns a copy of the data dictionary for `name`, or `{}` if unknown.
func mode_spec(name: String) -> Dictionary:
	return _modes[name].duplicate() if _modes.has(name) else {}


## Registers a new camera mode or overrides an existing one from plain data.
func add_mode(name: String, spec: Dictionary) -> bool:
	if name.is_empty(): return false
	var base: Dictionary = _modes[name] if _modes.has(name) else MODE_DEFAULTS
	var merged: Dictionary = base.merged(spec, true)
	if merged.tilt is Array and merged.tilt.size() >= 2:
		merged.tilt = Vector2(float(merged.tilt[0]), float(merged.tilt[1]))
	if merged.arm_tilt is Array and merged.arm_tilt.size() >= 2:
		merged.arm_tilt = Vector2(float(merged.arm_tilt[0]), float(merged.arm_tilt[1]))
	_modes[name] = merged
	return true


## Switches to a registered mode smoothly. Returns false if unknown.
func set_mode(name: String) -> bool:
	if not _modes.has(name): return false
	mode = name
	return true


# How far to the side the camera stands. In a picture narrower than 1.3 to 1, such as a phone that stands, less in step with the width, or the person is at the edge of it.
func _side_in(spec: Dictionary, state: Dictionary) -> float:
	return float(spec.side) * (shoulder_side if bool(spec.use_shoulder_side) else 1.0) * clampf(float(state.get("aspect", 1.3)) / 1.3, 0.3, 1.0)


func set_shoulder(side: float) -> void:
	shoulder_side = -1.0 if side < 0.0 else 1.0


func swap_shoulder() -> float:
	shoulder_side = -shoulder_side
	return shoulder_side


## Applies player settings (sensitivity, per-device multipliers, invert, base FOV, comfort).
func apply_settings(settings: Dictionary) -> void:
	if settings.has("sensitivity"): sensitivity = maxf(0.0, float(settings.sensitivity))
	if settings.has("mouse_rate"): mouse_rate = maxf(0.0, float(settings.mouse_rate))
	if settings.has("mouse_sensitivity"): mouse_sensitivity = maxf(0.0, float(settings.mouse_sensitivity))
	if settings.has("stick_rate"):
		var sr = settings.stick_rate
		if sr is Vector2: stick_rate = sr
		elif sr is Array and sr.size() >= 2: stick_rate = Vector2(float(sr[0]), float(sr[1]))
		else: stick_rate = Vector2(float(sr), float(sr) * 0.7)
	if settings.has("stick_sensitivity"): stick_sensitivity = maxf(0.0, float(settings.stick_sensitivity))
	if settings.has("stick_deadzone"): stick_deadzone = clampf(float(settings.stick_deadzone), 0.0, 0.95)
	if settings.has("touch_rate"): touch_rate = maxf(0.0, float(settings.touch_rate))
	if settings.has("touch_sensitivity"): touch_sensitivity = maxf(0.0, float(settings.touch_sensitivity))
	if settings.has("fov_turn_scaling"): fov_turn_scaling = bool(settings.fov_turn_scaling)
	if settings.has("invert"): invert_y = bool(settings.invert)
	if settings.has("invert_y"): invert_y = bool(settings.invert_y)
	if settings.has("invert_x"): invert_x = bool(settings.invert_x)
	if settings.has("fov"): base_fov = clampf(float(settings.fov), 20.0, 110.0)
	if settings.has("base_fov"): base_fov = clampf(float(settings.base_fov), 20.0, 110.0)
	if settings.has("shake"): shake_scale = float(settings.shake)
	if settings.has("shake_scale"): shake_scale = float(settings.shake_scale)
	if settings.has("sway"): sway_scale = float(settings.sway)
	if settings.has("sway_scale"): sway_scale = float(settings.sway_scale)
	if settings.has("fov_motion"): fov_scale = float(settings.fov_motion)
	if settings.has("fov_changes"): fov_scale = float(settings.fov_changes)
	if settings.has("fov_scale"): fov_scale = float(settings.fov_scale)


func _fov_gain() -> float:
	if not fov_turn_scaling: return 1.0
	var ref := tan(deg_to_rad(clampf(base_fov, 20.0, 110.0) * 0.5))
	if ref < 1e-4: return 1.0
	return clampf(tan(deg_to_rad(clampf(fov, 5.0, 110.0) * 0.5)) / ref, 0.15, 1.5)


func _apply_manual_turn(d_yaw: float, d_pitch: float) -> void:
	if absf(d_yaw) <= 1e-7 and absf(d_pitch) <= 1e-7: return
	if invert_x: d_yaw = -d_yaw
	if invert_y: d_pitch = -d_pitch
	yaw = wrapf(yaw - d_yaw, -PI, PI)
	pitch = clampf(pitch - d_pitch, _cur_tilt_min, _cur_tilt_max)
	_manual_timer = 0.0
	_manual_this_step = true
	_fight_yaw_rate = 0.0


## Turns camera from mouse motion in pixels (`event.relative`).
func turn_mouse(delta_px: Vector2) -> void:
	var scale := mouse_rate * mouse_sensitivity * sensitivity * _fov_gain()
	_apply_manual_turn(delta_px.x * scale, delta_px.y * scale)


## Turns camera from an analogue stick vector (`x` right, `y` down or up matching `Keys.way` when `y_up` is true).
## Uses radial deadzone and quadratic response curve for fine micro-aim plus fast turns.
func turn_stick(axis: Vector2, dt: float, deadzone := -1.0, y_up := false) -> void:
	if dt <= 0.0: return
	var dz := stick_deadzone if deadzone < 0.0 else clampf(deadzone, 0.0, 0.95)
	var mag := axis.length()
	if mag <= dz: return
	var scaled := minf((mag - dz) / maxf(1.0 - dz, 0.01), 1.0)
	var curved := (axis / mag) * (scaled * scaled)
	var gain := stick_sensitivity * sensitivity * _fov_gain() * dt
	var dy := -curved.y if y_up else curved.y
	_apply_manual_turn(curved.x * stick_rate.x * gain, dy * stick_rate.y * gain)


## Turns camera from a touch drag in pixels (`event.relative`).
func turn_touch(delta_px: Vector2) -> void:
	var scale := touch_rate * touch_sensitivity * sensitivity * _fov_gain()
	_apply_manual_turn(delta_px.x * scale, delta_px.y * scale)


## Reads look stick/keys from an `interface/keys.gd` instance (duck-typed, no module preload).
## Respects `keys.stick_deadzone` and optional look settings if present on `keys`.
func turn_from_keys(keys, action_id: String, state: String, dt: float) -> void:
	if keys == null or dt <= 0.0: return
	if "stick_deadzone" in keys:
		stick_deadzone = clampf(float(keys.stick_deadzone), 0.0, 0.95)
	var way: Vector2 = keys.way(action_id, state)
	if way.length_squared() <= 1e-8: return
	# `Keys.way()` already applies `stick_deadzone` with y=+1 up; pass deadzone=0 and y_up=true.
	turn_stick(way, dt, 0.0, true)


## Convenience input handler for mouse motion and touch drag events.
func handle_input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		turn_mouse(event.relative)
		return true
	if event is InputEventScreenDrag:
		turn_touch(event.relative)
		return true
	return false


## Adds short camera shake (0 when `shake_scale == 0`).
func jolt(strength: float) -> void:
	_jolt = maxf(_jolt, maxf(0.0, strength))


## Adds a directional impact tilt/shift away from `from_world` (0 when `shake_scale == 0`).
func knock(from_world: Vector3, strength: float) -> void:
	var away := (transform.basis.inverse() * (transform.origin - from_world))
	away.y = 0.0
	if away.length_squared() > 1e-4:
		var n := away.normalized()
		_knock = Vector2(n.x, n.z) * maxf(0.0, strength)


## Adds a brief impact FOV punch (0 when `fov_scale == 0`).
func punch(strength: float) -> void:
	var s := maxf(0.0, strength)
	_punch = maxf(_punch, s * s)


## Forgets smoothing history so the next `step()` cuts cleanly to the target pose.
func cut() -> void:
	_ready = false
	_cinema_active = false
	_return_active = false
	_handoff_progress = 1.0
	_return_progress = 1.0
	_wall_blocked_time = 0.0
	_jolt = 0.0
	_knock = Vector2.ZERO
	_punch = 0.0
	_fight_yaw_rate = 0.0
	_fight_scan_age = 1.0
	_fight_fov_extra = 0.0
	_fight_dist_extra = 0.0
	_turn_lead = 0.0
	_yaw_rate = 0.0
	_cur_roll = 0.0
	_has_heading = false
	boom.reset()


func reset() -> void:
	cut()


## True when the boom has pulled close behind the subject so the game can hide or shadow-only the body.
func close() -> bool:
	return not _cinema_active and boom.length < _cur_close


## True while handed over to `staging/cinema.gd`.
func in_cinema() -> bool:
	return _cinema_active


## Writes the current transform and FOV onto `camera` (does not overwrite `cinema.camera` after handover).
func apply(camera: Camera3D) -> void:
	if camera == null or not is_instance_valid(camera): return
	if _cinema_active: return
	if camera.is_inside_tree(): camera.global_transform = transform
	else: camera.transform = transform
	camera.fov = fov


## Advances the camera by `dt` seconds given the game's live `state` dictionary.
## A `dt` of 0 recomputes the current pose without advancing timers or springs.
func step(dt: float, state: Dictionary = {}) -> Transform3D:
	var safe_dt := clampf(dt, 0.0, 0.1)
	var who = state.get("subject")
	var subject: Node3D = who as Node3D if is_instance_valid(who) else null
	var subj_pos := _resolve_position(state, subject)
	var subj_eyes := _resolve_eyes(state, subject, subj_pos)
	var vel: Vector3 = state.get("velocity", Vector3.ZERO)
	var plat_vel: Vector3 = state.get("platform_velocity", state.get("deck_velocity", Vector3.ZERO))
	var heading := _resolve_heading(state, subject, vel)
	var has_explicit_turn := state.has("turn_rate")
	var explicit_turn := float(state.get("turn_rate", 0.0))
	var target_slope := float(state.get("slope", 0.0))
	var aspect := clampf(float(state.get("aspect", 16.0 / 9.0)), 0.5, 4.0)
	if state.has("shoulder"):
		set_shoulder(float(state.shoulder))
	if state.has("mode") and _modes.has(str(state.mode)):
		mode = str(state.mode)

	_fill_people_buffers(state, subject, subj_pos)
	_setup_clearance(state)

	# Check `staging/cinema.gd` handover before stepping gameplay springs.
	var cinema = state.get("cinema", null)
	var cinema_playing: bool = cinema != null and is_instance_valid(cinema) and cinema.has_method("playing") and bool(cinema.playing())
	if cinema_playing:
		var c_cam = cinema.get("camera")
		if is_instance_valid(c_cam) and c_cam is Camera3D:
			return _step_cinema(safe_dt, cinema, c_cam, subj_eyes)
	var spec: Dictionary = _modes[mode]
	if _cinema_active:
		_begin_return(subj_eyes)
		# What was smoothed before the scene says nothing now: the player may stand elsewhere, or was never followed.
		_snap_to_mode(spec, subj_pos, subj_eyes, heading, target_slope, state)
		_prev_subject_pos = subj_pos
		_prev_subject_eyes = subj_eyes

	# Teleport check: if the subject jumped across the map, cut cleanly instead of flying through walls.
	# What its speed explains is no jump: a car at 137 km/h covers 6 m in one slow picture.
	if _ready and _prev_subject_pos.distance_to(subj_pos) > teleport_distance + vel.length() * minf(dt, 1.0):
		cut()

	if not _ready:
		_snap_to_mode(spec, subj_pos, subj_eyes, heading, target_slope, state)
		_prev_subject_pos = subj_pos
		_prev_subject_eyes = subj_eyes
		_prev_heading = heading
		_has_heading = true
		_ready = true
		_substep(0.0, spec, subj_pos, subj_eyes, vel, plat_vel, heading, has_explicit_turn, explicit_turn, target_slope, aspect, state)
		_manual_this_step = false
		return transform

	if safe_dt <= 0.0:
		_substep(0.0, spec, subj_pos, subj_eyes, vel, plat_vel, heading, has_explicit_turn, explicit_turn, target_slope, aspect, state)
		_manual_this_step = false
		return transform

	# Sub-step larger frame intervals (e.g. 20 fps) so 20, 60 and 144 Hz end in the same place.
	var steps := maxi(1, ceili(safe_dt / MAX_SUBSTEP))
	var h := safe_dt / float(steps)
	var p0 := _prev_subject_pos
	var e0 := _prev_subject_eyes
	var h0 := _prev_heading if _has_heading else heading
	var dh := angle_difference(h0, heading)
	for s in steps:
		var frac := float(s + 1) / float(steps)
		var sp := p0.lerp(subj_pos, frac)
		var se := e0.lerp(subj_eyes, frac)
		var sh := wrapf(h0 + dh * frac, -PI, PI)
		_substep(h, spec, sp, se, vel, plat_vel, sh, has_explicit_turn, explicit_turn, target_slope, aspect, state)
		_prev_heading = sh
		_has_heading = true
	_prev_subject_pos = subj_pos
	_prev_subject_eyes = subj_eyes
	_prev_heading = heading
	_has_heading = true
	_manual_this_step = false
	return transform


func _snap_to_mode(spec: Dictionary, subj_pos: Vector3, subj_eyes: Vector3, heading: float, target_slope: float, state: Dictionary) -> void:
	var indoor := bool(state.get("indoor", false))
	var want_dist := float(spec.indoor_distance) if indoor else float(spec.distance)
	_cur_dist = want_dist
	_vel_dist = 0.0
	_cur_height = float(spec.height)
	_vel_height = 0.0
	_cur_side = _side_in(spec, state)
	_vel_side = 0.0
	_cur_fov = _target_mode_fov(spec, 0.0, state)
	_vel_fov = 0.0
	_cur_down = float(spec.down)
	_vel_down = 0.0
	_cur_lift = float(spec.eye_lift)
	_vel_lift = 0.0
	var tilt_lim: Vector2 = spec.tilt
	_cur_tilt_min = tilt_lim.x
	_vel_tilt_min = 0.0
	_cur_tilt_max = tilt_lim.y
	_vel_tilt_max = 0.0
	var arm_lim: Vector2 = spec.arm_tilt
	_cur_arm_min = arm_lim.x
	_vel_arm_min = 0.0
	_cur_arm_max = arm_lim.y
	_vel_arm_max = 0.0
	_cur_close = float(spec.close_distance)
	pitch = clampf(pitch, _cur_tilt_min, _cur_tilt_max)
	_focus_y = subj_pos.y + _cur_height
	_focus_vy = 0.0
	_focus_off = Vector3.ZERO
	_focus_voff = Vector3.ZERO
	_slope = target_slope
	_prev_heading = heading
	_has_heading = true
	_yaw_rate = 0.0
	_turn_lead = 0.0
	_fight_fov_extra = 0.0
	_fight_dist_extra = 0.0
	_aim_side_scale = 1.0
	_wall_blocked_time = 0.0
	boom.reset()


func _substep(dt: float, spec: Dictionary, subj_pos: Vector3, subj_eyes: Vector3, vel: Vector3, plat_vel: Vector3,
		heading: float, has_explicit_turn: bool, explicit_turn: float, target_slope: float, aspect: float, state: Dictionary) -> void:
	_time += dt
	if not _manual_this_step:
		_manual_timer += dt
	var manual_free := (not _manual_this_step) and _manual_timer >= manual_hold
	var frame_kind: String = spec.frame
	var omega := maxf(1.0, float(spec.follow))
	var indoor := bool(state.get("indoor", false))

	# Estimate smooth yaw rate for riding/driving turn lead.
	var raw_yaw_rate := explicit_turn if has_explicit_turn else (angle_difference(_prev_heading, heading) / dt if dt > 1e-6 and _has_heading else 0.0)
	if dt > 0.0:
		_yaw_rate = lerpf(_yaw_rate, raw_yaw_rate, 1.0 - exp(-8.0 * dt))
		_slope = lerpf(_slope, target_slope, 1.0 - exp(-3.5 * dt))

	# Relative speed (excluding moving deck velocity so standing on a ferry does not look like sprinting).
	var rel_vel := vel - plat_vel
	var horiz_vel := Vector3(vel.x, 0.0, vel.z)
	var horiz_spd := horiz_vel.length()
	var rel_horiz_spd := Vector3(rel_vel.x, 0.0, rel_vel.z).length()

	# 1. Mode-specific framing goals: focus offset, extra distance, auto-yaw/pitch, shoulder side.
	var want_focus_off := Vector3.ZERO
	var want_dist := float(spec.indoor_distance) if indoor else float(spec.distance)
	var want_side := _side_in(spec, state)
	var want_fov_extra := 0.0
	var want_roll := 0.0

	if frame_kind == "fight":
		want_focus_off = _update_fight(dt, spec, subj_pos, subj_eyes, manual_free, aspect)
		want_dist += _fight_dist_extra
		want_fov_extra += _fight_fov_extra
	else:
		if dt > 0.0:
			var decay := 1.0 - exp(-4.5 * dt)
			_fight_dist_extra = lerpf(_fight_dist_extra, 0.0, decay)
			_fight_fov_extra = lerpf(_fight_fov_extra, 0.0, decay)
			_fight_yaw_rate = 0.0

	if frame_kind == "move":
		var spd_add := minf(float(spec.max_speed_distance), horiz_spd * float(spec.speed_distance))
		want_dist += spd_add
		var want_lead := 0.0
		if horiz_spd > 0.5:
			want_lead = clampf(_yaw_rate * float(spec.turn_lead), -float(spec.max_turn_lead), float(spec.max_turn_lead))
		if dt > 0.0:
			_turn_lead = lerpf(_turn_lead, want_lead, 1.0 - exp(-5.5 * dt))
		var move_dir := Vector3(-sin(heading + _turn_lead), 0.0, -cos(heading + _turn_lead))
		var speed_share := smoothstep(0.3, 3.0, horiz_spd)
		want_focus_off = move_dir * (float(spec.look_ahead) * speed_share)
		want_roll = clampf(-_yaw_rate * float(spec.roll) * 2.5, -0.06, 0.06) * speed_share
		if manual_free and float(spec.auto_yaw) > 0.0 and speed_share > 0.01:
			# Feedforward heading turn rate so steady cornering leads INTO the turn instead of lagging behind it.
			if dt > 0.0:
				yaw = wrapf(yaw + _yaw_rate * speed_share * dt, -PI, PI)
			var desired_yaw := wrapf(heading + _turn_lead, -PI, PI)
			var dyaw := angle_difference(yaw, desired_yaw)
			if dt > 0.0:
				yaw = wrapf(yaw + dyaw * (1.0 - exp(-float(spec.auto_yaw) * speed_share * dt)), -PI, PI)
			var desired_pitch := clampf(_slope * 0.65, _cur_tilt_min, _cur_tilt_max)
			if dt > 0.0:
				pitch = lerpf(pitch, desired_pitch, 1.0 - exp(-2.2 * speed_share * dt))
	else:
		if dt > 0.0:
			_turn_lead = lerpf(_turn_lead, 0.0, 1.0 - exp(-6.0 * dt))

	if frame_kind == "talk":
		want_focus_off = _update_standalone_talk(dt, spec, subj_pos, subj_eyes, state, manual_free)
		want_side = _talk_side

	# 2. Smooth tilt limits, mode distance, height, side, down bias, eye lift, and FOV (C1 continuous).
	var tilt_lim: Vector2 = spec.tilt
	var arm_lim: Vector2 = spec.arm_tilt
	var mode_fov := _target_mode_fov(spec, want_fov_extra, state, horiz_spd if frame_kind == "move" else rel_horiz_spd)
	if dt > 0.0:
		var tilt_omega := minf(omega, 7.0)
		var arm_omega := minf(omega, 5.5)
		var tmin_s := _damp(_cur_tilt_min, _vel_tilt_min, tilt_lim.x, tilt_omega, dt)
		_cur_tilt_min = tmin_s.x
		_vel_tilt_min = tmin_s.y
		var tmax_s := _damp(_cur_tilt_max, _vel_tilt_max, tilt_lim.y, tilt_omega, dt)
		_cur_tilt_max = tmax_s.x
		_vel_tilt_max = tmax_s.y
		var amin_s := _damp(_cur_arm_min, _vel_arm_min, arm_lim.x, arm_omega, dt)
		_cur_arm_min = amin_s.x
		_vel_arm_min = amin_s.y
		var amax_s := _damp(_cur_arm_max, _vel_arm_max, arm_lim.y, arm_omega, dt)
		_cur_arm_max = amax_s.x
		_vel_arm_max = amax_s.y
		_cur_close = lerpf(_cur_close, float(spec.close_distance), 1.0 - exp(-omega * dt))
		var d_s := _damp(_cur_dist, _vel_dist, want_dist, omega, dt)
		_cur_dist = d_s.x
		_vel_dist = d_s.y
		var h_s := _damp(_cur_height, _vel_height, float(spec.height), omega, dt)
		_cur_height = h_s.x
		_vel_height = h_s.y
		var s_s := _damp(_cur_side, _vel_side, want_side, omega, dt)
		_cur_side = s_s.x
		_vel_side = s_s.y
		var f_s := _damp(_cur_fov, _vel_fov, mode_fov, omega, dt)
		_cur_fov = f_s.x
		_vel_fov = f_s.y
		var dn_s := _damp(_cur_down, _vel_down, float(spec.down), omega, dt)
		_cur_down = dn_s.x
		_vel_down = dn_s.y
		var lf_s := _damp(_cur_lift, _vel_lift, float(spec.eye_lift), omega, dt)
		_cur_lift = lf_s.x
		_vel_lift = lf_s.y
	pitch = clampf(pitch, _cur_tilt_min, _cur_tilt_max)

	# 3. Focus point: anchored to subject horizontally (zero moving-deck lag) with smooth vertical stair filtering.
	var eye_offset_y := subj_eyes.y - subj_pos.y
	var target_focus_y := subj_pos.y + _cur_height
	# Honour custom eye height (e.g. crouched, seated, tall/short actor) relative to standard 1.62 m eyes.
	if eye_offset_y > 0.2:
		target_focus_y += (eye_offset_y - 1.62) * 0.65
	if dt > 0.0:
		# Advance with moving deck vertically first so standing on a lift/boat has zero lag or jitter.
		_focus_y += plat_vel.y * dt
		var v_omega := maxf(4.0, float(spec.vertical_follow))
		if bool(state.get("air", false)): v_omega *= 1.35
		var fy := _damp(_focus_y, _focus_vy, target_focus_y, v_omega, dt)
		_focus_y = clampf(fy.x, target_focus_y - 0.55, target_focus_y + 0.55)
		_focus_vy = fy.y
		var f_omega := maxf(4.0, omega * 1.15)
		var ox := _damp(_focus_off.x, _focus_voff.x, want_focus_off.x, f_omega, dt)
		var oy := _damp(_focus_off.y, _focus_voff.y, want_focus_off.y, f_omega, dt)
		var oz := _damp(_focus_off.z, _focus_voff.z, want_focus_off.z, f_omega, dt)
		_focus_off = Vector3(ox.x, oy.x, oz.x)
		_focus_voff = Vector3(ox.y, oy.y, oz.y)
	var focus := Vector3(subj_pos.x, _focus_y, subj_pos.z) + _focus_off

	# 4. Orientation & arm ray.
	var tilt := clampf(pitch - _cur_down, _cur_tilt_min, _cur_tilt_max)
	var arm_tilt := clampf(tilt, _cur_arm_min, _cur_arm_max)
	var turn := Basis(Vector3.UP, yaw)
	var look_basis := turn * Basis(Vector3.RIGHT, tilt)
	var arm_ray := (turn * (Basis(Vector3.RIGHT, arm_tilt) * Vector3.BACK)).normalized()

	# 5. Aiming near-wall check: pull shoulder clear so the aim ray never crosses a near wall.
	var effective_side := _cur_side
	if frame_kind == "aim":
		var target_scale := _aim_shoulder_clearance(focus, arm_ray, turn.x, look_basis, _cur_dist, _cur_side)
		if dt > 0.0:
			var rate := 18.0 if target_scale < _aim_side_scale else 6.0
			_aim_side_scale = lerpf(_aim_side_scale, target_scale, 1.0 - exp(-rate * dt))
		else:
			_aim_side_scale = target_scale
		effective_side = _cur_side * _aim_side_scale
	elif dt > 0.0:
		_aim_side_scale = lerpf(_aim_side_scale, 1.0, 1.0 - exp(-6.0 * dt))

	# 6. Wall, ground, and crowd boom placement.
	var eye := boom.place(_clearance, focus, arm_ray, maxf(0.1, _cur_dist), turn.x, effective_side, dt)
	eye.y += _cur_lift
	# When backed against a wall, rise smoothly to subject's eyes just like `shoulder.gd`.
	if boom.length < _cur_close:
		var lift_t := 1.0 - smoothstep(0.18, _cur_close, boom.length)
		eye.y = lerpf(eye.y, subj_eyes.y, lift_t)

	# 7. Strict safety pass: never inside a wall, a person, or the ground; never a wall between camera and player for long.
	eye = _enforce_clearance(focus, subj_eyes, eye, dt)

	# 8. Subtle comfort-scaled sway (walk bob & lean roll) and impact shake / FOV punch.
	var bob_y := 0.0
	var bob_amp := float(spec.bob) * sway_scale
	if bob_amp > 0.0 and rel_horiz_spd > 0.25 and not bool(state.get("air", false)):
		_bob_phase += dt * clampf(rel_horiz_spd * 3.8, 4.0, 12.0)
		bob_y = sin(_bob_phase) * bob_amp * smoothstep(0.25, 1.5, rel_horiz_spd)
	if dt > 0.0:
		_cur_roll = lerpf(_cur_roll, want_roll * sway_scale, 1.0 - exp(-6.0 * dt))
		_jolt = move_toward(_jolt, 0.0, dt * 4.5)
		_knock *= exp(-7.0 * dt)
		_punch *= exp(-9.0 * dt)
	var final_basis := look_basis
	if absf(_cur_roll) > 1e-5:
		final_basis = final_basis * Basis(Vector3.BACK, _cur_roll)
	var final_pos := eye + Vector3(0.0, bob_y, 0.0)
	var final_fov := _cur_fov

	# Apply impact effects scaled by comfort settings (0.0 disables completely).
	var impact_zoom := minf(_cur_fov * 0.12, 5.5) * _punch * fov_scale
	var eye_fx = state.get("eye_fx", null)
	if eye_fx is Dictionary:
		if eye_fx.has("turn") and shake_scale > 0.0:
			var et: Vector3 = eye_fx.turn * shake_scale
			final_basis = final_basis * Basis.from_euler(et)
		if eye_fx.has("zoom") and fov_scale > 0.0:
			impact_zoom += float(eye_fx.zoom) * fov_scale
	var jolt_xform = state.get("jolt_xform", null)
	if jolt_xform is Transform3D and shake_scale > 0.0:
		var id_xf := Transform3D.IDENTITY.interpolate_with(jolt_xform, shake_scale)
		final_basis = final_basis * id_xf.basis
		final_pos += final_basis * id_xf.origin
	if shake_scale > 0.0:
		if _jolt > 1e-4:
			var n := Vector3(
				sin(_time * 61.0) + 0.5 * sin(_time * 107.0 + 1.0),
				sin(_time * 53.0 + 2.0) + 0.5 * sin(_time * 97.0),
				sin(_time * 43.0 + 3.0)) * (_jolt * 0.012 * shake_scale)
			final_basis = final_basis * Basis.from_euler(n)
		if _knock.length_squared() > 1e-5:
			var kt := Vector3(0.035 * _knock.y, 0.0, -0.06 * _knock.x) * shake_scale
			final_basis = final_basis * Basis.from_euler(kt)
			final_pos += final_basis.x * (0.045 * _knock.x * shake_scale)
	# Re-verify clearance if sway/shake moved position slightly.
	if bob_y != 0.0 or _knock.length_squared() > 1e-5:
		final_pos = _clamp_point_clear(focus, final_pos)

	final_fov = clampf(final_fov - impact_zoom, 10.0, 110.0)
	var gameplay_xf := Transform3D(final_basis.orthonormalized(), final_pos)

	# 9. Smooth take-back from `staging/cinema.gd` via person-safe orbit interpolation.
	if _return_active:
		if dt > 0.0:
			_return_progress = minf(1.0, _return_progress + dt / maxf(0.05, return_seconds))
		var k := smoothstep(0.0, 1.0, _return_progress)
		var pivot := Vector3(subj_pos.x, subj_eyes.y - 0.18, subj_pos.z)
		var blended_pos := _orbit_lerp(_return_from_xf.origin, gameplay_xf.origin, pivot, k, PERSON_RADIUS, _return_orbit_sign)
		blended_pos = _clamp_point_clear(pivot, blended_pos)
		var blended_basis := _return_from_xf.basis.orthonormalized().slerp(gameplay_xf.basis.orthonormalized(), k)
		transform = Transform3D(blended_basis, blended_pos)
		fov = lerpf(_return_from_fov, final_fov, k)
		if _return_progress >= 1.0:
			_return_active = false
	else:
		transform = gameplay_xf
		fov = final_fov

	# 10. Update unobstructed aim ray output (only cast long wall reach while aiming).
	aim_origin = transform.origin
	aim_direction = -transform.basis.z.normalized()
	aim_distance = _clearance.world_reach(aim_origin, aim_direction, 120.0) if frame_kind == "aim" else 0.0


func _target_mode_fov(spec: Dictionary, extra_deg: float, state: Dictionary, speed := 0.0) -> float:
	var delta := float(spec.fov) - DEFAULT_FOV + extra_deg
	var spd_fov := float(spec.speed_fov)
	if spd_fov != 0.0:
		var ref := maxf(0.5, float(spec.speed_ref))
		if bool(state.get("sprinting", false)) and spec.frame == "subject":
			delta += spd_fov
		else:
			delta += spd_fov * smoothstep(0.2, ref, speed)
	var zoom := clampf(float(state.get("aim_zoom", 0.0)), 0.0, 1.0)
	if zoom > 0.0 and float(spec.aim_zoom) > 0.0:
		delta -= float(spec.aim_zoom) * zoom
	return clampf(base_fov + delta * fov_scale, 12.0, 110.0)


func _update_fight(dt: float, spec: Dictionary, subj_pos: Vector3, subj_eyes: Vector3, manual_free: bool, aspect: float) -> Vector3:
	if _opp_count <= 0:
		if dt > 0.0:
			_fight_dist_extra = lerpf(_fight_dist_extra, 0.0, 1.0 - exp(-4.0 * dt))
			_fight_fov_extra = lerpf(_fight_fov_extra, 0.0, 1.0 - exp(-4.0 * dt))
		return Vector3.ZERO

	# Weighted group center between player and opponents (keeping player anchored inside frame).
	var sum := Vector3.ZERO
	var total_w := 0.0
	var primary_dir := Vector3.ZERO
	var max_span := 0.0
	var near_count := 0
	for i in _opp_count:
		var rel := _opp_pos[i] - subj_pos
		rel.y = 0.0
		var d := rel.length()
		if d > 10.0: continue
		near_count += 1
		var w := _opp_weight[i] * (1.0 - smoothstep(5.0, 10.0, d) * 0.65)
		sum += rel.limit_length(4.5) * w
		total_w += w
		max_span = maxf(max_span, d)
		if i == 0 and d > 0.05:
			primary_dir = rel / d
	if total_w <= 1e-5:
		return Vector3.ZERO
	var avg_rel := sum / total_w
	if primary_dir == Vector3.ZERO and avg_rel.length_squared() > 1e-4:
		primary_dir = avg_rel.normalized()

	var focus_off := avg_rel.limit_length(3.4) * (0.42 if near_count == 1 else 0.46)
	var crowd := clampf(float(near_count - 1) * 0.5, 0.0, 1.0)
	var want_dist_extra := float(spec.crowd_distance) * crowd + smoothstep(2.4, 6.0, max_span) * 1.1

	# Score candidate yaw angles around the pair/group for clear silhouette, all foes in front, and wall room.
	if manual_free and float(spec.auto_yaw) > 0.0 and primary_dir != Vector3.ZERO:
		_fight_scan_age += dt
		if _fight_scan_age >= 0.049 or dt <= 0.0:
			_fight_scan_age = 0.0
			var line_yaw := atan2(-primary_dir.x, -primary_dir.z)
			var aside := float(spec.aside)
			var base_cand_a := wrapf(line_yaw + aside, -PI, PI)
			var base_cand_b := wrapf(line_yaw - aside, -PI, PI)
			var prefer_yaw := base_cand_a if absf(angle_difference(yaw, base_cand_a)) <= absf(angle_difference(yaw, base_cand_b)) else base_cand_b
			var focus_est := Vector3(subj_pos.x, subj_pos.y + float(spec.height), subj_pos.z) + focus_off
			var probe_dist := float(spec.distance) + want_dist_extra
			var best_yaw := prefer_yaw
			var best_cost := INF
			var probe_tilt := clampf(-float(spec.down) - float(spec.crowd_pitch) * crowd, -0.75, 0.1)
			for delta_c: float in FIGHT_YAW_CANDIDATES:
				var cand := wrapf(line_yaw + delta_c, -PI, PI)
				var back := Vector3(sin(cand), 0.0, cos(cand))
				var fwd := -back
				var right := Vector3(back.z, 0.0, -back.x)
				# Prefer oblique silhouette so player does not block primary opponent.
				var sep := absf(right.dot(primary_dir))
				var cost := 5.5 * pow(maxf(0.62 - sep, 0.0), 2.0)
				# Stay close to current yaw to avoid swinging around on target switch.
				var travel := absf(angle_difference(yaw, cand))
				cost += travel * 0.45 + travel * travel * 0.25
				# Wall clearance along candidate ray (vital in narrow streets!).
				var ray := (Basis(Vector3.UP, cand) * (Basis(Vector3.RIGHT, probe_tilt) * Vector3.BACK)).normalized()
				var room := _clearance.world_reach(focus_est, ray, probe_dist)
				if room < probe_dist - 0.15:
					var deficit := (probe_dist - room) / maxf(probe_dist, 0.5)
					cost += deficit * deficit * 9.5
				# Keep all nearby opponents in front of the candidate eye, not behind the lens.
				var cand_eye := focus_est + ray * room
				for oi in _opp_count:
					var to_o := _opp_pos[oi] - cand_eye
					to_o.y = 0.0
					var depth_o := to_o.dot(fwd)
					if depth_o < 0.9:
						cost += (0.9 - depth_o) * 3.5
				# Penalize bystanders blocking the view from candidate eye.
				for bi in _bys_count:
					var bp := _bys_pos[bi]
					var closest := Geometry3D.get_closest_point_to_segment(bp, cand_eye, focus_est)
					var bd := bp.distance_to(closest)
					if bd < 0.85:
						cost += (1.0 - bd / 0.85) * 2.4
				if cost < best_cost:
					best_cost = cost
					best_yaw = cand
			_fight_best_yaw = best_yaw
		if dt > 0.0:
			var dy := angle_difference(yaw, _fight_best_yaw)
			var max_spd := float(spec.auto_yaw)
			var want_rate := clampf(dy * 3.8, -max_spd, max_spd)
			_fight_yaw_rate = move_toward(_fight_yaw_rate, want_rate, 14.0 * dt)
			var step_yaw := _fight_yaw_rate * dt
			if absf(step_yaw) > absf(dy) and step_yaw * dy > 0.0: step_yaw = dy
			yaw = wrapf(yaw + step_yaw, -PI, PI)
			var want_pitch := clampf(-float(spec.crowd_pitch) * crowd, _cur_tilt_min, _cur_tilt_max)
			pitch = lerpf(pitch, want_pitch, 1.0 - exp(-2.8 * dt))

	# Project player + opponents in current camera frame to verify everyone fits comfortably.
	var want_fov_extra := 0.0
	if _ready and dt > 0.0:
		var inv := transform.affine_inverse()
		var tan_half_y := tan(deg_to_rad(clampf(_cur_fov, 20.0, 100.0) * 0.5))
		var tan_half_x := tan_half_y * aspect
		var max_edge := 0.0
		var needed_slope := 0.0
		for idx in _opp_count + 1:
			var pt_top := (subj_eyes + Vector3.UP * 0.14) if idx == 0 else (_opp_eye[idx - 1] + Vector3.UP * 0.14)
			var pt_bot := (subj_pos + Vector3.UP * 0.05) if idx == 0 else (_opp_pos[idx - 1] + Vector3.UP * 0.05)
			for k in 2:
				var pt := pt_top if k == 0 else pt_bot
				var rel_c := inv * pt
				if rel_c.z >= -0.35:
					max_edge = maxf(max_edge, 1.25)
					continue
				var depth := -rel_c.z
				var nx := absf(rel_c.x) / (depth * tan_half_x)
				var ny := absf(rel_c.y) / (depth * tan_half_y)
				max_edge = maxf(max_edge, maxf(nx, ny))
				var sx := (absf(rel_c.x) + 0.15) / (depth * aspect * 0.78)
				var sy := (absf(rel_c.y) + 0.12) / (depth * 0.78)
				needed_slope = maxf(needed_slope, maxf(sx, sy))

		if max_edge > 0.78:
			want_dist_extra += clampf((max_edge - 0.78) * 3.2, 0.0, 2.4)
		if needed_slope > 0.0:
			var needed_fov := rad_to_deg(2.0 * atan(needed_slope))
			var base_fight_fov := float(spec.fov)
			if needed_fov > base_fight_fov:
				want_fov_extra = clampf(needed_fov - base_fight_fov, 0.0, 22.0)

	if dt > 0.0:
		var d_rate := 5.5 if want_dist_extra > _fight_dist_extra else 2.2
		_fight_dist_extra = lerpf(_fight_dist_extra, want_dist_extra, 1.0 - exp(-d_rate * dt))
		var f_rate := 5.0 if want_fov_extra > _fight_fov_extra else 1.8
		_fight_fov_extra = lerpf(_fight_fov_extra, want_fov_extra, 1.0 - exp(-f_rate * dt))
	return focus_off


func _update_standalone_talk(dt: float, spec: Dictionary, subj_pos: Vector3, subj_eyes: Vector3, state: Dictionary, manual_free: bool) -> Vector3:
	var spk = state.get("speaker", null)
	if spk == null: return Vector3.ZERO
	var spk_eye := _extract_eye(spk, subj_eyes)
	var to := spk_eye - subj_eyes
	var flat := Vector3(to.x, 0.0, to.z)
	if flat.length_squared() < 0.01: return Vector3.ZERO
	var ahead := flat.normalized()
	var right := ahead.cross(Vector3.UP)
	if manual_free and dt > 0.0:
		var target_yaw := atan2(-ahead.x, -ahead.z)
		var dy := angle_difference(yaw, target_yaw)
		yaw = wrapf(yaw + dy * (1.0 - exp(-float(spec.auto_yaw) * dt)), -PI, PI)
		var target_pitch := clampf(atan2(to.y - 0.14, flat.length()), _cur_tilt_min, _cur_tilt_max)
		pitch = lerpf(pitch, target_pitch, 1.0 - exp(-float(spec.auto_yaw) * dt))
	# Pick the clearest over-shoulder side so neither wall nor bystander blocks the speaker's face.
	var best_side := _talk_side
	var best_score := -INF
	var back_dist := float(spec.distance) * 0.65
	for cand_side: float in TALK_SIDE_PROBES:
		var eye_cand := subj_eyes + right * cand_side - ahead * back_dist
		var sc := 0.0
		if not _clearance.fits(eye_cand): sc -= 10.0
		var to_face := spk_eye - eye_cand
		var face_dist := to_face.length()
		if face_dist > 0.1:
			var clear_len := _clearance.reach(eye_cand, to_face / face_dist, face_dist)
			if clear_len < face_dist - 0.15: sc -= 8.0
		if absf(cand_side - _talk_side) < 0.05: sc += 0.5
		if sc > best_score:
			best_score = sc
			best_side = cand_side
	_talk_side = best_side
	return (spk_eye - subj_eyes).limit_length(2.4) * 0.22


func _aim_shoulder_clearance(focus: Vector3, arm_ray: Vector3, side_axis: Vector3, look_basis: Basis, dist: float, wanted_side: float) -> float:
	if absf(wanted_side) < 0.01 or _clearance.world == null: return 1.0
	var fwd := -look_basis.z.normalized()
	var check_dist := dist + 2.4
	var base_eye := focus + arm_ray * minf(dist, _clearance.world_reach(focus, arm_ray, dist))
	var center_reach := _clearance.world_reach(base_eye, fwd, check_dist)
	# Probe progressively tucked shoulder offsets until the forward aim ray clears any near wall.
	for factor: float in AIM_SIDE_PROBES:
		var off := wanted_side * factor
		var cand := base_eye + side_axis * off
		if not _clearance.world_fits(cand): continue
		var side_span := absf(off)
		if side_span > 0.02:
			var side_reach := _clearance.world_reach(base_eye, side_axis * signf(off), side_span)
			if side_reach < side_span - 0.04: continue
		var aim_r := _clearance.world_reach(cand, fwd, check_dist)
		# Clear if aim ray passes past the player plane cleanly (within 0.25 m of centerline clearance).
		if aim_r >= minf(check_dist - 0.05, center_reach - 0.25):
			return factor
	return 0.0


func _enforce_clearance(focus: Vector3, subj_eyes: Vector3, eye: Vector3, dt: float) -> Vector3:
	var out := eye
	# Ground floor clamp.
	var gy := _clearance._ground_height(out)
	if gy > -1e20:
		out.y = maxf(out.y, gy + ground_clearance)
	# Check line from player focus to camera eye for wall obstruction and penetration.
	var span := out - focus
	var dist := span.length()
	if dist > 0.05:
		var dir := span / dist
		var wall_safe := _clearance.world_reach(focus, dir, dist)
		var wall_between := wall_safe < dist - 0.05
		if wall_between:
			_wall_blocked_time += dt
		else:
			_wall_blocked_time = 0.0
		var eye_inside_wall := not _clearance.world_fits(out)
		if eye_inside_wall or (wall_between and _wall_blocked_time >= wall_grace):
			var keep := maxf(0.05, wall_safe - wall_margin)
			out = focus + dir * keep
			boom.length = minf(boom.length, keep)
	# Enforce zero penetration into any person (bystander or opponent) and keep heads out of lens.
	if (_bys_count > 0 or _opp_count > 0) and not _clearance.fits(out):
		var span2 := out - focus
		var dist2 := span2.length()
		if dist2 > 0.05:
			var dir2 := span2 / dist2
			var safe_all := _clearance.reach(focus, dir2, dist2)
			var keep_all := maxf(0.05, safe_all - wall_margin)
			out = focus + dir2 * keep_all
			boom.length = minf(boom.length, keep_all)
		if not _clearance.fits(out) and _clearance.world_fits(subj_eyes):
			out = subj_eyes
	# Final ground check after pull-in.
	var gy2 := _clearance._ground_height(out)
	if gy2 > -1e20:
		out.y = maxf(out.y, gy2 + ground_clearance)
	return out


func _clamp_point_clear(pivot: Vector3, point: Vector3) -> Vector3:
	var out := point
	var gy := _clearance._ground_height(out)
	if gy > -1e20:
		out.y = maxf(out.y, gy + ground_clearance)
	var span := out - pivot
	var dist := span.length()
	if dist > 0.05:
		var dir := span / dist
		var safe := _clearance.reach(pivot, dir, dist)
		if safe < dist - 0.02 or not _clearance.fits(out):
			out = pivot + dir * maxf(0.05, safe - wall_margin)
	var gy2 := _clearance._ground_height(out)
	if gy2 > -1e20:
		out.y = maxf(out.y, gy2 + ground_clearance)
	return out


func _step_cinema(dt: float, _cinema, c_cam: Camera3D, subj_eyes: Vector3) -> Transform3D:
	var cam_xf: Transform3D = c_cam.global_transform if c_cam.is_inside_tree() else c_cam.transform
	var cam_fov: float = c_cam.fov
	var raw_xf := cam_xf
	var raw_fov := cam_fov
	if not _cinema_active:
		_cinema_active = true
		_return_active = false
		if _ready:
			_handoff_from_xf = transform
			_handoff_from_fov = fov
			_handoff_progress = 0.0
			_handoff_orbit_sign = _pick_orbit_sign(_handoff_from_xf.origin, raw_xf.origin, subj_eyes)
		else:
			_handoff_progress = 1.0
			_ready = true
		_cinema_raw_xf = raw_xf
		_cinema_raw_fov = raw_fov
	else:
		# If cinema was not ticked since our last blend write, keep the cached unblended target.
		if _handoff_progress < 1.0 and cam_xf.is_equal_approx(_cinema_last_xf) and absf(cam_fov - _cinema_last_fov) < 1e-4:
			raw_xf = _cinema_raw_xf
			raw_fov = _cinema_raw_fov
		elif _handoff_progress < 1.0:
			var pos_jump := _cinema_raw_xf.origin.distance_to(raw_xf.origin)
			var ang_jump := _cinema_raw_xf.basis.get_rotation_quaternion().angle_to(raw_xf.basis.get_rotation_quaternion())
			if pos_jump > 0.85 or ang_jump > 0.45:
				_handoff_progress = 1.0
		_cinema_raw_xf = raw_xf
		_cinema_raw_fov = raw_fov

	if _handoff_progress < 1.0:
		if dt > 0.0:
			_handoff_progress = minf(1.0, _handoff_progress + dt / maxf(0.05, handoff_seconds))
		var k := smoothstep(0.0, 1.0, _handoff_progress)
		var pivot := subj_eyes - Vector3(0.0, 0.18, 0.0)
		var pos := _orbit_lerp(_handoff_from_xf.origin, raw_xf.origin, pivot, k, PERSON_RADIUS, _handoff_orbit_sign)
		pos = _clamp_point_clear(pivot, pos)
		var basis := _handoff_from_xf.basis.orthonormalized().slerp(raw_xf.basis.orthonormalized(), k)
		transform = Transform3D(basis, pos)
		fov = lerpf(_handoff_from_fov, raw_fov, k)
		if c_cam.is_inside_tree(): c_cam.global_transform = transform
		else: c_cam.transform = transform
		c_cam.fov = fov
	else:
		transform = raw_xf
		fov = raw_fov

	_cinema_last_xf = transform
	_cinema_last_fov = fov
	aim_origin = transform.origin
	aim_direction = -transform.basis.z.normalized()
	return transform


func _begin_return(subj_eyes: Vector3) -> void:
	_cinema_active = false
	_return_active = true
	_return_progress = 0.0
	_return_from_xf = _cinema_last_xf
	_return_from_fov = _cinema_last_fov
	var back_est := subj_eyes + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, _cur_dist)
	_return_orbit_sign = _pick_orbit_sign(_return_from_xf.origin, back_est, subj_eyes)
	boom.reset()


func _pick_orbit_sign(from_pos: Vector3, to_pos: Vector3, pivot: Vector3) -> float:
	var mid_pos := _orbit_lerp(from_pos, to_pos, pivot, 0.5, PERSON_RADIUS, 1.0)
	var mid_neg := _orbit_lerp(from_pos, to_pos, pivot, 0.5, PERSON_RADIUS, -1.0)
	var d_pos := mid_pos - pivot
	var d_neg := mid_neg - pivot
	var l_pos := d_pos.length()
	var l_neg := d_neg.length()
	var r_pos := _clearance.world_reach(pivot, d_pos / maxf(l_pos, 1e-4), l_pos) if l_pos > 0.05 else 0.0
	var r_neg := _clearance.world_reach(pivot, d_neg / maxf(l_neg, 1e-4), l_neg) if l_neg > 0.05 else 0.0
	return -1.0 if r_neg > r_pos + 0.1 else 1.0


## Interpolates from `from_pos` to `to_pos` in cylindrical coordinates around `pivot` so
## front-to-back transitions arc cleanly around the subject instead of passing through them.
static func _orbit_lerp(from_pos: Vector3, to_pos: Vector3, pivot: Vector3, t: float, keep_clear: float, preferred_sign := 1.0) -> Vector3:
	var a := from_pos - pivot
	var b := to_pos - pivot
	var ra := Vector2(a.x, a.z).length()
	var rb := Vector2(b.x, b.z).length()
	if ra > 0.05 and rb > 0.05:
		var ang_a := atan2(a.x, a.z)
		var ang_b := atan2(b.x, b.z)
		var d_ang := angle_difference(ang_a, ang_b)
		if absf(absf(d_ang) - PI) < 0.08:
			d_ang = PI * (1.0 if preferred_sign >= 0.0 else -1.0)
		var ang := ang_a + d_ang * t
		var r := lerpf(ra, rb, t)
		if keep_clear > 0.0 and minf(ra, rb) >= keep_clear * 0.5:
			r = maxf(r, minf(keep_clear, maxf(ra, rb)))
		return pivot + Vector3(sin(ang) * r, lerpf(a.y, b.y, t), cos(ang) * r)
	return from_pos.lerp(to_pos, t)


## Closed-form critically damped spring step returning Vector2(new_value, new_velocity).
static func _damp(value: float, rate: float, goal: float, omega: float, dt: float) -> Vector2:
	var x := value - goal
	var push := (rate + omega * x) * dt
	var fade := exp(-omega * dt)
	return Vector2(goal + (x + push) * fade, (rate - omega * push) * fade)


func _setup_clearance(state: Dictionary) -> void:
	_clearance.world = state.get("clear", null)
	var ga = state.get("ground_at", Callable())
	_clearance.ground_at = ga if ga is Callable else Callable()
	_clearance.ground_y = float(state.get("ground_y", -INF))
	_clearance.ground_margin = ground_clearance
	_clearance.bys_pos = _bys_pos
	_clearance.bys_eye = _bys_eye
	_clearance.bys_rad = _bys_rad
	_clearance.bys_count = _bys_count
	_clearance.opp_pos = _opp_pos
	_clearance.opp_eye = _opp_eye
	_clearance.opp_count = _opp_count
	_clearance.head_clear = head_clearance
	_clearance.opp_body_radius = bystander_radius


func _fill_people_buffers(state: Dictionary, subject: Node3D, subj_pos: Vector3) -> void:
	_opp_count = 0
	var primary = state.get("target", null)
	if primary != null:
		_push_opponent(primary, 1.5, subject, subj_pos)
	var opps = state.get("opponents", null)
	if opps is Array:
		for i in opps.size():
			var item = opps[i]
			if item == null or is_same(item, primary): continue
			_push_opponent(item, 1.4 if (_opp_count == 0 and i == 0) else 1.0, subject, subj_pos)
	var threats = state.get("threats", null)
	if threats is Array:
		for item in threats:
			if item == null: continue
			_push_opponent(item, 1.5, subject, subj_pos)

	_bys_count = 0
	var bys = state.get("bystanders", null)
	if bys is Array:
		for item in bys:
			if item == null: continue
			if subject != null and is_same(item, subject): continue
			var p := _extract_pos(item)
			if not p.is_finite() or p.distance_squared_to(subj_pos) < 0.04: continue
			var e := _extract_eye(item, p + Vector3.UP * 1.58)
			var r := float(item.get("radius", bystander_radius)) if item is Dictionary else bystander_radius
			if _bys_count >= _bys_pos.size():
				var cap := maxi(8, _bys_pos.size() * 2)
				_bys_pos.resize(cap)
				_bys_eye.resize(cap)
				_bys_rad.resize(cap)
			_bys_pos[_bys_count] = p
			_bys_eye[_bys_count] = e
			_bys_rad[_bys_count] = r
			_bys_count += 1


func _push_opponent(item, weight: float, subject: Node3D, subj_pos: Vector3) -> void:
	if subject != null and is_same(item, subject): return
	var p := _extract_pos(item)
	if not p.is_finite() or p.distance_squared_to(subj_pos) < 0.04: return
	var e := _extract_eye(item, p + Vector3.UP * 1.58)
	var w := weight
	if item is Dictionary and bool(item.get("threat", false)): w *= 1.35
	if _opp_count >= _opp_pos.size():
		var cap := maxi(8, _opp_pos.size() * 2)
		_opp_pos.resize(cap)
		_opp_eye.resize(cap)
		_opp_weight.resize(cap)
	_opp_pos[_opp_count] = p
	_opp_eye[_opp_count] = e
	_opp_weight[_opp_count] = w
	_opp_count += 1


static func _resolve_position(state: Dictionary, subject: Node3D) -> Vector3:
	if state.has("position"): return state.position
	if subject != null and is_instance_valid(subject):
		return subject.global_position if subject.is_inside_tree() else subject.position
	return Vector3.ZERO


static func _resolve_eyes(state: Dictionary, subject: Node3D, pos: Vector3) -> Vector3:
	if state.has("eyes"): return state.eyes
	if subject != null and is_instance_valid(subject):
		if subject.has_method("eyes"):
			var got = subject.eyes()
			if got is Vector3: return got
		elif subject.has_method("eye"):
			var got = subject.eye()
			if got is Vector3: return got
	return pos + Vector3.UP * float(state.get("eye_height", 1.62))


static func _resolve_heading(state: Dictionary, subject: Node3D, vel: Vector3) -> float:
	if state.has("heading"): return float(state.heading)
	if subject != null and is_instance_valid(subject):
		var b: Basis = subject.global_basis if subject.is_inside_tree() else subject.basis
		var fwd := -b.z
		fwd.y = 0.0
		if fwd.length_squared() > 1e-4:
			return atan2(-fwd.x, -fwd.z)
	if vel.x * vel.x + vel.z * vel.z > 0.25:
		return atan2(-vel.x, -vel.z)
	return 0.0


static func _extract_pos(item) -> Vector3:
	if item is Vector3: return item
	if item is Node3D:
		if not is_instance_valid(item): return Vector3.INF
		return item.global_position if item.is_inside_tree() else item.position
	if item is Dictionary:
		if item.has("at"): return item.at
		if item.has("position"): return item.position
	return Vector3.INF


static func _extract_eye(item, fallback: Vector3) -> Vector3:
	if item is Vector3: return item + Vector3.UP * 1.58
	if item is Node3D:
		if not is_instance_valid(item): return fallback
		if item.has_method("eyes"):
			var got = item.eyes()
			if got is Vector3: return got
		elif item.has_method("eye"):
			var got = item.eye()
			if got is Vector3: return got
		var p: Vector3 = item.global_position if item.is_inside_tree() else item.position
		return p + Vector3.UP * 1.58
	if item is Dictionary:
		if item.has("eye"): return item.eye
		if item.has("eyes"): return item.eyes
		if item.has("at"): return item.at + Vector3.UP * float(item.get("eye_height", 1.58))
	return fallback

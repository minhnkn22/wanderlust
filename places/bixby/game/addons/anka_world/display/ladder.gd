extends Node
## Opt-in adaptive quality ladder for phones and slower devices.
## Off by default (`enabled = false`): nothing runs or changes Engine settings until a game asks for it.
##
## Steps down cheapest-for-the-eye first (resolution -> shadows -> crowd & far animation -> distant
## LOD & draw distance), probes whether pixels or geometry is the bottleneck, plunges quickly on
## < 20 FPS emergencies, breaks hold on >= 15% degradation, drops to steady 30 FPS when 60 cannot
## hold (retrying 60 later), watches for thermal drift over ~45 s, optionally persists steady state
## to a ConfigFile (`persist_path`), and optionally publishes status to `window.atumPace` on the web.
##
## Wire game-specific hooks via callbacks or signals; no game names or scene assumptions live here:
##   var ladder := preload("res://addons/anka_world/display/ladder.gd").new()
##   ladder.enabled = true
##   ladder.is_busy = func(): return in_combat
##   ladder.on_apply = func(s): world.set_adaptive(s.row.shadow, s.row.lod, s.row.dist, s.row.lamps)
##   ladder.on_scale = func(scale): get_viewport().scaling_3d_scale = scale

const SLOW := 1.0 / 45.0
const FAST := 1.0 / 56.0
const SEVERE := 1.0 / 36.0
const EMERGENCY := 1.0 / 20.0
const CRITICAL := 1.0 / 16.5
const SLOW_30 := 1.0 / 26.0
const FAST_30 := 1.0 / 28.0
## Seconds and frames per window, and settling pause after a change.
const WINDOW := 1.0
const MIN_FRAMES := 8
const EMERGENCY_WINDOW := 0.45
const EMERGENCY_FRAMES := 6
const SETTLE := 0.35
const LEAST := 0.55
## Less frame time counts as real help only past this ratio.
const HELPS := 0.93
## Break hold immediately when frames get >= 15% slower than when hold began.
const HOLD_BREAK := 1.15
## Thermal drift: >= 20% slower after >= 45 s at the same level.
const HEAT_WINDOW := 45.0
const HEAT_RATIO := 1.20
const SAVE_HOLD := 20.0

## Default seven-rung ladder, cheapest-for-the-eye first.
## Rung 6 is an emergency rung for < 20 FPS (shadows off, tightest crowd/LOD).
const DEFAULT_LADDER := [
	{"scale": 1.00, "shadow": 1.00, "lod": 1.00, "dist": 1.00, "crowd": 24, "anim": 1, "lamps": 12},
	{"scale": 0.86, "shadow": 1.00, "lod": 1.00, "dist": 1.00, "crowd": 24, "anim": 1, "lamps": 12},
	{"scale": 0.74, "shadow": 0.72, "lod": 0.92, "dist": 0.90, "crowd": 20, "anim": 1, "lamps": 10},
	{"scale": 0.68, "shadow": 0.54, "lod": 0.82, "dist": 0.78, "crowd": 15, "anim": 2, "lamps": 8},
	{"scale": 0.64, "shadow": 0.42, "lod": 0.72, "dist": 0.66, "crowd": 12, "anim": 2, "lamps": 8},
	{"scale": 0.60, "shadow": 0.30, "lod": 0.62, "dist": 0.55, "crowd": 10, "anim": 3, "lamps": 6},
	{"scale": 0.55, "shadow": 0.00, "lod": 0.46, "dist": 0.42, "crowd": 6,  "anim": 4, "lamps": 4},
]

signal changed(state: Dictionary)
signal scale_applied(share: float)

## Off until the game opts in.
var enabled := false
## Active ladder table (each entry must contain "scale"; other keys are passed straight to `on_apply`).
var ladder: Array = DEFAULT_LADDER.duplicate(true)
## Optional lower clamp for `share` (defaults to LEAST).
var least_scale := LEAST
## When true (and not headless), adjust Engine.max_fps (30 when goal == 30, 0 otherwise).
var manage_engine := false
## When true alongside manage_engine, also step physics TPS (30/base) and max_physics_steps_per_frame (1 or 2).
var manage_physics := false
var base_physics_tps := 60
## Optional ConfigFile path (e.g. "user://pace.cfg") for remembering steady state; empty disables persistence.
var persist_path := ""
## Opt-in web telemetry/pinning (`window.atumPace` and `window.atumPacePin`).
var web_publish := false
## Optional callbacks supplied by the game.
var is_busy := Callable()
var is_paused := Callable()
var effective_scale := Callable()
var on_apply := Callable()
var on_scale := Callable()

## Current adaptive state.
var level := 0
var detail := 0
var share := 1.0
var goal := 60
## Detected bottleneck: "auto", "pixels", "geometry", or "locked30".
var bound := "auto"
## True while a resolution change is deferred until `is_busy` clears.
var pending_scale := false

var _applied_share := 1.0
var _probe_applied := true
var _spent := 0.0
var _seen := 0
var _wait := 2.5
var _from_level := 0
var _from_detail := 0
var _from_share := 1.0
var _was := 0.0
var _before := 0.0
var _sure := false
var _probing := ""
var _floor_slow := 0
var _rise := 20.0
var _rise_next := 20.0
var _raised := false
var _hold := 0.0
var _hold_mean := 0.0
var _hold_next := 60.0
var _retry_60 := 0.0
var _retry_60_next := 120.0
var _trying_60 := false
var _retry_from_level := 0
var _retry_from_detail := 0
var _retry_from_share := 1.0
var _heat_time := 0.0
var _cool_mean := 0.0
var _steady_time := 0.0
var _saved_sig := ""
var _last := 0
var _web_clock := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last = Time.get_ticks_usec()
	if enabled:
		if not persist_path.is_empty(): load_remembered(persist_path)
		apply(true)
		_publish_web()


func _process(dt: float) -> void:
	var now := Time.get_ticks_usec()
	var took := (now - _last) / 1e6
	_last = now
	if not enabled:
		if level != 0 or detail != 0 or share < 0.999 or goal != 60:
			arrived(false)
		_rest()
		return
	if web_publish:
		_web_clock += dt
		if _web_clock >= 2.0:
			_web_clock = 0.0
			_publish_web()
	# Apply any deferred scale change once the busy moment (e.g. combat) ends.
	if pending_scale and not _busy():
		pending_scale = false
		_applied_share = share
		_emit_scale(share)
		_publish_web()
	if _paused() or Engine.time_scale < 0.99:
		_rest()
		return
	if frame(took):
		apply(false)
		_publish_web()


func _busy() -> bool:
	return is_busy.is_valid() and bool(is_busy.call())


func _paused() -> bool:
	return is_paused.is_valid() and bool(is_paused.call())


func _last_index() -> int:
	return maxi(0, ladder.size() - 1)


func _row_scale(idx: int) -> float:
	if ladder.is_empty(): return 1.0
	return float(ladder[clampi(idx, 0, _last_index())].get("scale", 1.0))


func current_state() -> Dictionary:
	var row: Dictionary = ladder[clampi(detail, 0, _last_index())] if not ladder.is_empty() else {"scale": share}
	return {
		"level": level,
		"detail": detail,
		"share": share,
		"applied_share": _applied_share,
		"goal": goal,
		"bound": bound,
		"pending_scale": pending_scale,
		"row": row,
	}


func status_text() -> String:
	var eff: float = float(effective_scale.call()) if effective_scale.is_valid() else _applied_share
	return "level=%d scale=%.2f goal=%d" % [level, eff, goal]


## Pin to a fixed rung (e.g. for deterministic per-rung benchmarks).
func pin(rung: int) -> void:
	var p := clampi(rung, 0, _last_index())
	var want_goal := 60 if p == 0 else 30
	if level != p or detail != p or goal != want_goal:
		goal = want_goal
		_set_state(p, p, _row_scale(p))
		apply(true)


func _publish_web() -> void:
	if not web_publish or not OS.has_feature("web"): return
	var win := JavaScriptBridge.get_interface("window")
	if win == null: return
	var p: Variant = win.atumPacePin
	if typeof(p) == TYPE_INT or typeof(p) == TYPE_FLOAT:
		pin(int(p))
	win.atumPace = status_text()


func _rest() -> void:
	_wait = maxf(_wait, SETTLE)
	_spent = 0.0
	_seen = 0
	_before = 0.0
	_sure = false
	_probing = ""
	_probe_applied = true


## A new place, or another manual quality choice, starts clean.
func arrived(keep_remembered := false) -> void:
	level = 0
	detail = 0
	share = 1.0
	goal = 60
	bound = "auto"
	pending_scale = false
	_applied_share = 1.0
	_probe_applied = true
	_rise = 20.0
	_rise_next = 20.0
	_raised = false
	_hold = 0.0
	_hold_mean = 0.0
	_hold_next = 60.0
	_retry_60 = 0.0
	_retry_60_next = 120.0
	_trying_60 = false
	_retry_from_level = 0
	_retry_from_detail = 0
	_retry_from_share = 1.0
	_floor_slow = 0
	_heat_time = 0.0
	_cool_mean = 0.0
	_steady_time = 0.0
	_rest()
	_wait = 2.5
	if keep_remembered and enabled and not persist_path.is_empty():
		load_remembered(persist_path)
	apply(true)
	_publish_web()


func reset_saved(path := "") -> void:
	var target := path if not path.is_empty() else persist_path
	_saved_sig = ""
	if not target.is_empty() and FileAccess.file_exists(target):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(target))


func save_remembered(path := "") -> bool:
	var target := path if not path.is_empty() else persist_path
	if target.is_empty(): return false
	var sig := "%d:%d:%.2f:%d" % [level, detail, share, goal]
	if sig == _saved_sig: return true
	var cfg := ConfigFile.new()
	cfg.set_value("pace", "level", level)
	cfg.set_value("pace", "detail", detail)
	cfg.set_value("pace", "share", share)
	cfg.set_value("pace", "goal", goal)
	cfg.set_value("pace", "bound", bound)
	if cfg.save(target) == OK:
		_saved_sig = sig
		return true
	return false


func load_remembered(path := "") -> bool:
	var target := path if not path.is_empty() else persist_path
	if target.is_empty(): return false
	var cfg := ConfigFile.new()
	if cfg.load(target) != OK: return false
	var last := _last_index()
	level = clampi(int(cfg.get_value("pace", "level", 0)), 0, last)
	detail = clampi(int(cfg.get_value("pace", "detail", level)), 0, last)
	share = clampf(float(cfg.get_value("pace", "share", _row_scale(level))), least_scale, 1.0)
	goal = 30 if int(cfg.get_value("pace", "goal", 60)) == 30 else 60
	bound = str(cfg.get_value("pace", "bound", "auto"))
	if goal == 30: _retry_60 = _retry_60_next
	_saved_sig = "%d:%d:%.2f:%d" % [level, detail, share, goal]
	return true


func _emit_scale(val: float) -> void:
	if on_scale.is_valid(): on_scale.call(val)
	scale_applied.emit(val)


## Applies current ladder values without reallocating renderbuffers while `is_busy` is true.
func apply(allow_scale_now := false) -> void:
	if manage_engine and DisplayServer.get_name() != "headless":
		var cap_30: bool = goal == 30 and enabled
		Engine.max_fps = 30 if cap_30 else 0
		if manage_physics:
			Engine.physics_ticks_per_second = 30 if cap_30 else base_physics_tps
			Engine.max_physics_steps_per_frame = 1 if (cap_30 and detail >= _last_index()) else 2
	if allow_scale_now or not _busy():
		pending_scale = false
		if allow_scale_now or not is_equal_approx(share, _applied_share):
			_applied_share = share
			_emit_scale(share)
	elif not is_equal_approx(share, _applied_share):
		pending_scale = true
		if _probing == "pixels":
			_probe_applied = false
	else:
		pending_scale = false
	var st := current_state()
	if on_apply.is_valid(): on_apply.call(st)
	changed.emit(st)


## Advance the state machine by one frame duration (seconds).
## True when level, detail, share or goal changed.
func frame(took: float) -> bool:
	# A long gap is a hidden tab or a load, not a slow picture.
	if took > 0.25: return false
	if _wait > 0.0:
		_wait -= took
		return false
	_seen += 1
	_spent += took
	var cur_mean := _spent / _seen
	var emergency_ready := _seen >= EMERGENCY_FRAMES and _spent >= EMERGENCY_WINDOW and cur_mean >= EMERGENCY
	var normal_ready := _spent >= WINDOW and _seen >= MIN_FRAMES
	if not emergency_ready and not normal_ready: return false
	var mean := cur_mean
	var long := _spent
	_seen = 0
	_spent = 0.0
	_hold = maxf(0.0, _hold - long)
	if _hold <= 0.0: _hold_mean = 0.0

	var old_level := level
	var old_detail := detail
	var old_share := share
	var old_goal := goal

	var slow_cut := SLOW if goal == 60 else SLOW_30
	if mean > slow_cut:
		_slow(mean)
	else:
		_well(mean, long)

	var did_change := level != old_level or detail != old_detail or not is_equal_approx(share, old_share) or goal != old_goal
	if did_change:
		_wait = SETTLE
		_heat_time = 0.0
		_cool_mean = 0.0
		_steady_time = 0.0
		return true

	# Remember a level once it holds steady for SAVE_HOLD seconds.
	_steady_time += long
	if not persist_path.is_empty() and _steady_time >= SAVE_HOLD:
		save_remembered(persist_path)
	return false


func _set_state(new_level: int, new_detail: int, new_share: float) -> void:
	var last := _last_index()
	level = clampi(new_level, 0, last)
	detail = clampi(new_detail, 0, last)
	share = clampf(new_share, least_scale, 1.0)


func _slow(mean: float) -> void:
	_rise = _rise_next
	_heat_time = 0.0
	_cool_mean = 0.0

	# Break hold immediately whenever frames degrade >= 15% from when hold began
	# or whenever frame rate drops below 20 FPS (emergency).
	if _hold > 0.0:
		if mean >= EMERGENCY or (_hold_mean > 0.0 and mean >= _hold_mean * HOLD_BREAK):
			_hold = 0.0
			_hold_mean = 0.0
			_hold_next = 60.0
			_sure = true

	# Emergency fast-path (< 20 FPS): never wait or hold; drop straight to 30 FPS
	# and plunge to the emergency rung within ~1-3 s.
	if mean >= EMERGENCY:
		_probing = ""
		_probe_applied = true
		_before = 0.0
		_sure = false
		_raised = false
		_trying_60 = false
		_hold = 0.0
		_hold_mean = 0.0
		goal = 30
		_retry_60 = _retry_60_next
		var last := _last_index()
		if mean >= CRITICAL:
			_set_state(last, last, _row_scale(last))
		else:
			var nd := mini(last, maxi(detail + 2, 4))
			var nl := mini(last, maxi(level + 2, nd))
			_set_state(nl, nd, minf(share, _row_scale(nl)))
		return

	if _trying_60:
		_trying_60 = false
		goal = 30
		_retry_60_next = minf(_retry_60_next * 2.0, 600.0)
		_retry_60 = _retry_60_next
		_set_state(_retry_from_level, _retry_from_detail, _retry_from_share)
		_before = 0.0
		_probing = ""
		_probe_applied = true
		_floor_slow = 0
		return

	if _raised:
		_raised = false
		_rise_next = minf(_rise_next * 2.0, 600.0)
		_rise = _rise_next
		_step_down_one()
		_before = 0.0
		_probing = ""
		_probe_applied = true
		return

	# Evaluate an active probe to determine whether pixels or geometry is slow.
	if _probing == "pixels" and _before > 0.0:
		# Never judge a pixel probe whose scale change was deferred by `is_busy`.
		if not _probe_applied or pending_scale:
			_probing = "geometry"
			_probe_applied = true
			_before = mean
			var nd := mini(_last_index(), maxi(3, detail + 3))
			_set_state(nd, nd, _from_share)
			return
		if mean <= _before * HELPS:
			bound = "pixels"
			_probing = ""
			_before = mean
			_step_down_one()
			return
		# Fewer pixels did NOT help: restore resolution and probe geometry.
		_probing = "geometry"
		_probe_applied = true
		_before = mean
		var nd := mini(_last_index(), maxi(3, detail + 3))
		_set_state(nd, nd, _from_share)
		return

	if _probing == "geometry" and _before > 0.0:
		if mean <= _before * HELPS:
			bound = "geometry"
			_probing = ""
			_before = mean
			if detail < _last_index():
				var nd := detail + 1
				_set_state(nd, nd, share)
			return
		_probing = ""
		_probe_applied = true
		_before = 0.0
		_sure = false
		if mean <= 0.0385 and goal == 60:
			# Hovering around 30 Hz regardless of cuts (display / Low Power Mode).
			bound = "locked30"
			goal = 30
			_retry_60 = _retry_60_next
			_set_state(_from_level, _from_detail, _from_share)
			_hold = _hold_next
			_hold_mean = mean
			_hold_next = minf(_hold_next * 2.0, 900.0)
			return
		if goal == 60:
			_drop_to_30()
			return
		_step_down_one()
		return

	if _hold > 0.0: return

	if _at_bottom():
		_floor_slow += 1
		if goal == 60 and _floor_slow >= 2:
			_drop_to_30()
		return
	_floor_slow = 0

	if _before <= 0.0:
		if not _sure and mean < SEVERE:
			_sure = true
			return
		_sure = false
		_from_level = level
		_from_detail = detail
		_from_share = share
		_was = mean
		_before = mean
		if goal == 30:
			_step_down_one()
		elif _busy():
			# Resolution changes are deferred while busy; probe geometry first.
			_probing = "geometry"
			_probe_applied = true
			var nd := mini(_last_index(), maxi(3, detail + 3))
			_set_state(nd, nd, share)
		elif bound == "geometry" and detail < _last_index():
			var nd := detail + 1
			_set_state(nd, nd, share)
		elif level == 0 and detail == 0 and share >= 0.99:
			_probing = "pixels"
			_probe_applied = true
			_set_state(1, 0, _row_scale(1))
		else:
			_step_down_one()
		return

	if mean > _before * HELPS:
		if goal == 30:
			_before = mean
			_step_down_one()
			return
		if bound != "geometry" and detail < _last_index():
			bound = "geometry"
			_probing = "geometry"
			_probe_applied = true
			_before = mean
			var nd := mini(_last_index(), maxi(detail + 1, 3))
			_set_state(nd, nd, share)
			return
		if goal == 60 and mean > 0.0385:
			_drop_to_30()
			return
		_before = 0.0
		_hold = _hold_next
		_hold_mean = mean
		_hold_next = minf(_hold_next * 2.0, 900.0)
		return

	_before = mean
	_step_down_one()


func _well(mean: float, long: float) -> void:
	if _probing != "" and _probe_applied:
		bound = _probing
	_before = 0.0
	_sure = false
	_probing = ""
	_probe_applied = true
	_raised = false
	_floor_slow = 0
	if _trying_60:
		_trying_60 = false
		_retry_60_next = 120.0

	# Heat watch: detect gradual thermal slide over ~45 s at the same level.
	_heat_time += long
	if _heat_time >= 10.0:
		if _cool_mean <= 0.0:
			_cool_mean = mean
		elif mean < _cool_mean:
			_cool_mean = mean
	var warm_floor := (1.0 / 52.0) if goal == 60 else (1.0 / 28.0)
	if _heat_time >= HEAT_WINDOW and _cool_mean > 0.0 and mean >= _cool_mean * HEAT_RATIO and mean > warm_floor:
		_heat_time = 0.0
		_cool_mean = 0.0
		_rise = maxf(_rise, 120.0)
		if _at_bottom():
			if goal == 60: _drop_to_30()
		else:
			_step_down_one()
		return

	if goal == 30:
		if mean <= FAST_30:
			_retry_60 -= long
			if _retry_60 <= 0.0:
				_retry_from_level = level
				_retry_from_detail = detail
				_retry_from_share = share
				goal = 60
				_trying_60 = true
				if bound != "locked30":
					var target := maxi(level, mini(4, _last_index()))
					_set_state(target, target, _row_scale(target))
				return
			if level > 0 or detail > 0 or share < 0.999:
				_rise -= long
				if _rise <= 0.0:
					_rise = _rise_next
					_raised = true
					_step_up_one()
		return

	if mean >= FAST or (level == 0 and detail == 0 and share >= 0.999):
		return
	_rise -= long
	if _rise > 0.0: return
	_rise = _rise_next
	_raised = true
	_step_up_one()


func _at_bottom() -> bool:
	var last := _last_index()
	if bound == "geometry": return detail >= last
	return level >= last and detail >= last and share <= least_scale + 0.001


func _drop_to_30() -> void:
	goal = 30
	_retry_60 = _retry_60_next
	_floor_slow = 0
	_probing = ""
	_probe_applied = true
	_before = 0.0
	_sure = false
	var last := _last_index()
	var target := mini(level, 3) if level >= 4 else mini(last, maxi(level + 1, 2))
	var target_detail := mini(detail, 3) if detail >= 4 else mini(last, maxi(detail + 1, 2))
	var target_share := share if (bound == "geometry" or _busy()) else _row_scale(target)
	_set_state(target, target_detail, target_share)


func _step_down_one() -> void:
	var last := _last_index()
	if bound == "geometry" or _busy():
		var nd := mini(last, detail + 1)
		var nl := maxi(level, nd)
		var ns := share if (bound == "geometry" or _busy()) else minf(share, _row_scale(nl))
		_set_state(nl, nd, ns)
		return
	var nl := mini(last, level + 1)
	_set_state(nl, maxi(detail, nl if nl >= 2 else detail), minf(share, _row_scale(nl)))


func _step_up_one() -> void:
	if bound == "geometry" and detail > 0:
		var nd := detail - 1
		var nl := nd if nd >= 2 else 0
		_set_state(nl, nd, share)
		return
	var nl := maxi(0, level - 1)
	_set_state(nl, mini(detail, nl), _row_scale(nl))

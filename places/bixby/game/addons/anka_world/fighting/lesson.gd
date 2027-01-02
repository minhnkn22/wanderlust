extends RefCounted
## Data-driven sparring & move-teaching drill over Host.
## Drives one sparring partner without dealing damage and tracks timed slips,
## deflections, blocks, grabs, disarms, or specific target forms.

signal cue(kind: String, info: Dictionary)
signal progress(passed: int, required: int)
signal completed(won: bool)

const FLAT := Vector3(1, 0, 1)

var host
var spec := {}
var partner: Node3D
var active := false
var passed := 0
var required := 1
var _next_at := 0.0
var _contact_at := INF
var _swung := false
var _current_clip := ""
var _current_red := false
var _deflected := false
var _performed := false
var _history_start := 0
var _prev_ai := true
var _prev_sparring := false


func start(owner_host, config: Dictionary) -> bool:
	stop(false)
	host = owner_host
	spec = config.duplicate(true)
	if not spec.has("kind"): spec.kind = spec.get("drill", "form")
	if not spec.has("target_form"): spec.target_form = spec.get("target", "")
	if spec.kind not in ["form", "slip", "counter", "block", "mixed", "grab", "disarm"]: return false
	if spec.kind == "form" and str(spec.target_form).is_empty(): return false
	partner = spec.get("partner")
	if not is_instance_valid(partner) and host.rivals.size() > 0:
		partner = host.rivals[0]
	if not is_instance_valid(partner):
		return false
	required = maxi(1, int(spec.get("required", spec.get("need", 1))))
	passed = 0
	_prev_ai = host.ai
	_prev_sparring = host.sparring
	host.ai = false
	host.sparring = bool(spec.get("sparring", true))
	if spec.has("style"):
		host.set_style(str(spec.style))
	if spec.has("teach") and spec.teach is Array:
		for id in spec.teach:
			host.learn(str(id))
	_history_start = host.history.size()
	_next_at = host.now() + float(spec.get("lead_in_s", 0.5))
	_contact_at = INF
	_swung = false
	_performed = false
	active = true
	host.grab.disarmed.connect(_disarmed)
	host.grab.grabbed.connect(_grabbed)
	host.prompt_changed.connect(_prompt)
	return true


func stop(emit_done := false, won := false) -> void:
	if not active: return
	active = false
	if is_instance_valid(host):
		host.grab.disarmed.disconnect(_disarmed)
		host.grab.grabbed.disconnect(_grabbed)
		host.prompt_changed.disconnect(_prompt)
		host.ai = _prev_ai
		host.sparring = _prev_sparring
		host.fight.cancel_threat()
	if emit_done:
		completed.emit(won)


func _disarmed(actor: Node3D, target: Node3D, _kind: String, _body: RigidBody3D) -> void:
	if spec.kind == "disarm" and actor == host.player and target == partner:
		_performed = true


func _grabbed(actor: Node3D, target: Node3D, _rear: bool, _shield: bool) -> void:
	if spec.kind == "grab" and actor == host.player and target == partner:
		_performed = true


func _prompt(kind: String, who: Node3D) -> void:
	if kind == "deflected" and who == partner: _deflected = true


func step(dt: float) -> void:
	if not active or not is_instance_valid(host) or not is_instance_valid(partner):
		stop(true, false)
		return
	if host.is_screen_open(): return
	var kind := str(spec.get("kind", "form"))
	if bool(spec.get("fill_flow", false)):
		host.fight.combo.flow = host.fight.FULL
		host.fight.combo.last = host.now()
	match kind:
		"grab", "disarm":
			# Let the host finish transferring the prop or body before a completion can end the fight.
			if _performed:
				_performed = false
				_credit({"kind": kind})
		"form":
			_check_form()
			if active and bool(spec.get("needs_threat", false)):
				_step_telegraph(dt, false)
		"slip":
			_step_telegraph(dt, true)
		"counter", "block":
			_step_telegraph(dt, false)
		"mixed":
			_step_telegraph(dt, passed % 2 == 0)


func _check_form() -> void:
	var target_form := str(spec.get("target_form", ""))
	if target_form == "": return
	while _history_start < host.history.size():
		var row: Dictionary = host.history[_history_start]
		_history_start += 1
		if str(row.get("form", "")) == target_form and row.get("by") == host.player:
			_credit(row)
			if not active: return


func _step_telegraph(dt: float, red: bool) -> void:
	var now: float = host.now()
	if not is_finite(_contact_at):
		if now < _next_at or not host.eligible(partner): return
		var delta: Vector3 = (host.player.global_position - partner.global_position) * FLAT
		host.face_towards(partner, host.player.global_position)
		if delta.length() > 1.55:
			host.walk(partner, delta.normalized() * 3.0, dt)
			return
		var windup := float(spec.get("windup_s", 0.85))
		var clips: Array = spec.get("attack_clips", ["cross" if red else "jab"])
		_current_clip = str(clips[passed % clips.size()])
		_current_red = red
		_deflected = false
		_contact_at = now + windup
		_swung = false
		host.fight.warn(partner, _current_clip, windup, red)
		cue.emit("red" if red else "counter", {"clip": _current_clip, "windup": windup})
		return
	if not _swung and now >= _contact_at - float(host.book.contact.get(_current_clip, 0.2)):
		_swung = true
		partner.act(_current_clip)
	if now < _contact_at: return
	var success: bool = host.fight.reply_active() if _current_red else _deflected
	if spec.kind == "block": success = host.fight.guarding and host.fight.takes(partner) < 1.0
	_contact_at = INF
	_next_at = now + float(spec.get("pause_s", 1.3))
	host.fight.cancel_threat()
	if spec.kind == "form": return
	if success:
		cue.emit("good", {"passed": passed + 1, "required": required})
		_credit({"clip": _current_clip, "red": _current_red})
	else:
		cue.emit("miss", {"passed": passed, "required": required})


func _credit(info: Dictionary) -> void:
	passed += 1
	progress.emit(passed, required)
	if passed >= required:
		stop(true, true)

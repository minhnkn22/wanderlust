extends RefCounted
## One driver per fighter. No input polling, scene ownership or global clock.
const Book := preload("book.gd")
const Blow := preload("../blow.gd")
const Knockback := preload("knockback.gd")
const Streak := preload("streak.gd")
const FULL := Streak.Combo.FULL
const BEAT := 0.24
const EARLY := 0.10
const STRING := 0.9
const FLAT := Vector3(1, 0, 1)
const KEYS := {"strike": "L", "heavy": "H", "grab": "F", "finish": "E", "counter": "C"}

var host
var book
var combo := Streak.Combo.new()
var flow: int:
	get: return combo.flow
var fighters := {}
var target: Node3D
var form := ""
var guarding := false
var _keys := ""
var _history := []
var _last: Node3D
var _aim := Vector3.ZERO
var _play_at := INF
var _contact := INF
var _ready := -INF
var _beat := false
var _finish := false
var _queued := {}
var _contacted := false
var _chain := []
var _caught: Node3D
var _grip := -INF
var _threat: Node3D
var _incoming := ""
var _due := -INF
var _red := false
var _safe := -INF
var _reply := -INF
var _dash := Vector3.ZERO
var _dodge_ready := -INF
var _step := -INF
var _travel := {}


func _init(owner, forms = null):
	host = owner
	book = forms if forms != null else Book.new()


func record(who: Node3D) -> Dictionary:
	if not fighters.has(who):
		fighters[who] = {"actor": who, "position": who.global_position, "busy": false, "reload": 0.0, "staggered": 0.0, "peel_until": -INF}
	return fighters[who]


## Clears transient combat state (clinch, chains, threats, dodge/guard) without dropping records.
func reset() -> void:
	target = null
	form = ""
	guarding = false
	_keys = ""
	_history.clear()
	_last = null
	_aim = Vector3.ZERO
	_play_at = INF
	_contact = INF
	_ready = -INF
	_beat = false
	_finish = false
	_queued.clear()
	_contacted = false
	_chain.clear()
	_caught = null
	_grip = -INF
	_threat = null
	_incoming = ""
	_due = -INF
	_red = false
	_safe = -INF
	_reply = -INF
	_dash = Vector3.ZERO
	_dodge_ready = -INF
	_step = -INF
	_travel.clear()


func cancel_threat() -> void:
	_threat = null
	_incoming = ""
	_due = -INF
	_red = false


func clinched() -> bool:
	var me: Node3D = host.me()
	return is_instance_valid(me) and host.now() <= _grip and _live(_caught) and _clear(_caught) and me.global_position.distance_to(_caught.global_position) <= 1.65


func caught() -> Node3D:
	return _caught if clinched() else null


func reply_active() -> bool:
	return host.now() < _reply and _live(_threat)


func threat_active() -> bool:
	return _live(_threat) and host.now() <= _due


func aim_dir() -> Vector3:
	return _aim


## Launches an arbitrary fighter along a Knockback lane (used by throws and shoves).
func launch(who: Node3D, direction: Vector3, speed: float, finish := false) -> void:
	if not is_instance_valid(who) or direction.is_zero_approx() or speed <= 0.0: return
	record(who).busy = true
	_travel[who] = {"lane": Knockback.new(direction, speed), "finish": finish}


func travelling(who: Node3D) -> bool:
	return _travel.has(who)


func _live(who) -> bool:
	return is_instance_valid(who) and who != host.me() and host.eligible(who) and host.hostile(who)


func _clear(who: Node3D) -> bool:
	var from: Vector3 = host.me().global_position
	return absf(from.y - who.global_position.y) <= 1.05 and not host.ray(from + Vector3.UP, who.global_position + Vector3.UP)


func _pick(aim: Vector3, finish: bool) -> Node3D:
	var from: Vector3 = host.me().global_position
	var facing: Vector3 = host.facing(host.me()) if aim.is_zero_approx() else aim
	var best := INF
	var chosen: Node3D
	for g: Node3D in host.around(from, 7.75 if flow >= 3 else 4.35):
		if not _live(g) or _travel.has(g) or not _clear(g): continue
		if finish and flow < FULL and record(g).staggered <= 0.0: continue
		var delta := (g.global_position - from) * FLAT
		var dot := delta.normalized().dot(facing)
		if not aim.is_zero_approx() and dot <= 0.0: continue
		var cost := delta.length() + (1.0 - dot) * (1.1 if aim.is_zero_approx() else 8.0)
		if g == target and aim.is_zero_approx(): cost -= 0.45
		if cost < best:
			best = cost
			chosen = g
	return chosen


## The scheduler announces the wind-up. At the actual contact query takes().
func warn(who: Node3D, clip: String, seconds: float, red := false) -> void:
	_threat = who
	_incoming = clip
	_due = host.now() + seconds
	_red = red
	host.prompt("red" if red else "counter", who)


func takes(from: Node3D, red := false) -> float:
	if host.now() < _safe: return 0.0
	var line: Vector3 = (from.global_position - host.me().global_position) * FLAT
	if guarding and not red and line.normalized().dot(host.facing(host.me())) >= 0.2: return 0.2
	combo.flow = 0
	return 1.0


func _dodge(now: float, aim: Vector3) -> void:
	var me: Node3D = host.me()
	var timed: bool = _live(_threat) and _due >= now and _due - now <= 0.34
	_dash = aim if not aim.is_zero_approx() else -host.facing(me)
	if timed:
		target = _threat
		_reply = now + 0.95
		if aim.is_zero_approx(): _dash = Vector3.UP.cross(host.facing(me))
		host.prompt("riposte", target)
	guarding = false
	_safe = now + 0.34
	_step = now + 0.42
	_ready = _step
	_contacted = false
	_dodge_ready = _step + 0.08
	_play_at = INF
	_caught = null
	_chain.clear()
	_queued.clear()
	_contact = INF
	form = "dodge"
	if timed:
		var left: Vector3 = Vector3.UP.cross(host.facing(me))
		form = "slip_left" if (_dash.dot(left) > 0) != book.mirrored else "slip_right"
	host.figure(me).act(form)


func _press(key: String, aim: Vector3, now: float, sprint: bool, beat: bool) -> void:
	var me: Node3D = host.me()
	var caught := now <= _grip and _live(_caught) and _clear(_caught) and me.global_position.distance_to(_caught.global_position) <= 1.65
	var who: Node3D
	var answer := ""
	if key == "counter":
		if _red or not _live(_threat) or now > _due or _due - now > 0.30 or not _clear(_threat): return
		who = _threat
		answer = "perfect"
	elif caught and key in ["strike", "heavy", "grab"]:
		who = _caught
		answer = "clinch"
	elif key == "strike" and now < _reply and _live(_threat) and _clear(_threat):
		who = _threat
		answer = "riposte"
	else:
		who = _pick(aim, key == "finish")
	if not who: return
	var delta := (who.global_position - me.global_position) * FLAT
	if now - _ready > STRING:
		_history.clear()
		_keys = ""
	var keys: String = (_keys + KEYS[key]).right(4)
	var side: float = Vector3.UP.cross(host.facing(me)).dot(delta.normalized())
	var context := {"clip": key, "history": _history, "keys": keys, "distance": delta.length(),
		"across": -side if book.mirrored else side, "incoming": _incoming if key == "counter" else "",
		"answer": answer, "finish": key == "finish", "full": flow >= FULL, "same": who == _last,
		"sprint": sprint, "approaching": who == _threat and now < _due}
	var sequence: Array = book.choose(context, host.knows)
	if key == "strike" and who != _last and _last != null and not aim.is_zero_approx() and aim.dot(host.facing(me)) < -0.4 and sequence == ["jab"]:
		sequence = ["turn_left" if context.across > 0 else "turn_right"]
	if sequence.is_empty(): return
	var hit: Dictionary = book.hits[sequence[0]]
	if delta.length() > hit.reach + (6.0 if flow >= 3 else 2.6): return
	if key == "counter":
		_safe = _due + 0.05
		_due = -INF
		host.prompt("deflected", who)
	_reply = -INF
	_caught = null
	_keys = keys
	_aim = aim
	target = who
	_finish = key == "finish"
	_beat = beat
	_chain = sequence
	_begin(now)


func _begin(now: float) -> void:
	_contacted = false
	form = _chain.pop_front()
	var me: Node3D = host.me()
	var distance := ((target.global_position - me.global_position) * FLAT).length()
	var travel: float = (distance - book.hits[form].spacing) / (16.0 if flow >= 3 else 11.0)
	# Cross first on a long switch so the clip still reaches extension at contact.
	_play_at = now + maxf(0.0, travel - book.contact[form])
	_contact = _play_at + book.contact[form]
	_ready = _play_at + book.hits[form].next
	if now >= _play_at: _play()


func _play() -> void:
	_play_at = INF
	var me: Node3D = host.me()
	host.figure(me).look_at_point(target.global_position)
	host.figure(me).act(form)
	# Synchronized receives start on the same frame as their partner.
	var receive: String = book.hits[form].receive
	if book.contact.has(receive):
		host.figure(target).look_at_point(me.global_position)
		host.figure(target).act(receive)


func _approach(dt: float, now: float) -> void:
	if not _live(target) or not _clear(target): return
	if now >= _play_at: _play()
	var me: Node3D = host.me()
	var delta := (target.global_position - me.global_position) * FLAT
	var hit: Dictionary = book.hits[form]
	var gap: float = delta.length() - float(hit.spacing)
	var span := dt if hit.get("settle", false) else maxf(dt, _contact - now + dt)
	var speed := clampf(gap / span, -3.0, 16.0 if flow >= 3 else 11.0)
	host.figure(me).look_at_point(target.global_position)
	host.move_fighter(me, delta.normalized() * speed, dt)


func _impact(who: Node3D, hit: Dictionary, main: bool) -> void:
	var me: Node3D = host.me()
	var way := ((who.global_position - me.global_position) * FLAT).normalized()
	if way.is_zero_approx(): way = host.facing(me)
	if hit.get("aside", false): way = _aim if not _aim.is_zero_approx() else (-way).rotated(Vector3.UP, 0.7)
	var feel: Array = hit.feel
	var weight: float = feel[1]
	var at: Vector3 = who.global_position + Vector3.UP * float({"head": 1.58, "side": 1.50, "body": 1.12}[feel[0]]) - way * 0.16
	var rise := 0.24
	if form in ["rising", "wrist_palm", "knee", "catch_knee"]: rise = 1.1
	if form in ["smash", "sweep_low"]: rise = -0.94
	var side := -0.61 if form in ["hook", "turn_right"] else (0.66 if form in ["turn_left", "spin", "elbow"] else 0.0)
	if book.mirrored: side = -side
	var impulse := (way + Vector3.UP.cross(way) * side).normalized() * 2.5 + Vector3.UP * rise
	var blow := Blow.of(at, impulse, hit.energy, weight * 14.0, "blunt",
		{"by": me, "on": who, "shape": -1, "finish": _finish, "limb": feel[2], "follow": feel[3]})
	var state := record(who)
	state.staggered = maxf(state.staggered, hit.get("stuns", 0.0))
	if _finish: state.staggered = 0.0
	if not book.contact.has(hit.receive) and not _finish: host.figure(who).act(hit.receive)
	if form == "clinch":
		_caught = who
		_grip = host.now() + 1.0
		state.staggered = maxf(1.0, state.staggered)
	if main:
		host.kick(at, impulse, weight, _finish)
		if _chain.is_empty(): host.pulse(weight, _finish)
		host.cue(form, at)
		host.noise(at, weight)
	host.landed(blow, form, who)
	if not is_instance_valid(who): return
	if hit.has("sends"):
		state.busy = true
		_travel[who] = {"lane": Knockback.new(way, hit.sends), "finish": _finish}
	elif _finish:
		host.knocked(who, blow.way * blow.push, true)


func _land(now: float) -> void:
	_contact = INF
	_play_at = INF
	var hit: Dictionary = book.hits[form]
	var from: Vector3 = host.me().global_position
	if not _live(target) or not _clear(target) or ((target.global_position - from) * FLAT).length() > hit.spacing + 0.19:
		_chain.clear()
		_keys = ""
		_history.clear()
		_last = null
		return
	_contacted = true
	_last = target
	_history.append(form)
	if _history.size() > 4: _history.pop_front()
	combo.hit(now, _beat, _finish)
	_beat = false
	_impact(target, hit, true)
	if hit.has("round"):
		for other: Node3D in host.around(from, hit.round):
			if other != target and _live(other) and not _travel.has(other) and _clear(other):
				_impact(other, hit, false)


func _advance_travel(dt: float) -> void:
	for g in _travel.keys():
		if not is_instance_valid(g):
			_travel.erase(g)
			continue
		var trip: Dictionary = _travel[g]
		var end: Dictionary = trip.lane.advance(host, g, dt)
		if end.is_empty(): continue
		_travel.erase(g)
		record(g).busy = false
		var other = end.get("partner")
		if other:
			record(other).staggered = 0.85
			host.figure(other).act("rock")
			var collision := Blow.of(other.global_position + Vector3.UP, trip.lane.way, 20.0, 16.0, "blunt", {"by": g, "on": other})
			host.landed(collision, "collision", other)
		if not is_instance_valid(g): continue
		if end.get("wall") or other: host.cue("impact", g.global_position)
		# Already travelled. Do not apply the original launch impulse a second time.
		host.knocked(g, Vector3.ZERO, trip.finish)


func tick(dt: float, pressed := {}, held := {}) -> void:
	var now: float = host.now()
	combo.tick(now)
	for g in fighters.keys():
		if not is_instance_valid(g):
			fighters.erase(g)
			continue
		var state: Dictionary = fighters[g]
		state.position = g.global_position
		state.staggered = maxf(0.0, state.staggered - dt)
		state.reload = maxf(0.0, state.reload - dt)
	_advance_travel(dt)
	var aim: Vector3 = (host.steer() * FLAT).normalized()
	if pressed.get("dodge", false) and now >= _dodge_ready:
		_dodge(now, aim)
	if now < _step:
		host.move_fighter(host.me(), _dash * 5.6, minf(dt, _step - now))
		return
	if _contact < INF:
		_approach(dt, now)
		if now >= _contact: _land(now)
	if now >= _ready and not _chain.is_empty():
		if _live(target) and _clear(target) and aim.is_zero_approx(): _begin(now)
		else: _chain.clear()
	for key in ["counter", "finish", "grab", "heavy", "strike"]:
		if not pressed.get(key, false): continue
		var beat := _contacted and is_instance_valid(_last) and now >= _ready - EARLY and now <= _ready + BEAT
		if not _queued.is_empty(): beat = false
		_queued = {"key": key, "aim": aim, "beat": beat, "sprint": held.get("sprint", false)}
		break
	if now >= _ready and not _queued.is_empty():
		var action := _queued
		_queued = {}
		_press(action.key, action.aim, now, action.sprint, action.beat)
	var defend: bool = held.get("counter", false) and now >= _ready
	if defend != guarding:
		guarding = defend
		if guarding: host.figure(host.me()).pose("block")
		elif now >= _ready: host.figure(host.me()).pose("fists")

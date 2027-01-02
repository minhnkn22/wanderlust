extends "mechanic.gd"
## Thin adapter over `stealth/{pursuit,hunt,guard,senses}.gd`:
## patrolling guards, sight/hearing with wall cover, crouching, hiding spots,
## disguises/outfits, data-driven zones, conditions (`crouched`, `hidden`,
## `spotted`, `wanted`, `disguised`, `outfit`, `alert`, `in_zone`), results
## (`outfit`, `clear_heat`, `alert_guards`), and retryable `kind:stealth` /
## `kind:sneak` steps that recover cleanly on catch without reloading.

const Pursuit := preload("../../stealth/pursuit.gd")
const Hunt := preload("../../stealth/hunt.gd")
const Guard := preload("../../stealth/guard.gd")
const Senses := preload("../../stealth/senses.gd")
const StandIn := preload("../../people/standin.gd")
const Person := preload("../../people/controller.gd")

const DEFAULT_RULES := {
	"max_stars": 3,
	"wanted_from": 1,
	"wanted_level": 2,
	"wanted_seconds": 35.0,
	"remember_seconds": 70.0,
	"cooling": {"open": 1.0, "hidden": 3.0},
	"signs": {
		"running": {"weight": 0.25, "why": "running", "help": "walk"},
		"recognised": {"weight": 0.50, "why": "recognised", "help": "change_outfit"},
		"wanted": {"weight": 0.95, "why": "wanted", "help": "hide_or_change"},
	},
}

var pursuit: Pursuit = null
var hunt: Hunt = null
var guards := {} # id -> {id, guard, node, own_node, initial_pos, initial_yaw, initial_duty}
var _guard_order: Array[String] = []
var _hides := {} # id -> {id, at, yaw, radius, exit}
var _hide_order: Array[String] = []
var _outfits := {} # id -> {id, outfit, at, radius, label}
var _outfit_order: Array[String] = []

var _default_outfit := "plain"
var _outfit := "plain"
var _crouched := false
var _hidden_id := ""
var _hide_exit := Vector3.ZERO
var _hide_yaw := 0.0
var _base_eye_height := -1.0
var _spotted_any := false
var _alert_any := false
var _chased_any := false
var _caught_flag := false
var _retries := 0
var _report := {}


func setup(host_game: Node3D, cfg: Dictionary, place_data: Dictionary) -> void:
	super.setup(host_game, cfg, place_data)
	id = "stealth"
	var doc: Dictionary = {}
	if place_data.has("stealth") and place_data.stealth is Dictionary:
		doc = (place_data.stealth as Dictionary).duplicate(true)
	for k in ["rules", "guards", "hides", "outfits", "default_outfit"]:
		if cfg.has(k): doc[k] = cfg[k]

	_default_outfit = str(doc.get("default_outfit", "plain"))
	_outfit = _default_outfit

	var rules: Dictionary = DEFAULT_RULES.duplicate(true)
	if doc.has("rules") and doc.rules is Dictionary:
		rules.merge(doc.rules, true)
	pursuit = Pursuit.new(rules)
	hunt = Hunt.new(pursuit, {"seed": int(doc.get("seed", 77))})

	if doc.has("hides") and doc.hides is Array:
		for i in doc.hides.size():
			if doc.hides[i] is Dictionary: _add_hide(doc.hides[i], i)
	if doc.has("outfits") and doc.outfits is Array:
		for i in doc.outfits.size():
			if doc.outfits[i] is Dictionary: _add_outfit(doc.outfits[i], i)
	if doc.has("guards") and doc.guards is Array:
		for i in doc.guards.size():
			if doc.guards[i] is Dictionary: _add_guard(doc.guards[i], i)


func _resolve_vec(raw: Dictionary, fallback := Vector3.ZERO) -> Vector3:
	var at: Vector3 = game.place_point(str(raw.place)) if raw.has("place") else game.vec3(raw.get("at"), fallback)
	if not at.is_finite(): at = fallback
	at.y = game.ground_height_at(at)
	return at


func _add_hide(raw: Dictionary, idx: int) -> void:
	var hid := str(raw.get("id", "hide_%d" % idx))
	if hid == "" or _hides.has(hid): return
	var at := _resolve_vec(raw)
	var yaw := float(raw.get("yaw", 0.0))
	var exit_at: Vector3 = game.vec3(raw.get("exit"), at + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, 1.2))
	exit_at.y = game.ground_height_at(exit_at)
	_hides[hid] = {
		"id": hid, "at": at, "yaw": yaw, "exit": exit_at,
		"radius": float(raw.get("radius", 2.0)),
	}
	_hide_order.append(hid)
	hunt.register_hiding_spot(hid, at)


func _add_outfit(raw: Dictionary, idx: int) -> void:
	var oid := str(raw.get("id", raw.get("outfit", "outfit_%d" % idx)))
	if oid == "" or _outfits.has(oid): return
	var at := _resolve_vec(raw)
	_outfits[oid] = {
		"id": oid,
		"outfit": str(raw.get("outfit", oid)),
		"at": at,
		"radius": float(raw.get("radius", 2.0)),
		"label": str(raw.get("label", "spot.disguise")),
	}
	_outfit_order.append(oid)


func _add_guard(raw: Dictionary, idx: int) -> void:
	var gid := str(raw.get("id", "guard_%d" % idx))
	if gid == "" or guards.has(gid): return
	var at := _resolve_vec(raw)
	var yaw := float(raw.get("yaw", 0.0))
	var gcfg: Dictionary = (raw.get("config", {}) as Dictionary).duplicate(true)
	gcfg["id"] = gid
	gcfg["pos"] = at
	gcfg["yaw"] = yaw
	var duty_raw: Dictionary = (raw.get("duty", {"kind": "post", "at": at, "yaw": yaw}) as Dictionary).duplicate(true)
	if str(duty_raw.get("kind", "post")) == "beat" and duty_raw.has("points") and duty_raw.points is Array:
		var pts := []
		for pt_raw in duty_raw.points:
			if pt_raw is String:
				var p: Vector3 = game.place_point(pt_raw)
				if p.is_finite():
					p.y = game.ground_height_at(p)
					pts.append(p)
			elif pt_raw is Array and pt_raw.size() >= 3:
				var p := Vector3(float(pt_raw[0]), float(pt_raw[1]), float(pt_raw[2]))
				p.y = game.ground_height_at(p)
				pts.append(p)
		duty_raw["points"] = pts
	else:
		duty_raw["at"] = at
		duty_raw["yaw"] = yaw
	gcfg["duty"] = duty_raw

	var cbs := {
		"ray": _ray_clear,
		"floor": func(p: Vector3) -> float: return game.ground_height_at(p) if game != null else p.y,
		"move": _move_guard,
		"zones": pursuit.zone_at,
		"say": _on_guard_bark,
	}
	var g := Guard.new(gcfg, cbs, hunt, pursuit)
	var node: Person = null
	var own_node := false
	var who := str(raw.get("who", ""))
	if who != "" and game.cast_host.cast_nodes.has(who):
		node = game.cast_host.cast_nodes[who]
	else:
		var spec := {"top": str(raw.get("top", "#3a4552")), "legs": str(raw.get("legs", "#252b33"))}
		var sb := StandIn.new({gid: spec})
		var fig: Node3D = sb.figure({"like": gid})
		if fig != null:
			node = Person.new()
			game.add_child(node)
			node.setup(fig, fig.player.get_animation_library(""), game.ground_height_at)
			own_node = true
	if node != null and is_instance_valid(node):
		node.position = at
		node.rotation.y = yaw

	guards[gid] = {
		"id": gid, "guard": g, "node": node, "own_node": own_node,
		"initial_pos": at, "initial_yaw": yaw, "initial_duty": duty_raw.duplicate(true),
	}
	_guard_order.append(gid)


func _ray_clear(from: Vector3, to: Vector3) -> bool:
	if game == null or game.ground == null: return true
	var d := to - from
	var len_sq := d.length_squared()
	if len_sq < 1e-6: return true
	for bid in game.ground.blocks:
		var b: Dictionary = game.ground.blocks[bid]
		var b_at: Vector3 = b.at
		var half: Vector3 = (b.size as Vector3) * 0.5
		if _segment_hits_box(from, to, b_at - half, b_at + half):
			return false
	return true


static func _segment_hits_box(a: Vector3, b: Vector3, lo: Vector3, hi: Vector3) -> bool:
	var tmin := 0.0
	var tmax := 1.0
	var d := b - a
	for axis in 3:
		var o := a[axis]
		var dir := d[axis]
		if absf(dir) < 1e-8:
			if o < lo[axis] or o > hi[axis]: return false
		else:
			var t1 := (lo[axis] - o) / dir
			var t2 := (hi[axis] - o) / dir
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax: return false
	return true


func _move_guard(g: Guard, candidate: Vector3, _dir: Vector3, _speed: float, _dt: float) -> Vector3:
	if game == null or game.ground == null: return candidate
	var from: Vector3 = g.pos
	var delta: Vector3 = candidate - from
	var gy: float = game.ground.floor_height_at(candidate)
	if is_finite(gy) and game.ground.passes(game.ground.blocks, from, candidate, 0.28):
		return Vector3(candidate.x, gy, candidate.z)
	for alt: Vector3 in [Vector3(delta.x, 0.0, 0.0), Vector3(0.0, 0.0, delta.z)]:
		var c: Vector3 = from + alt
		var cy: float = game.ground.floor_height_at(c)
		if is_finite(cy) and game.ground.passes(game.ground.blocks, from, c, 0.28):
			return Vector3(c.x, cy, c.z)
	return from


func _on_guard_bark(_g: Guard, line_key: String, _info: Dictionary) -> void:
	if game == null: return
	if line_key == "chase":
		game.notice(game.ui.say("hud.spotted"))


func keys() -> Array:
	return [
		{
			"id": "crouch", "keys": [KEY_Z], "pad": [JOY_BUTTON_LEFT_STICK],
			"group": "key.group.move", "says": "key.crouch", "in": ["play"],
			"touch": "side", "icon": "crouch", "short": "key.crouch.short",
			"when": func() -> bool: return action_available("crouch"),
		},
		{
			"id": "hide", "keys": [KEY_Q], "axes": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]],
			"group": "key.group.move", "says": "key.hide", "in": ["play"],
			"touch": "far", "icon": "unseen", "short": "key.hide.short",
			"when": func() -> bool: return action_available("hide"),
		},
		{
			"id": "disguise", "keys": [KEY_X],
			"group": "key.group.move", "says": "key.disguise", "in": ["play"],
			"touch": "far", "icon": "shirt", "short": "key.disguise.short",
			"when": func() -> bool: return action_available("disguise"),
		},
	]


func words() -> Dictionary:
	return {
		"key.crouch": {"en": "Crouch", "vi": "Cúi thấp"},
		"key.crouch.short": {"en": "Crouch", "vi": "Cúi"},
		"key.hide": {"en": "Hide", "vi": "Ẩn nấp"},
		"key.hide.short": {"en": "Hide", "vi": "Nấp"},
		"key.unhide": {"en": "Step out", "vi": "Bước ra"},
		"key.disguise": {"en": "Change outfit", "vi": "Đổi trang phục"},
		"key.disguise.short": {"en": "Outfit", "vi": "Đổi đồ"},
		"spot.hide": {"en": "Hide", "vi": "Ẩn nấp"},
		"spot.leave_hide": {"en": "Step out", "vi": "Bước ra"},
		"spot.disguise": {"en": "Change outfit", "vi": "Đổi trang phục"},
		"hud.spotted": {"en": "Spotted!", "vi": "Bị phát hiện!"},
		"hud.hidden": {"en": "Hidden", "vi": "Đang ẩn nấp"},
		"hud.disguised": {"en": "Outfit changed", "vi": "Đã đổi trang phục"},
		"hud.caught_retry": {"en": "Caught — try again", "vi": "Bị bắt — thử lại"},
	}


func steps() -> Dictionary:
	return {"kind:stealth": _run_stealth_step, "kind:sneak": _run_stealth_step}


func _step_goal_pos(step: Dictionary) -> Vector3:
	if step.has("place") and step.place is String:
		var pt: Vector3 = game.place_point(str(step.place))
		if pt.is_finite(): return pt
	if step.has("mark") and step.mark is Dictionary:
		var pt: Vector3 = game._resolve_mark_target(step.mark)
		if pt.is_finite(): return pt - Vector3.UP * 1.5
	return Vector3.INF


func _run_stealth_step(run: int) -> void:
	var step: Dictionary = game.host.current_step()
	var goal := _step_goal_pos(step)
	var radius := float(step.get("radius", 2.8))
	var retry_pos: Vector3 = game.player_position()
	var retry_yaw: float = game.player_yaw()
	if step.has("retry_at"):
		var raw_r: Variant = step.retry_at
		if raw_r is String:
			var pt: Vector3 = game.place_point(raw_r)
			if pt.is_finite():
				retry_pos = pt
				var prow: Variant = game.place.get("places", {}).get(raw_r)
				if prow is Dictionary and prow.has("yaw"):
					retry_yaw = float(prow.yaw)
		else:
			retry_pos = game.vec3(raw_r, retry_pos)
	var fail_on_spot := bool(step.get("fail_on_spotted", false))
	var has_lose: bool = step.has("lose") and step.lose is Array and not step.lose.is_empty()
	_caught_flag = false
	while game.host.is_live(run):
		var failed_now: bool = _caught_flag or (fail_on_spot and _spotted_any)
		if failed_now:
			_caught_flag = false
			if has_lose:
				reset_stealth(retry_pos, retry_yaw)
				game.line.apply(step.lose)
				game.line.tick(0.0)
				game.save_slot("auto")
				return
			# Retry in place without reloading the scene!
			_retries += 1
			reset_stealth(retry_pos, retry_yaw)
			game.notice(game.ui.say("hud.caught_retry"))
			if not await game.host.later(run): return
			continue
		if goal.is_finite() and game.line.is_open():
			var p: Vector3 = game.player_position()
			var dist := Vector2(p.x - goal.x, p.z - goal.z).length()
			if dist <= radius and not _spotted_any:
				var fid := str(step.get("fact", ""))
				if fid != "": game.line.set_fact(fid)
				if step.has("win") and step.win is Array:
					game.line.apply(step.win)
				game.line.tick(0.0)
				game.save_slot("auto")
				return
		if not await game.host.later(run): return


func reset_stealth(at := Vector3.INF, yaw := NAN) -> void:
	if _hidden_id != "":
		exit_hide()
	set_crouch(false)
	if pursuit != null: pursuit.capture()
	if hunt != null:
		hunt.active = false
		hunt.last_seen = Vector3.INF
		hunt.last_seen_at = -INF
		hunt.pending.clear()
		hunt.claims.clear()
	for gid in _guard_order:
		var rec: Dictionary = guards[gid]
		var g: Guard = rec.guard
		g.pos = rec.initial_pos
		g.yaw = float(rec.initial_yaw)
		g.mode = Guard.State.PATROL
		g.meter = 0.0
		g.seen = false
		g.known_pos = Vector3.INF
		g.catch_progress = 0.0
		g.duty = (rec.initial_duty as Dictionary).duplicate(true)
		if is_instance_valid(rec.node):
			rec.node.position = g.pos
			rec.node.rotation.y = g.yaw
	_spotted_any = false
	_alert_any = false
	_chased_any = false
	_caught_flag = false
	if at.is_finite() and game != null:
		game.walker.place(at)
		if game.player != null:
			game.player.position = game.walker.body
			if is_finite(yaw): game.player.rotation.y = yaw
			game.player.visible = true


func set_crouch(on: bool) -> void:
	if game == null or game.walker == null: return
	if _base_eye_height < 0.0:
		_base_eye_height = float(game.walker.eye_height)
	_crouched = on
	game.walker.eye_height = maxf(0.85, _base_eye_height - (0.38 if _crouched else 0.0))


func _nearest_hide_id(at: Vector3) -> String:
	var best_id := ""
	var best_d := INF
	for hid in _hide_order:
		var h: Dictionary = _hides[hid]
		var d := Vector2(h.at.x - at.x, h.at.z - at.z).length()
		if d <= float(h.radius) and d < best_d:
			best_d = d
			best_id = hid
	return best_id


func _nearest_outfit_id(at: Vector3) -> String:
	var best_id := ""
	var best_d := INF
	for oid in _outfit_order:
		var o: Dictionary = _outfits[oid]
		var d := Vector2(o.at.x - at.x, o.at.z - at.z).length()
		if d <= float(o.radius) and d < best_d:
			best_d = d
			best_id = oid
	return best_id


func enter_hide(hid := "") -> bool:
	if game == null or game.cinema.playing(): return false
	if _hidden_id != "": return true
	if game.active_mechanic() != null and game.active_mechanic() != self: return false
	var tid: String = hid if (hid != "" and _hides.has(hid)) else _nearest_hide_id(game.player_position())
	if tid == "": return false
	var h: Dictionary = _hides[tid]
	_hidden_id = tid
	_hide_exit = h.exit
	_hide_yaw = float(h.yaw)
	if not game.claim_player(self):
		_hidden_id = ""
		return false
	set_crouch(false)
	if game.player != null:
		game.player.position = h.at
		game.player.visible = false
	game.walker.body = h.at
	game.notice(game.ui.say("hud.hidden"))
	return true


func exit_hide() -> bool:
	if _hidden_id == "": return false
	var out_pos := _hide_exit
	var out_yaw := _hide_yaw
	_hidden_id = ""
	if game != null and game.active_mechanic() == self:
		game.release_player("leave", out_pos, out_yaw)
	elif game != null and game.player != null:
		game.player.visible = true
	return true


func set_outfit(name_out: String) -> void:
	if name_out == "": name_out = _default_outfit
	_outfit = name_out
	if game != null:
		game.notice(game.ui.say("hud.disguised"))


func ask(w: PackedStringArray) -> bool:
	if w.is_empty(): return false
	match w[0]:
		"crouched": return _crouched
		"hidden": return _hidden_id != ""
		"spotted": return _spotted_any
		"wanted": return pursuit != null and pursuit.wanted(_outfit)
		"disguised": return _outfit != _default_outfit
		"outfit": return w.size() >= 2 and _outfit == w[1]
		"alert": return _alert_any
		"in_zone":
			if w.size() < 2 or pursuit == null or game == null: return false
			var z: Dictionary = pursuit.zone_at(game.player_position(), game.clock.hour)
			return str(z.get("id", "")) == w[1]
	return false


func perform(w: PackedStringArray) -> bool:
	if w.is_empty(): return false
	match w[0]:
		"outfit":
			if w.size() >= 2:
				set_outfit(w[1])
				return true
		"clear_heat":
			if pursuit != null: pursuit.capture()
			return true
		"alert_guards":
			var at: Vector3 = game.player_position() if game != null else Vector3.ZERO
			for gid in _guard_order:
				guards[gid].guard.alert_to(at, "search")
			return true
	return false


func on_action(action: String) -> bool:
	if game == null or game.cinema.playing() or game.line.blocked(): return false
	if action == "crouch" and game.active_mechanic() == null:
		set_crouch(not _crouched)
		return true
	if action == "hide":
		if _hidden_id != "":
			return exit_hide()
		if game.active_mechanic() != null: return false
		return enter_hide("")
	if action == "disguise" and game.active_mechanic() == null:
		var oid := _nearest_outfit_id(game.player_position())
		if oid == "": return false
		var want: String = str(_outfits[oid].outfit)
		set_outfit(_default_outfit if _outfit == want else want)
		return true
	return false


func action_available(action: String) -> bool:
	if game == null or game.cinema.playing() or game.line.blocked(): return false
	if action == "crouch":
		return game.active_mechanic() == null
	if action == "hide":
		if _hidden_id != "": return true
		return game.active_mechanic() == null and _nearest_hide_id(game.player_position()) != ""
	if action == "disguise":
		return game.active_mechanic() == null and _nearest_outfit_id(game.player_position()) != ""
	return true


func action_calls() -> Array:
	var out := []
	if _hidden_id == "" and game != null and game.active_mechanic() == null:
		if _nearest_hide_id(game.player_position()) != "": out.append("hide")
		if _nearest_outfit_id(game.player_position()) != "": out.append("disguise")
	return out


func action_shows() -> Dictionary:
	if _hidden_id != "":
		return {"hide": {"short": "key.unhide", "icon": "eye"}}
	return {}


func sync_spots() -> void:
	if game == null: return
	if game.cinema.playing() or game.line.blocked() or (game.active_mechanic() != null and game.active_mechanic() != self):
		game.spots.clear("stealth.")
		return
	if _hidden_id != "":
		game.spots.clear("stealth.")
		var h: Dictionary = _hides[_hidden_id]
		game.spots.offer("stealth.unhide", h.at, 3.0, "spot.leave_hide", exit_hide, {}, {"action": "use"})
		return
	for hid in _hide_order:
		var h: Dictionary = _hides[hid]
		game.spots.offer("stealth.hide." + hid, h.at, float(h.radius), "spot.hide", enter_hide.bind(hid), {}, {"action": "use"})
	for oid in _outfit_order:
		var o: Dictionary = _outfits[oid]
		game.spots.offer("stealth.outfit." + oid, o.at, float(o.radius), str(o.label), func() -> void:
			set_outfit(_default_outfit if _outfit == str(o.outfit) else str(o.outfit)), {}, {"action": "use"})


func step(dt: float) -> void:
	var safe_dt := minf(dt, 0.1)
	if safe_dt <= 0.0 or game == null: return
	if _hidden_id != "":
		game.view.turn_from_keys(game.keys, "look", "play", safe_dt)
	var p_pos: Vector3 = game.player_position()
	var p_vel: Vector3 = game.player_velocity()
	var p_spd := Vector2(p_vel.x, p_vel.z).length()
	var signs: Array[String] = []
	if p_spd > 3.6: signs.append("running")
	var hour: float = game.clock.hour if game.clock != null else 12.0
	_report = pursuit.evaluate(_outfit, signs, 0.0, {"pos": p_pos, "vel": p_vel, "hour": hour})
	var light := clampf(0.25 + 0.75 * (float(game.rig.day) if game.rig != null else 1.0), 0.2, 1.0)
	var target := {
		"pos": p_pos, "vel": p_vel, "light": light,
		"crouched": _crouched, "hidden": _hidden_id != "",
		"report": _report, "hour": hour,
	}

	if hunt != null:
		hunt.tick(safe_dt, func(ev: Dictionary) -> void:
			for gid in _guard_order:
				guards[gid].guard.handle_hunt_event(ev))

	var any_seen := false
	var any_alert := false
	var any_chase := false
	_caught_flag = false
	for gid in _guard_order:
		var rec: Dictionary = guards[gid]
		var g: Guard = rec.guard
		var intent: Dictionary = g.tick(safe_dt, target)
		if g.seen: any_seen = true
		if g.mode in [Guard.State.CURIOUS, Guard.State.INVESTIGATE, Guard.State.SEARCH, Guard.State.CHASE]:
			any_alert = true
		if g.mode == Guard.State.CHASE: any_chase = true
		if bool(intent.get("caught", false)):
			_caught_flag = true
		var n: Person = rec.node
		if n != null and is_instance_valid(n):
			n.position = g.pos
			n.rotation.y = g.yaw
			n.step(safe_dt)

	_spotted_any = any_seen
	_alert_any = any_alert
	_chased_any = any_chase
	pursuit.tick(safe_dt, any_seen, _outfit, "hidden" if _hidden_id != "" else "open")


func has_player() -> bool:
	return _hidden_id != "" and _hides.has(_hidden_id)


func player_position() -> Vector3:
	if has_player(): return _hides[_hidden_id].at
	return game.walker.body if game != null else Vector3.ZERO


func player_yaw() -> float:
	if has_player(): return _hide_yaw
	return game.player.rotation.y if (game != null and game.player != null) else 0.0


func can_save() -> bool:
	return _hidden_id == "" and not _chased_any and not _caught_flag


func snapshot() -> Dictionary:
	var gs := {}
	for gid in _guard_order:
		gs[gid] = guards[gid].guard.state()
	return {
		"pursuit": pursuit.state() if pursuit != null else {},
		"hunt": hunt.state() if hunt != null else {},
		"guards": gs,
		"outfit": _outfit,
		"crouched": _crouched,
		"retries": _retries,
	}


func restore(data: Dictionary) -> void:
	if pursuit != null and data.get("pursuit") is Dictionary:
		pursuit.restore(data.pursuit)
	if hunt != null and data.get("hunt") is Dictionary:
		hunt.restore(data.hunt)
	var gs: Variant = data.get("guards", {})
	if gs is Dictionary:
		for gid in gs:
			if guards.has(gid) and gs[gid] is Dictionary:
				guards[gid].guard.restore(gs[gid])
				var rec: Dictionary = guards[gid]
				if is_instance_valid(rec.node):
					rec.node.position = rec.guard.pos
					rec.node.rotation.y = rec.guard.yaw
	_outfit = str(data.get("outfit", _default_outfit))
	set_crouch(bool(data.get("crouched", false)))
	_retries = int(data.get("retries", 0))


func let_go(reason: String) -> void:
	if _hidden_id != "":
		_hidden_id = ""
		if game != null and game.player != null and is_instance_valid(game.player):
			game.player.visible = true
	set_crouch(false)
	if reason == "reset":
		reset_stealth()
	if game != null and game.spots != null:
		game.spots.clear("stealth.")


func dispose() -> void:
	let_go("leave")
	for gid in _guard_order:
		var rec: Dictionary = guards[gid]
		if rec.own_node and is_instance_valid(rec.node):
			rec.node.queue_free()
	guards.clear()
	_guard_order.clear()
	game = null

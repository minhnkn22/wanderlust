extends "mechanic.gd"
## Thin adapter over `walking/climb.gd` and `walking/rope.gd`:
## climbs ledges, ladders, pipes and fixed/grapple ropes declared in `place.json` `"climbs"`.

const Climb := preload("../../walking/climb.gd")
const Rope := preload("../../walking/rope.gd")

var climb: Climb
var grapple_rope: Rope
var _holds := {}        # id -> {spec, foot, land, radius, spot_up, spot_down, rope}
var _ropes := {}        # id -> Rope
var _climbed := {}      # id -> true
var _visuals: Array[Node3D] = []
var _last_pos := Vector3.ZERO
var _last_yaw := 0.0
var _active_hold_id := ""
var _grapple_enabled := false
var _last_climb_completed_id := ""


func setup(host_game: Node3D, cfg: Dictionary, place_data: Dictionary) -> void:
	super.setup(host_game, cfg, place_data)
	id = "climb"
	_grapple_enabled = bool(cfg.get("grapple", cfg.get("ropes", false)))
	climb = Climb.new(game.player, game.ground)
	climb.use_physics = bool(cfg.get("use_physics", false))
	climb.finished.connect(_on_climb_finished)
	climb.dropped.connect(_on_climb_ended)
	climb.cancelled.connect(_on_climb_ended)

	var rows: Array = []
	var raw_place: Variant = place_data.get("climbs", [])
	if raw_place is Array: rows.append_array(raw_place)
	var raw_cfg: Variant = cfg.get("climbs", [])
	if raw_cfg is Array: rows.append_array(raw_cfg)
	for raw in rows:
		if raw is Dictionary: _register_hold(raw)

	if _grapple_enabled:
		grapple_rope = Rope.new()
		game.add_child(grapple_rope)
		grapple_rope.bitten.connect(_on_grapple_bitten)
		grapple_rope.detached.connect(_on_grapple_detached)


func _register_hold(raw: Dictionary) -> void:
	var kind := str(raw.get("kind", "ladder"))
	var hid := str(raw.get("id", "climb_%d" % _holds.size()))
	var at: Vector3 = game.vec3(raw.get("at"), Vector3.ZERO)
	var normal: Vector3 = game.vec3(raw.get("normal"), Vector3.BACK)
	if normal.length_squared() < 1e-6: normal = Vector3.BACK
	normal = Vector3(normal.x, 0.0, normal.z).normalized()
	var h := float(raw.get("height", 3.0))
	var w := float(raw.get("width", 0.46))
	var spacing := float(raw.get("rung_spacing", 0.29))
	var lean := float(raw.get("lean", 0.0))
	var land: Vector3 = game.vec3(raw.get("land"), at + Vector3(0.0, h, 0.0) - normal * 0.9)
	var spec := {
		"kind": kind,
		"id": hid,
		"at": at,
		"height": h,
		"normal": normal,
		"width": w,
		"rung_spacing": spacing,
		"lean": lean,
		"land": land,
	}
	if raw.has("from") and raw.has("to"):
		spec["from"] = game.vec3(raw.from)
		spec["to"] = game.vec3(raw.to)

	var rope_node: Rope = null
	if kind == "rope":
		rope_node = Rope.new()
		game.add_child(rope_node)
		var top_pt: Vector3 = game.vec3(raw.get("top"), at + Vector3(0.0, h, 0.0))
		var bot_pt: Vector3 = game.vec3(raw.get("bottom"), at)
		var rope_len := float(raw.get("length", top_pt.distance_to(bot_pt) + 0.15))
		var free_hang := bool(raw.get("free_hang", false))
		rope_node.show_hook = bool(raw.get("show_hook", true))
		rope_node.attach(top_pt, bot_pt, rope_len, normal, land, free_hang)
		spec["rope"] = rope_node
		_ropes[hid] = rope_node
	elif bool(raw.get("draw", true)):
		_draw_hold(kind, at, normal, h, w, spacing, lean, Color(str(raw.get("color", "#232a30"))))

	var norm_spec: Dictionary = climb.add_climb(spec)
	var foot_pt: Vector3 = game.place_point(str(raw.get("foot_place", ""))) if raw.has("foot_place") else (at + normal * 0.85)
	if not foot_pt.is_finite(): foot_pt = at + normal * 0.85
	var top_spot: Vector3 = game.place_point(str(raw.get("top_place", ""))) if raw.has("top_place") else land
	if not top_spot.is_finite(): top_spot = land
	_holds[hid] = {
		"spec": norm_spec,
		"raw": raw,
		"foot": foot_pt,
		"land": top_spot,
		"radius": float(raw.get("radius", 1.9)),
		"spot_up": str(raw.get("spot_up", "spot.climb_up")),
		"spot_down": str(raw.get("spot_down", "spot.climb_down")),
		"rope": rope_node,
	}


func _draw_hold(kind: String, base: Vector3, normal: Vector3, h: float, w: float, spacing: float, lean: float, col: Color) -> void:
	var yaw := atan2(normal.x, normal.z)
	var basis := Basis(Vector3.UP, yaw)
	var right := basis.x
	var into := -normal
	if kind == "ladder":
		for side in [-0.5, 0.5]:
			var rail: MeshInstance3D = game.make_box(base + right * (side * w) + Vector3.UP * (h * 0.5) + into * (lean * h * 0.5), Vector3(0.05, h + 0.12, 0.05), col)
			rail.rotation.y = yaw
			_visuals.append(rail)
		var y := spacing
		while y < h:
			var rung: MeshInstance3D = game.make_box(base + Vector3.UP * y + into * (lean * y), Vector3(w, 0.035, 0.035), col)
			rung.rotation.y = yaw
			_visuals.append(rung)
			y += spacing
	elif kind == "pipe":
		var pipe: MeshInstance3D = game.make_box(base + Vector3.UP * (h * 0.5), Vector3(0.09, h, 0.09), col)
		pipe.rotation.y = yaw
		_visuals.append(pipe)


func keys() -> Array:
	var out := [{
		"id": "climb", "keys": [KEY_C], "pad": [JOY_BUTTON_RIGHT_SHOULDER],
		"says": "key.climb", "short": "key.climb.short", "icon": "ladder",
		"group": "key.group.move", "in": ["play"], "touch": {"play": "near"},
	}]
	if _grapple_enabled:
		out.append({
			"id": "rope", "keys": [KEY_G], "triggers": [JOY_AXIS_TRIGGER_LEFT],
			"says": "key.rope", "short": "key.rope.short", "icon": "hook",
			"group": "key.group.move", "in": ["play"], "touch": {"play": "side"},
		})
	return out


func words() -> Dictionary:
	return {
		"key.climb": {"en": "Climb", "vi": "Leo"},
		"key.climb.short": {"en": "Climb", "vi": "Leo"},
		"key.climb.drop": {"en": "Drop", "vi": "Thả tay"},
		"key.rope": {"en": "Throw rope", "vi": "Ném dây"},
		"key.rope.short": {"en": "Rope", "vi": "Dây"},
		"spot.climb_up": {"en": "Climb up", "vi": "Leo lên"},
		"spot.climb_down": {"en": "Climb down", "vi": "Leo xuống"},
		"hud.no_hold": {"en": "Nothing to climb here", "vi": "Không có chỗ bám ở đây"},
		"hud.no_rope_anchor": {"en": "Nowhere to throw the rope", "vi": "Không có điểm móc dây"},
	}


func steps() -> Dictionary:
	var out := {"kind:climb": _run_climb_step}
	if _grapple_enabled: out["kind:rope"] = _run_rope_step
	return out


func _run_climb_step(run: int) -> void:
	var step: Dictionary = game.host.current_step()
	var hold_id := str(step.get("hold", step.get("climb", "")))
	# If the step has a mark + fact (e.g. reach top and interact), reuse the standard spot runner.
	if step.has("mark") and str(step.get("fact", "")) != "":
		await game._run_spot(run)
		return
	# Pure climb step: completes when the target hold (or any hold) is climbed and optionally reaches target elevation.
	var want_end := str(step.get("to", "top"))
	while game.host.is_live(run):
		if hold_id != "" and _climbed.has(hold_id):
			var info: Dictionary = _holds.get(hold_id, {})
			var ok_end := true
			if not info.is_empty():
				if want_end == "top": ok_end = game.player_position().y >= info.land.y - 0.6
				elif want_end == "bottom": ok_end = game.player_position().y <= info.foot.y + 0.6
			if ok_end:
				var fid := str(step.get("fact", ""))
				if fid != "": game.line.set_fact(fid)
				game.line.tick(0.0)
				game.save_slot("auto")
				return
		elif hold_id == "" and _last_climb_completed_id != "":
			var fid := str(step.get("fact", ""))
			if fid != "": game.line.set_fact(fid)
			game.line.tick(0.0)
			game.save_slot("auto")
			return
		if not await game.host.later(run): return


func _run_rope_step(run: int) -> void:
	var step: Dictionary = game.host.current_step()
	while game.host.is_live(run):
		if grapple_rope != null and grapple_rope.anchored():
			if step.has("mark") and str(step.get("fact", "")) != "":
				await game._run_spot(run)
				return
			var fid := str(step.get("fact", ""))
			if fid != "": game.line.set_fact(fid)
			game.line.tick(0.0)
			game.save_slot("auto")
			return
		if not await game.host.later(run): return


func ask(w: PackedStringArray) -> bool:
	if w.is_empty(): return false
	match w[0]:
		"climbing":
			if climb == null or not climb.active(): return false
			return w.size() < 2 or _active_hold_id == w[1]
		"climbed":
			return (not _climbed.is_empty()) if w.size() < 2 else _climbed.has(w[1])
		"above":
			return w.size() >= 2 and game.player_position().y >= float(w[1])
		"below":
			return w.size() >= 2 and game.player_position().y <= float(w[1])
		"rope_anchored":
			if w.size() >= 2:
				var r: Rope = _ropes.get(w[1])
				return r != null and r.anchored()
			if grapple_rope != null and grapple_rope.anchored(): return true
			for hid in _ropes:
				if _ropes[hid].anchored(): return true
			return false
	return false


func _find_nearby_hold(quiet := false) -> Dictionary:
	if climb == null or game == null: return {"ok": false, "hold": {}}
	var at: Vector3 = game.player_position()
	var yaw: float = game.player_yaw()
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var opts := {"quiet": quiet}
	var found := climb.find_hold(at, fwd, opts)
	if found.ok: return found
	# Also check facing toward the nearest declared hold when standing right at its foot or landing.
	var best_hid := ""
	var best_d := INF
	for hid in _holds:
		var info: Dictionary = _holds[hid]
		var d := minf(at.distance_to(info.foot), at.distance_to(info.land))
		if d < best_d and d <= info.radius + 0.6:
			best_d = d
			best_hid = hid
	if best_hid != "":
		var h_at: Vector3 = _holds[best_hid].spec.at
		var aim := Vector3(h_at.x - at.x, 0.0, h_at.z - at.z)
		if aim.length_squared() > 1e-4:
			found = climb.find_hold(at, aim.normalized(), opts)
			if found.ok: return found
	return found


func toggle_climb() -> bool:
	if climb == null or game == null or game.cinema.playing(): return false
	if climb.active():
		climb.drop()
		return true
	if game.active_mechanic() != null and game.active_mechanic() != self:
		return false
	var found := _find_nearby_hold(false)
	var at: Vector3 = game.player_position()
	if found.ok and climb.start(found.hold, at, game.player_yaw(), game.player_velocity()):
		if not game.claim_player(self):
			climb.cancel()
			return false
		_active_hold_id = str(found.hold.get("id", ""))
		_last_pos = climb.position
		_last_yaw = climb.yaw
		game.moved = true
		return true
	game.notice(game.ui.say("hud.no_hold"))
	return false


func toggle_rope() -> bool:
	if not _grapple_enabled or grapple_rope == null or game == null or game.cinema.playing(): return false
	if climb != null and climb.active(): return false
	if grapple_rope.active():
		grapple_rope.detach()
		return true
	var at: Vector3 = game.player_position()
	var fwd := Vector3(-sin(float(game.player_yaw())), 0.0, -cos(float(game.player_yaw())))
	var res := Rope.find_anchor(at, fwd, game.ground, null, {})
	if not res.ok:
		game.notice(game.ui.say("hud.no_rope_anchor"))
		return false
	grapple_rope.hand_at = func() -> Vector3:
		return game.player.palm("right") if game.player != null else game.player_position() + Vector3.UP * 1.4
	grapple_rope.thrower_yaw = func() -> float: return game.player_yaw()
	grapple_rope.throw(res.anchor, grapple_rope.hand_at.call())
	return true


func _on_grapple_bitten(_top: Vector3) -> void:
	if climb == null or grapple_rope == null: return
	# Remove any previous grapple hold entry and register the newly anchored rope.
	climb.climbs = climb.climbs.filter(func(h): return str(h.get("id", "")) != "_grapple")
	var anc: Dictionary = grapple_rope.anchor
	climb.add_climb({
		"kind": "rope",
		"id": "_grapple",
		"rope": grapple_rope,
		"at": anc.get("foot", Vector3.ZERO),
		"height": float(anc.get("height", 3.0)),
		"normal": anc.get("normal", Vector3.BACK),
		"land": anc.get("land", anc.get("top", Vector3.ZERO)),
	})


func _on_grapple_detached() -> void:
	if climb == null: return
	if climb.active() and _active_hold_id == "_grapple":
		climb.drop()
	climb.climbs = climb.climbs.filter(func(h): return str(h.get("id", "")) != "_grapple")


func on_action(action: String) -> bool:
	if action == "climb": return toggle_climb()
	if action == "rope": return toggle_rope()
	return false


func action_available(action: String) -> bool:
	if action == "climb":
		if climb == null or game.cinema.playing(): return false
		if climb.active(): return true
		if game.active_mechanic() != null and game.active_mechanic() != self: return false
		return _find_nearby_hold(true).ok
	if action == "rope":
		if not _grapple_enabled or grapple_rope == null or game.cinema.playing(): return false
		if climb != null and climb.active(): return false
		if grapple_rope.active(): return true
		var at: Vector3 = game.player_position()
		var fwd := Vector3(-sin(float(game.player_yaw())), 0.0, -cos(float(game.player_yaw())))
		return Rope.find_anchor(at, fwd, game.ground, null, {}).ok
	return true


func action_calls() -> Array:
	var out := []
	if climb != null and not climb.active() and _find_nearby_hold(true).ok:
		out.append("climb")
	return out


func action_shows() -> Dictionary:
	if climb != null and climb.active():
		return {"climb": {"short": "key.climb.drop", "icon": "drop"}}
	return {}


func goal_mark(step: Dictionary) -> Dictionary:
	if str(step.get("kind", "")) != "climb": return {}
	var hold_id := str(step.get("hold", step.get("climb", "")))
	var info: Dictionary = _holds.get(hold_id, {})
	if info.is_empty() and step.has("mark"):
		var target_pt: Vector3 = game._resolve_mark_target(step.mark)
		if target_pt.is_finite():
			# Pick the hold whose landing is closest to the mark on another elevation.
			var best_d := INF
			for hid in _holds:
				var h: Dictionary = _holds[hid]
				if absf(h.land.y - (target_pt.y - 1.5)) < 1.0:
					var d: float = h.land.distance_to(target_pt)
					if d < best_d:
						best_d = d
						info = h
	if info.is_empty(): return {}
	var at: Vector3 = game.player_position()
	var want_end := str(step.get("to", "top"))
	if climb != null and climb.active():
		var dest: Vector3 = info.land if want_end == "top" else info.foot
		return {
			"at": dest + Vector3.UP * 1.4,
			"key": "",
			"label": game.ui.say(step.get("label", info.spot_up if want_end == "top" else info.spot_down)),
			"near": 1.0,
		}
	if want_end == "top" and at.y < info.land.y - 1.0:
		return {
			"at": info.foot + Vector3.UP * 1.4,
			"key": game.keys.cap("climb"),
			"label": game.ui.say(info.spot_up),
			"near": 1.0 if at.distance_to(info.foot) < 12.0 else 0.5,
		}
	if want_end == "bottom" and at.y > info.foot.y + 1.0:
		return {
			"at": info.land + Vector3.UP * 1.4,
			"key": game.keys.cap("climb"),
			"label": game.ui.say(info.spot_down),
			"near": 1.0 if at.distance_to(info.land) < 12.0 else 0.5,
		}
	return {}


func sync_spots() -> void:
	if climb == null or game == null: return
	if game.cinema.playing() or game.line.blocked() or climb.active() or (game.active_mechanic() != null and game.active_mechanic() != self):
		game.spots.clear("climb.")
		return
	var at: Vector3 = game.player_position()
	for hid in _holds:
		var info: Dictionary = _holds[hid]
		var mid_y: float = (info.foot.y + info.land.y) * 0.5
		if at.y < mid_y:
			game.spots.offer("climb.up." + hid, info.foot, info.radius, info.spot_up, toggle_climb, {}, {"action": "use"})
			game.spots.drop("climb.down." + hid)
		else:
			game.spots.offer("climb.down." + hid, info.land, info.radius, info.spot_down, toggle_climb, {}, {"action": "use"})
			game.spots.drop("climb.up." + hid)


func step(dt: float) -> void:
	for hid in _ropes:
		_ropes[hid].step(dt)
	if grapple_rope != null and grapple_rope.active():
		grapple_rope.step(dt)
	if climb == null or not climb.active(): return
	game.view.turn_from_keys(game.keys, "look", "play", dt)
	var wish: Vector2 = game.keys.way("move", "play")
	climb.step(dt, wish.y, wish.x, 1.0 if game.keys.held("run", "play") else 0.0)
	_last_pos = climb.position
	_last_yaw = climb.yaw
	game.walker.body = climb.position


func _on_climb_finished(at: Vector3, _crouched: bool) -> void:
	_last_pos = at
	if climb != null: _last_yaw = climb.yaw
	if _active_hold_id != "":
		_climbed[_active_hold_id] = true
		_last_climb_completed_id = _active_hold_id
	_active_hold_id = ""


func _on_climb_ended(at: Vector3) -> void:
	_last_pos = at
	if climb != null: _last_yaw = climb.yaw
	_active_hold_id = ""


func has_player() -> bool:
	return climb != null and climb.active()


func player_position() -> Vector3:
	return climb.position if (climb != null and climb.active()) else _last_pos


func player_yaw() -> float:
	return climb.yaw if (climb != null and climb.active()) else _last_yaw


func player_velocity() -> Vector3:
	return climb.velocity if (climb != null and climb.active()) else Vector3.ZERO


func can_save() -> bool:
	return climb == null or not climb.active()


func snapshot() -> Dictionary:
	return {"climbed": _climbed.keys()}


func restore(data: Dictionary) -> void:
	_climbed.clear()
	_last_climb_completed_id = ""
	var raw: Variant = data.get("climbed", [])
	if raw is Array:
		for item in raw:
			if item is String and item != "": _climbed[item] = true


func let_go(reason: String) -> void:
	if climb != null and climb.active():
		climb.abort()
		_last_pos = climb.position
		_last_yaw = climb.yaw
	_active_hold_id = ""
	if reason == "reset":
		_climbed.clear()
		_last_climb_completed_id = ""
		if grapple_rope != null and grapple_rope.active():
			grapple_rope.stow()
	if game != null and game.spots != null:
		game.spots.clear("climb.")


func dispose() -> void:
	super.dispose()
	for node in _visuals:
		if is_instance_valid(node): node.queue_free()
	_visuals.clear()
	for hid in _ropes:
		if is_instance_valid(_ropes[hid]): _ropes[hid].queue_free()
	_ropes.clear()
	if is_instance_valid(grapple_rope): grapple_rope.queue_free()
	grapple_rope = null
	climb = null

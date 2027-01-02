extends "mechanic.gd"
## Thin adapter over `fighting/host.gd` and `fighting/lesson.gd`:
## close-quarters fights and sparring lessons declared in `place.json` `"fights"`
## and/or inline on `kind:fight` / `kind:fight_lesson` steps, with outcome branching
## (`win` / `lose` results, `fight_won` / `fight_lost` / `lesson_done` conditions),
## keys/gamepad/touch, fight camera framing, and non-lethal defaults.
## Nobody dies unless the data explicitly sets `"lethal": true`.

const FightHost := preload("../../fighting/host.gd")
const StandIn := preload("../../people/standin.gd")
const Screen := preload("../../interface/screen.gd")

const START_RADIUS := 3.2

var host: FightHost = null
var _presets := {} # id -> Dictionary
var _active := false
var _active_id := ""
var _active_step := {}
var _is_lesson := false
var _outcome := "" # "", "won", "lost"
var _won_ids := {}
var _lost_ids := {}
var _lessons_done := {}
var _pressed := {}
var _temp_rivals: Array[Node] = []
var _last_pos := Vector3.ZERO
var _last_yaw := 0.0
var _pending_spot := {} # {id, at, label, spec, step}


func setup(host_game: Node3D, cfg: Dictionary, place_data: Dictionary) -> void:
	super.setup(host_game, cfg, place_data)
	id = "fight"
	_ingest_presets(place_data.get("fights"))
	_ingest_presets(cfg.get("fights"))


func _ingest_presets(raw: Variant) -> void:
	if raw is Dictionary:
		for fid in raw:
			if raw[fid] is Dictionary:
				var row: Dictionary = raw[fid].duplicate(true)
				if not row.has("id"): row["id"] = str(fid)
				_presets[str(fid)] = row
	elif raw is Array:
		for i in raw.size():
			if raw[i] is Dictionary:
				var row: Dictionary = raw[i].duplicate(true)
				var fid := str(row.get("id", "fight_%d" % i))
				row["id"] = fid
				_presets[fid] = row


func keys() -> Array:
	return [
		{
			"id": "strike", "keys": [KEY_F], "mouse": [MOUSE_BUTTON_LEFT], "pad": [JOY_BUTTON_X],
			"group": "key.group.move", "says": "key.strike", "in": ["fight"],
			"touch": "main", "icon": "fist", "short": "key.strike.short",
			"when": func() -> bool: return _active,
		},
		{
			"id": "heavy", "keys": [KEY_R], "pad": [JOY_BUTTON_Y],
			"group": "key.group.move", "says": "key.heavy", "in": ["fight"],
			"touch": "near", "icon": "impact", "short": "key.heavy.short",
			"when": func() -> bool: return _active,
		},
		{
			"id": "counter", "keys": [KEY_C], "mouse": [MOUSE_BUTTON_RIGHT], "pad": [JOY_BUTTON_B],
			"group": "key.group.move", "says": "key.counter", "in": ["fight"],
			"touch": "near", "icon": "shield", "short": "key.counter.short",
			"when": func() -> bool: return _active,
		},
		{
			"id": "dodge", "keys": [KEY_SPACE], "pad": [JOY_BUTTON_A],
			"group": "key.group.move", "says": "key.dodge", "in": ["fight"],
			"touch": "near", "icon": "dodge", "short": "key.dodge.short",
			"when": func() -> bool: return _active,
		},
		{
			"id": "grab", "keys": [KEY_G], "pad": [JOY_BUTTON_RIGHT_SHOULDER],
			"group": "key.group.move", "says": "key.grab", "in": ["fight"],
			"touch": "far", "icon": "grab", "short": "key.grab.short",
			"when": func() -> bool: return _active,
		},
		{
			"id": "disarm", "keys": [KEY_V], "pad": [JOY_BUTTON_LEFT_SHOULDER],
			"group": "key.group.move", "says": "key.disarm", "in": ["fight"],
			"touch": "far", "icon": "disarm", "short": "key.disarm.short",
			"when": func() -> bool: return _active,
		},
	]


func shared_key_states() -> Dictionary:
	return {"move": ["fight"], "look": ["fight"], "tips": ["fight"]}


func words() -> Dictionary:
	return {
		"key.strike": {"en": "Strike", "vi": "Đánh"},
		"key.strike.short": {"en": "Strike", "vi": "Đánh"},
		"key.heavy": {"en": "Heavy blow", "vi": "Đòn mạnh"},
		"key.heavy.short": {"en": "Heavy", "vi": "Mạnh"},
		"key.counter": {"en": "Counter / guard", "vi": "Đỡ / phản đòn"},
		"key.counter.short": {"en": "Guard", "vi": "Đỡ"},
		"key.dodge": {"en": "Dodge", "vi": "Né"},
		"key.dodge.short": {"en": "Dodge", "vi": "Né"},
		"key.grab": {"en": "Grab / throw", "vi": "Giữ / quật"},
		"key.grab.short": {"en": "Grab", "vi": "Giữ"},
		"key.disarm": {"en": "Disarm", "vi": "Tước vũ khí"},
		"key.disarm.short": {"en": "Disarm", "vi": "Tước"},
		"spot.fight": {"en": "Fight", "vi": "Đấu"},
		"spot.spar": {"en": "Spar", "vi": "Đấu tập"},
		"hud.fight_won": {"en": "Bout won", "vi": "Thắng trận"},
		"hud.fight_lost": {"en": "Beaten", "vi": "Thua trận"},
		"hud.lesson_done": {"en": "Drill mastered", "vi": "Hoàn thành bài tập"},
	}


func steps() -> Dictionary:
	return {"kind:fight": _run_fight_step, "kind:fight_lesson": _run_fight_step}


func _resolve_spec(step: Dictionary) -> Dictionary:
	var out := {}
	var fid := str(step.get("fight", ""))
	if fid != "" and _presets.has(fid):
		out = (_presets[fid] as Dictionary).duplicate(true)
	for k in ["style", "bounds", "lethal", "rivals", "lesson", "seats", "player_wind", "use_ragdoll", "auto_start"]:
		if step.has(k): out[k] = step[k]
	out["id"] = fid if fid != "" else str(step.get("id", "fight"))
	if str(step.get("kind", "")) == "fight_lesson" and not out.has("lesson"):
		out["lesson"] = {"kind": "form", "target_form": "jab", "required": 2, "sparring": true}
	return out


func _step_spot_pos(step: Dictionary) -> Vector3:
	if step.has("mark") and step.mark is Dictionary:
		var pt: Vector3 = game._resolve_mark_target(step.mark)
		if pt.is_finite(): return pt - Vector3.UP * 1.5
	if step.has("place") and step.place is String:
		var pt: Vector3 = game.place_point(str(step.place))
		if pt.is_finite(): return pt
	return Vector3.INF


func _run_fight_step(run: int) -> void:
	var step: Dictionary = game.host.current_step()
	var spec := _resolve_spec(step)
	var spot_pos := _step_spot_pos(step)
	var is_lesson := spec.has("lesson") and spec.lesson is Dictionary
	var lbl := str(step.get("label", "spot.spar" if is_lesson else "spot.fight"))
	var auto_go := bool(spec.get("auto_start", not spot_pos.is_finite()))
	var began := false
	_pending_spot = {}
	while game.host.is_live(run):
		if not began:
			if auto_go and game.line.is_open() and not game.cinema.playing():
				if start_fight(spec, step): began = true
			elif spot_pos.is_finite():
				_pending_spot = {"id": spec.id, "at": spot_pos, "label": lbl, "radius": float(step.get("radius", START_RADIUS)), "spec": spec, "step": step}
				if _active and _active_id == spec.id:
					began = true
					_pending_spot = {}
		else:
			if not _active and _outcome != "":
				_pending_spot = {}
				var won := _outcome == "won"
				if won:
					var fid := str(step.get("fact", ""))
					if fid != "": game.line.set_fact(fid)
					if step.has("win") and step.win is Array:
						game.line.apply(step.win)
					game.notice(game.ui.say("hud.lesson_done" if is_lesson else "hud.fight_won"))
				else:
					if step.has("lose") and step.lose is Array:
						game.line.apply(step.lose)
					game.notice(game.ui.say("hud.fight_lost"))
				game.line.tick(0.0)
				game.save_slot("auto")
				return
			elif not _active:
				# Interrupted (scene/reset/load): allow restarting the bout cleanly.
				began = false
		if not await game.host.later(run):
			_pending_spot = {}
			return
	_pending_spot = {}


func start_fight(spec: Dictionary, step := {}) -> bool:
	if game == null or game.player == null or game.cinema.playing(): return false
	if _active: return false
	if game.active_mechanic() != null and game.active_mechanic() != self: return false

	var h := FightHost.new()
	h.allow_lethal = bool(spec.get("lethal", config.get("lethal", false)))
	h.use_ragdoll = bool(spec.get("use_ragdoll", config.get("use_ragdoll", false)))
	h.floor_at = game.ground_height_at
	h.camera = game.camera
	if spec.has("bounds") and spec.bounds is Array and spec.bounds.size() >= 4:
		var b: Array = spec.bounds
		h.bounds = Rect2(Vector2(float(b[0]), float(b[1])), Vector2(float(b[2]), float(b[3])))
	if spec.has("seats") and spec.seats is Array:
		var seat_list: Array[Transform3D] = []
		for srow in spec.seats:
			if srow is Dictionary:
				var sat: Vector3 = game.place_point(str(srow.place)) if srow.has("place") else game.vec3(srow.get("at"), Vector3.ZERO)
				seat_list.append(Transform3D(Basis(Vector3.UP, float(srow.get("yaw", 0.0))), sat))
		h.seats = seat_list
	game.add_child(h)
	h.set_style(str(spec.get("style", config.get("style", "boxing"))))

	var p_at: Vector3 = game.player_position()
	var p_yaw: float = game.player_yaw()
	_last_pos = p_at
	_last_yaw = p_yaw
	var p_f = h.add_fighter({
		"id": "player", "person": game.player, "side": 0,
		"at": p_at, "yaw": p_yaw,
		"wind": float(spec.get("player_wind", 100.0)),
		"use_ragdoll": h.use_ragdoll,
	})
	if p_f == null:
		h.queue_free()
		return false

	var rivals_raw: Array = spec.get("rivals", []) if spec.get("rivals") is Array else []
	if rivals_raw.is_empty():
		rivals_raw = [{"id": "rival_0", "at": [p_at.x, p_at.y, p_at.z - 2.2], "yaw": PI}]
	for i in rivals_raw.size():
		var r: Dictionary = rivals_raw[i] if rivals_raw[i] is Dictionary else {}
		var rid := str(r.get("who", r.get("id", "rival_%d" % i)))
		var r_at: Vector3 = game.place_point(str(r.place)) if r.has("place") else game.vec3(r.get("at"), p_at + Basis(Vector3.UP, p_yaw) * Vector3(float(i) * 1.4 - 0.7 * float(rivals_raw.size() - 1), 0.0, -2.2))
		if not r_at.is_finite(): r_at = p_at + Vector3(0.0, 0.0, -2.2)
		r_at.y = game.ground_height_at(r_at)
		var r_yaw := float(r.get("yaw", atan2(-(p_at.x - r_at.x), -(p_at.z - r_at.z))))
		var fspec := {
			"id": rid, "side": 1, "at": r_at, "yaw": r_yaw,
			"wind": float(r.get("wind", 60.0)),
			"rounds": int(r.get("rounds", 1)),
			"outcome": str(r.get("outcome", "sit")),
			"use_ragdoll": h.use_ragdoll,
		}
		if r.has("prop") and str(r.prop) != "": fspec["prop"] = str(r.prop)
		if r.has("repertoire") and r.repertoire is Dictionary: fspec["repertoire"] = r.repertoire
		var borrowed: Node3D = game.cast_host.cast_nodes.get(rid)
		if borrowed != null and is_instance_valid(borrowed) and borrowed.get_parent() == game:
			fspec["person"] = borrowed
		else:
			var temp_book := StandIn.new({rid: r})
			var temp_fig: Node3D = temp_book.figure({"like": rid})
			if temp_fig != null:
				game.add_child(temp_fig)
				_temp_rivals.append(temp_fig)
				fspec["figure"] = temp_fig
		h.add_fighter(fspec)

	host = h
	_active = true
	_active_id = str(spec.get("id", "fight"))
	_active_step = step
	_outcome = ""
	_pressed.clear()
	_is_lesson = spec.has("lesson") and spec.lesson is Dictionary
	if not game.claim_player(self):
		_finish_host("")
		return false
	if _is_lesson:
		var lspec: Dictionary = (spec.lesson as Dictionary).duplicate(true)
		var l = host.start_lesson(lspec)
		if l != null:
			l.completed.connect(_on_lesson_completed)
	game.moved = true
	return true


func _on_lesson_completed(won: bool) -> void:
	if not _active: return
	_complete_fight("won" if won else "lost")


func _complete_fight(res: String) -> void:
	var fid := _active_id
	_outcome = res
	if res == "won":
		_won_ids[fid] = true
		if _is_lesson: _lessons_done[fid] = true
	elif res == "lost":
		_lost_ids[fid] = true
	_finish_host(res)
	if game != null and game.active_mechanic() == self:
		game.release_player("ended", _last_pos, _last_yaw)


func _finish_host(keep_outcome: String) -> void:
	if host != null and is_instance_valid(host):
		if is_instance_valid(host.player) and host.player.is_inside_tree():
			_last_pos = host.player.global_position
			_last_yaw = host.player.rotation.y
		host.end_fight()
		host.queue_free()
	host = null
	for n in _temp_rivals:
		if is_instance_valid(n): n.queue_free()
	_temp_rivals.clear()
	_active = false
	_pressed.clear()
	if keep_outcome == "":
		_outcome = ""


func ask(w: PackedStringArray) -> bool:
	if w.is_empty(): return false
	match w[0]:
		"fighting":
			return _active
		"fight_won":
			return _won_ids.has(w[1]) if w.size() >= 2 else (not _won_ids.is_empty() or _outcome == "won")
		"fight_lost":
			return _lost_ids.has(w[1]) if w.size() >= 2 else (not _lost_ids.is_empty() or _outcome == "lost")
		"lesson_done":
			return _lessons_done.has(w[1]) if w.size() >= 2 else not _lessons_done.is_empty()
	return false


func perform(w: PackedStringArray) -> bool:
	if w.is_empty(): return false
	if w[0] == "start_fight" and w.size() >= 2 and _presets.has(w[1]):
		start_fight(_presets[w[1]])
		return true
	if w[0] == "end_fight":
		if _active:
			_finish_host("")
			if game != null and game.active_mechanic() == self:
				game.release_player("leave", _last_pos, _last_yaw)
		return true
	return false


func on_action(action: String) -> bool:
	if not _active or game == null or game.cinema.playing() or Screen.any_open(): return false
	if action in ["strike", "heavy", "counter", "dodge", "grab", "disarm"]:
		_pressed[action] = true
		return true
	return false


func action_available(action: String) -> bool:
	if action in ["strike", "heavy", "counter", "dodge", "grab", "disarm"]:
		return _active and not Screen.any_open()
	return true


func goal_mark(step: Dictionary) -> Dictionary:
	if _active and str(step.get("kind", "")) in ["fight", "fight_lesson"]:
		return {"hide": true}
	return {}


func sync_spots() -> void:
	if game == null: return
	if _active or _pending_spot.is_empty() or game.cinema.playing() or game.line.blocked() or game.active_mechanic() != null:
		game.spots.clear("fight.")
		return
	var sp: Dictionary = _pending_spot
	game.spots.offer("fight.start." + str(sp.id), sp.at, float(sp.radius), str(sp.label),
		func() -> void: start_fight(sp.spec, sp.step), {}, {"action": "use"})


func step(dt: float) -> void:
	var safe_dt := minf(dt, 0.1)
	if safe_dt <= 0.0 or not _active: return
	if host == null or not is_instance_valid(host) or not is_instance_valid(host.player):
		_finish_host("")
		return
	host.screen_open = Screen.any_open()
	if host.screen_open:
		_pressed.clear()
		return
	game.view.turn_from_keys(game.keys, "look", "fight", safe_dt)
	var wish: Vector2 = game.keys.way("move", "fight")
	var move_world := Vector3.ZERO
	if wish.length_squared() > 0.001:
		var fwd := -Basis(Vector3.UP, game.view.yaw).z
		var right := Basis(Vector3.UP, game.view.yaw).x
		move_world = (fwd * wish.y + right * wish.x)
		if move_world.length() > 1.0: move_world = move_world.normalized()
		game.moved = true

	var p_copy := _pressed.duplicate()
	_pressed.clear()
	var held := {
		"counter": game.keys.held("counter", "fight"),
		"sprint": game.keys.held("run", "fight"),
		"shield": game.keys.held("grab", "fight"),
	}
	host.step(safe_dt, {"move": move_world, "pressed": p_copy, "held": held})
	if not _active or host == null or not is_instance_valid(host) or not is_instance_valid(host.player):
		return

	_last_pos = host.player.global_position
	_last_yaw = host.player.rotation.y
	game.walker.body = _last_pos

	if not _is_lesson:
		if host.player.beaten:
			_complete_fight("lost")
		elif host.standing().is_empty():
			_complete_fight("won")


func has_player() -> bool:
	return _active and host != null and is_instance_valid(host) and is_instance_valid(host.player)


func input_state() -> String:
	return "fight" if has_player() else "play"


func player_position() -> Vector3:
	if has_player() and host.player.is_inside_tree():
		return host.player.global_position
	return _last_pos


func player_yaw() -> float:
	if has_player(): return host.player.rotation.y
	return _last_yaw


func player_velocity() -> Vector3:
	if has_player(): return host.player.velocity
	return Vector3.ZERO


func player_subject() -> Node3D:
	return host.player if has_player() else (game.player if game != null else null)


func camera_mode() -> String:
	return "fight"


func camera_state() -> Dictionary:
	if not has_player(): return {}
	var opps := []
	for r in host.standing():
		if is_instance_valid(r): opps.append(r)
	return {"opponents": opps}


func can_save() -> bool:
	return not _active


func snapshot() -> Dictionary:
	return {
		"won": _won_ids.keys(),
		"lost": _lost_ids.keys(),
		"lessons": _lessons_done.keys(),
		"last_outcome": _outcome,
	}


func restore(data: Dictionary) -> void:
	_won_ids.clear()
	_lost_ids.clear()
	_lessons_done.clear()
	for id_raw in data.get("won", []): _won_ids[str(id_raw)] = true
	for id_raw in data.get("lost", []): _lost_ids[str(id_raw)] = true
	for id_raw in data.get("lessons", []): _lessons_done[str(id_raw)] = true
	_outcome = str(data.get("last_outcome", ""))


func let_go(_reason: String) -> void:
	if _active or host != null:
		_finish_host("")
	_pending_spot = {}
	if game != null and game.spots != null:
		game.spots.clear("fight.")


func dispose() -> void:
	let_go("leave")
	game = null

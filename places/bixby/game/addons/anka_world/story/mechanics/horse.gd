extends "mechanic.gd"
## Thin adapter over `horses/mount.gd`, `horses/rider.gd`, and `horses/reins.gd`:
## rideable horses, mules and oxen declared in `place.json` `"horses"` rows,
## with keys, gamepad, touch buttons, spots, `kind:ride_horse` / `kind:horse` steps,
## conditions (`riding_horse`, `on_horse`, `horse_at`), results (`summon_horse`),
## save/restore, and clean handover. No horse physics or riding poses live here.

const Mount := preload("../../horses/mount.gd")
const Rider := preload("../../horses/rider.gd")
const Reins := preload("../../horses/reins.gd")

const MOUNT_RADIUS := 2.6
const DISMOUNT_MAX_SPEED := 1.4

var _horses := {} # id -> {id, kind, mount, rider, reins, initial_at, initial_yaw, radius}
var _order: Array[String] = []
var _active_id := ""
var _last_pos := Vector3.ZERO
var _last_yaw := 0.0
var _reins_active := false


func setup(host_game: Node3D, cfg: Dictionary, place_data: Dictionary) -> void:
	super.setup(host_game, cfg, place_data)
	id = "horse"
	var rows: Array = []
	if place_data.has("horses") and place_data.horses is Array:
		rows.append_array(place_data.horses)
	if cfg.has("horses") and cfg.horses is Array:
		rows.append_array(cfg.horses)
	for i in rows.size():
		if rows[i] is Dictionary:
			_add_horse(rows[i], i)


func _add_horse(raw: Dictionary, idx: int) -> void:
	var hid := str(raw.get("id", "horse_%d" % idx))
	if hid == "" or _horses.has(hid): return
	var hkind := str(raw.get("kind", "courier"))
	var seed_val := int(raw.get("seed", idx + 1))
	var coat := str(raw.get("coat", ""))
	var at: Vector3 = game.place_point(str(raw.place)) if raw.has("place") else game.vec3(raw.get("at"), Vector3.ZERO)
	if not at.is_finite(): at = Vector3.ZERO
	var gy: float = game.ground_height_at(at)
	at.y = gy
	var yaw := float(raw.get("yaw", 0.0))

	var m := Mount.new()
	m.use_physics = bool(raw.get("use_physics", config.get("use_physics", false)))
	m.tires = bool(raw.get("tires", config.get("tires", true)))
	if raw.has("max_speed"): m.max_speed = float(raw.max_speed)
	if raw.has("stamina_seconds"): m.stamina_seconds = float(raw.stamina_seconds)
	m.floor_at = game.ground_height_at
	m.on_hoof = func(_foot: int, pos: Vector3, hard: float) -> void:
		if game != null and game.voices != null and game.voices.bank != null and game.voices.bank.has("hoof"):
			game.voices.play("hoof", 58.0 + 14.0 * clampf(hard, 0.0, 1.0), pos)
	game.add_child(m)
	m.setup(hkind, seed_val, game.ground, coat)
	m.put(at, yaw)

	var rider: Rider = null
	var reins: Reins = null
	if game.player != null:
		rider = Rider.new(m, game.player)
		reins = Reins.new(m.body, game.player)
		game.add_child(reins)
		reins.update()

	_horses[hid] = {
		"id": hid,
		"kind": hkind,
		"mount": m,
		"rider": rider,
		"reins": reins,
		"initial_at": m.global_position,
		"initial_yaw": yaw,
		"radius": float(raw.get("radius", MOUNT_RADIUS)),
	}
	_order.append(hid)


func keys() -> Array:
	return [
		{
			"id": "mount", "keys": [KEY_R], "pad": [JOY_BUTTON_RIGHT_STICK],
			"group": "key.group.move", "says": "key.mount", "in": ["play", "horse"],
			"touch": "far", "icon": "horse", "short": "key.mount.short",
			"when": func() -> bool: return action_available("mount"),
		},
		{
			"id": "horse_jump", "keys": [KEY_SPACE], "pad": [JOY_BUTTON_Y],
			"group": "key.group.move", "says": "key.horse_jump", "in": ["horse"],
			"touch": "near", "icon": "jump", "short": "key.horse_jump.short",
			"when": func() -> bool: return action_available("horse_jump"),
		},
	]


func shared_key_states() -> Dictionary:
	return {"move": ["horse"], "look": ["horse"], "run": ["horse"], "use": ["horse"], "tips": ["horse"]}


func words() -> Dictionary:
	return {
		"key.mount": {"en": "Mount / dismount", "vi": "Lên / xuống ngựa"},
		"key.mount.short": {"en": "Mount", "vi": "Lên ngựa"},
		"key.dismount": {"en": "Dismount", "vi": "Xuống ngựa"},
		"key.horse_jump": {"en": "Jump", "vi": "Nhảy"},
		"key.horse_jump.short": {"en": "Jump", "vi": "Nhảy"},
		"spot.mount_horse": {"en": "Mount horse", "vi": "Lên ngựa"},
		"hud.cannot_dismount": {"en": "Slow down before dismounting", "vi": "Giảm tốc trước khi xuống ngựa"},
	}


func steps() -> Dictionary:
	return {"kind:ride_horse": _run_ride_step, "kind:horse": _run_ride_step}


func _step_target_point(step: Dictionary) -> Vector3:
	for k in ["ride_to", "place"]:
		if step.has(k) and step[k] is String:
			var pt: Vector3 = game.place_point(str(step[k]))
			if pt.is_finite(): return pt
	if step.has("mark") and step.mark is Dictionary:
		var pt: Vector3 = game._resolve_mark_target(step.mark)
		if pt.is_finite(): return pt - Vector3.UP * 1.5
	return Vector3.INF


func _run_ride_step(run: int) -> void:
	var step: Dictionary = game.host.current_step()
	var want_hid := str(step.get("horse", ""))
	var target := _step_target_point(step)
	var radius := float(step.get("radius", 4.0))
	var need_dismount := bool(step.get("dismount", false))
	while game.host.is_live(run):
		if target.is_finite():
			var check_ids: Array = [want_hid] if want_hid != "" else _order
			for hid in check_ids:
				if not _horses.has(hid): continue
				var h: Dictionary = _horses[hid]
				if not is_instance_valid(h.mount): continue
				var dist := Vector2(h.mount.global_position.x - target.x, h.mount.global_position.z - target.z).length()
				var mount_ok: bool = (_active_id != hid) if need_dismount else (_active_id == hid and h.rider != null and h.rider.seated())
				if dist <= radius and mount_ok and game.line.is_open():
					var fid := str(step.get("fact", ""))
					if fid != "": game.line.set_fact(fid)
					game.line.tick(0.0)
					game.save_slot("auto")
					return
		elif _active_id != "" and (want_hid == "" or _active_id == want_hid):
			var h: Dictionary = _horses[_active_id]
			if h.rider != null and h.rider.seated() and game.line.is_open():
				var fid := str(step.get("fact", ""))
				if fid != "": game.line.set_fact(fid)
				game.line.tick(0.0)
				game.save_slot("auto")
				return
		if not await game.host.later(run): return


func ask(w: PackedStringArray) -> bool:
	if w.is_empty(): return false
	match w[0]:
		"riding_horse":
			return has_player()
		"on_horse":
			if not has_player(): return false
			return w.size() < 2 or _active_id == w[1]
		"horse_at":
			if w.size() < 3 or not _horses.has(w[1]): return false
			var h: Dictionary = _horses[w[1]]
			if not is_instance_valid(h.mount): return false
			var target: Vector3 = game.place_point(w[2])
			if not target.is_finite(): return false
			var rad := float(w[3]) if w.size() >= 4 else 4.0
			return Vector2(h.mount.global_position.x - target.x, h.mount.global_position.z - target.z).length() <= rad
	return false


func perform(w: PackedStringArray) -> bool:
	if w.size() >= 3 and w[0] == "summon_horse" and _horses.has(w[1]):
		var h: Dictionary = _horses[w[1]]
		if not is_instance_valid(h.mount): return true
		var at: Vector3 = game.place_point(w[2])
		if at.is_finite():
			if _active_id == w[1]:
				dismount_horse(true)
			var yaw: float = float(h.mount.yaw)
			var prow: Variant = game.place.get("places", {}).get(w[2])
			if prow is Dictionary and prow.has("yaw"): yaw = float(prow.yaw)
			h.mount.put(at, yaw)
		return true
	return false


func _nearest_horse_id(at: Vector3) -> String:
	var best_id := ""
	var best_d := INF
	for hid in _order:
		var h: Dictionary = _horses[hid]
		if not is_instance_valid(h.mount): continue
		var d := Vector2(h.mount.global_position.x - at.x, h.mount.global_position.z - at.z).length()
		if d <= float(h.radius) and d < best_d:
			best_d = d
			best_id = hid
	return best_id


func mount_horse(hid := "") -> bool:
	if game == null or game.cinema.playing(): return false
	if _active_id != "": return false
	if game.active_mechanic() != null and game.active_mechanic() != self: return false
	var target_id: String = hid if (hid != "" and _horses.has(hid)) else _nearest_horse_id(game.player_position())
	if target_id == "": return false
	var h: Dictionary = _horses[target_id]
	if not is_instance_valid(h.mount) or h.rider == null: return false
	var side := -1.0
	var local_p: Vector3 = h.mount.global_transform.affine_inverse() * game.player_position()
	if local_p.x > 0.0: side = 1.0
	if not h.rider.mount(side): return false
	_active_id = target_id
	if not game.claim_player(self):
		h.rider.dismount_now()
		_active_id = ""
		return false
	_last_pos = h.mount.global_position
	_last_yaw = float(h.mount.yaw)
	game.moved = true
	return true


func dismount_horse(force := false) -> bool:
	if _active_id == "" or not _horses.has(_active_id): return false
	var h: Dictionary = _horses[_active_id]
	if not is_instance_valid(h.mount):
		game.release_player("gone", _last_pos, _last_yaw)
		return true
	if not force and absf(float(h.mount.speed)) > DISMOUNT_MAX_SPEED and h.rider.seated():
		game.notice(game.ui.say("hud.cannot_dismount"))
		return false
	if force:
		if h.rider != null and h.rider.active():
			h.rider.dismount_now()
		var out_pos: Vector3 = game.player.global_position if game.player != null else h.mount.beside(-1.0)
		var out_yaw: float = game.player.rotation.y if game.player != null else float(h.mount.yaw)
		game.release_player("leave", out_pos, out_yaw)
		return true
	if h.rider != null:
		h.rider.dismount()
	return true


func on_action(action: String) -> bool:
	if game == null or game.cinema.playing() or game.line.blocked(): return false
	if action == "mount":
		if _active_id != "":
			dismount_horse(false)
			return true
		if game.active_mechanic() != null: return false
		return mount_horse("")
	if action == "horse_jump" and _active_id != "" and _horses.has(_active_id):
		var h: Dictionary = _horses[_active_id]
		if is_instance_valid(h.mount) and h.rider != null and h.rider.seated():
			h.mount.jump()
			return true
	return false


func action_available(action: String) -> bool:
	if game == null or game.cinema.playing() or game.line.blocked(): return false
	if action == "mount":
		if _active_id != "": return true
		if game.active_mechanic() != null: return false
		return _nearest_horse_id(game.player_position()) != ""
	if action == "horse_jump":
		if _active_id == "" or not _horses.has(_active_id): return false
		var h: Dictionary = _horses[_active_id]
		return is_instance_valid(h.mount) and h.rider != null and h.rider.seated()
	return true


func action_calls() -> Array:
	if game == null: return []
	if _active_id == "" and _nearest_horse_id(game.player_position()) != "":
		return ["mount"]
	return []


func action_shows() -> Dictionary:
	if _active_id != "":
		return {"mount": {"short": "key.dismount", "icon": "drop"}}
	return {}


func goal_mark(step: Dictionary) -> Dictionary:
	var skind := str(step.get("kind", ""))
	if skind not in ["ride_horse", "horse"]: return {}
	var want_hid := str(step.get("horse", ""))
	var at: Vector3 = game.player_position()
	if _active_id == "" or (want_hid != "" and _active_id != want_hid):
		var tid: String = want_hid if (want_hid != "" and _horses.has(want_hid)) else (str(_order[0]) if not _order.is_empty() else "")
		if tid == "" or not _horses.has(tid): return {}
		var h: Dictionary = _horses[tid]
		if not is_instance_valid(h.mount): return {}
		var hpos: Vector3 = h.mount.global_position + Vector3.UP * 1.7
		return {
			"at": hpos,
			"key": game.keys.cap("mount"),
			"label": game.ui.say("spot.mount_horse"),
			"near": 1.0 if at.distance_to(hpos) < 10.0 else 0.5,
		}
	var dest := _step_target_point(step)
	if not dest.is_finite(): return {}
	return {
		"at": dest + Vector3.UP * 1.8,
		"key": "",
		"label": game.ui.say(step.get("label", step.get("text", ""))),
		"near": 1.0 if at.distance_to(dest) < 16.0 else 0.5,
	}


func sync_spots() -> void:
	if game == null: return
	if game.cinema.playing() or game.line.blocked() or _active_id != "" or (game.active_mechanic() != null and game.active_mechanic() != self):
		game.spots.clear("horse.")
		return
	for hid in _order:
		var h: Dictionary = _horses[hid]
		if not is_instance_valid(h.mount):
			game.spots.drop("horse.mount." + hid)
			continue
		game.spots.offer("horse.mount." + hid, h.mount.global_position, float(h.radius), "spot.mount_horse", mount_horse.bind(hid), {}, {"action": "use"})


func step(dt: float) -> void:
	var safe_dt := minf(dt, 0.1)
	if safe_dt <= 0.0: return
	if _active_id != "":
		if not _horses.has(_active_id) or not is_instance_valid(_horses[_active_id].mount):
			game.release_player("gone", _last_pos, _last_yaw)
			return
		var h: Dictionary = _horses[_active_id]
		var st := input_state()
		game.view.turn_from_keys(game.keys, "look", st, safe_dt)
		var wish: Vector2 = game.keys.way("move", st)
		var spur := 1.0 if game.keys.held("run", st) else 0.0
		var go := clampf(wish.y, -1.0, 1.0)
		var turn := clampf(-wish.x, -1.0, 1.0)
		if wish.length_squared() > 0.01: game.moved = true

		h.mount.drive(safe_dt, go, turn, spur, false)
		h.rider.step(safe_dt)
		if is_instance_valid(h.reins):
			h.reins.update()

		if not h.rider.active():
			_last_pos = game.player.global_position if game.player != null else h.mount.beside(-1.0)
			_last_yaw = game.player.rotation.y if game.player != null else float(h.mount.yaw)
			_active_id = ""
			return

		_last_pos = h.mount.global_position
		_last_yaw = float(h.mount.yaw)
		game.walker.body = _last_pos

	# Idle horses breathe and settle cleanly in place.
	for hid in _order:
		if hid == _active_id: continue
		var h: Dictionary = _horses[hid]
		if not is_instance_valid(h.mount): continue
		h.mount.drive(safe_dt, 0.0, 0.0, 0.0, true)
		if is_instance_valid(h.reins):
			h.reins.update()


func has_player() -> bool:
	return _active_id != "" and _horses.has(_active_id) and is_instance_valid(_horses[_active_id].mount)


func input_state() -> String:
	return "horse" if has_player() else "play"


func player_position() -> Vector3:
	if has_player():
		var m: Node3D = _horses[_active_id].mount
		return m.global_position if m.is_inside_tree() else m.position
	return _last_pos


func player_yaw() -> float:
	if has_player(): return float(_horses[_active_id].mount.yaw)
	return _last_yaw


func player_velocity() -> Vector3:
	if not has_player(): return Vector3.ZERO
	var m: Mount = _horses[_active_id].mount
	return m.forward() * float(m.speed)


func player_subject() -> Node3D:
	return game.player if game != null else null


func player_seated() -> bool:
	return has_player()


func camera_mode() -> String:
	return "ride"


func can_save() -> bool:
	if not has_player(): return true
	var h: Dictionary = _horses[_active_id]
	if h.rider != null and not h.rider.seated(): return false
	if is_instance_valid(h.mount):
		if h.mount.flying or absf(float(h.mount.speed)) > DISMOUNT_MAX_SPEED:
			return false
	return true


func snapshot() -> Dictionary:
	var hs := {}
	for hid in _order:
		var h: Dictionary = _horses[hid]
		if not is_instance_valid(h.mount): continue
		var p: Vector3 = h.mount.global_position
		hs[hid] = {"at": [p.x, p.y, p.z], "yaw": float(h.mount.yaw), "wind": float(h.mount.wind)}
	return {"horses": hs, "active": _active_id}


func restore(data: Dictionary) -> void:
	var hs: Variant = data.get("horses", {})
	if hs is Dictionary:
		for hid in hs:
			if not _horses.has(hid) or not hs[hid] is Dictionary: continue
			var h: Dictionary = _horses[hid]
			if not is_instance_valid(h.mount): continue
			var row: Dictionary = hs[hid]
			var at: Vector3 = game.vec3(row.get("at"), h.initial_at)
			var yaw := float(row.get("yaw", h.initial_yaw))
			h.mount.put(at, yaw)
			if row.has("wind"): h.mount.wind = clampf(float(row.wind), 0.0, 1.0)
	var active_saved := str(data.get("active", ""))
	if active_saved != "" and _horses.has(active_saved):
		var h: Dictionary = _horses[active_saved]
		if is_instance_valid(h.mount) and h.rider != null:
			if h.rider.mount(-1.0):
				_active_id = active_saved
				if game.claim_player(self):
					h.rider.step(h.rider.up_time + 0.1)
					if is_instance_valid(h.reins): h.reins.update()
					_last_pos = h.mount.global_position
					_last_yaw = float(h.mount.yaw)
				else:
					h.rider.dismount_now()
					_active_id = ""


func let_go(reason: String) -> void:
	if _active_id != "" and _horses.has(_active_id):
		var h: Dictionary = _horses[_active_id]
		var in_tree: bool = is_instance_valid(h.mount) and h.mount.is_inside_tree()
		if h.rider != null and h.rider.active():
			if game != null and is_instance_valid(game.player) and game.player.is_inside_tree():
				h.rider.dismount_now()
			else:
				h.rider.state = Rider.IDLE
				if game != null and game.player != null and is_instance_valid(game.player):
					game.player.seat = Callable()
		if is_instance_valid(h.mount):
			h.mount.speed = 0.0
			h.mount.halt = false
			if in_tree:
				_last_pos = game.player.global_position if (game != null and game.player != null and game.player.is_inside_tree()) else h.mount.beside(-1.0)
			else:
				_last_pos = h.mount.position
			_last_yaw = float(h.mount.yaw)
		if is_instance_valid(h.reins) and h.reins.is_inside_tree() and in_tree:
			h.reins.update()
	_active_id = ""
	if reason == "reset":
		for hid in _order:
			var h: Dictionary = _horses[hid]
			if is_instance_valid(h.mount):
				h.mount.put(h.initial_at, float(h.initial_yaw))
				if is_instance_valid(h.reins) and h.reins.is_inside_tree() and h.mount.is_inside_tree():
					h.reins.update()
	if game != null and game.spots != null:
		game.spots.clear("horse.")


func dispose() -> void:
	let_go("leave")
	for hid in _order:
		var h: Dictionary = _horses[hid]
		if is_instance_valid(h.reins): h.reins.queue_free()
		if is_instance_valid(h.mount): h.mount.queue_free()
	_horses.clear()
	_order.clear()
	game = null

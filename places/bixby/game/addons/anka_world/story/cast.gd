extends RefCounted
## Cast library, world character controllers and staged dialogues (Cinema.talk)
## with facial moods (people/face.gd), speech animation and everyday gestures (people/gestures.gd).

const People := preload("../people/people.gd")
const StandIn := preload("../people/standin.gd")
const Person := preload("../people/controller.gd")
const Cinema := preload("../staging/cinema.gd")

signal speaker_met(who: String)

var book: People
var cast_nodes := {}
var cinema := Cinema.new()

var _owner: Node3D
var _people_data := {}
var _ground_y: Callable
var _cinema_actors := {}
var _hidden_nodes: Array[Node3D] = []
var _line_meta := {}
var _speaking_tag := ""
var _scene_done: Callable
var _on_finished: Callable


func setup(owner_node: Node3D, people_data: Dictionary, ground_y: Callable, custom_book: People = null, on_finished := Callable()) -> void:
	_owner = owner_node
	_people_data = people_data
	_ground_y = ground_y
	_on_finished = on_finished
	if custom_book != null:
		book = custom_book
	else:
		var lib := str(people_data.get("library", ""))
		var version := str(people_data.get("version", "game"))
		if lib != "" and DirAccess.dir_exists_absolute(lib):
			book = People.new(lib, version)
		else:
			var specs := {}
			if people_data.has("player"): specs["player"] = people_data.player
			var cast_map: Dictionary = people_data.get("cast", {})
			for cid in cast_map: specs[cid] = cast_map[cid]
			if specs.is_empty(): specs["player"] = {}
			book = StandIn.new(specs)
	_owner.add_child(cinema)
	cinema.finished.connect(_on_cinema_finished)
	cinema.line_changed.connect(_on_line_changed)
	cinema.mark.connect(_on_cinema_mark)


func make_person(id: String, parent: Node3D = null) -> Person:
	var body := book.figure({"like": id})
	if body == null: return null
	var p := Person.new()
	if parent != null: parent.add_child(p)
	p.setup(body, body.player.get_animation_library(""), _ground_y)
	return p


func spawn_world_cast() -> void:
	var cast_map: Dictionary = _people_data.get("cast", {})
	for cid in cast_map:
		var p := make_person(str(cid), _owner)
		if p != null: cast_nodes[str(cid)] = p


func sync_cast(dt: float, schedule, places: Dictionary, look_target: Vector3, look_range := 4.5) -> void:
	if schedule: schedule.tick()
	for cid in cast_nodes:
		var node: Person = cast_nodes[cid]
		if not is_instance_valid(node) or node.get_parent() != _owner: continue
		if schedule:
			var pid := str(schedule.where(cid).get("place", ""))
			if pid != "" and places.has(pid):
				var row: Dictionary = places[pid]
				if row.has("at"):
					var at: Array = row.at
					node.position = Vector3(float(at[0]), float(at[1]), float(at[2]))
					node.rotation.y = float(row.get("yaw", 0.0))
		node.look(look_target if look_target.is_finite() and node.position.distance_to(look_target) < look_range else null)
		node.step(dt)


func play_dialogue(rows: Array, fallback_place: String, frame_fn: Callable, resolve_fn: Callable, clear_test, hide_map: Dictionary, done: Callable) -> bool:
	if rows.is_empty():
		if done.is_valid(): done.call()
		return false
	if cinema.playing(): abort_scene()
	var cast_spec := {}
	var lines := []
	var valid_rows := []
	var order: Array = []
	for r in rows:
		if not r is Dictionary: continue
		var who := str(r.get("who", ""))
		if who == "": continue
		if not who in order: order.append(who)
		var entry := {"who": who, "text": r.get("text", "")}
		if r.has("to"): entry["to"] = str(r.to)
		if r.has("time"): entry["time"] = float(r.time)
		lines.append(entry)
		valid_rows.append(r)
	if lines.is_empty():
		if done.is_valid(): done.call()
		return false
	for i in order.size():
		var who: String = order[i]
		var info := _person_info(who)
		var at: Array = [-0.65, 0.0, 0.0] if i == 0 else ([0.65, 0.0, 0.0] if i == 1 else [0.0, 0.0, -0.75 * float(i - 1)])
		cast_spec[who] = {"at": at, "eye": float(info.get("eye", 1.6)), "name": str(info.get("name", who))}
		if who != "player": speaker_met.emit(who)
	var stage_place := str(rows[0].get("place", fallback_place))
	var scene := Cinema.talk(cast_spec, lines, {"place": stage_place, "fit_reading": true, "drift": 0.008})
	if scene.is_empty():
		if done.is_valid(): done.call()
		return false
	_line_meta.clear()
	var flat := 0
	var shots: Array = scene.get("shots", [])
	for s_idx in shots.size():
		var says: Array = shots[s_idx].get("says", [])
		for l_idx in says.size():
			if flat < valid_rows.size():
				_line_meta["%d:%d" % [s_idx, l_idx]] = valid_rows[flat]
			flat += 1
	_scene_done = done
	_speaking_tag = ""
	_hidden_nodes.clear()
	for who in cast_spec:
		var node: Variant = hide_map.get(who, cast_nodes.get(who))
		if node is Node3D and is_instance_valid(node) and node.visible:
			node.visible = false
			_hidden_nodes.append(node)
	_cinema_actors.clear()
	cinema.clear = clear_test
	if not cinema.play(scene, _cinema_actor, frame_fn, resolve_fn):
		_cleanup_scene()
		var cb := _scene_done
		_scene_done = Callable()
		if _on_finished.is_valid(): _on_finished.call(true)
		if cb.is_valid(): cb.call()
		return false
	return true


func cinema_actor(tag: String) -> Person:
	var a: Variant = _cinema_actors.get(tag)
	return a if a is Person and is_instance_valid(a) else null


func step_cinema(dt: float) -> void:
	if not cinema.playing():
		if not _cinema_actors.is_empty() or not _hidden_nodes.is_empty():
			_cleanup_scene()
		return
	cinema.tick(dt)
	for tag in _cinema_actors:
		var actor: Variant = _cinema_actors[tag]
		if actor is Person and is_instance_valid(actor):
			actor.step(dt)


func abort_scene() -> void:
	_scene_done = Callable()
	_stop_actors()
	var was_playing := cinema.playing()
	if was_playing: cinema.abort()
	_cleanup_scene()
	if was_playing and _on_finished.is_valid(): _on_finished.call(true)


func dispose() -> void:
	abort_scene()
	cast_nodes.clear()
	_on_finished = Callable()
	_ground_y = Callable()


func _person_info(who: String) -> Dictionary:
	if who == "player":
		var p: Variant = _people_data.get("player", {})
		return p if p is Dictionary else {}
	var c: Variant = _people_data.get("cast", {}).get(who, {})
	return c if c is Dictionary else {}


func _cinema_actor(tag: String, _desc: Dictionary) -> Node3D:
	var p := make_person(tag, null)
	if p != null: _cinema_actors[tag] = p
	return p


func _on_line_changed(shot_idx: int, line_idx: int, tag: String) -> void:
	if _speaking_tag != "":
		var prev := cinema_actor(_speaking_tag)
		if prev != null:
			prev.talking = false
			prev.rest()
	_speaking_tag = ""
	if line_idx < 0 or tag == "": return
	var actor := cinema_actor(tag)
	if actor == null: return
	_speaking_tag = tag
	actor.talking = true
	var row: Dictionary = _line_meta.get("%d:%d" % [shot_idx, line_idx], {})
	var mood_id := str(row.get("mood", ""))
	if mood_id != "": actor.mood(mood_id)
	var act_id := str(row.get("act", ""))
	if act_id != "": actor.act(act_id)


func _on_cinema_mark(kind: String, row: Array) -> void:
	if kind == "eyes" and row.size() >= 2:
		var looker := cinema_actor(str(row[0]))
		var target := cinema_actor(str(row[1]))
		if looker != null and target != null:
			looker.look(target.eyes())
	elif kind == "act" and row.size() >= 3:
		var actor := cinema_actor(str(row[1]))
		if actor != null: actor.act(str(row[2]))


func _stop_actors() -> void:
	for tag in _cinema_actors:
		var actor := cinema_actor(tag)
		if actor == null: continue
		actor.talking = false
		actor.rest()
		actor.mood("neutral")
		actor.look(null)
	_speaking_tag = ""


func _cleanup_scene() -> void:
	_stop_actors()
	for node in _hidden_nodes:
		if is_instance_valid(node): node.visible = true
	_hidden_nodes.clear()
	_cinema_actors.clear()
	_line_meta.clear()


func _on_cinema_finished(skipped: bool) -> void:
	_cleanup_scene()
	var done := _scene_done
	_scene_done = Callable()
	if _on_finished.is_valid(): _on_finished.call(skipped)
	if done.is_valid(): done.call()

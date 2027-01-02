extends Node3D
## Reusable data-driven coastal attraction mounted on a road stretch or standalone hub scene.
## One authoritative JSON (`res://data/story/attractions/<id>.json`) drives walkable
## decks, solid collisions, named walking spots (`near_spot`), venue anchors (`order`,
## `checkin`, `bedside`, `bay`, `yard`), seating (`hands.sit`), interactive NPCs/docents
## (`talked <id>`), Atum charging posts, warm evening lighting, photo stop tags, and an
## optional bespoke 3D visual builder script.

const Fixture := preload("res://addons/anka_world/props/fixture.gd")
const Landing := preload("res://story/places/malibu_landing.gd")

var cfg := {}
var attraction_id := ""
var stop_id := ""
var venue_id := ""
var photo_stop_id := ""
var materials: Array[ShaderMaterial] = []
var whole := false

var _part: Node3D
var _town: Node3D
var _lamps: Array[OmniLight3D] = []
var _night := 0.0
var _local_spots := {}
var _local_anchors := {}
var _local_seats := []
var _local_chargers := []
var _local_npcs := []
var _decks: Array[Dictionary] = []
var _npc_talk_count := {}


## Walkable surface adapter for `footing.places`, supporting arbitrary
## local transforms (including road moving-origin shifts via `owner_node.transform`).
class DeckSurface extends RefCounted:
	var owner_node: Node3D
	var decks: Array[Dictionary] = []
	var road_scene: Variant = null

	func has_point(p: Vector2) -> bool:
		if not is_instance_valid(owner_node) or decks.is_empty():
			return false
		var inv := owner_node.global_transform.affine_inverse()
		var local := inv * Vector3(p.x, owner_node.global_position.y, p.y)
		for d in decks:
			if local.x >= d.x0 and local.x <= d.x1 and local.z >= d.z0 and local.z <= d.z1:
				if d.get("defer_road", false) and road_scene != null and road_scene.has_method("road_height") and is_finite(float(road_scene.road_height(p.x, p.y))):
					return false
				return true
		return false

	func height(x: float, z: float) -> float:
		if not is_instance_valid(owner_node):
			return NAN
		var inv := owner_node.global_transform.affine_inverse()
		var local := inv * Vector3(x, owner_node.global_position.y, z)
		var best := -INF
		for d in decks:
			if local.x >= d.x0 and local.x <= d.x1 and local.z >= d.z0 and local.z <= d.z1:
				var y_val := float(d.y)
				if d.has("y1") and absf(float(d.z1) - float(d.z0)) > 1e-4:
					var t := clampf((local.z - float(d.z0)) / (float(d.z1) - float(d.z0)), 0.0, 1.0)
					y_val = lerpf(float(d.y), float(d.y1), t)
				elif d.has("yx1") and absf(float(d.x1) - float(d.x0)) > 1e-4:
					var tx := clampf((local.x - float(d.x0)) / (float(d.x1) - float(d.x0)), 0.0, 1.0)
					y_val = lerpf(float(d.y), float(d.yx1), tx)
				best = maxf(best, owner_node.global_position.y + y_val)
		return best if is_finite(best) else NAN


static func load_config(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func matches_part(data: Dictionary, part: Node3D) -> bool:
	if part == null or data.is_empty():
		return false
	var stretches: Array = data.get("stretches", [data.get("stretch", "")])
	if not (part.id in stretches):
		return false
	var node_name := StringName("Attraction_" + str(data.get("id", "")))
	if part.has_node(NodePath(node_name)):
		return false
	return true


## Mounts this attraction onto a road stretch (`part`).
func setup(part: Node3D, data: Dictionary) -> bool:
	if _part != null:
		return _part == part
	if data.is_empty() or not matches_part(data, part):
		queue_free()
		return false
	_part = part
	_town = part.get("town")
	return _finish_setup(part, data, _compute_frame(part, data))


## Mounts this attraction onto a standalone town scene (`parent` + `town`).
func setup_in_town(parent: Node3D, town_node: Node3D, data: Dictionary) -> bool:
	if data.is_empty() or parent == null:
		queue_free()
		return false
	_part = null
	_town = town_node
	var o: Dictionary = data.get("origin", {})
	var at_arr: Array = o.get("at", [0.0, 0.0, 0.0])
	var yaw := float(o.get("yaw", 0.0))
	var frame := Transform3D(Basis(Vector3.UP, yaw), Vector3(float(at_arr[0]), float(at_arr[1]), float(at_arr[2])))
	return _finish_setup(parent, data, frame)


func _finish_setup(host: Node3D, data: Dictionary, frame: Transform3D) -> bool:
	cfg = data
	attraction_id = str(data.get("id", ""))
	stop_id = str(data.get("stop", attraction_id))
	venue_id = str(data.get("venue", ""))
	photo_stop_id = str(data.get("photo_stop", stop_id))
	name = StringName("Attraction_" + attraction_id)
	if get_parent() == null:
		host.add_child(self)
	add_to_group("story_attractions")
	add_to_group("coastal_lights")
	transform = frame
	_register_decks(data)
	_register_solids(data)
	_register_points(data)
	_clear_foliage(data)
	_spawn_chargers(data)
	_build_visual(data)
	_build_lights(data)
	whole = true
	return true


func all() -> void:
	whole = true


func _footing():
	if _part != null and _part.get("town") != null:
		return _part.town.get("footing")
	if _town != null:
		return _town.get("footing")
	return null


func _compute_frame(part: Node3D, data: Dictionary) -> Transform3D:
	if str(data.get("anchor_to", "")) == "malibu_landing":
		return Landing.frame(part)
	var stretch_key := str(part.id)
	var overrides: Dictionary = data.get("stretch_overrides", {})
	var o: Dictionary = overrides.get(stretch_key, data.get("origin", {}))
	var at_arr: Array = o.get("at", [0.0, 0.0, 0.0])
	var fwd_arr: Array = o.get("forward", [0.0, 0.0, -1.0])
	var fwd := Vector3(float(fwd_arr[0]), 0.0, float(fwd_arr[2]))
	if fwd.length_squared() < 1e-6:
		fwd = Vector3(0.0, 0.0, -1.0)
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var side := float(o.get("side", -1.0))
	var out := (right * side).normalized()
	var offset := float(o.get("offset", 0.0))
	var along := float(o.get("along", 0.0))
	var px := float(at_arr[0]) + out.x * offset + fwd.x * along
	var pz := float(at_arr[2]) + out.z * offset + fwd.z * along
	var py := _sample_height(px, pz, float(at_arr[1])) + float(o.get("y_offset", 0.0))
	var x_axis := Vector3.UP.cross(out).normalized()
	var basis := Basis(x_axis, Vector3.UP, out)
	if o.has("extra_yaw"):
		basis = basis * Basis(Vector3.UP, float(o.extra_yaw))
	return Transform3D(basis, Vector3(px, py, pz))


func _sample_height(x: float, z: float, fallback: float) -> float:
	if _part != null:
		if not is_instance_valid(_part) or _part.is_queued_for_deletion():
			return fallback
		if _part.get("scene") != null and _part.scene.has_method("height_at"):
			var y: float = float(_part.scene.height_at(x, z))
			if is_finite(y):
				return y
	var f = _footing()
	if f != null and (not ("scene" in f) or f.scene != null):
		var y2: float = float(f.floor_height_at(Vector3(x, fallback + 12.0, z)))
		if is_finite(y2):
			return y2
		if f.has_method("base"):
			var y3: float = float(f.base(x, z))
			if is_finite(y3):
				return y3
	return fallback


## Local Y of the host stretch/town real terrain at attraction-local (lx, lz).
func ground_y_local(lx: float, lz: float) -> float:
	var p := global_transform * Vector3(lx, 0.0, lz)
	var gy := _sample_height(p.x, p.z, global_position.y)
	return gy - global_position.y


func _register_decks(data: Dictionary) -> void:
	_decks.clear()
	for d in data.get("decks", []):
		if d is Array and d.size() >= 5:
			_decks.append({"x0": float(d[0]), "z0": float(d[1]), "x1": float(d[2]), "z1": float(d[3]), "y": float(d[4]), "defer_road": d.size() >= 6 and bool(d[5])})
		elif d is Dictionary:
			var row := {"x0": float(d.x0), "z0": float(d.z0), "x1": float(d.x1), "z1": float(d.z1), "y": float(d.get("y", 0.0)), "defer_road": bool(d.get("defer_road", false))}
			if d.has("y1"): row["y1"] = float(d.y1)
			if d.has("yx1"): row["yx1"] = float(d.yx1)
			_decks.append(row)
	var f = _footing()
	if _decks.is_empty() or f == null:
		return
	var surf := DeckSurface.new()
	surf.owner_node = self
	surf.decks = _decks
	surf.road_scene = _part.get("scene") if _part != null else null
	f.places.append({"id": "attraction:" + attraction_id, "at": surf, "height": surf.height})


func _register_solids(data: Dictionary) -> void:
	var f = _footing()
	if f == null:
		return
	var boxes := []
	var base_rot := transform.basis.get_euler().y
	for b in data.get("solids", []):
		if b is Array and b.size() >= 6:
			var local_at := Vector3(float(b[0]), float(b[1]), float(b[2]))
			var sz := Vector3(float(b[3]), float(b[4]), float(b[5]))
			var ry := base_rot + (float(b[6]) if b.size() >= 7 else 0.0)
			boxes.append({"at": transform * local_at, "size": sz, "rotation": ry})
	if not boxes.is_empty():
		f.add_boxes(boxes)


func _register_points(data: Dictionary) -> void:
	_local_spots.clear()
	for k in data.get("spots", {}):
		var a: Array = data.spots[k]
		if a.size() >= 3:
			_local_spots[str(k)] = Vector3(float(a[0]), float(a[1]), float(a[2]))
	_local_anchors.clear()
	for k in data.get("anchors", {}):
		var a: Array = data.anchors[k]
		if a.size() >= 3:
			_local_anchors[str(k)] = Vector3(float(a[0]), float(a[1]), float(a[2]))
	_local_seats.clear()
	for row in data.get("seats", []):
		if row is Dictionary and row.has("at"):
			_local_seats.append(row)
	_local_npcs.clear()
	for row in data.get("npcs", []):
		if row is Dictionary and row.has("id") and row.has("at"):
			_local_npcs.append(row)


func _clear_foliage(data: Dictionary) -> void:
	if _part == null or _part.get("scene") == null:
		return
	var growth = _part.scene.get("growth")
	if growth == null or not ("_cells" in growth):
		return
	var rects := []
	var margin := float(data.get("clear_margin", 9.0))
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for d in _decks:
		lo.x = minf(lo.x, float(d.x0))
		lo.y = minf(lo.y, float(d.z0))
		hi.x = maxf(hi.x, float(d.x1))
		hi.y = maxf(hi.y, float(d.z1))
	for b in data.get("solids", []):
		if b is Array and b.size() >= 6:
			lo.x = minf(lo.x, float(b[0]) - float(b[3]) * 0.5)
			lo.y = minf(lo.y, float(b[2]) - float(b[5]) * 0.5)
			hi.x = maxf(hi.x, float(b[0]) + float(b[3]) * 0.5)
			hi.y = maxf(hi.y, float(b[2]) + float(b[5]) * 0.5)
	for a in _local_spots.values() + _local_anchors.values():
		lo.x = minf(lo.x, float(a.x))
		lo.y = minf(lo.y, float(a.z))
		hi.x = maxf(hi.x, float(a.x))
		hi.y = maxf(hi.y, float(a.z))
	if is_finite(lo.x) and is_finite(hi.x):
		rects.append(Rect2(lo.x - margin, lo.y - margin, (hi.x - lo.x) + margin * 2.0, (hi.y - lo.y) + margin * 2.0))
	for cr in data.get("clear_rects", []):
		if cr is Array and cr.size() >= 4:
			rects.append(Rect2(float(cr[0]), float(cr[1]), float(cr[2]) - float(cr[0]), float(cr[3]) - float(cr[1])))
	if rects.is_empty():
		return
	var inv := transform.affine_inverse()
	var wlo := Vector2(INF, INF)
	var whi := Vector2(-INF, -INF)
	for r: Rect2 in rects:
		for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
			var wp := transform * Vector3(c.x, 0.0, c.y)
			wlo.x = minf(wlo.x, wp.x)
			wlo.y = minf(wlo.y, wp.z)
			whi.x = maxf(whi.x, wp.x)
			whi.y = maxf(whi.y, wp.z)
	var cell_size := 48.0
	var pad := 16.0
	var removed := false
	for cx in range(floori((wlo.x - pad) / cell_size), floori((whi.x + pad) / cell_size) + 1):
		for cz in range(floori((wlo.y - pad) / cell_size), floori((whi.y + pad) / cell_size) + 1):
			var key := Vector2i(cx, cz)
			if not growth._cells.has(key):
				continue
			var rows: PackedFloat32Array = growth._cells[key]
			var kept := PackedFloat32Array()
			var changed := false
			for i in range(0, rows.size(), 8):
				var lx_v := inv * Vector3(rows[i + 1], transform.origin.y, rows[i + 3])
				var crown := float(rows[i + 6]) * 0.45
				var hit := false
				for r: Rect2 in rects:
					if lx_v.x >= r.position.x - crown and lx_v.x <= r.end.x + crown and lx_v.z >= r.position.y - crown and lx_v.z <= r.end.y + crown:
						hit = true
						break
				if hit:
					changed = true
				else:
					for k in 8: kept.append(rows[i + k])
			if changed:
				removed = true
				if kept.is_empty():
					growth._cells.erase(key)
				else:
					growth._cells[key] = kept
	if removed:
		var road := _part.get_parent()
		if road != null and road.get("_foliage") != null:
			var world_rect := Rect2(wlo.x + _part.position.x - pad, wlo.y + _part.position.z - pad, (whi.x - wlo.x) + pad * 2.0, (whi.y - wlo.y) + pad * 2.0)
			road._foliage.forget(world_rect)


func _spawn_chargers(data: Dictionary) -> void:
	_local_chargers.clear()
	var list: Array = data.get("chargers", [])
	if list.is_empty():
		return
	var folder := str(data.get("charging_post", "res://assets/forecourt/charging_post"))
	var has_fixture := FileAccess.file_exists(folder.path_join("sheet.json"))
	var boxes := []
	for row in list:
		if not (row is Dictionary and row.has("at")):
			continue
		var a: Array = row.at
		var local_pos := Vector3(float(a[0]), float(a[1]), float(a[2]))
		var yaw := float(row.get("yaw", 0.0))
		if has_fixture:
			var post := Fixture.new()
			add_child(post)
			post.open(folder, {"without": ["mark"], "reach": 180.0})
			post.transform = Transform3D(Basis(Vector3.UP, yaw), local_pos)
			post.add_to_group("coastal_lights")
			if post.sheet.has("solid"):
				var low := Vector3(float(post.sheet.solid[0][0]), float(post.sheet.solid[0][1]), float(post.sheet.solid[0][2]))
				var high := Vector3(float(post.sheet.solid[1][0]), float(post.sheet.solid[1][1]), float(post.sheet.solid[1][2]))
				var world_tf := transform * post.transform
				boxes.append({"at": world_tf * ((low + high) * 0.5), "size": high - low, "rotation": world_tf.basis.get_euler().y})
		else:
			var world_tf := transform * Transform3D(Basis(Vector3.UP, yaw), local_pos)
			boxes.append({"at": world_tf * Vector3(0.0, 1.0, 0.0), "size": Vector3(0.65, 2.0, 0.45), "rotation": world_tf.basis.get_euler().y})
		_local_chargers.append({"id": str(row.get("id", "post_%d" % _local_chargers.size())), "at": local_pos, "name": str(row.get("name", data.get("name", "Supercharger")))})
	var f = _footing()
	if not boxes.is_empty() and f != null:
		f.add_boxes(boxes)


func _build_visual(data: Dictionary) -> void:
	var vis_path := str(data.get("visual", ""))
	if vis_path == "" or not ResourceLoader.exists(vis_path):
		return
	var res = load(vis_path)
	if res is PackedScene:
		var inst: Node = (res as PackedScene).instantiate()
		add_child(inst)
	elif res is Script and res.has_method("build"):
		var mats: Variant = res.build(self, data, ground_y_local)
		if mats is Array:
			var road := _part.get_parent() if _part != null else null
			var look = road.get("look") if road else null
			for m in mats:
				if m is ShaderMaterial:
					materials.append(m)
					if _part != null and _part.get("materials") is Array:
						_part.materials.append(m)
					if look is Dictionary and look.has("bind"):
						look.bind.call(m)
					if _part != null and _part.get("at") != null:
						m.set_shader_parameter("anka_origin", Vector2(_part.at) - Vector2(_part.position.x, _part.position.z))


func _build_lights(data: Dictionary) -> void:
	for row in data.get("lights", []):
		if not (row is Dictionary and row.has("at")):
			continue
		var a: Array = row.at
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(float(a[0]), float(a[1]), float(a[2]))
		lamp.omni_range = float(row.get("range", 12.0))
		lamp.light_color = Color(str(row.get("color", "#ffc278")))
		lamp.shadow_enabled = false
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 90.0
		lamp.distance_fade_length = 40.0
		lamp.set_meta(&"power", float(row.get("power", 1.3)))
		_lamps.append(lamp)
		add_child(lamp)
	light(_night)


func light(night: float) -> void:
	_night = clampf(night, 0.0, 1.0)
	for m in materials:
		m.set_shader_parameter("night", _night)
	for lamp in _lamps:
		lamp.visible = _night > 0.02
		lamp.light_energy = _night * float(lamp.get_meta(&"power"))


## World-space position of a named spot (e.g. "malibu_water", "piedras_lookout"), or Vector3.INF.
func spot_world(spot_name: String) -> Vector3:
	if not _local_spots.has(spot_name):
		return Vector3.INF
	var local: Vector3 = _local_spots[spot_name]
	var wp := global_transform * local
	if bool(cfg.get("snap_spots", {}).get(spot_name, false)):
		wp.y = _sample_height(wp.x, wp.z, wp.y)
	return wp


## World-space position of a venue anchor (e.g. "order", "checkin", "bedside", "bay", "yard"), or Vector3.INF.
func anchor_world(anchor_name: String) -> Vector3:
	if not _local_anchors.has(anchor_name):
		return Vector3.INF
	var local: Vector3 = _local_anchors[anchor_name]
	var wp: Vector3 = global_transform * local
	if anchor_name == "bay" and _part != null:
		wp.y = _sample_height(wp.x, wp.z, wp.y)
	return wp


## World-space position of a named interactive NPC/docent (e.g. "nora", "lee"), or Vector3.INF.
func npc_world(npc_id: String) -> Vector3:
	for row in _local_npcs:
		if str(row.id) == npc_id:
			var a: Array = row.at
			return global_transform * Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.INF


## Nearest NPC/docent within `radius` metres of `world_pos`, or `{}`.
func nearest_npc(world_pos: Vector3, radius := 3.2) -> Dictionary:
	var best := {}
	var best_d := radius
	for row in _local_npcs:
		var a: Array = row.at
		var wp: Vector3 = global_transform * Vector3(float(a[0]), float(a[1]), float(a[2]))
		var d := Vector2(world_pos.x - wp.x, world_pos.z - wp.z).length()
		if d < best_d and absf(world_pos.y - wp.y) < 2.2:
			best_d = d
			best = {"id": str(row.id), "name": str(row.get("name", row.id)), "label": str(row.get("label", "Talk to " + str(row.get("name", row.id)))), "lines": row.get("lines", []), "at": wp, "distance": d}
	return best


func next_npc_line(npc_id: String) -> String:
	for row in _local_npcs:
		if str(row.id) != npc_id:
			continue
		var lines: Array = row.get("lines", [])
		if lines.is_empty():
			return ""
		var idx := int(_npc_talk_count.get(npc_id, 0))
		_npc_talk_count[npc_id] = idx + 1
		var speaker := str(row.get("name", ""))
		var line_txt := str(lines[idx % lines.size()])
		return ("%s: %s" % [speaker, line_txt]) if speaker != "" else line_txt
	return ""


## World-space seats Dictionary compatible with `story._seats()` and `hands.sit()`.
func seats_world() -> Dictionary:
	var out := {}
	for row in _local_seats:
		var sid := str(row.get("id", "seat_%d" % out.size()))
		var a: Array = row.at
		var local_pos := Vector3(float(a[0]), float(a[1]), float(a[2]))
		var yaw := float(row.get("yaw", 0.0))
		var local_tf := Transform3D(Basis(Vector3.UP, yaw), local_pos)
		var app_arr: Array = row.get("approach", [a[0], a[1], float(a[2]) - 0.65])
		var local_app := Vector3(float(app_arr[0]), float(app_arr[1]), float(app_arr[2]))
		out[sid] = {
			"seat": global_transform * local_tf,
			"approach": global_transform * local_app,
			"glance": float(row.get("glance", 0.0)),
		}
	return out


## Nearest charging post within `radius` metres of `world_pos`, or `{}`.
func nearest_charger(world_pos: Vector3, radius := 9.0) -> Dictionary:
	var best := {}
	var best_d := radius
	for row in _local_chargers:
		var wp: Vector3 = global_transform * row.at
		var d := Vector2(world_pos.x - wp.x, world_pos.z - wp.z).length()
		if d < best_d:
			best_d = d
			best = {
				"id": attraction_id + ":" + str(row.id),
				"name": str(row.name),
				"services": ["charge", "restroom", "water", "food"],
				"at": [wp.x, wp.z],
				"world_at": wp,
				"stretch": _part.id if _part else "",
				"stop_id": stop_id,
			}
	return best


func first_charger_world() -> Vector3:
	if _local_chargers.is_empty():
		return Vector3.INF
	return global_transform * _local_chargers[0].at


## Returns `photo_stop_id` when `world_pos` is within the attraction's photo radius.
func photo_at(world_pos: Vector3) -> String:
	if photo_stop_id == "":
		return ""
	var r := float(cfg.get("photo_radius", 65.0))
	return photo_stop_id if Vector2(world_pos.x - global_position.x, world_pos.z - global_position.z).length() <= r else ""

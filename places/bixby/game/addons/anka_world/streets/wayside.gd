extends RefCounted
## Register of roadside stops (fuel, chargers, viewpoints, cafes, restrooms, lodging) from data,
## apron and stall construction (or derived shoulder bay where none exists), and entry/bay/exit
## and pedestrian walk-in planning.
##
## Prices, wallets, opening-hour rules and energy/fuel consumption stay with the game: pass a
## `filter` callable and `safe_range_m` into `ahead()` / `nearest()`.
##
##   var wayside := Wayside.new()
##   wayside.open("res://data/services.json")
##   var pick := wayside.ahead(stretch_id, car_pos, forward, {"service": "charge", "safe_range_m": 42000.0})
##   var plan := wayside.plan_stop(pick.stop, net, ground, traffic, driver.kind, half, {"continue_to": goal})
##   if plan.ok: driver.pull_in(plan.pull_in)

const Network := preload("network.gd")
const Parking := preload("parking.gd")
const Fixture := preload("../props/fixture.gd")
const Underfoot := preload("../underfoot.gd")

const DEFAULT_RADIUS := 28.0
const MIN_AHEAD_DIST := 24.0
const MAX_AHEAD_DIST := 6500.0
const MAX_NEXT_STRETCH_DIST := 14000.0
const MIN_HEADING_DOT := 0.15

## All registered stops, in insertion order.
var stops: Array[Dictionary] = []
## Fast lookup: stop_id -> stop Dictionary.
var by_id := {}
## Apron definitions keyed by stretch id or stop id: {paving, paint, posts, out}.
var aprons := {}
## Live built apron handles keyed by apron key: {node, boxes, fixtures}.
var built_aprons := {}


## Loads stops and/or aprons from a JSON file (Array of stops, or Dictionary with `services`/`stops` and `aprons`).
## Set `append := true` to merge additional files (e.g. `services.json` plus `registration.json`).
func open(path: String, append := false) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed == null:
		return false
	return open_data(parsed, append)


## Loads stops and/or aprons from an already-parsed Array or Dictionary.
func open_data(data: Variant, append := false) -> bool:
	if not append:
		clear()
	if data is Array:
		add_stops(data)
		return true
	if data is Dictionary:
		if data.has("services") and data.services is Array:
			add_stops(data.services)
		if data.has("stops") and data.stops is Array:
			add_stops(data.stops)
		if data.has("aprons") and data.aprons is Dictionary:
			add_aprons(data.aprons)
		return true
	return false


func clear() -> void:
	stops.clear()
	by_id.clear()
	aprons.clear()
	for key in built_aprons.keys():
		var h: Dictionary = built_aprons[key]
		if is_instance_valid(h.get("node")):
			h.node.queue_free()
	built_aprons.clear()


## Registers stop rows; duplicate IDs update in place so overlays override base stops cleanly.
func add_stops(rows: Array) -> void:
	for raw in rows:
		if not raw is Dictionary:
			continue
		var sid := str(raw.get("id", ""))
		if sid == "":
			continue
		var entry: Dictionary = raw.duplicate(true)
		entry["id"] = sid
		if not entry.has("services") or not (entry.services is Array):
			var kind_val := str(entry.get("kind", ""))
			entry["services"] = [kind_val] if kind_val != "" else []
		if not entry.has("radius"):
			entry["radius"] = DEFAULT_RADIUS
		if by_id.has(sid):
			var idx := stops.find_custom(func(s: Dictionary): return str(s.id) == sid)
			if idx >= 0:
				stops[idx] = entry
			else:
				stops.append(entry)
		else:
			stops.append(entry)
		by_id[sid] = entry
		if entry.get("apron") is Dictionary:
			aprons[sid] = entry.apron.duplicate(true)


## Registers apron geometry dictionaries keyed by stretch id or stop id.
func add_aprons(map: Dictionary) -> void:
	for key in map:
		if map[key] is Dictionary:
			aprons[str(key)] = map[key].duplicate(true)


func stop_by_id(id: String) -> Dictionary:
	return by_id.get(id, {})


func stops_in(stretch_id := "") -> Array[Dictionary]:
	if stretch_id == "":
		return stops.duplicate()
	var out: Array[Dictionary] = []
	for s in stops:
		if str(s.get("stretch", "")) == stretch_id:
			out.append(s)
	return out


func has_apron(key: String) -> bool:
	return aprons.has(key)


## True if `stop` offers at least one of the requested service tag(s) (`String` or `Array`, empty matches all).
static func offers(stop: Dictionary, want: Variant) -> bool:
	if want == null or (want is String and want == "") or (want is Array and want.is_empty()):
		return true
	var svcs: Variant = stop.get("services", [])
	if not svcs is Array:
		return false
	if want is String:
		return svcs.has(want)
	if want is Array:
		for tag in want:
			if svcs.has(str(tag)):
				return true
	return false


## Extracts a world-space Vector3 from a stop's `at` ([x, z] or [x, y, z]), optionally offset in XZ.
static func stop_point(stop: Dictionary, offset := Vector2.ZERO, ground = null, fallback_y := 0.0) -> Vector3:
	var at: Variant = stop.get("at", [])
	if at is Vector3:
		return Vector3(at.x + offset.x, at.y, at.z + offset.y)
	if not at is Array or at.size() < 2:
		return Vector3.INF
	var x := float(at[0]) + offset.x
	var z := float(at[2] if at.size() >= 3 else at[1]) + offset.y
	var y := float(at[1]) if at.size() >= 3 else fallback_y
	if at.size() < 3 and ground != null:
		y = _ground_y(ground, x, z, fallback_y)
	return Vector3(x, y, z)


## Returns the nearest matching stop in `stretch_id` (or across all stops when `stretch_id == ""`).
## `opts`: `service` (String|Array), `refused` (Dictionary), `max_dist` (float), `filter` (Callable(stop) -> bool).
func nearest(stretch_id: String, pos: Vector3, opts := {}) -> Dictionary:
	var want: Variant = opts.get("service", "")
	var refused: Dictionary = opts.get("refused", {})
	var max_dist := float(opts.get("max_dist", INF))
	var filter: Callable = opts.get("filter", Callable())
	var best := {}
	var best_d := max_dist
	for sv in stops_in(stretch_id):
		var sid := str(sv.id)
		if bool(refused.get(sid, false)):
			continue
		if not offers(sv, want):
			continue
		if filter.is_valid() and not bool(filter.call(sv)):
			continue
		var pt := stop_point(sv)
		if not pt.is_finite():
			continue
		var d := Vector2(pt.x - pos.x, pt.z - pos.z).length()
		if d < best_d:
			best_d = d
			best = {"ok": true, "stop": sv.duplicate(true), "distance": d, "stretch": str(sv.get("stretch", "")), "local_at": [pt.x, pt.z]}
	return best


## Picks a matching stop ahead along the road in `stretch_id` and optional `extra_stretches`
## (`[{"id": sid, "offset": Vector2(dx, dz)}]`).
##
## `opts`:
##   - `service`: String or Array of acceptable service tags (e.g. `"charge"`, `["charge", "fuel"]`, `"view"`, `"cafe"`)
##   - `prefer_service`: optional tag preferred over other matched stops (e.g. `"charge"` over `"fuel"`)
##   - `safe_range_m`: optional caller-computed reachable distance in metres; when finite and > 0, picks the
##     FARTHEST stop within `safe_range_m` (avoiding stopping too early), or the nearest ahead if already inside reserve
##   - `refused`: Dictionary of stop IDs to skip
##   - `filter`: Callable(stop: Dictionary) -> bool for game-specific rules (budget, opening hours, etc.)
##   - `min_dist`, `max_dist`, `max_next_dist`, `min_dot`
func ahead(stretch_id: String, pos: Vector3, heading: Vector3, opts := {}) -> Dictionary:
	var flat_h := Vector2(heading.x, heading.z)
	if flat_h.length_squared() > 1e-6:
		flat_h = flat_h.normalized()
	else:
		flat_h = Vector2(0.0, -1.0)
	var want: Variant = opts.get("service", "")
	var prefer := str(opts.get("prefer_service", ""))
	var refused: Dictionary = opts.get("refused", {})
	var filter: Callable = opts.get("filter", Callable())
	var min_d := float(opts.get("min_dist", MIN_AHEAD_DIST))
	var max_local := float(opts.get("max_dist", MAX_AHEAD_DIST))
	var max_next := float(opts.get("max_next_dist", MAX_NEXT_STRETCH_DIST))
	var min_dot := float(opts.get("min_dot", MIN_HEADING_DOT))
	var safe_range := float(opts.get("safe_range_m", NAN))

	var groups: Array[Dictionary] = [{"id": stretch_id, "offset": Vector2.ZERO, "next": false}]
	var extras: Variant = opts.get("extra_stretches", [])
	if extras is Array:
		for row in extras:
			if row is Dictionary and str(row.get("id", "")) != "":
				groups.append({"id": str(row.id), "offset": row.get("offset", Vector2.ZERO), "next": true})

	var cands := []
	for grp in groups:
		var gid: String = grp.id
		var off: Vector2 = grp.offset
		var is_next: bool = grp.next
		var lim := max_next if is_next else max_local
		for sv in stops_in(gid):
			var sid := str(sv.id)
			if bool(refused.get(sid, false)):
				continue
			if not offers(sv, want):
				continue
			if filter.is_valid() and not bool(filter.call(sv)):
				continue
			var pt := stop_point(sv, off)
			if not pt.is_finite():
				continue
			var delta := Vector2(pt.x - pos.x, pt.z - pos.z)
			var dist := delta.length()
			if dist < min_d or dist > lim:
				continue
			if not is_next and delta.normalized().dot(flat_h) < min_dot:
				continue
			var entry: Dictionary = sv.duplicate(true)
			entry["local_at"] = [pt.x, pt.z]
			cands.append({"dist": dist, "stop": entry, "stretch": gid, "is_next": is_next, "local_at": [pt.x, pt.z]})

	if cands.is_empty():
		return {}
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.dist) < float(b.dist))

	var pool := cands
	if prefer != "":
		var preferred := cands.filter(func(r: Dictionary) -> bool: return offers(r.stop, prefer))
		if not preferred.is_empty():
			pool = preferred

	if not is_nan(safe_range):
		var local_pool := pool.filter(func(r: Dictionary) -> bool: return not bool(r.is_next))
		var pick_from := local_pool if not local_pool.is_empty() else pool
		var chosen := {}
		for row in pick_from:
			if float(row.dist) <= safe_range:
				chosen = row
		if chosen.is_empty():
			chosen = pick_from[0]
		return {"ok": true, "stop": chosen.stop, "distance": float(chosen.dist), "stretch": chosen.stretch, "local_at": chosen.local_at}

	var first: Dictionary = pool[0]
	return {"ok": true, "stop": first.stop, "distance": float(first.dist), "stretch": first.stretch, "local_at": first.local_at}


# --------------------------------------------------------- way in, bay & way out

## Plans the way in, off-lane bay, way out, and pedestrian walk target for `stop`.
## Uses an authored bay if present and clear; otherwise derives a clear shoulder turnout via
## `Parking.turnout_progressive` on the road's kerb side (working on both left- and right-hand roads).
## Returns `{ok, reason?, pull_in, entry, bay, exit, walk_target, has_apron, stop}`.
func plan_stop(stop: Dictionary, net: Network, ground, traffic, kind: Dictionary, half: Vector2, opts := {}) -> Dictionary:
	if stop.is_empty() or net == null or ground == null:
		return {"ok": false, "reason": "invalid_input"}
	var pt := stop_point(stop, opts.get("offset", Vector2.ZERO), ground)
	if not pt.is_finite():
		return {"ok": false, "reason": "no_point"}
	var sid := str(stop.get("id", ""))
	var stretch_id := str(stop.get("stretch", ""))
	var apron_key := sid if aprons.has(sid) else (stretch_id if aprons.has(stretch_id) else "")
	var has_ap := apron_key != ""

	var pull_in := {}
	var used_explicit := false

	# 1. Try authored bay on the stop itself first (if clear of obstacles and parked cars).
	if stop.has("bay"):
		var explicit := _parse_bay_dict(stop.bay, ground, pt.y)
		if not explicit.is_empty():
			var valid := Parking.validate(explicit, net, ground, traffic, half, opts)
			if valid.get("ok", false):
				pull_in = valid
				used_explicit = true

	# 2. Otherwise derive a clear shoulder bay via progressive turnout search.
	if not pull_in.get("ok", false):
		var t_opts := opts.duplicate()
		if not t_opts.has("max_bay_distance"):
			t_opts["max_bay_distance"] = maxf(float(stop.get("radius", DEFAULT_RADIUS)), 18.0)
		pull_in = Parking.turnout_progressive(net, ground, traffic, kind, half, pt, t_opts)

	if not pull_in.get("ok", false):
		return {"ok": false, "reason": str(pull_in.get("reason", "no_shoulder")), "stop": stop, "has_apron": has_ap}

	var lane := int(pull_in.lane)
	var join_lane := int(pull_in.join_lane)
	var entry_pose := Parking.pose_at_offset(net, lane, float(pull_in.leave_s), 0.0)
	entry_pose.origin.y = _ground_y(ground, entry_pose.origin.x, entry_pose.origin.z, pt.y)
	var bay_pose: Transform3D = pull_in.bay
	bay_pose.origin.y = _ground_y(ground, bay_pose.origin.x, bay_pose.origin.z, pt.y)
	var exit_pose := Parking.pose_at_offset(net, join_lane, float(pull_in.join_s), 0.0)
	exit_pose.origin.y = _ground_y(ground, exit_pose.origin.x, exit_pose.origin.z, pt.y)

	var walk_to := _walk_target_for(stop, bay_pose, float(pull_in.kerb), ground, pt)

	return {
		"ok": true,
		"stop": stop.duplicate(true),
		"pull_in": pull_in,
		"entry": entry_pose,
		"bay": bay_pose,
		"exit": exit_pose,
		"walk_target": walk_to,
		"has_apron": has_ap,
		"used_explicit_bay": used_explicit,
		"apron_key": apron_key,
	}


static func _parse_bay_dict(raw: Variant, ground, fallback_y: float) -> Dictionary:
	if raw is Transform3D:
		return {"bay": raw}
	if not raw is Dictionary:
		return {}
	if raw.get("bay") is Transform3D:
		return raw.duplicate(true)
	if raw.has("at") and raw.at is Array and raw.at.size() >= 2:
		var x := float(raw.at[0])
		var z := float(raw.at[2] if raw.at.size() >= 3 else raw.at[1])
		var y := float(raw.at[1]) if raw.at.size() >= 3 else _ground_y(ground, x, z, fallback_y)
		var yaw := float(raw.get("yaw", 0.0))
		var out: Dictionary = raw.duplicate(true)
		out["bay"] = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))
		return out
	return {}


## Picks a safe pedestrian walk destination beside the stop (away from the driving lane and clear of walls/cliffs).
static func _walk_target_for(stop: Dictionary, bay_pose: Transform3D, kerb: float, ground, stop_pt: Vector3) -> Vector3:
	if stop.has("walk_to") and stop.walk_to is Array and stop.walk_to.size() >= 2:
		var wx := float(stop.walk_to[0])
		var wz := float(stop.walk_to[2] if stop.walk_to.size() >= 3 else stop.walk_to[1])
		var wy := float(stop.walk_to[1]) if stop.walk_to.size() >= 3 else _ground_y(ground, wx, wz, bay_pose.origin.y)
		return Vector3(wx, wy, wz)
	var away := 1.0 if kerb >= 0.0 else -1.0
	var local_stop := bay_pose.affine_inverse() * stop_pt
	if absf(local_stop.x) > 0.5:
		away = signf(local_stop.x)
	var offsets := [
		Vector2(4.0, 0.0), Vector2(6.5, -1.5), Vector2(9.0, -2.0), Vector2(3.2, 3.0),
		Vector2(1.8, 7.0), Vector2(1.8, -7.0),
	]
	for off: Vector2 in offsets:
		var p := bay_pose * Vector3(away * off.x, 0.0, off.y)
		var h := _ground_y(ground, p.x, p.z, NAN)
		if is_nan(h) or absf(h - bay_pose.origin.y) > off.length() * 0.28 + 0.5:
			continue
		var cand := Vector3(p.x, h, p.z)
		if ground.has_method("body_clear"):
			if not ground.body_clear(Transform3D(Basis.IDENTITY, Vector3(cand.x, 0.0, cand.z)), Vector2(0.35, 0.35)):
				continue
		return cand
	return Vector3(stop_pt.x, _ground_y(ground, stop_pt.x, stop_pt.z, bay_pose.origin.y), stop_pt.z)


# --------------------------------------------------------- apron & bay geometry

## Synthesizes an apron dictionary (`paving`, `paint`, `posts`, `out`) around a derived `plan_stop()` bay
## for stops that have no authored apron in data.
static func synthesize_apron(plan: Dictionary, half: Vector2, opts := {}) -> Dictionary:
	if not plan.get("ok", false) or not plan.has("bay"):
		return {}
	var bay: Transform3D = plan.bay
	var kerb := float(plan.get("pull_in", {}).get("kerb", 1.0))
	var pad_w := maxf(float(opts.get("width", half.x * 2.0 + 1.8)), 3.2)
	var pad_l := maxf(float(opts.get("length", half.y * 2.0 + 8.0)), 12.0)
	var taper := float(opts.get("taper", 3.5))
	var hw := pad_w * 0.5
	var hl := pad_l * 0.5
	var c0 := bay * Vector3(-hw, 0.0, hl + taper)
	var c1 := bay * Vector3(hw, 0.0, hl)
	var c2 := bay * Vector3(hw, 0.0, -hl)
	var c3 := bay * Vector3(-hw, 0.0, -(hl + taper))
	var paving := [[c0.x, c0.z, c1.x, c1.z, c2.x, c2.z, c3.x, c3.z]]

	# Stall side lines (front and rear markers)
	var paint := []
	var line_w := 0.12
	var stall_l := half.y + 0.65
	var stall_w := half.x + 0.45
	for side_z in [-stall_l, stall_l]:
		var a := bay * Vector3(-stall_w, 0.0, side_z - line_w * 0.5)
		var b := bay * Vector3(stall_w, 0.0, side_z - line_w * 0.5)
		var c := bay * Vector3(stall_w, 0.0, side_z + line_w * 0.5)
		var d := bay * Vector3(-stall_w, 0.0, side_z + line_w * 0.5)
		paint.append([a.x, a.z, b.x, b.z, c.x, c.z, d.x, d.z])

	var out_dir := (bay.basis.x * (-1.0 if kerb >= 0.0 else 1.0)).normalized()
	var posts := []
	var post_count := int(opts.get("posts", 0))
	if post_count > 0:
		var side_x := (hw - 0.35) * (1.0 if kerb >= 0.0 else -1.0)
		for i in post_count:
			var frac := (float(i) - float(post_count - 1) * 0.5) * 2.6
			var pp := bay * Vector3(side_x, 0.0, frac)
			posts.append([pp.x, pp.z])
	return {"paving": paving, "paint": paint, "posts": posts, "out": [out_dir.x, out_dir.z]}


## Builds visible paving, stall paint lines, and optional fixture posts for apron `key` (or an explicit
## `apron_spec` passed in `opts.spec`), and registers post solid boxes on `ground` (when supported).
## Returns `{ok, node, paving_quads, paint_quads, posts_count, boxes}`.
func build_apron(parent: Node3D, key: String, ground, opts := {}) -> Dictionary:
	var spec: Dictionary = opts.get("spec", aprons.get(key, {}))
	if parent == null or spec.is_empty():
		return {"ok": false, "reason": "no_apron"}
	remove_apron(key, ground)

	var holder := Node3D.new()
	holder.name = "WaysideApron_" + key.validate_node_name()
	parent.add_child(holder)

	var paving_rows: Array = spec.get("paving", [])
	var paint_rows: Array = spec.get("paint", [])
	var paving_quads := _add_quads_mesh(holder, "Paving", paving_rows, ground, 0.025,
		opts.get("paving_color", Color("#4a4d52")), 0.88)
	var paint_quads := _add_quads_mesh(holder, "Paint", paint_rows, ground, 0.04,
		opts.get("paint_color", Color("#e6e2d5")), 0.65)

	var boxes := []
	var fixtures: Array[Node3D] = []
	var post_rows: Array = spec.get("posts", [])
	var out_arr: Array = spec.get("out", [0.0, -1.0])
	var facing := Vector3(float(out_arr[0]), 0.0, float(out_arr[1]))
	if facing.length_squared() < 1e-6:
		facing = Vector3.FORWARD
	else:
		facing = facing.normalized()

	var fixture_folder := str(opts.get("fixture_folder", ""))
	var has_fixture := fixture_folder != "" and FileAccess.file_exists(fixture_folder.path_join("sheet.json"))
	var standin_posts := bool(opts.get("standin_posts", not has_fixture))
	var post_reach := float(opts.get("reach", 180.0))

	for i in post_rows.size():
		var xy: Variant = post_rows[i]
		if not xy is Array or xy.size() < 2:
			continue
		var px := float(xy[0])
		var pz := float(xy[1])
		var py := _ground_y(ground, px, pz, 0.0)
		var xf := Transform3D(Basis.looking_at(facing), Vector3(px, py + 0.02, pz))
		if has_fixture:
			var post := Fixture.new()
			holder.add_child(post)
			post.open(fixture_folder, {"without": opts.get("without", ["mark"]), "reach": post_reach})
			post.transform = xf
			fixtures.append(post)
			var solid: Array = post.sheet.get("solid", [[-0.25, 0.0, -0.25], [0.25, 1.6, 0.25]])
			var low := Vector3(float(solid[0][0]), float(solid[0][1]), float(solid[0][2]))
			var high := Vector3(float(solid[1][0]), float(solid[1][1]), float(solid[1][2]))
			boxes.append({"id": "wayside:%s:%d" % [key, i], "at": xf * ((low + high) * 0.5), "size": high - low, "rotation": xf.basis.get_euler().y})
		elif standin_posts:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.42, 1.55, 0.36)
			mi.mesh = bm
			var mat := StandardMaterial3D.new()
			mat.albedo_color = opts.get("post_color", Color("#2e6f9e"))
			mat.roughness = 0.5
			mi.material_override = mat
			mi.transform = Transform3D(xf.basis, xf.origin + Vector3(0.0, 0.775, 0.0))
			mi.visibility_range_end = post_reach
			holder.add_child(mi)
			fixtures.append(mi)
			boxes.append({"id": "wayside:%s:%d" % [key, i], "at": xf.origin + Vector3(0.0, 0.775, 0.0), "size": Vector3(0.42, 1.55, 0.36), "rotation": xf.basis.get_euler().y})

	if not boxes.is_empty() and ground != null:
		if ground.has_method("add_boxes"):
			ground.add_boxes(boxes)
		elif ground.get("blocks") is Dictionary:
			for b in boxes:
				ground.blocks[b.id] = b

	built_aprons[key] = {"node": holder, "boxes": boxes, "fixtures": fixtures}
	return {
		"ok": true,
		"node": holder,
		"paving_quads": paving_quads,
		"paint_quads": paint_quads,
		"posts_count": fixtures.size(),
		"boxes": boxes,
	}


func remove_apron(key: String, ground = null) -> void:
	if not built_aprons.has(key):
		return
	var h: Dictionary = built_aprons[key]
	if ground != null and ground.get("blocks") is Dictionary:
		for b in h.get("boxes", []):
			ground.blocks.erase(b.id)
	if is_instance_valid(h.get("node")):
		h.node.queue_free()
	built_aprons.erase(key)


static func _add_quads_mesh(parent: Node3D, node_name: String, rows: Array, ground, lift: float, color: Color, rough: float) -> int:
	if rows.is_empty():
		return 0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for q in rows:
		if not q is Array or q.size() < 8:
			continue
		var v0 := Vector3(float(q[0]), _ground_y(ground, float(q[0]), float(q[1]), 0.0) + lift, float(q[1]))
		var v1 := Vector3(float(q[2]), _ground_y(ground, float(q[2]), float(q[3]), 0.0) + lift, float(q[3]))
		var v2 := Vector3(float(q[4]), _ground_y(ground, float(q[4]), float(q[5]), 0.0) + lift, float(q[5]))
		var v3 := Vector3(float(q[6]), _ground_y(ground, float(q[6]), float(q[7]), 0.0) + lift, float(q[7]))
		var n := (v2 - v0).cross(v1 - v0)
		if n.y < 0.0:
			var tmp := v1; v1 = v3; v3 = tmp
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0, 0)); st.add_vertex(v0)
		st.set_uv(Vector2(1, 0)); st.add_vertex(v1)
		st.set_uv(Vector2(1, 1)); st.add_vertex(v2)
		st.set_uv(Vector2(0, 0)); st.add_vertex(v0)
		st.set_uv(Vector2(1, 1)); st.add_vertex(v2)
		st.set_uv(Vector2(0, 1)); st.add_vertex(v3)
		count += 1
	if count == 0:
		return 0
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mi.material_override = mat
	parent.add_child(mi)
	return count


## Shifts registered stop coordinates, aprons and built apron nodes on floating-origin `moved(by)`.
func carry_over(by: Vector3) -> void:
	for s in stops:
		if s.get("at") is Array:
			var a: Array = s.at
			if a.size() >= 3:
				s.at = [float(a[0]) + by.x, float(a[1]) + by.y, float(a[2]) + by.z]
			elif a.size() == 2:
				s.at = [float(a[0]) + by.x, float(a[1]) + by.z]
		if s.get("bay") is Dictionary and s.bay.get("at") is Array:
			var ba: Array = s.bay.at
			if ba.size() >= 3:
				s.bay.at = [float(ba[0]) + by.x, float(ba[1]) + by.y, float(ba[2]) + by.z]
			elif ba.size() == 2:
				s.bay.at = [float(ba[0]) + by.x, float(ba[1]) + by.z]
	for key in aprons:
		var ap: Dictionary = aprons[key]
		for qk in ["paving", "paint"]:
			if ap.get(qk) is Array:
				for qi in ap[qk].size():
					var q: Array = ap[qk][qi]
					for k in range(0, q.size() - 1, 2):
						q[k] = float(q[k]) + by.x
						q[k + 1] = float(q[k + 1]) + by.z
		if ap.get("posts") is Array:
			for pi in ap.posts.size():
				var p: Array = ap.posts[pi]
				if p.size() >= 2:
					p[0] = float(p[0]) + by.x
					p[1] = float(p[1]) + by.z
	for key in built_aprons:
		var h: Dictionary = built_aprons[key]
		if is_instance_valid(h.get("node")):
			h.node.position += by


static func _ground_y(ground, x: float, z: float, fallback: float) -> float:
	if ground == null:
		return fallback
	if ground.has_method("height_at"):
		var y := float(ground.height_at(x, z))
		if not is_nan(y): return y
	if ground.has_method("base"):
		var y := float(ground.base(x, z))
		if not is_nan(y): return y
	if ground.has_method("floor_height_at"):
		var y := float(ground.floor_height_at(Vector3(x, fallback, z)))
		if not is_nan(y): return y
	return fallback

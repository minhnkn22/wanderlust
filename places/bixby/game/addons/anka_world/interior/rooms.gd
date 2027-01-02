extends Node3D
## Data-driven building and multi-room loader: mounts a building from a JSON file,
## a Dictionary, or a Godot shell scene (.tscn), standing its meshes, baked light maps,
## multi-storey floors with stairs, walls that stop a body, named places (anchors),
## doors between inside and outside, and eye-from-outside visibility and light adaptation.
##
## Works standalone (add_child + open + attach_to + step) and inside story/story_game.gd.
## Metres, seconds, radians, Y up, forward is -Z. No place names, autoloads or game rules.

signal came
signal left
signal door_changed(door_id: String, is_open: bool)

const Furnished := preload("furnished.gd")
const Baked := preload("baked.gdshader")
const Pictures := preload("../pictures.gd")
const Scanned := preload("../environment/scanned.gd")

const DEFAULT_CEILING := 2.8
const DEFAULT_RISER_MAX := 0.19
const DEFAULT_DOOR_SPEED := 3.2
const DEFAULT_EYE_RATE := 2.2
const DEFAULT_FROM_OUTSIDE := 0.12
const DEFAULT_INSIDE_LEVEL := 0.24

## Building identifier and world placement frame (origin + Y rotation).
var venue_id := ""
var frame := Transform3D.IDENTITY
var data := {}
var base_dir := ""
var reach := INF

## Named places in world space (`name -> Vector3`) and facing yaws (`name -> float`).
var anchors := {}
var turns := {}
## Walkable floor rectangles in world space (compatible with `walking/ground.gd`).
var floors := []
## Solid collision boxes in world space (`"<id>:<name>" -> {at, size, rotation, kind, low?, high?}`).
var blocks := {}
## The solids marked `"overhead": true`, such as the wall over a door: walking/ground.gd `overheads`. Nobody who walks is stopped, and the eye behind them stays out.
var overheads := {}
## Room polygons in world XZ for indoor checks and `audio/acoustics.gd`.
var rooms := []
## Door records (`door_id -> Dictionary`).
var doors := {}
## Optional exterior ground patch (e.g. from a shell's `outside` node).
var outside: Node3D = null
## True while a scene/cutscene is running; blocks non-forced player door toggles.
var scene_running := false

## Lighting & eye-adaptation state.
var sky_color := Color(1.0, 1.0, 1.0)
var lamp_color := Color(1.0, 0.9, 0.78)
var lamps_on := true
var eye_scale := 1.0

var _visual_root: Node3D = null
var _parts := []          # [{id, node, kind, cfg, furnished, worn, storey, ...}]
var _lamps: Array[Dictionary] = []
var _inside_boxes := []   # [[x0, z0, x1, z1, y0, y1], ...] in building-local metres
var _stairwells := []     # [[x0, z0, x1, z1, y0, y1], ...] in building-local metres
var _worn: Array[ShaderMaterial] = []
var _ground = null
var _merged_parts := {}
var _scans = null
var _drawn := false
var _shell_packed: PackedScene = null
var _shell_root: Node3D = null
var _shell_path := ""
var _outside_path := ""
var _outside_due := false
var _door_nodes := {}     # door_id -> Node3D (pivoted leaf or static mesh)
var _door_pivots := {}    # door_id -> Node3D (hinge pivot)
var _door_angles := {}    # door_id -> float (current angle)
var _door_targets := {}   # door_id -> float (target angle)
var _door_pending_close := {}  # door_id -> bool (waiting for actor to step out of doorway)
var _from_outside := DEFAULT_FROM_OUTSIDE
var _inside_level := DEFAULT_INSIDE_LEVEL
var _eye_rate := DEFAULT_EYE_RATE
var _day_table := []
var _hour := 12.0


static func words() -> Dictionary:
	return {
		"spot.open_door": {"en": "Open door", "vi": "Mở cửa"},
		"spot.close_door": {"en": "Close door", "vi": "Đóng cửa"},
		"hud.door_locked": {"en": "Door is locked", "vi": "Cửa đang khóa"},
	}


## Opens a building from a JSON path, a Dictionary specification, or a `.tscn` shell path.
## `opts` may override: `id`, `at` (Vector3 or Array), `yaw` (float), `reach` (float),
## `base_dir` (String), `scans` (Scanned instance or path), `defer_visuals` (bool).
func open(spec_or_path: Variant, opts := {}) -> bool:
	close()
	var quiet := bool(opts.get("quiet", false))
	var spec := {}
	if spec_or_path is String:
		var path := str(spec_or_path)
		if path.ends_with(".tscn") or path.ends_with(".scn"):
			spec = {"shell": path}
			base_dir = str(opts.get("base_dir", path.get_base_dir()))
		else:
			if not FileAccess.file_exists(path):
				if not quiet: push_error("Rooms: missing building file %s" % path)
				return false
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if not parsed is Dictionary:
				if not quiet: push_error("Rooms: invalid JSON in %s" % path)
				return false
			spec = parsed
			base_dir = str(opts.get("base_dir", path.get_base_dir()))
	elif spec_or_path is Dictionary:
		spec = spec_or_path.duplicate(true)
		base_dir = str(opts.get("base_dir", spec.get("base_dir", spec.get("folder", ""))))
	else:
		if not quiet: push_error("Rooms: expected file path or Dictionary")
		return false

	data = spec
	venue_id = str(opts.get("id", spec.get("id", "building")))
	var mount_raw: Variant = spec.get("mount", {})
	var mount_dict: Dictionary = mount_raw if mount_raw is Dictionary else {}
	var pos := _vec3(opts.get("at", spec.get("at", mount_dict.get("at", position))), position)
	var yaw := float(opts.get("yaw", spec.get("yaw", mount_dict.get("yaw", rotation.y))))
	frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	transform = frame
	reach = float(opts.get("reach", spec.get("reach", INF)))
	_from_outside = clampf(float(spec.get("from_outside", DEFAULT_FROM_OUTSIDE)), 0.02, 1.0)
	_inside_level = clampf(float(spec.get("inside_level", DEFAULT_INSIDE_LEVEL)), 0.05, 1.0)
	_eye_rate = maxf(0.1, float(spec.get("eye_rate", DEFAULT_EYE_RATE)))
	_day_table = spec.get("day_table", []) if spec.get("day_table") is Array else []
	_outside_path = _resolve_path(str(spec.get("outside", "")))

	var scans_opt: Variant = opts.get("scans", spec.get("scans", null))
	if scans_opt is String and str(scans_opt) != "":
		var sp := _resolve_path(str(scans_opt))
		if FileAccess.file_exists(sp.path_join("polyhaven.json")):
			_scans = Scanned.open(sp)
	elif scans_opt != null and scans_opt is Object:
		_scans = scans_opt

	_build_metadata(spec)
	if not bool(opts.get("defer_visuals", false)) and (not is_finite(reach)):
		if not _mount_visuals():
			return false
	return true


## Frees visuals and clears all derived data. Detaches from ground if still attached.
func close() -> void:
	if _ground != null:
		detach_from(_ground)
	_unmount_visuals()
	venue_id = ""
	data = {}
	base_dir = ""
	reach = INF
	anchors.clear()
	turns.clear()
	floors.clear()
	blocks.clear()
	overheads.clear()
	rooms.clear()
	doors.clear()
	_merged_parts.clear()
	_inside_boxes.clear()
	_stairwells.clear()
	_shell_path = ""
	_shell_packed = null
	_outside_path = ""
	_scans = null
	eye_scale = 1.0


func drawn() -> bool:
	return _drawn and is_instance_valid(_visual_root)


## Streams visuals in when `eye_world` enters `reach` and unloads them past `reach * 1.2`.
## Floors, collision blocks, doors and anchors remain valid even while visuals are unloaded.
## True when something was added. `gently` takes a call each for the scene file, the building and what stands outside it, so that none of them is paid for in one frame.
func near(eye_world: Vector3, gently := false) -> bool:
	var dist := Vector2(eye_world.x - frame.origin.x, eye_world.z - frame.origin.z).length()
	if not is_finite(reach) or dist < reach:
		if not _drawn:
			if gently and _shell_path != "" and _shell_packed == null and ResourceLoader.exists(_shell_path):
				_shell_packed = load(_shell_path)
				return false
			return _mount_visuals(gently)
		if _outside_due:
			_mount_outside()
			came.emit()
			return true
		return false
	if dist > reach * 1.2:
		if _drawn:
			_unmount_visuals()
			left.emit()
		_shell_packed = null
	return false


## Registers floors, solid walls and closed doors into a `walking/ground.gd` (or compatible ground).
func attach_to(ground) -> void:
	if ground == null or ground == _ground:
		return
	if _ground != null:
		detach_from(_ground)
	_ground = ground
	# Ground takes the first match. Treads and upper storeys precede the terrain below.
	ground.floors = floors + ground.floors
	for key in blocks:
		var did := _door_id_for_block(key)
		if did != "" and doors.has(did) and bool(doors[did].open):
			continue
		ground.blocks[key] = blocks[key]
	if "overheads" in ground: ground.overheads.merge(overheads, true)
	if is_instance_valid(outside):
		_attach_outside(ground)


## Removes all floors, blocks and exterior patches owned by this building from `ground`.
func detach_from(ground) -> void:
	if ground == null:
		return
	if is_instance_valid(outside):
		_detach_outside(ground)
	var prefix := venue_id + ":"
	ground.floors = ground.floors.filter(func(f): return not str(f.get("id", "")).begins_with(prefix))
	for key in blocks:
		ground.blocks.erase(key)
	for key in overheads:
		if "overheads" in ground: ground.overheads.erase(key)
	if _ground == ground:
		_ground = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _ground != null:
		detach_from(_ground)


## Named place in world coordinates, or `Vector3.INF` when unknown.
func anchor(name: String) -> Vector3:
	return anchors.get(name, Vector3.INF)


## World yaw (radians about Y) for a named place.
func anchor_yaw(name: String) -> float:
	return float(turns.get(name, frame.basis.get_euler().y))


## World transform for a named place.
func anchor_frame(name: String) -> Transform3D:
	var at := anchor(name)
	if not at.is_finite():
		return frame
	return Transform3D(Basis(Vector3.UP, anchor_yaw(name)), at)


## Converts a building-local point into world space.
func to_world_point(local_pt: Vector3) -> Vector3:
	return frame * local_pt


## Converts a world point into building-local coordinates.
func to_local_point(world_pt: Vector3) -> Vector3:
	return frame.affine_inverse() * world_pt


func has_door(door_id := "") -> bool:
	if door_id != "":
		return doors.has(door_id)
	return not doors.is_empty()


func door_open(door_id := "") -> bool:
	if door_id != "":
		return bool(doors.get(door_id, {}).get("open", false))
	for did in doors:
		if bool(doors[did].open):
			return true
	return false


func door_angle(door_id: String) -> float:
	return float(_door_angles.get(door_id, 0.0))


func door_ids() -> Array:
	return doors.keys()


## Opens or closes a specific door. Refuses player interaction while `scene_running` or `door.locked`
## unless `force` is true, and never closes a solid block on top of a body standing in the doorway.
func set_door_open(door_id: String, is_open: bool, ground = null, force := false, actor_world := Vector3.INF) -> bool:
	if not doors.has(door_id):
		return false
	var d: Dictionary = doors[door_id]
	if not force and (scene_running or bool(d.get("locked", false))):
		return false
	if not is_open and not force and actor_world.is_finite() and _body_in_doorway(d, actor_world):
		_door_pending_close[door_id] = true
		return false
	_door_pending_close.erase(door_id)
	var changed: bool = bool(d.open) != is_open
	d.open = is_open
	var target_ang: float = float(d.get("open_angle", -1.55)) if is_open else 0.0
	_door_targets[door_id] = target_ang
	var g = ground if ground != null else _ground
	var bkey: String = str(d.block_key)
	if g != null and bkey != "" and blocks.has(bkey):
		if is_open:
			g.blocks.erase(bkey)
		else:
			g.blocks[bkey] = blocks[bkey]
	if not _door_pivots.has(door_id):
		var dn: Node3D = _door_nodes.get(door_id)
		if is_instance_valid(dn):
			dn.visible = not is_open
	if changed:
		door_changed.emit(door_id, is_open)
	return true


## Toggles either one door (`toggle_door(door_id, ground)`) or all manual doors (`toggle_door(ground)`).
func toggle_door(door_or_ground: Variant, ground = null, force := false, actor_world := Vector3.INF) -> bool:
	if door_or_ground is String:
		var did := str(door_or_ground)
		if not doors.has(did):
			return false
		var want := not bool(doors[did].open)
		if not set_door_open(did, want, ground, force, actor_world):
			return bool(doors[did].open)
		return want
	var g = door_or_ground if door_or_ground != null else _ground
	var any_open := false
	for did in doors:
		if bool(doors[did].get("auto", false)):
			continue
		var want := not bool(doors[did].open)
		set_door_open(did, want, g, force, actor_world)
		any_open = any_open or bool(doors[did].open)
	return any_open


func set_doors_open(is_open: bool, ground = null, force := true) -> void:
	for did in doors:
		set_door_open(did, is_open, ground, force)


## Snaps animated doors and eye adaptation immediately (after a load or camera cut).
func arrive(eye_world := Vector3.INF, actor_world := Vector3.INF, daylight := 1.0) -> void:
	var who_pos := actor_world if actor_world.is_finite() else eye_world
	if who_pos.is_finite():
		_step_auto_doors(who_pos, true)
	for did in doors:
		var target := float(_door_targets.get(did, 0.0))
		_door_angles[did] = target
		var piv: Node3D = _door_pivots.get(did)
		if is_instance_valid(piv):
			piv.rotation.y = target
	if eye_world.is_finite():
		eye_scale = eye_adaptation(eye_world, daylight)
		_apply_light()
		_update_visibility(eye_world)


## Returns the room record containing `world_pos` (respecting storey Y bounds), or `{}` outside.
func room_at(world_pos: Vector3) -> Dictionary:
	var p2 := Vector2(world_pos.x, world_pos.z)
	for r in rooms:
		if r.has("low") and (world_pos.y < float(r.low) or world_pos.y > float(r.high)):
			continue
		var ring: PackedVector2Array = r.ring
		if ring.size() >= 3 and Geometry2D.is_point_in_polygon(p2, ring):
			return r
	return {}


## True when `world_pos` lies inside any declared room polygon or `inside` box.
func is_inside(world_pos: Vector3) -> bool:
	if not room_at(world_pos).is_empty():
		return true
	var lp := to_local_point(world_pos)
	for box in _inside_boxes:
		if lp.x >= box[0] and lp.x <= box[2] and lp.z >= box[1] and lp.z <= box[3]:
			if box.size() < 6 or (lp.y >= box[4] and lp.y <= box[5]):
				return true
	return false


## Fraction [0, 1] of openness for a room's doors (1.0 when open or when no doors close it).
func opening_for(room: Dictionary) -> float:
	var linked: Array = room.get("doors", [])
	if linked.is_empty():
		if doors.is_empty():
			return 1.0
		var any_open := 0.0
		for did in doors:
			any_open = maxf(any_open, _door_openness(did))
		return any_open
	var best := 0.0
	for did in linked:
		best = maxf(best, _door_openness(str(did)))
	return best


func _door_openness(door_id: String) -> float:
	if not doors.has(door_id):
		return 1.0
	var d: Dictionary = doors[door_id]
	var max_ang := absf(float(d.get("open_angle", -1.55)))
	if max_ang > 0.05 and _door_pivots.has(door_id):
		return clampf(absf(float(_door_angles.get(door_id, 0.0))) / max_ang, 0.0, 1.0)
	return 1.0 if bool(d.open) else 0.0


## Share of open daylight around `eye_world` (0..1), for `lighting/light_rig.gd` `local_level`.
func local_level(eye_world: Vector3) -> float:
	if not is_inside(eye_world):
		return 1.0
	var lp := to_local_point(eye_world)
	if not _inside_boxes.is_empty():
		var b: Array = _inside_boxes[0]
		var depth := maxf(1.0, float(b[3]) - float(b[1]))
		var frac := clampf((lp.z - float(b[1])) / minf(depth, 6.0), 0.0, 1.0)
		return lerpf(minf(0.45, _inside_level * 1.6), _inside_level, frac)
	return _inside_level


## Share of indoor baked light seen by an eye at `eye_world` given exterior `daylight` (0..1).
## Outside in bright daylight, rooms look dimmer until the eye enters and adapts.
func eye_adaptation(eye_world: Vector3, daylight := 1.0) -> float:
	var day := clampf(daylight, 0.0, 1.0)
	if day <= 0.05:
		return 1.0
	var outside_dist := _distance_outside(eye_world)
	if outside_dist <= 0.0:
		return 1.0
	var t := smoothstep(0.0, 1.0, outside_dist / 0.9) * smoothstep(0.15, 0.75, day)
	return lerpf(1.0, _from_outside, t)


## False when the eye stands in an enclosed stairwell where exterior town meshes are invisible.
func outside_visible(eye_world: Vector3) -> bool:
	return not _in_stairwell(to_local_point(eye_world))


## Sets baked room sky and lamp light (linear colours) across all parts and lamps.
func light(sky: Color, lamps: Color) -> void:
	sky_color = sky
	lamp_color = lamps
	_apply_light()


## Updates lighting from time of day (0..24 h) using optional `day_table` or a clean daylight curve.
func set_hour(h: float) -> void:
	_hour = fposmod(h, 24.0)
	var day := _daylight_at(_hour)
	lamps_on = day < 0.25 or bool(data.get("lamps_always_on", false))
	var sky := Color(0.95, 0.97, 1.0) * (0.08 + 4.2 * day)
	var lamp_e := float(data.get("lamp_energy", lerpf(3.6, 1.6, day))) if lamps_on else 0.0
	light(sky, Color(1.0, 0.92, 0.80) * lamp_e)


## Updates lighting from sun elevation (`sun_y = sun_direction.y`, -1..1).
func sync_light(sun_y: float, sun_visible := true) -> void:
	var day := smoothstep(-0.08, 0.30, sun_y) * (1.0 if sun_visible else 0.0)
	lamps_on = sun_y < 0.12 or not sun_visible or bool(data.get("lamps_always_on", false))
	var sky := Color(0.95, 0.97, 1.0) * (0.08 + 4.2 * day)
	var lamp_e := float(data.get("lamp_energy", lerpf(3.8, 1.7, day))) if lamps_on else 0.0
	light(sky, Color(1.0, 0.92, 0.80) * lamp_e)


## Advances proximity streaming, doors, eye adaptation, and part visibility culling.
func step(dt: float, eye_world: Vector3, actor_world := Vector3.INF, daylight := 1.0) -> void:
	var safe_dt := maxf(0.0, minf(dt, 0.25))
	if is_finite(reach) and eye_world.is_finite():
		near(eye_world)
	var who_pos := actor_world if actor_world.is_finite() else eye_world
	if who_pos.is_finite():
		_step_auto_doors(who_pos, false)
		for did in _door_pending_close.keys():
			if doors.has(did) and not _body_in_doorway(doors[did], who_pos):
				set_door_open(did, false, _ground, true)
	for did in doors:
		var target := float(_door_targets.get(did, 0.0))
		var cur := float(_door_angles.get(did, 0.0))
		var spd := float(doors[did].get("speed", DEFAULT_DOOR_SPEED))
		if absf(target - cur) > 1e-4:
			cur = move_toward(cur, target, safe_dt * spd)
			_door_angles[did] = cur
			var piv: Node3D = _door_pivots.get(did)
			if is_instance_valid(piv):
				piv.rotation.y = cur
	if eye_world.is_finite():
		var want_eye := eye_adaptation(eye_world, daylight)
		if absf(want_eye - eye_scale) > 0.002:
			eye_scale = move_toward(eye_scale, want_eye, safe_dt * _eye_rate)
			_apply_light()
		_update_visibility(eye_world)


## Plain JSON-safe snapshot of mutable door and lamp state.
func snapshot() -> Dictionary:
	var d_snap := {}
	for did in doors:
		d_snap[did] = bool(doors[did].open)
	return {"doors": d_snap, "lamps_on": lamps_on}


## Restores mutable door and lamp state from `snapshot()`.
func restore(snap: Dictionary, ground = null) -> void:
	var d_snap: Variant = snap.get("doors", {})
	if d_snap is Dictionary:
		for did in d_snap:
			if doors.has(str(did)):
				set_door_open(str(did), bool(d_snap[did]), ground, true)
				var ang := float(_door_targets.get(str(did), 0.0))
				_door_angles[str(did)] = ang
				var piv: Node3D = _door_pivots.get(str(did))
				if is_instance_valid(piv):
					piv.rotation.y = ang
	if snap.has("lamps_on"):
		lamps_on = bool(snap.lamps_on)
		_apply_light()


# ------------------------------------------------------------ metadata extraction

func _build_metadata(spec: Dictionary) -> void:
	var shell_rel := str(spec.get("shell", ""))
	if shell_rel != "":
		_shell_path = _resolve_path(shell_rel)
		if ResourceLoader.exists(_shell_path):
			_shell_packed = load(_shell_path)
			if _shell_packed != null:
				var probe := _shell_packed.instantiate()
				if probe is Node3D:
					_extract_shell_node(probe)
					probe.free()

	# Named places / anchors.
	for dict_key in ["anchors", "places"]:
		var raw_a: Variant = spec.get(dict_key, {})
		if not raw_a is Dictionary:
			continue
		for k in raw_a:
			var name := str(k)
			var val: Variant = raw_a[k]
			if val is Array and val.size() >= 3:
				anchors[name] = frame * _vec3(val)
				turns[name] = frame.basis.get_euler().y
			elif val is Dictionary and val.has("at"):
				anchors[name] = frame * _vec3(val.at)
				turns[name] = frame.basis.get_euler().y + float(val.get("yaw", 0.0))

	# Multi-storey stair flights go BEFORE flat floors so treads take precedence over floors underneath,
	# while tight [step_y - 0.28, step_y + 0.28] storey windows let walkers pass freely under higher flights.
	var def_ceil := float(spec.get("ceiling", DEFAULT_CEILING))
	var def_indoor := bool(spec.get("indoor", true))
	for i in (spec.get("stairs", []) as Array).size():
		var st: Variant = spec.stairs[i]
		if st is Dictionary:
			_add_stair_floors(st, i, def_ceil, def_indoor)

	# Explicit floors.
	for i in (spec.get("floors", []) as Array).size():
		var f: Variant = spec.floors[i]
		if not f is Dictionary:
			continue
		_add_floor_spec(f, i, def_ceil, def_indoor)

	# Explicit solid walls / furniture blocks.
	var solids_raw: Variant = spec.get("solids", spec.get("blocks", []))
	if solids_raw is Dictionary:
		for sid in solids_raw:
			if solids_raw[sid] is Dictionary:
				_add_solid_spec(str(sid), solids_raw[sid])
	elif solids_raw is Array:
		for i in solids_raw.size():
			var b: Variant = solids_raw[i]
			if b is Dictionary:
				_add_solid_spec(str(b.get("id", "solid_%d" % i)), b)

	# Doors between inside and outside or between rooms.
	var doors_raw: Variant = spec.get("doors", [])
	if doors_raw is Array:
		for i in doors_raw.size():
			var d: Variant = doors_raw[i]
			if d is Dictionary:
				_add_door_spec(d, i)

	# Rooms (world XZ polygons with storey bounds and acoustic shut/open dB).
	for i in (spec.get("rooms", []) as Array).size():
		var r: Variant = spec.rooms[i]
		if not r is Dictionary or not r.get("ring") is Array:
			continue
		var ring := PackedVector2Array()
		for pt in r.ring:
			if pt is Array and pt.size() >= 2:
				var wp := frame * Vector3(float(pt[0]), 0.0, float(pt[1]))
				ring.append(Vector2(wp.x, wp.z))
		if ring.size() < 3:
			continue
		var entry := {
			"id": str(r.get("id", "room_%d" % i)),
			"venue": venue_id,
			"ring": ring,
			"step": str(r.get("step", "step_wood")),
			"shut": float(r.get("shut", 22.0)),
			"open": float(r.get("open", r.get("shut", 10.0))),
			"doors": r.get("doors", []) if r.get("doors") is Array else [],
		}
		var st_arr: Variant = r.get("storey", null)
		if st_arr is Array and st_arr.size() >= 2:
			entry["low"] = frame.origin.y + float(st_arr[0])
			entry["high"] = frame.origin.y + float(st_arr[1])
		elif r.has("low") and r.has("high"):
			entry["low"] = frame.origin.y + float(r.low)
			entry["high"] = frame.origin.y + float(r.high)
		rooms.append(entry)

	# Inside boxes and stairwells in building-local metres.
	for box in (spec.get("inside", []) as Array):
		if box is Array and box.size() >= 4:
			var arr := [float(box[0]), float(box[1]), float(box[2]), float(box[3])]
			if box.size() >= 6:
				arr.append(float(box[4]))
				arr.append(float(box[5]))
			_inside_boxes.append(arr)
	for sw in (spec.get("stairwells", []) as Array):
		if sw is Array and sw.size() >= 4:
			var arr := [float(sw[0]), float(sw[1]), float(sw[2]), float(sw[3])]
			arr.append(float(sw[4]) if sw.size() >= 5 else -1.0)
			arr.append(float(sw[5]) if sw.size() >= 6 else 12.0)
			_stairwells.append(arr)


func _add_floor_spec(f: Dictionary, idx: int, def_ceil: float, def_indoor: bool) -> void:
	var fid := "%s:%s" % [venue_id, str(f.get("id", "floor_%d" % idx))]
	var min_x := 0.0
	var max_x := 0.0
	var min_z := 0.0
	var max_z := 0.0
	var local_y := 0.0
	var local_rot := float(f.get("rotation", 0.0))
	if f.has("min_x") and f.has("max_x") and f.has("min_z") and f.has("max_z"):
		min_x = float(f.min_x)
		max_x = float(f.max_x)
		min_z = float(f.min_z)
		max_z = float(f.max_z)
		local_y = float(f.get("y", 0.0))
	elif f.has("at") and f.has("size"):
		var at := _vec3(f.at)
		var sz := _vec3(f.size)
		min_x = at.x - sz.x * 0.5
		max_x = at.x + sz.x * 0.5
		min_z = at.z - sz.z * 0.5
		max_z = at.z + sz.z * 0.5
		local_y = at.y + sz.y * 0.5
	else:
		return
	var mid_local := Vector3((min_x + max_x) * 0.5, local_y, (min_z + max_z) * 0.5)
	var mid_world := frame * mid_local
	var hx := (max_x - min_x) * 0.5
	var hz := (max_z - min_z) * 0.5
	var row := {
		"id": fid,
		"min_x": mid_world.x - hx,
		"max_x": mid_world.x + hx,
		"min_z": mid_world.z - hz,
		"max_z": mid_world.z + hz,
		"y": mid_world.y,
		"rotation": frame.basis.get_euler().y + local_rot,
		"indoor": bool(f.get("indoor", def_indoor)),
		"ceiling": float(f.get("ceiling", def_ceil)),
		"kind": str(f.get("kind", f.get("sound", "wood"))),
	}
	var st: Variant = f.get("storey", null)
	if st is Array and st.size() >= 2:
		row["low"] = frame.origin.y + float(st[0])
		row["high"] = frame.origin.y + float(st[1])
	elif f.has("low") and f.has("high"):
		row["low"] = frame.origin.y + float(f.low)
		row["high"] = frame.origin.y + float(f.high)
	floors.append(row)


func _add_stair_floors(st: Dictionary, idx: int, def_ceil: float, def_indoor: bool) -> void:
	var b := _vec3(st.get("bottom", st.get("from", [0, 0, 0])))
	var t := _vec3(st.get("top", st.get("to", [0, 3, 4])))
	var width := maxf(0.4, float(st.get("width", 1.2)))
	var dy := t.y - b.y
	var horiz := Vector2(t.x - b.x, t.z - b.z)
	var run := horiz.length()
	if run < 0.2:
		return
	var risers := int(st.get("risers", maxi(2, ceili(absf(dy) / DEFAULT_RISER_MAX))))
	var tread := run / float(risers)
	var dir2 := horiz / run
	var yaw := atan2(-dir2.x, -dir2.y)
	var base_id := str(st.get("id", "stair_%d" % idx))
	var band := maxf(0.28, absf(dy) / float(risers) * 1.45)
	for s in risers:
		var frac := (float(s) + 0.5) / float(risers)
		var step_y := lerpf(b.y, t.y, float(s + 1) / float(risers))
		var mid := Vector3(lerpf(b.x, t.x, frac), step_y, lerpf(b.z, t.z, frac))
		var world_mid := frame * mid
		var hx := width * 0.5
		var hz := tread * 0.5 + 0.025
		var row := {
			"id": "%s:%s_%02d" % [venue_id, base_id, s],
			"min_x": world_mid.x - hx,
			"max_x": world_mid.x + hx,
			"min_z": world_mid.z - hz,
			"max_z": world_mid.z + hz,
			"y": world_mid.y,
			"rotation": frame.basis.get_euler().y + yaw,
			"indoor": bool(st.get("indoor", def_indoor)),
			"ceiling": float(st.get("ceiling", def_ceil)),
			"kind": str(st.get("kind", "stair")),
			"low": world_mid.y - band,
			"high": world_mid.y + band,
		}
		floors.append(row)


func _add_solid_spec(sid: String, b: Dictionary) -> void:
	if not b.has("at") or not b.has("size"):
		return
	var key := "%s:%s" % [venue_id, sid]
	var at_world := frame * _vec3(b.at)
	var entry := {
		"at": at_world,
		"size": _vec3(b.size),
		"rotation": frame.basis.get_euler().y + float(b.get("rotation", 0.0)),
		"kind": str(b.get("kind", "wall")),
	}
	var st: Variant = b.get("storey", null)
	if st is Array and st.size() >= 2:
		entry["low"] = frame.origin.y + float(st[0])
		entry["high"] = frame.origin.y + float(st[1])
	elif b.has("low") and b.has("high"):
		entry["low"] = frame.origin.y + float(b.low)
		entry["high"] = frame.origin.y + float(b.high)
	(overheads if bool(b.get("overhead", false)) else blocks)[key] = entry


func _add_door_spec(d: Dictionary, idx: int) -> void:
	var did := str(d.get("id", "door_%d" % idx))
	var local_at := _vec3(d.get("at", [0, 1, 0]))
	var sz := _vec3(d.get("size", [0.9, 2.1, 0.1]))
	var local_yaw := float(d.get("yaw", d.get("rotation", 0.0)))
	var world_at := frame * local_at
	var is_open := bool(d.get("open", false))
	var is_auto := bool(d.get("auto", false))
	var open_ang := float(d.get("open_angle", -1.55))
	var bkey := ""
	if bool(d.get("block", not is_auto)):
		bkey = "%s:door_%s" % [venue_id, did]
		var entry := {
			"at": world_at,
			"size": sz,
			"rotation": frame.basis.get_euler().y + local_yaw,
			"kind": "door",
		}
		var st: Variant = d.get("storey", null)
		if st is Array and st.size() >= 2:
			entry["low"] = frame.origin.y + float(st[0])
			entry["high"] = frame.origin.y + float(st[1])
		elif d.has("low") and d.has("high"):
			entry["low"] = frame.origin.y + float(d.low)
			entry["high"] = frame.origin.y + float(d.high)
		blocks[bkey] = entry
	var hinge_local := _vec3(d.get("hinge", Vector3.INF), Vector3.INF)
	if not hinge_local.is_finite():
		var h_off := Vector3(-sz.x * 0.5, 0.0, 0.0).rotated(Vector3.UP, local_yaw)
		hinge_local = Vector3(local_at.x + h_off.x, local_at.y - sz.y * 0.5, local_at.z + h_off.z)
	doors[did] = {
		"id": did,
		"local_at": local_at,
		"world_at": world_at,
		"size": sz,
		"local_yaw": local_yaw,
		"hinge": hinge_local,
		"open_angle": open_ang,
		"open": is_open,
		"auto": is_auto,
		"auto_radius": float(d.get("auto_radius", 1.65)),
		"outside": bool(d.get("outside", false)),
		"locked": bool(d.get("locked", false)),
		"speed": float(d.get("speed", DEFAULT_DOOR_SPEED)),
		"block_key": bkey,
		"leaf_node": str(d.get("leaf_node", "")),
		"draw": bool(d.get("draw", d.has("color"))),
		"color": str(d.get("color", "#6b4f3a")),
		"radius": float(d.get("radius", 2.0)),
		"label": str(d.get("label", "")),
	}
	var start_ang := open_ang if is_open else 0.0
	_door_angles[did] = start_ang
	_door_targets[did] = start_ang
	if not anchors.has(did):
		anchors[did] = world_at
		turns[did] = frame.basis.get_euler().y + local_yaw


func _extract_shell_node(node: Node3D) -> void:
	var anchor_group := node.get_node_or_null("Anchors")
	if anchor_group:
		for child in anchor_group.get_children():
			if child is Node3D:
				anchors[str(child.name)] = frame * child.position
				turns[str(child.name)] = (frame.basis * child.basis).get_euler().y
	var floor_group := node.get_node_or_null("Floors")
	if floor_group:
		for child in floor_group.get_children():
			if child is MeshInstance3D and child.mesh != null:
				var mi: MeshInstance3D = child
				var box: AABB = mi.mesh.get_aabb()
				var middle: Vector3 = frame * (mi.position + box.get_center())
				var pos: Vector3 = middle - box.size * 0.5
				var row := {
					"id": "%s:%s" % [venue_id, str(child.name)],
					"min_x": pos.x,
					"max_x": pos.x + box.size.x,
					"min_z": pos.z,
					"max_z": pos.z + box.size.z,
					"y": pos.y + box.size.y,
					"rotation": frame.basis.get_euler().y,
					"indoor": true,
					"ceiling": float(data.get("ceiling", DEFAULT_CEILING)),
				}
				var storey: Variant = child.get_meta(&"storey", [])
				if storey is Array and storey.size() >= 2:
					row["low"] = frame.origin.y + float(storey[0])
					row["high"] = frame.origin.y + float(storey[1])
				floors.append(row)
	var solid_group := node.get_node_or_null("Solids")
	if solid_group:
		for child in solid_group.get_children():
			if child is MeshInstance3D and child.mesh != null:
				var mi: MeshInstance3D = child
				var box: AABB = mi.mesh.get_aabb()
				var cname := str(mi.name)
				var key := "%s:%s" % [venue_id, cname]
				var center: Vector3 = frame * (mi.position + mi.basis * box.get_center())
				var is_door := bool(child.get_meta(&"door", false))
				var entry := {
					"at": center,
					"size": box.size,
					"rotation": child.rotation.y + frame.basis.get_euler().y,
					"kind": "door" if is_door else "wall",
				}
				var storey: Variant = child.get_meta(&"storey", [])
				if storey is Array and storey.size() >= 2:
					entry["low"] = frame.origin.y + float(storey[0])
					entry["high"] = frame.origin.y + float(storey[1])
				blocks[key] = entry
				if is_door:
					doors[cname] = {
						"id": cname,
						"local_at": child.position + child.basis * box.get_center(),
						"world_at": center,
						"size": box.size,
						"local_yaw": child.rotation.y,
						"hinge": child.position,
						"open_angle": -1.55,
						"open": false,
						"auto": false,
						"auto_radius": 1.65,
						"outside": false,
						"locked": false,
						"speed": DEFAULT_DOOR_SPEED,
						"block_key": key,
						"leaf_node": "Solids/" + cname,
						"draw": false,
						"color": "#6b4f3a",
						"radius": 2.0,
						"label": "",
						"anchor": str(child.get_meta(&"anchor", "")),
					}
					_door_angles[cname] = 0.0
					_door_targets[cname] = 0.0
	# The walls over its doors, boxes in the same form: they stop the eye and nobody who walks.
	var over_group := node.get_node_or_null("Overheads")
	if over_group:
		for child in over_group.get_children():
			if child is MeshInstance3D and child.mesh != null:
				var box: AABB = child.mesh.get_aabb()
				overheads["%s:%s" % [venue_id, str(child.name)]] = {
					"at": frame * (child.position + child.basis * box.get_center()),
					"size": box.size,
					"rotation": child.rotation.y + frame.basis.get_euler().y,
				}


# ------------------------------------------------------------ visuals mounting

func _mount_visuals(gently := false) -> bool:
	if _drawn:
		return true
	_visual_root = Node3D.new()
	_visual_root.name = "Visuals"
	add_child(_visual_root)

	if _shell_path != "":
		if _shell_packed == null and ResourceLoader.exists(_shell_path):
			_shell_packed = load(_shell_path)
		if _shell_packed != null:
			_shell_root = _shell_packed.instantiate()
			_visual_root.add_child(_shell_root)
			for did in doors:
				var leaf_p: String = str(doors[did].get("leaf_node", ""))
				if leaf_p != "":
					var dn := _shell_root.get_node_or_null(leaf_p)
					if dn is Node3D:
						_door_nodes[did] = dn
						dn.visible = not bool(doors[did].open)

	# Data-driven parts (furnished rooms, GLB models, baked lightmaps).
	var parts_raw: Variant = data.get("parts", [])
	if parts_raw is Array:
		for i in parts_raw.size():
			var p: Variant = parts_raw[i]
			if p is Dictionary:
				_mount_part(p, i)

	# Optional box visuals for floors, stairs and solids when `draw: true` or `color` is given.
	_mount_box_visuals()
	_mount_door_visuals()
	_mount_lamps()

	_drawn = true
	_apply_light()
	_outside_due = _outside_path != "" and ResourceLoader.exists(_outside_path)
	if _outside_due:
		if gently:
			return true
		_mount_outside()
	came.emit()
	return true


func _mount_outside() -> void:
	_outside_due = false
	var out_scr: Variant = load(_outside_path)
	if not out_scr is Script:
		return
	var out_inst: Variant = out_scr.new()
	if not out_inst is Node3D:
		return
	outside = out_inst
	outside.transform = frame
	if get_parent() != null:
		get_parent().add_child(outside)
	else:
		add_child(outside)
	if _ground != null:
		_attach_outside(_ground)


func _unmount_visuals() -> void:
	_outside_due = false
	if is_instance_valid(outside):
		if _ground != null:
			_detach_outside(_ground)
		outside.queue_free()
	outside = null
	if is_instance_valid(_visual_root):
		_visual_root.queue_free()
	_visual_root = null
	_shell_root = null
	_parts.clear()
	_lamps.clear()
	_worn.clear()
	_door_nodes.clear()
	_door_pivots.clear()
	_drawn = false


func _mount_part(cfg: Dictionary, idx: int) -> void:
	var pid := str(cfg.get("id", "part_%d" % idx))
	var offset := _vec3(cfg.get("offset", [0.0, float(cfg.get("y", 0.0)), 0.0]))
	var yaw := float(cfg.get("yaw", 0.0))
	var kind := str(cfg.get("kind", "furnished" if cfg.has("furnished") else "model"))
	var node: Node3D = null
	var furn: Furnished = null
	var part_worn: Array[ShaderMaterial] = []

	if kind == "furnished":
		var fpath := _resolve_path(str(cfg.get("furnished", cfg.get("path", cfg.get("file", "")))))
		if fpath == "":
			return
		furn = Furnished.new()
		furn.name = pid
		furn.transform = Transform3D(Basis(Vector3.UP, yaw), offset)
		_visual_root.add_child(furn)
		if not furn.open(fpath):
			furn.queue_free()
			return
		node = furn
		_postprocess_furnished(furn, cfg)
		for m in furn.worn:
			if m is ShaderMaterial:
				part_worn.append(m)
				_worn.append(m)
		if bool(cfg.get("merge_ground", false)) and not _merged_parts.has(idx):
			_merge_furnished_ground(furn, cfg, offset, yaw)
			_merged_parts[idx] = true
	elif kind == "model" or kind == "glb":
		var mpath := _resolve_path(str(cfg.get("model", cfg.get("path", cfg.get("file", "")))))
		if mpath == "":
			return
		node = _load_model(mpath, pid)
		if node == null:
			return
		node.transform = Transform3D(Basis(Vector3.UP, yaw), offset)
		_visual_root.add_child(node)
		_apply_model_materials(node, cfg, part_worn)
		for m in part_worn:
			_worn.append(m)
	else:
		return

	var rec := {
		"id": pid,
		"node": node,
		"kind": kind,
		"cfg": cfg,
		"furnished": furn,
		"worn": part_worn,
		"visible_from": str(cfg.get("visible_from", "always")),
		"visible_range": float(cfg.get("visible_range", INF)),
		"hide_behind_door": str(cfg.get("hide_behind_door", "")),
		"storey": cfg.get("storey", []) if cfg.get("storey") is Array else [],
		"sky_scale": float(cfg.get("sky_scale", 1.0)),
		"lamp_scale": float(cfg.get("lamp_scale", 1.0)),
		"outdoor": bool(cfg.get("outdoor", false)),
	}
	_parts.append(rec)


func _postprocess_furnished(furn: Furnished, cfg: Dictionary) -> void:
	var strip: Array = cfg.get("strip_finishes", []) if cfg.get("strip_finishes") is Array else []
	var tones: Dictionary = cfg.get("tones", {}) if cfg.get("tones") is Dictionary else {}
	var pics: Dictionary = cfg.get("pictures", {}) if cfg.get("pictures") is Dictionary else {}
	var grain_cfg: Dictionary = cfg.get("scan_grain", {}) if cfg.get("scan_grain") is Dictionary else {}
	var grain_scan := str(grain_cfg.get("scan", ""))
	var grain_finishes: Array = grain_cfg.get("finishes", []) if grain_cfg.get("finishes") is Array else []
	var layers := int(cfg.get("layers", 0))
	var cast_shadow := bool(cfg.get("cast_shadow", false))
	var seen_mats := {}

	for mesh_node: MeshInstance3D in furn.find_children("*", "MeshInstance3D", true, false):
		if mesh_node.mesh == null:
			continue
		if not strip.is_empty():
			var kept := ArrayMesh.new()
			var over := []
			for i in mesh_node.mesh.get_surface_count():
				var plain := mesh_node.mesh.surface_get_material(i)
				if plain != null and strip.has(plain.resource_name):
					continue
				kept.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh_node.mesh.surface_get_arrays(i))
				kept.surface_set_material(kept.get_surface_count() - 1, plain)
				over.append(mesh_node.get_surface_override_material(i))
			if kept.get_surface_count() < mesh_node.mesh.get_surface_count():
				mesh_node.mesh = kept
				for i in over.size():
					mesh_node.set_surface_override_material(i, over[i])
		for i in mesh_node.mesh.get_surface_count():
			var plain := mesh_node.mesh.surface_get_material(i)
			if plain == null:
				continue
			var finish := plain.resource_name
			var m := mesh_node.get_active_material(i)
			var m_key := "%d:%s" % [m.get_instance_id() if m != null else 0, finish]
			if seen_mats.has(m_key):
				continue
			seen_mats[m_key] = true
			if tones.has(finish):
				var tone := _color(tones[finish])
				if m is ShaderMaterial:
					m.set_shader_parameter("tint", tone)
				elif m is BaseMaterial3D:
					m.albedo_color = tone
			if grain_scan != "" and grain_finishes.has(finish) and m is ShaderMaterial and _scans != null and _scans.rows.has(grain_scan):
				var row: Dictionary = _scans.rows[grain_scan]
				var mean: Array = row.get("mean", [0.5, 0.5, 0.5])
				var base_tone := _color(tones.get(finish, Color.WHITE)).srgb_to_linear()
				m.set_shader_parameter("picture", _scans.picture(grain_scan, "diff"))
				m.set_shader_parameter("tint", Color(
					base_tone.r / maxf(0.05, float(mean[0])),
					base_tone.g / maxf(0.05, float(mean[1])),
					base_tone.b / maxf(0.05, float(mean[2]))).linear_to_srgb())
				continue
			if pics.has(finish) and m is ShaderMaterial:
				var pval: Variant = pics[finish]
				var pname := str(pval[0]) if pval is Array and not pval.is_empty() else str(pval)
				var pic_dir_rel := str(cfg.get("pictures_dir", data.get("pictures_dir", "")))
				var tex: Texture2D = null
				if pic_dir_rel != "":
					tex = _find_texture(_resolve_path(pic_dir_rel), pname)
				if tex == null:
					tex = _find_texture(base_dir, pname)
				if tex == null:
					tex = _load_texture(_resolve_path(pname))
				if tex != null:
					m.set_shader_parameter("picture", tex)
				if pval is Array and pval.size() > 1:
					m.set_shader_parameter("tint", _color(pval[1]))
		if layers > 0:
			mesh_node.layers = layers
		if not cast_shadow:
			mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _merge_furnished_ground(furn: Furnished, cfg: Dictionary, offset: Vector3, yaw: float) -> void:
	var local_xf := Transform3D(Basis(Vector3.UP, yaw), offset)
	var st: Variant = cfg.get("storey", null)
	for f in furn.floors:
		var mid := Vector3((float(f.min_x) + float(f.max_x)) * 0.5, float(f.y), (float(f.min_z) + float(f.max_z)) * 0.5)
		var world_mid := frame * (local_xf * mid)
		var hx := (float(f.max_x) - float(f.min_x)) * 0.5
		var hz := (float(f.max_z) - float(f.min_z)) * 0.5
		var row := {
			"id": "%s:%s:%s" % [venue_id, str(cfg.get("id", "part")), str(f.get("id", "floor"))],
			"min_x": world_mid.x - hx,
			"max_x": world_mid.x + hx,
			"min_z": world_mid.z - hz,
			"max_z": world_mid.z + hz,
			"y": world_mid.y,
			"rotation": frame.basis.get_euler().y + yaw,
			"indoor": true,
			"ceiling": float(f.get("ceiling", data.get("ceiling", DEFAULT_CEILING))),
			"kind": str(f.get("sound", "wood")),
		}
		if st is Array and st.size() >= 2:
			row["low"] = frame.origin.y + float(st[0])
			row["high"] = frame.origin.y + float(st[1])
		floors.append(row)
		if _ground != null:
			_ground.floors.insert(floors.size() - 1, row)
	for bid in furn.blocks:
		var b: Dictionary = furn.blocks[bid]
		var key := "%s:%s:%s" % [venue_id, str(cfg.get("id", "part")), str(bid)]
		var entry := {
			"at": frame * (local_xf * b.at),
			"size": b.size,
			"rotation": frame.basis.get_euler().y + yaw + float(b.get("rotation", 0.0)),
			"kind": str(b.get("kind", "wall")),
		}
		if st is Array and st.size() >= 2:
			entry["low"] = frame.origin.y + float(st[0])
			entry["high"] = frame.origin.y + float(st[1])
		blocks[key] = entry
		if _ground != null:
			_ground.blocks[key] = entry


func _apply_model_materials(model: Node3D, cfg: Dictionary, part_worn: Array[ShaderMaterial]) -> void:
	var finishes: Dictionary = cfg.get("finishes", {}) if cfg.get("finishes") is Dictionary else {}
	var baked_cfg: Dictionary = cfg.get("baked_light", {}) if cfg.get("baked_light") is Dictionary else {}
	var room_json_rel := str(cfg.get("room_json", ""))
	if room_json_rel != "":
		var rj_path := _resolve_path(room_json_rel)
		if FileAccess.file_exists(rj_path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(rj_path))
			if parsed is Dictionary:
				baked_cfg = parsed.duplicate(true)
				if not baked_cfg.has("folder"):
					baked_cfg["folder"] = rj_path.get_base_dir()

	var pages := []
	if not baked_cfg.is_empty():
		var folder := _resolve_path(str(baked_cfg.get("folder", "")))
		var scales: Array = baked_cfg.get("scales", [])
		for i in scales.size():
			var lt := _load_texture(folder.path_join("light%d.png" % i))
			var tt := _load_texture(folder.path_join("tint%d.png" % i))
			pages.append([lt, tt, _vec3(scales[i])])

	var cache := {}
	var cast_shadow := bool(cfg.get("cast_shadow", true))
	var layers := int(cfg.get("layers", 0))
	var baked_finishes: Dictionary = baked_cfg.get("finishes", {}) if baked_cfg.get("finishes") is Dictionary else {}
	var page_map: Dictionary = baked_cfg.get("pages", {}) if baked_cfg.get("pages") is Dictionary else {}
	var fallback_dir := _resolve_path(str(cfg.get("texture_dir", baked_cfg.get("folder", ""))))

	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null:
			continue
		if not cast_shadow:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if layers > 0:
			node.layers = layers
		var nname := str(node.name).trim_suffix("0")
		var page_idx := int(page_map.get(str(node.name), page_map.get(nname, 0)))
		for i in node.mesh.get_surface_count():
			var plain := node.mesh.surface_get_material(i)
			var fname := plain.resource_name if plain != null else ""
			if not pages.is_empty() and page_idx < pages.size() and baked_finishes.has(fname):
				var bf: Dictionary = baked_finishes[fname]
				if bool(bf.get("baked", false)):
					var ckey := "baked:%s:%d" % [fname, page_idx]
					if not cache.has(ckey):
						var sm := ShaderMaterial.new()
						sm.shader = Baked
						sm.set_shader_parameter("tint", _color(bf.get("tint", Color.WHITE)))
						var map_name := str(bf.get("map", ""))
						if map_name != "":
							var tex := _find_texture(fallback_dir, map_name)
							if tex != null:
								sm.set_shader_parameter("picture", tex)
						sm.set_shader_parameter("light_page", pages[page_idx][0])
						sm.set_shader_parameter("tint_page", pages[page_idx][1])
						sm.set_shader_parameter("light_scale", pages[page_idx][2])
						cache[ckey] = sm
						part_worn.append(sm)
					node.set_surface_override_material(i, cache[ckey])
					continue
			if finishes.has(fname) or finishes.has(fname.get_slice("@", 0)):
				var fspec: Variant = finishes.get(fname, finishes.get(fname.get_slice("@", 0)))
				if fspec is Array and fspec.size() >= 1:
					fspec = {
						"color": fspec[0],
						"roughness": float(fspec[1]) if fspec.size() > 1 else 0.75,
						"metallic": float(fspec[2]) if fspec.size() > 2 else 0.0,
					}
				if fspec is Dictionary:
					var fkey := "plain:" + fname
					if not cache.has(fkey):
						var mat := StandardMaterial3D.new()
						if fspec.has("color"):
							mat.albedo_color = _color(fspec.color)
						mat.roughness = float(fspec.get("roughness", 0.75))
						mat.metallic = float(fspec.get("metallic", 0.0))
						if bool(fspec.get("vertex_color", false)):
							mat.vertex_color_use_as_albedo = true
							mat.vertex_color_is_srgb = true
						if bool(fspec.get("cull_disabled", false)):
							mat.cull_mode = BaseMaterial3D.CULL_DISABLED
						if fspec.has("emission"):
							mat.emission_enabled = true
							mat.emission = _color(fspec.emission)
							mat.emission_energy_multiplier = float(fspec.get("emission_energy", 1.0))
						if fspec.has("texture"):
							var t := _load_texture(_resolve_path(str(fspec.texture)))
							if t != null:
								mat.albedo_texture = t
						cache[fkey] = mat
					node.set_surface_override_material(i, cache[fkey])


func _mount_box_visuals() -> void:
	var box_parent := Node3D.new()
	box_parent.name = "Boxes"
	var added := false

	for f in (data.get("floors", []) as Array):
		if not f is Dictionary or (not bool(f.get("draw", false)) and not f.has("color")):
			continue
		var min_x := float(f.get("min_x", 0.0))
		var max_x := float(f.get("max_x", 0.0))
		var min_z := float(f.get("min_z", 0.0))
		var max_z := float(f.get("max_z", 0.0))
		var y := float(f.get("y", 0.0))
		var thick := float(f.get("thickness", 0.14))
		var mi := _make_box_mesh(
			Vector3((min_x + max_x) * 0.5, y - thick * 0.5, (min_z + max_z) * 0.5),
			Vector3(maxf(0.05, max_x - min_x), thick, maxf(0.05, max_z - min_z)),
			_color(f.get("color", "#8a7f70")),
			float(f.get("rotation", 0.0)))
		box_parent.add_child(mi)
		added = true

	for st in (data.get("stairs", []) as Array):
		if not st is Dictionary or (not bool(st.get("draw", true)) and not st.has("color")):
			continue
		var b := _vec3(st.get("bottom", st.get("from", [0, 0, 0])))
		var t := _vec3(st.get("top", st.get("to", [0, 3, 4])))
		var width := maxf(0.4, float(st.get("width", 1.2)))
		var dy := t.y - b.y
		var horiz := Vector2(t.x - b.x, t.z - b.z)
		var run := horiz.length()
		if run < 0.2:
			continue
		var risers := int(st.get("risers", maxi(2, ceili(absf(dy) / DEFAULT_RISER_MAX))))
		var riser_h := absf(dy) / float(risers)
		var tread := run / float(risers)
		var dir2 := horiz / run
		var yaw := atan2(-dir2.x, -dir2.y)
		var col := _color(st.get("color", "#7b6550"))
		for s in risers:
			var frac := (float(s) + 0.5) / float(risers)
			var step_top := lerpf(b.y, t.y, float(s + 1) / float(risers))
			var mi := _make_box_mesh(
				Vector3(lerpf(b.x, t.x, frac), step_top - riser_h * 0.5, lerpf(b.z, t.z, frac)),
				Vector3(width, riser_h, tread + 0.02),
				col, yaw)
			box_parent.add_child(mi)
			added = true

	var solids_raw: Variant = data.get("solids", data.get("blocks", []))
	var solid_list := []
	if solids_raw is Dictionary:
		for k in solids_raw:
			if solids_raw[k] is Dictionary:
				solid_list.append(solids_raw[k])
	elif solids_raw is Array:
		solid_list = solids_raw
	for s in solid_list:
		if not s is Dictionary or (not bool(s.get("draw", false)) and not s.has("color")):
			continue
		if not s.has("at") or not s.has("size"):
			continue
		var mi := _make_box_mesh(_vec3(s.at), _vec3(s.size), _color(s.get("color", "#c4b69f")), float(s.get("rotation", 0.0)))
		box_parent.add_child(mi)
		added = true

	if added:
		_visual_root.add_child(box_parent)
	else:
		box_parent.free()


func _mount_door_visuals() -> void:
	for did in doors:
		var d: Dictionary = doors[did]
		var leaf_name := str(d.get("leaf_node", ""))
		if leaf_name != "" and not _door_nodes.has(did):
			var found := _visual_root.find_child(leaf_name, true, false)
			if found is Node3D:
				var piv := Node3D.new()
				piv.name = "Hinge_" + did
				piv.position = d.hinge
				_visual_root.add_child(piv)
				found.reparent(piv, false)
				found.position -= d.hinge
				piv.rotation.y = float(_door_angles.get(did, 0.0))
				_door_pivots[did] = piv
				_door_nodes[did] = found
				continue
		if bool(d.get("draw", false)):
			var piv := Node3D.new()
			piv.name = "Hinge_" + did
			piv.position = d.hinge
			piv.rotation.y = float(_door_angles.get(did, 0.0))
			_visual_root.add_child(piv)
			var leaf := _make_box_mesh(
				d.local_at - d.hinge,
				d.size,
				_color(d.get("color", "#6b4f3a")),
				float(d.local_yaw))
			leaf.name = "DoorLeaf_" + did
			piv.add_child(leaf)
			_door_pivots[did] = piv
			_door_nodes[did] = leaf


func _mount_lamps() -> void:
	for row in (data.get("lamps", []) as Array):
		if not row is Dictionary or not row.has("at"):
			continue
		var lamp := OmniLight3D.new()
		lamp.position = _vec3(row.at)
		lamp.omni_range = float(row.get("range", 6.0))
		lamp.light_energy = float(row.get("energy", 0.9))
		lamp.light_color = _color(row.get("color", "#ffcc85"))
		lamp.shadow_enabled = false
		if row.has("layers"):
			lamp.light_cull_mask = int(row.layers)
		_visual_root.add_child(lamp)
		_lamps.append({
			"node": lamp,
			"energy": lamp.light_energy,
			"night_only": bool(row.get("night_only", false)),
			"indoor": bool(row.get("indoor", true)),
		})


# ------------------------------------------------------------ runtime helpers

func _step_auto_doors(actor_world: Vector3, snap: bool) -> void:
	var lp := to_local_point(actor_world)
	for did in doors:
		var d: Dictionary = doors[did]
		if not bool(d.get("auto", false)) or bool(d.get("locked", false)):
			continue
		var rad := float(d.get("auto_radius", 1.65))
		var was_open := bool(d.open)
		var dist := Vector2(lp.x - d.local_at.x, lp.z - d.local_at.z).length()
		var dy := absf(lp.y - (d.local_at.y - d.size.y * 0.5))
		var want := dist < rad * (1.25 if was_open else 1.0) and dy < 2.2
		if want != was_open and (want or not _body_in_doorway(d, actor_world)):
			set_door_open(did, want, _ground, true)
		if snap:
			var ang := float(_door_targets.get(did, 0.0))
			_door_angles[did] = ang
			var piv: Node3D = _door_pivots.get(did)
			if is_instance_valid(piv):
				piv.rotation.y = ang


func _body_in_doorway(d: Dictionary, actor_world: Vector3) -> bool:
	var bkey := str(d.get("block_key", ""))
	if bkey == "" or not blocks.has(bkey):
		return false
	var b: Dictionary = blocks[bkey]
	if b.has("low") and (actor_world.y < float(b.low) or actor_world.y > float(b.high)):
		return false
	var q: Vector3 = (actor_world - (b.at as Vector3)).rotated(Vector3.UP, -float(b.get("rotation", 0.0)))
	var sz: Vector3 = b.size
	return absf(q.x) < sz.x * 0.5 + 0.32 and absf(q.z) < sz.z * 0.5 + 0.32


func _distance_outside(world_pos: Vector3) -> float:
	if is_inside(world_pos):
		return 0.0
	var lp := to_local_point(world_pos)
	var best := INF
	for b in _inside_boxes:
		var dx := maxf(float(b[0]) - lp.x, maxf(0.0, lp.x - float(b[2])))
		var dz := maxf(float(b[1]) - lp.z, maxf(0.0, lp.z - float(b[3])))
		best = minf(best, sqrt(dx * dx + dz * dz))
	if is_finite(best):
		return best
	var p2 := Vector2(world_pos.x, world_pos.z)
	for r in rooms:
		var ring: PackedVector2Array = r.ring
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			var c := Geometry2D.get_closest_point_to_segment(p2, a, b)
			best = minf(best, p2.distance_to(c))
	return best if is_finite(best) else 10.0


func _in_stairwell(local_pt: Vector3) -> bool:
	for sw in _stairwells:
		if local_pt.x >= sw[0] and local_pt.x <= sw[2] and local_pt.z >= sw[1] and local_pt.z <= sw[3]:
			if local_pt.y >= sw[4] and local_pt.y <= sw[5]:
				return true
	return false


func _update_visibility(eye_world: Vector3) -> void:
	if not _drawn:
		return
	var lp := to_local_point(eye_world)
	var indoors := is_inside(eye_world)
	var on_stair := _in_stairwell(lp)
	var dist := Vector2(eye_world.x - frame.origin.x, eye_world.z - frame.origin.z).length()
	for p in _parts:
		var node: Node3D = p.node
		if not is_instance_valid(node):
			continue
		var vis := true
		var vr := float(p.visible_range)
		if is_finite(vr) and dist > vr:
			vis = false
		var vf := str(p.visible_from)
		if vis and vf == "inside":
			vis = indoors or on_stair
		elif vis and vf == "outside":
			vis = not indoors
		elif vis and vf == "storey":
			var st: Array = p.storey
			if st.size() >= 2:
				var in_st := lp.y >= float(st[0]) - 0.5 and lp.y <= float(st[1]) + 0.5
				vis = on_stair or (indoors and in_st)
		var hbd := str(p.hide_behind_door)
		if vis and hbd != "" and doors.has(hbd):
			var shut := not bool(doors[hbd].open) and absf(float(_door_angles.get(hbd, 0.0))) < 0.02
			if shut and not indoors:
				vis = false
		node.visible = vis


func _apply_light() -> void:
	if not _drawn:
		return
	for p in _parts:
		var scale := 1.0 if bool(p.outdoor) else eye_scale
		var s_col := sky_color * float(p.sky_scale) * scale
		var l_col := lamp_color * (float(p.lamp_scale) if lamps_on else 0.0) * scale
		if p.furnished != null and is_instance_valid(p.furnished):
			p.furnished.light(s_col, l_col)
		else:
			for m: ShaderMaterial in p.worn:
				m.set_shader_parameter("sky_light", Vector3(s_col.r, s_col.g, s_col.b))
				m.set_shader_parameter("lamp_light", Vector3(l_col.r, l_col.g, l_col.b))
	for entry in _lamps:
		var lamp: OmniLight3D = entry.node
		if not is_instance_valid(lamp):
			continue
		var on := lamps_on or not bool(entry.night_only)
		lamp.visible = on
		var scale := eye_scale if bool(entry.indoor) else 1.0
		lamp.light_energy = float(entry.energy) * scale


func _daylight_at(h: float) -> float:
	if _day_table.size() >= 2:
		for i in range(1, _day_table.size()):
			var prev: Array = _day_table[i - 1]
			var cur: Array = _day_table[i]
			if h <= float(cur[0]):
				var t := inverse_lerp(float(prev[0]), float(cur[0]), h)
				return clampf(lerpf(float(prev[1]), float(cur[1]), t), 0.0, 1.0)
	if h < 5.5 or h > 19.5:
		return 0.0
	if h < 7.5:
		return smoothstep(5.5, 7.5, h)
	if h > 17.0:
		return 1.0 - smoothstep(17.0, 19.5, h)
	return 1.0


func _attach_outside(ground) -> void:
	if not is_instance_valid(outside):
		return
	if outside.has_method("attach_to"):
		outside.attach_to(ground)
	if outside.has_method("square") and outside.has_method("height") and "places" in ground:
		var back := frame.affine_inverse()
		var here := outside
		var up := frame.origin.y
		var rect: Rect2 = here.square()
		rect.position += Vector2(frame.origin.x, frame.origin.z)
		ground.places.append({
			"id": venue_id,
			"at": rect,
			"height": func(x: float, z: float) -> float:
				var p := back * Vector3(x, 0.0, z)
				return float(here.height(p.x, p.z)) + up,
		})


func _detach_outside(ground) -> void:
	if not is_instance_valid(outside):
		return
	if outside.has_method("detach_from"):
		outside.detach_from(ground)
	if "places" in ground:
		ground.places = ground.places.filter(func(one): return str(one.get("id", "")) != venue_id)


func _door_id_for_block(block_key: String) -> String:
	for did in doors:
		if str(doors[did].get("block_key", "")) == block_key:
			return str(did)
	return ""


# ------------------------------------------------------------ resource helpers

func _resolve_path(rel: String) -> String:
	if rel == "":
		return ""
	if rel.begins_with("res://") or rel.begins_with("user://") or rel.begins_with("/"):
		return rel
	return base_dir.path_join(rel) if base_dir != "" else rel


static func _load_model(path: String, title: String) -> Node3D:
	if path.begins_with("res://") and ResourceLoader.exists(path) and (path.ends_with(".glb") or path.ends_with(".gltf") or path.ends_with(".tscn") or path.ends_with(".scn")):
		var res: Resource = load(path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				inst.name = title
				return inst as Node3D
	if not FileAccess.file_exists(path):
		push_error("Rooms: missing model %s" % path)
		return null
	var bytes := FileAccess.get_file_as_bytes(path)
	if path.ends_with(".gz") or path.ends_with(".gz.bin"):
		bytes = bytes.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if bytes.is_empty() or doc.append_from_buffer(bytes, path.get_base_dir(), state) != OK:
		push_error("Rooms: could not read model %s" % path)
		return null
	var scene := doc.generate_scene(state)
	if scene is Node3D:
		scene.name = title
		return scene
	return null


static func _load_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if path.begins_with("res://") and ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res
	if FileAccess.file_exists(path):
		return Pictures.load_texture(path, false)
	return null


static func _find_texture(folder: String, stem: String) -> Texture2D:
	for ext in ["", ".png", ".jpg", ".webp"]:
		var cand := folder.path_join(stem + ext)
		var tex := _load_texture(cand)
		if tex != null:
			return tex
	return null


static func _make_box_mesh(at: Vector3, extent: Vector3, col: Color, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = extent
	mi.mesh = bm
	mi.position = at
	mi.rotation.y = rot_y
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.85
	mi.material_override = mat
	return mi


static func _vec3(v: Variant, fallback := Vector3.ZERO) -> Vector3:
	if v is Vector3:
		return v
	if v is Array and v.size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return fallback


static func _color(v: Variant) -> Color:
	if v is Color:
		return v
	if v is String:
		return Color(v)
	if v is Array and v.size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]), float(v[3]) if v.size() >= 4 else 1.0)
	return Color.WHITE

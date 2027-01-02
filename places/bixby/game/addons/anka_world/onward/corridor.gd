extends RefCounted
## Seamless road-to-road and road-to-town corridor coordinator without a black frame.
##
## Reads `connections.json` (plus an optional `registration.json` with `ends` and `marks`),
## pre-stages the upcoming road or town while the current scene stays rendered, cancels and
## releases unused staged scenes if the driver turns back, swaps atomically on boundary crossing
## preserving vehicle speed, pose and autopilot intent, and releases the previous scene only
## after the new one is live.
##
##   var corridor := Corridor.new()
##   corridor.open("res://data/connections.json", installed_stretches)
##   corridor.set_active("valley_road", "v1", 1, current_handle)
##   corridor.stage_scene = func(target): return stage_candidate(target)
##   corridor.commit_scene = func(exit, staged, handoff): return activate_candidate(staged, handoff)
##   corridor.release_scene = func(handle, reason): free_candidate(handle)
##   # Each frame:
##   var res := corridor.step(car_pose, car_speed, autopilot_on)

signal prestaged(exit: Dictionary)
signal cancelled(exit: Dictionary)
signal crossed(exit: Dictionary, handoff: Dictionary)
signal handoff_failed(exit: Dictionary, reason: String)

## Start pre-staging when within `max(prestage_distance, speed * prestage_seconds)` of an exit.
var prestage_distance := 220.0
var prestage_seconds := 10.0
## Cancel and release an unused pre-staged scene once the driver moves beyond this distance.
var cancel_distance := 340.0
## Minimum car speed (m/s) and forward dot product required to trigger a boundary crossing.
var min_speed := 0.3
var crossing_dot := 0.38
var prestage_dot := 0.15
## How far behind its circle an exit still counts, in metres, where it says nothing else.
var past_end := 90.0
## Cooldown in milliseconds after a failed crossing before retrying the same boundary.
var retry_cooldown_ms := 4000
## Fallback handoff speed cap (m/s) when `to.max_speed` is not specified.
var default_max_speed := 24.5

## Current scene/stretch/direction and opaque handle passed to `release_scene` after handoff.
var active_scene := ""
var active_stretch := ""
var direction := 1
var active_handle: Variant = null

## Parsed graph: scene_id -> Array of {from, to, step}.
var exits := {}
## Scene endpoint metadata from `registration.json` (`ends`).
var ends := {}
## Route milestone markers keyed by scene_id (`marks`).
var markers := {}
## Optional `detailed_marks` overrides from `connections.json`.
var detailed_marks := {}

## Host callbacks:
## - `stage_scene(target: Dictionary) -> Dictionary`: `{ok: true, ...}` or `{pending: true, ...}` or `{ok: false, reason}`
## - `poll_stage(staged: Dictionary) -> Dictionary`: optional incremental poll when `stage_scene` returned `{pending: true}`
## - `commit_scene(exit: Dictionary, staged: Dictionary, handoff: Dictionary) -> bool`: atomically activates staged scene
## - `release_scene(handle: Variant, reason: String) -> void`: releases retired or cancelled scene
var stage_scene := Callable()
var poll_stage := Callable()
var commit_scene := Callable()
var release_scene := Callable()

var _retry_at := 0
var _staged := {}        # {key, exit, result, ready, pending}
var _last_fail_reason := ""


static func _vec3(a: Variant, fallback := Vector3.ZERO) -> Vector3:
	if a is Vector3:
		return a
	if a is Array and a.size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	if a is Array and a.size() == 2:
		return Vector3(float(a[0]), 0.0, float(a[1]))
	return fallback


static func _read_json(path: String) -> Dictionary:
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## Loads `connections.json` (and its referenced `registration` file when present).
## `installed`: Dictionary of installed stretch IDs used to filter `requires` / `unless` rules.
func open(path: String, installed := {}, reg_path := "") -> bool:
	var plan := _read_json(path)
	if plan.is_empty():
		return false
	var rpath := reg_path if reg_path != "" else str(plan.get("registration", ""))
	var reg := {}
	if rpath != "":
		if FileAccess.file_exists(rpath):
			reg = _read_json(rpath)
		else:
			var rel := path.get_base_dir().path_join(rpath)
			if FileAccess.file_exists(rel):
				reg = _read_json(rel)
	return open_data(plan, installed, reg)


## Loads corridor connections directly from parsed Dictionaries (no disk files required).
func open_data(plan: Dictionary, installed := {}, register := {}) -> bool:
	dispose()
	exits.clear()
	ends.clear()
	markers.clear()
	detailed_marks.clear()
	_retry_at = 0

	if register.get("ends") is Dictionary:
		ends = register.ends.duplicate(true)
	elif plan.get("ends") is Dictionary:
		ends = plan.ends.duplicate(true)

	if plan.get("detailed_marks") is Dictionary:
		detailed_marks = plan.detailed_marks.duplicate(true)

	var marks_src: Variant = register.get("marks", plan.get("marks", {}))
	if marks_src is Dictionary:
		for mid in marks_src:
			var place: Variant = marks_src[mid]
			if not place is Dictionary:
				continue
			var entry: Dictionary = place.duplicate(true)
			entry["id"] = str(mid)
			var sc := str(entry.get("scene", ""))
			if sc != "":
				markers.get_or_add(sc, []).append(entry)

	var pairs: Variant = plan.get("connections", [])
	if not pairs is Array:
		return false

	for raw_pair in pairs:
		if not raw_pair is Array or raw_pair.size() < 2:
			continue
		var pair: Array[Dictionary] = []
		for side_i in 2:
			var p: Variant = raw_pair[side_i]
			if not p is Dictionary:
				pair.clear()
				break
			var copy: Dictionary = p.duplicate(true)
			if copy.has("end"):
				var sc_name := str(copy.get("scene", ""))
				var end_name := str(copy.end)
				if ends.has(sc_name) and ends[sc_name] is Dictionary and ends[sc_name].has(end_name):
					copy.merge(ends[sc_name][end_name], false)
			pair.append(copy)
		if pair.size() < 2:
			continue
		for i in 2:
			var here: Dictionary = pair[i].duplicate(true)
			if here.get("depart") is Dictionary:
				here.merge(here.depart, true)
			var there: Dictionary = pair[1 - i].duplicate(true)
			if there.has("requires") and not installed.has(str(there.requires)):
				continue
			if here.has("unless") and installed.has(str(here.unless)):
				continue
			if there.has("unless") and installed.has(str(there.unless)):
				continue
			if here.has("requires") and not installed.has(str(here.requires)):
				continue
			var step_dir := 1 - 2 * i
			var from_scene := str(here.get("scene", ""))
			if from_scene == "":
				continue
			exits.get_or_add(from_scene, []).append({"from": here, "to": there, "step": step_dir})
	return true


## Sets the active scene, stretch and travel direction (cancelling any stale pre-staging).
func set_active(scene_id: String, stretch_id := "", step_dir := 1, handle: Variant = null) -> void:
	if scene_id != active_scene or stretch_id != active_stretch:
		cancel_prestage("switched")
	active_scene = scene_id
	active_stretch = stretch_id
	direction = 1 if step_dir >= 0 else -1
	active_handle = handle


## Finds the matching outgoing exit for `(scene_id, stretch_id, step_dir)` or `{}`.
func find_exit(scene_id: String, stretch_id: String, step_dir: int) -> Dictionary:
	for exit: Dictionary in exits.get(scene_id, []):
		if int(exit.step) == step_dir and str(exit.from.get("stretch", "")) == stretch_id:
			return exit
	return {}


## World point to drive toward when leaving `(scene_id, stretch_id)` in `step_dir`, or `Vector3.INF`.
func goal(scene_id: String, stretch_id: String, step_dir: int) -> Vector3:
	var exit := find_exit(scene_id, stretch_id, step_dir)
	if exit.is_empty():
		return Vector3.INF
	return _vec3(exit.from.get("target", exit.from.get("at", Vector3.INF)), Vector3.INF)


## Checks whether a car at `pose` moving at `speed` is crossing an outgoing boundary right now.
## Only outside the retry cooldown and facing outward: inside its circle when moving at least `min_speed`, or behind it on the last of the road.
func crossing(scene_id: String, stretch_id: String, pose: Transform3D, speed: float, preferred: int, now_ms := -1) -> Dictionary:
	var clock := now_ms if now_ms >= 0 else Time.get_ticks_msec()
	if clock < _retry_at:
		return {}
	for step_dir: int in [preferred, -preferred]:
		var exit := find_exit(scene_id, stretch_id, step_dir)
		if exit.is_empty():
			continue
		var point: Dictionary = exit.from
		var way := _vec3(point.get("forward", [0, 0, -1])).normalized() * float(step_dir)
		if (-pose.basis.z).dot(way) < crossing_dot:
			continue
		var delta := pose.origin - _vec3(point.get("at", Vector3.ZERO))
		delta.y = 0.0
		var radius := float(point.get("radius", 15.0))
		if delta.length() <= radius and speed >= min_speed:
			return exit
		# A fast car on a slow picture jumps over the circle, and a place that was not ready the first time lets it roll on. From there
		# to the last of its road the nose alone is enough, or else it stands before bare ground for good. Where it has still somewhere to
		# go by itself it has to roll.
		if speed < (min_speed if point.has("target") else -min_speed):
			continue
		var along := delta.dot(way)
		if along > radius and along < _beyond(point, way) and (delta - way * along).length() <= radius:
			return exit
	return {}


## Metres from the middle of an exit to where its road is over: as far as its `target`, or its own `beyond`, or `past_end`.
## A way into a town whose streets go on beside it says `"beyond": 0`.
func _beyond(point: Dictionary, way: Vector3) -> float:
	if point.has("beyond"):
		return float(point.beyond)
	if point.has("target"):
		return (_vec3(point.target) - _vec3(point.get("at", Vector3.ZERO))).dot(way)
	return past_end


## Sets a retry cooldown after a failed or unavailable crossing.
func delay(now_ms := -1) -> void:
	var clock := now_ms if now_ms >= 0 else Time.get_ticks_msec()
	_retry_at = clock + retry_cooldown_ms


## Next milestone or corridor exit cue ahead of `station_m` along `scene_id`.
func cue(scene_id: String, station_m: float, step_dir: int, label := "") -> Dictionary:
	var list: Array = markers.get(scene_id, [])
	for item: Dictionary in list:
		var sm := float(item.get("station_m", -1.0))
		if step_dir > 0 and sm >= station_m:
			return {"name": str(item.get("name", "")), "metres": sm - station_m, "road": label, "instruction": ""}
		if step_dir < 0 and sm <= station_m and sm >= 0.0:
			return {"name": str(item.get("name", "")), "metres": station_m - sm, "road": label, "instruction": ""}
	if ends.has(scene_id) and ends[scene_id] is Dictionary:
		var end_key := "end" if step_dir > 0 else "start"
		if ends[scene_id].has(end_key):
			var end_info: Dictionary = ends[scene_id][end_key]
			var gate := find_exit(scene_id, str(end_info.get("stretch", "")), step_dir)
			if not gate.is_empty():
				return {
					"name": str(gate.to.get("label", label)),
					"metres": absf(float(end_info.get("station_m", station_m)) - station_m),
					"road": label,
					"instruction": "",
				}
	return {}


func is_staged() -> bool:
	return not _staged.is_empty() and bool(_staged.get("ready", false))


func is_staging() -> bool:
	return not _staged.is_empty() and bool(_staged.get("pending", false))


func staged_target() -> Dictionary:
	return _staged.exit.to.duplicate(true) if not _staged.is_empty() else {}


static func _exit_key(exit: Dictionary) -> String:
	return "%s:%s->%s:%s:%d" % [
		str(exit.from.get("scene", "")), str(exit.from.get("stretch", "")),
		str(exit.to.get("scene", "")), str(exit.to.get("stretch", "")),
		int(exit.get("step", 1)),
	]


## Cancels and releases any pre-staged scene that has not been committed.
func cancel_prestage(reason := "cancelled") -> void:
	if _staged.is_empty():
		return
	var prev_exit: Dictionary = _staged.exit
	var res: Dictionary = _staged.result
	_staged.clear()
	if release_scene.is_valid():
		var h: Variant = res.get("handle", res.get("node", res))
		if h != null:
			release_scene.call(h, reason)
	cancelled.emit(prev_exit)


## Advances pre-staging, turn-back cancellation, and zero-black-frame crossing handoff.
## Call once per frame with the player's car pose, speed (m/s), and whether autopilot is active.
func step(pose: Transform3D, speed: float, automatic := false, now_ms := -1) -> Dictionary:
	if active_scene == "":
		return {"state": "idle"}
	var clock := now_ms if now_ms >= 0 else Time.get_ticks_msec()

	# 1. Poll any incremental/async staging work already in flight.
	if not _staged.is_empty() and bool(_staged.get("pending", false)) and poll_stage.is_valid():
		var polled: Variant = poll_stage.call(_staged.result)
		if polled is Dictionary:
			# A status-only poll still refers to the scene the host allocated at stage time.
			if not polled.has("handle") and not polled.has("node"):
				for key in ["handle", "node"]:
					if _staged.result.has(key):
						polled = polled.merged({key: _staged.result[key]})
						break
			_staged.result = polled
			if bool(polled.get("ok", false)):
				_staged.pending = false
				_staged.ready = true
				prestaged.emit(_staged.exit)
			elif not bool(polled.get("pending", false)):
				var failed_exit: Dictionary = _staged.exit
				var why := str(polled.get("reason", "stage_failed"))
				cancel_prestage("failed")
				delay(clock)
				handoff_failed.emit(failed_exit, why)
				return {"state": "failed", "reason": why, "exit": failed_exit}

	# 2. Check approach pre-staging and turn-back cancellation.
	var lookahead := maxf(prestage_distance, maxf(speed, 0.0) * prestage_seconds)
	var drop_dist := maxf(cancel_distance, lookahead * 1.45)

	if not _staged.is_empty():
		var st_pt := _vec3(_staged.exit.from.get("at", Vector3.ZERO))
		var st_dist := Vector2(pose.origin.x - st_pt.x, pose.origin.z - st_pt.z).length()
		var st_way := _vec3(_staged.exit.from.get("forward", [0, 0, -1])).normalized() * float(_staged.exit.step)
		var turned_back := (-pose.basis.z).dot(st_way) < -0.35 and st_dist > float(_staged.exit.from.get("radius", 15.0)) * 2.0
		if st_dist > drop_dist or turned_back:
			cancel_prestage("turned_back" if turned_back else "out_of_range")

	if _staged.is_empty() and stage_scene.is_valid() and clock >= _retry_at:
		for step_dir: int in [direction, -direction]:
			var cand := find_exit(active_scene, active_stretch, step_dir)
			if cand.is_empty():
				continue
			var pt := _vec3(cand.from.get("at", Vector3.ZERO))
			var dist := Vector2(pose.origin.x - pt.x, pose.origin.z - pt.z).length()
			if dist > lookahead:
				continue
			var way := _vec3(cand.from.get("forward", [0, 0, -1])).normalized() * float(step_dir)
			if (-pose.basis.z).dot(way) < prestage_dot:
				continue
			if not _begin_stage(cand, clock):
				return {"state": "failed", "reason": _last_fail_reason, "exit": cand}
			break

	# 3. Check boundary crossing and execute atomic zero-black-frame handoff.
	var hit := crossing(active_scene, active_stretch, pose, speed, direction, clock)
	if hit.is_empty():
		return {"state": "staged" if is_staged() else ("staging" if is_staging() else "idle")}

	var key := _exit_key(hit)
	if _staged.is_empty() or str(_staged.get("key", "")) != key:
		cancel_prestage("superseded")
		if not stage_scene.is_valid():
			delay(clock)
			handoff_failed.emit(hit, "no_stager")
			return {"state": "failed", "reason": "no_stager", "exit": hit}
		if not _begin_stage(hit, clock):
			return {"state": "failed", "reason": "stage_failed", "exit": hit}

	if bool(_staged.get("pending", false)):
		return {"state": "waiting_stage", "exit": hit}
	if not bool(_staged.get("ready", false)):
		delay(clock)
		handoff_failed.emit(hit, "not_ready")
		return {"state": "failed", "reason": "not_ready", "exit": hit}

	# Build handoff state preserving car speed (capped by target max_speed), pose, and autopilot.
	var to_info: Dictionary = hit.to
	var step_dir := int(hit.step)
	var handoff_speed := minf(maxf(speed, 0.0), float(to_info.get("max_speed", default_max_speed)))
	var handoff := {
		"from": hit.from.duplicate(true),
		"to": to_info.duplicate(true),
		"step": step_dir,
		"speed": handoff_speed,
		"automatic": automatic,
		"pose": handoff_pose(to_info, step_dir),
		"passed": str(hit.from.get("passed", "")),
	}
	var staged_res: Dictionary = _staged.result
	var prev_handle: Variant = active_handle
	var committed := true
	if commit_scene.is_valid():
		committed = bool(commit_scene.call(hit, staged_res, handoff))
	if not committed:
		cancel_prestage("commit_failed")
		delay(clock)
		handoff_failed.emit(hit, "commit_failed")
		return {"state": "failed", "reason": "commit_failed", "exit": hit}

	# New scene is live on screen: update active pointers and release the old scene only now.
	_staged.clear()
	active_scene = str(to_info.get("scene", ""))
	active_stretch = str(to_info.get("stretch", ""))
	direction = step_dir
	active_handle = staged_res.get("handle", staged_res.get("node", null))
	if prev_handle != null and prev_handle != active_handle and release_scene.is_valid():
		release_scene.call(prev_handle, "retired")
	crossed.emit(hit, handoff)
	return {"state": "crossed", "exit": hit, "handoff": handoff}


func _begin_stage(exit: Dictionary, clock: int) -> bool:
	var res: Variant = stage_scene.call(exit.to.duplicate(true))
	if not res is Dictionary:
		delay(clock)
		handoff_failed.emit(exit, "stage_failed")
		return false
	if bool(res.get("pending", false)):
		_staged = {"key": _exit_key(exit), "exit": exit, "result": res, "ready": false, "pending": true}
		return true
	if bool(res.get("ok", false)):
		_staged = {"key": _exit_key(exit), "exit": exit, "result": res, "ready": true, "pending": false}
		prestaged.emit(exit)
		return true
	var why := str(res.get("reason", "stage_failed"))
	_last_fail_reason = why
	delay(clock)
	handoff_failed.emit(exit, why)
	return false


## Computes the arrival Transform3D in the target scene, snapping cleanly to the nearest matching lane if `net` is given.
static func handoff_pose(to: Dictionary, step_dir := 1, net = null) -> Transform3D:
	var at := _vec3(to.get("at", Vector3.ZERO))
	var fwd := _vec3(to.get("forward", [0, 0, -1]))
	if fwd.length_squared() < 1e-6:
		fwd = Vector3.FORWARD
	else:
		fwd = fwd.normalized() * float(1 if step_dir >= 0 else -1)
	if net != null and net.has_method("nearest"):
		var lane: Dictionary = net.nearest(at, fwd, 40.0)
		if not lane.is_empty():
			var w: Vector3 = net.way(int(lane.lane), float(lane.s))
			var p: Vector3 = net.point(int(lane.lane), float(lane.s))
			return Transform3D(Basis.looking_at(w), p)
	return Transform3D(Basis.looking_at(fwd), at)


## Applies a corridor handoff to a `streets/ride.gd` instance (pose, capped speed, and autopilot continuation).
static func apply_ride_handoff(ride, handoff: Dictionary, next_goal := Vector3.INF) -> void:
	if ride == null or handoff.is_empty():
		return
	var pose: Transform3D = handoff.get("pose", Transform3D.IDENTITY)
	if ride.has_method("set_down"):
		ride.set_down(pose)
	if ride.get("driver") != null and ride.driver.get("drive") != null:
		ride.driver.drive.speed = float(handoff.get("speed", 0.0))
		if bool(handoff.get("automatic", false)) and next_goal.is_finite() and ride.has_method("go"):
			ride.go(next_goal)


## Releases any pending pre-staged scene without touching the live active scene.
func dispose() -> void:
	cancel_prestage("disposed")

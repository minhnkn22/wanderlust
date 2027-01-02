extends Node3D
## A road longer than one place: stretches out of tools/landscape/onward.py, one after another, without a stop between them. The one where somebody is and those next to it are there. The
## others are read when one comes near, on another thread, and let go again.
##
## Numbers of 32 bits are good to a millimetre for some 8 km. So every stretch has a zero of its own, and that of the world is the zero of the stretch where somebody is. Whoever drives over
## the end of one is in the next: the whole world moves back by `by`, a whole number of metres, everything in one frame, and nothing in the picture changes.
##
##   road.look = {...}                                            # see stretch.gd, take(), and `plants` and `hills` below
##   add_child(road)
##   road.open("res://data/road.json", "res://data/stretches")
##   road.start("bixby", at)                                      # behind a curtain
##   road.moved.connect(func(by): walker.body += by; ...)         # everything of the game's own that has a place
##   func _process(dt):
##       ...                                                      # somebody walks or drives
##       road.cross(body)                                         # before the camera gets its place
##       road.follow(dt, camera.position)
##
## road.here is the stretch where somebody is: its town, footing and lanes are those to walk and drive on. ride.carry_over(road.here.town, by, ...) takes a car and all traffic along.
##
## In `look` besides: plants {"folder", "scrub": [kinds], "trees": [kinds], "near": {} and "far": {} as profiles of thicket.gd for the two}, and
##                    for a wood with something below its trees "under": [kinds], "close": {} its profile
##                    hills [{"file": "res://data/far", "at": [x, z]}], made by tools/landscape/far.py without `frame`, on a grid that ends at whole 64 metres of the road's map,
##                    and those that stretches bring as far.json in their folder. The nearest is drawn. The next is read while one drives and takes its place once it is whole

signal moved(by: Vector3)
signal came(stretch: Node3D)
signal left(id: String)
## A stretch that travels begins to arrive: whoever lays something of their own on it may ask for their file now, and have it when `came` says so.
signal coming(id: String)
## Stop fetching optional files for a cancelled reader, a failed arrival or a sheet being retired.
signal cancel_extras(id: String)

const Stretch := preload("stretch.gd")
const Grown := preload("grown.gd")
const Growth := preload("../planting/growth.gd")
const Bits := preload("../display/bits.gd")
const Later := preload("later.gd")
const Land := preload("../landscape/land.gd")
const Surface := preload("../landscape/ground.gd")
const Thicket := preload("../planting/thicket.gd")
const Threads := preload("../threads.gd")
## Metres over the end from which on somebody is in the next stretch, so that nobody who stands on the line goes to and fro.
const PAST := 16.0

## Metres to a stretch from which on it is fetched, and let go.
var fetch := 3000.0
var drop := 4200.0
## Seconds ahead for which a stretch is asked: where no more than `max_stretches` may be held, the one behind is let go for the one in front as soon as
## somebody will be nearer to that one in so many seconds, going on as now. By metres alone a fast car is at the join before the ground is: a stretch's
## own ground is a rectangle, and the one left behind stays near beside a road that turns.
var ahead := 30.0
# Metres a second of whoever follow() is told of, evened out over a second or so.
var _going := Vector3.ZERO
## Maximum stretches held simultaneously (0 = unlimited). Games may cap this (e.g. 2 on web) to evict behind before reading ahead.
var max_stretches := 0
## Metres by which other hills have to be nearer than those that are there.
var hold := 1500.0
var look := {}
## Work that comes with a stretch and would hold a frame up (its plants' survey, its roadside), done some milliseconds a frame in follow(): display/bits.gd.
## Whoever lays something of their own on a stretch may put it here.
var bits := Bits.new()
## Milliseconds of it in a frame.
var spend := 3.0
var _eye := Vector3.INF
var _giving := false
## Optional onward/later.gd for fetching remote stretches (manifest.json) and town sections from parts/.
var later: Later = null
## When true, read incoming stretches incrementally over frames without WorkerThreadPool (default on web).
var incremental := OS.has_feature("web")
## Per-stretch incremental load timing summaries (populated when Reader finishes).
var perf_log := []
## What tools/landscape/onward.py listed.
var list: Array = []
var folder := ""
var here: Stretch
## All that are there, by id.
var stretches := {}
var _lit := []
## Where the world's zero lies on the road's map.
var origin := Vector2i.ZERO
var grown := Grown.new()
var scrub: Thicket
var trees: Thicket
## Ferns and their like, or null.
var under: Thicket
var _planted: Array[Thicket] = []
# Surveys that have come and wait for their ground: [stretch, its name, the survey, where it came from].
var _grown_waiting := []
## Of a stretch whose survey waits: [survey, the plantings that have it already].
var _early := {}
# Stretches whose survey was asked for, and one that came before its stretch: [id, sheet, bytes, whether unpacked].
var _survey_asked := {}
var _survey_early := []
var _floor_requests := {}
## Metres around the eye in which a stretch's ground has to be drawn before what grows near by is planted on it. Plantings that reach four times as far
## and more wait for all the ground they reach: a tree on a ridge that is not drawn yet stands in the sky.
var near_plants := 128.0
var hills: Land
## Whatever shows a pattern that lies still in the world and is not a stretch's own: finishes, bridges and what the game adds.
var materials: Array[ShaderMaterial] = []
var _all_hills := []
var _hills_at := {}
# Those that come next: read on another thread, then drawn piece by piece where nobody sees them.
var _hills_next := {}
var _hills_task := -1
var _hills_box := [{}]
var _hills_new: Land
var _task := -1
var _coming := {}
var _box := [{}]
var _hidden := {}
# Incremental reader (threadless web) and remote staging (disposable temp dir outside user://).
var _reader: Stretch.Reader = null
var _manifest := {}
var _stage_root := ""
var _staged := {}
var _staged_textures := {}
var _staging := {}
var _stage_gen := {}
var _stage_failed := {}
var _evict_wait := 0
# Positions (e.g. walker and car) whose owning stretch must never be evicted while occupied.
var _keep_points: Array[Vector3] = []
var _last_body := Vector3.INF
# Of all seas, or waves would break off at the line between two.
var _clock := 0.0


func open(path: String, from: String) -> bool:
	var got = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not got is Array or got.is_empty():
		push_error("No road in " + path)
		return false
	_manifest.clear()
	_staged.clear()
	_stage_failed.clear()
	var mpath := from.path_join("manifest.json")
	if FileAccess.file_exists(mpath):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(mpath))
		if parsed is Dictionary: _manifest = parsed
	if not _manifest.is_empty():
		_stage_root = OS.get_temp_dir().path_join("atum-road-%d" % get_instance_id())
	# Those that are there (local or listed in manifest.json). A road may hold a partial subset of stretches.
	var present: Array[bool] = []
	present.resize(got.size())
	for i in got.size():
		present[i] = FileAccess.file_exists(from.path_join(got[i].id + "/town/town.json")) or _manifest.has(got[i].id)
	list = []
	for i in got.size():
		if not present[i]: continue
		var entry: Dictionary = got[i].duplicate(true)
		var ends: Array = entry.get("ends", [])
		var open_sides := []
		if i > 0 and not present[i - 1] and ends.size() >= 1:
			open_sides.append(int(ends[0]))
		var missing_next: bool = (i + 1 < got.size() and not present[i + 1]) or (i + 1 == got.size() and ends.size() > mini(i, 1))
		if missing_next:
			if i == 0 and ends.size() >= 1: open_sides.append(int(ends[0]))
			elif i > 0 and ends.size() >= 2: open_sides.append(int(ends[1]))
		if open_sides.size() == 1: entry.open = open_sides[0]
		elif open_sides.size() > 1: entry.open = open_sides
		list.append(entry)
	if list.is_empty():
		push_error("No stretch of it in " + from)
		return false
	folder = from
	# Beside those of the game a stretch may bring some, with its own middle.
	_all_hills = look.get("hills", []).duplicate()
	for one in list:
		if FileAccess.file_exists(from.path_join(one.id + "/far.json")): _all_hills.append({"file": from.path_join(one.id + "/far"), "at": one.at})
	for some in [look.get("finishes", {}), look.get("bridges", {})]:
		for mat in some.values():
			if mat is ShaderMaterial: materials.append(mat)
	if look.has("plants"):
		scrub = _plant("scrub", "near", {"shade": 50.0})
		trees = _plant("trees", "far", {"near": 40.0, "mid": 150.0, "far": 4500.0, "band": 12.0, "tile": 192.0, "step": 8.0, "breeze": 0.08, "far_shadows": true})
		# Small things: beyond some dozen metres the ground itself has their green.
		if look.plants.has("under"): under = _plant("under", "close", {"near": 9.0, "mid": 26.0, "far": 80.0, "band": 4.0, "tile": 24.0, "step": 2.0, "breeze": 0.02, "shade": 16.0})
		look.scrub = scrub.profile.far
	return true


func _plant(what: String, how: String, usual: Dictionary) -> Thicket:
	var out := Thicket.new()
	add_child(out)
	out.open(look.plants.folder, usual.merged(look.plants.get(how, {}), true))
	_planted.append(out)
	grown.kinds[what] = look.plants[what]
	out.take(grown, what, look.plants[what])
	var mat := out.afar()
	if look.has("bind"): look.bind.call(mat)
	mat.set_shader_parameter("anka_air_share", 1.0)
	return out


func row(id: String) -> Dictionary:
	for one in list:
		if one.id == id: return one
	return {}


func _stretch_look() -> Dictionary:
	var how := look
	if later != null or incremental:
		how = look.duplicate()
		if later != null: how.later = later
		how.incremental = incremental
	return how


func _is_local(id: String) -> bool:
	return FileAccess.file_exists(folder.path_join(id + "/town/town.json"))


func _stretch_dir(id: String) -> String:
	if _is_local(id): return folder.path_join(id)
	return str(_staged.get(id, ""))


## True when stretch `id` is already local or staged and ready for start().
func ready_stretch(id: String) -> bool:
	if stretches.has(id): return true
	if _stage_failed.has(id): return false
	return _is_local(id) or _staged.has(id)


## True when staging remote stretch `id` failed permanently.
func failed_stretch(id: String) -> bool:
	return _stage_failed.has(id)


## Cancels any active remote reader so explicit jumps or staging own later requests cleanly.
func _cancel_reader() -> void:
	if _reader != null:
		_reader.cancel()
		_reader = null
		_cancel_extras(str(_coming.get("id", "")))
		_coming = {}


func _cancel_extras(id: String) -> void:
	if id.is_empty(): return
	if _survey_asked.erase(id) and is_instance_valid(later):
		for name in ["growth.json", "growth.bin"]:
			later.cancel(folder.path_join(id).path_join(name))
	if _floor_requests.has(id) and is_instance_valid(later):
		later.cancel(_floor_requests[id])
	_floor_requests.erase(id)
	if _survey_early and _survey_early[0] == id: _survey_early = []
	_early.erase(id)
	for i in range(_grown_waiting.size() - 1, -1, -1):
		if _grown_waiting[i][1] == id: _grown_waiting.remove_at(i)
	cancel_extras.emit(id)


## Cancels in-flight remote staging (and any remote reader for `id`, or all when `id` is empty).
func cancel_bring(id := "") -> void:
	if not _staging.is_empty() and (id.is_empty() or str(_staging.get("id", "")) == id):
		_cancel_stage(str(_staging.id))
	if _reader != null and _reader.is_remote() and (id.is_empty() or str(_coming.get("id", "")) == id):
		_cancel_reader()


## Records world positions (e.g. walker and car) whose owning stretch(es) must never be evicted.
func occupy(points: Array) -> void:
	_keep_points.clear()
	for p in points:
		if p is Vector3 and p.is_finite():
			_keep_points.append(p)


func _occupied_stretches(points: Array = []) -> Dictionary:
	var pts: Array = points
	if pts.is_empty():
		pts = _keep_points if not _keep_points.is_empty() else ([_last_body] if _last_body.is_finite() else [])
	var out := {}
	for p in pts:
		if not (p is Vector3 and p.is_finite()): continue
		var one := whose(p)
		if one != null: out[one] = true
	return out


func _enter_stretch(one: Stretch, body: Vector3) -> void:
	if _hidden.has(one.id):
		if incremental: one.fill_near(body, 64.0)
		else: one.fill(body)
		_hidden.erase(one.id)
		_show(one)
	var by := Vector3(origin.x - one.at.x, 0, origin.y - one.at.y)
	here = one
	_move_to(one.at)
	for i in _keep_points.size():
		_keep_points[i] += by
	if _last_body.is_finite():
		_last_body += by
	moved.emit(by)


func _promote_occupied(occupied: Dictionary, focus: Vector3) -> void:
	if here != null and not occupied.has(here) and occupied.size() == 1:
		var target: Stretch = occupied.keys()[0]
		_enter_stretch(target, focus)


## Releases non-current neighbour stretches and cancels pending staging/remote readers,
## keeping the stretch(es) currently occupied by the player/car intact.
func trim_to_current(keep_at: Array = []) -> void:
	cancel_bring()
	var occupied := _occupied_stretches(keep_at)
	var focus := Vector3.ZERO
	if not keep_at.is_empty() and keep_at[0] is Vector3: focus = keep_at[0]
	elif not _keep_points.is_empty(): focus = _keep_points[0]
	elif _last_body.is_finite(): focus = _last_body
	_promote_occupied(occupied, focus)
	for sid in stretches.keys():
		var one: Stretch = stretches[sid]
		if one == here or occupied.has(one): continue
		_leave(sid)


## Begin fetching remote stretch `id` into a disposable staging dir via `later` (no-op if local or already staged).
func bring(id: String, away := 0.0, keep_at: Array = []) -> void:
	_stage_failed.erase(id)
	# A jump can supersede the neighbour that follow() was streaming or staging. Cancel it before checking/staging
	# so later.ask() callbacks on the shared path are never blocked by a paused remote _reader.
	if _reader != null and _reader.is_remote():
		_cancel_reader()
	if ready_stretch(id) or _staging.get("id", "") == id: return
	var one := row(id)
	if one.is_empty() or later == null or not _manifest.has(id):
		_stage_failed[id] = true
		return
	if not _staging.is_empty(): _cancel_stage(str(_staging.id))
	# Stay within max_stretches during explicit jumps: release non-occupied neighbours before fetching destination,
	# keeping the stretch under the player/car intact until the destination succeeds in start().
	if max_stretches > 0 and not stretches.has(id):
		var occupied := _occupied_stretches(keep_at)
		var focus := Vector3.ZERO
		if not keep_at.is_empty() and keep_at[0] is Vector3: focus = keep_at[0]
		elif not _keep_points.is_empty(): focus = _keep_points[0]
		elif _last_body.is_finite(): focus = _last_body
		_promote_occupied(occupied, focus)
		while stretches.size() >= max_stretches:
			var victim := _farthest_other(focus, id, occupied)
			if victim == null: break
			_leave(victim.id)
	_begin_stage(one, away)


func _farthest_other(at: Vector3, keep_id := "", occupied := {}, soon := Vector3.INF) -> Stretch:
	var farthest: Stretch = null
	var far_away := -1.0
	for one: Stretch in stretches.values():
		if one == here or occupied.has(one) or (not keep_id.is_empty() and one.id == keep_id): continue
		var d := one.away(at)
		if soon.is_finite(): d = _priority(d, one.away(soon))
		if d > far_away:
			far_away = d
			farthest = one
	return farthest


func _files(id: String) -> PackedStringArray: return needed(_manifest.get(id, []), look.is_empty() or look.has("plants"))


## Those of a stretch's files in manifest.json that this screen fetches: one of the two kinds of picture, and what grows only where plants are wanted.
static func needed(names: Array, plants := true) -> PackedStringArray:
	var use_bptc := OS.has_feature("bptc")
	var files := PackedStringArray()
	for name in names:
		var rel := String(name)
		if not plants and rel == "growth.bin": continue
		# If a manifest offers both .atex (BC7) and .webp fallback, fetch only the one this GPU supports.
		if rel.ends_with(".atex") and names.has(rel.get_basename() + ".webp") and not use_bptc: continue
		if rel.ends_with(".webp") and names.has(rel.get_basename() + ".atex") and use_bptc: continue
		files.append(rel)
	return files


## The files of `count` stretches that are not here yet, from `id` on along the list (`step` -1: against it), the nearest first: for later.keep_ahead().
func files_ahead(id: String, step := 1, count := 2) -> PackedStringArray:
	var out := PackedStringArray()
	var i := list.find_custom(func(one): return one.id == id)
	if i < 0: return out
	for n in count:
		if i < 0 or i >= list.size(): break
		if not stretches.has(list[i].id): out.append_array(_paths(list[i]))
		i += step
	return out


func _paths(one: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for rel in _files(one.id): out.append(folder.path_join(one.id).path_join(rel))
	return out


func _begin_stage(one: Dictionary, away: float) -> void:
	var id: String = one.id
	var raw_files: Array = _manifest.get(id, [])
	if raw_files.is_empty() or _stage_root.is_empty():
		_stage_failed[id] = true
		return
	var files := _files(id)
	var dir := _stage_root.path_join(id)
	Later.clear_dir(dir)
	var gen := int(_stage_gen.get(id, 0)) + 1
	_stage_gen[id] = gen
	_staged_textures.erase(id)
	var paths := []
	_staging = {"id": id, "row": one, "dir": dir, "need": files.size(), "done": 0, "paths": paths, "gen": gen}
	var stage_tex := {}
	for rel_v in files:
		var rel := String(rel_v)
		var rpath := folder.path_join(id).path_join(rel)
		paths.append(rpath)
		var is_big_tex := rel in ["ground.webp", "ground.atex", "floor.webp", "floor.atex"]
		if is_big_tex:
			later.ask_texture(rpath, func(tex: ImageTexture) -> bool:
				if int(_stage_gen.get(id, 0)) != gen or _staging.get("id", "") != id: return true
				if tex == null: return false
				stage_tex[rel] = tex
				_staging.done += 1
				if _staging.done >= _staging.need:
					_staged[id] = dir
					_staged_textures[id] = stage_tex
					_staging = {}
				return true, away)
		else:
			later.ask(rpath, func(bytes: PackedByteArray) -> bool:
				if int(_stage_gen.get(id, 0)) != gen or _staging.get("id", "") != id: return true
				if bytes.is_empty(): return false
				if rel.ends_with(".json") and JSON.parse_string(bytes.get_string_from_utf8()) == null: return false
				var dst := dir.path_join(rel)
				DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
				var f := FileAccess.open(dst, FileAccess.WRITE)
				if f == null: return false
				var ok := f.store_buffer(bytes) and f.get_error() == OK
				f.close()
				if not ok: return false
				_staging.done += 1
				if _staging.done >= _staging.need:
					_staged[id] = dir
					if not stage_tex.is_empty(): _staged_textures[id] = stage_tex
					_staging = {}
				return true, away)


func _cancel_stage(id: String) -> void:
	_stage_gen[id] = int(_stage_gen.get(id, 0)) + 1
	_staged_textures.erase(id)
	if _staging.get("id", "") == id:
		if later:
			for rpath in _staging.get("paths", []): later.cancel(String(rpath))
		_staging = {}


# A read consumes the staged files even if a later part fails. Only a fresh download can retry it.
func _reject_staged(id: String) -> bool:
	_staged_textures.erase(id)
	if not _staged.has(id): return false
	Later.clear_dir(str(_staged[id]))
	_staged.erase(id)
	_stage_failed[id] = true
	push_warning("The downloaded stretch %s cannot be read. Ask for it again with bring()." % id)
	return true


## There, with all that is in sight, at once, or without the stretches further off than `within` metres: see fill(). False if there is no such stretch or it cannot be read, and then nothing
## has changed.
func start(id: String, at: Vector3, within := INF) -> bool:
	if _reader != null and _reader.is_remote(): _cancel_reader()
	if not _staging.is_empty() and str(_staging.get("id", "")) != id: _cancel_stage(str(_staging.id))
	_wait()
	var one := row(id)
	if one.is_empty():
		push_error("The road has no stretch called " + id)
		return false
	var dir := _stretch_dir(id)
	if not stretches.has(id):
		if dir.is_empty():
			push_error("The stretch called %s is not staged yet" % id)
			return false
		var pre_tex: Dictionary = _staged_textures.get(id, {})
		_staged_textures.erase(id)
		var got := {}
		if not _is_local(id):
			var reader := Stretch.Reader.begin(dir, one, _stretch_look(), folder.path_join(id + "/town"), true, pre_tex)
			while not reader.step(0): pass
			got = reader.result
		else:
			got = Stretch.read(dir, one, _stretch_look(), pre_tex)
		if not _join(got):
			if _reject_staged(id): return false
			_stage_failed[id] = true
			push_error("The stretch called %s cannot be read" % id)
			return false
	here = stretches[id]
	_move_to(here.at)
	_eye = Vector3.INF
	_going = Vector3.ZERO
	# Release obsolete stretches (out of drop range or over max_stretches) BEFORE fill() populates meshes/buffers.
	for sid in stretches.keys():
		var s: Stretch = stretches[sid]
		if s != here and s.away(at) > drop:
			_leave(sid)
	if max_stretches > 0:
		while stretches.size() > max_stretches:
			var victim := _farthest_other(at)
			if victim == null: break
			_leave(victim.id)
	fill(at, within)
	return true


## All that can be seen from there, behind a curtain: also the stretches next to it, as far as `fetch` or `within` says. Others come while somebody is there already, as they do on the way.
func fill(at: Vector3, within := INF) -> void:
	if _reader != null and _reader.is_remote(): _cancel_reader()
	_wait()
	while (max_stretches <= 0 or stretches.size() < max_stretches) and _next(at, minf(fetch, within), true): _wait()
	for one in stretches.values(): one.fill(at)
	for one in _hidden.values(): _show(one)
	_hidden.clear()
	_lay_hills(at)
	if hills: hills.fill(at)
	bits.all()
	if _grown_waiting: _plant_grown(at)
	for thicket in _planted: thicket.fill(at)


## Every frame, with the eye's place in the world.
func follow(dt: float, eye: Vector3) -> void:
	if _eye.is_finite() and dt > 0.0:
		var step := (eye - _eye) / dt
		# A new zero at a join, or somebody set down elsewhere, is no speed.
		if step.length() < 150.0: _going = _going.lerp(Vector3(step.x, 0.0, step.z), clampf(dt * 2.0, 0.0, 1.0))
	_eye = eye
	if _giving and hills: _give_way()
	if not bits.empty(): bits.more(spend)
	if _grown_waiting: _plant_grown(eye)
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task): _wait()
	elif _reader != null:
		if _reader.is_remote() and _coming_away(eye) > drop:
			_cancel_reader()
		elif _reader.step():
			_finish_reader()
	var occupied := _occupied_stretches()
	for id in stretches.keys():
		var one: Stretch = stretches[id]
		if one.sea: one.sea.clock = _clock
		if one != here and not occupied.has(one) and one.away(eye) > drop: _leave(id)
		else: one.follow(dt, eye)
	for id in _hidden.keys():
		if _hidden[id].complete(eye):
			_show(_hidden[id])
			_hidden.erase(id)
			break
	_clock += dt
	if _evict_wait > 0:
		_evict_wait -= 1
	elif _task < 0 and _reader == null:
		_next(eye)
	if _all_hills: _follow_hills(eye)
	for thicket in _planted: thicket.follow(eye)


func _coming_away(eye: Vector3) -> float:
	if _coming.is_empty(): return 0.0
	var from := Vector2(_coming.at[0] - origin.x, _coming.at[1] - origin.y)
	var low := from + Vector2(_coming.own[0], _coming.own[1])
	var high := from + Vector2(_coming.own[2], _coming.own[3])
	var p := Vector2(eye.x, eye.z)
	return p.distance_to(p.clamp(low, high))


## Whether somebody has gone over an end by now, into the next stretch. If so, everything has moved, and `moved` has told by how much.
func cross(body: Vector3) -> bool:
	_last_body = body
	if here == null or here.away(body) < PAST: return false
	for go in 2:
		for one: Stretch in stretches.values():
			if one == here or one.away(body) > 0.0: continue
			_enter_stretch(one, body)
			return true
		if _task < 0 and (_reader == null or _reader.is_remote()): break
		_wait()
	return false


## The stretch that is there and whose own ground a point in the world lies on, or null.
func whose(at: Vector3) -> Stretch:
	for one: Stretch in stretches.values():
		if one.box().has_point(Vector2(at.x, at.z)): return one
	return null


## Whether a car of half that size has room in a pose, for ride.restore(). Where nobody knows the ground now it may stay as it is.
func clear(pose: Transform3D, half: Vector2) -> bool:
	var one := whose(pose.origin)
	return one == null or one.town.footing.body_clear(pose.translated(-one.position), half)


# How high the streets are there, also on a bridge. NAN where the stretch is not there.
func _street(x: float, z: float) -> float:
	var one := whose(Vector3(x, 0, z))
	return NAN if one == null else one.town.footing.base(x - one.position.x, z - one.position.z)


## The ground in the world, where any stretch that is there knows it.
func height_at(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best: Stretch = here
	if not here.box().has_point(p):
		for one: Stretch in stretches.values():
			if one.box().has_point(p): best = one
	return best.land.height_at(x - best.position.x, z - best.position.z)


## The shore of all that is there, for audio/coast_sound.gd: {level, shore}.
func shore() -> Dictionary:
	var out := {"level": look.get("sea", {}).get("level", 0.0), "shore": []}
	for one: Stretch in stretches.values():
		for piece in one.shore.get("shore", []):
			var p := Vector2(piece[0], piece[1])
			if not one.own.has_point(p) and stretches.values().any(func(o): return o != one and o.box().has_point(p + Vector2(one.position.x, one.position.z))): continue
			out.shore.append([piece[0] + one.position.x, piece[1] + one.position.z, piece[2], piece[3]])
	return out


## The waterfalls of all that is there, each once, for audio/fall_sound.gd, in the metres of the world.
func falls() -> Array:
	var out := []
	for one: Stretch in stretches.values():
		# What nobody sees yet is told with `came`.
		if not one.visible: continue
		var there := func(p: Array) -> Array: return [p[0] + one.position.x, p[1], p[2] + one.position.z] + p.slice(3)
		for fall in one.falls:
			if not fall.visible: continue
			var row: Dictionary = fall.row.duplicate()
			row.path = row.path.map(there)
			row.run = row.get("run", []).map(there)
			out.append(row)
	return out


# Of two that claim one fall the first on the road has it, and before both of them whoever is seen already.
func _once() -> void:
	var seen := {}
	var there := list.filter(func(row): return stretches.has(row.id)).map(func(row): return stretches[row.id])
	for one: Stretch in there.filter(func(o): return o.visible) + there.filter(func(o): return not o.visible):
		one.claim()
		for fall in one.falls:
			if seen.has(fall.id): fall.visible = false
			elif fall.visible: seen[fall.id] = true


## The place to drive to for whoever goes on: a little way into the stretch after this one, or with -1 before it. In the last one it is where the road ends for now, and INF before the first.
func onward(step := 1) -> Vector3:
	var i := list.find_custom(func(one): return one.id == here.id)
	var to := i + step
	if i < 0 or to < 0 or list[i].get("on", []).is_empty(): return Vector3.INF
	var on: Array = list[i].on
	var p: Array = on[0] if step < 0 else on[-1]
	var at := Vector3(p[0], 0, p[1])
	return Vector3(at.x, here.land.height_at(at.x, at.z), at.z)


## How the houses of all stretches are lit, also of those that come later: stretch.gd, light().
func light(outside: Vector3, sun: Vector3, lit: float) -> void:
	_lit = [outside, sun, lit]
	for one: Stretch in stretches.values(): one.light(outside, sun, lit)


func _exit_tree() -> void:
	bits.drop()
	if _task >= 0:
		Threads.finish(_task)
		_task = -1
		for bridge in _box[0].get("bridges", []): bridge.free()
	_cancel_reader()
	for id in stretches: _cancel_extras(id)
	for one: Stretch in stretches.values():
		if is_instance_valid(one): one.release_memory()
	stretches.clear()
	_hidden.clear()
	if not _staging.is_empty():
		_cancel_stage(str(_staging.get("id", "")))
	if _hills_task >= 0:
		Threads.finish(_hills_task)
		_hills_task = -1
	if not _stage_root.is_empty():
		Later.clear_dir(_stage_root)
		_staged.clear()
	_staged_textures.clear()
	Threads.settle()


# The nearest one that is missing is read on another thread, or streamed directly when threadless. False if none is ready to start.
func _next(eye: Vector3, near := fetch, local_only := false) -> bool:
	if local_only and _reader != null and _reader.is_remote(): return false
	if _task >= 0 or _reader != null: return true
	var best := {}
	var best_away := near
	var score := INF
	var soon := eye + _going * ahead if max_stretches > 0 and not local_only else eye
	for one in list:
		if stretches.has(one.id) or (_stage_failed.has(one.id) and not _is_local(one.id)): continue
		var away := _row_away(one, eye)
		if away >= near: continue
		if local_only and _stretch_dir(one.id).is_empty(): continue
		var rank := _priority(away, _row_away(one, soon))
		if rank < score or (rank == score and away < best_away):
			score = rank
			best_away = away
			best = one
	if best.is_empty(): return false
	# Never hold more than max_stretches: drop the farthest non-occupied stretch behind BEFORE fetching/reading the one ahead.
	if max_stretches > 0 and stretches.size() >= max_stretches:
		var occupied := _occupied_stretches()
		_promote_occupied(occupied, eye)
		var farthest := _farthest_other(eye, "", occupied, soon)
		if farthest == null: return false
		if not sooner(best_away, _row_away(best, soon), farthest.away(eye), farthest.away(soon)): return false
		_leave(farthest.id)
		return false
	var id: String = best.id
	var dir := _stretch_dir(id)
	var how := _stretch_look()
	if dir.is_empty():
		if local_only or later == null or not _manifest.has(id): return false
		if incremental:
			if not _staging.is_empty(): _cancel_stage(str(_staging.id))
			_coming = best
			_reader = Stretch.Reader.begin_remote(folder.path_join(id), best, how, later, _manifest[id], best_away)
			_grow_sooner(id, best_away)
			coming.emit(id)
			return true
		if _staging.get("id", "") != id:
			if not _staging.is_empty(): _cancel_stage(str(_staging.id))
			_begin_stage(best, best_away)
		return false
	_coming = best
	var remote_town := "" if _is_local(id) else folder.path_join(id + "/town")
	if incremental:
		var pre_tex: Dictionary = _staged_textures.get(id, {})
		_staged_textures.erase(id)
		_reader = Stretch.Reader.begin(dir, best, how, remote_town, not _is_local(id), pre_tex)
		return true
	var box := [{}]
	_box = box
	_task = Threads.loading(func():
		var got := Stretch.read(dir, best, how)
		if not got.is_empty() and not remote_town.is_empty(): got.remote_town = remote_town
		box[0] = got)
	return true


# Metres from a place to the own ground of a stretch of the list.
func _row_away(one: Dictionary, at: Vector3) -> float:
	var from := Vector2(one.at[0] - origin.x, one.at[1] - origin.y)
	var p := Vector2(at.x, at.z)
	return p.distance_to(p.clamp(from + Vector2(one.own[0], one.own[1]), from + Vector2(one.own[2], one.own[3])))


## The same order for admission, eviction and the read after eviction. Allow ten percent of
## the distance gained as a margin against a receding sheet at the edge of the prediction.
static func _priority(now: float, soon: float) -> float:
	return soon + 0.1 * maxf(0.0, soon - now)


static func sooner(front_now: float, front_soon: float, behind_now: float, behind_soon: float) -> bool:
	return _priority(front_now, front_soon) < _priority(behind_now, behind_soon)


func _wait() -> void:
	if _reader != null:
		if _reader.is_remote(): return
		while not _reader.step(0): pass
		_finish_reader()
		return
	if _task < 0: return
	Threads.finish(_task)
	_task = -1
	var got: Dictionary = _box[0]
	_box = [{}]
	_accept_stretch(got)


func _finish_reader() -> void:
	var got: Dictionary = _reader.result
	var timings: Dictionary = _reader.timings
	var was_remote := _reader.is_remote()
	var cid := str(_coming.get("id", ""))
	_reader = null
	var t_join := Time.get_ticks_usec()
	if got.is_empty() and was_remote:
		_cancel_extras(cid)
		_stage_failed[cid] = true
		push_warning("The streamed stretch %s cannot be read." % cid)
		return
	_accept_stretch(got)
	var join_ms := (Time.get_ticks_usec() - t_join) * 0.001
	timings["take"] = {"calls": 1, "total_ms": join_ms, "max_ms": join_ms}
	var entry := {"id": cid, "parts": timings}
	perf_log.append(entry)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__onwardPerf = window.__onwardPerf || []; window.__onwardPerf.push(%s);" % JSON.stringify(entry))


func _accept_stretch(got: Dictionary) -> void:
	if _join(got): return
	_cancel_extras(_coming.id)
	if _reject_staged(_coming.id): return
	push_error("The stretch called %s cannot be read. The road ends before it" % _coming.id)
	var bad := list.find_custom(func(one): return one.id == _coming.id)
	var mine := list.find_custom(func(one): return here != null and one.id == here.id)
	list = list.slice(bad + 1) if bad < mine else list.slice(0, bad)
	if list.is_empty(): return
	var last: Dictionary = list[0] if bad < mine else list[-1]
	if last.get("ends", []).is_empty(): return
	last.open = last.ends[0] if bad < mine else last.ends[-1]
	if stretches.has(last.id):
		stretches[last.id].end_at(int(last.open))
		_share_out()


func _join(got: Dictionary) -> bool:
	var one := Stretch.new()
	add_child(one)
	if not one.take(got, _stretch_look()):
		one.free()
		return false
	one.lie(origin)
	stretches[one.id] = one
	if _lit: one.light(_lit[0], _lit[1], _lit[2])
	one.town.footing.elsewhere = _street
	# Nobody sees it before its ground is whole.
	one.visible = false
	_hidden[one.id] = one
	_grow_later(one)
	return true


func _show(one: Stretch) -> void:
	one.visible = true
	_share_out()
	for thicket in _planted: thicket.forget(one.box())
	came.emit(one)


## Whether a stretch that travels has such a file, as its row of manifest.json names it ("roadside.json"): for those who lay something of their own on each stretch.
func brings(id: String, file: String) -> bool:
	return later != null and not _is_local(id) and _manifest.get(id, []).has(file)


# A stretch that has streamed in piece by piece has its ground, but nothing of what grows on it: where plants are wanted, growth.json, growth.bin and the picture of the
# forest's floor come after it, and the plants stand as soon as they are there. A stretch that was fetched whole before it was read has them already.
# They are asked for when the stretch begins to arrive, not when it is seen: whoever is at its line before it is whole has plants a few seconds sooner.
func _grow_later(one: Stretch) -> void:
	if one.growth != null and one.growth.count + one.growth.low.size() > 0: return
	_grow_sooner(one.id, one.away(_last_body) if _last_body.is_finite() else 0.0)
	if not _survey_early.is_empty() and _survey_early[0] == one.id:
		var kept := _survey_early
		_survey_early = []
		if not _survey_came(kept[0], kept[1], kept[2], kept[3]):
			# The original request ended before there was ground to check it against.
			_survey_asked.erase(one.id)
			_grow_sooner(one.id, 0.0)


func _grow_sooner(id: String, away: float) -> void:
	if not look.has("plants") or not brings(id, "growth.json") or not brings(id, "growth.bin") or _survey_asked.has(id): return
	_survey_asked[id] = true
	# One at a time: what came for a stretch that never did goes.
	if not _survey_early.is_empty() and _survey_early[0] != id: _cancel_extras(_survey_early[0])
	var from := folder.path_join(id)
	later.ask(from.path_join("growth.json"), func(text: PackedByteArray) -> bool:
		var sheet = JSON.parse_string(text.get_string_from_utf8())
		if not sheet is Dictionary or sheet.get("version") not in [1.0, 2.0, 3.0] or int(sheet.get("bytes", 0)) <= 0: return false
		later.ask_inflated(from.path_join("growth.bin"), func(packed: PackedByteArray, unpacked: bool) -> bool:
			if packed.is_empty() or (unpacked and packed.size() != int(sheet.bytes)): return false
			# A rejected answer belongs to Later until retry or cancellation on leaving.
			return _survey_came(id, sheet, packed, unpacked), away)
		return true, away)


func _survey_came(id: String, sheet: Dictionary, packed: PackedByteArray, unpacked: bool) -> bool:
	var there: Stretch = stretches.get(id)
	if there == null or there.land == null:
		# Before its stretch: kept until that has joined. If that one was given up meanwhile, nobody wants it.
		if _coming.get("id", "") == id and (_reader != null or _task >= 0): _survey_early = [id, sheet, packed, unpacked]
		else: _survey_asked.erase(id)
		return true
	var from := folder.path_join(id)
	var grown := Growth.new()
	if not grown.open_bytes(sheet, packed, there.land.heights, unpacked, from.path_join("growth.json"), bits):
		return false
	# By its number: a lambda that holds a stretch which has left meanwhile is an error when it is called.
	var number := there.get_instance_id()
	# After the survey's own bits it waits for its ground: see _plant_grown().
	bits.add(func() -> void:
		var still := instance_from_id(number) as Stretch
		if still != null and stretches.get(id) == still: _grown_waiting.append([still, id, grown, from]))
	return true


# A survey that has come is planted when the ground under it is drawn as far as plants are seen: no tree stands in the air over ground that is still on its way.
# Each kind of planting by its own reach, the shortest first: whoever arrives with the stretch has grass and scrub beside the road before the ground
# under the farthest trees is drawn.
func _plant_grown(eye: Vector3) -> void:
	for row: Array in _grown_waiting.duplicate():
		var one: Stretch = row[0] if is_instance_valid(row[0]) else null
		if one == null or stretches.get(row[1]) != one or one.land == null:
			_grown_waiting.erase(row)
			_early.erase(row[1])
			continue
		if not one.visible: continue
		if _planted.is_empty() and not one.land.complete(): continue
		var grown: Growth = row[2]
		var given: Array = _early.get(row[1], [null, []])[1]
		var whole := true
		for thicket in _planted:
			if given.has(thicket): continue
			var far: float = thicket.profile.far
			if not one.land.near_complete(eye, far if far >= near_plants * 4.0 else minf(far, near_plants)):
				whole = false
				continue
			if given.is_empty(): one.land.material.set_shader_parameter("scrub", Vector2(look.get("scrub", 0.0), 2.4))
			given.append(thicket)
			_early[row[1]] = [grown, given]
			_tell(thicket)
			thicket.forget(one.box())
		if not whole: continue
		_grown_waiting.erase(row)
		_early.erase(row[1])
		one.growth = grown
		# Every planting has it already: only the list for whoever else asks is made anew.
		_list_grown()
		if grown.below: _floor_later(one, row[1], row[3], grown)


# What grows where, for one planting: every stretch's survey that can be seen, and those that only this planting has been given so far.
func _tell(thicket: Thicket) -> void:
	var next := Grown.new()
	next.kinds = grown.kinds
	for one: Stretch in stretches.values():
		if not one.visible: continue
		var early: Array = _early.get(one.id, [null, []])
		var growth: Growth = one.growth if one.growth else (early[0] if early[1].has(thicket) else null)
		if growth: next.parts.append([growth, Vector2(one.position.x, one.position.z), one.own])
	thicket.ask(next)


func _list_grown() -> void:
	# Whoever asks on another thread keeps the list as it was.
	var next := Grown.new()
	next.kinds = grown.kinds
	for one: Stretch in stretches.values():
		if one.visible and one.growth: next.parts.append([one.growth, Vector2(one.position.x, one.position.z), one.own])
	grown = next


func _floor_later(one: Stretch, id: String, from: String, grown: Growth) -> void:
	var file := grown.below
	var packed := file.get_basename() + ".atex"
	if brings(id, packed) and OS.has_feature("bptc"): file = packed
	elif not brings(id, file): return
	var number := one.get_instance_id()
	_floor_requests[id] = from.path_join(file)
	later.ask_texture(_floor_requests[id], func(picture: ImageTexture) -> bool:
		if picture == null: return false
		_floor_requests.erase(id)
		var there := instance_from_id(number) as Stretch
		if there == null or stretches.get(id) != there or there.land == null: return true
		var under := grown.ground()
		Surface.below(there.land.material, picture, Rect2(under.position + Vector2(there.position.x, there.position.z), under.size), look.get("shade", 100.0))
		return true)


func _leave(id: String) -> void:
	_cancel_stage(id)
	_cancel_extras(id)
	var box: Rect2 = stretches[id].box()
	# What grows on other threads asks this ground for its heights: it ends before the ground is given back.
	for thicket in _planted: thicket.forget(box)
	stretches[id].release_memory()
	stretches[id].queue_free()
	stretches.erase(id)
	_hidden.erase(id)
	if _staged.has(id):
		Later.clear_dir(str(_staged[id]))
		_staged.erase(id)
	if incremental or max_stretches > 0:
		_evict_wait = 2
	_share_out()
	left.emit(id)


# Who draws which water, where hills give way, and who tells what grows.
func _share_out() -> void:
	_once()
	var seen := stretches.values().filter(func(one): return one.visible)
	for one: Stretch in seen:
		if one.sea == null: continue
		var box := one.box()
		var low := -Vector2.INF
		var high := Vector2.INF
		for side in one.ends:
			# Where another begins there. Beyond the last one it is all one sea.
			if not seen.any(func(o): return o != one and _meet(box, o.box(), side)): continue
			match side:
				0: low.x = box.position.x
				1: low.y = box.position.y
				2: high.x = box.end.x
				3: high.y = box.end.y
		one.sea.keep_to(low, high)
	if hills: _give_way()
	_list_grown()
	for thicket in _planted: _tell(thicket)


static func _meet(a: Rect2, b: Rect2, side: int) -> bool:
	match side:
		0: return is_equal_approx(a.position.x, b.end.x)
		1: return is_equal_approx(a.position.y, b.end.y)
		2: return is_equal_approx(a.end.x, b.position.x)
		_: return is_equal_approx(a.end.y, b.position.y)


func _give_way() -> void:
	var boxes := []
	_giving = false
	for one: Stretch in stretches.values():
		if not one.visible or boxes.size() >= 4: continue
		var box: Rect2 = one.box()
		# A stretch that is shown while its ground still arrives has it around the eye first. The hills give way only as far as that ground is drawn,
		# or there is sky where neither is: follow() asks again until it is whole.
		if one.land != null and not one.land.complete() and _eye.is_finite():
			_giving = true
			var reach := 64.0
			for wide: float in [8192.0, 4096.0, 2048.0, 1024.0, 512.0, 256.0, 128.0]:
				if one.land.near_complete(_eye, wide):
					reach = wide
					break
			# A square inside that circle.
			box = box.intersection(Rect2(_eye.x - reach * 0.7, _eye.z - reach * 0.7, reach * 1.4, reach * 1.4))
			if not box.has_area(): continue
		boxes.append(Vector4(box.position.x, box.position.y, box.end.x, box.end.y))
	hills.material.set_shader_parameter("gives", boxes.size())
	hills.material.set_shader_parameter("gives_cell", hills.cell)
	while boxes.size() < 4: boxes.append(Vector4.ZERO)
	hills.material.set_shader_parameter("gives_way", boxes)


# The hills whose middle is nearest. They reach out 24 km, so one lot does for half a dozen stretches.
func _nearest_hills(eye: Vector3) -> Dictionary:
	var best := {}
	var near := INF
	for one in _all_hills:
		var away := Vector2(one.at[0] - origin.x - eye.x, one.at[1] - origin.y - eye.z).length()
		# Those that are there stay until others are a good deal nearer.
		if one == _hills_at: away -= hold
		if away < near:
			near = away
			best = one
	return best


# At once, behind a curtain.
func _lay_hills(eye: Vector3) -> void:
	# Others may be on their way to where somebody was a moment ago.
	_forget_hills()
	while true:
		var best := _nearest_hills(eye)
		if best.is_empty() or best == _hills_at: return
		var one := _build_hills(best, _read_hills(best.file))
		if one == null: continue
		one.fill(eye)
		_show_hills(one, best)
		return


# While somebody drives. The old ones stay until the new ones are whole.
func _follow_hills(eye: Vector3) -> void:
	if hills: hills.follow(eye)
	if _hills_new:
		# Whoever turned back meanwhile keeps what is there.
		if _nearest_hills(eye) != _hills_next:
			_forget_hills()
			return
		_hills_new.follow(eye)
		if not _hills_new.complete(): return
		var whole := _hills_new
		_hills_new = null
		_show_hills(whole, _hills_next)
	elif _hills_task >= 0:
		if not WorkerThreadPool.is_task_completed(_hills_task): return
		Threads.finish(_hills_task)
		_hills_task = -1
		_hills_new = _build_hills(_hills_next, _hills_box[0])
		_hills_box = [{}]
		if _hills_new: _hills_new.visible = false
	# One thing at a time: a stretch is wanted sooner.
	elif _task < 0 and _reader == null:
		var best := _nearest_hills(eye)
		if best.is_empty() or best == _hills_at: return
		_hills_next = best
		var file: String = best.file
		if incremental:
			_hills_new = _build_hills(_hills_next, _read_hills(file))
			if _hills_new: _hills_new.visible = false
			return
		var box := [{}]
		_hills_box = box
		# No mesh is made there, so it may run beside others without a screen, too.
		_hills_task = WorkerThreadPool.add_task(func(): box[0] = _read_hills(file))


static func _read_hills(file: String) -> Dictionary:
	var sheet = JSON.parse_string(FileAccess.get_file_as_string(file + ".json"))
	if not sheet is Dictionary or not sheet.get("file") is String: return {}
	var number := func(v) -> bool: return (v is float or v is int) and is_finite(v)
	for key in ["cell", "x", "z", "columns", "rows", "unit", "first"]:
		if not number.call(sheet.get(key)): return {}
	if sheet.cell <= 0 or sheet.columns < 2 or sheet.rows < 2: return {}
	# Where its photograph lies: from where, and how far.
	var frame = sheet.get("frame")
	if not frame is Array or frame.size() != 4 or not frame.all(number) or frame[2] <= 0 or frame[3] <= 0: return {}
	var read := Land.Heights.read(sheet, file.get_base_dir())
	if read.is_empty(): return {}
	var photo := Surface.picture(file + ".webp")
	return {"frame": sheet.frame, "read": read, "photo": photo} if photo else {}


func _build_hills(which: Dictionary, got: Dictionary) -> Land:
	if got.is_empty():
		push_error("The hills %s cannot be read" % which.file)
		# Nobody asks for them again and again. Those that are there have to do, or the next nearest.
		_all_hills = _all_hills.filter(func(one): return one != which)
		return null
	var one := Land.new()
	add_child(one)
	one.material = Surface.surface(look.scans, got.photo, Rect2(0, 0, 1, 1), look.ground)
	one.material.set_shader_parameter("scrub", Vector2(1.0, 2.4))
	if look.has("bind"): look.bind.call(one.material)
	one.material.set_shader_parameter("anka_air_share", 1.0)
	one.set_meta("frame", got.frame)
	_put_hills(one, which)
	one.take(got.read)
	return one


func _show_hills(one: Land, which: Dictionary) -> void:
	if hills: hills.queue_free()
	hills = one
	_hills_at = which
	hills.visible = true
	_give_way()


func _forget_hills() -> void:
	if _hills_task >= 0: Threads.finish(_hills_task)
	_hills_task = -1
	_hills_box = [{}]
	if _hills_new: _hills_new.queue_free()
	_hills_new = null


func _put_hills(one: Land, which: Dictionary) -> void:
	one.position = Vector3(which.at[0] - origin.x, 0, which.at[1] - origin.y)
	var frame: Array = one.get_meta("frame")
	one.material.set_shader_parameter("photo_frame", Vector4(frame[0] + one.position.x, frame[1] + one.position.z, 1.0 / frame[2], 1.0 / frame[3]))
	one.material.set_shader_parameter("anka_origin", Vector2(origin))


func _move_to(to: Vector2i) -> void:
	var by := Vector3(origin.x - to.x, 0, origin.y - to.y)
	origin = to
	for one in stretches.values(): one.lie(origin)
	for mat in materials: mat.set_shader_parameter("anka_origin", Vector2(origin))
	if hills:
		_put_hills(hills, _hills_at)
		_give_way()
	if _hills_new: _put_hills(_hills_new, _hills_next)
	for thicket in _planted: thicket.carry_over(by, Vector2(origin))
	_share_out()

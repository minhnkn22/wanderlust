extends Node3D
## Timed shot grammar adapted from Veil's game/cinema.gd. The host supplies
## the world frame, disposable actors, language, clock and story transitions.
const Light := preload("light.gd")
const Curtain := preload("../interface/curtain.gd")
const Boom := preload("../camera/boom.gd")
const Talk := preload("talk.gd")
const BAR := 0.115
## The shape that shots are framed for. The bars of a film close a picture of this shape or wider, and a narrower one, such as a phone that stands, has none.
const FRAMED := 1.3
## A narrower picture frames a shot again when not everybody of its `faces` is in it: first further back, up to this share of the distance, then one speaker at a time.
const BACK_MOST := 1.6
## Metres from a face when one speaker is shown alone.
const ALONE := 1.9
signal finished(skipped: bool)
signal placed(left: Dictionary)
signal mark(kind: String, row: Array)
signal line_changed(shot: int, line: int, tag: String)

var speaker := ""
var speaker_tag := ""
var words := ""
var caption := ""
var cast := {}
var left := {}
var camera: Camera3D
var curtain: Curtain
var rig: Light
## Optional wall test, matching camera/boom.gd: an object with reach(from, ray, most),
## a 1-arg clear(point) -> bool callable, or a 3-arg reach(from, ray, most) -> float callable.
var clear: Variant = null
## Metres kept clear of a wall hit when `clear` is set.
var wall_margin := 0.15
## Optional eye-height query: func(tag: String, actor: Node3D) -> float (metres above origin) or Vector3.
var eye_of: Callable
## Optional reading-time estimator: func(text: String) -> float. Setting it also stretches shots and beats.
var read_time: Callable
## Seconds after a cut or hurry() before another hurry() is accepted.
var hurry_guard := 0.4
var _stage: Node3D
var _previous: Camera3D
var _controls: Node
var _mode: ProcessMode
var _frame: Transform3D
var _resolve: Callable
var _scene: Dictionary
var _shot: Dictionary
var _index := 0
var _time := 0.0
var _length := 0.0
var _line := -1
var _ends := PackedFloat64Array()
var _hers := PackedFloat64Array()
var _ours := PackedFloat64Array()
var _walk := {}
var _placed := {}
var _done := {}
var _sure := 0.0
var _hurry_wait := 0.0
var _bars: Array[ColorRect] = []
# How the current shot was framed again for the shape of the picture: which shot, line and shape it was decided for, and how.
var _fitted := {}


func playing() -> bool: return _stage != null


func play(scene: Dictionary, factory: Callable, frame: Callable, resolve: Callable, controls: Node = null) -> bool:
	if playing() or not is_inside_tree() or not scene.get("shots", []): return false
	if not frame.is_valid() or not resolve.is_valid(): return false
	var at = frame.call(scene.get("place", ""))
	if not at is Transform3D or not at.is_finite() or is_zero_approx(at.basis.determinant()): return false
	left.clear()
	_placed.clear()
	_frame = at
	_scene = scene
	_resolve = resolve
	_previous = get_viewport().get_camera_3d()
	_stage = Node3D.new()
	add_child(_stage)
	for tag: String in scene.get("cast", {}):
		var actor = factory.call(tag, scene.cast[tag]) if factory.is_valid() else null
		if not actor is Node3D or actor.get_parent():
			abort()
			return false
		_stage.add_child(actor)
		cast[tag] = actor
	if controls:
		_controls = controls
		_mode = controls.process_mode
		controls.process_mode = PROCESS_MODE_DISABLED
	camera = Camera3D.new()
	camera.near = 0.05
	_stage.add_child(camera)
	camera.make_current()
	if scene.get("night", false) or scene.has("light_mask"):
		rig = Light.new(scene.get("light_mask", 1))
		_stage.add_child(rig)
	var layer := CanvasLayer.new()
	layer.layer = scene.get("layer", 1)
	_stage.add_child(layer)
	for bottom in [false, true]:
		var bar := ColorRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.color = Color.BLACK
		layer.add_child(bar)
		bar.anchor_right = 1
		bar.anchor_top = 1 - BAR if bottom else 0.0
		bar.anchor_bottom = 1.0 if bottom else BAR
		_bars.append(bar)
	curtain = Curtain.new()
	layer.add_child(curtain)
	_index = 0
	_cut()
	return true


func _face(tag: String) -> Vector3:
	var actor: Node3D = cast[tag]
	if eye_of.is_valid():
		var got = eye_of.call(tag, actor)
		if got is Vector3: return got
		return actor.global_position + Vector3.UP * float(got)
	var entry: Dictionary = _scene.get("cast", {}).get(tag, {})
	return actor.global_position + Vector3.UP * float(entry.get("eye", _scene.get("face", 1.5)))


func _point(p: Variant) -> Vector3:
	if p is String: return _face(p)
	if p is Vector3: return _frame * p
	return _frame * Vector3(p[0], p[1] if p.size() == 3 else 0, p[-1])


func _point_from(p: Variant, poses: Dictionary) -> Vector3:
	if p is String:
		if poses.has(p):
			var entry: Dictionary = _scene.get("cast", {}).get(p, {})
			return poses[p].origin + Vector3.UP * float(entry.get("eye", _scene.get("face", 1.5)))
		return _face(p)
	if p is Vector3: return _frame * p
	return _frame * Vector3(p[0], p[1] if p.size() == 3 else 0, p[-1])


func _fit_reading() -> bool:
	return bool(_scene.get("fit_reading", false)) or _scene.has("reading") or read_time.is_valid()


func _read_seconds(text: String) -> float:
	if read_time.is_valid(): return maxf(0.1, float(read_time.call(text)))
	var cfg = _scene.get("reading", null)
	if cfg is Dictionary:
		return float(cfg.get("base", 1.3)) + text.length() * float(cfg.get("per_char", 0.056))
	return reading(text)


func _plan_shot(shot: Dictionary) -> Dictionary:
	var lead := float(shot.get("lead", 0.35))
	var says: Array = shot.get("says", [])
	var fit := _fit_reading()
	var authored_time := float(shot.get("time", 0.0))
	var ends := PackedFloat64Array()
	var hers := PackedFloat64Array([0.0])
	var ours := PackedFloat64Array([0.0])
	if says.is_empty():
		if authored_time > 0.0:
			hers.append(authored_time)
			ours.append(authored_time)
		return {"ends": ends, "length": authored_time, "hers": hers, "ours": ours}
	if lead > 0.0:
		hers.append(lead)
		ours.append(lead)
	var all_unspec := fit and authored_time > lead and says.all(func(l): return l.size() <= 2)
	var share := (authored_time - lead) / float(says.size()) if all_unspec else 0.0
	var h := lead
	var o := lead
	for line: Array in says:
		ends.append(o)
		var needed := _read_seconds(_resolve.call(line[1]))
		var h_dur: float
		var o_dur: float
		if line.size() > 2:
			h_dur = float(line[2])
			o_dur = maxf(h_dur, needed) if fit else h_dur
		else:
			o_dur = needed
			h_dur = minf(needed, share) if all_unspec else needed
		h += h_dur
		o += o_dur
		hers.append(h)
		ours.append(o)
	ends.append(o)
	var tail := maxf(authored_time - h, 0.0)
	if tail > 0.0:
		hers.append(h + tail)
		ours.append(o + tail)
	var length := o + tail if fit else maxf(authored_time, o)
	return {"ends": ends, "length": length, "hers": hers, "ours": ours}


func _when(t: float) -> float:
	if _hers.size() < 2 or not _fit_reading(): return t
	for i in range(1, _hers.size()):
		if t <= _hers[i]:
			return remap(t, _hers[i - 1], _hers[i], _ours[i - 1], _ours[i]) if _hers[i] > _hers[i - 1] else _ours[i]
	return _ours[-1] + t - _hers[-1]


func _cut() -> void:
	var stage := _stage
	_shot = _scene.shots[_index]
	_time = 0
	_hurry_wait = hurry_guard
	_done.clear()
	_line = -1
	var plan := _plan_shot(_shot)
	_ends = plan.ends
	_hers = plan.hers
	_ours = plan.ours
	_length = plan.length
	for p: Array in _shot.get("put", []):
		var actor: Node3D = cast[p[0]]
		actor.global_transform = Transform3D(_frame.basis * Basis(Vector3.UP, PI + deg_to_rad(p[2])), _point(p[1]))
		_placed[p[0]] = true
		_walk.erase(p[0])
		if p.size() > 3:
			mark.emit("pose", [0, p[0], p[3]])
			if _stage != stage: return
	for g: Array in _shot.get("go", []):
		_placed[g[0]] = true
		_walk[g[0]] = [_point(g[1]), g[2]]
	for tag in _shot.get("hide", []): cast[tag].hide()
	for tag in _shot.get("show", []): cast[tag].show()
	for pair: Array in _shot.get("eyes", []):
		mark.emit("eyes", pair)
		if _stage != stage: return
	_refresh_words()
	line_changed.emit(_index, -1, "")
	if _stage != stage: return
	_picture()


static func reading(text: String) -> float: return 1.3 + text.length() * 0.056


## Build a self-filmed conversation scene from cast positions/eye heights and lines.
static func talk(cast_spec: Dictionary, lines: Array, options: Dictionary = {}) -> Dictionary:
	return Talk.scene(cast_spec, lines, options)


## Resolve again after a language change without disturbing the shot clock.
func refresh() -> void:
	if playing() and _fit_reading() and not _shot.get("says", []).is_empty():
		_refit_remaining()
	_refresh_words()


func _refresh_words() -> void:
	speaker = ""
	speaker_tag = ""
	words = ""
	caption = ""
	if not playing(): return
	if _shot.has("text"): caption = _resolve.call(_shot.text)
	if _line < 0 or _line >= _shot.get("says", []).size(): return
	var line: Array = _shot.says[_line]
	speaker_tag = str(line[0])
	speaker = _scene.get("cast", {}).get(line[0], {}).get("name", line[0])
	words = _resolve.call(line[1])


# After a live language switch under fit_reading, keep elapsed lines intact and
# refit the current and upcoming lines without restarting _time.
func _refit_remaining() -> void:
	var says: Array = _shot.get("says", [])
	var lead := float(_shot.get("lead", 0.35))
	var authored_time := float(_shot.get("time", 0.0))
	var all_unspec := authored_time > lead and says.all(func(l): return l.size() <= 2)
	var share := (authored_time - lead) / float(says.size()) if all_unspec else 0.0
	var ends := PackedFloat64Array()
	var hers := PackedFloat64Array([0.0])
	var ours := PackedFloat64Array([0.0])
	if lead > 0.0:
		hers.append(lead)
		ours.append(lead)
	var h := lead
	var o := lead
	for i in says.size():
		ends.append(o)
		var line: Array = says[i]
		var needed := _read_seconds(_resolve.call(line[1]))
		var h_dur := float(line[2]) if line.size() > 2 else (minf(needed, share) if all_unspec else needed)
		var o_dur: float
		if i < _line and i + 1 < _ends.size():
			o_dur = _ends[i + 1] - _ends[i]
		else:
			o_dur = maxf(h_dur, needed) if line.size() > 2 else needed
			if i == _line and o + o_dur < _time: o_dur = _time - o
		h += h_dur
		o += o_dur
		hers.append(h)
		ours.append(o)
	ends.append(o)
	var tail := maxf(authored_time - h, 0.0)
	if tail > 0.0:
		hers.append(h + tail)
		ours.append(o + tail)
	_ends = ends
	_hers = hers
	_ours = ours
	_length = maxf(_time, o + tail)


func tick(dt: float) -> void:
	if not playing() or dt <= 0: return
	_sure = maxf(0, _sure - dt)
	_hurry_wait = maxf(0, _hurry_wait - dt)
	_step(dt)


func _step(dt: float, force_cut := false) -> void:
	var stage := _stage
	while _stage == stage:
		var elapsed := minf(dt, _length - _time)
		_time = _length if force_cut and dt >= _length - _time else _time + elapsed
		dt -= elapsed
		for tag in _walk.keys():
			var actor: Node3D = cast[tag]
			var target: Vector3 = _walk[tag][0]
			var step := actor.global_position.move_toward(target, _walk[tag][1] * elapsed)
			var way := (step - actor.global_position).slide(Vector3.UP)
			if not way.is_zero_approx(): actor.global_basis = Basis.looking_at(way)
			actor.global_position = step
			if step.is_equal_approx(target): _walk.erase(tag)
		for kind in ["act", "pose", "fall", "cue"]:
			var rows: Array = _shot.get(kind, [])
			for i in rows.size():
				var key := str(kind, i)
				if _done.has(key) or _time < _when(float(rows[i][0])): continue
				_done[key] = true
				mark.emit(kind, rows[i])
				if _stage != stage: return
		_picture()
		if _time < _length: return
		_index += 1
		if _index == _scene.shots.size():
			_finish(false)
			return
		_cut()
		if dt <= 0 or force_cut: return


## Advance to the next line in this shot, or to the next shot if none remain.
func hurry() -> bool:
	if not playing() or _hurry_wait > 0.0: return false
	var says: Array = _shot.get("says", [])
	if _line + 1 < says.size():
		var target := minf(_ends[_line + 1] + 1e-5, _length)
		_hurry_wait = hurry_guard
		_step(maxf(0.0, target - _time))
		return true
	_hurry_wait = hurry_guard
	_step(maxf(0.0, _length - _time), true)
	return true


func _reach(from: Vector3, ray: Vector3, most: float) -> float:
	if clear == null: return most
	if clear is Callable:
		if not clear.is_valid(): return most
		if clear.get_argument_count() == 3: return clampf(float(clear.call(from, ray, most)), 0.0, most)
		return Boom.reach(clear, from, ray, most)
	return clampf(float(clear.reach(from, ray, most)), 0.0, most)


func _clear_eye(look: Vector3, eye: Vector3) -> Vector3:
	if clear == null: return eye
	var span := eye - look
	var dist := span.length()
	if dist <= 0.05: return eye
	var dir := span / dist
	var safe := _reach(look, dir, dist)
	if safe >= dist - 1e-4: return eye
	var keep := maxf(minf(safe, wall_margin), safe - wall_margin)
	return look + dir * keep


func _picture() -> void:
	var old := _line
	while _line + 1 < _ends.size() and _time >= _ends[_line + 1]: _line += 1
	if old != _line:
		_refresh_words()
		line_changed.emit(_index, _line, speaker_tag)
		if not playing(): return
	var fade: String = _shot.get("fade", "")
	var black := 0.0
	if fade in ["in", "both"]: black = maxf(black, 1 - _time / 0.9)
	if fade in ["out", "both"]: black = maxf(black, 1 - (_length - _time) / 0.9)
	curtain.color.a = 1.0 if _shot.get("title", false) else black
	curtain.visible = curtain.color.a > 0
	var cam: Dictionary = _shot.get("cam", {})
	var start := 0.0
	var end := _length
	if _shot.has("insert"):
		var ins: Dictionary = _shot.insert
		var at := _when(float(ins.at))
		if ins.has("to"):
			var back := _when(float(ins.to))
			if _time >= at and _time < back:
				start = at
				end = minf(back, _length)
				cam = ins.cam
		else:
			if _time < at: end = at
			else:
				start = at
				cam = ins.cam
	if cam.is_empty(): return
	var k := smoothstep(start, maxf(start + 0.001, end), _time)
	var eye := _point(cam.from)
	var look := _point(cam.look)
	if cam.has("to"): eye = eye.lerp(_point(cam.to), k)
	if cam.has("then"): look = look.lerp(_point(cam.then), k)
	var drift := float(cam.get("drift", _shot.get("drift", _scene.get("drift", 0.0))))
	if drift != 0.0:
		var t := _time + float(_index) * 3.0
		eye += _frame.basis * Vector3(sin(t * 0.9), sin(t * 1.3 + 1.0), sin(t * 0.7 + 2.0)) * drift
	var moved := eye - _point(cam.from)
	eye = _clear_eye(look, eye)
	var fov: float = lerpf(cam.get("fov", 40), cam.get("fov_to", cam.get("fov", 40)), k)
	var shape := aspect()
	for bar in _bars: bar.visible = shape >= FRAMED
	if cam.has("faces") and shape < FRAMED:
		var fitted := _fit(cam, shape, fov)
		if fitted.get("how", "") == "back": eye = look + (eye - look) * float(fitted.by)
		elif fitted.get("how", "") == "alone":
			eye = fitted.eye + moved * 0.5
			look = fitted.look
		eye = _clear_eye(look, eye)
	var ray := (look - eye).normalized()
	if ray.is_zero_approx(): return
	camera.look_at_from_position(eye, look, Vector3.BACK if absf(ray.y) > 0.999 else Vector3.UP)
	camera.fov = fov
	if rig: rig.aim(camera, look, _shot.get("lamp", 1.0))


## The part of the window under the lower bar, in pixels. Empty while there are no bars.
func lower_bar() -> Rect2:
	return _bars[1].get_global_rect() if _bars.size() > 1 and _bars[1].visible else Rect2()


## Width over height of the picture that the camera fills.
func aspect() -> float:
	if not camera or not camera.is_inside_tree(): return 16.0 / 9.0
	var room := camera.get_viewport().get_visible_rect().size
	return room.x / maxf(1.0, room.y)


## Whether these points are in the picture of a camera at `eye` that looks at `look`, with a margin, and between the bars if there are any.
func sees(eye: Vector3, look: Vector3, fov: float, shape: float, points: Array) -> bool:
	var ray := (look - eye).normalized()
	if ray.is_zero_approx(): return false
	var view := Transform3D(Basis.looking_at(ray, Vector3.BACK if absf(ray.y) > 0.999 else Vector3.UP), eye).affine_inverse()
	var high := tan(deg_to_rad(fov * 0.5)) * (1.0 - 2.0 * BAR if shape >= FRAMED else 1.0)
	var wide := tan(deg_to_rad(fov * 0.5)) * shape
	for p: Vector3 in points:
		# The head, and the shoulders below it, so that nobody is cut off at the neck.
		for edge in [Vector3(-0.12, 0, 0), Vector3(0.12, 0, 0), Vector3(0, 0.16, 0), Vector3(-0.24, -0.3, 0), Vector3(0.24, -0.3, 0)]:
			var local: Vector3 = view * (p + edge)
			if -local.z < 0.2: return false
			if absf(local.x) / -local.z > wide * 0.92 or absf(local.y) / -local.z > high * 0.94: return false
	return true


# A shot made for a wide picture in a narrow one, decided once for each shot, line and shape so that nothing jumps while it is seen: as it was if everybody is in it, further back if that is
# enough and no wall is in the way, otherwise the one who speaks alone, from the same side of the line.
func _fit(cam: Dictionary, shape: float, fov: float) -> Dictionary:
	var key := [_index, speaker_tag, snappedf(shape, 0.01)]
	if _fitted.get("key") == key: return _fitted
	_fitted = {"key": key, "how": ""}
	var faces: Array = cam.faces.filter(func(tag): return cast.has(tag))
	if faces.is_empty(): return _fitted
	var points := faces.map(_face)
	var eye := _point(cam.from)
	var look := _point(cam.look)
	if sees(eye, look, fov, shape, points): return _fitted
	var far := eye.distance_to(look)
	for by in [1.15, 1.3, 1.45, BACK_MOST]:
		var back: Vector3 = look + (eye - look) * float(by)
		if _clear_eye(look, back).distance_to(back) > 0.01: break
		if sees(back, look, fov, shape, points):
			_fitted.merge({"how": "back", "by": by}, true)
			return _fitted
	var who: String = speaker_tag if speaker_tag in faces else faces[0]
	var face := _face(who)
	var side := (eye - face).slide(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else _frame.basis.z
	# Near enough to read the face, and far enough for the shoulders in a narrow picture. The eyes stand in the upper third.
	var wide := tan(deg_to_rad(fov * 0.5)) * shape
	var near := clampf(0.3 / maxf(0.01, wide * 0.92), ALONE, maxf(ALONE, far * BACK_MOST))
	var alone := face + side * near + Vector3.UP * 0.04
	_fitted.merge({"how": "alone", "eye": alone, "look": face - Vector3.UP * near * tan(deg_to_rad(fov * 0.5)) * 0.3}, true)
	return _fitted


func request_skip() -> void:
	if not playing(): return
	if _sure > 0: skip()
	else: _sure = 2.5


func asks() -> bool: return _sure > 0


func skip() -> void: _finish(true)


static func _step_poses(poses: Dictionary, walk: Dictionary, span: float) -> void:
	if span <= 0.0: return
	for tag in walk.keys():
		if not poses.has(tag): continue
		var xform: Transform3D = poses[tag]
		var target: Vector3 = walk[tag][0]
		var step := xform.origin.move_toward(target, float(walk[tag][1]) * span)
		var way := (step - xform.origin).slide(Vector3.UP)
		if not way.is_zero_approx(): xform.basis = Basis.looking_at(way)
		xform.origin = step
		poses[tag] = xform
		if step.is_equal_approx(target): walk.erase(tag)


func _final_left(skipped: bool) -> Dictionary:
	var poses := {}
	for tag: String in _placed:
		if cast.has(tag): poses[tag] = cast[tag].global_transform
	if not skipped: return poses
	var walk := {}
	for tag in _walk: walk[tag] = [_walk[tag][0], _walk[tag][1]]
	_step_poses(poses, walk, maxf(0.0, _length - _time))
	for j in range(_index + 1, _scene.shots.size()):
		var shot: Dictionary = _scene.shots[j]
		for p: Array in shot.get("put", []):
			poses[p[0]] = Transform3D(_frame.basis * Basis(Vector3.UP, PI + deg_to_rad(p[2])), _point_from(p[1], poses))
			walk.erase(p[0])
		for g: Array in shot.get("go", []):
			var to := _point_from(g[1], poses)
			if not poses.has(g[0]): poses[g[0]] = cast[g[0]].global_transform if cast.has(g[0]) else _frame
			walk[g[0]] = [to, float(g[2])]
		_step_poses(poses, walk, _plan_shot(shot).length)
	return poses


func _finish(skipped: bool) -> void:
	if not playing(): return
	var final := _final_left(skipped)
	abort()
	left = final
	placed.emit(left.duplicate())
	finished.emit(skipped)


func abort() -> void:
	if not playing(): return
	if is_instance_valid(_previous) and _previous.is_inside_tree(): _previous.make_current()
	if is_instance_valid(_controls): _controls.process_mode = _mode
	_stage.queue_free()
	remove_child(_stage)
	_stage = null
	_previous = null
	_controls = null
	camera = null
	curtain = null
	rig = null
	cast.clear()
	left.clear()
	_placed.clear()
	_walk.clear()
	_done.clear()
	_ends.clear()
	_hers.clear()
	_ours.clear()
	_scene = {}
	_shot = {}
	_resolve = Callable()
	_sure = 0
	_hurry_wait = 0
	_bars.clear()
	_fitted = {}
	refresh()


func _exit_tree() -> void: abort()

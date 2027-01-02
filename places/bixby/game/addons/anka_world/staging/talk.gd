extends RefCounted
## Builds a cinema.gd scene Dictionary that films a conversation on its own:
## an establishing two-shot (or group shot) followed by reverse shots on each
## speaker, staying on one side of the 180-degree line and framing faces by
## each person's eye height.
##
##   var scene := Talk.scene(
##       {"a": {"at": [-0.65, 0, 0], "eye": 1.12, "name": "Ana"},
##        "b": {"at": [0.65, 0, 0], "eye": 1.72, "name": "Bo"}},
##       [["a", "line_1"], ["b", "line_2"]],
##       {"place": "kitchen", "fit_reading": true})

const DEFAULT_FACE := 1.5
const DEFAULT_FOV_WIDE := 38.0
const DEFAULT_FOV_CLOSE := 34.0
const CLOSE_DIST := 1.65
const HEAD_TOP := 0.24
const ASPECT_GUARD := 1.55


static func scene(cast: Dictionary, lines: Array, options: Dictionary = {}) -> Dictionary:
	if cast.is_empty() or lines.is_empty(): return {}
	var default_face := float(options.get("face", DEFAULT_FACE))
	var fov_wide := float(options.get("fov_wide", DEFAULT_FOV_WIDE))
	var fov_close := float(options.get("fov_close", DEFAULT_FOV_CLOSE))
	var side_sign := -1.0 if float(options.get("side", 1.0)) < 0.0 else 1.0
	var tags: Array = cast.keys()
	var pos := {}
	var eyes := {}
	var out_cast := {}
	var auto_i := 0
	for tag in tags:
		var raw = cast[tag]
		var entry: Dictionary = raw.duplicate() if raw is Dictionary else {}
		var at: Vector3
		if entry.has("at"):
			at = _vec3(entry.at)
		else:
			at = Vector3(-0.65, 0.0, 0.1) if auto_i == 0 else Vector3(0.65 + 0.8 * (auto_i - 1), 0.0, -0.1 - 0.45 * (auto_i - 1))
			auto_i += 1
		var eye_h := float(entry.get("eye", default_face))
		pos[tag] = at
		eyes[tag] = eye_h
		entry["eye"] = eye_h
		out_cast[tag] = entry
	var axis := _baseline(tags, pos, side_sign)
	var u: Vector3 = axis.u
	var n: Vector3 = axis.n
	var mid_xz: Vector3 = axis.mid
	var put := _initial_put(tags, cast, pos, mid_xz)
	var parsed := _parse_lines(lines)
	var shots := []
	var prev_speaker := ""
	var cur_kind := ""
	var cur_who := ""
	var cur_to := ""
	for i in parsed.size():
		var item: Dictionary = parsed[i]
		var who: String = item.who
		var known := pos.has(who)
		var listener := _listener(who, item.to, prev_speaker, parsed, i, tags, pos)
		var kind := "wide" if i == 0 or not known else "close"
		var says_row: Array = [who, item.token, item.seconds] if item.has("seconds") else [who, item.token]
		if kind == "close" and cur_kind == "close" and cur_who == who and (item.to == "" or cur_to == listener) and not shots.is_empty():
			shots[-1].says.append(says_row)
		else:
			var shot := {
				"says": [says_row],
				"lead": float(options.get("lead", 0.35)) if shots.is_empty() else float(options.get("cut_lead", 0.12)),
			}
			if shots.is_empty():
				shot["put"] = put
				var fade := str(options.get("fade", ""))
				if not fade.is_empty(): shot["fade"] = fade
			if known:
				var gaze := []
				if listener != "" and listener != who: gaze.append([who, listener])
				for other in tags:
					if other != who: gaze.append([other, who])
				if not gaze.is_empty(): shot["eyes"] = gaze
			if kind == "wide":
				shot["cam"] = _wide_cam(tags, pos, eyes, u, n, mid_xz, fov_wide)
				# Who has to be in the picture, for cinema.gd to frame a narrow one again.
				shot.cam["faces"] = tags.duplicate()
			else:
				shot["cam"] = _close_cam(who, listener, tags, pos, eyes, n, fov_close)
				shot.cam["faces"] = [who]
			shots.append(shot)
			cur_kind = kind
			cur_who = who
			cur_to = listener
		if known: prev_speaker = who
	var out := {"cast": out_cast, "shots": shots, "face": default_face}
	for key in ["place", "night", "light_mask", "layer", "fit_reading", "reading", "drift"]:
		if options.has(key): out[key] = options[key]
	return out


static func _vec3(p: Variant) -> Vector3:
	if p is Vector3: return p
	if p is Array:
		if p.size() == 3: return Vector3(float(p[0]), float(p[1]), float(p[2]))
		if p.size() == 2: return Vector3(float(p[0]), 0.0, float(p[1]))
	return Vector3.ZERO


static func _list(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _baseline(tags: Array, pos: Dictionary, side_sign: float) -> Dictionary:
	var mid := Vector3.ZERO
	for tag in tags: mid += pos[tag]
	mid /= float(tags.size())
	mid.y = 0.0
	var u := Vector3.RIGHT
	if tags.size() >= 2:
		var best_d := -1.0
		var a: Vector3 = pos[tags[0]]
		var b: Vector3 = pos[tags[1]]
		for i in tags.size():
			var p_i: Vector3 = pos[tags[i]]
			for j in range(i + 1, tags.size()):
				var p_j: Vector3 = pos[tags[j]]
				var d := (p_j - p_i).slide(Vector3.UP).length_squared()
				if d > best_d:
					best_d = d
					a = p_i
					b = p_j
		var span := (b - a).slide(Vector3.UP)
		if span.length() > 1e-4: u = span.normalized()
	var n := Vector3.UP.cross(u).normalized()
	if n.z * side_sign < -1e-4 or (absf(n.z) <= 1e-4 and n.x * side_sign < 0.0):
		n = -n
	return {"u": u, "n": n, "mid": mid}


static func _initial_put(tags: Array, cast: Dictionary, pos: Dictionary, mid_xz: Vector3) -> Array:
	var put := []
	for tag in tags:
		var raw = cast[tag]
		var entry: Dictionary = raw if raw is Dictionary else {}
		var at: Vector3 = pos[tag]
		var yaw := 0.0
		if entry.has("yaw"):
			yaw = float(entry.yaw)
		elif tags.size() >= 2:
			var target := Vector3.ZERO
			for other in tags:
				if other != tag: target += pos[other]
			target /= float(tags.size() - 1)
			var to := (target - at).slide(Vector3.UP)
			if not to.is_zero_approx(): yaw = rad_to_deg(atan2(to.x, to.z))
		var row: Array = [tag, _list(at), yaw]
		if entry.has("pose"): row.append(entry.pose)
		put.append(row)
	return put


static func _parse_lines(lines: Array) -> Array:
	var out := []
	for raw in lines:
		if raw is Array and raw.size() >= 2:
			var item := {"who": str(raw[0]), "token": raw[1], "to": ""}
			if raw.size() > 2: item["seconds"] = float(raw[2])
			out.append(item)
		elif raw is Dictionary:
			var token = raw.text if raw.has("text") else (raw.line if raw.has("line") else raw)
			var item := {"who": str(raw.get("who", "")), "token": token, "to": str(raw.get("to", ""))}
			if raw.has("time"): item["seconds"] = float(raw.time)
			out.append(item)
	return out


static func _listener(who: String, explicit: String, prev_speaker: String, parsed: Array, idx: int, tags: Array, pos: Dictionary) -> String:
	if explicit != "" and explicit != who and pos.has(explicit): return explicit
	if prev_speaker != "" and prev_speaker != who and pos.has(prev_speaker): return prev_speaker
	for j in range(idx + 1, parsed.size()):
		var nxt: String = parsed[j].who
		if nxt != who and pos.has(nxt): return nxt
	var best := ""
	var best_d := INF
	if pos.has(who):
		var p_w: Vector3 = pos[who]
		for tag in tags:
			if tag == who: continue
			var p_t: Vector3 = pos[tag]
			var d := p_t.distance_squared_to(p_w)
			if d < best_d:
				best_d = d
				best = tag
	return best


static func _wide_cam(tags: Array, pos: Dictionary, eyes: Dictionary, u: Vector3, n: Vector3, mid_xz: Vector3, fov: float) -> Dictionary:
	var u_min := INF
	var u_max := -INF
	var n_min := INF
	var n_max := -INF
	var y_min := INF
	var y_max := -INF
	for tag in tags:
		var p: Vector3 = pos[tag]
		var du := (p - mid_xz).dot(u)
		var dn := (p - mid_xz).dot(n)
		var ey := p.y + float(eyes[tag])
		u_min = minf(u_min, du)
		u_max = maxf(u_max, du)
		n_min = minf(n_min, dn)
		n_max = maxf(n_max, dn)
		y_min = minf(y_min, ey)
		y_max = maxf(y_max, ey)
	var center_u := (u_min + u_max) * 0.5
	var center_n := (n_min + n_max) * 0.5
	var look_y := y_min - (0.18 if y_max - y_min < 0.25 else 0.14)
	var tan_half := tan(deg_to_rad(fov * 0.5))
	var cam_n := n_max + 2.0
	for tag in tags:
		var p: Vector3 = pos[tag]
		var du := absf((p - mid_xz).dot(u) - center_u)
		var dn := (p - mid_xz).dot(n)
		var ey := p.y + float(eyes[tag])
		var d_w := (du + 0.55) / (0.76 * ASPECT_GUARD * tan_half)
		var d_h := maxf(0.0, (ey + HEAD_TOP - look_y) / (0.66 * tan_half))
		cam_n = maxf(cam_n, dn + maxf(2.0, maxf(d_w, d_h)))
	var cam_y := look_y + 0.12
	var look := mid_xz + u * center_u + n * center_n + Vector3.UP * look_y
	var shift := minf(0.18, (cam_n - n_max) * 0.06)
	var from := mid_xz + u * (center_u - shift) + n * cam_n + Vector3.UP * cam_y
	var push := minf(0.28, (cam_n - n_max) * 0.10)
	var to := mid_xz + u * center_u + n * (cam_n - push) + Vector3.UP * cam_y
	return {"from": _list(from), "to": _list(to), "look": _list(look), "fov": fov}


static func _close_cam(who: String, listener: String, tags: Array, pos: Dictionary, eyes: Dictionary, n: Vector3, fov: float) -> Dictionary:
	var p_s: Vector3 = pos[who]
	var e_s := p_s.y + float(eyes[who])
	var p_l: Vector3 = pos[listener] if listener != "" and pos.has(listener) else p_s - n
	var e_l := p_l.y + float(eyes[listener]) if listener != "" and eyes.has(listener) else e_s
	var w := (p_s - p_l).slide(Vector3.UP)
	w = w.normalized() if w.length() > 1e-4 else -n
	var f := -w
	var s := Vector3.UP.cross(w).normalized()
	if s.dot(n) < -1e-4: s = -s
	elif absf(s.dot(n)) <= 1e-4 and (p_s + s).dot(n) < (p_s - s).dot(n): s = -s
	var theta := deg_to_rad(32.0)
	var dir := (f * cos(theta) + s * sin(theta)).normalized()
	# Keep on the camera side of the overall group baseline too when the speaker faces back.
	if s.dot(n) > 0.12:
		while dir.dot(n) < 0.12 and theta < deg_to_rad(56.0):
			theta += deg_to_rad(4.0)
			dir = (f * cos(theta) + s * sin(theta)).normalized()
	# Step slightly wider on the same camera side if a bystander sits on the sightline.
	for _try in 6:
		var blocked := false
		for other in tags:
			if other == who: continue
			var p_o: Vector3 = pos[other]
			var q := p_o.slide(Vector3.UP)
			var a := p_s.slide(Vector3.UP)
			var b := a + dir * CLOSE_DIST
			if Geometry3D.get_closest_point_to_segment(q, a, b).distance_to(q) < 0.45:
				blocked = true
				break
		if not blocked or theta >= deg_to_rad(58.0): break
		theta += deg_to_rad(5.0)
		dir = (f * cos(theta) + s * sin(theta)).normalized()
	var half_h := CLOSE_DIST * tan(deg_to_rad(fov * 0.5))
	var drop := clampf(half_h * 0.22, 0.08, 0.16)
	var look_y := e_s - drop
	var cam_y := e_s + clampf((e_l - e_s) * 0.20, -0.22, 0.22)
	var fwd := -dir
	var cam_right := fwd.cross(Vector3.UP).normalized()
	var lead_sign := 1.0 if (p_l - p_s).dot(cam_right) >= 0.0 else -1.0
	var look := Vector3(p_s.x, look_y, p_s.z) + cam_right * (lead_sign * half_h * 0.14)
	var from := Vector3(p_s.x, cam_y, p_s.z) + dir * CLOSE_DIST
	var to := from + fwd * 0.12
	return {"from": _list(from), "to": _list(to), "look": _list(look), "fov": fov}

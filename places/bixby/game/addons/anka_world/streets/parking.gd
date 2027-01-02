extends RefCounted
## Roadside pull-in and rejoin geometry for driver.gd:
## - represents a stop beside a lane as plain data ({lane, leave_s, bay_s, join_lane, join_s, bay, offset, kerb, clear_of_lane, pull_len, join_len})
## - derives a clear shoulder turnout nearest to a point, checked with ground.body_clear(), slope, water, parked cars, and traffic lanes
## - evaluates C3-smooth septic (7th-order) Frenet pull-off / rejoin trajectories with bounded lateral acceleration and jerk (zero steering jump)
## - checks oncoming/approaching lane traffic for a safe rejoin gap

const Contact := preload("../vehicles/contact.gd")
const Network := preload("network.gd")
const Underfoot := preload("../underfoot.gd")

const MAX_LAT_ACCEL := 1.1       # m/s^2 (half of Network.LATERAL = 2.2 so curved roads stay comfortable)
const MAX_LAT_JERK := 1.6        # m/s^3 (smooth human-comfort lane change)
const MAX_ENTRY_SPEED := 11.0    # m/s when leaving the lane
const MAX_JOIN_SPEED := 9.0      # m/s reached by the end of rejoin
const MIN_PULL_TIME := 3.2       # s minimum transition time
const MIN_JOIN_TIME := 3.2       # s minimum rejoin time
const MAX_CROSS_SLOPE := 0.20    # ~11.3 deg across vehicle width
const MAX_GRADE := 0.22          # ~12.4 deg along vehicle length
const MAX_HEIGHT_STEP := 0.70    # m max elevation drop/rise from road edge to bay corners
const SEARCH_RADIUS := 95.0      # m radius around a service point to search for lanes
const GAP_BACK := 110.0          # m behind bay to check for approaching traffic
const GAP_AHEAD := 14.0          # m ahead of bay to keep clear on rejoin
const GAP_MIN_DIST := 16.0       # m minimum distance behind bay for rejoin
const GAP_TIME_MARGIN := 1.5     # s extra TTC safety margin beyond join duration
const SIGNAL_HOLD := 0.5         # s minimum blinker display before pulling out
const GAP_COURTESY_AFTER := 4.5  # s blinking at kerb before nudging nose toward lane so traffic yields
const GAP_MAX_WAIT := 15.0       # s max wait with zero gap before aborting rejoin safely to parked


## Evaluates a C3-smooth septic step h(u) in [0, 1] with h'(0)=h'(1)=h''(0)=h''(1)=h'''(0)=h'''(1)=0.
static func smooth7(u: float) -> float:
	var t := clampf(u, 0.0, 1.0)
	var t2 := t * t
	var t4 := t2 * t2
	return t4 * (35.0 + t * (-84.0 + t * (70.0 - 20.0 * t)))


## First derivative dh/du of smooth7(u) (peak = 2.1875 at u = 0.5).
static func smooth7_d1(u: float) -> float:
	var t := clampf(u, 0.0, 1.0)
	var m := 1.0 - t
	return 140.0 * t * t * t * m * m * m


## Smooth quintic ease q(u) for speed ramp (q'(0)=q'(1)=q''(0)=q''(1)=0).
static func smooth5(u: float) -> float:
	var t := clampf(u, 0.0, 1.0)
	return t * t * t * (10.0 + t * (-15.0 + 6.0 * t))


## Integral from 0 to u of (1 - smooth5(x)) dx, normalized so at u=1 it equals 0.5.
## Dividing by 0.5 gives normalized longitudinal progress in [0, 1] for smooth deceleration to rest.
static func decel_progress(u: float) -> float:
	var t := clampf(u, 0.0, 1.0)
	var t4 := t * t * t * t
	var integral := t - t4 * (2.5 - 3.0 * t + t * t)
	return clampf(integral * 2.0, 0.0, 1.0)


## Integral from 0 to u of smooth5(x) dx, normalized by 0.5 so at u=1 it equals 1.0.
## Gives normalized longitudinal progress in [0, 1] for smooth acceleration from rest.
static func accel_progress(u: float) -> float:
	var t := clampf(u, 0.0, 1.0)
	var t4 := t * t * t * t
	var integral := t4 * (2.5 - 3.0 * t + t * t)
	return clampf(integral * 2.0, 0.0, 1.0)


## Computes transition duration T (seconds) that guarantees peak lateral accel <= MAX_LAT_ACCEL
## and peak lateral jerk <= MAX_LAT_JERK for a lateral shift `shift_m` using smooth7().
static func transition_time(shift_m: float, min_t := MIN_PULL_TIME) -> float:
	var d := absf(shift_m)
	if d < 0.05:
		return min_t
	# For smooth7: max |h''| = 7.5132, max |h'''| = 52.5.
	var t_acc := sqrt(7.52 * d / MAX_LAT_ACCEL)
	var t_jerk := pow(52.5 * d / MAX_LAT_JERK, 1.0 / 3.0)
	return maxf(min_t, maxf(t_acc, t_jerk))


## Validates an explicit roadside stop dictionary, filling any derived fields (offset, kerb, pull_len, join_len).
static func validate(stop: Dictionary, net: Network, ground, traffic, half: Vector2, opts := {}) -> Dictionary:
	if stop.is_empty() or net == null or not stop.has("bay"):
		return {"ok": false, "reason": "invalid_stop"}
	var bay: Transform3D = stop.bay
	var kerb := 1.0 if net.side == "right" else -1.0
	var lane := int(stop.get("lane", -1))
	var bay_s := float(stop.get("bay_s", -1.0))
	var offset := float(stop.get("offset", NAN))
	if lane < 0 or lane >= net.lanes.size() or bay_s < 0.0:
		var near := net.nearest(bay.origin, -bay.basis.z, 25.0)
		if near.is_empty():
			return {"ok": false, "reason": "no_lane"}
		lane = int(near.lane)
		bay_s = float(near.s)
		offset = float(near.off)
	elif is_nan(offset):
		var proj := net.project(lane, bay.origin)
		offset = float(proj.off)
	var lane_len := net.length(lane)
	var lane_w: float = float(net.lanes[lane].width)
	var clear_lane: bool = absf(offset) >= lane_w * 0.5 + half.x + 0.15
	if not bay_clear(net, ground, traffic, bay, half, lane, bay_s, clear_lane):
		return {"ok": false, "reason": "blocked"}
	var pull_t := transition_time(offset, MIN_PULL_TIME)
	var entry_v := clampf(float(opts.get("entry_speed", MAX_ENTRY_SPEED)), 4.0, MAX_ENTRY_SPEED)
	var pull_len := float(stop.get("pull_len", maxf(16.0, 0.5 * entry_v * pull_t)))
	var leave_s := float(stop.get("leave_s", clampf(bay_s - pull_len, 2.0, maxf(2.0, bay_s - 6.0))))
	pull_len = maxf(6.0, bay_s - leave_s)
	var join_lane := int(stop.get("join_lane", lane))
	var join_t := transition_time(offset, MIN_JOIN_TIME)
	var join_v := clampf(float(opts.get("join_speed", MAX_JOIN_SPEED)), 4.0, MAX_JOIN_SPEED)
	var join_len := float(stop.get("join_len", maxf(14.0, 0.5 * join_v * join_t)))
	var join_s := float(stop.get("join_s", bay_s + join_len))
	if join_lane == lane and join_s > lane_len - half.y - 1.0:
		var cont := _follow_lane_s(net, lane, join_s, half)
		join_lane = int(cont.lane)
		join_s = float(cont.s)
	var out := stop.duplicate(true)
	out.merge({
		"ok": true,
		"lane": lane,
		"leave_s": leave_s,
		"bay_s": bay_s,
		"join_lane": join_lane,
		"join_s": join_s,
		"bay": bay,
		"offset": offset,
		"kerb": kerb,
		"clear_of_lane": clear_lane,
		"pull_time": pull_t,
		"join_time": join_t,
		"pull_len": pull_len,
		"join_len": join_len,
	}, true)
	return out


# The pull-in may cross one segment boundary, including at a fork.
static func _resumes(plan: Dictionary, lane: int, joined: Dictionary) -> bool:
	var index: int = plan.path.find(lane)
	if index < 0: return false
	if lane != joined.lane:
		index += 1
		if index >= plan.path.size() or plan.path[index] != joined.lane: return false
	return index < plan.path.size() - 1 or joined.s < plan.stop


## Derives a clear off-lane turnout on the kerb shoulder nearest to `point`.
## Optional on_route (from Driver.route_to) limits both bay and rejoin to the trip ahead.
## Checks ground.body_clear(), slope, water, parked cars, and traffic lanes.
## If no clear off-lane shoulder exists:
##   - allows a kerb-edge lane stop ONLY if `allow_kerb_fallback` is true AND no traffic is behind,
##   - otherwise returns `{ok: false, reason: "no_shoulder"}` so the driver passes by without blocking traffic.
static func turnout(net: Network, ground, traffic, kind: Dictionary, half: Vector2, point: Vector3, opts := {}) -> Dictionary:
	if net == null or ground == null or not point.is_finite():
		return {"ok": false, "reason": "no_network"}
	var kerb := 1.0 if net.side == "right" else -1.0
	var from_lane := int(opts.get("from_lane", -1))
	var from_s := float(opts.get("from_s", -1.0))
	var heading: Vector3 = opts.get("heading", Vector3.ZERO)
	var search_r := float(opts.get("search_radius", SEARCH_RADIUS))
	var allow_kerb := bool(opts.get("allow_kerb_fallback", true))

	var restricted := opts.has("on_route")
	var plan: Dictionary = opts.get("on_route", {})
	if restricted and (not plan.has_all(["path","stop"]) or plan.path.is_empty()):
		return {"ok": false, "reason": "no_route"}

	# Gather candidate non-turn lanes near the service point.
	var candidates := []
	for id in net.about(point, search_r):
		if restricted and not plan.path.has(id): continue
		if net.is_turn(id) or not traffic.fits(id, kind):
			continue
		var proj := net.project(id, point)
		if proj.away > search_r:
			continue
		var w := net.way(id, proj.s)
		# Check reachability if we know the car's current lane.
		if from_lane >= 0:
			if id == from_lane:
				if proj.s < from_s + 8.0:
					continue
			else:
				var rt := net.route(from_lane, id, kind.width, kind.get("as", ""))
				if rt.is_empty():
					continue
		elif heading.length_squared() > 0.01 and w.dot(heading) < -0.2:
			continue
		candidates.append([proj.away, id, proj.s])
	candidates.sort()
	if candidates.is_empty():
		return {"ok": false, "reason": "no_lane"}

	var ds_offsets := [0.0, 5.0, -5.0, 10.0, -10.0, 16.0, -16.0, 22.0, -22.0, 30.0, -30.0, 40.0, -40.0]
	var clearances := [0.60, 0.40, 0.95, 1.45, 2.00]
	var entry_v := clampf(float(opts.get("entry_speed", MAX_ENTRY_SPEED)), 4.0, MAX_ENTRY_SPEED)
	var join_v := clampf(float(opts.get("join_speed", MAX_JOIN_SPEED)), 4.0, MAX_JOIN_SPEED)

	# Pass 1: Clear off-lane shoulder turnout (traffic behind passes freely).
	for cand in candidates:
		var lane: int = cand[1]
		var s0: float = cand[2]
		var lane_len := net.length(lane)
		var lane_w: float = net.lanes[lane].width
		var min_s := maxf(half.y + 8.0, (from_s + 14.0) if lane == from_lane else 0.0)
		var max_s := lane_len - half.y - 6.0
		if max_s <= min_s:
			continue
		for ds in ds_offsets:
			var s := clampf(s0 + ds, min_s, max_s)
			if lane == from_lane and s < from_s + 12.0:
				continue
			for extra in clearances:
				var off: float = kerb * (lane_w * 0.5 + half.x + float(extra))
				# Keep clear of traffic.gd's passing clearance (lane_w/2 + half.x + 0.5 -> ~2.85 m minimum).
				if absf(off) < maxf(lane_w * 0.5 + half.x + 0.35, half.x + 1.85):
					off = kerb * maxf(lane_w * 0.5 + half.x + 0.35, half.x + 1.85)
				var bay := pose_at_offset(net, lane, s, off)
				if not bay_clear(net, ground, traffic, bay, half, lane, s, true):
					continue
				if not _corridor_clear(net, ground, traffic, lane, s, off, half):
					continue
				var pull_t := transition_time(off, MIN_PULL_TIME)
				var pull_len := minf(maxf(14.0, 0.5 * entry_v * pull_t), maxf(10.0, s - 2.0))
				var leave_s := maxf(2.0, s - pull_len)
				if lane == from_lane and leave_s < from_s + 2.0:
					leave_s = from_s + 2.0
					pull_len = maxf(6.0, s - leave_s)
				var join_t := transition_time(off, MIN_JOIN_TIME)
				var join_len := maxf(14.0, 0.5 * join_v * join_t)
				var cont := _follow_lane_s(net, lane, s + join_len, half)
				if restricted and not _resumes(plan, lane, cont): continue
				return {
					"ok": true,
					"lane": lane,
					"leave_s": leave_s,
					"bay_s": s,
					"join_lane": int(cont.lane),
					"join_s": float(cont.s),
					"bay": bay,
					"offset": off,
					"kerb": kerb,
					"clear_of_lane": true,
					"pull_time": pull_t,
					"join_time": join_t,
					"pull_len": pull_len,
					"join_len": join_len,
					"point": point,
				}

	# Pass 2: Kerb-side lane edge fallback ONLY when allowed AND no traffic is behind on the lane.
	if allow_kerb:
		for cand in candidates:
			var lane: int = cand[1]
			var s0: float = cand[2]
			var lane_len := net.length(lane)
			var lane_w: float = net.lanes[lane].width
			var s := clampf(s0, maxf(half.y + 8.0, (from_s + 14.0) if lane == from_lane else 0.0), lane_len - half.y - 6.0)
			if s <= half.y + 4.0 or (lane == from_lane and s < from_s + 12.0):
				continue
			if has_traffic_behind(net, traffic, lane, s, 90.0):
				continue
			var off := kerb * maxf(0.0, lane_w * 0.5 - half.x - 0.1)
			var bay := pose_at_offset(net, lane, s, off)
			if not bay_clear(net, ground, traffic, bay, half, lane, s, false):
				continue
			var pull_t := transition_time(maxf(absf(off), 0.5), MIN_PULL_TIME)
			var pull_len := minf(maxf(14.0, 0.5 * entry_v * pull_t), maxf(8.0, s - 2.0))
			var leave_s := maxf(2.0, s - pull_len)
			var join_t := transition_time(maxf(absf(off), 0.5), MIN_JOIN_TIME)
			var join_len := maxf(12.0, 0.5 * join_v * join_t)
			var cont := _follow_lane_s(net, lane, s + join_len, half)
			if restricted and not _resumes(plan, lane, cont): continue
			return {
				"ok": true,
				"lane": lane,
				"leave_s": leave_s,
				"bay_s": s,
				"join_lane": int(cont.lane),
				"join_s": float(cont.s),
				"bay": bay,
				"offset": off,
				"kerb": kerb,
				"clear_of_lane": false,
				"pull_time": pull_t,
				"join_time": join_t,
				"pull_len": pull_len,
				"join_len": join_len,
				"point": point,
			}

	return {"ok": false, "reason": "no_shoulder"}


## Flat pose (Y=0) at longitudinal station `s` along `lane` shifted laterally by `offset` (+right, -left).
static func pose_at_offset(net: Network, lane: int, s: float, offset: float) -> Transform3D:
	var clamped_s := clampf(s, 0.0, net.length(lane))
	var p := net.point(lane, clamped_s)
	var w := net.way(lane, clamped_s)
	var flat_w := Vector3(w.x, 0.0, w.z)
	if flat_w.length_squared() < 1e-6:
		flat_w = Vector3.FORWARD
	else:
		flat_w = flat_w.normalized()
	var right := flat_w.cross(Vector3.UP).normalized()
	var pos := p + right * offset
	return Transform3D(Basis.looking_at(flat_w), Vector3(pos.x, 0.0, pos.z))


## Checks whether a candidate bay pose is clear of obstacles, water, steep slopes, parked cars, traffic, and (when clear_of_lane) all traffic lanes.
static func bay_clear(net: Network, ground, traffic, bay: Transform3D, half: Vector2, lane: int, bay_s: float, clear_of_lane: bool, except_v := {}) -> bool:
	var pad := half + Vector2(0.18, 0.40)
	if not ground.body_clear(bay, pad):
		return false
	if not _surface_safe(net, ground, bay, half, lane, bay_s):
		return false
	if clear_of_lane and _overlaps_any_lane(net, bay, half):
		return false
	if traffic != null:
		if not traffic.touched(bay, half + Vector2(0.25, 0.65), except_v).is_empty():
			return false
		var parked_list = traffic.get("parked")
		if parked_list is Array:
			for p in parked_list:
				if p is Dictionary and p.has("pose") and p.has("half"):
					if Contact.overlap(bay, p.pose, half + Vector2(0.25, 0.65), p.half).depth > 0.0:
						return false
	return true


## Verifies ground corners are finite, dry (not water), and within driveable cross-slope, grade, and step limits.
static func _surface_safe(net: Network, ground, bay: Transform3D, half: Vector2, lane: int, bay_s: float) -> bool:
	var road_p := net.point(lane, clampf(bay_s, 0.0, net.length(lane)))
	var road_y := road_p.y
	if ground.has_method("base"):
		var by: float = ground.base(road_p.x, road_p.z)
		if not is_nan(by):
			road_y = by
	var water_level = ground.get("water_level")
	if water_level == null:
		water_level = ground.get("sea_level")
	var has_water := water_level is float or water_level is int
	var w_lvl := float(water_level) if has_water else -INF

	var corners := [
		Vector3(-half.x, 0.0, -half.y), # front-left
		Vector3(half.x, 0.0, -half.y),  # front-right
		Vector3(-half.x, 0.0, half.y),  # rear-left
		Vector3(half.x, 0.0, half.y),   # rear-right
	]
	var ys := PackedFloat32Array()
	for c: Vector3 in corners:
		var pt: Vector3 = bay * c
		if ground.has_method("kind"):
			var k: int = ground.kind(pt.x, pt.z)
			if k == 4 or k == 3: # WET or HOUSE
				return false
		var y := NAN
		if ground.has_method("floor_at"):
			y = float(ground.floor_at(pt.x, pt.z))
			if is_nan(y):
				return false
		if is_nan(y) and ground.has_method("base"):
			y = float(ground.base(pt.x, pt.z))
		if is_nan(y) and ground.has_method("height_at"):
			y = float(ground.height_at(pt.x, pt.z))
		if is_nan(y):
			y = road_y
		if has_water and y <= w_lvl + 0.25:
			return false
		if absf(y - road_y) > MAX_HEIGHT_STEP + half.y * MAX_GRADE:
			return false
		ys.append(y)
	# Cross-slope (left vs right) and longitudinal grade (front vs rear).
	var left_y := (ys[0] + ys[2]) * 0.5
	var right_y := (ys[1] + ys[3]) * 0.5
	var front_y := (ys[0] + ys[1]) * 0.5
	var rear_y := (ys[2] + ys[3]) * 0.5
	if absf(right_y - left_y) / maxf(2.0 * half.x, 0.5) > MAX_CROSS_SLOPE:
		return false
	if absf(front_y - rear_y) / maxf(2.0 * half.y, 0.5) > MAX_GRADE:
		return false
	return true


## Verifies intermediate transition poses between the lane and bay are clear of walls/obstacles/water.
static func _corridor_clear(net: Network, ground, traffic, lane: int, bay_s: float, offset: float, half: Vector2) -> bool:
	var lane_len := net.length(lane)
	for frac in [0.45, 0.75]:
		for ds in [-6.0, 6.0]:
			var s := clampf(bay_s + ds * (1.0 - frac), 1.0, maxf(1.0, lane_len - 1.0))
			var mid := pose_at_offset(net, lane, s, offset * frac)
			if not ground.body_clear(mid, half):
				return false
			if traffic != null:
				var parked_list = traffic.get("parked")
				if parked_list is Array:
					for p in parked_list:
						if p is Dictionary and p.has("pose") and p.has("half"):
							if Contact.overlap(mid, p.pose, half + Vector2(0.1, 0.2), p.half).depth > 0.0:
								return false
	return true


## Returns true if the bay footprint overlaps any driving lane centerline corridor.
static func _overlaps_any_lane(net: Network, bay: Transform3D, half: Vector2) -> bool:
	for z in [-1.0, 0.0, 1.0]:
		var p := bay * Vector3(0.0, 0.0, z * half.y)
		for id in net.about(p, 10.0):
			if net.is_turn(id):
				continue
			var proj := net.project(id, p)
			if absf(proj.off) < net.lanes[id].width * 0.5 + half.x - 0.15 and proj.away < net.lanes[id].width * 0.5 + half.x + 1.5:
				return true
	return false


## Returns true if any moving traffic vehicle is approaching behind `s` on `lane` or its upstream feeders within `within_m`.
static func has_traffic_behind(net: Network, traffic, lane: int, s: float, within_m := 90.0, except_v := {}) -> bool:
	if traffic == null:
		return false
	for v in traffic.vehicles:
		if v.away or v.loose or is_same(v, except_v):
			continue
		if v.lane == lane and v.s < s and (s - v.s) < within_m:
			return true
		if s < within_m and net.lanes[v.lane].next.has(lane):
			var dist: float = (net.length(v.lane) - v.s) + s
			if dist < within_m:
				return true
	return false


## Returns true when the join lane has a safe gap for rejoining from `stop` over `join_time` seconds.
static func gap_clear(net: Network, traffic, stop: Dictionary, half: Vector2, except_v := {}) -> bool:
	if net == null or traffic == null or stop.is_empty():
		return true
	var lane: int = int(stop.lane)
	var bay_s: float = float(stop.bay_s)
	var join_lane: int = int(stop.get("join_lane", lane))
	var join_s: float = float(stop.get("join_s", bay_s + 14.0))
	var join_t: float = float(stop.get("join_time", MIN_JOIN_TIME))
	var join_len: float = float(stop.get("join_len", 14.0))
	var lane_len := net.length(lane)

	# Collect upstream lanes feeding into `lane` (up to 2 hops so short segments are covered).
	var upstream := {}
	for id in net.lanes.size():
		if net.lanes[id].next.has(lane):
			upstream[id] = net.length(id)
			for prev in net.lanes.size():
				if net.lanes[prev].next.has(id) and not upstream.has(prev):
					upstream[prev] = net.length(id) + net.length(prev)

	for v in traffic.vehicles:
		if v.away or is_same(v, except_v):
			continue
		if v.loose:
			var p: Vector3 = v.loose.pose.origin
			if p.distance_to(stop.bay.origin) < half.y * 2.0 + 10.0:
				return false
			continue
		var d_behind := INF
		var d_ahead := INF
		if v.lane == lane:
			if v.s <= bay_s + half.y:
				d_behind = bay_s - v.s - (half.y + v.kind.length * 0.5)
			else:
				d_ahead = v.s - bay_s - (half.y + v.kind.length * 0.5)
		elif v.lane == join_lane and join_lane != lane:
			var total_s: float = lane_len + float(v.s)
			if total_s <= bay_s + join_len + GAP_AHEAD:
				d_ahead = total_s - bay_s - (half.y + v.kind.length * 0.5)
		elif upstream.has(v.lane):
			var dist_to_lane_start: float = float(upstream[v.lane]) - v.s
			d_behind = dist_to_lane_start + bay_s - (half.y + v.kind.length * 0.5)
		else:
			continue

		if d_ahead < join_len + GAP_AHEAD:
			return false
		if d_behind < GAP_BACK:
			if d_behind < GAP_MIN_DIST:
				return false
			var v_approach := maxf(float(v.v), 2.0)
			var ttc := d_behind / v_approach
			if ttc < join_t + GAP_TIME_MARGIN:
				return false
	return true


## Resolves a station `s` that may extend past `lane` onto its continuing next lane.
static func _follow_lane_s(net: Network, lane: int, target_s: float, half: Vector2) -> Dictionary:
	var cur := lane
	var s := target_s
	for _hop in 4:
		var l := net.length(cur)
		if s <= l - half.y - 0.5:
			return {"lane": cur, "s": clampf(s, half.y, l - half.y - 0.5)}
		var nexts: PackedInt32Array = net.lanes[cur].next
		if nexts.is_empty():
			return {"lane": cur, "s": maxf(half.y, l - half.y - 0.5)}
		var best := -1
		for n in nexts:
			if not net.is_turn(n):
				best = n
				break
		if best < 0:
			best = nexts[0]
		s -= l
		cur = best
	return {"lane": cur, "s": clampf(s, half.y, maxf(half.y, net.length(cur) - half.y - 0.5))}


## Evaluates a raw point on `lane` (continuing onto `join_lane` if `s > length(lane)`).
static func _raw_point(net: Network, lane: int, join_lane: int, s: float) -> Vector3:
	var l := net.length(lane)
	if s > l and join_lane >= 0 and join_lane != lane:
		var p := net.point(join_lane, clampf(s - l, 0.0, net.length(join_lane)))
		return Vector3(p.x, 0.0, p.z)
	var p := net.point(lane, clampf(s, 0.0, l))
	return Vector3(p.x, 0.0, p.z)


## Builds a C2-continuous uniform cubic B-spline along `lane` (continuing onto `join_lane`) covering [s_from, s_to].
## Guarantees continuous position, tangent, and curvature (bounded lateral acceleration and jerk across polyline vertices).
static func build_spline(net: Network, lane: int, join_lane: int, s_from: float, s_to: float, step := 32.0) -> Dictionary:
	var span := maxf(8.0, s_to - s_from)
	var segs := maxi(1, roundi(span / step))
	var h := span / float(segs)
	var origin := _raw_point(net, lane, join_lane, s_from)
	var pts := PackedVector3Array()
	# Store control points relative to `origin` to preserve full float32 precision far from world (0, 0).
	for i in range(-1, segs + 3):
		pts.append(_raw_point(net, lane, join_lane, s_from + float(i) * h) - origin)
	return {"lane": lane, "join_lane": join_lane, "s_from": s_from, "s_to": s_to, "h": h, "segs": segs, "origin": origin, "pts": pts}


## Samples a C2-smooth point, tangent, and right normal from `spline` at station `s` with lateral `offset`.
static func sample_spline(net: Network, spline: Dictionary, s: float, offset: float) -> Dictionary:
	var pts: PackedVector3Array = spline.pts
	var segs: int = int(spline.segs)
	var h: float = float(spline.h)
	var origin: Vector3 = spline.origin
	var f := clampf((s - float(spline.s_from)) / maxf(h, 1e-4), 0.0, float(segs))
	var i := clampi(int(floor(f)), 0, segs - 1)
	var t := f - float(i)
	var t2 := t * t
	var t3 := t2 * t
	var omt := 1.0 - t
	var p0 := pts[i]
	var p1 := pts[i + 1]
	var p2 := pts[i + 2]
	var p3 := pts[i + 3]
	var pos_local := (p0 * (omt * omt * omt) + p1 * (3.0 * t3 - 6.0 * t2 + 4.0) + p2 * (-3.0 * t3 + 3.0 * t2 + 3.0 * t + 1.0) + p3 * t3) / 6.0
	var tan_c := (p0 * (-omt * omt) + p1 * (3.0 * t2 - 4.0 * t) + p2 * (-3.0 * t2 + 2.0 * t + 1.0) + p3 * t2) * 0.5
	var flat_w := Vector3(tan_c.x, 0.0, tan_c.z)
	var lane: int = int(spline.lane)
	var join_lane: int = int(spline.join_lane)
	var l := net.length(lane)
	var use_lane := join_lane if (s > l and join_lane >= 0 and join_lane != lane) else lane
	var use_s := clampf(s - l, 0.0, net.length(join_lane)) if use_lane != lane else clampf(s, 0.0, l)
	if flat_w.length_squared() < 1e-6:
		var w := net.way(use_lane, use_s)
		flat_w = Vector3(w.x, 0.0, w.z)
	flat_w = flat_w.normalized() if flat_w.length_squared() > 1e-6 else Vector3.FORWARD
	var right := flat_w.cross(Vector3.UP).normalized()
	var local_at := Vector3(pos_local.x, 0.0, pos_local.z) + right * offset
	return {"pos": origin + local_at, "local": local_at, "way": flat_w, "right": right, "lane": use_lane, "s": use_s}


## Samples a point and tangent along `lane` (continuing onto `join_lane` if `s > length(lane)`).
static func sample_along(net: Network, lane: int, join_lane: int, s: float, offset: float) -> Dictionary:
	var sp := build_spline(net, lane, join_lane, s - 8.0, s + 8.0, 8.0)
	return sample_spline(net, sp, s, offset)


## Progressive-radius turnout search: tries tight radii first (`[18, 45, 90]` by default) and rejects
## bays whose horizontal distance from `point` exceeds `max_bay_distance + 4.0` so a roadside pull-in
## stays beside the intended stop instead of stopping far down the lane.
static func turnout_progressive(net: Network, ground, traffic, kind: Dictionary, half: Vector2, point: Vector3, opts := {}) -> Dictionary:
	if net == null or ground == null or not point.is_finite():
		return {"ok": false, "reason": "no_network"}
	var radii: Array = opts.get("radii", [18.0, 45.0, 90.0])
	var cap := float(opts.get("max_bay_distance", INF))
	var last := {"ok": false, "reason": "no_shoulder"}
	var tried_cap := false
	for r_val in radii:
		var r := float(r_val)
		if is_finite(cap):
			if r > cap and tried_cap:
				break
			r = minf(r, cap)
			if r >= cap - 1e-3:
				tried_cap = true
		var step_opts := opts.duplicate()
		step_opts["search_radius"] = r
		var found := turnout(net, ground, traffic, kind, half, point, step_opts)
		if not found.get("ok", false):
			last = found
			continue
		if is_finite(cap):
			var bay_p: Vector3 = found.bay.origin
			var flat_d := Vector2(bay_p.x - point.x, bay_p.z - point.z).length()
			if flat_d > cap + 4.0:
				last = {"ok": false, "reason": "too_far"}
				continue
		return found
	return last


## Walks incoming lanes backwards from `goal` by `dist_m` inside `own_rect`, rejecting any branch that
## exits `own_rect` (such as an opposite-direction lane centimetres closer to a centre-line marker).
## Returns `{at, way, route, s}` or `{}` when no complete interior approach exists.
static func approach_before(net: Network, own_rect: Rect2, goal: Vector3, dist_m: float) -> Dictionary:
	if net == null or not goal.is_finite() or dist_m < 0.0:
		return {}
	var choices := []
	for id in net.about(goal, 30.0):
		if net.is_turn(id):
			continue
		var on: Dictionary = net.project(id, goal)
		if on.away <= 30.0:
			choices.append({"lane": id, "s": on.s, "away": on.away})
	choices.sort_custom(func(a, b): return a.away < b.away)
	var prev_map := {}
	for id in net.lanes.size():
		for nxt in net.lanes[id].next:
			if not prev_map.has(nxt):
				prev_map[nxt] = []
			prev_map[nxt].append(id)
	for end: Dictionary in choices:
		var start := _approach_back(net, own_rect, int(end.lane), float(end.s), dist_m, prev_map)
		if not start.is_empty():
			return start
	return {}


static func _approach_back(net: Network, own_rect: Rect2, cur: int, s: float, want: float, prev_map: Dictionary) -> Dictionary:
	var left := want
	var inside_own := false
	var chain := [cur]
	var visited := {cur: true}
	var forks := []
	var rejected := false
	while left > 0.0:
		var step := minf(25.0, s)
		if step > 0.0:
			var next_s := s - step
			var p: Vector3 = net.point(cur, next_s)
			var now_in := own_rect.has_point(Vector2(p.x, p.z))
			if inside_own and not now_in:
				s = 0.0
				rejected = true
				continue
			if inside_own:
				if step >= left:
					s -= left
					left = 0.0
					break
				left -= step
			elif now_in:
				var outside := s
				for _i in 12:
					var mid := 0.5 * (next_s + outside)
					var at: Vector3 = net.point(cur, mid)
					if own_rect.has_point(Vector2(at.x, at.z)):
						next_s = mid
					else:
						outside = mid
				inside_own = true
			s = next_s
			continue
		var inc: Array = [] if rejected else prev_map.get(cur, [])
		rejected = false
		var cur_dir: Vector3 = net.way(cur, 0.0)
		var paths := []
		for incoming in inc:
			if visited.has(incoming) or net.lanes[incoming].kind == "service":
				continue
			var size: float = net.length(incoming)
			var way: Vector3 = net.way(incoming, size)
			var score := 0.12 * float(net.lanes[incoming].speed) + way.dot(cur_dir) + minf(size * 0.0002, 0.2)
			paths.append({"lane": incoming, "score": score, "chain": chain.size(), "inside": inside_own, "left": left})
		paths.sort_custom(func(a, b): return a.score < b.score)
		forks.append_array(paths)
		while not forks.is_empty() and visited.has(forks.back().lane):
			forks.pop_back()
		if forks.is_empty():
			return {}
		var branch: Dictionary = forks.pop_back()
		chain.resize(branch.chain)
		left = branch.left
		inside_own = branch.inside
		cur = branch.lane
		visited[cur] = true
		chain.append(cur)
		s = net.length(cur)
	chain.reverse()
	var pt: Vector3 = net.point(cur, s)
	if not own_rect.has_point(Vector2(pt.x, pt.z)):
		return {}
	var way: Vector3 = net.way(cur, s)
	return {"at": pt, "way": way, "route": PackedInt32Array(chain), "s": s}

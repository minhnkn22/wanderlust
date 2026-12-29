extends RefCounted
## The profiler starts on the lane heading out of this survey. The route marker
## is on the centre line, where the opposite lane can be centimetres nearer.
static func before(net, own_rect: Rect2, goal: Vector3, dist_m: float) -> Dictionary:
	var choices := []
	for id in net.about(goal, 30.0):
		if net.is_turn(id): continue
		var on: Dictionary = net.project(id, goal)
		if on.away <= 30.0:
			choices.append({"lane": id, "s": on.s, "away": on.away})
	choices.sort_custom(func(a, b): return a.away < b.away)
	# Build reverse adjacency (next -> incoming lanes).
	var prev_map := {}
	for id in net.lanes.size():
		for nxt in net.lanes[id].next:
			if not prev_map.has(nxt): prev_map[nxt] = []
			prev_map[nxt].append(id)
	for end: Dictionary in choices:
		var start := _back(net, own_rect, int(end.lane), float(end.s), dist_m, prev_map)
		if not start.is_empty(): return start
	return {}


## Following the incoming links from the opposite lane leads away from the
## survey. Accept only a complete approach on the inside of the boundary.
static func _back(net, own_rect: Rect2, cur: int, s: float, want: float, prev_map: Dictionary) -> Dictionary:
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
				# Reject a U-turn through a side road and try the next incoming path.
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
			if visited.has(incoming) or net.lanes[incoming].kind == "service": continue
			var size: float = net.length(incoming)
			var way: Vector3 = net.way(incoming, size)
			var score := 0.12 * float(net.lanes[incoming].speed) + way.dot(cur_dir) + minf(size * 0.0002, 0.2)
			paths.append({"lane": incoming, "score": score, "chain": chain.size(), "inside": inside_own, "left": left})
		paths.sort_custom(func(a, b): return a.score < b.score)
		forks.append_array(paths)
		while not forks.is_empty() and visited.has(forks.back().lane): forks.pop_back()
		if forks.is_empty(): return {}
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
	if not own_rect.has_point(Vector2(pt.x, pt.z)): return {}
	var way: Vector3 = net.way(cur, s)
	return {"at": pt, "way": way, "route": PackedInt32Array(chain), "s": s}

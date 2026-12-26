extends SceneTree
# The round of the buses: godot --headless --path game --script ../tools/buses.gd, after a new town or new stops.
# Reads data/stops.json, keeps the stops that a bus can reach from the first and leave again, and orders them into a short round by road. Writes data/buses.json with the lane and the metres on it, which place/life.gd checks against the point.

const Town := preload("res://addons/anka_world/streets/town.gd")
const Traffic := preload("res://addons/anka_world/streets/traffic.gd")
const FIRST := "Tòa nhà S2.09"
# Whatever is further than this from the first belongs to other lines.
const LEG := 3600.0
# No stop between two junctions close together, where a bus would close both.
const SHORT := 32.0


func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/life.json"))
	# As wide as the streets are. Where people park on them is decided after this, by tools/parking.gd.
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://data/town/parking.json"))
	var town := Town.new()
	town.open("res://data/town")
	var traffic := Traffic.new()
	var net = town.network()
	traffic.setup(net)
	var size: Array = data.models[data.bus.model]
	var kind: Dictionary = Traffic.kind({"length": size[0], "width": size[1], "axles": size[3], "as": "bus", "roads": data.bus.roads})
	var left := []
	for row in JSON.parse_string(FileAccess.get_file_as_string("res://data/stops.json")).stops:
		var at := Vector3(row.at[0], 0, row.at[1])
		var best := {}
		var least: float = data.bus.within
		for id in net.lanes.size():
			if net.is_turn(id) or not traffic.fits(id, kind) or net.length(id) < SHORT: continue
			var on: Dictionary = net.project(id, at)
			# A bus opens its doors to the pavement.
			var away: float = on.away + (8.0 if on.off * (1.0 if net.side == "right" else -1.0) < 0.0 else 0.0)
			if away < least:
				least = away
				best = {"lane": id, "s": snappedf(clampf(on.s, kind.length * 0.5 + 1.0, net.length(id) - kind.length * 0.5 - kind.gap - 1.2), 0.01)}
		if best.is_empty(): continue
		var p: Vector3 = net.point(best.lane, best.s)
		left.append({"name": row.name, "lane": best.lane, "s": best.s, "at": [snappedf(p.x, 0.1), snappedf(p.z, 0.1)]})
	# Metres by road from every stop to every other.
	var far := left.map(func(from): return _reach(net, from.lane, kind.width, left))
	var here: int = range(left.size()).filter(func(i): return left[i].name == FIRST)[0]
	var good := range(left.size()).filter(func(i): return i == here or (far[here][i] < INF and far[i][here] < INF and far[here][i] < LEG))
	# Put in one after the other where it costs least, then moved about while that shortens the round.
	var order := [here]
	for i in good:
		if i != here: _put(order, i, far)
	for again in 12:
		var was := _whole(order, far)
		for i in good:
			if i == here: continue
			order.erase(i)
			_put(order, i, far)
		if _whole(order, far) > was - 1.0: break
	var whole := _whole(order, far)
	var round_ := order.map(func(i): return left[i])
	for i in range(left.size() - 1, -1, -1):
		if order.has(i): left.remove_at(i)
	FileAccess.open("res://data/buses.json", FileAccess.WRITE).store_string(JSON.stringify({"about": "Written by tools/buses.gd. Stops of the map in an order of our own", "metres": roundi(whole), "stops": round_}, " ") + "\n")
	print("%d stops, %.1f km, left out: %s" % [round_.size(), whole / 1000.0, left.map(func(s): return s.name)])
	town.free()
	quit()


func _whole(order: Array, far: Array) -> float:
	var out := 0.0
	for i in order.size(): out += far[order[i]][order[(i + 1) % order.size()]]
	return out


func _put(order: Array, one: int, far: Array) -> void:
	var best := 1
	var least := INF
	for i in range(1, order.size() + 1):
		var before: int = order[i - 1]
		var after: int = order[i % order.size()]
		var more: float = far[before][one] + far[one][after] - (far[before][after] if before != after else 0.0)
		if more < least:
			least = more
			best = i
	order.insert(best, one)


func _reach(net, from: int, wide: float, stops: Array) -> Array:
	var cost := {from: 0.0}
	var open := [from]
	while open:
		var k := 0
		for i in open.size():
			if cost[open[i]] < cost[open[k]]: k = i
		var at: int = open.pop_at(k)
		for n in net.lanes[at].next:
			if not net.takes(n, wide, "bus"): continue
			var c: float = cost[at] + net.length(n)
			if c < cost.get(n, INF):
				if not open.has(n): open.append(n)
				cost[n] = c
	return stops.map(func(s): return cost.get(s.lane, INF) if s.lane != from else INF)

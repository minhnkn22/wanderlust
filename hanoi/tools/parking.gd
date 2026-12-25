extends SceneTree
# Beside which lanes people park on the road: godot --headless --path game --script ../tools/parking.gd, after a new town and after tools/buses.gd, whose streets stay as wide as they are. Writes data/town/parking.json, which streets/network.gd reads with the lanes.
# On a drone photograph of San Hô 11, 12, 15 and 16 (research/parking.json) 31 of 34 cars stand on the same side of their street, the one to the east-southeast.
# So does everybody here in a street of the kinds that data/life.json gives a share "road", if it has a lane each way and is 7 m wide. That it is this side everywhere else is a guess.

const Network := preload("res://addons/anka_world/streets/network.gd")
const SIDE := Vector3(0.85, 0, 0.52)


func _initialize() -> void:
	var out := "res://data/town/parking.json"
	if FileAccess.file_exists(out): DirAccess.remove_absolute(ProjectSettings.globalize_path(out))
	var said: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/life.json")).parked
	var net := Network.new()
	net.open("res://data/town")
	var roads := {}
	for id in net.lanes.size():
		if not net.is_turn(id): roads[net.lanes[id].road] = roads.get(net.lanes[id].road, []) + [id]
	# A bus needs the whole lane.
	var stops: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/buses.json")).stops
	var wide: float = JSON.parse_string(FileAccess.get_file_as_string("res://data/life.json")).models.vinfast_vinbus[1]
	var kept := {}
	for i in stops.size():
		for id in net.route(int(stops[i].lane), int(stops[(i + 1) % stops.size()].lane), wide, "bus"):
			if not net.is_turn(id): kept[net.lanes[id].road] = true
	var beside := []
	for ids: Array in roads.values():
		var lane: Dictionary = net.lanes[ids[0]]
		if ids.size() != 2 or kept.has(lane.road) or said.ways.get(lane.kind, {}).get("road", 0.0) <= 0.0 or lane.width < 3.4: continue
		var best := -INF
		var there := -1
		for id in ids:
			var kerb: Vector3 = net.way(id, net.length(id) * 0.5).cross(Vector3.UP) * (1.0 if net.side == "right" else -1.0)
			if kerb.dot(SIDE) > best:
				best = kerb.dot(SIDE)
				there = id
		beside.append(there)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/town/network.json"))
	var many := Network.give_way(data, PackedInt32Array(beside), said.strip)
	FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"about": "Written by tools/parking.gd", "strip": said.strip, "lanes": beside}) + "\n")
	print("%d streets with cars along one kerb, %d too short for it, %d with a bus" % [many, beside.size() - many, kept.size()])
	quit()

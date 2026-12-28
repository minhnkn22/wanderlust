extends SceneTree
## Validates every candidate stop in --in against the real 15 Highway 1 stretches
## using Parking.turnout() on the actual stretch Network + Land footing.
## Writes dropped stops with reasons to --dropped.

const Heights := preload("res://addons/anka_world/landscape/heights.gd")
const Land := preload("res://addons/anka_world/landscape/land.gd")
const Town := preload("res://addons/anka_world/streets/town.gd")
const Network := preload("res://addons/anka_world/streets/network.gd")
const Traffic := preload("res://addons/anka_world/streets/traffic.gd")
const Driver := preload("res://addons/anka_world/streets/driver.gd")
const Parking := preload("res://addons/anka_world/streets/parking.gd")
const Footing := preload("res://addons/anka_world/streets/footing.gd")

func _initialize() -> void:
	run.call_deferred()


func _arg(flag: String, fallback := "") -> String:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == flag and i + 1 < args.size():
			return args[i + 1]
	return fallback


func run() -> void:
	var in_path := _arg("--in", "/tmp/services_candidates.json")
	var out_dropped := _arg("--dropped", "")
	var sdir := _arg("--stretches", OS.get_environment("HOME").path_join("wanderlust/places/bixby/game/data/stretches"))
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(in_path))
	if not parsed is Dictionary or not parsed.get("stops") is Array:
		push_error("Cannot read candidates: " + in_path)
		quit(1)
		return
	var by_stretch := {}
	for s in parsed.stops:
		var sid := str(s.stretch)
		if not by_stretch.has(sid): by_stretch[sid] = []
		by_stretch[sid].append(s)

	var kind := {"as": "car", "width": 1.92, "length": 4.75}
	var half := Vector2(1.06, 2.48)
	var kept := []
	var dropped := []

	for sid in by_stretch.keys():
		var dir := sdir.path_join(sid)
		var town_data: Dictionary = Town.read(dir.path_join("town"))
		var net_json = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("town/network.json")))
		if town_data.is_empty() or not net_json is Dictionary:
			push_error("Missing stretch files for " + sid)
			continue
		var footing: Footing = town_data.footing
		var heights: Heights = town_data.land.heights
		var net := Network.new()
		net.setup(net_json)
		var traffic := Traffic.new()
		traffic.setup(net, 11)
		traffic.ground = footing

		for s in by_stretch[sid]:
			var sx := float(s.at[0])
			var sz := float(s.at[1])
			var sy: float = heights.height_at(sx, sz)
			var pt := Vector3(sx, sy if is_finite(sy) else 0.0, sz)
			# Test pull-up access with Parking.turnout() (same search_radius=160 m used by story.gd).
			var res := Parking.turnout(net, footing, traffic, kind, half, pt, {"search_radius": 160.0})
			var ok_pull := bool(res.get("ok", false))
			# Measure distance to nearest drivable lane so backcountry trail sites off the road network are rejected cleanly.
			var best_lane_d := INF
			for lid in net.lanes.size():
				if net.is_turn(lid) or float(net.lanes[lid].width) < 2.4: continue
				var pr := net.project(lid, pt)
				var p3: Vector3 = pr.get("at", net.point(lid, float(pr.s)))
				var d := Vector2(p3.x - sx, p3.z - sz).length()
				if d < best_lane_d:
					best_lane_d = d
			var reason := ""
			if best_lane_d > 140.0:
				ok_pull = false
				reason = "off_road_%.0fm" % best_lane_d
			elif not ok_pull:
				reason = str(res.get("reason", "no_turnout"))
			if ok_pull:
				kept.append({"id": s.id, "stretch": sid, "services": s.services, "lane_dist_m": snapped(best_lane_d, 0.1), "clear_of_lane": bool(res.get("clear_of_lane", false))})
			else:
				dropped.append({"id": s.id, "name": s.name, "stretch": sid, "services": s.services, "at": s.at, "osm": s.osm, "lane_dist_m": snapped(best_lane_d, 0.1), "reason": reason})
		footing.release_memory()
		net.release_memory()

	print("VALIDATED: kept=%d dropped=%d" % [kept.size(), dropped.size()])
	for d in dropped:
		print("  DROP %-26s %-14s %-22s dist=%5.1fm reason=%s osm=%s" % [d.id, d.stretch, str(d.services), d.lane_dist_m, d.reason, str(d.osm)])
	if not out_dropped.is_empty():
		var f := FileAccess.open(out_dropped, FileAccess.WRITE)
		f.store_string(JSON.stringify({"kept_count": kept.size(), "dropped_count": dropped.size(), "dropped": dropped}, "  ") + "\n")
		f.close()
	quit(0)

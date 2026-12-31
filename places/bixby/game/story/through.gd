extends RefCounted
## Link California's surveyed towns and Big Sur with the state's road profiles.
## The same Atum Road and Ride own driving, walking, collisions and streaming.

const Road := preload("res://addons/anka_world/onward/road.gd")
const Profile := preload("res://addons/anka_world/onward/profile_road.gd")
const Roadside := preload("res://addons/anka_world/streets/roadside.gd")


static func catalogue(spec: Dictionary) -> Dictionary:
	var path := str(spec.road)
	if not FileAccess.file_exists(path): return {}
	var value = JSON.parse_string(FileAccess.get_file_as_string(path))
	return value if value is Dictionary else {}


static func local(spec: Dictionary, id: String) -> bool:
	var folder := str(spec.stretches)
	for row in catalogue(spec).get("segments", []):
		if row.id == id:
			return FileAccess.file_exists(folder.path_join(row.file)) and FileAccess.file_exists(folder.path_join(row.land))
	return false


static func make(spec: Dictionary, look: Dictionary) -> Road:
	if not spec.has("profile"): return Road.new()
	var road := Profile.new()
	var appearance: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(spec.profile))
	var index := catalogue(spec)
	for key in ["fronts", "aprons", "speed"]:
		if index.has(key): appearance[key] = index[key]
	appearance.merge(spec.get("options", {}), true)
	appearance.roadside = Roadside
	if not look.has("plants"): appearance.erase("growth")
	if not spec.get("ocean", true): look.erase("sea")
	road.options = appearance
	return road


var exits := {}
var ends := {}
var markers := {}
var _retry_at := 0


static func _point(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _read(path: String) -> Dictionary:
	var obj = JSON.parse_string(FileAccess.get_file_as_string(path))
	return obj if obj is Dictionary else {}


## Pick the most detailed installed survey. A network outage is never an
## indication that a registered stretch is absent.
func open(journey) -> void:
	if not journey.data.has("connections"): return
	var plan := _read(journey.data.connections)
	var register := _read(plan.registration)
	ends = register.ends
	var installed := {}
	for spec in journey.data.scenes.values():
		if not spec.has("road") or spec.has("profile"): continue
		var manifest := str(spec.stretches).path_join("manifest.json")
		if FileAccess.file_exists(manifest):
			installed.merge(_read(manifest))
		elif FileAccess.file_exists(spec.road):
			for row in JSON.parse_string(FileAccess.get_file_as_string(spec.road)):
				if not FileAccess.file_exists(str(spec.stretches).path_join(row.id + "/town/town.json")): break
				installed[row.id] = true
	for leg: String in ends:
		var spec: Dictionary = journey.scene_spec(leg)
		spec.start_at = ends[leg].start.at
		spec.start_stretch = ends[leg].start.stretch
	for pair: Array in plan.connections:
		for point in pair:
			if point.has("end"): point.merge(ends[point.scene][point.end])
		for i in 2:
			var here: Dictionary = pair[i].merged(pair[i].get("depart", {}), true)
			var there: Dictionary = pair[1-i]
			if there.has("requires") and not installed.has(there.requires): continue
			if here.has("unless") and installed.has(here.unless): continue
			if there.has("unless") and installed.has(there.unless): continue
			if here.has("requires") and not installed.has(here.requires): continue
			var step := 1 - 2*i
			exits.get_or_add(here.scene, []).append({"from":here, "to":there, "step":step})
	for cp: Dictionary in journey.checkpoints:
		if not register.marks.has(cp.id): continue
		var place: Dictionary = register.marks[cp.id]
		markers.get_or_add(place.scene, []).append(place)
		if cp.has("stretch"): continue
		cp.merge({"scene":place.scene, "stretch":place.stretch, "at":place.at,
			"station_m":place.station_m, "passage":true, "cut":false, "allow_cut":true}, true)
	journey.set_service_stops(journey.service_stops + register.services)


func find_exit(scene_id: String, sid: String, step: int) -> Dictionary:
	for exit: Dictionary in exits.get(scene_id, []):
		if exit.step == step and exit.from.get("stretch","") == sid: return exit
	return {}


func goal(scene_id: String, sid: String, step: int) -> Vector3:
	var exit := find_exit(scene_id, sid, step)
	if exit.is_empty(): return Vector3.INF
	var at := _point(exit.from.get("target", exit.from.at))
	return at


## A driver returning south crosses the same boundary in the other lane.
## Only leave once the nose is pointing out. Entering, stopping and walking
## around a lookout are never requests to change maps.
func crossing(scene_id: String, sid: String, pose: Transform3D, speed: float, preferred: int) -> Dictionary:
	if speed < .3 or Time.get_ticks_msec() < _retry_at: return {}
	for step: int in [preferred, -preferred]:
		var exit := find_exit(scene_id, sid, step)
		if exit.is_empty(): continue
		var point: Dictionary = exit.from
		var way := _point(point.forward) * step
		if -pose.basis.z.dot(way) < .38: continue
		var delta := pose.origin - _point(point.at)
		delta.y = 0.0
		if delta.length() > float(point.get("radius", 15.0)): continue
		return exit
	return {}


func delay() -> void:
	_retry_at = Time.get_ticks_msec() + 4000


func cue(scene_id: String, road: Road, position: Vector3, step: int, label: String) -> Dictionary:
	if not road is Profile or not road.here: return {}
	var here: float = road.station(position)
	for item: Dictionary in markers.get(scene_id, []):
		if step > 0 and item.station_m >= here:
			return {"name":item.name, "metres":item.station_m-here, "road":label, "instruction":""}
	var end: Dictionary = ends[scene_id]["end" if step > 0 else "start"]
	var gate := find_exit(scene_id, end.stretch, step)
	if gate.is_empty(): return {}
	return {"name":gate.to.get("label",label), "metres":absf(end.station_m-here), "road":label, "instruction":""}

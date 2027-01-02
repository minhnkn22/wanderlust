extends RefCounted
## Link California's surveyed towns and Big Sur with the state's road profiles.
## The same Atum Road and Ride own driving, walking, collisions and streaming.

const Road := preload("res://addons/anka_world/onward/road.gd")
const Profile := preload("res://addons/anka_world/onward/profile_road.gd")
const Later := preload("res://addons/anka_world/onward/later.gd")
const Corridor := preload("res://addons/anka_world/onward/corridor.gd")
const Fixture := preload("res://addons/anka_world/props/fixture.gd")
const HighwayEdge := preload("res://story/places/highway_edge.gd")
const RoadLighting := preload("res://story/places/road_lighting.gd")
const Worn := preload("res://addons/anka_world/landscape/worn.gd")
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


func make(spec: Dictionary, look: Dictionary) -> Road:
	if not spec.has("profile"):
		var plain := Road.new()
		if spec.has("landmarks"):
			var plain_sites: Array[Script] = []
			for site: String in spec.landmarks: plain_sites.append(load(site))
			plain.came.connect(_stand.bind(plain_sites))
		return plain
	var road := Profile.new()
	var appearance: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(spec.profile))
	var index := catalogue(spec)
	for key in ["fronts", "aprons", "speed"]:
		if index.has(key): appearance[key] = index[key]
	appearance.merge(spec.get("options", {}), true)
	if spec.has("landmarks"):
		look.parking = _parking
		var sites: Array[Script] = []
		for site: String in spec.landmarks: sites.append(load(site))
		road.came.connect(_stand.bind(sites))
	if spec.has("charging_post"):
		appearance.aprons = aprons
		road.came.connect(_put_posts.bind(str(spec.charging_post)))
	var wear: Dictionary = appearance.get("wear", {})
	if wear.has("sheet"):
		var survey := Worn.new()
		if survey.open(wear.sheet):
			look.road_wear = survey
			look.wear_strength = wear.get("strength", 1.)
			look.wear_start = spec.get("wear_start", 0.)
	# Here the asphalt goes on beyond the line as a paved shoulder, so little dust reaches it.
	if look.has("road_age"): look.road_age = look.road_age.merged({"marks": Vector4(0.75, 0.7, 0.3, 0.2)}, true)
	if look.has("ground"):
		look.ground = look.ground.merged(appearance.get("ground", {}), true)
	appearance.roadside = Roadside
	if appearance.has("lighting"):
		road.came.connect(RoadLighting.add_to.bind(appearance.lighting))
	if spec.has("canopy") and look.has("plants"):
		var path := str(spec.canopy)
		appearance.growth = _read(path.path_join("cover.json"))
		if appearance.has("canopy_yards"): appearance.growth.yards = appearance.canopy_yards
		look.plants = look.plants.merged({"folder":path}, true)
	if not look.has("plants"): appearance.erase("growth")
	if not spec.get("ocean", true): look.erase("sea")
	if look.has("plants") and spec.get("verge", true) and look.has("scans"):
		var settings := {"gravel":look.scans.picture("gravel_road","diff"),
			"verge":{"tone":[.78,1.08,1.25]}, "grass":{"thick":2.4, "reach":85.}}
		road.came.connect(HighwayEdge.dress.bind(settings, appearance.get("markers",{})))
	road.options = appearance
	return road


var aprons := {}
var exits := {}
var detour_exits := {}
var ends := {}
var markers := {}
var _parking := []
# Which exit there is, and whether a car is going through it.
var _corridor := Corridor.new()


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
	_parking = journey.data.get("traffic",[])
	ends = register.ends
	aprons = register.aprons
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
			# In a town the streets go on beside the way out.
			if here.has("max_speed") and not here.has("target") and not here.has("beyond"): here.beyond = 0.0
			var step := 1 - 2*i
			var edge := {"from":here, "to":there, "step":step}
			if here.has("detour"):
				detour_exits.get_or_add(here.scene, []).append(edge)
			else:
				exits.get_or_add(here.scene, []).append(edge)
	for cp: Dictionary in journey.checkpoints:
		if not register.marks.has(cp.id): continue
		var place: Dictionary = register.marks[cp.id]
		markers.get_or_add(place.scene, []).append(place)
		var detailed: Dictionary = plan.get("detailed_marks", {}).get(cp.id,{})
		if not detailed.is_empty() and installed.has(detailed.stretch):
			cp.merge(detailed, true)
			# Standalone entry uses the first landmark on the installed road.
			var target: Dictionary = journey.scene_spec(detailed.scene)
			target.start_stretch = detailed.stretch
			target.start_at = detailed.at
		if cp.has("stretch"): continue
		var stop_def: Dictionary = journey.line.stop_by_id(str(cp.id))
		var is_passage := stop_def.is_empty() or not bool(stop_def.get("playable", true))
		cp.merge({"scene":place.scene, "stretch":place.stretch, "at":place.at,
			"station_m":place.station_m, "passage":is_passage, "cut":false, "allow_cut":true}, true)
	journey.set_service_stops(journey.service_stops + register.services)
	_corridor.exits = exits


## The same landmark can be approached from either direction or loaded
## from a save. Its section owns the geometry and the matching contact.
static func _stand(part: Node3D, sites: Array[Script]) -> void:
	var road = part.get_parent()
	for site in sites:
		if not site.stands_on(part): continue
		var landmark: Node3D = site.new()
		if landmark.setup(part) and road.here == part: landmark.all()


## Service stops share the geometry used by the map, the road and parking.
func _put_posts(part, folder: String) -> void:
	if not aprons.has(part.id) or not aprons[part.id].has("posts"): return
	var lot: Dictionary = aprons[part.id]
	var facing := Vector3(lot.out[0],0,lot.out[1]).normalized()
	var boxes := []
	for xy: Array in lot.posts:
		var post := Fixture.new()
		part.add_child(post)
		post.open(folder, {"without":["mark"],"reach":180.})
		var y: float = part.scene.height_at(xy[0],xy[1])
		post.transform = Transform3D(Basis.looking_at(facing), Vector3(xy[0],y+.02,xy[1]))
		post.add_to_group("coastal_lights")
		var solid: Array = post.sheet.solid
		var low := _point(solid[0])
		var high := _point(solid[1])
		boxes.append({"at":post.transform*((low+high)*.5), "size":high-low, "rotation":post.rotation.y})
	part.town.footing.add_boxes(boxes)


func find_exit(scene_id: String, sid: String, step: int) -> Dictionary: return _corridor.find_exit(scene_id, sid, step)


## What will be needed further along the road from stretch `sid` of a scene on, the nearest first, over the scene's end into the next: for later.keep_ahead().
## `count` surveyed stretches of 3.5 km, and a detailed one, which is ten times as much to fetch, for ten of them. `mounted` is the road that is there, and
## `surfaces` tells the pictures of the ground that a scene needs before it opens.
func ahead(journey, scene_id: String, sid: String, step: int, count: int, mounted = null, surfaces := Callable()) -> PackedStringArray:
	var out := PackedStringArray()
	var scenes := {}
	while not scenes.has(scene_id):
		scenes[scene_id] = true
		var spec: Dictionary = journey.scene_spec(scene_id)
		if scenes.size() > 1:
			for at: String in spec.get("parcels", []):
				if not Later.whole(at, "body.glb.bin" if at.begins_with("res://assets/cars/") else ""): out.append(at + ".pck")
			if surfaces.is_valid() and spec.has("road"):
				for at: String in surfaces.call(spec): if not out.has(at): out.append(at)
		var exit := {}
		if not spec.has("road"):
			for row: Dictionary in exits.get(scene_id, []):
				if row.step == step: exit = row
		else:
			var rows := _rows(spec)
			var way := int(spec.get("way", -1)) * step
			var i := rows.find_custom(func(row): return row.id == sid)
			while i >= 0 and i < rows.size() and count > 0:
				if scenes.size() > 1 or mounted == null or not mounted.stretches.has(rows[i].id): out.append_array(rows[i].paths)
				count -= 1 if spec.has("profile") else 10
				exit = find_exit(scene_id, rows[i].id, step)
				if not exit.is_empty(): break
				i += way
		if exit.is_empty() or count <= 0: break
		scene_id = exit.to.scene
		sid = str(exit.to.get("stretch", ""))
	return out


var _known := {}


func _rows(spec: Dictionary) -> Array:
	var folder := str(spec.stretches)
	if _known.has(folder): return _known[folder]
	# The list of a road further on travels with its scene. Until then nobody knows its stretches, and that is not kept.
	if not FileAccess.file_exists(str(spec.road)): return []
	var rows := []
	if spec.has("profile"):
		for row: Dictionary in catalogue(spec).get("segments", []):
			var paths := PackedStringArray()
			for key in ["file", "land", "photo"]: if row.has(key): paths.append(folder.path_join(row[key]))
			rows.append({"id": row.id, "paths": paths})
	else:
		var files := _read(folder.path_join("manifest.json")) if FileAccess.file_exists(folder.path_join("manifest.json")) else {}
		for row: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(str(spec.road))):
			var paths := PackedStringArray()
			for rel in Road.needed(files.get(row.id, [])): paths.append(folder.path_join(row.id).path_join(rel))
			rows.append({"id": row.id, "paths": paths})
	_known[folder] = rows
	return rows


func find_detour_exit(scene_id: String, sid: String, active_stop_id: String) -> Dictionary:
	if active_stop_id == "":
		return {}
	for edge: Dictionary in detour_exits.get(scene_id, []):
		if str(edge.from.get("detour", "")) == active_stop_id and str(edge.from.get("stretch", "")) == sid:
			return edge
	return {}


func detour_goal(scene_id: String, sid: String, active_stop_id: String) -> Vector3:
	var edge := find_detour_exit(scene_id, sid, active_stop_id)
	if edge.is_empty():
		return Vector3.INF
	return _point(edge.from.get("target", edge.from.get("at", [INF, INF, INF])))


func detour_crossing(scene_id: String, sid: String, pose: Transform3D, speed: float, active_stop_id: String) -> Dictionary:
	var edge := find_detour_exit(scene_id, sid, active_stop_id)
	if edge.is_empty():
		return {}
	var point: Dictionary = edge.from
	var way := _point(point.get("forward", [0, 0, -1])).normalized()
	if (-pose.basis.z).dot(way) < 0.2:
		return {}
	var delta := pose.origin - _point(point.at)
	delta.y = 0.0
	if delta.length() <= float(point.get("radius", 22.0)) and speed >= 0.3:
		return edge
	return {}


func goal(scene_id: String, sid: String, step: int) -> Vector3: return _corridor.goal(scene_id, sid, step)


## A driver returning south crosses the same boundary in the other lane. Entering, stopping and walking around a lookout are never requests to change maps.
func crossing(scene_id: String, sid: String, pose: Transform3D, speed: float, preferred: int) -> Dictionary:
	return _corridor.crossing(scene_id, sid, pose, speed, preferred)


func delay() -> void: _corridor.delay()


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

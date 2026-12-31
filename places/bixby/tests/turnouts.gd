extends SceneTree
## Check the driven shoulder rather than accepting a pin in the guide.
const Through := preload("res://story/through.gd")
const Journey := preload("res://journey.gd")
const Fixture := preload("res://addons/anka_world/props/fixture.gd")
var good := true
var stops := 0
var posts := 0


func check(ok: bool, why: String) -> void:
	if ok: return
	good = false
	push_error(why)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var trip := Journey.new()
	check(trip.open("res://data/journey.json"), "load trip")
	var route := Through.new()
	route.open(trip)
	for section: String in trip.data.scenes:
		var spec := trip.scene_spec(section)
		if not spec.has("charging_post"): continue
		var road := route.make(spec,{})
		root.add_child(road)
		road.fetch = 0.0
		check(road.open(spec.road, spec.stretches), "open " + section)
		for row: Dictionary in road.list:
			var services := trip.services_in_stretch(row.id)
			if services.is_empty(): continue
			check(road.start(row.id, Vector3.ZERO, 0.0), "start " + row.id)
			var part = road.here
			if not part: break
			for service: Dictionary in services:
				stops += 1
				var x: float = service.at[0]
				var z: float = service.at[1]
				var y: float = part.scene.height_at(x,z)
				check(is_finite(y) and part.scene.kind_at(x,z) == "lot", "get off the road at " + service.id)
				check(trip.nearest_service(row.id,Vector3(x,y,z)).get("id") == service.id, "use " + service.id)
				var lane: Transform3D = road.pose_at(service.station_m)
				check(road.clear(lane, Vector2(1.01,2.44)), "lane clearance " + service.id)
				var count := 0
				for child in part.get_children():
					if not child is Fixture: continue
					count += 1
					posts += 1
					var at: Vector3 = child.position
					check(absf(at.y - part.scene.height_at(at.x,at.z)) < .025, "floating post")
					check(part.scene.kind_at(at.x,at.z) == "lot", "post outside paved area: " + service.id)
					check(not part.town.footing.body_clear(child.transform,Vector2(.5,.7)), "post is not solid")
					check(at.distance_to(lane.origin) > 8., "post in traffic")
				check(count == (4 if "charge" in service.services else 0), "wrong fixtures for " + service.id)
			road.occupy([])
		road.free()
	check(stops == 12 and posts == 36, "missing rest sites: %d %d" % [stops,posts])
	if good: print("TURNOUTS OK ",stops," stops, ",posts," posts")
	quit(0 if good else 1)

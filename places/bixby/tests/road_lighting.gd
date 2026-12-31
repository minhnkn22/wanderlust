extends SceneTree
const Trip := preload("res://journey.gd")
const Through := preload("res://story/through.gd")
const Edge := preload("res://story/places/highway_edge.gd")

var failed := 0
var lamps := 0
var reflectors := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		push_error("Road lighting: " + message)


func _initialize() -> void:
	start.call_deferred()


func start() -> void:
	var trip := Trip.new()
	check(trip.open("res://data/journey.json"), "trip")
	var route := Through.new()
	route.open(trip)
	for leg in ["city","south","north"]:
		var spec := trip.scene_spec(leg)
		var look := {}
		var road := route.make(spec,look)
		road.look = look
		road.fetch = 0.
		root.add_child(road)
		check(road.open(spec.road,spec.stretches), "road " + leg)
		var count := lamps
		for index in ([0,2,3] if leg == "city" else [0,4,11] if leg == "south" else [0,3,10]):
			var entry: Dictionary = road.list[index]
			check(road.start(entry.id, Vector3.ZERO, 0.),entry.id)
			var part = road.here
			var lights = part.get_node_or_null("StreetLights")
			if lights:
				lamps += lights.rows.size()
				lights.light(1.)
				lights._beam.update(lights.rows[0].origin)
				check(lights._beam.visible, "night lights")
				check(lights._beam._lights.size() <= 5 and lights._beam._lights[0].visible,"bounded nearest lights")
				for at: Transform3D in lights.rows:
					var x := at.origin.x
					var z := at.origin.z
					check(not is_finite(part.scene.road_height(x,z)), "pole in the lane")
					check(absf(at.origin.y - part.scene.terrain_height(x,z)) < .03,"ungrounded pole")
					check(not part.town.footing.room(at.origin),"pass through the pole")
				lights.light(0.)
				check(not lights._beam.visible,"lamp lit in full sun")
			if spec.get("verge", true):
				Edge.dress(part,{},road.options.markers)
				var rim = part.get_node("Shoulder")
				for i in 2000:
					if not rim.is_processing(): break
					rim._process(1./60.)
				check(not rim.is_processing(),"verge did not settle")
				reflectors += rim.laid.posts
				for i in range(0,rim._reflectors.size(),4):
					var p := Vector3(rim._reflectors[i],rim._reflectors[i+1],rim._reflectors[i+2])
					check(not is_finite(part.scene.road_height(p.x,p.z)), "reflector in traffic")
			road.occupy([])
			await process_frame
		if leg == "city": check(lamps-count>35,"dark city")
		road.free()
	check(reflectors>50, "no rural markers")
	await process_frame
	print(lamps," lamps and ",reflectors," reflectors")
	if not failed: print("ROAD LIGHTING OK")
	quit(1 if failed else 0)

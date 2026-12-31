extends SceneTree
## Is the air right for its place and hour, without a jump in time, place or height, and without asking for more than the sun already does?
const Air := preload("res://story/pacific_light.gd")
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
var ok := true
var count := 0


func check(value: bool, what: String) -> void:
	count += 1
	if value: return
	ok = false
	push_error("PACIFIC LIGHT FAIL " + what)


func _initialize() -> void: test.call_deferred()


func read_json(path: String): return JSON.parse_string(FileAccess.get_file_as_string(path))


func test() -> void:
	var air := Air.new()
	var data: Dictionary = Air.load_data()
	check(air.read(data), "The data opens")
	if not ok:
		quit(1)
		return
	places(air)
	hours(air)
	joins(air)
	other_coasts(data)
	cost(air)
	air.free()
	if ok: print("PACIFIC LIGHT OK %d checks" % count)
	quit(0 if ok else 1)


func places(air: Node3D) -> void:
	# [where, inland to the east, to the south, on land]: 1, -1, or 0 for either.
	for row in [["Santa Monica", Vector2(34.02, -118.47), 1, 0, true], ["Malibu", Vector2(34.045, -118.75), 0, -1, true], ["Bixby", Vector2(36.3713, -121.9), 1, 0, true],
			["Gorda", Vector2(35.885, -121.442), 1, 0, true], ["Bush Street", Vector2(37.79, -122.41), 1, 0, true], ["off Big Sur", Vector2(36.2, -121.95), 1, 0, false], ["off Malibu", Vector2(33.95, -118.75), 0, -1, false]]:
		var shore: Vector4 = air.shore_at(row[1])
		check(absf(Vector2(shore.x, shore.y).length() - 1.0) < 1e-4, "%s: inland is a way" % row[0])
		check((row[2] == 0 or shore.x * row[2] > 0.3) and (row[3] == 0 or shore.y * row[3] > 0.3), "%s: inland is %s" % [row[0], shore])
		check((shore.z > 0.0) == row[4], "%s: %.0f m inland" % [row[0], shore.z])
	var here := Air.place({"box": [36.0, -122.0, 36.2, -121.8]}, Vector3(0, 9, -1111.32))
	check(here.distance_to(Vector2(36.11, -121.9)) < 1e-4, "North is up in a stretch: %s" % here)
	check(not Air.place({}).is_finite(), "A row without a place has none")
	check(absf(Air.day_of(20.0) - 141.0) < 3.0, "20 degrees is late in May: day %.0f" % Air.day_of(20.0))
	for path in ["res://data/story/sm/town.json", "res://data/story/sf_bush/town.json"]:
		check(Air.place(read_json(path)).is_finite(), path + " says where it is")


func hours(air: Node3D) -> void:
	for where in [Vector2(34.02, -118.47), Vector2(34.03, -118.75), Vector2(36.3713, -121.9), Vector2(35.883, -121.4526), Vector2(37.79, -122.41)]:
		var dawn: Dictionary = air.reading(where, 6.0, 40.0)
		var noon: Dictionary = air.reading(where, 13.0, 40.0)
		check(dawn.reach > 1000.0 and noon.reach < -1000.0, "It comes in by night and stands off by day at %s" % where)
		check(dawn.haze > noon.haze + 0.1 and noon.amount > 0.05, "Mornings are hazier and noon keeps a bank at %s" % where)
		check(dawn.top > dawn.base + 50.0 and dawn.top < 700.0, "A layer has a thickness at %s" % where)
		check(air.reading(where, 6.0, 900.0).haze < dawn.haze * 0.6, "It is clear above the layer at %s" % where)
		check(air.reading(where, 6.0, 40.0) == dawn, "The same again at %s" % where)
		check(air.reading(where, 6.0, 40.0, 1, -20.0).amount < dawn.amount * 0.7, "Winter has less of it at %s" % where)
		var last: Dictionary = air.reading(where, 23.98, 40.0)
		var most := {"amount": 0.0, "haze": 0.0, "overhead": 0.0, "high": 0.0, "base": 0.0, "top": 0.0, "reach": 0.0}
		for i in 1200:
			var one: Dictionary = air.reading(where, i * 0.02, 40.0)
			for key in most: most[key] = maxf(most[key], absf(one[key] - last[key]))
			last = one
		check(most.amount < 0.01 and most.haze < 0.01 and most.overhead < 0.05 and most.high < 0.02 and most.base < 3.0 and most.top < 3.0 and most.reach < 200.0, "A step of the clock is not seen at %s: %s" % [where, most])
	var tops := {}
	for day in range(1, 11): tops[roundi(air.reading(Vector2(36.3713, -121.9), 6.0, 40.0, day).top)] = true
	check(tops.size() > 5, "Days differ")


# One point in the ground of two stretches is one place, and the air on the whole road has no step.
func joins(air: Node3D) -> void:
	var road: Array = read_json("res://data/road.json")
	var last := {}
	for i in road.size():
		var row: Dictionary = road[i]
		var one: Dictionary = air.reading(Air.place(row), 8.0, 60.0)
		check(one.shore.z > -6000.0 and one.shore.z < 6000.0, "%s lies on the coast" % row.id)
		if i:
			var by := Vector3(row.at[0] - road[i - 1].at[0], 0, row.at[1] - road[i - 1].at[1]) * 0.5
			var apart := Air._metres(Air.place(road[i - 1], by), Air.place(row, -by)).length()
			check(apart < 25.0, "%s and %s agree within 25 m: %.1f" % [road[i - 1].id, row.id, apart])
			check(absf(one.top - last.top) < 15.0 and absf(one.haze - last.haze) < 0.03, "No step from %s to %s" % [road[i - 1].id, row.id])
		last = one


# Rows in another order, and an invented coast that faces east: data alone.
func other_coasts(data: Dictionary) -> void:
	var turned: Dictionary = data.duplicate(true)
	turned.stations.reverse()
	var a := Air.new()
	var b := Air.new()
	a.read(data)
	b.read(turned)
	check(a.reading(Vector2(35.5, -121.1), 9.0, 30.0) == b.reading(Vector2(35.5, -121.1), 9.0, 30.0), "The order of the rows means nothing")
	var other: Dictionary = data.duplicate(true)
	# The sea on the right hand: this one runs north along an east coast.
	other.coast = [[-28.4, 153.55], [-28.0, 153.43], [-27.6, 153.45]]
	other.stations = [data.stations[0].duplicate()]
	other.stations[0].at = [-28.0, 153.43]
	check(b.read(other), "One station is enough")
	var there: Vector4 = b.shore_at(Vector2(-28.0, 153.35))
	check(there.x < -0.8 and there.z > 4000.0, "West is inland there: %s" % there)
	check(not b.read({}) and not b.read({"version": 1, "coast": [[1, 2]], "stations": []}), "Nothing out of nothing")
	a.free()
	b.free()


# A drive through a day: as many tables of the sky as the sun alone asks for.
func cost(air: Node3D) -> void:
	var drawn := []
	for with_air in [false, true]:
		var rig := Rig.new()
		root.add_child(rig)
		rig.setup(Air.profile())
		var clock := Clock.new(36.37, 20.0)
		if with_air: air.rig = rig
		for i in 600:
			clock.hour = 5.0 + i * 0.02
			rig.sun_direction = clock.sun()
			if with_air: air.tell(Vector2(36.37 - i * 0.0008, -121.9 + i * 0.0007), clock.hour, 60.0 + 50.0 * sin(i * 0.3), 1, 20.0)
			rig.update_light()
			rig.update_sky()
			check(is_finite(rig.sun_energy) and rig.sun_access >= 0.44, "Light at %.2f" % clock.hour) if i % 50 == 0 else null
		drawn.append(rig.lut_updates)
		if with_air:
			# The hour held while a car climbs through the layer.
			var before: int = rig.lut_updates
			for i in 400:
				air.tell(Vector2(36.37, -121.9), 9.0, float(i), 1, 20.0)
				rig.update_sky()
			check(rig.lut_updates - before < 16, "A climb asks for %d tables" % (rig.lut_updates - before))
			var began := Time.get_ticks_usec()
			for i in 50: air.reading(Vector2(36.37, -121.9), 9.0, 40.0)
			print("one reading %.2f ms" % ((Time.get_ticks_usec() - began) / 50000.0))
			air.rig = null
		rig.queue_free()
	check(drawn[1] <= drawn[0] * 1.02, "Tables of the sky: %s" % [drawn])
	print("tables of the sky in 12 hours without and with the air: %s" % [drawn])

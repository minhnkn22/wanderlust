extends SceneTree
## What is fetched ahead, along the whole coast and back: every stretch of the road must be named before somebody gets there, over the end of each scene too.
##   godot --headless --path game --script ../tests/road_ahead.gd
const Through := preload("res://story/through.gd")
const Journey := preload("res://journey.gd")
const COUNT := 24
var good := true


func check(ok: bool, why: String) -> void:
	if ok: return
	good = false
	push_error(why)


func _initialize() -> void:
	var trip := Journey.new()
	check(trip.open("res://data/journey.json"), "load trip")
	var route := Through.new()
	route.open(trip)
	# A scene whose own list has not come yet: no stretches, no complaint, and asked again later.
	var later := {"stretches": "res://data/nowhere", "road": "res://data/nowhere/road.json"}
	check(route._rows(later).is_empty() and not route._known.has(later.stretches), "A road that has not come yet")
	# A page lists the files of the detailed stretches. Here they lie in folders.
	var spec: Dictionary = trip.scene_spec("big_sur")
	for row: Dictionary in route._rows(spec): row.paths = PackedStringArray([str(spec.stretches).path_join(row.id).path_join("town/town.json")])
	var steps := 0
	var seen := {}
	for way in [1, -1]:
		var scene := "sm" if way > 0 else "north"
		var sid := "" if way > 0 else str(route._rows(trip.scene_spec("north"))[-1].id)
		while true:
			steps += 1
			seen[scene] = true
			var said: PackedStringArray = route.ahead(trip, scene, sid, way, COUNT)
			check(said.size() < 300, "%s %s: %d files" % [scene, sid, said.size()])
			var unique := {}
			for path in said: unique[path] = true
			check(unique.size() == said.size(), "%s %s names a file twice" % [scene, sid])
			# The next one, by the lists that the drive itself goes by.
			var exit := {}
			var rows := []
			if sid == "":
				for row: Dictionary in route.exits[scene]: if row.step == way: exit = row
			else:
				exit = route.find_exit(scene, sid, way)
				rows = route._rows(trip.scene_spec(scene))
			if not exit.is_empty():
				scene = exit.to.scene
				sid = str(exit.to.get("stretch", ""))
			else:
				var i: int = rows.find_custom(func(row): return row.id == sid) + int(trip.scene_spec(scene).get("way", -1)) * way
				if i < 0 or i >= rows.size(): break
				sid = rows[i].id
			if sid == "" or scene in ["sf", "city", "sf_bush"]: break
			for path in route._rows(trip.scene_spec(scene)).filter(func(row): return row.id == sid)[0].paths:
				check(said.has(path), "%s %s is not fetched before somebody gets there" % [scene, sid])
			if steps > 1000: break
	check(seen.has("south") and seen.has("big_sur") and seen.has("north") and steps > 350, "the whole coast: %s in %d steps" % [seen.keys(), steps])
	if good: print("ROAD AHEAD OK %d stretches both ways" % steps)
	quit(0 if good else 1)

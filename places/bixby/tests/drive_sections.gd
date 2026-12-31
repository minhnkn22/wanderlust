extends SceneTree
## Load each approach through ProfileRoad from disk, then from a deferred byte queue.
const Road := preload("res://addons/anka_world/onward/profile_road.gd")
const Later := preload("res://addons/anka_world/onward/later.gd")
const Traffic := preload("res://addons/anka_world/streets/traffic.gd")
const Driver := preload("res://addons/anka_world/streets/driver.gd")

class Packets extends Later:
	var source: String
	var count := 0

	func ask(path: String, then: Callable, _away := 0.0) -> void:
		count += 1
		then.call_deferred(FileAccess.get_file_as_bytes(source.path_join(path.get_file())))


var poses := 0
var failed := false


func check(ok: bool, why: String) -> void:
	if not ok and not failed:
		failed = true
		push_error(why)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var legs := OS.get_cmdline_user_args()
	if legs.is_empty(): legs = PackedStringArray(["south","central","north","city"])
	for leg in legs:
		for step in [1, -1]:
			await traverse("res://data/through/" + leg, step)
			if failed: break
		if failed: break
	print("Car poses checked ", poses, ", passed ", not failed)
	if not failed: print("DRIVE SECTIONS OK")
	quit(1 if failed else 0)


func traverse(folder: String, step: int) -> void:
	var road := Road.new()
	var path := folder.path_join("index.json")
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var growth := {"kinds":["trees"], "cover":{}}
	for letter in ["W","T","C","G"]:
		growth.cover[letter] = {"kind":"trees","height":[6.,10.],"breadth":[3.,5.]}
	road.options = JSON.parse_string(FileAccess.get_file_as_string("res://data/through/appearance.json"))
	road.options.growth = growth
	road.options.budget_usec = 16000
	if book.has("fronts"): road.options.fronts = book.fronts
	if book.has("aprons"): road.options.aprons = book.aprons
	if book.has("story_stations_m"): road.options.speed = 10.0
	var queue := Packets.new()
	queue.source = folder
	if step < 0: road.later = queue
	root.add_child(road)
	road.fetch = 0.
	check(road.open(path, folder if step > 0 else "res://unavailable"), "profile catalogue " + folder)
	var rows: Array = book.segments.duplicate()
	if step < 0: rows.reverse()
	for row: Dictionary in rows:
		if failed: break
		road.bring(row.id)
		for tick in 300:
			if road.ready_stretch(row.id) or road.failed_stretch(row.id): break
			await process_frame
		check(road.ready_stretch(row.id), "failed to load " + row.id)
		if failed: break
		var first: float = row.from_m if step > 0 else row.to_m
		var last: float = row.to_m if step > 0 else row.from_m
		if road.here == null:
			check(road.start(row.id,Vector3.ZERO,0.),"initial section")
		else:
			for gap in [-2., -1., -.1, .1, 1., 2.]:
				var seam := road.pose_at(first + gap,step)
				check(road.clear(seam,Vector2(1.01,2.44)), "blocked seam %s at %s" % [row.id,first+gap])
				poses += 1
			var across := road.pose_at(first + step * 3.,step)
			road.occupy([across.origin])
			check(road.cross(across.origin), "could not cross into " + row.id)
		check(road.here.id == row.id and road.stretches.size() <= 2, "stream ownership")
		var part = road.here
		var plants := {}
		for letter: String in part.scene.foliage:
			plants[letter] = part.scene.foliage[letter].size()
		print(row.id, " step ",step," blocks ",part.scene.blocks.size(),"/",row.buildings," plants ",plants)
		if book.has("story_stations_m"):
			check(part.scene.blocks.size() > .8*row.buildings, "missing buildings")
			check(part.scene.foliage.get("T",[]).size() + part.scene.foliage.get("W",[]).size() > 10, "no trees")
		var spawn := road.pose_at(first + step * 5.,step)
		if book.has("story_stations_m") and first == 0.: spawn = road.pose_at(book.story_stations_m.sf_fort,step)
		if book.has("story_stations_m") and first == book.distance_m: spawn = road.pose_at(book.story_stations_m.sf_bush,step)
		print("start ",spawn.origin," yaw ",spawn.basis.get_euler().y)
		var traffic := Traffic.new()
		traffic.setup(part.net)
		var player := Driver.new()
		player.setup(part.town.footing, traffic)
		player.place(spawn.origin,spawn.basis.get_euler().y)
		check(player.go(road.onward(step)), "no route through " + row.id)
		# Prove each independent through route with the real driver, including
		# the short left at Long and the full turn onto Bush. Keep the last
		# car length for an adjoining story or a change of origin.
		var reached := false
		var end := road.pose_at(last - step * 5.,step).origin
		end.y = 0.
		for tick in ceili(absf(last-first) * 6 + 300):
			player.step(1./30.)
			traffic.step(1./30., player.seen())
			if player.pose.origin.distance_to(end) < 1.:
				reached = true
				break
		check(reached, "driver stopped before " + str(last) + " at " + str(road.station(player.pose.origin)))
		player.release()
		for metre in range(3,ceili(absf(last-first)-3.)):
			var s := first + step*metre
			var pose := road.pose_at(s,step)
			check(road.clear(pose,Vector2(1.01,2.44)), "car obstacle at " + str(s))
			check(absf(road.station(pose.origin)-s) < .23, "wrong station at " + str(s))
			var height: float = part.scene.road_height(pose.origin.x,pose.origin.z,pose.origin.y)
			check(is_finite(height) and absf(height-pose.origin.y) < .01, "lost deck at " + str(s))
			if failed: break
			poses += 1
		road.occupy([road.pose_at(last-step,step).origin])
	if step < 0 and not failed: check(queue.count == 2*rows.size(), "streamed request count")
	road.free()
	queue.free()

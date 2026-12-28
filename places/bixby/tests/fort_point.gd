extends SceneTree
## An old street save, both entries on the T list, the real approach by car and a streamed road's lifetime.
const Later := preload("res://addons/anka_world/onward/later.gd")
const Town := preload("res://addons/anka_world/streets/town.gd")
var failed := 0


func check(good: bool, why: String) -> void:
	if not good:
		failed += 1
		push_error(why)


func _initialize() -> void: run.call_deferred()


func stop(scene, id: String) -> void:
	check(scene.start_at_stop(id), "Cannot return to " + id)
	while scene.hud.curtain.busy: await process_frame
	await process_frame


func run() -> void:
	var folder := OS.get_cache_dir().path_join("fort-point-%d" % OS.get_process_id())
	var scene: Node3D = load("res://story.tscn").instantiate()
	scene.saves = folder.path_join("story")
	root.add_child(scene)
	await process_frame
	scene.journey.skip_opening()
	for cp in scene.journey.checkpoints: scene.journey.preview_stamps[cp.id] = cp.id not in ["fort-point", "bush"]
	var old: Dictionary = scene.snapshot()
	old.journey.active_scene = "sf"
	old.at = Vector3(1.6, 0, -24)
	old.ride.pose = Transform3D(Basis.IDENTITY, Vector3(3.2, 0, -24))
	# The web manifest sets keep_raw for CPU images. A road can reuse GPU channels
	# but not the CPU buffers it released after making the first ground.
	scene._scans_loaded = {"grass_ground/diff": true, "clean_asphalt/diff": false}
	scene._scans_ready = true
	scene._restore(old)
	check(not scene._scans_ready and scene._scans_loaded.keys() == ["clean_asphalt/diff"], "Released channels still count as loaded on the next road")
	var entry := Vector3(410.5, 26.8, 398)
	check(scene.ride.near(scene.walker.body) and scene.walker.body.distance_to(entry) < 5, "A street save without a stretch must put both traveller and car at the new entry")
	check(scene.journey.cash_cents == old.journey.cash_cents and scene.journey.preview_stamps == old.journey.preview_stamps, "Migration changed the trip")
	await stop(scene, "san-francisco")
	var ride = scene.ride
	ride.enter()
	var to: Vector3 = scene._road_target()
	check(ride.go(to), "No route to the fort")
	var clear := true
	for i in 3000:
		if not ride.driver.driving_itself(): break
		ride.step(0.1)
		clear = clear and scene.town.footing.body_clear(ride.driver.pose, ride._half)
	check(clear and not ride.driver.driving_itself() and ride.car.position.distance_to(to) < 45, "The car cannot reach the fort clear of the walls")
	scene.walker.place(ride.leave())
	await process_frame
	check(scene.journey.preview_stamps.get("fort-point", false) and ride.near(scene.walker.body), "Cannot get out and earn the stop")
	scene._save_now()
	var saved: Dictionary = scene.keep.read("auto")
	var ground = scene.town.footing
	var wall := Vector3(-178.33, 5.0, -123.37)
	check(not ground.room(wall) and not ground.body_clear(Transform3D(Basis.IDENTITY, wall), ride._half), "Fort wall admits feet or wheels")
	for edge in [Vector3(-157, 5, -180), Vector3(410, 26, 420)]:
		check(not ground.room(edge) and not ground.body_clear(Transform3D(Basis.IDENTITY, edge), ride._half), "Sea or map edge admits feet or wheels")
	var sh = scene.extra_shells["sf/fort-point"].root
	var old_stretch_ref: WeakRef = weakref(scene.road.here)
	var gone := [weakref(sh), weakref(sh.bridge), weakref(sh.bounce[0]), weakref(sh.fort), weakref(scene.road), weakref(scene.road.look.finishes.road)]
	var parcel: String = scene.journey.scene_spec("sf").parcels[0]
	var backing := folder.path_join("test.pck")
	FileAccess.open(backing, FileAccess.WRITE).store_8(1)
	Later._packs[parcel] = {"": backing}
	# Finding 5: add a live vehicle on the road's network before leaving for Dewey St.
	# Leaving the road must NOT clear net.lanes before ride.carry_over() reads it,
	# AND must free the retiring road/stretch BEFORE the next town's _fill_town() loads sections.
	if scene.road.here.net and not scene.road.here.net.lanes.is_empty():
		ride.traffic.add({}, 0, minf(20.0, scene.road.here.net.length(0) * 0.5))
	var freed_before_fill := [false]
	var checked_fill := [false]
	var on_child := func(child: Node) -> void:
		if child is Town:
			child.came.connect(func(_id: String, _n: Node) -> void:
				if not checked_fill[0]:
					checked_fill[0] = true
					freed_before_fill[0] = old_stretch_ref.get_ref() == null)
	scene.child_entered_tree.connect(on_child)
	await stop(scene, "dewey")
	scene.child_entered_tree.disconnect(on_child)
	check(checked_fill[0] and freed_before_fill[0], "Finding 5: retiring road stretch must be freed BEFORE next town fills (checked=%s freed=%s)" % [checked_fill[0], freed_before_fill[0]])
	check(gone.all(func(ref): return ref.get_ref() == null), "Leaving the road retained nodes or materials")
	check(not FileAccess.file_exists(backing) and not Later.whole(parcel), "Left the road parcel in memory")
	Later._packs.erase(parcel)
	scene.journey.restore(saved.journey)
	scene._restoring_road = true
	await scene._restore_road_async(saved, "sf", saved.stretch, saved.at)
	check(scene.walker.body.distance_to(saved.at) < 0.1 and ride.near(scene.walker.body), "A save with a stretch lost its position")
	await stop(scene, "san-francisco")
	check(scene.walker.body.distance_to(entry) < 5, "Returning to the approach missed Long Avenue")
	await stop(scene, "fort-point")
	check(scene.walker.body.distance_to(to) < 3 and ride.car.position.distance_to(to) < 20, "Returning to the fort missed the sea wall, or left the car far off")
	print("SET DOWN ", scene.walker.body, " CAR ", ride.car.position)
	var bridge: Vector3 = Vector3(-279, 60, -500) - scene.walker.body
	check((Vector3.FORWARD.rotated(Vector3.UP, scene.yaw)).dot(Vector3(bridge.x, 0, bridge.z).normalized()) > 0.99 and scene.pitch > 0.0, "Set down on foot at the fort with the back to the bridge")
	check(scene.journey.cash_cents == saved.journey.cash_cents and absf(scene.journey.driven_metres - saved.journey.driven_metres) < 0.1, "Returning changed miles or money")
	scene.free()
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	if not failed: print("FORT POINT OK")
	quit(mini(1, failed))

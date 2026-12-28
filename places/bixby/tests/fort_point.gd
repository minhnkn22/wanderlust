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

	# Shared parcel across road -> town (5fb0c8aa): leaving Fort Point (sf) for Bush Street (sf_bush)
	# must drop sf-only parcel (sf_fort) while keeping shared parcel (defender_110).
	var sf_only := "res://data/story/sf_fort"
	var shared_car := "res://assets/cars/defender_110"
	var p_sf_only := folder.path_join("sf_only.pck")
	var p_shared := folder.path_join("shared_car.pck")
	FileAccess.open(p_sf_only, FileAccess.WRITE).store_8(1)
	FileAccess.open(p_shared, FileAccess.WRITE).store_8(1)
	Later._packs[sf_only] = {"": p_sf_only}
	Later._packs[shared_car] = {"": p_shared}
	var bush_spec: Dictionary = scene.journey.scene_spec("sf_bush")
	# Point D: if opening the next town fails, nothing is detached/unmounted, old place goes on whole, and player sees _no_way().
	var orig_bush_town: String = str(bush_spec.town)
	bush_spec["town"] = "res://data/story/missing_town_does_not_exist"
	scene._mount_scene("sf_bush")
	check(scene._mounted_scene == "sf" and scene.road != null and scene.extra_shells.has("sf/fort-point"), "Point D: failed town open must leave old road & extras whole (scene=%s road=%s)" % [scene._mounted_scene, scene.road != null])
	check(scene.hud._notice == scene._no_way(bush_spec), "Point D: failed town open must notify player with _no_way() (got '%s')" % scene.hud._notice)
	bush_spec["town"] = orig_bush_town
	# Now actually leave Fort Point for Bush Street and verify shared parcel stays while sf-only parcel drops.
	scene._mount_scene("sf_bush")
	check(scene._mounted_scene == "sf_bush", "Mounted Bush Street from Fort Point")
	check(not Later.whole(sf_only) and not FileAccess.file_exists(p_sf_only), "Shared-parcel test: sf-only parcel must be dropped")
	check(Later.whole(shared_car) and FileAccess.file_exists(p_shared), "Shared-parcel test: defender_110 parcel shared with Bush Street must stay mounted")
	Later._packs.erase(sf_only)
	Later._packs.erase(shared_car)

	# P1 a: staging a malformed road candidate (open() & ready_stretch() pass, candidate.start() fails)
	# must never trim the current town or occupied road stretch before the destination opens.
	var bad_road_dir := folder.path_join("bad_road")
	DirAccess.make_dir_recursive_absolute(bad_road_dir.path_join("stretches/broken/town"))
	var brf := FileAccess.open(bad_road_dir.path_join("road.json"), FileAccess.WRITE)
	brf.store_string(JSON.stringify([{"id": "broken", "at": [0, 0], "own": [-100, -100, 100, 100], "ends": []}]))
	brf.close()
	var btf := FileAccess.open(bad_road_dir.path_join("stretches/broken/town/town.json"), FileAccess.WRITE)
	btf.store_string(JSON.stringify({"version": 1, "kerb": 0.1, "cell": 1, "section": 32, "slope": {}, "sections": []}))
	btf.close()
	var bad_start_spec := {"label": "Malformed Road", "road": bad_road_dir.path_join("road.json"), "stretches": bad_road_dir.path_join("stretches"), "place": "res://data/place.json", "start_stretch": "broken"}
	# From town (sf_bush, road == null): town sections and shells must stay untouched if candidate.start() fails.
	var bush_shown_before: int = scene.town.shown.size()
	var bad_from_town: Dictionary = await scene._stage_road_candidate(bad_start_spec)
	check(not bad_from_town.get("ok", false) and str(bad_from_town.get("reason", "")) == "start", "P1 a town: malformed candidate must fail at start() (got %s)" % [bad_from_town])
	check(scene.town != null and scene.town.shown.size() == bush_shown_before and bush_shown_before > 0, "P1 a town: current town visuals were trimmed before candidate opened (%d -> %d)" % [bush_shown_before, scene.town.shown.size() if scene.town else -1])
	check(not scene.has_method("_trim_town_for_travel"), "P1 a town: story.gd must not trim the mounted town before candidate.start() succeeds")

	# Point A: cap across roads — Big Sur with 2 stretches resident -> Fort Point must release the old road's
	# non-current neighbour before staging candidate, keeping player's stretch until success, and recover on failure.
	scene._mount_scene("big_sur", "bixby", Vector3(-66.0, 87.0, -166.0))
	scene.journey.active_scene = "big_sur"
	scene.road.max_stretches = 2
	scene.road.fetch = 5000.0
	scene.road.fill(Vector3(-66.0, 87.0, -166.0), 5000.0)
	check(scene.road.stretches.size() == 2, "Point A setup: Big Sur has 2 stretches resident (%s)" % [scene.road.stretches.keys()])
	var fail_spec := {"label": "Broken Road", "road": "res://data/no_such_road.json", "stretches": "res://data/stretches", "place": "res://data/place.json"}
	var bad_stage: Dictionary = await scene._stage_road_candidate(fail_spec)
	check(not bad_stage.get("ok", false), "Point A failure test: broken candidate fails")
	check(scene.road != null and scene.road.here != null and scene.road.here.id == "bixby", "Point A failure test: old road stays intact under player")
	check(scene.road.stretches.size() == 1, "Point A failure test: non-current neighbour was released before staging (%s)" % [scene.road.stretches.keys()])
	# P1 a from road (big_sur, road != null): malformed candidate failing in start() leaves occupied stretch whole and drivable.
	var bixby_h_before: float = scene.road.height_at(-66.0, -166.0)
	var bad_from_road: Dictionary = await scene._stage_road_candidate(bad_start_spec)
	check(not bad_from_road.get("ok", false) and str(bad_from_road.get("reason", "")) == "start", "P1 a road: malformed candidate must fail at start() (got %s)" % [bad_from_road])
	check(scene.road != null and scene.road.here != null and scene.road.here.land != null and scene.road.here.land.heights != null, "P1 a road: occupied stretch land.heights destroyed")
	check(not scene.road.here.town.plan.is_empty() and absf(scene.road.height_at(-66.0, -166.0) - bixby_h_before) < 0.01, "P1 a road: occupied stretch became undrivable after failed candidate")
	check(not scene.road.here.has_method("trim_heavy"), "P1 a road: Stretch must not expose destructive pre-start trim_heavy()")
	Later.clear_dir(bad_road_dir)
	scene.road.follow(0.016, scene.camera.global_position)
	scene.road.follow(0.016, scene.camera.global_position)
	scene.road.follow(0.016, scene.camera.global_position)
	check(scene.road._task >= 0 or scene.road._reader != null or scene.road.stretches.size() == 2, "Point A failure test: after failed candidate, old road fetches its neighbour again")
	scene.road.fill(scene.camera.global_position, 5000.0)
	check(scene.road.stretches.size() == 2, "Point A success setup: Big Sur back to 2 stretches (%s)" % [scene.road.stretches.keys()])
	var sf_stage: Dictionary = await scene._stage_road_candidate(scene.journey.scene_spec("sf"))
	check(sf_stage.get("ok", false), "Point A success test: Fort Point candidate staged")
	check(scene.road.stretches.size() == 1 and sf_stage.road.stretches.size() == 1, "Point A: combined stretches across both roads stays <= 2 (old=%d new=%d)" % [scene.road.stretches.size(), sf_stage.road.stretches.size()])
	if sf_stage.get("road") != null: sf_stage.road.free()

	scene.free()
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	if not failed: print("FORT POINT OK")
	quit(mini(1, failed))

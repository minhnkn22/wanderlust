extends SceneTree
## Headless tests for saves v2 migration, legacy read-only imports (story v1, road v1, Malibu v1 & v0),
## polite refusal of newer save versions (v3+), and the T 17-stop list with "Start here".

const Keep := preload("res://addons/anka_world/interface/keep.gd")
const Older := preload("res://older.gd")

var ok := true
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good:
		return
	ok = false
	push_error("SAVES TEST FAIL: " + what)


func _initialize() -> void:
	run.call_deferred()


func _press(scene, id: String) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = scene.hud.keys._row(id)["keys"][0]
	e.pressed = true
	scene.hud._unhandled_key_input(e)


func _curtain(scene) -> void:
	await process_frame
	while scene.hud.curtain.busy:
		await process_frame
	await process_frame


func _write_raw_store_var(path: String, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_var(data, false)
	f.close()


func _clean_dir(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	for f in DirAccess.get_files_at(dir_path):
		DirAccess.remove_absolute(dir_path.path_join(f))
	DirAccess.remove_absolute(dir_path)


func _open_story(save_prefix: String, malibu_prefix := "", road_prefix := "", journey_path := "res://data/journey.json") -> Node3D:
	var scene: Node3D = load("res://story.tscn").instantiate()
	scene.journey_path = journey_path
	scene.saves = save_prefix
	scene.legacy_malibu_saves = malibu_prefix
	scene.legacy_road_saves = road_prefix
	root.add_child(scene)
	return scene


func run() -> void:
	var base := OS.get_cache_dir().path_join("wanderlust-saves-test-%d" % OS.get_process_id())
	_clean_dir(base)
	DirAccess.make_dir_recursive_absolute(base)

	# 1. Older story v1 save upgrades cleanly to v2 and preserves progress + populates applied_legs.
	var v1_prefix := base.path_join("story-v1")
	var k1 := Keep.new(v1_prefix, 1)
	var v1_body := {
		"at": Vector3(441.5, 13.73, 1226.5),
		"yaw": 0.4,
		"doors": {"sm/dewey": true},
		"ride": {},
		"journey": {
			"active_scene": "sm",
			"traveller_name": "Nadia",
			"hour": 10.5,
			"day": 1,
			"cash_cents": 2987,
			"food": 82.0,
			"water": 64.0,
			"energy": 91.0,
			"comfort": 77.0,
			"battery": 71.0,
			"driven_metres": 4200.0,
			"photos": 2,
			"preview_stamps": {"dewey": true, "berkeley": true, "incline": true},
			"stamps": {},
			"paid_venues": {"sm/bubueys": {"total": 2013}},
			"checked_in_venues": {},
			"card_index": -1,
			"end_card_open": false,
			"free_roam": false,
		},
	}
	check(k1.write("auto", v1_body), "Wrote story v1 fixture")
	var scene := _open_story(v1_prefix)
	await process_frame
	check(scene.journey.traveller_name == "Nadia" and scene.journey.cash_cents == 2987, "Upgraded story v1 preserved traveller and cash")
	check(absf(scene.journey.hour - 10.5) < 0.01 and absf(scene.journey.battery - 71.0) < 0.01, "Upgraded story v1 preserved hour and battery")
	check(scene.journey.preview_stamps.get("berkeley", false) and scene.journey.preview_stamps.get("incline", false), "Upgraded story v1 preserved preview stamps")
	check(scene.journey.applied_legs.get("cut:incline", false), "Upgraded story v1 populated applied_legs for already-earned cuts")
	check(scene.keep.trouble == "", "No save trouble on valid v1 upgrade")
	# It knew one door for each place. The front door came later, and each is kept by itself.
	var home = scene.shells["sm/dewey"]
	check(home.door_open("sm/dewey:Door") and not home.door_open("sm/dewey:FrontDoor"), "The old save opens the bedroom's door and not the front door")
	home.set_doors_open(scene.town.footing, false, "sm/dewey:Door")
	home.set_doors_open(scene.town.footing, true, "sm/dewey:FrontDoor")
	var doors: Dictionary = scene.snapshot().doors
	check(doors.get("sm/dewey") == false and doors.get("sm/dewey:FrontDoor") == true, "Each door is saved by itself: %s" % doors)
	home.set_doors_open(scene.town.footing, false)
	scene._apply_saved_pose({"doors": doors})
	check(not home.door_open("sm/dewey:Door") and home.door_open("sm/dewey:FrontDoor"), "and comes back so")
	scene.free()

	# The warning for a damaged primary must not discard the good v1 reserve returned by Keep.
	check(k1.write("auto", v1_body), "Rotated the previous story into the reserve")
	_write_raw_store_var(k1.file("auto"), {"truncated": true})
	scene = _open_story(v1_prefix)
	check(scene.keep.trouble != "" and scene.journey.cash_cents == 2987 and scene.journey.paid_venues.has("sm/bubueys"), "A damaged primary recovers the old trip and still warns")
	scene._save_now()
	scene.free()
	scene = _open_story(v1_prefix)
	check(scene.journey.traveller_name == "Nadia" and scene.journey.preview_stamps.incline, "The first new autosave preserves recovered progress")
	scene.free()

	var missing := Keep.new(base.path_join("missing-road"), 1)
	var unavailable := v1_body.duplicate(true)
	unavailable.journey.active_scene = "big_sur"
	unavailable["stretch"] = "unavailable"
	check(missing.write("auto", unavailable), "Wrote a v1 story on an unavailable stretch")
	var original := FileAccess.get_file_as_bytes(missing.file("auto"))
	scene = _open_story(base.path_join("missing-road"))
	scene._save_now()
	check(scene.keep.trouble == Keep.SHUT and FileAccess.get_file_as_bytes(missing.file("auto")) == original, "An absent native stretch cannot overwrite the road save with the opening town")
	scene.free()

	# Finding 4 + Point C: a save on a known road.json stretch absent from the current install
	# must NOT silently fall back to point_sur or overwrite the save; must set aside the original via Keep.aside(),
	# tell the player in plain words (no stretch id, no quotes), keep .auto untouched until deliberate travel,
	# and resume autosaving as soon as the player deliberately travels on successfully.
	var missing_plaskett := Keep.new(base.path_join("missing-plaskett"), 2)
	var plaskett_save := v1_body.duplicate(true)
	plaskett_save.journey.active_scene = "big_sur"
	# Name a stretch in the list whose pack is absent even on a complete install.
	# Point Sur stays installed, so an accidental fallback would still be observable.
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/journey.json"))
	var spec: Dictionary = fixture.scenes.big_sur
	var installed: String = spec.stretches
	var listed: String = spec.road
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(listed))
	var lost: Dictionary = rows.filter(func(row): return row.id == "plaskett")[0].duplicate(true)
	lost.id = "plaskett_missing"
	rows.append(lost)
	spec.road = base.path_join("road.json")
	var path := base.path_join("short-install.json")
	for pair in [[spec.road, rows], [path, fixture]]:
		var file := FileAccess.open(pair[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(pair[1]))
		file.close()
	plaskett_save["stretch"] = lost.id
	plaskett_save["at"] = Vector3(220.7, 60.8, 1950.0)
	check(missing_plaskett.write("auto", plaskett_save), "Wrote a v2 story on a missing stretch")
	var orig_plaskett := FileAccess.get_file_as_bytes(missing_plaskett.file("auto"))
	scene = _open_story(base.path_join("missing-plaskett"), "", "", path)
	check(not scene._is_road_local(spec, lost.id) and scene._is_road_local(spec, lost.id, true), "Only a deliberate journey could fall back to Point Sur")
	scene.journey.data.scenes.big_sur.road = listed
	scene._save_now()
	check(scene.road == null and scene._mounted_scene == "sm", "Finding 4: restore of missing stretch plaskett must stay on safe town, not fall back to point_sur (got scene=%s stretch=%s)" % [scene._mounted_scene, scene.road.here.id if (scene.road and scene.road.here) else "none"])
	check(scene.keep.trouble != "" and FileAccess.get_file_as_bytes(missing_plaskett.file("auto")) == orig_plaskett, "Finding 4: missing stretch restore must protect save without overwriting while idle")
	check(scene.hud._notice != "" and not scene.hud._notice.contains("plaskett") and not scene.hud._notice.contains("'"), "Point C: notice must be in plain words with no stretch id or quotes (got: %s)" % scene.hud._notice)
	var aside_files := Array(DirAccess.get_files_at(base)).filter(func(n): return String(n).begins_with("missing-plaskett.auto.") and String(n).ends_with(".aside"))
	check(aside_files.size() == 1 and FileAccess.get_file_as_bytes(base.path_join(str(aside_files[0]))) == orig_plaskett, "Point C: original save preserved via Keep.aside() (%s)" % [aside_files])
	# Now deliberately travel on -> autosave resumes, writes new progress, and .aside copy stays intact!
	scene.journey.preview_stamps["bixby"] = true
	check(scene.start_at_stop("bixby"), "Point C: deliberate travel to bixby starts")
	await _curtain(scene)
	check(scene.road != null and scene.road.here != null and scene.road.here.id == "bixby", "Point C: deliberate travel reached bixby")
	scene._save_now()
	check(scene.keep.trouble == "", "Point C: autosave resumed after deliberate travel (trouble='%s')" % scene.keep.trouble)
	var reloaded_after := Keep.new(base.path_join("missing-plaskett"), 2).read("auto")
	check(str(reloaded_after.get("stretch", "")) == "bixby", "Point C: new progress written to auto slot after deliberate travel (got stretch='%s')" % str(reloaded_after.get("stretch", "")))
	if aside_files.size() == 1:
		check(FileAccess.file_exists(base.path_join(str(aside_files[0]))) and FileAccess.get_file_as_bytes(base.path_join(str(aside_files[0]))) == orig_plaskett, "Point C: .aside copy of original save never deleted or modified")
	scene.free()

	# 2. Malibu ATUMKEEP v1 envelope imports read-only WITHOUT changing a single source byte.
	var malibu_v1_prefix := base.path_join("malibu-v1")
	var km1 := Keep.new(malibu_v1_prefix, 1)
	var malibu_body := {
		"version": 1,
		"car": Transform3D(Basis.IDENTITY, Vector3(120.0, 4.0, -50.0)),
		"feet": Vector3(118.0, 4.0, -50.0),
		"driving": true,
		"hour": 14.25,
		"rain": 0.0,
		"mileage": 35000.0,
		"food": 61.0,
		"water": 55.0,
		"comfort": 73.0,
		"energy": 84.0,
		"caffeine": 6.0,
		"battery": 64.5,
		"cash": 6200,
	}
	check(km1.write("auto", malibu_body), "Wrote Malibu ATUMKEEP v1 fixture")
	var malibu_v1_file := km1.file("auto")
	var malibu_v1_before := FileAccess.get_file_as_bytes(malibu_v1_file)
	var story_from_m1 := base.path_join("story-from-m1")
	scene = _open_story(story_from_m1, malibu_v1_prefix)
	check(scene.journey.cash_cents == 6200 and absf(scene.journey.hour - 14.25) < 0.01, "Imported Malibu v1 cash and hour")
	check(absf(scene.journey.food - 61.0) < 0.01 and absf(scene.journey.water - 55.0) < 0.01 and absf(scene.journey.battery - 64.5) < 0.01, "Imported Malibu v1 gauges")
	check(absf(scene.journey.driven_metres - 35000.0) < 1.0 and absf(scene.journey.caffeine - 6.0) < 0.01, "Imported Malibu v1 mileage and caffeine")
	check(scene.journey.active_scene == "sm" and not scene.journey.card_open(), "Malibu import opens on safe story scene with cards closed")
	check(FileAccess.get_file_as_bytes(malibu_v1_file) == malibu_v1_before, "Malibu v1 source file bytes completely unchanged")
	scene.free()

	# 3. Malibu raw v0 store_var envelope imports read-only WITHOUT changing a single source byte.
	var malibu_v0_prefix := base.path_join("malibu-v0")
	var malibu_v0_file := malibu_v0_prefix + ".manual"
	var malibu_v0_body := malibu_body.duplicate(true)
	malibu_v0_body["cash"] = 4150
	malibu_v0_body["battery"] = 49.0
	_write_raw_store_var(malibu_v0_file, malibu_v0_body)
	var malibu_v0_before := FileAccess.get_file_as_bytes(malibu_v0_file)
	var story_from_m0 := base.path_join("story-from-m0")
	scene = _open_story(story_from_m0, malibu_v0_prefix)
	await process_frame
	check(scene.journey.cash_cents == 4150 and absf(scene.journey.battery - 49.0) < 0.01, "Imported Malibu raw v0 store_var envelope")
	check(FileAccess.get_file_as_bytes(malibu_v0_file) == malibu_v0_before, "Malibu v0 source file bytes completely unchanged")
	scene.free()

	# 4. Older Road v1 save (without stretch -> defaults to bixby) imports read-only without changing source bytes.
	var road_v1_prefix := base.path_join("road-v1")
	var kr1 := Keep.new(road_v1_prefix, 1)
	var road_body := {
		"hour": 16.5,
		"held": false,
		"rain": 0.0,
		"at": Vector3(-66.0, 87.0, -166.0),
		"yaw": 0.2,
		"ride": {},
	}
	check(kr1.write("auto", road_body), "Wrote Road v1 fixture (omitting stretch)")
	var road_v1_before := FileAccess.get_file_as_bytes(kr1.file("auto"))
	var imp_road := Older.import_read_only("", road_v1_prefix)
	check(imp_road.get("ok", false) and str(imp_road.data.get("stretch", "")) == "bixby" and absf(float(imp_road.data.journey.hour) - 16.5) < 0.01, "Road v1 import defaults missing stretch to bixby and keeps hour")
	check(FileAccess.get_file_as_bytes(kr1.file("auto")) == road_v1_before, "Road v1 source file bytes completely unchanged")
	road_body.stretch = "point_sur"
	kr1.write("auto", road_body)
	check(Older.import_read_only("", road_v1_prefix).data.stretch == "point_sur", "Road v1 with a stretch keeps its own frame")

	# 5. Newer save version (v3) is politely refused and NEVER overwritten.
	var v3_prefix := base.path_join("story-v3")
	var k3 := Keep.new(v3_prefix, 3)
	check(k3.write("auto", {"future": true, "journey": {"cash_cents": 99999}}), "Wrote future v3 save fixture")
	var v3_file := k3.file("auto")
	var v3_before := FileAccess.get_file_as_bytes(v3_file)
	scene = _open_story(v3_prefix)
	await process_frame
	check(scene.keep.trouble == Keep.NEWER, "Newer v3 save refused with Keep.NEWER (got: %s)" % scene.keep.trouble)
	check(scene.hud._notice == Keep.NEWER, "Polite newer-version notice shown to player")
	scene._save_now()
	check(FileAccess.get_file_as_bytes(v3_file) == v3_before, "Newer v3 save file bytes never overwritten")
	scene.free()
	var damaged := v3_before.duplicate()
	damaged[-1] ^= 1
	var future_file := FileAccess.open(v3_file, FileAccess.WRITE)
	future_file.store_buffer(damaged)
	future_file.close()
	scene = _open_story(v3_prefix)
	scene._save_now()
	check(scene.keep.trouble == Keep.NEWER and FileAccess.get_file_as_bytes(v3_file) == damaged, "A damaged newer body still protects its slot")
	scene.free()

	# 6. T stop list: shows all 18 stops (17 coastal + King City), "Start here" only on earned loadable stops, and jumps cleanly.
	var stops_prefix := base.path_join("story-stops")
	scene = _open_story(stops_prefix)
	await process_frame
	while scene.journey.card_open():
		_press(scene, "skip")
	check(not scene.hud.stops_open(), "Stops list starts closed")
	_press(scene, "stops")
	check(scene.hud.stops_open(), "T opens the stops list")
	var list0: Array = scene.journey.stop_list()
	check(list0.size() == 18 and scene.hud.stops_rows.get_child_count() == 18, "Stops list displays all 18 stops (%d rows)" % scene.hud.stops_rows.get_child_count())
	check(scene.hud.stop_buttons.has("dewey") and not scene.hud.stop_buttons.has("berkeley") and not scene.hud.stop_buttons.has("bixby"), "At start, only earned loadable stop (dewey) has 'Start here'")
	# Earn berkeley, the incline that one can drive to, the Malibu turn, and bixby; refresh stops list.
	scene.journey.preview_stamps["berkeley"] = true
	scene.journey.preview_stamps["incline"] = true
	scene.journey.preview_stamps["cross-creek"] = true
	scene.journey.preview_stamps["bixby"] = true
	scene.hud.refresh_stops()
	check(scene.hud.stop_buttons.has("berkeley") and scene.hud.stop_buttons.has("bixby"), "Earned loadable stops (berkeley, bixby) get 'Start here' buttons")
	check(scene.hud.stop_buttons.has("incline"), "An earned stop on a built road (incline) gets one too")
	check(scene.hud.stop_buttons.has("cross-creek"), "The registered Malibu stop has a road")
	check(not scene.journey.can_load_checkpoint({"id":"cross-creek","scene":"sm","cut":true}), "A cut with no map still cannot load")
	check(not scene.hud.stop_buttons.has("bush"), "Unearned stop (bush) has no 'Start here' button")
	# Click "Start here" on berkeley -> jumps to Bubuey's without charging cash or changing stamps.
	var cash_before_jump: int = scene.journey.cash_cents
	var miles_before_jump: float = scene.journey.driven_metres
	scene.journey.trip.start_charge()
	scene.hud.stop_buttons["berkeley"].pressed.emit()
	await _curtain(scene)
	check(not scene.journey.trip.is_charging(), "Relocating the car disconnects the old charger")
	await process_frame
	var bub_bay: Vector3 = scene.venue_anchor("sm/bubueys", "bay")
	check(not scene.hud.stops_open(), "Clicking 'Start here' closes the stops list")
	check(scene.ride.car.position.distance_to(bub_bay) < 2.0, "Start here (berkeley) placed car at Bubuey's bay")
	check(scene.journey.cash_cents == cash_before_jump and absf(scene.journey.driven_metres - miles_before_jump) < 0.01, "Start here did not charge cash or add mileage")
	# And on to the incline, further along in the same town.
	_press(scene, "stops")
	scene.hud.stop_buttons["incline"].pressed.emit()
	await _curtain(scene)
	var on_incline: Vector3 = scene.ride.car.position
	check(Vector2(on_incline.x + 3975.1, on_incline.z - 229.9).length() < 10.0 and absf(on_incline.y - scene.town.footing.floor_height_at(on_incline)) < 0.3, "Start here (incline) placed the car on its road (%s)" % on_incline)
	check(scene.journey.cash_cents == cash_before_jump and absf(scene.journey.driven_metres - miles_before_jump) < 0.01, "and cost nothing either")
	_press(scene, "stops")
	scene.hud.stop_buttons["cross-creek"].pressed.emit()
	await _curtain(scene)
	check(scene._mounted_scene == "south" and scene.road.here.id == "south_004", "A visited Malibu stop reopens on its own stretch")
	check(scene.road.here.has_node("MalibuLanding"), "The pier is missing on return")
	check(scene.journey.cash_cents == cash_before_jump and absf(scene.journey.driven_metres - miles_before_jump) < 0.01, "No service charge or road pay for returning to Malibu")
	# Give just one of the two stretches an extra, in its own metres.
	scene.journey.data.scenes.big_sur.extras = [{"id": "fixture", "stretch": "bixby", "shell": "res://story/shells/sf_golden_gate.tscn", "at": [10, 0, 12]}]
	# Click "Start here" on bixby -> switches cleanly to Big Sur / bixby stretch!
	_press(scene, "stops")
	scene.hud.stop_buttons["bixby"].pressed.emit()
	await _curtain(scene)
	check(scene.journey.active_scene == "big_sur" and scene.road != null and scene.road.here != null and scene.road.here.id == "bixby", "Start here (bixby) loaded Highway 1 bixby stretch")
	var old_ground = scene.town.footing
	var old_extra := weakref(scene.extra_shells.fixture.root) as WeakRef
	check(old_ground.blocks.has("fixture:WallBack"), "Road extra has no walls")
	scene.journey.preview_stamps["julia-pfeiffer"] = true
	scene.journey.trip.start_charge()
	scene.start_at_stop("julia-pfeiffer")
	await _curtain(scene)
	check(old_extra.get_ref() == null and not old_ground.blocks.has("fixture:WallBack") and not scene.extra_shells.has("fixture"), "Road extra left behind in a different stretch's frame")
	var expected := "mcway" if FileAccess.file_exists(installed.path_join("mcway/town/town.json")) else "point_sur"
	check(scene.road.here.id == expected and not scene.journey.trip.is_charging(), "Revisiting the falls from Bixby leaves the car unplugged on %s" % expected)
	check(scene.journey.cash_cents == cash_before_jump and absf(scene.journey.driven_metres - miles_before_jump) < 0.01, "Highway revisits preserve miles and pay")
	scene._restoring_road = true
	_press(scene, "stops")
	check(not scene.hud.stops_open() and not scene.start_at_stop("dewey"), "A stop cannot race a saved trip being restored")
	scene.free()

	_clean_dir(base)

	if ok:
		print("SAVES OK, %d checks" % checks)
	quit(0 if ok else 1)

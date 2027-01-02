extends SceneTree
## Slice 1 story test (headless):
## 1. Proves journey.gd works on a completely different second-location fixture (data only, no place-name hardcoding).
## 2. Plays story.tscn end to end: 8:06 wake -> 3 opening cards -> door collision & open -> enter car ->
##    manual drive to Bubuey's -> pay default breakfast once -> no duplicate charge on repeat ->
##    13 labelled unbuilt cuts (0 simulated miles, 0 road pay, 0 production stamps) ->
##    Fort Point proximity arrival -> 775 Bush St desk check-in -> 17 preview flags -> end card -> free roam ->
##    save & reload continuity -> existing Bixby saves untouched.

const Journey := preload("res://journey.gd")
const DT := 1.0 / 60.0

const Later := preload("res://addons/anka_world/onward/later.gd")


# A stretch whose files lie elsewhere.
class Parcel extends "res://story/places/sm_streets.gd".Part:
	var lies := ""

	func folder(what: String) -> String: return lies if lies else super(what)


## From beside the bedroom's shut door to the street, in the metres of the house: the venue tells it, and tests/dewey_house.gd walks it too.
var WAY_OUT: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/venues/sm_dewey.json")).way_out
var ok := true
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good:
		return
	ok = false
	push_error("STORY TEST FAIL: " + what)


func _initialize() -> void:
	run.call_deferred()


func _press(scene, id: String) -> void:
	var row: Dictionary = scene.hud.keys._find_row(id)
	if row.is_empty():
		scene.act(id)
		return
	var e := InputEventKey.new()
	e.physical_keycode = row["keys"][0]
	e.pressed = true
	scene.hud._unhandled_key_input(e)


# Straight on towards it. The metres that are left when nothing moves any more.
func _walk(scene, to: Vector3) -> float:
	var left := INF
	for i in 1200:
		var way := Vector2(to.x - scene.walker.body.x, to.z - scene.walker.body.z)
		left = way.length()
		if left < 0.3: break
		scene.walker.step(DT, Vector2(0, 1), atan2(-way.x, -way.y), 1.4)
	return left


# F, the few steps to the door, and through it. How long it took, in seconds.
func _board(scene) -> float:
	_press(scene, "enter")
	var spent := 0.0
	while scene.state() != "car" and spent < 6.0:
		scene._walk_to_door(DT, Vector2.ZERO)
		scene._show_you(DT)
		spent += DT
	var opened := 0.0
	while scene._crossing != "" and spent < 9.0:
		scene.ride.step(DT)
		scene._show_you(DT)
		opened = maxf(opened, scene.ride.car.doors["door-fl"])
		spent += DT
	check(opened > 0.9 and scene.ride.car.doors["door-fl"] == 0.0, "The door opens for them and shuts (%.2f)" % opened)
	return spent


# Until the light is back after another scene has come.
func _curtain(scene) -> void:
	await process_frame
	while scene.hud.curtain.busy: await process_frame
	await process_frame


# Going to and fro on the way to the sea: what an independent review found there.
func _the_sea(save_dir: String) -> void:
	var scene := _open_story(save_dir.path_join("sea"))
	await process_frame
	while scene.journey.card_open(): _press(scene, "skip")
	scene.journey.pay_order("sm/bubueys")
	var stops := {}
	for cp in scene.journey.checkpoints: stops[cp.id] = scene._vec3(cp.get("at", []))
	var level := func(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()

	# Whoever presses N just before a stop gets that stop, and not the next one with it.
	scene._move_to_lane(Vector3(-3905.0, 0.0, 330.0))
	check(not scene.journey.preview_stamps.get("incline", false), "Not there yet")
	_press(scene, "advance")
	scene._move_to_lane(stops.incline)
	await _curtain(scene)
	check(scene.journey.preview_stamps.get("incline", false) and not scene.journey.preview_stamps.get("pch", false), "One press is one stop, wherever the car rolls to behind the curtain")
	check(level.call(scene.walker.body, stops.incline) < 60.0 and scene._stood, "and one stands there, with all there is to see")
	check(scene.camera.far > 50000.0, "One sees across the bay")

	# The houses of the first streets stop feet and wheels: out of the street and at one of them.
	scene._jump_in_town("", Vector3(153.865, 0, 1039.765), func() -> String: return "")
	await _curtain(scene)
	var ground = scene.town.footing
	var way := Vector3(.619, 0, .785).normalized()
	var p := Vector3(153.865, 0, 1039.765) - way * 1.0
	p.y = ground.base(p.x, p.z)
	var from := p
	for i in 120:
		if ground.hit(p, p + way * .05, .184) < 0: p += way * .05
	check(level.call(from, p) < 3.0, "A house of the first street stops whoever walks into it (%.2f m)" % level.call(from, p))

	# To and fro a few times: the ground does not grow.
	var walls := []
	for i in 3:
		for at in [stops.incline, Vector3(0, 0, 60)]:
			scene._jump_in_town("", at, func() -> String: return "")
			await _curtain(scene)
		walls.append(scene.town.footing._walls.size())
	check(walls[0] > 0 and walls[1] == walls[0] and walls[2] == walls[0], "Coming back adds no walls (%s)" % [walls])
	check(scene.camera.far < 3000.0, "At home the eye is short again")

	# A download that nobody comes for any more is let go, and asked for again when they do.
	var streets: Node3D = scene.extra_shells["sm/streets"].root
	var asked := Asked.new()
	var had = streets.later
	streets.later = asked
	streets.coast.later = asked
	var shore = streets.parts.filter(func(p): return p.word == "_shore")[0]
	check(not shore.begun, "Nobody is at the sea")
	for part in [shore, streets.coast]: part._asked = true
	streets._tend(Vector3(0, 0, 60))
	streets.coast.follow(Vector3(0, 0, 60), scene.camera, .016)
	check(asked.left.size() == shore.folders().size() + 1 and not shore._asked and not streets.coast._asked, "Whoever turns back lets go of the shore and the bay (%s)" % [asked.left])
	streets.later = had
	streets.coast.later = had

	# A trip saved by the sea opens there again, behind the curtain until its streets stand.
	scene._jump_in_town("", stops.pch, func() -> String: return "")
	await _curtain(scene)
	var trip: Dictionary = scene.snapshot()
	var there: Vector3 = scene.walker.body
	check(trip.at.distance_to(scene._entry(scene.journey.scene_spec("sm"))) > scene.AFAR, "A page opens it like a journey")
	# From there straight into another town, and back to a stop that has no house. Its trees grow on other threads: they stop before the ground that they ask is given back.
	var soil = scene.town.footing
	var held := []
	scene.extra_shells["sm/streets"].root.trees.tree_exiting.connect(func(): held.append(soil._base_ground != null or not soil._heights.is_empty()))
	scene._travel("sf_bush")
	await _curtain(scene)
	check(held == [true], "The trees leave before their ground does (%s)" % [held])
	check(scene._mounted_scene == "sf_bush" and scene.camera.far < 3000.0, "In the city the eye is short again (%.0f m)" % scene.camera.far)
	scene.journey.preview_stamps["pch"] = true
	check(scene.start_at_stop("pch"), "Back from the city to the highway")
	await _curtain(scene)
	check(scene._mounted_scene == "sm" and level.call(scene.walker.body, stops.pch) < 60.0, "One stands at the highway and not at the guest room (%s)" % scene.walker.body)

	# A parcel of houses that arrived broken is no street: it is built again when it comes whole.
	streets = scene.extra_shells["sm/streets"].root
	var broken := Parcel.new()
	broken.of = streets
	broken.word = "_2"
	broken.brings = ["sm_homes"]
	broken.lies = save_dir.path_join("broken")
	DirAccess.make_dir_recursive_absolute(broken.lies)
	DirAccess.copy_absolute("res://data/story/sm_homes_2/homes.json", broken.lies + "/homes.json")
	FileAccess.open(broken.lies + "/homes.glb.bin", FileAccess.WRITE).store_string("glTF?")
	broken.grow(INF)
	check(not broken.whole() and broken.homes == null, "Broken houses are not taken for a street")
	broken.grow(INF)
	check(not broken.whole() and broken.resting(), "nor tried again in every picture")
	broken.lies = ""
	broken.rests = 0
	broken.grow(INF)
	check(broken.whole() and broken.homes and broken.homes.get_child_count() > 10, "and stand when they have come whole")
	broken.shut()
	for f in ["homes.json", "homes.glb.bin"]: DirAccess.remove_absolute(save_dir.path_join("broken").path_join(f))
	DirAccess.remove_absolute(save_dir.path_join("broken"))

	# Whoever leaves the town while a parcel is being built leaves none of its files in memory.
	var two = streets.parts.filter(func(p): return p.word == "_2")[0]
	var folder: String = two.folder("sm_homes")
	var pack := save_dir.path_join("two.pck")
	FileAccess.open(pack, FileAccess.WRITE).store_string("a parcel")
	Later._packs[folder] = {"": pack}
	streets.later = Later.new()
	scene.add_child(streets.later)
	two.grow(0.0)
	check(two.begun and not two.whole(), "It is half built")
	scene.free()
	check(not FileAccess.file_exists(pack) and not Later.whole(folder), "What came of it is gone, and will be fetched again")
	Later._packs.erase(folder)

	scene = _open_story(save_dir.path_join("sea-page"))
	await process_frame
	scene.kept = trip
	scene.journey.restore(trip.journey)
	scene._restoring_road = true
	scene._stood = false
	await scene._restore_road_async(trip, "sm", "", trip.at)
	check(scene._stood and scene._places_whole(), "A trip saved by the sea opens when its streets stand")
	check(scene.walker.body.distance_to(there) < 2.0 and scene._can_save(), "where it was left (%s)" % scene.walker.body)
	scene.free()


# Stands in for what fetches files.
class Asked extends Node:
	var left := []

	func leave(folder: String) -> void: left.append(folder)

	func bring(_folder: String, _then: Callable, _far := 0.0) -> void: pass


func _open_story(save_prefix: String) -> Node3D:
	var scene: Node3D = load("res://story.tscn").instantiate()
	scene.saves = save_prefix
	root.add_child(scene)
	return scene


func test_second_location_data_only() -> void:
	var j := Journey.new()
	var custom_journey := {
		"version": 1,
		"name": "Inland Line",
		"region": "Kansai",
		"area": "Uji",
		"origin": "uji/inn",
		"destination": "nara/ryokan",
		"finish_view": "Sarusawa Pond · Lookout",
		"route_miles_reference": 24,
		"start": {
			"name": "Ada",
			"hour": 7.5,
			"cash_cents": 3000,
			"scene": "south",
		},
		"opening": [
			{"kicker": "{area} / {region}", "title": "Wanderlust", "body": "{miles} miles north to the {goal}"},
			{"kicker": "{address}", "title": "Morning, {name}", "body": "First stop is {meal} for breakfast."},
		],
		"first_stop": {"venue": "uji/tea", "order": ["matcha"], "tip": 10},
		"checkpoints": [
			{"id": "inn", "name": "River Inn", "venue": "uji/inn", "rule": "home", "scene": "south", "cut": false},
			{"id": "tea", "name": "Tea Stall", "venue": "uji/tea", "rule": "order", "scene": "south", "cut": false},
			{"id": "pass", "name": "Hill Pass", "rule": "near", "scene": "north", "cut": true},
			{"id": "pond", "name": "Sarusawa Pond · Lookout", "rule": "near", "radius": 30.0, "scene": "north", "cut": false, "at": [0.0, 0.0, -40.0]},
			{"id": "ryokan", "name": "Nara Ryokan", "venue": "nara/ryokan", "rule": "checkin", "scene": "north", "cut": false},
		],
	}
	var custom_venues := {
		"uji/inn": {"id": "uji/inn", "name": "River Inn", "address": "12 Bridge Rd", "letter": "I", "scene": "south", "welcome": "Tea is warm."},
		"uji/tea": {
			"id": "uji/tea", "name": "Tea Stall", "address": "44 Mill Ln", "letter": "T", "scene": "south",
			"default_order": ["matcha"], "default_tip": 10,
			"menu": [{"id": "matcha", "name": "Matcha", "item": "coffee", "price": 500}],
		},
		"nara/ryokan": {"id": "nara/ryokan", "name": "Nara Ryokan", "address": "8 Deer Way", "letter": "R", "scene": "north", "welcome": "Welcome to Nara."},
	}
	check(j.open_dict(custom_journey, custom_venues), "Second location opens from data alone")
	check(j.earned_preview_count() == 1 and j.preview_stamps.get("inn", false), "Second location earns home stamp")
	check(j.current_card().kicker == "Uji / Kansai", "Second location card 1 formatted from data")
	j.advance_opening()
	check(j.current_card().title == "Morning, Ada" and j.current_card().body == "First stop is Tea Stall for breakfast.", "Second location card 2 formatted from data")
	j.advance_opening()
	check(j.active_pin().venue == "uji/tea" and j.active_pin().letter == "T", "Second location pin targets custom cafe")
	var pay1 := j.pay_order("uji/tea")
	check(pay1.ok and j.cash_cents == 2450 and j.preview_stamps.tea, "Second location charges 550 cents once")
	var pay2 := j.pay_order("uji/tea")
	check(not pay2.ok and pay2.already_paid and j.cash_cents == 2450, "Second location blocks duplicate charge")
	var cut := j.advance_cut()
	check(cut.ok and cut.id == "pass" and j.active_scene == "north" and j.driven_metres == 0.0 and j.cash_cents == 2450, "Second location cut advances scene without miles or pay")
	var arr := j.check_proximity(Vector3(0.0, 0.0, -35.0))
	check(arr.get("ok", false) and arr.id == "pond", "Second location proximity check earns lookout")
	var ci := j.check_in("nara/ryokan")
	check(ci.ok and j.earned_preview_count() == 5 and j.end_card_open, "Second location check-in completes 5/5")
	check(j.close_end_card() and j.free_roam, "Second location enters free roam")
	# A stop on streets that no road leads to yet is reached all the same, and still has to be visited.
	var apart := custom_journey.duplicate(true)
	apart.checkpoints[1].scene = "east"
	var far_venues := custom_venues.duplicate(true)
	far_venues["uji/tea"].scene = "east"
	check(j.open_dict(apart, far_venues) and j.active_pin().elsewhere, "A stop on other streets is known as such")
	while j.card_open(): j.advance_opening()
	var went := j.advance_cut()
	check(went.ok and j.active_scene == "east" and not j.active_pin().elsewhere and not j.preview_stamps.get("tea", false), "One gets there and has earned nothing")


func run() -> void:
	test_second_location_data_only()

	# Snapshot any pre-existing Bixby save file metadata so we can prove it is untouched.
	var bixby_save := ProjectSettings.globalize_path("user://game.auto")
	var bixby_existed := FileAccess.file_exists(bixby_save)
	var bixby_bytes := FileAccess.get_file_as_bytes(bixby_save) if bixby_existed else PackedByteArray()

	var save_dir := OS.get_cache_dir().path_join("wanderlust-story-test-%d" % OS.get_process_id())
	var save_prefix := save_dir.path_join("story")
	var scene := _open_story(save_prefix)
	await process_frame

	# An older page could save the highway even though the next launch has no local stretches.
	var original: Dictionary = scene.snapshot()
	var safe: Vector3 = scene.walker.body
	var saved: Dictionary = scene.snapshot()
	saved.journey.active_scene = "big_sur"
	saved.journey.cash_cents = 2987
	saved.stretch = "unavailable"
	saved.at = Vector3(1490, 35, 876)
	saved.ride.seated = true
	scene._restore(saved)
	check(scene.road == null and scene.journey.active_scene == "sm" and scene.journey.cash_cents == 2987 and scene.walker.body == safe and not scene.ride.seated and not scene.snapshot().has("stretch"), "An unavailable saved stretch keeps progress without applying foreign coordinates")
	scene._restore(original)

	# 1. Start state: 8:06 at Dewey Street, 3 title cards, dewey preview flag earned.
	check(absf(scene.journey.hour - 8.1) < 0.01 and scene.journey.clock_text() == "8:06 AM", "Starts at 8:06 AM, got " + scene.journey.clock_text())
	check(scene.journey.cash_cents == 5000, "Starts with $50.00")
	check(scene.journey.earned_preview_count() == 1 and scene.journey.preview_stamps.get("dewey", false), "Starts with dewey preview flag earned")
	check(scene.journey.earned_production_count() == 0, "Production stamps start at 0")

	var c1: Dictionary = scene.journey.current_card()
	check(c1.kicker == "Santa Monica / California" and c1.title == "Wanderlust" and c1.body == "452 miles north to the Golden Gate Bridge, at your own pace.", "Opening card 1 exact wording: %s" % [c1])
	_press(scene, "skip")
	var c2: Dictionary = scene.journey.current_card()
	check(c2.kicker == "HIGHWAY 1 / NORTHBOUND" and c2.title == "The coast ahead" and c2.body.contains("Big Sur"), "Opening card 2 exact wording: %s" % [c2])
	_press(scene, "skip")
	var c3: Dictionary = scene.journey.current_card()
	check(c3.kicker == "2392 Dewey St" and c3.body.contains("Bubuey's"), "Opening card 3 exact wording: %s" % [c3])
	_press(scene, "skip")
	check(not scene.journey.card_open(), "Opening cards closed after third card")
	check(scene.journey.last_notice.contains("parked at the curb"), "Room welcome text matches: " + scene.journey.last_notice)

	# 2. The room stands turned at its real place. Its shut door blocks the walker, E opens it, and one walks out past the host to the car.
	var home = scene.shells["sm/dewey"]
	var at_home := func() -> Vector3: return home.frame.affine_inverse() * scene.walker.body
	check(home.drawn() and home.outside != null and not scene.shells["sm/bubueys"].drawn(), "The room and its street are there, the café is still far away")
	check(at_home.call().distance_to(Vector3(2.05, 0, 2.8)) < 0.05, "One wakes beside the bed, at %s" % at_home.call())
	# The bedroom's door is in the wall at x = -0.26 and stays shut until it is opened.
	for at in WAY_OUT.slice(0, 2): _walk(scene, home.frame * Vector3(at[0], 0, at[1]))
	check(at_home.call().x > -0.26, "Shut door stops walker (at %s)" % at_home.call())
	# What is heard: the street through walls, then through the open door, then in the open.
	var ears = scene.ears
	var bedside: Vector3 = home.frame * Vector3(2.05, 1.6, 2.4)
	check(ears.places.size() == 2 and ears.places["sm/bubueys"].bed_count() == 5 and ears.places["sm/bubueys"].single_count() == 9 and ears.places["sm/bubueys"].pending_bank_count() == 0, "Every sound of both places has its recording and its spot")
	scene.camera.global_position = bedside
	for i in 60: ears.hear(DT)
	var behind: float = ears.loss
	check(ears.room(bedside).get("owner", "") == "sm/dewey" and behind > 20.0, "The room keeps the street out (%.0f dB)" % behind)
	var fridge: Vector3 = home.frame * Vector3(-6.37, 1.0, 9.2)
	check(ears.acoustics.room_loss_between(bedside, fridge, true) > 20.0, "and the kitchen's fridge, which hums in another room")
	_press(scene, "use")
	check(home.door_open(), "Door opened on E")
	scene.camera.global_position = bedside
	for i in 60: ears.hear(DT)
	check(ears.loss < behind - 5.0, "One hears the house through the open door (%.0f dB)" % ears.loss)
	check(ears.room(home.anchors.bay).is_empty() and ears.room(scene.venue_anchor("sm/bubueys", "order")).get("owner", "") == "sm/bubueys", "The kerb is in the open, the café's counter is not")
	check(ears.room(home.anchors.host + Vector3.UP).get("owner", "") == "sm/dewey", "The host works indoors")
	# Between the kitchen and the host, up to the shut front door, open it with E, then down the passage.
	for at in WAY_OUT.slice(0, 5): check(_walk(scene, home.frame * Vector3(at[0], 0, at[1])) < 0.5, "On foot to %s (at %s)" % [at, at_home.call()])
	_walk(scene, home.frame * Vector3(WAY_OUT[5][0], 0, WAY_OUT[5][1]))
	check(at_home.call().x > -7.62, "Shut front door stops walker (at %s)" % at_home.call())
	_press(scene, "use")
	check(home.door_open("sm/dewey:FrontDoor"), "Front door opened on E")
	for at in WAY_OUT.slice(5): check(_walk(scene, home.frame * Vector3(at[0], 0, at[1])) < 0.5, "On foot to %s (at %s)" % [at, at_home.call()])
	check(ears.room(scene.walker.body + Vector3.UP).is_empty(), "Walker walked out of the house to the street")
	check(absf(at_home.call().y - home.outside.height(at_home.call().x, at_home.call().z)) < 0.05, "and stands on the ground of the place")

	# 3. Enter the car at the kerb and drive off by hand.
	check(scene.ride != null, "Player car is present")
	var bay: Vector3 = scene.venue_anchor("sm/dewey", "bay")
	check(scene.ride.car.position.distance_to(bay) < 0.6, "It stands in its bay (%s, %s)" % [scene.ride.car.position, bay])
	check(scene.ride.near(scene.walker.body) or _walk(scene, scene.ride.car.global_transform * Vector3(1.7, 0, 0)) < 0.5, "One gets to it on foot")
	# Somebody is there to be seen, from over their shoulder first.
	check(scene.you != null, "The player has a body")
	scene._sync_camera(DT)
	scene._show_you(DT)
	var before_eye: Vector3 = scene.camera.global_transform.affine_inverse() * (scene.walker.body + Vector3.UP * 1.2)
	check(scene.you.visible and before_eye.z < -0.4 and scene.camera.position.distance_to(scene.walker.eye(scene.yaw)) > 0.4, "One sees them from behind (%s)" % before_eye)
	scene.act("view")
	scene._sync_camera(DT)
	check(scene.hud._notice == "Through your eyes" and scene.camera.position.distance_to(scene.walker.eye(scene.yaw)) < 0.01, "and C looks out of their eyes")
	scene.act("view")
	var took := _board(scene)
	check(took < 6.0, "In the seat after %.1f s" % took)
	check(scene.state() == "car", "Entered car on F")
	check(scene.ride.view == "chase" and scene.hud.keys.hint("car").any(func(row): return "View" in str(row)) and scene.hud.keys.hint("foot").any(func(row): return "View" in str(row)), "One sees the car from behind, and the screen says how to change that")
	var views := []
	for i in 4:
		scene.act("view")
		views.append(scene.hud._notice)
	check(views == ["Wide view", "Hood view", "Driver's seat", "Chase view"], "C goes through four views and names them: %s" % [views])
	for i in 60: scene._sync_camera(DT)
	var from_middle: Vector3 = scene.camera.position - scene.ride.car.position
	check(from_middle.length() > 3.0 and from_middle.y > 1.0 and scene.ride.car.basis.z.dot(from_middle) > 2.0, "The eye stands off the car (%s)" % from_middle)
	var sees: Dictionary = scene.snapshot().ride
	check(sees.view == "chase", "and the saved game keeps the view")
	for i in 260:
		var before: Vector3 = scene.ride.car.position
		scene.ride.step(DT, Vector2(0.0, 0.5), false, 0.0, before)
		scene.journey.add_driven_metres(Vector2(scene.ride.car.position.x - before.x, scene.ride.car.position.z - before.z).length())
		if scene.ride.car.position.distance_to(bay) > 13.0: break
	for i in 120:
		scene.ride.step(DT, Vector2.ZERO, true, 0.0, scene.ride.car.position)
	check(scene.ride.car.position.distance_to(bay) > 9.0 and scene.journey.driven_metres > 9.0, "Off the kerb by hand (%.1f m)" % scene.ride.car.position.distance_to(bay))

	# 4. The café lies on the same streets, 3.7 km on: tests of the whole drive take minutes and are done apart. Set down in its bay.
	check(not scene.journey.active_pin().elsewhere, "One can drive to Bubuey's")
	_press(scene, "auto")
	check(scene.ride.driver.driving_itself(), "and the car knows the way from here")
	_press(scene, "auto")
	check(not scene.ride.driver.driving_itself(), "until the wheel is wanted back")
	bay = scene.venue_anchor("sm/bubueys", "bay")
	scene.ride.set_down(Transform3D(Basis(Vector3.UP, scene.shells["sm/bubueys"].turn("bay")), bay))
	scene._show_places(bay)
	var front: Vector3 = scene.venue_anchor("sm/bubueys", "door") - bay
	check((-scene.ride.car.basis.z).dot(Vector3(front.x, 0, front.z).normalized()) > 0.8, "In the bay the car looks at the café, not along the row of parked cars")
	check(scene.shells["sm/bubueys"].drawn() and not home.drawn() and home.outside == null and scene.town.footing.places.is_empty(), "Near the café it is there, and the room has gone")
	check(scene.journey.active_pin().at.is_equal_approx(scene.venue_anchor("sm/bubueys", "door")), "The pin is on the door of the place itself")
	# Get out, walk in from the street on one's own feet, pay breakfast once, and never twice.
	scene.act("who")
	check(scene.who == "pm" and scene.snapshot().who == "pm", "8 lets somebody else take the trip, and the saved game knows")
	_press(scene, "leave")
	check(scene.state() == "foot", "Exited car at Bubuey's")
	# Round the tail of the car and through the gap in the fence.
	for by in [Vector3(-13.5, 0, 4.5), Vector3(-13.5, 0, 10.2), Vector3(-5.0, 0, 10.2)]:
		_walk(scene, scene.shells["sm/bubueys"].root.at(by))
	for named in ["yard", "door", "order"]:
		var to: Vector3 = scene.venue_anchor("sm/bubueys", named)
		var left := _walk(scene, to)
		check(left < 1.2, "On foot to the %s, %.2f m short at %s" % [named, left, scene.walker.body])
	var cash_before: int = scene.journey.cash_cents
	# E opens the menu, Q takes the house favourite straight away.
	_press(scene, "use")
	check(scene.counter.open() and scene.journey.cash_cents == cash_before, "E at the counter opens the menu and costs nothing yet")
	scene.counter.close()
	_press(scene, "order")
	check(scene.journey.preview_stamps.get("berkeley", false), "Breakfast order earned berkeley preview flag")
	check(scene.journey.cash_cents == cash_before - 2013, "Charged $20.13 once (cash=%d)" % scene.journey.cash_cents)
	# Repeat order attempt: must not charge again.
	_press(scene, "order")
	check(scene.journey.cash_cents == cash_before - 2013, "No duplicate charge on repeat Q (cash=%d)" % scene.journey.cash_cents)
	var dup: Dictionary = scene.journey.pay_order("sm/bubueys")
	check(not dup.ok and dup.get("already_paid", false) and scene.journey.cash_cents == cash_before - 2013, "No duplicate charge via pay_order")

	# 5. Labelled advances through 13 legs, one named stop per action. In Santa Monica two of them can be driven from the café, and N may still skip them.
	var driven_stops := ["incline", "pch"]
	var expected_cuts := [
		"incline", "pch", "cross-creek", "santa-barbara", "pismo", "piedras-blancas",
		"ragged-point", "gorda", "julia-pfeiffer", "bixby", "point-lobos", "santa-cruz", "san-francisco",
	]
	var driven_before_cuts: float = scene.journey.driven_metres
	var cash_before_cuts: int = scene.journey.cash_cents
	var hour_before_cuts: float = scene.journey.hour
	for cp_id in expected_cuts:
		var next_pin: Dictionary = scene.journey.active_pin()
		check(next_pin.id == cp_id and next_pin.allow_cut and not (cp_id in driven_stops and next_pin.cut), "Next is %s, got %s" % [cp_id, next_pin])
		if cp_id in ["cross-creek", "gorda"]:
			var cp_row: Dictionary = scene.journey.next_unearned()
			var saved_stretch_id: String = str(cp_row.get("stretch", ""))
			var occupied: String = scene.road.here.id if scene.road else ""
			cp_row["stretch"] = "missing"
			var driven_pre_fail: float = scene.journey.driven_metres
			var cash_pre_fail: int = scene.journey.cash_cents
			var batt_pre_fail: float = scene.journey.battery
			scene.keep.every = 0.0
			_press(scene, "advance")
			await _curtain(scene)
			check(scene.journey.active_pin().id == cp_id, "A failed download keeps the next destination")
			if cp_id == "cross-creek":
				check(scene.road == null and scene.shells.has("sm/bubueys") and scene.ears.places.size() == 2, "The café and town stay mounted")
			else:
				check(scene.road != null and scene.road.here.id == occupied and occupied.begins_with("south_"), "The last point on the southern approach stays drivable")
			check(absf(scene.journey.driven_metres - driven_pre_fail) < 0.001 and scene.journey.cash_cents == cash_pre_fail and absf(scene.journey.battery - batt_pre_fail) < 0.001, "A failed download applies zero driving updates, road pay, or battery drain")
			check(scene.keep.read("auto").journey.active_scene == ("sm" if cp_id == "cross-creek" else "south"), "A failed change preserves the last playable scene")
			cp_row["stretch"] = saved_stretch_id
			scene.keep.every = 12.0
			if not ok:
				scene.free()
				quit(1)
				return
		_press(scene, "advance")
		await _curtain(scene)
		if cp_id == "gorda":
			var expected_start := "point_sur"
			for source in ["plaskett", "gorda"]:
				if FileAccess.file_exists("res://data/stretches/%s/town/town.json" % source): expected_start = source
			check(scene.road != null and scene.road.here.id == expected_start and scene.ears.places.is_empty(), "The detailed road takes over on %s (got %s)" % [expected_start, scene.road.here.id if (scene.road and scene.road.here) else "none"])
			if expected_start == "point_sur":
				check(scene._waiting_for_ground(Vector3(-1460, 0, -2250)), "The overlapping physics strip cannot be entered before the next ground is drawn")
			# As on the page, the stretch came from Later. Async road restore now handles reload on Highway 1, so saves record the active stretch.
			scene.road.later = scene.later
			scene.keep.every = 0.0
			scene.keep.write("auto", {"city": true})
			scene._save_now()
			await process_frame
			var road_saved: Dictionary = scene.keep.read("auto")
			check(road_saved.get("stretch", "") == expected_start and road_saved.get("journey", {}).get("active_scene", "") == "big_sur", "Streamed road saves active_scene and stretch for async reload restore")
			scene.road.later = null
			scene.keep.every = 12.0
		if cp_id in driven_stops:
			var on: float = scene.town.footing.floor_height_at(scene.walker.body)
			check(next_pin.at.is_finite() and Vector2(scene.walker.body.x - next_pin.at.x, scene.walker.body.z - next_pin.at.z).length() < next_pin.radius, "N reaches %s (%s)" % [cp_id, scene.walker.body])
			check(absf(scene.walker.body.y - on) < 0.3 and scene.ride.near(scene.walker.body), "and one stands there on the ground beside the car")
			check(scene.road == null and scene.journey.active_scene == "sm", "still in the same town")
			var pose: Transform3D = scene.ride.car.global_transform
			var lane: Dictionary = scene.ride.traffic.net.nearest(pose.origin)
			var way: Vector3 = scene.ride.traffic.net.way(lane.lane, lane.s)
			check(absf(lane.off) < 0.5 and way.dot(-pose.basis.z) > 0.98, "The car stands in its lane and along it (%.2f m off, %.2f)" % [lane.off, way.dot(-pose.basis.z)])
			var onward: Vector3 = scene._way_on(next_pin.at)
			check(onward.normalized().dot(-pose.basis.z) > 0.3, "and faces the way the trip goes on")
			check(scene._places_whole(), "All that one sees there stands before the curtain lifts")
		if cp_id == "bixby":
			check(scene.road.here.id == next_pin.stretch and scene.walker.body.distance_to(next_pin.at) < next_pin.radius and scene.ride.near(scene.walker.body), "N reaches Bixby in its own frame, beside the car")
		if cp_id in ["cross-creek", "santa-barbara", "pismo", "piedras-blancas", "ragged-point", "point-lobos", "santa-cruz"]:
			check(scene.road != null and scene.road.here.id == next_pin.stretch, "The ride arrives in the right local frame for "+cp_id)
			check(absf(scene.road.station(scene.walker.body) - float(scene.route.markers[next_pin.scene].filter(func(m): return m.stretch == next_pin.stretch)[0].station_m)) < 12., "The ride landed near the marked destination")
		check(scene.journey.preview_stamps.get(cp_id, false), "Cut earned preview flag for " + cp_id)
	check(scene.journey.driven_metres > driven_before_cuts + 700000.0, "Cuts ran the same driving updates over the real route distance (%.0f m)" % (scene.journey.driven_metres - driven_before_cuts))
	check(scene.journey.cash_cents > cash_before_cuts and scene.journey.road_pay_cents > 0, "Cuts credited road pay ($%d.%02d)" % [scene.journey.road_pay_cents / 100, scene.journey.road_pay_cents % 100])
	check(scene.journey.day > 1 or scene.journey.hour != hour_before_cuts, "Cuts advanced the scaled clock")
	check(not scene.journey.stamps.has("pismo"), "A cut never earns its own photograph")
	check(scene.journey.active_scene == "sf", "Switched to the Fort Point road")

	# 6. Reach Fort Point by proximity (within 45 m of the viewpoint).
	var fp_pos: Vector3 = scene.extra_anchor("sf/fort-point", "viewpoint")
	scene.walker.place(Vector3(fp_pos.x, scene.town.footing.floor_height_at(fp_pos), fp_pos.z + 10.0))
	await process_frame
	check(scene.journey.preview_stamps.get("fort-point", false), "Fort Point earned by proximity")
	check(scene.journey.last_notice.contains("Golden Gate Bridge · Fort Point") and scene.journey.last_notice.contains("7 to photograph the bay"), "Fort Point notice matches: " + scene.journey.last_notice)
	check(scene.journey.active_pin().venue == "sf/golden-gate" and scene.journey.active_pin().letter == "H", "Pin updated to 775 Bush Street hotel")

	# 7. N leaves the model street for the real Bush Street, without a stamp: the hotel has still to be entered.
	check(scene.journey.active_pin().elsewhere and scene.journey.can_advance_cut(), "The hotel stands in another town than Fort Point")
	_press(scene, "advance")
	for i in 600:
		await process_frame
		if not scene.hud.curtain.busy and scene.journey.active_scene == "sf_bush": break
	check(scene.journey.active_scene == "sf_bush" and scene.town.folder == "res://data/story/sf_bush", "N arrives on Bush Street")
	check(scene.journey.earned_preview_count() == 16, "Arriving on Bush Street is not yet a stay")
	var kerb: Vector3 = scene.venue_anchor("sf/golden-gate", "bay")
	check(kerb.is_finite() and scene.walker.body.distance_to(kerb) < 90.0, "One arrives up the street from the hotel (%.0f m)" % scene.walker.body.distance_to(kerb))
	check(absf(scene.ride.car.position.y - scene.town.footing.floor_height_at(scene.ride.car.position)) < 0.3, "The car stands on Bush Street")
	scene.ride.enter(scene.camera)
	check(scene.ride.go(kerb), "The car finds its own way to the kerb before the hotel")
	scene.ride.driver.release()
	scene.ride.leave()

	# 8. Check in, walk upstairs and see the last view.
	var desk_pos: Vector3 = scene.venue_anchor("sf/golden-gate", "desk")
	scene.walker.place(scene.venue_anchor("sf/golden-gate", "room"))
	check(scene.walker.body.y > desk_pos.y + 2.8 and scene._nearest_interaction().is_empty(), "The lobby desk cannot be used through the guest room floor")
	scene.walker.place(scene.venue_anchor("sf/golden-gate", "checkin"))
	_press(scene, "use")
	check(scene.journey.checked_in_venues.has("sf/golden-gate") and not scene.journey.end_card_open, "The desk gives the guest a key")
	check(scene.journey.last_notice.contains("key"), "Ellis points out the stairs")
	scene.walker.place(scene.venue_anchor("sf/golden-gate", "room"))
	scene._step_line(DT)
	check(not scene.journey.end_card_open, "The room still has a view to find")
	var window: Vector3 = scene.venue_anchor("sf/golden-gate", "window")
	window.y = scene.walker.body.y
	scene.walker.place(window)
	for i in 5:
		scene._step_line(DT)
		await process_frame
	check(scene.journey.preview_stamps.get("bush", false), "The view earned the hotel stamp")
	check(scene.journey.earned_preview_count() == 17, "All 17 preview flags earned (%d/17)" % scene.journey.earned_preview_count())
	check(scene.journey.stamps.has("bush"), "The final room is stamped")
	check(scene.journey.end_card_open, "End card opened at the window")
	check(scene.journey.current_card().body.contains("/ 16 stops"), "End card counts the inlet and PCH together")

	# 9. Close end card -> free roam -> player can still move freely.
	_press(scene, "skip")
	check(not scene.journey.end_card_open and scene.journey.free_roam, "Closed end card into free roam")
	scene.journey.hour = 23.0
	scene._sync_clock_light(true)
	await process_frame
	var hotel = scene.shells["sf/golden-gate"].root
	check(not scene.rig.sun.visible and hotel._on, "Bush Street switches on its lamps at night")
	var night: int = scene.journey.day
	scene.walker.place(scene.venue_anchor("sf/golden-gate", "bedside"))
	_press(scene, "use")
	await process_frame
	check(scene.journey.day == night + 1 and absf(scene.clock.hour - 7.0) < 0.01 and scene.rig.sun.visible and not hotel._on, "Hotel sleep wraps midnight and restores morning sunlight")
	var roam_start: Vector3 = scene.walker.body
	# The west wall is solid. Walk down the passage beside the mattress
	# toward the guest-room door in the hotel's frame.
	var door_after_sleep: Vector3 = scene.venue_anchor("sf/golden-gate", "room_door")
	check(_walk(scene, door_after_sleep) < 0.32, "Walk from the bedside to the door after sleep")
	check(scene.walker.body.distance_to(roam_start) > 1.4, "Player moves freely in free roam")

	# 10. Save & reload under story's own save prefix; verify no duplicate charge after reload and Bixby save untouched.
	var cash_before_reload: int = scene.journey.cash_cents
	var road_pay_before_reload: int = scene.journey.road_pay_cents
	check(scene.keep.write("auto", scene.snapshot()), "Story save written")
	scene.free()
	scene = _open_story(save_prefix)
	await process_frame
	check(scene.journey.earned_preview_count() == 17 and scene.journey.free_roam, "Reloaded story preserves 17 preview flags and free roam")
	check(scene.clock.latitude == scene.journey.scene_spec().latitude and scene.rig.sun_direction.distance_to(scene.clock.sun()) < 0.001, "Reload uses the hotel's latitude before the next sun step")
	check(scene.journey.cash_cents == cash_before_reload and scene.journey.road_pay_cents == road_pay_before_reload, "Reloaded story preserves wallet balance and road pay")
	var dup_after_reload: Dictionary = scene.journey.pay_order("sm/bubueys")
	check(not dup_after_reload.ok and dup_after_reload.get("already_paid", false), "Reloaded story still blocks duplicate breakfast charge")
	scene.free()

	# 10. Regression tests for Bugs (a), (b), (d): failed road load preserves old scene & allows retry,
	#     reload on Highway 1 restores road & stretch cleanly, and ears.settle() leaves nothing behind on the road.
	var road_save_prefix := save_dir.path_join("story-road")
	scene = _open_story(road_save_prefix)
	await process_frame
	while scene.journey.card_open(): _press(scene, "skip")
	# Advance to the stop right before Big Sur (gorda -> next cut enters big_sur).
	scene.journey.preview_stamps["berkeley"] = true
	for cp_id in ["incline", "pch", "cross-creek", "santa-barbara", "pismo", "piedras-blancas", "ragged-point", "gorda"]:
		scene.journey.preview_stamps[cp_id] = true
	check(scene.journey.active_pin().id == "julia-pfeiffer" and scene.journey.active_pin().scene == "big_sur", "Next cut targets big_sur")
	# Bug (b): simulate offline/missing stretch on cut into big_sur -> old scene stays intact & playable, plain notice shown.
	var saved_stretches: String = str(scene.journey.data.scenes.big_sur.stretches)
	scene.journey.data.scenes.big_sur.stretches = "res://data/does_not_exist"
	scene.road_load_timeout_ms = 200
	var sm_shells_before: int = scene.shells.size()
	var sm_town_before = scene.town
	_press(scene, "advance")
	await _curtain(scene)
	check(scene.journey.active_scene == "sm" and scene.road == null, "Failed Big Sur load kept active_scene on sm")
	check(scene.shells.size() == sm_shells_before and scene.town == sm_town_before and scene.shells["sm/dewey"].drawn(), "Failed Big Sur load preserved old scene shells and town")
	check(not scene.journey.preview_stamps.get("julia-pfeiffer", false), "Failed Big Sur load did not advance checkpoint")
	check(scene.hud._notice.contains("Could not load Highway 1"), "Failed Big Sur load showed plain notice: " + scene.hud._notice)
	# Restore valid stretches and retry pressing N -> succeeds into Big Sur!
	scene.journey.data.scenes.big_sur.stretches = saved_stretches
	scene.road_load_timeout_ms = 60000
	_press(scene, "advance")
	await _curtain(scene)
	var falls := "mcway" if FileAccess.file_exists(saved_stretches.path_join("mcway/town/town.json")) else "point_sur"
	check(scene.journey.active_scene == "big_sur" and scene.road != null and scene.road.here != null and scene.road.here.id == falls, "Retry into Big Sur succeeded on %s" % falls)
	# Bug (d): ears.settle() leaves zero stale SM places/rooms on Highway 1.
	check(scene.ears.places.is_empty() and not scene.ears.acoustics.has_rooms(), "ears.settle() left stale places or rooms on Highway 1")
	# Bug (a): save while on Highway 1 and reload -> restores big_sur + stretch + position cleanly.
	var road_pos: Vector3 = scene.walker.body
	check(scene.keep.write("auto", scene.snapshot()), "Highway 1 save written")
	scene.free()
	scene = _open_story(road_save_prefix)
	await process_frame
	while scene._restoring_road: await process_frame
	check(scene.journey.active_scene == "big_sur" and scene.road != null and scene.road.here != null and scene.road.here.id == falls, "Reload on Highway 1 restored big_sur and %s" % falls)
	check(scene.walker.body.distance_to(road_pos) < 2.0, "Reload on Highway 1 preserved position")
	var trip: Dictionary = scene.snapshot()
	scene.free()

	# Run the page's deferred restore on a fresh opening scene, with the road initially unavailable.
	scene = _open_story(save_dir.path_join("offline"))
	scene.keep.write("auto", trip)
	scene.kept = trip
	scene.journey.restore(trip.journey)
	scene._restoring_road = true
	_press(scene, "photo")
	check(scene.journey.photos == trip.journey.photos, "Input behind the restore curtain cannot change the trip")
	scene.journey.data.scenes.big_sur.stretches = "res://data/does_not_exist"
	await scene._restore_road_async(trip, "big_sur", trip.stretch, trip.at)
	scene._save_now()
	check(scene._retry_restore.is_valid() and scene._aside_save.is_empty(), "A listed but offline road stays on N rather than becoming a missing save")
	check(not scene._can_save() and scene.keep.read("auto", {}).get("stretch") == trip.stretch, "An offline reload cannot overwrite the saved stretch with the opening town")
	scene.journey.data.scenes.big_sur.stretches = saved_stretches
	_press(scene, "advance")
	_press(scene, "advance")
	await _curtain(scene)
	while scene._restoring_road: await process_frame
	check(scene._can_save() and scene.road != null and scene.road.here.id == trip.stretch and scene.walker.body.distance_to(trip.at) < 2.0, "Retry reopens the saved stretch and position")
	check(scene.journey.preview_stamps == trip.journey.preview_stamps and scene.journey.cash_cents == trip.journey.cash_cents, "Retry does not advance a cut or change the wallet")
	scene.free()

	await _the_sea(save_dir)

	# Clean up test save folder.
	if DirAccess.dir_exists_absolute(save_dir):
		for f in DirAccess.get_files_at(save_dir):
			DirAccess.remove_absolute(save_dir.path_join(f))
		DirAccess.remove_absolute(save_dir)

	# Verify existing Bixby saves untouched.
	var bixby_after_exists := FileAccess.file_exists(bixby_save)
	var bixby_after_bytes := FileAccess.get_file_as_bytes(bixby_save) if bixby_after_exists else PackedByteArray()
	check(bixby_after_exists == bixby_existed and bixby_after_bytes == bixby_bytes, "Existing Bixby save untouched")

	if ok:
		print("STORY OK, %d checks" % checks)
	quit(0 if ok else 1)

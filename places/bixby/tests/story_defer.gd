extends SceneTree
## Headless tests for Step A deferrals and Codex Astra findings (a-f) on real scenes, real PCKs, and real Later queues:
## - a (P1): Saved `pm` identity preserved on offline/corrupt restore + background retry; `8` does not claim success or save on `_be()` failure.
## - b (P1): Real overlapping-lifetime PCKs (`sm_parked.pck` at its own disjoint path + `defender_110.pck`) keep destination car files readable after dropping `sm_parked.pck`.
## - c (P1): Real `Later` request owned by town (`sm_streets`): turning back from `_olympic` does NOT cancel `sm_parked` while `_mid` needs it; retreating from all parts cancels and allows re-asking.
## - d (P1): Good `sm_street` + good cars + broken `sm_houses` leaves ZERO posts/walls/car boxes in footing while resting, and commits them once when whole.
## - e (P2): `sm_bubueys` builds VW once `sm_parked` arrives after opening, and caches wear textures by path (1 texture across all wall.jpg materials).
## - f (P2): Deferred `Bank.open_later()` + `Voices.play()` plays a one-shot clip arriving within 150 ms (skips if > 150 ms), and `Heard` prefetches car & café one-shots.

const Thicket := preload("res://addons/anka_world/planting/thicket.gd")
const Growth := preload("res://addons/anka_world/planting/growth.gd")
const Bits := preload("res://addons/anka_world/display/bits.gd")
const Later := preload("res://addons/anka_world/onward/later.gd")
const Bank := preload("res://addons/anka_world/audio/bank.gd")
const Voices := preload("res://addons/anka_world/audio/voices.gd")
const LotCars := preload("res://addons/anka_world/streets/lot_cars.gd")
const Heard := preload("res://story/heard.gd")
const Bubueys := preload("res://story/places/sm_bubueys.gd")
const Streets := preload("res://story/places/sm_streets.gd")

var ok := true
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good:
		return
	ok = false
	push_error("DEFER TEST FAIL: " + what)


class RedirectPart extends "res://story/places/sm_streets.gd".Part:
	var overrides := {}

	func folder(what: String) -> String:
		return overrides[what] if overrides.has(what) else super(what)


class RecordingFooting extends RefCounted:
	var alive := true
	var kerb := 0.15
	var posts_count := 0
	var walls_count := 0
	var boxes_count := 0

	func base(_x: float, _z: float) -> float:
		if not alive: push_error("Touched freed footing!")
		return 0.0

	func floor_height_at(_at: Vector3) -> float:
		if not alive: push_error("Touched freed footing!")
		return 0.0

	func ride(pose: Transform3D, _axles: float, _width: float) -> Transform3D:
		return pose

	func add_posts(rows: Array) -> void: posts_count += rows.size()
	func add_walls(rows: Array) -> void: walls_count += rows.size()
	func add_boxes(rows: Array) -> void: boxes_count += rows.size()


class AheadRecBridge extends RefCounted:
	var counts := {}
	var calls := []
	var prefers := []
	var curtain_events := []
	var pending_before_open := {}
	var polls := {}

	func at(tag: String) -> void:
		calls.append(["at", tag])

	func soon(names: String, urgent: bool) -> void:
		calls.append(["soon", names, urgent])

	func over(names: String) -> void:
		calls.append(["over", names])

	func prefer(names: String) -> void:
		prefers.append(names)
		calls.append(["prefer", names])

	func progress(needed: String) -> Dictionary:
		var p := pending(needed)
		return {"done": 0 if p > 0 else 1, "total": 1}

	func pending(needed: String) -> int:
		var total := 0
		for name in needed.split(" ", false):
			var c := int(counts.get(name, 0))
			if c > 0:
				var n := int(polls.get(name, 0)) + 1
				polls[name] = n
				if n >= 2:
					counts[name] = 0
					c = 0
			total += c
		calls.append(["pending", needed, total])
		return total

	func curtain(open: bool, first_open: bool) -> void:
		curtain_events.append([open, first_open])
		if open:
			pending_before_open = counts.duplicate()


class DelayedClipLater extends Node:
	var asked := {}

	func ask(path: String, then: Callable, away := 0.0) -> void:
		asked[path] = {"then": then, "away": away}

	func deliver(path: String, bytes: PackedByteArray) -> bool:
		if not asked.has(path): return false
		var cb: Callable = asked[path].then
		asked.erase(path)
		return cb.call(bytes)

	func cancel(path: String) -> void: asked.erase(path)
	func leave(_folder: String) -> void: pass


func _pack_dir(src_dir: String, mount_root: String, out_pck: String) -> bool:
	var packer := PCKPacker.new()
	if packer.pck_start(out_pck) != OK: return false
	var queue := [src_dir]
	while not queue.is_empty():
		var cur: String = queue.pop_back()
		var d := DirAccess.open(cur)
		if d == null: continue
		d.list_dir_begin()
		var fn := d.get_next()
		while fn != "":
			if not fn.begins_with("."):
				var full := cur.path_join(fn)
				if d.current_is_dir():
					queue.append(full)
				else:
					var rel := full.substr(src_dir.length()).trim_prefix("/")
					packer.add_file(mount_root.path_join(rel), full)
			fn = d.get_next()
		d.list_dir_end()
	return packer.flush(false) == OK


func _rm_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path): return
	var d := DirAccess.open(path)
	if d:
		d.list_dir_begin()
		var fn := d.get_next()
		while fn != "":
			if not fn.begins_with("."):
				var full := path.path_join(fn)
				if d.current_is_dir(): _rm_tree(full)
				else: DirAccess.remove_absolute(full)
			fn = d.get_next()
		d.list_dir_end()
	DirAccess.remove_absolute(path)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var tmp_dir := OS.get_user_data_dir().path_join("defer_test_" + str(Time.get_ticks_usec()))
	DirAccess.make_dir_recursive_absolute(tmp_dir)

	# 1. Thicket.begin_bits(bits) splits species setup incrementally across steps.
	var th := Thicket.new()
	root.add_child(th)
	if FileAccess.file_exists("res://data/story/sm_plants/planting.json"):
		th.open("res://data/story/sm_plants", {"scene_fog": true, "tasks": 1})
		var g := Growth.new()
		th.take(g, "trees", ["crape", "pepper", "box"])
		var bits := Bits.new()
		th.begin_bits(bits)
		check(not bits.empty(), "begin_bits() queued multiple work units")
		var steps := 0
		while not bits.empty():
			bits.more(0.001)
			steps += 1
			if steps > 50: break
		check(steps >= 3 and th._shapes.size() == 3 and th._pane != null, "begin_bits() built all 3 species incrementally (%d steps)" % steps)
	th.free()

	# 2. P1 a: Saved `pm` identity preserved when `pm` parcel fails/is unavailable, and `8` does not announce success or save when `_be()` fails.
	await _test_a_figure_identity(tmp_dir)

	# 3. P1 b: Real PCKs (`sm_parked.pck` at disjoint `res://assets/cars/sm_parked` + destination `defender_110.pck`)
	#    keep destination car readable after `sm_parked.pck` is dropped.
	_test_b_disjoint_car_packs(tmp_dir)

	# 4. P1 c: Real `Later` queue owned by town (`sm_streets`): turning back from `_olympic` does NOT cancel `sm_parked` while `_mid` needs it.
	_test_c_town_owns_parked_request()

	# 5. P1 d: Good `sm_street` + good cars + broken `sm_houses` leaves ZERO posts/walls/car boxes in footing while resting, then commits once when whole.
	_test_d_atomic_footing_commit(tmp_dir)

	# 6. P2 e: `sm_bubueys` builds VW when `sm_parked` arrives after opening, and caches wear textures by path (1 texture, not 14).
	_test_e_bubueys_vw_and_wear_cache(tmp_dir)

	# 7. P2 f: Deferred `Bank.open_later()` + `Voices.play()` plays one-shot clip arriving within 150 ms (skips > 150 ms), and `Heard` prefetches car + café one-shots.
	await _test_f_deferred_oneshot(tmp_dir)

	# 8. Broken sm_plants retry + synchronous tree exit during Thicket.begin_bits() with real PCK drop.
	_test_sm_plants_resilience(tmp_dir)

	# 9. F2: Santa Monica occasions mapped (never "sm"), drive dropped on departure and urgently requested on return after Bixby reload.
	await _test_f2_sm_occasions_and_return(tmp_dir)

	# 10. F3: Evening save on Dewey Street and Bush Street asks & waits for "evening" behind curtain BEFORE first picture.
	await _test_f3_evening_restore(tmp_dir)

	_rm_tree(tmp_dir)
	await process_frame
	print("DEFER TEST: %s (%d checks)" % ["PASS" if ok else "FAIL", checks])
	quit(0 if ok else 1)


func _test_a_figure_identity(tmp_dir: String) -> void:
	var save_dir := tmp_dir.path_join("save_a")
	DirAccess.make_dir_recursive_absolute(save_dir)
	var packed: PackedScene = load("res://story.tscn")
	var scene := packed.instantiate()
	scene.saves = save_dir.path_join("story-a")
	root.add_child(scene)
	await process_frame
	# Simulate a saved trip naming `pm` while `pm` is NOT mounted (mark dropped so Later.whole is false).
	var pm_folder := "res://assets/people/players/pm"
	Later._dropped[pm_folder] = true
	Later._mounted_files.erase(pm_folder)
	# Use a real Later pointing at a non-listening local port so fetch fails cleanly.
	var dead_later := Later.new()
	dead_later.from = "http://127.0.0.1:1/parts"
	scene.add_child(dead_later)
	scene.later = dead_later
	scene.road_load_timeout_ms = 250
	var saved_trip: Dictionary = scene.snapshot()
	saved_trip["who"] = "pm"
	scene.keep.write("auto", saved_trip)
	await scene._restore_road_async(saved_trip, "sm", "", saved_trip.at)
	# Must NOT overwrite saved `who == "pm"` on snapshot or autosave!
	var snap_after: Dictionary = scene.snapshot()
	check(snap_after.get("who") == "pm", "P1 a: snapshot() kept saved identity pm while pm parcel unavailable (got %s)" % snap_after.get("who"))
	scene._save_now()
	var disk_after: Dictionary = scene.keep.read("auto", {})
	check(disk_after.get("who") == "pm", "P1 a: autosave did not overwrite saved pm with pf (got %s)" % disk_after.get("who"))
	# Pressing 8 when pm is unavailable must NOT announce success ("Someone else takes the trip") and must say plainly it has not come yet.
	scene.hud._notice = ""
	scene._switch_figure("pm")
	check(not scene.hud._notice.contains("Someone else takes the trip"), "P1 a: 8 did not announce false success when pm unavailable: " + scene.hud._notice)
	check(scene.hud._notice.to_lower().contains("not come"), "P1 a: 8 said plainly the other traveller has not come yet: " + scene.hud._notice)
	# Also verify corrupt rig (_be() returns false) does NOT announce success or overwrite save.
	var bad_fig_dir := tmp_dir.path_join("bad_pm")
	DirAccess.make_dir_recursive_absolute(bad_fig_dir)
	FileAccess.open(bad_fig_dir.path_join("player.json"), FileAccess.WRITE).store_string("{}")
	var old_fmt: String = scene.figure_fmt
	scene.figure_fmt = bad_fig_dir.get_base_dir().path_join("bad_%s")
	Later._dropped.erase(bad_fig_dir)
	scene.hud._notice = ""
	scene._switch_figure("pm")
	check(scene.who == "pf" and not scene.hud._notice.contains("Someone else takes the trip"), "P1 a: broken rig did not claim success: " + scene.hud._notice)
	check(scene.snapshot().get("who") == "pm", "P1 a: broken rig kept saved pm identity")
	scene.figure_fmt = old_fmt
	# Now simulate pm arriving later: background retry opens pm automatically and clears _saved_who!
	Later._dropped.erase(pm_folder)
	Later._mounted_files.erase(pm_folder)
	scene._figure_rests = 0
	scene._figure_bringing = false
	scene._tend_figure()
	check(scene.who == "pm" and scene._saved_who == "", "P1 a: background retry opened pm once parcel arrived (who=%s saved=%s)" % [scene.who, scene._saved_who])
	scene.free()


func _test_b_disjoint_car_packs(tmp_dir: String) -> void:
	# Pack sm_parked at its OWN disjoint path (res://assets/cars/sm_parked) and defender_110 at res://assets/cars/defender_110.
	var sm_stage := tmp_dir.path_join("stage_sm_parked")
	var def_stage := tmp_dir.path_join("stage_def")
	DirAccess.make_dir_recursive_absolute(sm_stage.path_join("defender_110"))
	DirAccess.make_dir_recursive_absolute(def_stage)
	FileAccess.open(sm_stage.path_join("ready"), FileAccess.WRITE).store_string("ok\n")
	FileAccess.open(sm_stage.path_join("defender_110/sheet.json"), FileAccess.WRITE).store_string('{"size":[2.0,4.5,1.9],"from":"sm_parked"}')
	FileAccess.open(def_stage.path_join("sheet.json"), FileAccess.WRITE).store_string('{"size":[2.0,4.5,1.9],"from":"defender_full"}')
	var sm_pck := tmp_dir.path_join("sm_parked_real.pck")
	var def_pck := tmp_dir.path_join("defender_real.pck")
	check(_pack_dir(sm_stage, "res://_test_cars_b/sm_parked", sm_pck), "P1 b: packed real sm_parked.pck")
	check(_pack_dir(def_stage, "res://_test_cars_b/defender_110", def_pck), "P1 b: packed real defender_110.pck")
	# Mount sm_parked first, then mount destination defender_110 while sm_parked is still live, then drop sm_parked.
	check(Later._mount_pack_file("res://_test_cars_b/sm_parked", [{"proof": "ready"}], sm_pck), "P1 b: mounted sm_parked.pck")
	check(Later._mount_pack_file("res://_test_cars_b/defender_110", [{"proof": "sheet.json"}], def_pck), "P1 b: mounted defender_110.pck")
	Later.drop_pack("res://_test_cars_b/sm_parked")
	var txt := FileAccess.get_file_as_string("res://_test_cars_b/defender_110/sheet.json")
	check(txt.contains("defender_full"), "P1 b: destination defender_110/sheet.json remains readable after dropping sm_parked (got '%s')" % txt)
	Later.drop_pack("res://_test_cars_b/defender_110")
	# Verify LotCars accepts an Array of shelves (resolving real cars from both res://assets/cars and res://assets/cars/sm_parked).
	var lc_script: Script = LotCars
	var has_car_dir := lc_script.get_script_method_list().any(func(m): return str(m.name) == "car_dir")
	var found_dir: String = lc_script.call("car_dir", ["res://assets/cars", Streets.PARKED_PARCEL], "vw_t1") if has_car_dir else ""
	check(found_dir.ends_with("vw_t1") and FileAccess.file_exists(found_dir.path_join("sheet.json")), "P1 b: LotCars.car_dir resolves car across disjoint shelves")


func _test_c_town_owns_parked_request() -> void:
	var st := Streets.new()
	root.add_child(st)
	var real_later := Later.new()
	real_later.from = "http://127.0.0.1:1/parts"
	real_later.set_process(false) # Keep queued requests in real _wait without hitting network.
	root.add_child(real_later)
	st.later = real_later
	# Force parked parcel to be considered unmounted so town asks for it.
	Later._dropped[Streets.PARKED_PARCEL] = true
	Later._mounted_files.erase(Streets.PARKED_PARCEL)
	# Two parts: _mid near eye (100 m), _olympic just inside ASKS (800 m).
	var p_mid := Streets.Part.new()
	p_mid.of = st; p_mid.word = "_mid"; p_mid.way = PackedVector2Array([Vector2(100, 0)])
	var p_oly := Streets.Part.new()
	p_oly.of = st; p_oly.word = "_olympic"; p_oly.way = PackedVector2Array([Vector2(800, 0)])
	st.parts = [p_mid, p_oly]
	# Approach both so both are asked and sm_parked is queued in real_later._wait.
	st._tend(Vector3(0, 0, 0))
	var pck_key := Streets.PARKED_PARCEL + ".pck"
	check(real_later._wait.has(pck_key) or real_later._busy.has(pck_key), "P1 c: sm_parked queued in real Later when approaching _mid/_olympic")
	# Move back to x = -300: now _olympic is 1100 m (> ASKS+150=1050) while _mid is 400 m (< ASKS).
	st._tend(Vector3(-300, 0, 0))
	check(real_later._wait.has(pck_key) or real_later._busy.has(pck_key), "P1 c: retreating from _olympic did NOT cancel sm_parked while _mid still needs it")
	check(not p_oly._asked, "P1 c: _olympic forgot its own request")
	# Now move far from ALL parts (x = -2000): sm_parked IS cancelled cleanly.
	st._tend(Vector3(-2000, 0, 0))
	check(not real_later._wait.has(pck_key) and not real_later._busy.has(pck_key), "P1 c: retreating from all parts cancels sm_parked")
	# Approach _mid again: sm_parked MUST be re-queued!
	st._tend(Vector3(0, 0, 0))
	check(real_later._wait.has(pck_key) or real_later._busy.has(pck_key), "P1 c: approaching _mid again re-queues sm_parked")
	Later._dropped.erase(Streets.PARKED_PARCEL)
	st.free()
	real_later.free()


func _test_d_atomic_footing_commit(tmp_dir: String) -> void:
	var st := Streets.new()
	var foot := RecordingFooting.new()
	st._footing = foot
	root.add_child(st)
	var bad_houses := tmp_dir.path_join("bad_houses_d")
	DirAccess.make_dir_recursive_absolute(bad_houses)
	FileAccess.open(bad_houses.path_join("index.json"), FileAccess.WRITE).store_string("{corrupt")
	var part := RedirectPart.new()
	part.of = st
	part.word = "_mid"
	part.brings = ["sm_street", "sm_houses"]
	# GOOD sm_street (real posts, walls, parked cars) + BROKEN sm_houses!
	part.overrides = {"sm_street": "res://data/story/sm_street", "sm_houses": bad_houses}
	part.grow(INF)
	check(not part.whole() and part.resting(), "P1 d: part with good street + broken houses failed and rests")
	check(foot.posts_count == 0 and foot.walls_count == 0 and foot.boxes_count == 0,
		"P1 d: failed part added ZERO invisible solids to footing (posts=%d walls=%d boxes=%d)" % [foot.posts_count, foot.walls_count, foot.boxes_count])
	# Now fix sm_houses -> rebuilds whole and commits posts, walls, boxes ONCE!
	part.overrides = {"sm_street": "res://data/story/sm_street", "sm_houses": "res://data/story/sm_houses"}
	part.rests = 0
	part.grow(INF)
	check(part.whole() and foot.posts_count > 0 and foot.walls_count > 0 and foot.boxes_count > 0,
		"P1 d: whole part committed solids once (posts=%d walls=%d boxes=%d)" % [foot.posts_count, foot.walls_count, foot.boxes_count])
	var p1 := foot.posts_count; var w1 := foot.walls_count; var b1 := foot.boxes_count
	part.shut()
	part._left = false
	part.rests = 0
	part.grow(INF)
	check(foot.posts_count == p1 and foot.walls_count == w1 and foot.boxes_count == b1,
		"P1 d: rebuilding shut part does not duplicate solids")
	st.free()


func _test_e_bubueys_vw_and_wear_cache(tmp_dir: String) -> void:
	# Wear texture cache: calling _picture("wall.jpg") repeatedly returns the SAME Texture2D object.
	var bub := Bubueys.new()
	var t1 := bub._picture("wall.jpg")
	var t2 := bub._picture("wall.jpg")
	check(t1 != null and t1 == t2, "P2 e: sm_bubueys._picture() caches wear Texture2D by path (same instance)")
	# VW arrival after sm_bubueys opens: build _cars() with a shelf where vw_t1 is missing, then supply vw_t1 and verify VW appears.
	var court := Node3D.new()
	bub.court = court
	bub.add_child(court)
	bub.place = {"cars": [{"car": "vw_t1", "at": [-9.7, 3.3], "turn": -90, "paint": "#d8cfb4"}]}
	if "car_shelves" in bub:
		bub.car_shelves = [tmp_dir.path_join("empty_cars")]
		bub._cars()
		var before_node := court.get_node_or_null("Parked")
		check(bub._cars_missing, "P2 e: sm_bubueys tracks missing VW when sm_parked has not arrived yet")
		# Now supply real shelf with vw_t1 and tick _process()!
		bub.car_shelves = ["res://assets/cars"]
		bub._process(0.016)
		var after_node := court.get_node_or_null("Parked")
		check(not bub._cars_missing and after_node != null and after_node.get_child_count() > 0,
			"P2 e: VW appears in Bubuey's once sm_parked arrives")
	else:
		check(false, "P2 e: sm_bubueys does not support late VW arrival when sm_parked arrives after opening")
	bub.free()


func _test_f_deferred_oneshot(tmp_dir: String) -> void:
	# Read a real clip's raw bytes from everyday sounds.bin to test Voices.play() on a deferred Bank.
	var idx_path := "res://assets/sounds/everyday/sounds.json"
	var bin_path := "res://assets/sounds/everyday/sounds.bin"
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(idx_path))
	var till_row: Dictionary = meta.clips["till"][0]
	var f := FileAccess.open(bin_path, FileAccess.READ)
	f.seek(int(till_row.at))
	var till_bytes := f.get_buffer(int(till_row.bytes))
	f.close()

	var dl := DelayedClipLater.new()
	root.add_child(dl)
	var bank := Bank.open_later(idx_path, "res://assets/sounds/everyday/clips", dl)
	var voices := Voices.new()
	root.add_child(voices)
	voices.setup(bank)
	# Play "till" BEFORE it is loaded, then deliver bytes within 150 ms -> must play!
	voices.play("till", 58.0, Vector3.ZERO)
	var clip_path := "res://assets/sounds/everyday/clips/till_0.bin"
	check(dl.asked.has(clip_path), "P2 f: deferred Voices.play('till') requested till_0.bin")
	dl.deliver(clip_path, till_bytes)
	var played_fast := voices._placed.any(func(p): return p.stream != null)
	check(played_fast, "P2 f: one-shot 'till' played when bytes arrived within 150 ms")

	# Test late arrival (> 150 ms): must NOT play stale one-shot!
	var bank2 := Bank.open_later(idx_path, "res://assets/sounds/everyday/clips", dl)
	var voices2 := Voices.new()
	root.add_child(voices2)
	voices2.setup(bank2)
	voices2.play("till", 58.0, Vector3.ZERO)
	OS.delay_msec(180)
	dl.deliver(clip_path, till_bytes)
	var played_late := voices2._placed.any(func(p): return p.stream != null)
	check(not played_late, "P2 f: stale one-shot (> 150 ms) is NOT played late")

	# Check Heard proactively prefetches car one-shots (indicator/wiper) and till when café bank arrives.
	var heard := Heard.new()
	root.add_child(heard)
	var b_h = heard.open_deferred_everyday(dl)
	heard.bank = b_h
	check(dl.asked.is_empty(), "P2 f: zero audio clips fetched before hear()")
	if heard.has_method("prefetch_cafe"):
		heard.prefetch_cafe()
		check(dl.asked.has(clip_path), "P2 f: Heard.prefetch_cafe() prefetches 'till' with the café")
	else:
		check(false, "P2 f: Heard lacks prefetch_cafe() to bring café clips ahead of trigger")
	# Also verify Heard.prefetch_everyday() (called on first hear()) prefetches car one-shots (indicator, wiper).
	var ind_path := "res://assets/sounds/everyday/clips/indicator_0.bin"
	var wip_path := "res://assets/sounds/everyday/clips/wiper_0.bin"
	heard.prefetch_everyday()
	check(dl.asked.has(ind_path) and dl.asked.has(wip_path), "P2 f: Heard.prefetch_everyday() prefetches car one-shots indicator/wiper")
	heard.free()
	voices.free()
	voices2.free()
	dl.free()


func _test_sm_plants_resilience(tmp_dir: String) -> void:
	if not FileAccess.file_exists("res://data/story/sm_plants/planting.json"): return
	var bad_plants := tmp_dir.path_join("bad_plants")
	DirAccess.make_dir_recursive_absolute(bad_plants)
	DirAccess.copy_absolute("res://data/story/sm_plants/planting.json", bad_plants.path_join("planting.json"))
	DirAccess.copy_absolute("res://data/story/sm_plants/trees.json", bad_plants.path_join("trees.json"))
	var st_pl := Streets.new()
	var foot := RecordingFooting.new()
	st_pl._footing = foot
	st_pl.plants_folder = bad_plants + "/"
	root.add_child(st_pl)
	st_pl._tend_plants(true)
	check(not st_pl._plants_done and st_pl.plants_resting() and st_pl.trees == null, "Broken sm_plants rests and cleans up")
	st_pl.plants_folder = Streets.PLANTS
	st_pl._plants_rests = 0
	st_pl._tend_plants(true)
	check(st_pl._plants_done and st_pl.trees != null and st_pl.shrubs != null and st_pl.hedges != null, "Fixed sm_plants builds whole")
	st_pl.free()

	# Synchronous tree exit during Thicket.begin_bits() before footing is emptied.
	var st_exit := Streets.new()
	var exit_foot := RecordingFooting.new()
	st_exit._footing = exit_foot
	st_exit.plants_folder = Streets.PLANTS
	root.add_child(st_exit)
	st_exit._tend_plants(false)
	if st_exit.trees == null and not st_exit._plant_bits.empty():
		st_exit._plant_bits.more(0.0)
	var t_ref := st_exit.trees
	check(st_exit._plants_begun and not st_exit._plants_done, "sm_plants is half-built before tree exit")
	root.remove_child(st_exit)
	exit_foot.alive = false
	check(st_exit._exited and st_exit._plant_bits.empty(), "Tree exit dropped _plant_bits synchronously")
	if t_ref != null:
		check(t_ref._exited and not t_ref._preparing, "Tree exit stopped Thicket.begin_bits() synchronously")
		t_ref.follow(Vector3.ZERO)
	st_exit.free()


func _test_f2_sm_occasions_and_return(tmp_dir: String) -> void:
	var save_dir := tmp_dir.path_join("save_f2")
	DirAccess.make_dir_recursive_absolute(save_dir)
	var packed: PackedScene = load("res://story.tscn")
	var scene := packed.instantiate()
	scene.saves = save_dir.path_join("story-f2")
	root.add_child(scene)
	await process_frame
	var stub := AheadRecBridge.new()
	stub.counts = {"drive": 10, "town": 8, "bubueys": 12, "big_sur": 0, "sf_bush": 0, "evening": 0}
	scene.ahead.enabled = true
	scene.ahead.bridge = stub
	# Simulate being on Highway 1 (Bixby) after a reload where `drive` was deferred.
	scene._mounted_scene = "big_sur"
	scene.journey.active_scene = "big_sur"
	scene._ahead_step()
	var dropped_drive := stub.calls.any(func(c): return c[0] == "over" and str(c[1]).split(" ").has("drive"))
	check(dropped_drive, "F2: leaving SM for big_sur releases 'drive' via ahead.over(): %s" % [stub.calls])
	stub.calls.clear()
	stub.polls.clear()
	stub.counts["drive"] = 10
	# Return from Bixby to Santa Monica (Dewey Street): must ask urgently for 'drive' (NEVER 'sm') and wait until 0 pending!
	scene._travel("sm", "", Vector3.INF, false, "sm/dewey")
	for _i in 240:
		await process_frame
		if not scene.hud.curtain.busy and not scene._travelling and scene._mounted_scene == "sm":
			break
	var asked_sm := stub.calls.any(func(c): return c[0] == "soon" and str(c[1]).split(" ").has("sm"))
	var asked_drive := stub.calls.any(func(c): return c[0] == "soon" and bool(c[2]) == true and str(c[1]).split(" ").has("drive"))
	check(not asked_sm, "F2: returning to Santa Monica must NEVER ask for unrecorded occasion 'sm': %s" % [stub.calls])
	check(asked_drive, "F2: returning from Bixby to SM Dewey must urgently ask for 'drive': %s" % [stub.calls])
	check(int(stub.counts.get("drive", -1)) == 0, "F2: curtain must wait until deferred 'drive' finishes compiling (left=%d)" % int(stub.counts.get("drive", -1)))
	# Return to Bubuey's from sf_bush: must ask for 'bubueys' (and 'town'), never 'sm'.
	stub.calls.clear()
	stub.polls.clear()
	stub.counts["bubueys"] = 12
	stub.counts["town"] = 8
	scene._mounted_scene = "sf_bush"
	scene.journey.active_scene = "sf_bush"
	scene._travel("sm", "", Vector3.INF, false, "sm/bubueys")
	for _i in 240:
		await process_frame
		if not scene.hud.curtain.busy and not scene._travelling and scene._mounted_scene == "sm":
			break
	var asked_bub := stub.calls.any(func(c): return c[0] == "soon" and bool(c[2]) == true and str(c[1]).split(" ").has("bubueys"))
	check(asked_bub, "F2: returning to SM Bubuey's must urgently ask for 'bubueys': %s" % [stub.calls])
	scene.free()


func _test_f3_evening_restore(tmp_dir: String) -> void:
	var save_dir := tmp_dir.path_join("save_f3")
	DirAccess.make_dir_recursive_absolute(save_dir)
	var packed: PackedScene = load("res://story.tscn")
	# 1. Evening save on Dewey Street (20:30, sun < 0 deg, not afar, no parcels): _restore must defer and wait for 'evening' BEFORE curtain opens!
	var s1 := packed.instantiate()
	s1.saves = save_dir.path_join("story-f3-dewey")
	root.add_child(s1)
	await process_frame
	s1.journey.trip.hour = 20.5
	s1._sync_clock_light(true)
	var dewey_eve: Dictionary = s1.snapshot()
	var stub1 := AheadRecBridge.new()
	stub1.counts = {"drive": 0, "evening": 15}
	s1.ahead.enabled = true
	s1.ahead.bridge = stub1
	s1._restore(dewey_eve)
	for _i in 240:
		await process_frame
		if not s1._restoring_road and stub1.curtain_events.any(func(e): return bool(e[0])):
			break
	var asked_eve_dewey := stub1.calls.any(func(c): return c[0] == "soon" and bool(c[2]) == true and str(c[1]).split(" ").has("evening"))
	check(asked_eve_dewey, "F3: evening save on Dewey Street must urgently ask for 'evening' before first picture: %s" % [stub1.calls])
	check(int(stub1.pending_before_open.get("evening", -1)) == 0, "F3: Dewey evening save must hold curtain until 'evening' reaches 0 pending (at open=%s)" % [stub1.pending_before_open])
	s1._save_now()
	check(stub1.prefers.any(func(p): return str(p).split(" ").has("evening")), "F3: saving in the evening records 'evening' in ahead.prefer(): %s" % [stub1.prefers])
	s1.free()

	# 2. Evening save at Bush Street (20:30): _restore_road_async must ask & wait for BOTH 'sf_bush' and 'evening' BEFORE curtain opens!
	var s2 := packed.instantiate()
	s2.saves = save_dir.path_join("story-f3-bush")
	root.add_child(s2)
	await process_frame
	var bush_eve: Dictionary = dewey_eve.duplicate(true)
	bush_eve.journey["active_scene"] = "sf_bush"
	bush_eve["at"] = Vector3(-88.0, 51.9, 37.8)
	var stub2 := AheadRecBridge.new()
	stub2.counts = {"sf_bush": 10, "evening": 15}
	s2.ahead.enabled = true
	s2.ahead.bridge = stub2
	s2.journey.restore(bush_eve.journey)
	await s2._restore_road_async(bush_eve, "sf_bush", "", bush_eve.at)
	var asked_eve_bush := stub2.calls.any(func(c): return c[0] == "soon" and bool(c[2]) == true and str(c[1]).split(" ").has("evening"))
	var asked_bush := stub2.calls.any(func(c): return c[0] == "soon" and bool(c[2]) == true and str(c[1]).split(" ").has("sf_bush"))
	check(asked_bush and asked_eve_bush, "F3: evening save at Bush Street must urgently ask for both 'sf_bush' and 'evening': %s" % [stub2.calls])
	check(int(stub2.pending_before_open.get("evening", -1)) == 0 and int(stub2.pending_before_open.get("sf_bush", -1)) == 0,
		"F3: Bush Street evening save must wait for both 'sf_bush' and 'evening' before curtain opens (at open=%s)" % [stub2.pending_before_open])
	s2.free()

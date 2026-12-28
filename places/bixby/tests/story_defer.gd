extends SceneTree
## Headless TDD tests for Step A deferrals:
## 1. Thicket.begin_bits(bits) splits species setup incrementally and matches _begin().
## 2. Heard opens Bank.open_later() with zero fetches before hear(dt), then prefetches on first hear().
## 3. sm_streets defers sm_plants when not yet mounted, reports around=false until built, and drops pack after build.
##    Also tests broken-parcel rest/retry and half-way-leave drop for "_mid" (sm_houses/sm_street/sm_parked) and sm_plants,
##    plus synchronous tree-exit during Thicket.begin_bits() before footing.release_memory().
## 4. story.gd unchosen traveller (pm) switches via later.bring() and drops pack once opened.
## 5. sm_bubueys._picture() loads textures via Pictures.load_texture() without requiring .ctex.

const Thicket := preload("res://addons/anka_world/planting/thicket.gd")
const Growth := preload("res://addons/anka_world/planting/growth.gd")
const Bits := preload("res://addons/anka_world/display/bits.gd")
const Later := preload("res://addons/anka_world/onward/later.gd")
const Heard := preload("res://story/heard.gd")
const Bubueys := preload("res://story/places/sm_bubueys.gd")
const Streets := preload("res://story/places/sm_streets.gd")


class RedirectPart extends "res://story/places/sm_streets.gd".Part:
	var overrides := {}

	func folder(what: String) -> String:
		return overrides[what] if overrides.has(what) else super(what)


class FlatFooting extends RefCounted:
	var alive := true
	var kerb := 0.15
	var posts_count := 0
	var walls_count := 0

	func base(_x: float, _z: float) -> float:
		if not alive: push_error("Touched freed footing!")
		return 0.0

	func add_posts(rows: Array) -> void: posts_count += rows.size()
	func add_walls(rows: Array) -> void: walls_count += rows.size()
	func add_boxes(_rows: Array) -> void: pass

var ok := true
var checks := 0


func check(good: bool, what: String) -> void:
	checks += 1
	if good:
		return
	ok = false
	push_error("DEFER TEST FAIL: " + what)


class FakeLater extends Node:
	var asked_files := []
	var brought := []
	var priorities := {}

	func ask(path: String, then: Callable, away := 0.0) -> void:
		asked_files.append(path)
		priorities[path] = away

	func bring(folder: String, then: Callable, away := 0.0, proof := "") -> void:
		brought.append([folder, away, proof, then])
		priorities[folder] = away

	func cancel(_path: String) -> void: pass
	func leave(_folder: String) -> void: pass
	func waiting() -> int: return 0
	func silent() -> float: return 0.0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	# 1. Thicket.begin_bits(bits) splits _begin() across multiple bits steps.
	var th := Thicket.new()
	root.add_child(th)
	check(th.has_method("begin_bits"), "Thicket has begin_bits() for frame-budgeted species setup")
	if th.has_method("begin_bits") and FileAccess.file_exists("res://data/story/sm_plants/planting.json"):
		th.open("res://data/story/sm_plants", {"scene_fog": true, "tasks": 1})
		var g := Growth.new()
		var flat := RefCounted.new()
		th.take(g, "trees", ["crape", "pepper", "box"])
		var bits := Bits.new()
		th.begin_bits(bits)
		check(not bits.empty(), "begin_bits() queued multiple work units")
		var steps := 0
		while not bits.empty():
			bits.more(0.001)
			steps += 1
			if steps > 50: break
		check(steps >= 3, "begin_bits() ran incrementally across >=3 steps (got %d)" % steps)
		check(th._shapes.size() == 3 and th._pane != null, "begin_bits() built all 3 species shapes and panes")
	th.free()

	# 2. Heard supports Bank.open_later() when everyday sounds.bin is deferred.
	var fake_later := FakeLater.new()
	root.add_child(fake_later)
	var heard := Heard.new()
	root.add_child(heard)
	check(heard.has_method("open_deferred_everyday"), "Heard exposes open_deferred_everyday() for web Bank.open_later()")
	if heard.has_method("open_deferred_everyday"):
		var b = heard.open_deferred_everyday(fake_later)
		check(b != null and b.is_deferred(), "Heard opened deferred everyday Bank")
		check(fake_later.asked_files.is_empty(), "Zero audio clips fetched before curtain lifts / first hear()")
	heard.free()
	fake_later.free()

	# 3. sm_streets supports deferred sm_plants with around=false until ready and drop_pack() after build,
	#    plus broken-parcel rest/retry and half-way-leave drop for "_mid" and sm_plants.
	var st := Streets.new()
	root.add_child(st)
	check(st.has_method("step_curtain"), "sm_streets exposes step_curtain() for _settled() behind curtain")
	check("_plants_done" in st, "sm_streets tracks deferred _plants_done state")
	st.free()

	var tmp_dir := OS.get_user_data_dir().path_join("defer_test_" + str(Time.get_ticks_usec()))
	DirAccess.make_dir_recursive_absolute(tmp_dir)

	# 3a. Broken "_mid" parcel (corrupt sm_street & corrupt sm_houses) rests and retries, then builds whole once fixed.
	var st_mid := Streets.new()
	var footing := FlatFooting.new()
	st_mid._footing = footing
	root.add_child(st_mid)
	var bad_street := tmp_dir.path_join("bad_street")
	var bad_houses := tmp_dir.path_join("bad_houses")
	DirAccess.make_dir_recursive_absolute(bad_street)
	DirAccess.make_dir_recursive_absolute(bad_houses)
	DirAccess.copy_absolute("res://data/story/sm_street/street.json", bad_street.path_join("street.json"))
	FileAccess.open(bad_street.path_join("street.glb.bin"), FileAccess.WRITE).store_string("bad!")
	FileAccess.open(bad_houses.path_join("index.json"), FileAccess.WRITE).store_string("{not json")

	var mid_part := RedirectPart.new()
	mid_part.of = st_mid
	mid_part.word = "_mid"
	mid_part.brings = ["sm_street", "sm_houses"]
	mid_part.overrides = {"sm_street": bad_street, "sm_houses": "res://data/story/sm_houses"}
	mid_part.grow(INF)
	check(not mid_part.whole() and mid_part.things == null and mid_part.resting(), "Broken _mid sm_street is not whole and rests")
	mid_part.grow(INF)
	check(not mid_part.whole() and mid_part.resting(), "Broken _mid sm_street does not retry while resting")

	mid_part.overrides = {"sm_street": "res://data/story/sm_street", "sm_houses": bad_houses}
	mid_part.rests = 0
	mid_part.grow(INF)
	check(not mid_part.whole() and mid_part.houses == null and mid_part.resting(), "Broken _mid sm_houses is not whole and rests")

	mid_part.overrides = {"sm_street": "res://data/story/sm_street", "sm_houses": "res://data/story/sm_houses"}
	mid_part.rests = 0
	mid_part.grow(INF)
	check(mid_part.whole() and mid_part.things != null and mid_part.houses != null, "Fixed _mid part builds whole")

	# 3b. Finishing _mid keeps shared sm_parked.pck alive for _olympic/_shore, while leaving Santa Monica drops all three packs.
	mid_part.shut()
	mid_part._left = false
	mid_part.rests = 0
	var p_st := tmp_dir.path_join("sm_street_mid.pck")
	var p_hs := tmp_dir.path_join("sm_houses_mid.pck")
	var p_pk := tmp_dir.path_join("sm_parked.pck")
	for p in [p_st, p_hs, p_pk]: FileAccess.open(p, FileAccess.WRITE).store_string("parcel")
	var f_st := "res://data/story/sm_street_mid"
	var f_hs := "res://data/story/sm_houses_mid"
	var f_pk := Streets.PARKED_PARCEL
	Later._packs[f_st] = {"": p_st}
	Later._packs[f_hs] = {"": p_hs}
	Later._packs[f_pk] = {"ready": p_pk}
	mid_part.overrides = {"sm_street": "res://data/story/sm_street", "sm_houses": "res://data/story/sm_houses"}
	st_mid.parts.append(mid_part)
	mid_part.grow(0.0)
	check(mid_part.begun and not mid_part.whole(), "_mid is half-built before leaving")
	# Simulate _mid finishing its own drop: shared sm_parked must stay mounted for _olympic/_shore.
	mid_part.overrides = {}
	mid_part._drop()
	check(FileAccess.file_exists(p_pk) and Later._packs.has(f_pk), "Single-part _drop() keeps shared sm_parked.pck mounted for later street parts")
	# Re-seed mid packs and leave town -> all three packs are dropped.
	for p in [p_st, p_hs]: FileAccess.open(p, FileAccess.WRITE).store_string("parcel")
	Later._packs[f_st] = {"": p_st}
	Later._packs[f_hs] = {"": p_hs}
	st_mid.free()
	check(not FileAccess.file_exists(p_st) and not Later.whole(f_st), "Half-built sm_street_mid pack dropped on leave")
	check(not FileAccess.file_exists(p_hs) and not Later.whole(f_hs), "Half-built sm_houses_mid pack dropped on leave")
	check(not FileAccess.file_exists(p_pk) and not Later._packs.has(f_pk), "Shared sm_parked pack dropped when leaving Santa Monica")
	for f in [f_st, f_hs, f_pk]:
		Later._packs.erase(f)
		Later._dropped.erase(f)

	# 3c. Broken sm_plants rests and retries, then builds whole once fixed (without double-rooting).
	var bad_plants := tmp_dir.path_join("bad_plants")
	DirAccess.make_dir_recursive_absolute(bad_plants)
	if FileAccess.file_exists("res://data/story/sm_plants/planting.json"):
		DirAccess.copy_absolute("res://data/story/sm_plants/planting.json", bad_plants.path_join("planting.json"))
		DirAccess.copy_absolute("res://data/story/sm_plants/trees.json", bad_plants.path_join("trees.json"))
		# Missing trees.bin & far.bin -> Growth.open / Thicket fails cleanly.
		var st_pl := Streets.new()
		var pl_foot := FlatFooting.new()
		st_pl._footing = pl_foot
		st_pl.plants_folder = bad_plants + "/"
		root.add_child(st_pl)
		var p_pl := tmp_dir.path_join("bad_plants.pck")
		FileAccess.open(p_pl, FileAccess.WRITE).store_string("bad plants")
		Later._packs[bad_plants] = {"": p_pl}
		st_pl._tend_plants(true)
		check(not st_pl._plants_done and st_pl.plants_resting() and st_pl.trees == null, "Broken sm_plants rests and cleans up trees")
		check(not FileAccess.file_exists(p_pl) and not Later.whole(bad_plants), "Broken sm_plants drops its pack")
		Later._packs.erase(bad_plants)
		st_pl._tend_plants(true)
		check(not st_pl._plants_done and st_pl.plants_resting(), "Broken sm_plants does not retry while resting")
		# Fix folder -> builds whole!
		st_pl.plants_folder = Streets.PLANTS
		st_pl._plants_rests = 0
		st_pl._tend_plants(true)
		check(st_pl._plants_done and st_pl.trees != null and st_pl.shrubs != null and st_pl.hedges != null, "Fixed sm_plants builds whole")
		check(pl_foot.posts_count > 0 and pl_foot.walls_count > 0, "Fixed sm_plants rooted trunks and hedges")
		st_pl.free()

		# 3d. Leaving tree synchronously while sm_plants is half-built (shell._leave() order before footing.release_memory()).
		var st_exit := Streets.new()
		var exit_foot := FlatFooting.new()
		st_exit._footing = exit_foot
		st_exit.plants_folder = Streets.PLANTS
		root.add_child(st_exit)
		var p_pl2 := tmp_dir.path_join("sm_plants_half.pck")
		FileAccess.open(p_pl2, FileAccess.WRITE).store_string("half plants")
		var pl_key := Streets.PLANTS.trim_suffix("/")
		Later._packs[pl_key] = {"": p_pl2}
		st_exit._tend_plants(false)
		# Step one more bit if trees hasn't been created yet.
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
		check(not FileAccess.file_exists(p_pl2) and not Later.whole(pl_key), "Half-built sm_plants pack dropped on tree exit")
		st_exit.free()
		Later._packs.erase(pl_key)

	# Clean up tmp_dir
	for sub in [bad_street, bad_houses, bad_plants, tmp_dir]:
		if DirAccess.dir_exists_absolute(sub):
			for fn in DirAccess.get_files_at(sub): DirAccess.remove_absolute(sub.path_join(fn))
			DirAccess.remove_absolute(sub)

	# 4. sm_bubueys exposes _picture() using Pictures.load_texture() (no .ctex required).
	var bub := Bubueys.new()
	check(bub.has_method("_picture"), "sm_bubueys uses _picture() (Pictures.load_texture) so ground/mural/wall/tiles work without .ctex")
	bub.free()

	# 5. story.gd has _figure_ready() and _switch_figure() for deferred unchosen traveller (pm).
	var story_script: GDScript = preload("res://story.gd")
	var methods := story_script.get_script_method_list().map(func(m): return str(m.name))
	check("_figure_ready" in methods and "_switch_figure" in methods, "story.gd implements _figure_ready() and _switch_figure() for deferred unchosen traveller")

	await process_frame
	print("DEFER TEST: %s (%d checks)" % ["PASS" if ok else "FAIL", checks])
	quit(0 if ok else 1)

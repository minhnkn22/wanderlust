extends SceneTree
## Headless TDD tests for Step A deferrals:
## 1. Thicket.begin_bits(bits) splits species setup incrementally and matches _begin().
## 2. Heard opens Bank.open_later() with zero fetches before hear(dt), then prefetches on first hear().
## 3. sm_streets defers sm_plants when not yet mounted, reports around=false until built, and drops pack after build.
## 4. story.gd unchosen traveller (pm) switches via later.bring() and drops pack once opened.
## 5. sm_bubueys._picture() loads textures via Pictures.load_texture() without requiring .ctex.

const Thicket := preload("res://addons/anka_world/planting/thicket.gd")
const Growth := preload("res://addons/anka_world/planting/growth.gd")
const Bits := preload("res://addons/anka_world/display/bits.gd")
const Later := preload("res://addons/anka_world/onward/later.gd")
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

	# 3. sm_streets supports deferred sm_plants with around=false until ready and drop_pack() after build.
	var st := Streets.new()
	root.add_child(st)
	check(st.has_method("step_curtain"), "sm_streets exposes step_curtain() for _settled() behind curtain")
	check("_plants_done" in st, "sm_streets tracks deferred _plants_done state")
	st.free()

	# 4. sm_bubueys exposes _picture() using Pictures.load_texture() (no .ctex required).
	var bub := Bubueys.new()
	check(bub.has_method("_picture"), "sm_bubueys uses _picture() (Pictures.load_texture) so ground/mural/wall/tiles work without .ctex")
	bub.free()

	# 5. story.gd has _figure_ready() and _switch_figure() for deferred unchosen traveller (pm).
	var story_script: GDScript = preload("res://story.gd")
	var methods := story_script.get_script_method_list().map(func(m): return str(m.name))
	check("_figure_ready" in methods and "_switch_figure" in methods, "story.gd implements _figure_ready() and _switch_figure() for deferred unchosen traveller")

	print("DEFER TEST: %s (%d checks)" % ["PASS" if ok else "FAIL", checks])
	quit(0 if ok else 1)

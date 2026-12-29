extends SceneTree
## The last stay can be saved in the lobby, in the room and during the shutter.
const Keep := preload("res://addons/anka_world/interface/keep.gd")
const Older := preload("res://older.gd")
const Journey := preload("res://journey.gd")
var checks := 0
var ok := true
var near := ""


func check(condition: bool, text: String) -> void:
	checks += 1
	if condition: return
	push_error("LAST ROOM TEST FAIL " + text)
	ok = false


func _init() -> void:
	var j := Journey.new()
	check(j.open("res://data/journey.json"), "load the journey")
	j.skip_opening()
	var folder := OS.get_cache_dir().path_join("last-room-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(folder)
	for version in [1, 2]:
		var path := folder.path_join("story-%d" % version)
		var old := Keep.new(path, version)
		check(old.write("auto", {"journey": {"preview_stamps": {"dewey": true, "berkeley": true, "incline": true}, "cash_cents": 2987, "card_index": -1}}), "write fixture")
		var upgraded := Keep.new(path, Older.VERSION, Older.upgrade)
		var read := Older.read_story(upgraded, {"journey": j.snapshot()})
		j.restore(read.journey)
		check(j.line.current_step_key() == "pch/reach" and j.cash_cents == 2987, "v%d keeps the actual next step" % version)
		j.reset()
		j.skip_opening()
		check(upgraded.write("auto", {"journey": j.snapshot()}), "write a genuine start")
		read = Older.read_story(upgraded, {"journey": j.snapshot()})
		j.restore(read.journey)
		check(j.line.current_step_key() == "dewey/look", "keep explicit early progress")
	for s in j.line.stops:
		if s.id != "bush": j.line.complete_stop(s.id, false)
	j.active_scene = "sf_bush"
	j.world_ask = func(words): return words[0] == "near" and words[2] == near
	check(j.check_in(j.data.destination).ok, "collect the key")
	check(not j.end_card_open and not j.preview_stamps.bush, "the key alone does not finish the trip")
	j.restore(j.snapshot())
	check(j.line.current_step_key() == "bush/upstairs", "the desk save remembers the key")
	near = "room"
	j.step_line(0.05)
	j.restore(j.snapshot())
	check(j.line.current_step_key() == "bush/view" and not j.end_card_open, "the last walk remains")
	near = "window"
	j.step_line(0.05)
	check(j.line.is_stop_done("bush") and j.preview_stamps.bush, "the last room earns a stamp")
	check(not j.end_card_open, "leave the screen clear for its photograph")
	j.restore(j.snapshot())
	check(j.end_card_open, "a reload during the shutter still gets the ending")
	check(j.close_end_card() and j.free_roam, "continue on foot")
	j.check_in(j.data.destination)
	check(not j.end_card_open, "one ending per trip")
	if ok: print("LAST ROOM OK, %d checks" % checks)
	quit(0 if ok else 1)

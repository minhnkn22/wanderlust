extends SceneTree
## Does a new player see exactly one useful and correctly labelled key?
const HUD := preload("res://story/hud.gd")
const Line := preload("res://addons/anka_world/journey/line.gd")
var ok := true
var count := 0
var ride = null
var road = null


func check(value: bool, what: String) -> void:
	count += 1
	if value: return
	ok = false
	push_error("LESSON FAIL " + what)


func _initialize() -> void:
	test.call_deferred()


func test() -> void:
	var hud = HUD.new()
	root.add_child(hud)
	hud.setup(self)
	var ids: Array = hud.keys.rows.map(func(r): return r.id)
	for action in ["film", "album", "photo", "tips"]:
		check(action in ids, "No key to " + action)
	if not ok:
		hud.free()
		quit(1)
		return
	var e := InputEventKey.new()
	e.pressed = true
	e.physical_keycode = KEY_6
	check(hud.keys.pressed(e, "foot") == "", "6 alone leaves film alone")
	e.shift_pressed = true
	check(hud.keys.pressed(e, "car") == "film", "Shift + 6 in the car")
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/journey.json"))
	var line := Line.new()
	line.configure(data)
	for row in data.lessons:
		var full := Line.format_actions(row.text, hud.action_cap)
		hud.lesson.present(row, full, hud.action_cap)
		check(hud.lesson.visible and hud.lesson.text == full and not "{" in full, str(row.id))
		check(hud.lesson.fits() and hud.lesson.size.y <= 136, "Fits above the map at " + str(row.id))
	hud.lesson.present({}, "", hud.action_cap)
	check(not hud.lesson.visible, "Clears after the last lesson")
	line.set_lessons_enabled(false)
	var before := line.snapshot()
	line.set_lessons_enabled(true)
	line.restore(before)
	check(not line.lessons_enabled, "Off stays off after opening the saved trip")
	hud.free()
	if ok: print("LESSON CARDS OK, %d checks" % count)
	quit(0 if ok else 1)

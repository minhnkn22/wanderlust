extends SceneTree
## The screen steps back on the open road, comes back when the car slows, and never keeps back what matters.
## The road here is invented, but for the places' names and directions, which are the longest that were written for the drive. No town, no pack, no save.
##   godot --headless --path game --script ../tests/quiet_drive.gd
##   godot --path game --script ../tests/quiet_drive.gd -- --proof FOLDER      # and pictures of the panels before a flat sky, at two sizes
const Hud := preload("res://story/hud.gd")
const Look := preload("res://addons/anka_world/interface/look.gd")
const LONG := "Cross Bixby Creek Bridge and follow Highway 1 north past Garrapata to the reserve entrance on your left, with charging right ahead at Carmel River."
const ERRAND := {"kicker": "ROAD JOURNAL    2 / 16", "title": "The first frame", "story": "Rest an arm on the sill and get a picture of the bay. Keep your photos in the road journal."}

class Driver:
	var v := 0.0
	func speed() -> float: return v


class Ride:
	var driver := Driver.new()
	var traffic = null
	var car := Node3D.new()


class Journey:
	var line = null
	func town_goal(_pin) -> Vector3: return Vector3.INF
	func services_in_stretch(_id) -> Array: return []


class Album:
	var film := false
	func toggle_film() -> void: film = not film


class Side:
	var along := 0.0
	var way := PackedVector3Array()
	func drive() -> PackedVector2Array: return PackedVector2Array([Vector2.ZERO, Vector2(0, -900)])
	func tracked() -> Dictionary: return {"id": "pch", "name": "Pacific Coast Highway"}
	func metres() -> float: return 900.0


class Game extends Node:
	const CRUISE_MOST := 155
	var wayside := Side.new()
	var pilot := {"on": false}
	var tracked := ""
	var cruise := 0
	var _typing := false
	func _save_now() -> void: pass
	var ride := Ride.new()
	var journey := Journey.new()
	var album := Album.new()
	var walker := {"body": Vector3.ZERO}
	# A road that has not come yet, so that nobody looks for the way through a town.
	var road = {"here": null}
	var yaw := 0.0
	var seat := "car"
	var can_choose := true
	var asked := []
	var info := {}
	func state() -> String: return seat
	func card_open() -> bool: return not info.card.is_empty()
	func can_choose_stop() -> bool: return can_choose
	func act(id: String) -> void: asked.append(id)
	func hud_dict() -> Dictionary: return info.duplicate(true)


# What the autopilot sees of the game at the wheel.
class AtWheel:
	class Empty:
		var line = null
		func find() -> Dictionary: return {}
		func driving_itself() -> bool: return false
		func parking_state() -> String: return ""
		func speed() -> float: return 0.0
		func stops_open() -> bool: return false
		func open() -> bool: return false
		func say(_words: String, _seconds := 0.0) -> void: pass
	var _resume_at := Vector3.INF
	var _auto_stop := {}
	var _travelling := false
	var _crossing := ""
	var wayside := Empty.new()
	var counter := Empty.new()
	var ride := {"driver": Empty.new()}
	var hud := Empty.new()
	var route := {"exits": {"south": []}}
	var _mounted_scene := "south"
	var journey := Trip.new()
	var has_road := true
	var waits := false
	var jumped := 0
	var said := 0
	var sets_off := 0
	func waits_for_road() -> bool: return waits
	func _say_waiting() -> void: said += 1
	func act(id: String) -> void:
		if id == "advance": jumped += 1
	func state() -> String: return "car"
	func card_open() -> bool: return false
	func _drive_on() -> bool:
		sets_off += 1
		return has_road
	class Trip:
		class Line:
			func current_stop() -> Dictionary: return {"id": "gorda"}
		var line := Line.new()
		func can_advance_cut() -> bool: return true


var ok := true
var count := 0
var game := Game.new()
var hud := Hud.new()
var folder := ""


func check(good: bool, what: String) -> void:
	count += 1
	if good: return
	ok = false
	push_error("QUIET DRIVE FAIL: " + what)


func _initialize() -> void:
	run.call_deferred()


func fresh() -> void:
	game.info = {"card": {}, "pin": {"id": "pch", "name": "Pacific Coast Highway", "elsewhere": true, "cut": true, "at": Vector3.INF, "letter": "S"}, "area": "Santa Monica", "street": "Santa Monica", "hour": 9.8,
		"clock": "9:47 AM", "purse": "$29.87", "story": ERRAND, "credit": "© OpenStreetMap contributors", "through": 0.0,
		"gauges": ["food", "water", "comfort", "energy", "battery"].map(func(id): return {"id": id, "value": 77.0}),
		"next_stop": {"playable": true, "stop": {"name": "Pacific Coast Highway"}, "step": {"text": "Rest your arm on the sill"}, "pin": {"id": "pch", "at": Vector3.INF, "elsewhere": true},
			"lesson": {"id": "arm", "at": ["pch/arm"], "action": "arm", "text": "Press {arm} to rest your arm on the sill."}},
		"extra_hints": [["3", "Eat (2)"], ["4", "Sip (2)"]]}


func leg(name := "Malibu", metres := 16000.0, road := "Pacific Coast Highway", turn := "") -> void:
	game.info.coast = {"name": name, "metres": metres, "road": road, "instruction": turn}


# Put away, a panel lies beside the screen and not on it.
func beyond(panel: Control) -> bool: return not Rect2(Vector2.ZERO, hud.tuck.size).intersects(Rect2(panel.position, panel.size * panel.scale))


func drive(speed: float, seconds: float) -> void:
	game.ride.driver.v = speed
	for i in roundi(seconds * 20.0): hud.show_now(0.05)


func press(key: int, shift := false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = true
	e.shift_pressed = shift
	hud._unhandled_key_input(e)


func panels() -> Array: return [hud.logo, hud.stats, hud.card, hud.hint, hud.tools]


func shown() -> bool: return panels().all(func(p): return p.visible and p.modulate.a == 1.0)


func gone() -> bool: return panels().all(func(p): return not p.visible) and not hud.lesson.visible


func view(name: String) -> void:
	if not folder: return
	for size in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		var port := hud.get_parent() as SubViewport
		port.size = size
		hud.show_now(0.0001)
		for i in 3: await process_frame
		check(port.get_texture().get_image().save_png(folder.path_join("%s-%d.png" % [name, size.x])) == OK, "picture " + name)


# Where the road has not come yet the autopilot does not push the car on, a few metres at a time. The game drives on when the road is there.
func autopilot_waits() -> void:
	var at := AtWheel.new()
	var pilot := preload("res://story/pilot.gd").new()
	pilot.setup(at)
	pilot.on = true
	at._resume_at = Vector3.ZERO
	for i in 200: pilot._in_car(0.05)
	check(at.sets_off == 0, "the autopilot set off %d times with no road ahead" % at.sets_off)
	at._resume_at = Vector3.INF
	pilot._in_car(0.05)
	check(at.sets_off == 1, "the autopilot did not set off on a road that is there")
	# G before the road is there: it waits and says so for as long as it lasts, and nothing is jumped over.
	at.has_road = false
	at.waits = true
	for i in 20: pilot._in_car(0.05)
	check(pilot.on and at.said == 20 and at.jumped == 0, "G before a road that has not come: on %s, said %d times, jumped %d times" % [pilot.on, at.said, at.jumped])
	at.waits = false
	pilot._in_car(0.05)
	check(at.jumped == 0, "the autopilot jumped over a road that can be driven")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--proof" in args: folder = args[-1]
	var port := SubViewport.new()
	port.size = Vector2i(1280, 720)
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	root.add_child(game)
	var back := CanvasLayer.new()
	back.layer = -1
	var sky := ColorRect.new()
	sky.color = Color("6f9fbd")
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(sky)
	port.add_child(back)
	fresh()
	port.add_child(hud)
	hud.setup(game)

	# In town, and on any road, the panels wait until one cruises.
	drive(3.0, 30.0)
	check(shown() and hud.lesson.visible and not hud.cue.text.contains("Ride ahead"), "All is there in slow traffic without Ride ahead")
	drive(24.0, Hud.SETTLE - 1.0)
	check(shown(), "Not at once")
	drive(24.0, 3.0)
	check(gone() and hud.cue.visible and hud.pace.visible and hud.source.visible, "Then the sign, the speed and the sources alone")
	check(hud.chart.visible and hud.chart.modulate.a == 1.0 and hud.chart._line.size() == 2 and hud.chart.text.contains("Pacific Coast Highway · 0.6 mi") and hud.chart.text.contains("9:47 AM"), "And the map, with the way ahead and time of day: " + hud.chart.text)
	check(is_equal_approx(hud.cue.position.y, 32.0), "The sign moves up")
	drive(8.0, 20.0)
	check(gone(), "A bend does not bring them back")
	drive(5.0, 0.3)
	check(shown() and hud.lesson.visible, "Slowing does, within a third of a second")
	drive(24.0, 6.0)
	drive(5.0, 0.1)
	drive(24.0, 6.0)
	check(shown(), "The wait begins anew after slowing")
	drive(24.0, 4.0)
	drive(-24.0, 0.3)
	check(shown(), "Nobody cruises backwards")

	# What matters is there all the same.
	drive(24.0, 12.0)
	hud.say("Water is low", 4.0)
	hud.show_now(0.05)
	check(hud.notice.visible and hud.notice.modulate.a == 1.0 and hud.notice.get_rect().end.y > 680.0, "A notice shows, at the foot of the picture")
	game.info.extra_hints.append(["E", "Unplug (60%)"])
	drive(24.0, 1.0)
	check(hud.hint.visible and hud.hint.text == "E Unplug (60%)", "What can be done now stays, without the rest: " + hud.hint.text)
	game.info.gauges[1].value = 12.0
	drive(24.0, 1.0)
	check(hud.stats.visible and not hud.tools.visible, "A low gauge comes back by itself")
	press(KEY_H)
	drive(24.0, 1.0)
	check(hud.guide.visible and hud.tools.visible, "All keys, and the panels with them")
	press(KEY_H)
	check(not hud.guide.visible, "And away")
	game.seat = "foot"
	press(KEY_R)
	check(game.asked.back() == "rescue", "R tries again on foot too, where nobody has sat down yet")
	game.asked.clear()
	drive(0.0, 30.0)
	check(shown() and not hud.pace.visible, "On foot nothing steps back")
	game.seat = "car"

	# The road to the next place.
	fresh()
	leg()
	drive(3.0, 1.0)
	check(hud.cue.text == "9.9 mi Malibu\nPacific Coast Highway", "Where, how far and on which road: " + hud.cue.text)
	check(not hud.lesson.visible and not hud.card.visible, "The errand of the last stop does not come along")
	if folder: await view("road-slow")
	leg("Malibu", 1200.0, "Pacific Coast Highway", "Turn left on Cross Creek Road")
	drive(24.0, 12.0)
	check(gone() and hud.cue.text.ends_with("Pacific Coast Highway · Turn left on Cross Creek Road"), "A turn stands on the sign while all else is gone")
	if folder: await view("road-quiet")
	leg("Malibu", 100.0, "", "")
	hud.show_now(0.05)
	check(hud.cue._parts[0] == "arrive" and hud.cue.text == "330 ft Malibu\n", "Near it, in feet: " + hud.cue.text)
	leg("Sycamore Canyon · Coastline Charge", 51600.0, "Pacific Coast Highway")
	hud.show_now(0.05)
	check(Look.wide(hud.cue._parts[1] + hud.cue._parts[2], Look.inter(720), 16) + 7.0 <= hud.cue.size.x - 80.0, "The longest name fits")
	leg("Point Lobos", 14000.0, "Cabrillo Highway", LONG)
	drive(24.0, 1.0)
	check(hud.card.visible and hud.card.text.contains(LONG) and hud.card.text.contains("CABRILLO HIGHWAY") and hud.cue.text.ends_with("\nCabrillo Highway"), "Long directions open in the guide while they are new")
	check(not hud.tools.visible and not hud.stats.visible, "And nothing else does")
	if folder: await view("road-directions")
	check(hud.card.position.x > hud.cue.get_rect().end.x, "Beside the sign")
	drive(24.0, Hud.FRESH + 1.0)
	check(gone(), "They step back too")
	game.info.coast.metres = 1500.0
	drive(24.0, 1.0)
	check(hud.card.visible, "And return for the last mile")
	game.info.coast = {}
	drive(3.0, 1.0)
	check(hud.card.text.contains("The first frame") and hud.lesson.visible, "The story goes on when the road ends")
	var bare := {"coast": {"name": "", "metres": 1.0}}
	check(Hud.leg_of(bare).is_empty() and Hud.leg_of({}).is_empty() and Hud.leg_of({"through": 0.4}).is_empty(), "A road without a name is none, nor is a film title")
	var sign := Hud.Cue.new()
	Hud.leg_cue(sign, {"name": "Gorda"})
	check(sign.visible and sign.text == " Gorda\n", "A name is enough")
	sign.free()

	# Only the world, when asked.
	fresh()
	leg()
	drive(3.0, 1.0)
	press(KEY_U)
	drive(3.0, 4.0)
	var everything := panels() + [hud.chart, hud.lesson, hud.cue, hud.pace, hud.source, hud.notice]
	check(hud.hidden and everything.all(func(p): return not p.visible), "U hides every word")
	if folder: await view("hidden")
	hud.say("Water is low", 4.0)
	hud.show_now(0.05)
	check(hud.notice.visible and hud.notice.modulate.a == 1.0, "But no notice")
	press(KEY_H)
	drive(3.0, 0.5)
	check(hud.guide.visible and hud.guide.modulate.a == 1.0 and hud.guide.text.contains("U Hide everything") and hud.source.visible, "Nor the keys, with the sources")
	if folder: await view("keys")
	check(hud.guide.get_rect().position.x > 0.0, "The list of keys fits the window")
	press(KEY_H)
	press(KEY_U)
	drive(24.0, 1.0)
	check(hud.stats.visible and hud.cue.visible and not hud.hidden, "U brings them back, also while cruising")
	game.can_choose = false
	press(KEY_U)
	check(not hud.hidden, "Not behind a curtain or a card")
	game.can_choose = true
	press(KEY_U)
	hud.curtain.busy = true
	hud.driving_across = true
	hud.show_now(0.05)
	check(hud.hidden, "A road crossing keeps the view")
	hud.driving_across = false
	hud.show_now(0.05)
	check(not hud.hidden, "A jump ends it")
	hud.curtain.busy = false
	press(KEY_U)
	game.info.gauges[4].value = 0.0
	game.info.extra_hints.append(["R", "Roadside charge (+8%)"])
	drive(3.0, 1.0)
	check(not hud.hidden and hud.hint.text.contains("Roadside charge"), "So does an empty battery")
	fresh()
	leg()
	press(KEY_U)
	drive(24.0, 12.0)
	game.info.card = {"kind": "end", "title": "The last window"}
	hud.show_now(0.05)
	check(hud.titles.visible and hud.titles.leave == "Keep exploring" and not hud.hidden, "And the end, on a road that is still told")
	game.info.card = {}
	hud.show_now(0.0)
	check(hud.stats.visible and hud.hint.visible, "After it everything is there")
	# Each panel goes to a tab at the edge and comes back, whatever else the road does.
	press(KEY_TAB)
	drive(3.0, 1.0)
	check(Hud.PANELS.all(func(id): return hud.tuck.is_away(id)) and [hud.stats, hud.cue, hud.chart, hud.card, hud.pace, hud.tools].all(beyond), "Tab puts every panel to the edge")
	var tabs: Array = hud.tuck.get_children().filter(func(k): return k.tab and k.visible)
	check(tabs.size() >= 5, "And leaves a tab for each: %d" % tabs.size())
	if folder: await view("tabs")
	tabs[0].pressed.emit()
	drive(3.0, 1.0)
	check(hud.tuck.away().size() == Hud.PANELS.size() - 1, "A click brings one back")
	press(KEY_TAB)
	press(KEY_TAB)
	drive(3.0, 1.0)
	check(hud.tuck.away().is_empty() and hud.chart.visible and hud.stats.visible, "Tab again brings them all")
	# The speed that the car keeps stands under the one that it has.
	game.cruise = 65
	hud.show_now(0.05)
	check(hud.pace._parts[4] == "Cruise 65 mph" and is_equal_approx(hud.pace._parts[5], snappedf(65.0 / 155.0, 0.002)), "The cruising speed: %s" % [hud.pace._parts])
	if folder: await view("cruise")
	game.album.film = true
	press(KEY_U)
	check(not game.album.film and hud.hidden, "From the film camera U goes to the plain view")
	press(KEY_6, true)
	press(KEY_7)
	press(KEY_P)
	check(game.asked == ["film", "photo", "album"], "Pictures as before: %s" % [game.asked])
	game.ride.car.free()
	port.free()
	game.free()
	autopilot_waits()
	if ok: print("QUIET DRIVE OK, %d checks" % count)
	quit(0 if ok else 1)

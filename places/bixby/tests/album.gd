extends SceneTree
## A complete little scene without the town's packs. The magenta panel
## covers the whole view. Any trace of it in the print means a bad exposure.
const Album := preload("res://story/album.gd")
const Prints := preload("res://addons/anka_world/interface/prints.gd")
const Curtain := preload("res://addons/anka_world/interface/curtain.gd")

class Line:
	signal stop_done(stop: Dictionary)
	var stops := [{"id": "cove", "scene": "coast", "name": "The headland", "caption": "The last of the sunlight on the cliffs. Down below, the ocean turns to glass."}]
	func current_stop() -> Dictionary: return stops[0]


class Trip:
	var line := Line.new()
	var active_scene := "coast"
	var day := 3
	func clock_text() -> String: return "6:42 PM"
	func scene_spec() -> Dictionary: return {"label": "North coast"}


class HUD extends CanvasLayer:
	var menu := false
	var curtain := Curtain.new()
	var guide := Control.new()
	var said := ""
	var key_presses := 0
	func _unhandled_key_input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed: key_presses += 1
	func stops_open() -> bool: return menu
	func say(words: String, _seconds := 4.0) -> void: said = words
	func _ready() -> void:
		var panel := ColorRect.new()
		panel.color = Color.MAGENTA
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(panel)
		add_child(curtain)
		add_child(guide)
		guide.hide()


class Game extends Node:
	var hud := HUD.new()
	var journey := Trip.new()
	var saves := ""
	var card := false
	var steps := 0
	func can_choose_stop() -> bool: return not card and not hud.curtain.busy
	func _process(_dt: float) -> void: steps += 1


var ok := true
var folder: String
var game := Game.new()
var album := Album.new()


func check(good: bool, why: String) -> void:
	if good: return
	push_error("ALBUM: " + why)
	ok = false


func _initialize() -> void:
	call_deferred("_run")


func _key(code: int) -> void:
	var press := InputEventKey.new()
	press.keycode = code
	press.pressed = true
	root.push_input(press)


func _frames() -> void:
	for i in 6: await process_frame


func _view(name: String) -> void:
	if not "--proof" in OS.get_cmdline_user_args(): return
	await _frames()
	check(root.get_texture().get_image().save_png(folder.path_join(name + ".png")) == OK, "proof " + name)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = "user://tests" if args.is_empty() else args[0]
	game.saves = folder.path_join("album-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	root.add_child(game)
	_landscape()
	game.add_child(game.hud)
	game.add_child(album)
	album.setup(game)
	await process_frame
	check(album.count() == 0, "legacy save")
	game.hud.menu = true
	album.toggle()
	check(not album.reviewing and not album.take([]), "list stays open")
	game.hud.menu = false
	game.hud.guide.show()
	check(not album.take([]), "guide")
	game.hud.guide.hide()
	game.card = true
	check(not album.take([]), "title cards")
	game.card = false
	game.hud.curtain.show()
	check(not album.take([]), "web warm-up")
	game.hud.curtain.hide()
	game.hud.curtain.busy = true
	check(not album.take([]), "fade")
	game.hud.curtain.busy = false
	album.toggle()
	check(paused and album.reviewing and not album.take([]), "view the empty album")
	var before := game.steps
	await _frames()
	if DisplayServer.get_name() != "headless" and not "--dark" in args: await _view("empty")
	check(before == game.steps, "the trip stands still")
	_key(KEY_ESCAPE)
	check(not paused and game.hud.visible, "return to the trip")
	album.toggle_film()
	await _frames()
	check(album.film and not paused and game.steps > before and not game.hud.visible, "film mode doesn't stop the world")
	_key(KEY_7)
	check(game.hud.key_presses == 1, "the hidden HUD still handles 7 and never receives the journal’s Esc")
	var dark := DisplayServer.get_name() == "headless" or "--dark" in args
	if not dark: await _view("finder")
	check(album.take(["cove"]), "shutter")
	game.journey.line.stop_done.emit(game.journey.line.stops[0])
	await _frames()
	if dark:
		check(album.count() == 0, "a game with no picture must not claim one")
	else:
		check(album.count() == 1, "the one shot completes a stop")
		var saved := Prints.new(game.saves)
		check(saved.has("cove") and saved.pages[0].caption.begins_with("The last") and "6:42" in saved.pages[0].clock and saved.pages[0].date != "", "caption and time survive restart")
		var picture := saved.image(0)
		check(picture != null and picture.get_pixel(4, 4).g > 0.35 and picture.get_pixel(4, 4).b > 0.45, "sky behind the HUD")
		check(picture.get_pixel(picture.get_width() * 3 / 4, picture.get_height() - 4).r < 0.3, "the sea is below the sky")
		game.journey.line.stop_done.emit(game.journey.line.stops[0])
		await _frames()
		check(album.count() == 1, "revisiting a stop")
		album.toggle()
		await _view("journal")
		_key(KEY_P)
		check(album.film and not paused, "back to the viewfinder")
	album.toggle_film()
	check(game.hud.visible and not album.film and not paused, "HUD comes back")
	check(album.take([]), "personal picture")
	await _frames()
	check(game.hud.visible, "normal play even when the renderer stops")
	if not dark:
		var saved := Prints.new(game.saves)
		check(saved.pages.size() == 2 and saved.pages[1].stamp == "" and saved.pages[1].title == "North coast", "an unmarked picture anywhere")
		check(saved.image(1).get_pixel(4, 4).g > 0.35, "no magenta HUD on a normal shot")
		check(saved.image(0).get_data() == saved.image(1).get_data(), "no finder or notice in the film shot")
		album.toggle()
		await _view("loose")
		_key(KEY_LEFT)
		check(album.index == 0, "previous")
		_key(KEY_RIGHT)
		check(album.index == 1, "next")
		_key(KEY_P)
		var other := {"id": "dock", "scene": "coast", "name": "The pier"}
		game.hud.menu = true
		game.journey.line.stop_done.emit(other)
		await _frames()
		check(album.count() == 2, "an automatic exposure waits for the menu")
		game.hud.menu = false
		await _frames()
		check(album.count() == 3 and Prints.new(game.saves).has("dock"), "a stop without a manual photo")
		game.hud.menu = true
		game.journey.line.stop_done.emit({"id": "home", "scene": "coast"})
		game.journey.active_scene = "hill"
		game.hud.menu = false
		await _frames()
		check(album.count() == 3, "do not attach the next place to the last stop")
	album.toggle()
	album.free()
	check(not paused and game.hud.visible, "scene exits during review")
	if ok: print("STORY ALBUM OK")
	quit(0 if ok else 1)


func _landscape() -> void:
	# Known colours at top and bottom for capture checks.
	var field := ColorRect.new()
	field.color = Color("77b4ce")
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.add_child(field)
	var sea := ColorRect.new()
	sea.color = Color("286c86")
	sea.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	sea.offset_top = -320
	field.add_child(sea)
	# Diagnostic silhouettes distinguish a vertical flip and a blank sky.
	var coast := Polygon2D.new()
	coast.polygon = PackedVector2Array([Vector2(0, 205), Vector2(218, 340), Vector2(301, 354), Vector2(540, 449), Vector2(0, 478)])
	coast.color = Color("243e51")
	field.add_child(coast)
	var sun := Node2D.new()
	field.add_child(sun)
	sun.draw.connect(func(): sun.draw_circle(Vector2(890, 268), 84, Color("ffdd8f"), true, -1.0, true))

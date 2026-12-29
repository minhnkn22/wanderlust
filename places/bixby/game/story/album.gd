extends CanvasLayer
## The current camera is the player's camera. A stamp and a press of 7
## on the same frame share a print. Old trips never need invented pictures.
const Prints := preload("res://addons/anka_world/interface/prints.gd")
const Shutter := preload("res://addons/anka_world/interface/shutter.gd")
const Page := preload("res://story/album_page.gd")

var reviewing := false
var film := false
var index := -1
var _game
var _book: Prints
var _shutter := Shutter.new()
var _page := Page.new()
var _waiting: Array[Dictionary] = []
var _hud_was_visible := false
var _notice_left := 0.0


func setup(game) -> void:
	_game = game
	_book = Prints.new(game.saves)
	layer = game.hud.layer + 1
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_child(_page)
	add_child(_shutter)
	_shutter.taken.connect(_finish)
	game.journey.line.stop_done.connect(_earned)
	set_process(false)


## The hotel mat has a 0.80 by 0.50 m opening. Use only the guest's
## actual stamped image and keep the whole original in the book.
static func print_for(book: Prints, stamp: String) -> Texture2D:
	if not book or stamp.is_empty(): return null
	var index := book.pages.find_custom(func(row): return row.stamp == stamp)
	var photo := book.image(index)
	if not photo: return null
	var size := photo.get_size()
	var cut := Vector2i(mini(size.x, roundi(size.y * 1.6)), mini(size.y, roundi(size.x / 1.6)))
	var mounted := photo.get_region(Rect2i((size - cut) / 2, cut))
	mounted.generate_mipmaps()
	return ImageTexture.create_from_image(mounted)


func furnish(room: Node, stamp: String) -> void:
	if not _book or not room or not room.has_method("hang_print") or room.has_meta("guest_print"): return
	var picture := print_for(_book, stamp)
	if picture and room.hang_print(picture): room.set_meta("guest_print", stamp)


func count() -> int:
	return _book.pages.size()


func pending() -> bool:
	return _shutter.busy or not _waiting.is_empty()


func _clear_view() -> bool:
	return _game.can_choose_stop() and not _game.hud.curtain.visible and not _game.hud.guide.visible and not _game.hud.stops_open()


func _details(stop: Dictionary, stamp := "") -> Dictionary:
	var trip = _game.journey
	var title := str(stop.get("name", trip.scene_spec().get("label", "On the road")))
	return {"scene": trip.active_scene, "title": title, "caption": str(stop.get("caption", "")), "stamp": stamp,
		"date": Time.get_date_string_from_system(), "clock": "Day %d   ·   %s" % [trip.day, trip.clock_text()]}


## Call before journey.take_photo(). A headless run can still meet a story
## condition but will never store a blank image or claim to have saved one.
func take(here: Array) -> bool:
	if reviewing or _shutter.busy or not _clear_view() or not _waiting.is_empty(): return false
	var line = _game.journey.line
	var stop: Dictionary = line.current_stop()
	if not stop.get("id", "") in here:
		stop = {}
		for other: Dictionary in line.stops:
			if other.id in here:
				stop = other
				break
	_waiting.append(_details(stop))
	set_process(true)
	return true


func _earned(stop: Dictionary) -> void:
	if stop.get("approach", false): return
	var id := str(stop.get("id", ""))
	if id == "" or _book.has(id) or stop.get("scene") != _game.journey.active_scene: return
	for row in _waiting:
		if row.stamp == id: return
	if not _waiting.is_empty() and _waiting[0].stamp == "":
		_waiting[0] = _details(stop, id)
	else:
		_waiting.append(_details(stop, id))
	set_process(true)


func _process(dt: float) -> void:
	if reviewing or _shutter.busy: return
	if film:
		if not _clear_view(): toggle_film()
		elif _notice_left > 0.0:
			_notice_left -= dt
			if _notice_left <= 0.0: _page.finder(count())
	# A stop can be earned while the player still has a panel open. Wait
	# for a clear view in this same scene. Never photograph a later place.
	if not _waiting.is_empty():
		_waiting = _waiting.filter(func(row): return row.scene == _game.journey.active_scene)
		if not _waiting.is_empty() and _clear_view() and not _shutter.take([_game.hud, self]):
			_finish(null)
	if _waiting.is_empty() and not film: set_process(false)


func _finish(image: Image) -> void:
	if image and _clear_view():
		for row in _waiting:
			if row.scene != _game.journey.active_scene: continue
			if _book.add(image, row):
				_say("Photo saved   ·   P to view" if row.stamp == "" else "Stamped   ·   " + row.title)
			else:
				_say("Could not save photo")
	elif DisplayServer.get_name() != "headless":
		_say("No photo taken")
	_waiting.clear()


func _say(text: String) -> void:
	if film:
		_notice_left = 2.4
		_page.finder(count(), text)
	else:
		_game.hud.say(text, 2.4)


func toggle_film() -> void:
	if reviewing or _shutter.busy or (not film and not _clear_view()): return
	film = not film
	if film:
		_hud_was_visible = _game.hud.visible
		_page.finder(count())
		_notice_left = 0.0
		set_process(true)
	_game.hud.visible = false if film else _hud_was_visible
	visible = film


func toggle() -> void:
	if reviewing:
		reviewing = false
		get_tree().paused = false
		_page.clear()
		if film: _page.finder(count())
		else: _game.hud.visible = _hud_was_visible
		visible = film
		return
	if get_tree().paused or _shutter.busy or not _clear_view(): return
	if not film: _hud_was_visible = _game.hud.visible
	_game.hud.visible = false
	reviewing = true
	visible = true
	get_tree().paused = true
	_open(count() - 1)


func _open(which: int) -> void:
	index = posmod(which, count()) if count() else -1
	_page.show_print(_book.pages[index] if index >= 0 else {}, _book.image(index), index, count())


func _input(event: InputEvent) -> void:
	if not reviewing: return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode if event.physical_keycode else event.keycode:
			KEY_P, KEY_ESCAPE: toggle()
			KEY_LEFT, KEY_PAGEUP: _open(index - 1)
			KEY_RIGHT, KEY_PAGEDOWN: _open(index + 1)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: _open(index - 1)
			MOUSE_BUTTON_WHEEL_DOWN: _open(index + 1)


func _exit_tree() -> void:
	if reviewing: get_tree().paused = false
	if (film or reviewing) and is_instance_valid(_game.hud): _game.hud.visible = _hud_was_visible

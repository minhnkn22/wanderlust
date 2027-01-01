extends RefCounted
## Who takes the trip: their name, their colours, and the screen on which both are chosen. The page draws that screen (web/traveller.js); here are
## the figure, the picture behind it, what may be chosen (data/traveller.json) and what comes with a save. Nothing that the page sends is taken as it is.
##
##   traveller.wear()                    after a figure has been opened
##   if traveller.step(dt): return       first thing of a frame: while the screen is open the game stands still
##   traveller.run("who:pm")             what the page asks for: see web/README.md

const Words := preload("res://story/words.gd")
const Cast := preload("res://story/cast.gd")
const Surroundings := preload("res://addons/anka_world/vehicles/surroundings.gd")
const PacificLight := preload("res://story/pacific_light.gd")
const DATA := "res://data/traveller.json"
const UNDER := "res://story/places/sm_dewey/under.gdshader"
const MASKS := "res://story/traveller/"
const WITH_IT := "res://story/traveller/parts.json"
# What stands in the shade of a house: the sun leaves it out (story/places/sm_dewey_block.gd).
const SHADED := 1 << 9
## Metres of a figure with some air round it, and how wide it is with its arms.
const TALL := 2.36
const WIDE := 1.15
## Seconds after which a page that does not answer is not waited for any longer.
const PATIENCE := 12.0

## As the player wrote it, or "" for the journey's own word.
var name := ""
## Part to colour, by their ids in the data: {"skin": "deep", ...}. Empty is the figure as it was scanned, as in trips from before there was a choice.
var look := {}
## Whose face it is, by the number in data/cast.json, in builds that have them. "" is the figure of the repository.
var face := ""
## False until somebody has chosen, or has come with an older save.
var chosen := false
var open := false
## Only a page can show the screen. Tests say that they are one.
var page := OS.has_feature("web")

var _game
var _data := {}
var _parts := {}
var _sheet_of := ""
# The colours of the look, as they were put on last.
var _colours := {}
var _worn := {}
var _letters := RegEx.create_from_string("[^\\p{L}\\p{M}\\p{N} .'’-]")
var _heard := false
var _waited := 0.0
var _gave_up := false
var _spin := 0.0
var _turned := 0.0
# The part of the window that the page leaves free: left, top, right, bottom, from 0 to 1.
var _free := Rect2()
var _stand := Transform3D()
var _eye := Vector3.ZERO
var _stage := {}
# The soft darkness under the soles, on a floor whose light was baked without anybody on it.
var _under: MeshInstance3D
var _choices := {}
# Who puts on clothes of their own on coming in.
var _fresh := ""
# How the window was filled before. The game has bars round it in an upright one; here the figure may use all of it.
var _bars := Window.CONTENT_SCALE_ASPECT_KEEP


func setup(game) -> void:
	_game = game
	var read = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if read is Dictionary: _data = read
	else: push_error("Nothing to choose a traveller from: " + DATA)
	var parts = JSON.parse_string(FileAccess.get_file_as_string(WITH_IT))
	if parts is Dictionary: _parts = parts.figures


# The masks of the one figure that is there. Those of the other would lie on the graphics card for nothing.
func _sheet(who: String) -> Dictionary:
	if _sheet_of != who and _parts.has(who):
		_sheet_of = who
		_worn = {}
		for kind: String in _parts[who]:
			_worn[kind] = {"parts": load(MASKS + "%s_%s.png" % [who, kind]), "of": _parts[who][kind].of, "mean": _parts[who][kind].mean, "folds": _parts[who][kind].folds}
	return _worn if _sheet_of == who else {}


## Puts the colours on the figure that is there now.
func wear() -> void:
	if _fresh == _game.who:
		_fresh = ""
		look = first_look(_game.who)
	_take_face()
	if not _can_dress() or not _parts.has(_game.who): return
	var colours := {}
	for part: String in look:
		var one := _colour(part, look[part])
		if not one.is_empty(): colours[part] = Color(one.colour)
	_game.you.dress(_sheet(_game.who), colours, _data.get("parts", {}))
	_put_on(colours)
	_light()


# A figure has the first of its faces until somebody chooses another.
func _take_face() -> void:
	var all := Cast.faces(_game.who)
	if all.is_empty() or all.any(func(one): return one.who == face): return
	_wear_face(all[0])


# Skin and hair come with the face. The clothes stay.
func _wear_face(one: Dictionary) -> void:
	face = one.who
	if not look.is_empty(): look.merge(_clean_look(one.get("own", {})), true)


# The face comes when it has come. Until then there is the figure that is there. Once it is there, colours change at once.
func _put_on(colours: Dictionary) -> void:
	_colours = colours
	var one := Cast.face(face)
	if one.is_empty() or one.of != _game.who or not Cast.here(): return
	if Cast.worn(_game.you) == face: return _paint(one)
	Cast.bring(_game.later, one, func() -> void:
		if face == one.who and _game.you != null and one.of == _game.who: _paint(one)
		_light(), 0.0)


# In the colours of now, whatever they were when somebody was sent for.
func _paint(one: Dictionary) -> void:
	var colours := _colours.duplicate()
	# A trip from before there was a choice has no colours, and nobody goes about in grey.
	if look.is_empty():
		var first := first_look(_game.who)
		for part in ["top", "bottoms", "shoes"]: colours[part] = Color(_colour(part, first[part]).colour)
	# What is closest to how they are is how they are.
	for part in ["hair", "skin"]: if look.get(part) == one.own[part]: colours.erase(part)
	Cast.dress_up(_game.you, one.who, colours)


# An engine from before looks.gdshader has no dress().
func _can_dress() -> bool: return _game.you != null and _game.you.has_method("dress")


func _colour(part: String, id) -> Dictionary:
	for one: Dictionary in _data.get("parts", {}).get(part, {}).get("colours", []):
		if one.id == id: return one
	return {}


## Only parts and colours that there are.
func _clean_look(from) -> Dictionary:
	var out := {}
	if from is Dictionary:
		for part in from:
			if part is String and from[part] is String and not _colour(part, from[part]).is_empty(): out[part] = from[part]
	return out


## Letters of any alphabet, digits, spaces and what stands in names. No marks that a text could take for something else.
func clean_name(from) -> String:
	if not from is String: return ""
	var out := _letters.sub(from.left(200), "", true)
	while out.contains("  "): out = out.replace("  ", " ")
	return out.strip_edges().left(int(_data.get("name_most", 16))).strip_edges()


func first_look(who: String) -> Dictionary:
	var out := _clean_look(_data.get("first", {}).get(who, {}))
	var faces := Cast.faces(who)
	if not faces.is_empty(): out.merge(_clean_look(faces[0].get("own", {})), true)
	return out


# What the journey calls somebody who gave no name.
func _own_word() -> String: return str(_game.journey.data.get("start", {}).get("name", "traveller"))


func _say_name() -> void:
	var word: String = name if name != "" else _own_word()
	if _game.journey.traveller_name == word: return
	_game.journey.traveller_name = word
	_game.journey._build_opening_cards()


## The words under `path`, or those under `path`_named with the name in them if there is one.
func line(path: String) -> String:
	return Words.line(path + "_named", {"name": name}) if name != "" and Words.at(path + "_named") != null else Words.line(path)


## Whoever hands over the key at the end of the road says the name too. What they say besides, such as the way to the room, stays.
func with_key(venue: String, message: String) -> String:
	if name == "" or venue != str(_game.journey.data.get("destination", "")) or Words.at("hotel.welcome_named") == null: return message
	var staff := str(_game.journey.venues.get(venue, {}).get("staff", ""))
	var rest := message.find(". ")
	return (staff + " · " if staff != "" else "") + Words.line("hotel.welcome_named", {"name": name}) + (message.substr(rest + 1) if rest >= 0 else "")


func snapshot() -> Dictionary:
	var out := {"chosen": chosen, "name": name, "look": look.duplicate()}
	if face != "": out.face = face
	return out


## `from` is null in a save from before there was a choice: it keeps its figure and its name, and nobody is asked.
func restore(from) -> void:
	_shut()
	_fresh = ""
	var saved: Dictionary = from if from is Dictionary else {"chosen": true}
	chosen = saved.get("chosen") is bool and saved.chosen
	name = clean_name(saved.get("name"))
	look = _clean_look(saved.get("look"))
	face = str(saved.get("face", "")) if not Cast.face(str(saved.get("face", ""))).is_empty() else ""
	if not from is Dictionary and _game.journey.traveller_name != _own_word(): name = clean_name(_game.journey.traveller_name)
	_say_name()
	wear()


## A drive from a link begins on the road, as the figure was scanned.
func skip() -> void:
	chosen = true


func run(asked: String) -> void:
	var id := asked.get_slice(":", 0)
	var what := asked.substr(id.length() + 1)
	_heard = true
	if id == "open":
		if not open and _free_to_open(): _begin()
		return
	if not open: return
	match id:
		"who": _be(what)
		"face":
			var wanted_face := Cast.faces(_game.who).filter(func(one): return one.who == what)
			if wanted_face.is_empty() or face == what: return
			_wear_face(wanted_face[0])
			wear()
		"look":
			if what.length() > 600: return
			var reader := JSON.new()
			if reader.parse(what) != OK: return
			var wanted := _clean_look(reader.data)
			if wanted.is_empty(): return
			_fresh = ""
			look.merge(wanted, true)
			wear()
		"name":
			name = clean_name(what)
			_say_name()
		"turn":
			var by := what.to_float()
			if is_finite(by): _spin += clampf(by, -PI, PI)
		"frame":
			var n := what.split_floats(":")
			if n.size() != 4: return
			for v in n: if not is_finite(v): return
			var from := Vector2(n[0], n[1]).clamp(Vector2.ZERO, Vector2.ONE)
			var to := Vector2(n[2], n[3]).clamp(Vector2.ZERO, Vector2.ONE)
			if to.x - from.x > 0.1 and to.y - from.y > 0.1: _free = Rect2(from, to - from)
		"surprise": _surprise()
		"reset":
			look = first_look(_game.who)
			face = ""
			wear()
		"done": _done()


func _be(who: String) -> void:
	if not who in _data.get("figures", []) or _game.you == null: return
	# Somebody who was on the way need not come any more.
	_game._want_who = ""
	_fresh = ""
	if who == _game.who: return
	# Clothes that nobody has chosen change with the figure, and not before it is there.
	if look == first_look(_game.who): _fresh = who
	_game._switch_figure(who)
	_game.hud.say("")


func _surprise() -> void:
	_fresh = ""
	for part: String in _data.get("parts", {}):
		var all: Array = _data.parts[part].colours.filter(func(one): return one.id != look.get(part))
		look[part] = all.pick_random().id
	# Trousers of the colour of the top look like an overall.
	if look.get("top") == look.get("bottoms"): look.bottoms = "khaki"
	var faces := Cast.faces(_game.who)
	if not faces.is_empty(): _wear_face(faces.pick_random())
	wear()


func _free_to_open() -> bool:
	return not _game.card_open() and not _game._travelling and not _game._watched and not _game._restoring_road and not _game._retry_restore.is_valid() \
		and not _game.hud.curtain.busy and _game._warm < 0 and not _game.album.reviewing and _game.you != null


func _home() -> String: return str(_game.journey.data.get("origin", ""))


# The room of the first morning, if it is there.
func _room() -> Dictionary:
	var home := _home()
	return _data.get("stages", {}).get(home, {}) if _game.shells.has(home) and _game.shells[home].drawn() else {}


func _begin() -> void:
	open = true
	_waited = 0.0
	_game.counter.close()
	_game._let_go()
	_game.hud.visible = false
	_bars = _game.get_window().content_scale_aspect
	_game.get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	_game.hud.set_process_unhandled_key_input(false)
	if not chosen and look.is_empty():
		look = first_look(_game.who)
		wear()
	# A car that is going stands still with everything else, and must not be heard to go on.
	AudioServer.set_bus_mute(0, _game.state() == "car")
	var room := _room()
	var home: Dictionary = _game.journey.venues.get(_home(), {})
	var inside: bool = not room.is_empty() and _game.state() == "foot" and _game.walker.body.distance_to(_game.shells[_home()].frame.origin) < 6.0
	if not chosen and not room.is_empty() or inside and not home.is_empty(): _stand_in(room)
	else: _stand_here()
	_spin = 0.35
	_turned = 0.35
	_light()


func _face(at: Vector3, eye: Vector3) -> void:
	_eye = eye
	_stand = Transform3D(Basis(Vector3.UP, atan2(at.x - eye.x, at.z - eye.z)), at)


func _stand_in(room: Dictionary) -> void:
	var frame: Transform3D = _game.shells[_home()].frame
	_stage = room
	_face(frame * _game._vec3(room.stand), frame * _game._vec3(room.eye))
	_under = MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.orientation = PlaneMesh.FACE_Y
	sheet.size = Vector2(0.95, 0.78)
	_under.mesh = sheet
	var dark := ShaderMaterial.new()
	dark.shader = load(UNDER)
	_under.material_override = dark
	_under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_game.add_child(_under)
	_under.global_transform = _stand.translated_local(Vector3.UP * 0.016)


# Where the trip is just now: beside the car, or where one stands.
func _stand_here() -> void:
	_stage = {}
	var ground = _game.walker.ground
	var at: Vector3 = _game.walker.body - Vector3.UP * (_game.walker.lift + _game.walker.rise)
	var ahead: Vector3 = _game.camera.global_position - at
	if _game.state() == "car":
		at = _game.you.beside(_game.ride.car.global_transform)
		var floor_: float = ground.floor_height_at(at)
		if is_finite(floor_): at.y = floor_
		ahead = at - _game.ride.car.global_position
	ahead = (ahead * Vector3(1, 0, 1)).normalized()
	if ahead == Vector3.ZERO: ahead = Vector3.BACK
	# From the first side on which an eye has room.
	for far: float in [2.9, 2.2, 1.6]:
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]:
			var eye := at + ahead.rotated(Vector3.UP, turn) * far
			var under: float = ground.floor_height_at(eye)
			if not is_finite(under) or absf(under - at.y) > 0.8 or not _game.walker.opens(at, Vector3(eye.x, under, eye.z)): continue
			_face(at, Vector3(eye.x, maxf(under, at.y) + 1.3, eye.z))
			return
	_face(at, at + ahead * 2.2 + Vector3.UP * 1.3)


func _light() -> void:
	if not _can_dress(): return
	var at: Transform3D = _game.shells[_home()].frame if open and not _stage.is_empty() else Transform3D.IDENTITY
	var told := open and _stage.has("glow")
	# The walls of the room throw no shadow, and the sun would lie on whoever stands behind them. Inside there is the light of the window.
	_game.rig.sun.light_cull_mask &= ~SHADED
	for part: GeometryInstance3D in _game.you.find_children("*", "GeometryInstance3D", true, false): part.layers = SHADED if told else 1
	_game.you.glow(_game._vec3(_stage.glow) if told else Vector3.ZERO, at.basis * _game._vec3(_stage.glow_from) if told else Vector3.UP)


func _done() -> void:
	var first := not chosen
	chosen = true
	_shut()
	if first:
		var cards: Array = _game.journey.opening_cards
		var hello: String = cards[-1].title + ". " if not cards.is_empty() else ""
		_game.hud.say(hello + str(_game.journey.venues.get(_home(), {}).get("welcome", "")), 7.0)
	_game._save_now()


func _shut() -> void:
	if not open: return
	open = false
	if _under: _under.queue_free()
	_under = null
	_light()
	_stage = {}
	_game.hud.visible = true
	_game.get_window().content_scale_aspect = _bars
	_game._fill_window()
	_game.hud.set_process_unhandled_key_input(true)
	AudioServer.set_bus_mute(0, _game._watched)
	_game.camera.cull_mask = 0xFFFFF
	_game.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_game.shoulder.reset()
	_game._cut_to(-1)


## Dragged with the pointer, as one turns a figure on a shelf.
func drag(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		_spin += event.relative.x * 7.0 / maxf(_game.get_viewport().get_visible_rect().size.y, 360.0)


## True while the screen is open: nothing else of the game goes on then.
func step(dt: float) -> bool:
	if not open:
		if chosen or _gave_up or not page or not _free_to_open() or _room().is_empty(): return false
		_begin()
	_waited += dt
	if not _heard and _waited > PATIENCE:
		# The page has no such screen. The trip goes on as it is.
		_gave_up = true
		_shut()
		return false
	_game._tend_figure()
	_turned = lerpf(_turned, _spin, 1.0 - exp(-14.0 * dt))
	_game._sync_camera(dt)
	var eye: Vector3 = _game.camera.global_position
	_game.air.follow(dt, eye, _game._where())
	if _game.road == null: _game._show_places(eye, OS.has_feature("web"))
	_game._open_eye(dt, eye)
	_game.hands.hide()
	_game.you.visible = true
	_game.you.step(dt, {"how": "foot", "at": _stand, "floor": _game.walker.ground.floor_height_at if _stage.is_empty() else Callable(), "spin": _turned})
	if _under: _under.rotation.y = _stand.basis.get_euler().y + _turned
	if _game.ride:
		_game.ride.car.show_at(dt, _game.camera, {"daylight": _game.rig.day, "rain": 0.0, "inside": false, "awake": false})
		_game.ride.car.light(_game.rig)
	return true


## The whole figure in the part of the window that the page leaves free.
func film(camera: Camera3D) -> void:
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(size.y, 1.0)
	var free := _free if _free.has_area() else (Rect2(0, 0, 0.6, 1) if aspect > 1.0 else Rect2(0, 0, 1, 0.5))
	var middle := _stand.origin + Vector3.UP * TALL * 0.39
	var far := maxf((middle - _eye).length(), 0.5)
	var tall := maxf(TALL * 0.5 / far / free.size.y, WIDE * 0.5 / far / free.size.x / aspect)
	camera.cull_mask = 1 | Surroundings.LAYER | PacificLight.LAYER
	camera.fov = clampf(rad_to_deg(2.0 * atan(tall)), 12.0, 100.0)
	camera.look_at_from_position(_eye, middle)
	# The lens is moved and not turned, or a figure near the edge would be drawn out.
	var off := free.get_center() * 2.0 - Vector2.ONE
	var high := 2.0 * camera.near * tan(deg_to_rad(camera.fov) * 0.5)
	camera.set_frustum(high, Vector2(-off.x * aspect, off.y) * high * 0.5, camera.near, camera.far)


## For window.storyState.
func for_page() -> Dictionary:
	var out := {"open": open, "first": not chosen, "who": _game.who if _game.you else "", "name": name}
	if not open: return out
	out.coming = _game._want_who if _game._want_who != _game.who else ""
	out.look = look
	out.nameMost = int(_data.get("name_most", 16))
	if _choices.is_empty():
		_choices.who = _data.get("figures", [])
		for part: String in _data.get("parts", {}):
			var names = Words.at("traveller.swatches." + part)
			var all: Array = _data.parts[part].colours
			_choices[part] = range(all.size()).map(func(i): return {"id": all[i].id, "colour": "#" + all[i].colour,
				"name": names[i] if names is Array and names.size() == all.size() else all[i].name})
	if Cast.here():
		_choices.face = Cast.faces(_game.who).map(func(one): return {"id": one.who})
		out.face = face
	out.choices = _choices
	return out

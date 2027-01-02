extends Control
## Controls for the fingers, made out of the game's own table of actions in keys.gd. A row of it says with `touch` where a thumb finds it, with `short` what stands on the button (`says` without it,
## "" for nothing but the icon), and with `icon` which picture of look.gd goes with that:
##
##   {"id": "walk", "keys": [KEY_W, KEY_A, KEY_S, KEY_D], "stick": "left", "says": "Walk", "in": ["foot"], "touch": "move"}
##   {"id": "run", "keys": [KEY_SHIFT], "says": "Run", "in": ["foot"], "touch": "edge"}
##   {"id": "look", "keys": [], "stick": "right", "says": "Look", "in": ["foot", "aim"], "touch": "look"}
##   {"id": "use", "keys": [KEY_E], "says": "Open, take, talk", "short": "Use", "icon": "hand", "in": ["foot", "fight"], "touch": {"foot": "main", "fight": "far"}}
##
##   var touch := Touch.new()
##   layer.add_child(touch)                      # over the game and its panels, under the screens of screen.gd
##   touch.loc = loc
##   touch.keys = keys
##   touch.looked.connect(view.turn_touch)       # in points, so that a dense screen turns no faster
##   touch.show_state("foot", {"calls": ["use"] if near else []})      # as often as you like
##
## Where: `move` the stick, `edge` the stick pushed over its rim, `look` the free picture, `main` the large button, `near` up to three beside it, `far` up to five beyond them, `side` up to three over
## the stick, `top` a row at the upper edge. Without a button of their own: `hold:use` and `twice:use` are what holding or double tapping the button of `use` does, and `tap`, `twice` and `hold` what
## a finger does on the free picture. A Dictionary gives a place for each state, an Array puts one action on several buttons.
##
## All of it arrives through keys.gd: `pressed`, `released`, `held`, `strength` and `way` answer as for a key. A finger belongs to what it touched first until it leaves. Whatever takes it away, or a
## screen that opens, lets go of everything, and `Keys.lost(event)` tells that from a finger that was lifted.

## A finger that was not on the stick moved by so many points: on the free picture, or while it holds a button.
signal looked(by: Vector2)

const Look := preload("look.gd")
const Keys := preload("keys.gd")
const Screen := preload("screen.gd")
const Words := preload("words.gd")
const Marks := preload("marks.gd")
const Arrange := preload("touch_arrange.gd")

## Degrees from level, seen from the large button. The first ones are the easiest to reach.
const AROUND := {"near": [0.0, 90.0, 45.0], "far": [0.0, 90.0, 45.0, 22.5, 67.5]}
const MOST := {"main": 1, "near": 3, "far": 5, "side": 3, "top": 5}
const DOES := ["move", "edge", "look", "tap", "twice", "hold"]
## All in points, before `large` and the room there is.
const MAIN := 38.0
const SMALL := 29.0
const RING := 56.0
const KNOB := 25.0
const NEAR := 84.0
const FAR := 165.0
const STEP := 64.0
const TOP := 46.0
const GAP := 8.0
const MARGIN := 12.0
const LETTERS := 12.0
## Nobody gets smaller ones than this, and a word that needs it is a fault.
const SMALLEST := 11.0
## Nothing that is pressed gets smaller than this, whatever is set.
const LEAST := 44.0
## How much smaller and larger the player may make one button.
const SIZES := Vector2(0.75, 1.4)
## Of the ring: where the stick begins, where it runs, and where it stops running.
const DEAD := 0.12
const RUNS := 1.16
const WALKS := 1.0
## Points that a finger may move and still mean a tap, and milliseconds.
const SLOP := 12.0
const TAP := 350
const HOLD := 420
const TWICE := 300

## The game's own table. Without one there is nothing to show.
var keys: set = _with_keys
## The game's own words, or null for plain ones.
var loc: set = _with_loc
## What the player set, see `Settings.standard({"touch": touch})`: the size from 0.85 to 1.3, how much shows through from 0 to 1, the side of the stick, and whether that waits in one place.
var large := 1.0:
	set(to): if to != large: large = to; refresh()
var clear := 0.5:
	set(to): if to != clear: clear = to; refresh()
var left_handed := false:
	set(to): if to != left_handed: left_handed = to; refresh()
var fixed := false:
	set(to): if to != fixed: fixed = to; refresh()
## Where the player has put buttons, and how large they are: {"main": {"x": 0.9, "y": 0.8, "size": 1.2}, "move": {"x": 0.2, "y": 0.75}}. A slot is a place and its number ("main", "near.1", "top.0",
## "move" for the stick), so it is the same place in every state. `x` is the middle of it as a share of the width from the side of the stick, so that a left hand gets it mirrored, `y` as a share of
## the height, both of what the notch leaves. `size` is 0.75 to 1.4, not for the stick. What is not in it stands where it always stands. `arrange()` lets the player change it, and the settings keep it.
## Nothing is ever put outside what the notch leaves or over another button: what the player moves goes first, and the rest makes way.
var layout := {}:
	set(to):
		var clean = fits_layout(to)
		clean = clean if clean != null else {}
		if clean == layout: return
		layout = clean
		_plan = clean
		refresh()
## Parts of the screen, as Rect2, whose fingers belong to somebody else, such as the game's own panels with buttons.
var taken := []
## What else can be pressed: [[Rect2, "use"]], such as the plate of a mark. It is drawn by whoever owns it.
var prompts := []
## Where the last finger landed on the free picture, for a game that asks what lies under a tap.
var tapped := Vector2.ZERO
var state := ""
## What can be pressed now: id, seat, rect, and what is drawn on it. For checks, and for panels that want to keep clear see `places`.
var buttons: Array = []
## How often something was drawn and how often everything was measured, for whoever counts.
var draws := 0
var layouts := 0

var _now := {}
var _fingers := {}
var _shown := false
var _unit := 1.0
# Pixels of one point of the buttons.
var _px := 1.0
var _room := Rect2()
var _home := Vector2.ZERO
# What the middle of the stick may reach, and what is its to land on.
var _reach := Rect2()
var _lands := Rect2()
var _does := {}
var _held_for := {}
var _twice_for := {}
# The finger left in the picture in which it came. Whoever asks `held` once a picture still has to see it.
var _ending := {}
var _began := {}
# Nobody hears that a key was let go while the tree stands still, so they hear it afterwards.
var _owed := PackedStringArray()
var _last := {"id": "", "at": -9999}
# Until when a new state settles, and which buttons stood in the same place before it.
var _waits := 0
var _were := []
var _cut := Vector4.ZERO
var _asked := 0.0
var _since := 0.0
# The release of a key is told with the next picture, as another event is on its way just now.
var _later := false
# The mouse that Godot makes out of a finger is on its way to a panel.
var _theirs := false
var _face := Control.new()
var _ring := Control.new()
var _knob := Control.new()
var _atlas: ImageTexture
var _cells := {}
var _made := []
var _written := {}
var _caps := {}
var _ink := Color.WHITE
var _upon := Color.BLACK
var _told: JavaScriptObject
# The layout that the buttons are placed by: `layout`, or another one that the screen of arranging shows.
var _plan := {}


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_ALWAYS
	for one in [_ring, _knob, _face]:
		one.mouse_filter = MOUSE_FILTER_IGNORE
		one.visible = false
		add_child(one)
	_face.draw.connect(_draw_face)
	_ring.draw.connect(_draw_ring)
	_knob.draw.connect(func() -> void: _round(_knob, "knob", KNOB))


func _enter_tree() -> void: if keys: keys.fingers = true


func _ready() -> void:
	refresh()
	if not OS.has_feature("web"): return
	# Safari may take a page away or turn it without ending the touches.
	_told = JavaScriptBridge.create_callback(func(_what): let_go(); _since = 0.0; _asked = 9.0)
	for on in [["document", "visibilitychange"], ["window", "orientationchange"], ["window", "pagehide"]]: JavaScriptBridge.get_interface(on[0]).addEventListener(on[1], _told)


func _exit_tree() -> void:
	# The tree is being taken apart: nobody is told, but nothing stays held.
	for id in _began.keys(): if keys: keys.finger(id, 0.0)
	for finger in _fingers.values(): if keys and finger.kind == "stick": keys.finger(finger.id, 0.0)
	for gone in [_fingers, _began, _ending]: gone.clear()
	_owed.clear()
	_shown = false
	if keys:
		keys.fingers = false
		keys.finger_caps = {}


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_VISIBILITY_CHANGED:
			if is_inside_tree() and (what != NOTIFICATION_VISIBILITY_CHANGED or not is_visible_in_tree()): let_go()
		NOTIFICATION_RESIZED:
			if not is_inside_tree(): return
			let_go()
			_since = 0.0
			refresh()


# --- for the game

## What goes on now: the state, as in `in` of the rows, and what of it changes from moment to moment. "" shows nothing and leaves every finger to others, as in a scene.
##   calls    ids that something waits for. They get a ring of light
##   away     ids that can do nothing now. Their place stays empty, so that no other button moves under a thumb
##   shows    {"use": {"short": "Talk", "icon": "talk"}}: another word or picture for the moment
##   settles  so many seconds after a new state has begun, a finger that lands on the free picture, a mark or a button that did not stand there before does nothing. For a card or a scene that comes
##            up while a thumb still strikes. The stick, turning the view and whatever is held go on. Real seconds, also in slow motion
func show_state(to: String, now := {}) -> void:
	if to == state and now == _now: return
	if to != state:
		_were = buttons.map(func(b): return [b.id, b.slot])
		_waits = Time.get_ticks_msec() + roundi(float(now.get("settles", 0.0)) * 1000.0)
		# Nor does the end of a tap that was meant for what went before.
		if now.get("settles", 0.0) > 0.0: for finger in _fingers.values(): if finger.kind == "free" and not finger.id: finger.done = true
	var same: bool = to == state and now.get("away", []) == _now.get("away", []) and now.get("shows", {}) == _now.get("shows", {})
	state = to
	_now = now.duplicate(true)
	if same:
		_face.queue_redraw()
		return
	_arrange()
	_keep_or_drop()
	if is_inside_tree(): _see()


## Lets go of everything at once. Called by itself when a screen opens, the focus goes, the window turns or another device is used.
func let_go() -> void:
	for i in _fingers.keys(): _end(i, true)
	for id in _ending.keys(): _up(id, true)
	_last.at = -9999


## Measures and draws everything again. Needed after `Look` or `Screen.insets` were changed by hand.
func refresh() -> void:
	if not is_inside_tree(): return
	_cut = Screen.cut_off(self, size)
	_written.clear()
	_caps.clear()
	_arrange()
	_keep_or_drop()


## What the controls cover now, in pixels, so that panels and marks keep clear of it: give it to `marks.taken`. Empty while they are hidden.
func places() -> Array:
	if not _shown: return []
	var out: Array = buttons.map(func(b): return b.rect)
	if _does.has("move"): out.append(Rect2(_home, Vector2.ZERO).grow(RING * _px))
	return out


## What is wrong with the table, for a check. `words` also measures whether every word can be read on its button, in this language and at this size.
func faults(words := false) -> PackedStringArray:
	if keys == null: return PackedStringArray()
	var out := faults_in(keys.rows)
	if words and is_inside_tree():
		var was := [state, _now]
		for at in _states(keys.rows):
			state = at
			_now = {}
			_arrange(false)
			for b in buttons: if not b.fits: out.append("“%s” does not fit when %s" % [b.word, at])
		state = was[0]
		_now = was[1]
		_arrange(false)
	return out


static func faults_in(rows: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for at in _states(rows):
		var many := {}
		var ids := {}
		for row in rows: if row["in"].is_empty() or at in row["in"]: ids[row.id] = row
		for id in ids:
			if ids[id].has("icon") and not Look.icons.has(ids[id].icon): out.append("%s has the icon %s, which nobody drew" % [id, ids[id].icon])
			for seat: String in _seats(ids[id], at):
				var base := seat.get_slice(":", 1) if ":" in seat else ""
				if base:
					if seat.get_slice(":", 0) not in ["hold", "twice"]: out.append("%s is on %s, which is no place" % [id, seat])
					elif not ids.has(base) or not _seats(ids[base], at).any(func(s): return MOST.has(s)): out.append("%s is on %s, and %s has no button when %s" % [id, seat, base, at])
				elif seat not in DOES and not MOST.has(seat): out.append("%s is on %s, which is no place" % [id, seat])
				many[seat] = many.get(seat, 0) + 1
				if many[seat] == MOST.get(seat, 1) + 1: out.append("More than %d on %s when %s" % [MOST.get(seat, 1), seat, at])
	for row in rows:
		if row.get("touch") is Dictionary and row["in"]: for at in row.touch: if at not in row["in"]: out.append("%s has a place when %s, and does not work then" % [row.id, at])
	return out


# --- fingers

func _process(dt: float) -> void:
	if _owed and not get_tree().paused:
		var all := _owed
		_owed = PackedStringArray()
		for id in all: if not _began.has(id): _send(id, false, true)
	_see()
	if not _plays():
		if _fingers or _ending: let_go()
		return
	for id in _ending.keys(): if _was_seen(id): _up(id, false)
	if _held_for and _fingers:
		var now := Time.get_ticks_msec()
		for finger in _fingers.values():
			if finger.id or finger.kind not in ["button", "free"] or finger.kind == "free" and finger.far: continue
			if not _held_for.has(finger.on) or finger.done or now - finger.since < HOLD: continue
			finger.done = true
			finger.id = _held_for[finger.on]
			_down(finger.id)
	if not (OS.has_feature("web") or OS.has_feature("mobile")): return
	# Safari tells about the notch a little after the phone has turned.
	_asked += dt
	_since += dt
	if _asked < (1.0 if _since < 6.0 else 5.0): return
	_asked = 0.0
	if Screen.cut_off(self, size) != _cut: refresh()


# A state to show, no screen over it, and the game has not hidden us.
func _plays() -> bool: return state != "" and keys != null and not Screen.any_open() and is_visible_in_tree()


func _see() -> void:
	var now: bool = _plays() and keys.using_touch()
	if now == _shown: return
	_shown = now
	# Colours, letters and language may be others than when it went.
	if now: refresh()
	for one in [_ring, _knob]: one.visible = now and _does.has("move")
	_face.visible = now
	if not now: let_go()


func _input(event: InputEvent) -> void:
	if keys == null: return
	# Nobody presses a button that was not there yet.
	var seen := _shown
	keys.notice(event)
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		_mouse(event)
		return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag): return
	_see()
	var here := make_input_local(event)
	if event is InputEventScreenDrag:
		if not _fingers.has(event.index): return
		_moved(_fingers[event.index], here.position)
	elif event.canceled or not event.pressed:
		if not _fingers.has(event.index): return
		_fingers[event.index].at = here.position
		_end(event.index, event.canceled)
	else:
		# The browser lost the end of the last touch with this number.
		if _fingers.has(event.index): _end(event.index, true)
		if not _plays() or _is_taken(here.position): return
		_lands_on(event.index, here.position, seen)
	if not is_inside_tree(): return
	# What was pressed may have opened a screen.
	if (_fingers or _ending) and not _plays(): let_go()
	# At the very end: every event that was sent meanwhile has begun this anew.
	get_viewport().set_input_as_handled()


# It comes before the finger that it is made of. In play nobody must take it for a mouse, but the panels in `taken` are pressed by it.
func _mouse(event: InputEventMouse) -> void:
	if not _plays(): return
	if event is InputEventMouseButton and event.pressed: _theirs = _is_taken(make_input_local(event).position)
	if not _theirs: get_viewport().set_input_as_handled()


func _is_taken(at: Vector2) -> bool: return taken.any(func(part): return part.has_point(at))


func _lands_on(index: int, at: Vector2, seen: bool) -> void:
	# `on` is the button, `id` what this finger holds down, `done` that it has already done what it came for. The one that wakes us came for nothing but the stick or a look.
	var finger := {"kind": "free", "on": "", "id": "", "from": at, "at": at, "since": Time.get_ticks_msec(), "far": false, "done": not seen, "edge": false}
	_fingers[index] = finger
	var hit := _hit(at) if seen else {}
	var on: String = hit.get("id", "")
	if finger.since < _waits:
		if on and [on, hit.slot] not in _were:
			finger.kind = "spent"
			return
		if not on: finger.done = true
	if on:
		finger.kind = "button"
		finger.on = on
	elif _does.has("move") and not _fingers.values().any(func(f): return f.kind == "stick") and (at.distance_to(_home) < RING * _px * 1.25 if fixed else _lands.has_point(at)):
		finger.kind = "stick"
		if fixed: finger.from = _home
		else: _stand(at)
		_steer(finger)
		return
	else: tapped = at
	if not finger.done and _twice_for.has(finger.on) and _last.id == finger.on and finger.since - _last.at < TWICE and (on or _last.where.distance_to(at) < LEAST * _unit):
		finger.done = true
		# A third tap is a first one again.
		_last.at = -9999
		if _ending.has(on): _up(on, false)
		finger.id = _twice_for[finger.on]
		_down(finger.id)
	elif on and not _held_for.has(on):
		finger.id = on
		_down(on)


func _moved(finger: Dictionary, at: Vector2) -> void:
	var by: Vector2 = at - finger.at
	finger.at = at
	if finger.kind == "stick":
		_steer(finger)
		return
	if finger.kind == "spent": return
	if not finger.far:
		if at.distance_to(finger.from) < SLOP * _unit: return
		finger.far = true
		# What it moved until then was not lost on the free picture, but a thumb on a button only settles.
		if finger.kind == "free": by = at - finger.from
	if _does.has("look"): looked.emit(by / _unit)


func _end(index: int, lost: bool) -> void:
	# A game that hears one end may have ended all the others.
	if not _fingers.has(index): return
	var finger: Dictionary = _fingers[index]
	_fingers.erase(index)
	if finger.kind == "stick":
		if keys: keys.finger(finger.id, 0.0)
		if finger.edge: _let(finger.runs, lost)
		_stand(_home)
		_knob.position = _home
		_ring.queue_redraw()
		return
	if finger.id: _let(finger.id, lost)
	var now := Time.get_ticks_msec()
	if lost or finger.done or finger.kind == "spent": return
	var does: String = finger.on
	if finger.kind == "free":
		if finger.far or now - finger.since > TAP: return
		does = _does.get("tap", "")
	elif not finger.id and finger.far and _hit(finger.at).get("id", "") != does: return
	_last = {"id": finger.on, "at": now, "where": finger.at}
	# A button that can also be held, or the free picture: now we know that it was a tap.
	if does and not finger.id:
		_down(does)
		_let(does, false)


# The state changed under the fingers. Who still has a button keeps it, and the thumb on the stick goes on with the stick of the new state.
func _keep_or_drop() -> void:
	var there := {}
	for b in buttons: there[b.id] = true
	for one in prompts: there[one[1]] = true
	var held := there.keys() + _held_for.values() + _twice_for.values()
	for finger in _fingers.values():
		match finger.kind:
			"stick":
				if _does.get("move", "") != finger.id or _does.get("edge", "") != finger.get("runs", ""):
					keys.finger(finger.id, 0.0)
					if finger.edge: _let(finger.runs, true, finger)
					finger.edge = false
					if not _does.has("move"): finger.kind = "spent"
					else: _steer(finger)
			"button":
				if there.has(finger.on) and (not finger.id or finger.id in held): continue
				finger.kind = "spent"
				if finger.id: _let(finger.id, true, finger)
				finger.id = ""
			"free":
				if not finger.id or finger.id in held: continue
				_let(finger.id, true, finger)
				finger.id = ""


func _steer(finger: Dictionary) -> void:
	var v: Vector2 = (finger.at - finger.from) / (RING * _px)
	var far := v.length()
	finger.id = _does.move
	finger.runs = _does.get("edge", "")
	var strong := clampf((far - DEAD) / (1.0 - DEAD), 0.0, 1.0)
	var to := v / far * strong if far > 0.0 else Vector2.ZERO
	keys.finger(finger.id, Vector2(to.x, -to.y))
	_knob.position = _ring.position + v.limit_length(1.0) * (RING - KNOB * 0.5) * _px
	var runs: bool = finger.runs != "" and far > (WALKS if finger.edge else RUNS)
	if runs == finger.edge: return
	finger.edge = runs
	_ring.queue_redraw()
	if runs: _down(finger.runs)
	else: _let(finger.runs, false)


# The ring stands under the thumb, as near as the edges and the other buttons allow.
func _stand(at: Vector2) -> void:
	_ring.position = at.clamp(_reach.position, _reach.end)
	_ring.self_modulate.a = 0.6 if at == _home and not fixed else 1.0
	_knob.position = _ring.position


func _hit(at: Vector2) -> Dictionary:
	var best := {}
	var least := GAP * 0.5 * _unit
	for b in buttons:
		# Round at both ends, and a little beyond the rim still counts for the nearest.
		var r: float = b.rect.size.y * 0.5
		var along := Vector2(clampf(at.x, b.rect.position.x + r, b.rect.end.x - r), b.rect.position.y + r)
		var far := maxf(at.distance_to(along) - r, -r)
		if far < least:
			least = far
			best = b
	if best: return best
	# Ids without a button, but works: the game said that it can be pressed there.
	for one in prompts:
		var box: Rect2 = one[0]
		if box.grow_individual(maxf(0.0, LEAST * _unit - box.size.x) * 0.5, maxf(0.0, LEAST * _unit - box.size.y) * 0.5, maxf(0.0, LEAST * _unit - box.size.x) * 0.5, maxf(0.0, LEAST * _unit - box.size.y) * 0.5).has_point(at): return {"id": one[1], "slot": ""}
	return {}


# --- what the rest of the game hears

func _owned(id: String, but = null) -> bool:
	return _fingers.values().any(func(f): return not is_same(f, but) and (f.kind != "stick" and f.id == id or f.edge and f.get("runs", "") == id))


func _down(id: String) -> void:
	if _ending.has(id): _up(id, false)
	# A second finger on the same thing.
	if _began.has(id): return
	_began[id] = [Engine.get_process_frames(), Engine.get_physics_frames()]
	keys.finger(id, 1.0)
	_face.queue_redraw()
	_send(id, true)


func _let(id: String, lost: bool, from = null) -> void:
	if not _began.has(id) or _owned(id, from): return
	if not lost and not _was_seen(id): _ending[id] = true
	else: _up(id, lost)


func _was_seen(id: String) -> bool:
	return not _began.has(id) or Engine.get_process_frames() > _began[id][0] and Engine.get_physics_frames() > _began[id][1]


func _up(id: String, lost: bool) -> void:
	_ending.erase(id)
	if not _began.erase(id): return
	if keys: keys.finger(id, 0.0)
	_face.queue_redraw()
	if _later or get_tree().paused: _owed.append(id)
	else: _send(id, false, lost)


func _send(id: String, down: bool, lost := false) -> void: get_viewport().push_input(Keys.finger_event(id, down, lost), true)


# --- where everything stands

func _with_keys(to) -> void:
	if keys:
		let_go()
		if keys.changed.is_connected(_device): keys.changed.disconnect(_device)
	keys = to
	if keys == null: return
	keys.fingers = true
	keys.changed.connect(_device)
	for line in faults(): push_error(line)
	refresh()


func _with_loc(to) -> void:
	if loc and loc.changed.is_connected(_language): loc.changed.disconnect(_language)
	loc = to
	if loc: loc.changed.connect(_language)
	refresh()


func _language(_to) -> void: refresh()


# It comes out of the middle of a key that is being pressed.
func _device() -> void:
	if not is_inside_tree(): return
	_later = true
	_see()
	_later = false


static func _seats(row: Dictionary, at: String) -> Array:
	var to = row.get("touch", "")
	if to is Dictionary: to = to.get(at, "")
	return to if to is Array else [to] if to else []


static func _states(rows: Array) -> Array:
	var out := {}
	for row in rows:
		for at in row["in"]: out[at] = true
		if row.get("touch") is Dictionary: for at in row.touch: out[at] = true
	return out.keys() if out else ["always"]


func _word_of(row: Dictionary) -> String: return Words.say(loc, _now.get("shows", {}).get(row.id, {}).get("short", row.get("short", row.says)))


# `tells` also puts the names into keys.gd.
func _arrange(tells := true) -> void:
	if keys == null or not is_inside_tree() or size.x < 2.0 or size.y < 2.0: return
	layouts += 1
	_unit = Screen.point(self, size)
	var edge := MARGIN * _unit
	_room = Rect2(Vector2.ZERO, size).grow_individual(-maxf(_cut.x, edge), -maxf(_cut.y, edge), -maxf(_cut.z, edge), -maxf(_cut.w, edge))
	# The size comes from the whole table, so that nothing grows or shrinks when the state changes.
	var used := {}
	for at in _states(keys.rows):
		var many := {}
		for row in keys.rows: for seat in _seats(row, at): if row["in"].is_empty() or at in row["in"]: many[seat] = many.get(seat, 0) + 1
		for seat in many: used[seat] = maxi(used.get(seat, 0), many[seat])
	var out := MAIN + 2.0 + (FAR + SMALL if used.has("far") else NEAR + SMALL if used.has("near") else MAIN)
	var ring := RING * 2.0 if used.has("move") else 0.0
	var beside := maxf(ring, STEP * used.get("side", 0))
	var up := maxf(out, ring + (STEP + GAP if used.has("side") else 0.0))
	var wants := clampf(large, 0.85, 1.3) * (1.0 + 0.3 * maxf(0.0, Look.text_scale - 1.0))
	var fits := minf((_room.size.y / _unit - (TOP + GAP if used.has("top") else 0.0)) / up, (_room.size.x / _unit - GAP * 2.0) / (out + beside))
	_px = _unit * maxf(LEAST / (SMALL * 2.0), minf(wants, fits))
	_does.clear()
	_held_for.clear()
	_twice_for.clear()
	var rows := {}
	for row in keys.rows:
		if state == "" or not (row["in"].is_empty() or state in row["in"]): continue
		for seat: String in _seats(row, state):
			if seat.begins_with("hold"): _held_for[seat.get_slice(":", 1) if ":" in seat else ""] = row.id
			elif seat.begins_with("twice"): _twice_for[seat.get_slice(":", 1) if ":" in seat else ""] = row.id
			elif seat in DOES: _does[seat] = row.id
			elif MOST.has(seat):
				if not rows.has(seat): rows[seat] = []
				rows[seat].append(row)
	_paint()
	_home = _corner(true, Vector2(RING, RING) * _px)
	var half := _room.size.x - (out * _px + GAP * _unit + RING * _px)
	_reach = Rect2(_home, Vector2.ZERO)
	# As far towards the middle as the buttons leave, and as high as a thumb turns.
	var high := RING * 2.0 * _px + minf(RING * 1.6 * _px, maxf(0.0, _room.size.y - (TOP + GAP * 2.0) * _unit - (RING * 2.0 + (STEP if used.has("side") else 0.0)) * _px))
	_reach = _reach.expand(_corner(true, Vector2(clampf(half, RING * _px, size.x * 0.4), high - RING * _px)))
	var inner := _corner(true, Vector2(minf(half + RING * _px, size.x * 0.45), high))
	_lands = Rect2(inner, Vector2.ZERO).expand(Vector2(0.0 if _stick_left() else size.x, size.y))
	buttons = []
	for seat in rows:
		if seat == "top":
			_top(rows.top)
			continue
		for i in mini(rows[seat].size(), MOST[seat]):
			var r := (MAIN if seat == "main" else SMALL) * _px
			var at: Vector2
			if seat == "side": at = _corner(true, Vector2((SMALL + STEP * i) * _px, high + GAP * _unit + SMALL * _px))
			else:
				at = Vector2.ONE * (MAIN + 2.0)
				if seat != "main": at += Vector2.from_angle(deg_to_rad(AROUND[seat][i])) * (NEAR if seat == "near" else FAR)
				at = _corner(false, at * _px)
			_add(rows[seat][i], seat, Rect2(at, Vector2.ZERO).grow(r), true, seat if seat == "main" else "%s.%d" % [seat, i])
	_settle(used.has("move"))
	_stand_again()
	if tells: _name()
	_face.queue_redraw()
	_ring.queue_redraw()
	_knob.queue_redraw()


func _stick_left() -> bool: return not left_handed


# So far from the lower corner of the stick, or of the buttons.
func _corner(stick: bool, by: Vector2) -> Vector2:
	return Vector2(_room.position.x + by.x if stick == _stick_left() else _room.end.x - by.x, _room.end.y - by.y)


func _stand_again() -> void:
	for finger in _fingers.values(): if finger.kind == "stick" and _does.has("move"): return
	_stand(_home)
	for one in [_ring, _knob]: one.visible = _shown and _does.has("move")


# What the player moved goes where the player put it, then the rest where it always stands, each inside what the notch leaves and clear of all that came before it. Without a layout of the
# player's this changes nothing, unless a window is so small that the places where things always stand touch each other. Then what a thumb needs most stays, whatever the order of the table.
func _settle(stick: bool) -> void:
	var items := []
	if stick: items.append({"slot": "move", "rect": Rect2(_home, Vector2.ZERO).grow(RING * _px)})
	for seat in MOST: items.append_array(buttons.filter(func(b): return b.slot.get_slice(".", 0) == seat))
	var gap := GAP * 0.5 * _unit
	if _plan.is_empty():
		var crowded := false
		for i in items.size():
			for k in i: if items[i].rect.grow(gap * 0.5).intersects(items[k].rect.grow(gap * 0.5)): crowded = true
		if not crowded: return
	var done := []
	for one in items.filter(func(it): return _plan.has(it.slot)) + items.filter(func(it): return not _plan.has(it.slot)):
		var r: Rect2 = one.rect
		if _plan.has(one.slot):
			var first_size := r.size
			var k := 1.0 if one.slot == "move" else maxf(float(_plan[one.slot].size), LEAST * _unit / minf(r.size.x, r.size.y))
			r = Rect2(_at_share(_plan[one.slot]) - r.size * k * 0.5, r.size * k)
			# No smaller than its word can be read on it, however small the player asked for it.
			if k < 1.0:
				one.rect = r
				_write(one)
				while not one.fits and r.size.x < first_size.x:
					r = r.grow(r.size.x * 0.03)
					one.rect = r
					_write(one)
		r.position = r.position.clamp(_room.position, (_room.end - r.size).max(_room.position))
		if done.any(func(o: Rect2) -> bool: return o.grow(gap).intersects(r)):
			r.position = Marks.beside(r, done.map(func(o: Rect2) -> Rect2: return o.grow(gap)), _room)
		done.append(r)
		if one.slot == "move":
			_home = r.get_center()
			continue
		one.rect = r
		_write(one)
	if stick:
		# Once the player has arranged anything, the stick waits at its place, so that it never comes over a button that was put near it, and a thumb finds it close by.
		_reach = Rect2(_home, Vector2.ZERO)
		_lands = Rect2(_home, Vector2.ZERO).grow(RING * _px * 1.8).intersection(_room)


func _at_share(want: Dictionary) -> Vector2:
	var x: float = want.x * _room.size.x
	return Vector2(_room.position.x + x if _stick_left() else _room.end.x - x, _room.position.y + want.y * _room.size.y)


## The entry of `layout` that puts a slot with its middle at `at`, in pixels, `size` times as large as it is at first.
func share(at: Vector2, size := 1.0) -> Dictionary:
	var x := at.x - _room.position.x if _stick_left() else _room.end.x - at.x
	return fits_layout({"main": {"x": x / maxf(1.0, _room.size.x), "y": (at.y - _room.position.y) / maxf(1.0, _room.size.y), "size": size}}).main


## How much smaller and larger one button may be made, as `SIZES`, for whoever holds only an instance.
func sizes() -> Vector2: return SIZES


## A layout as it can be used, from whatever was saved, or null if it is none at all. Unknown slots and values that are not numbers are left out.
static func fits_layout(value) -> Variant:
	if not value is Dictionary: return null
	var out := {}
	for slot in value:
		var one = value[slot]
		if not slot is String or not one is Dictionary: continue
		var seat: String = slot.get_slice(".", 0)
		var many: String = slot.get_slice(".", 1) if "." in slot else ""
		if not (slot in ["main", "move"] or MOST.has(seat) and seat != "main" and many.is_valid_int() and int(many) >= 0 and int(many) < MOST[seat]): continue
		var numbers := [one.get("x"), one.get("y"), one.get("size", 1.0)]
		if not numbers.all(func(n): return (n is float or n is int) and is_finite(n)): continue
		# Rounded, so that it is the same after it was written down and read again.
		out[slot] = {"x": snappedf(clampf(numbers[0], 0.0, 1.0), 0.0001), "y": snappedf(clampf(numbers[1], 0.0, 1.0), 0.0001), "size": snappedf(clampf(numbers[2], SIZES.x, SIZES.y), 0.01)}
	return out


## Every slot that has a button in any state, or the stick, as the player can arrange them: [{"slot", "word", "icon", "rect"}], in pixels, laid out by `with` or by `layout`.
func slots(with = null) -> Array:
	if keys == null or not is_inside_tree(): return []
	var was := [state, _now]
	var plan = fits_layout(with) if with != null else layout
	_plan = plan if plan != null else {}
	var out := {}
	for at in _states(keys.rows):
		state = at
		_now = {}
		_arrange(false)
		if _does.has("move") and not out.has("move"): out.move = {"slot": "move", "word": Words.say(loc, "ui.touch.stick"), "icon": "", "rect": Rect2(_home, Vector2.ZERO).grow(RING * _px)}
		for b in buttons: if not out.has(b.slot): out[b.slot] = {"slot": b.slot, "word": b.word, "icon": b.icon, "rect": b.rect}
	_plan = layout
	state = was[0]
	_now = was[1]
	_arrange(false)
	return out.values()


## Opens a screen over the one on top, or over the game, where the player moves these buttons, makes them larger or smaller, and can go back to the first arrangement. When it closes the new
## `layout` is in use and `done` is called with it, to be saved: the row of `Settings.standard` does that.
func arrange(done := Callable()) -> Control:
	var made := Arrange.new()
	made.closed.connect(made.queue_free, CONNECT_ONE_SHOT)
	var over := Screen.top()
	if over: over.lay_over(made, made.hold.bind(self, done))
	else:
		get_parent().add_child(made)
		made.loc = loc
		made.keys = keys
		made.hold(self, done)
	return made


func _add(row: Dictionary, seat: String, rect: Rect2, with_icon := true, slot := "") -> void:
	if row.id in _now.get("away", []): return
	var b := {"id": row.id, "seat": seat, "slot": slot if slot else seat, "rect": rect, "word": _word_of(row), "icon": str(_now.get("shows", {}).get(row.id, {}).get("icon", row.get("icon", ""))) if with_icon else "", "lines": [], "points": 0, "fits": true}
	_write(b)
	buttons.append(b)


# Along the upper edge, from the corner over the buttons inwards. Too long a row first does without pictures and then without large letters.
func _top(rows: Array) -> void:
	var high := TOP * _unit
	var face := Look.inter(650)
	for with_icon in [true, false]:
		for most in [Look.points(LETTERS, _unit), roundi(LETTERS * _unit)]:
			var at := 0.0
			var boxes := []
			for row in rows.slice(0, MOST.top):
				var word := _word_of(row)
				var icon: bool = (with_icon or not word) and row.has("icon")
				var wide := high if not word else maxf(high, Look.wide(word, face, most) + (22.0 + (26.0 if icon else 0.0)) * _unit)
				boxes.append(Rect2(_room.end.x - at - wide if _stick_left() else _room.position.x + at, _room.position.y, wide, high))
				at += wide + GAP * _unit
			if at - GAP * _unit > _room.size.x and (with_icon or most > roundi(LETTERS * _unit)): continue
			for i in boxes.size(): _add(rows[i], "top", boxes[i], with_icon or not _word_of(rows[i]), "top.%d" % i)
			return


# How the word stands on its button: as large as the player wants letters if that fits, and rather without the picture than much smaller. Measuring letters is most of the work of a change, so each is
# measured once.
func _write(b: Dictionary) -> void:
	var of := [b.word, b.icon, b.seat == "top", b.rect.size]
	if not _written.has(of):
		_measure(b)
		_written[of] = [b.icon, b.lines, b.points, b.fits]
	var got: Array = _written[of]
	b.merge({"icon": got[0], "lines": got[1], "points": got[2], "fits": got[3]}, true)
	if b.seat == "top": b.fits = b.fits and _room.grow(1.0).encloses(b.rect)


func _measure(b: Dictionary) -> void:
	var face := Look.inter(650)
	var most := Look.points(LETTERS, _unit)
	var least := mini(most, roundi(SMALLEST * _unit))
	b.points = most
	b.fits = true
	if not b.word: return
	if b.seat == "top":
		b.lines = [b.word]
		while b.points > least and Look.wide(b.word, face, b.points) > b.rect.size.x - (16.0 + (26.0 if b.icon else 0.0)) * _unit: b.points -= 1
		b.fits = Look.wide(b.word, face, b.points) <= b.rect.size.x - 16.0 * _unit
		return
	var r: float = b.rect.size.x * 0.5 - 2.5 * _unit
	var halves := []
	var parts: PackedStringArray = b.word.split(" ", false)
	for i in range(1, parts.size()): halves.append([" ".join(parts.slice(0, i)), " ".join(parts.slice(i))])
	# A circle is narrower the further a line is from its middle.
	var fits := func(lines: Array, points: int, down: float) -> bool:
		var tall := absf(down) + points * (0.42 if lines.size() == 1 else 1.02)
		return tall < r and lines.all(func(line): return Look.wide(line, face, points) <= 2.0 * sqrt(r * r - tall * tall))
	if b.icon:
		for points in range(most, maxi(least, floori(most * 0.9)) - 1, -1):
			if not fits.call([b.word], points, _drop(b)): continue
			b.points = points
			b.lines = [b.word]
			return
		b.icon = ""
	for points in range(most, least - 1, -1):
		for lines in [[b.word]] + halves:
			if not fits.call(lines, points, 0.0): continue
			b.points = points
			b.lines = lines
			return
	b.points = least
	b.lines = [b.word]
	b.fits = false


# How far under the middle the word stands when there is a picture over it.
func _drop(b: Dictionary) -> float: return b.rect.size.y * 0.5 * 0.42


func _picture(b: Dictionary) -> float: return b.rect.size.y * (0.37 if b.word else 0.46)


# What a hint calls each of them under a finger: as in this state, and whatever is not of this state as in its own.
func _name() -> void:
	if not _caps: for at in _states(keys.rows): _name_in(at, _caps)
	var caps := _caps.duplicate()
	if state: _name_in(state, caps)
	keys.finger_caps = caps


func _name_in(at: String, caps: Dictionary) -> void:
	var on := {}
	for row in keys.rows:
		if not (row["in"].is_empty() or at in row["in"]): continue
		for seat: String in _seats(row, at):
			if ":" in seat: on[row.id] = seat.split(":")
			elif MOST.has(seat): caps[row.id] = _word_of(row) if _word_of(row) else Words.say(loc, row.says)
			else: caps[row.id] = Words.say(loc, {"move": "ui.touch.stick", "edge": "ui.touch.edge", "look": "ui.touch.look", "tap": "ui.touch.tap", "twice": "ui.touch.tap_twice", "hold": "ui.touch.tap_hold"}.get(seat, ""))
	for id in on: caps[id] = Words.say(loc, {"hold": "ui.touch.hold", "twice": "ui.touch.twice"}.get(on[id][0], ""), {"what": caps.get(on[id][1], "")})


# --- what it looks like

# One picture with everything in it but the letters, so that the whole of it is one draw call and the letters one or two more. In the colours of look.gd, which may change.
func _paint() -> void:
	var ground := Color(Look.plate, 1.0)
	_ink = Look.legible(Look.ink, ground, 4.6)
	var bright := Color(Look.accent, 1.0)
	_upon = Look.legible(ground if Look.contrast(ground, bright) >= Look.contrast(_ink, bright) else _ink, bright)
	var names := {}
	for row in keys.rows: if row.has("icon") and row.has("touch"): names[row.icon] = true
	for id in _now.get("shows", {}): if _now.shows[id].has("icon"): names[_now.shows[id].icon] = true
	# Keeps those of before: what comes and goes is not painted each time.
	if _made: for name in _made[-1]: names[name] = true
	var all := names.keys().filter(func(name): return Look.icons.has(name))
	all.sort()
	var made := [snappedf(_px, 0.01), ground, _ink, bright, clear, all]
	if made == _made: return
	_made = made
	var solid := lerpf(0.94, least_solid(_ink, ground), clampf(clear, 0.0, 1.0))
	var mark := Look.legible(bright, ground, 3.0)
	var parts := []
	_cells.clear()
	# A Dictionary, for a function in place only has copies of the plain values around it.
	var pen := {"x": 1.0, "y": 1.0, "high": 0.0}
	# Each with room around it, as a neighbour would show at its rim.
	var place := func(name: String, side: float, inside: String) -> void:
		if pen.x + side > clampf(800.0 * _px, 800.0, 2046.0):
			pen.merge({"x": 1.0, "y": pen.y + pen.high + 2.0, "high": 0.0}, true)
		parts.append("<g transform='translate(%.2f %.2f) scale(%.4f)'>%s</g>" % [pen.x, pen.y, side / 100.0, inside])
		_cells[name] = Rect2(pen.x, pen.y, side, side)
		pen.x += side + 2.0
		pen.high = maxf(pen.high, side)
	var disc := func(fill: Color, line: Color, wide: float, inner := Color.TRANSPARENT) -> String:
		var out := "<circle cx='50' cy='50' r='%.2f' fill='#%s' fill-opacity='%.3f' stroke='#%s' stroke-opacity='%.3f' stroke-width='%.2f'/>" % [49.5 - wide * 0.5, fill.to_html(false), fill.a, line.to_html(false), line.a, wide]
		if inner.a > 0.0: out += "<circle cx='50' cy='50' r='%.2f' fill='none' stroke='#%s' stroke-opacity='%.3f' stroke-width='1.5'/>" % [48.7 - wide, inner.to_html(false), inner.a]
		return out
	var button := ceilf(MAIN * 2.0 * _px)
	var ring := ceilf(RING * 2.0 * _px)
	# The rim of the plate's own colour holds it together before bright sand as at night.
	place.call("plain", button, disc.call(Color(ground, solid), Color(_ink, 0.42), 1.8))
	place.call("calls", button, disc.call(Color(ground, maxf(solid, 0.85)), mark, 5.5))
	place.call("held", button, disc.call(bright, Color(ground, 0.5), 1.8))
	place.call("knob", ceilf(KNOB * 2.0 * _px), disc.call(Color(_ink, 0.82), Color(ground, 0.6), 3.0))
	place.call("ring", ring, disc.call(Color(ground, 0.32), Color(_ink, 0.7), 1.6, Color(ground, 0.5)))
	place.call("runs", ring, disc.call(Color(ground, 0.32), mark, 3.6, Color(ground, 0.5)))
	var line := ceilf(MAIN * 2.0 * 0.4 * _px)
	for name in all:
		place.call("icon " + name, line, "<g transform='scale(4.16667)'><path d='%s' fill='none' stroke='#fff' stroke-width='2.1' stroke-linecap='round' stroke-linejoin='round'/></g>" % Look.icons[name])
	var image := Image.new()
	var wide := 1.0
	for cell in _cells.values(): wide = maxf(wide, cell.end.x + 1.0)
	image.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d'>%s</svg>" % [ceili(wide), ceili(pen.y + pen.high + 1.0), "".join(parts)])
	# What is clear has the colour of its neighbour, or every rim gets a dark line.
	image.fix_alpha_edges()
	_atlas = ImageTexture.create_from_image(image)


## How solid a plate has to be at least, so that these letters can be read on it whatever the world behind it looks like.
static func least_solid(ink: Color, plate: Color) -> float:
	for i in range(30, 100):
		if contrast_over(ink, plate, i / 100.0) >= 4.6: return i / 100.0
	return 1.0


## The contrast of letters on such a plate before the worst that can be behind it, which is white or black.
static func contrast_over(ink: Color, plate: Color, solid: float) -> float:
	return minf(Look.contrast(ink, Color.WHITE.lerp(Color(plate, 1.0), solid)), Look.contrast(ink, Color.BLACK.lerp(Color(plate, 1.0), solid)))


func _round(on: CanvasItem, name: String, points: float) -> void:
	draws += 1
	if _cells.has(name): on.draw_texture_rect_region(_atlas, Rect2(Vector2.ONE * -points * _px, Vector2.ONE * points * 2.0 * _px), _cells[name])


func _draw_ring() -> void:
	var runs: bool = _fingers.values().any(func(f): return f.edge)
	_round(_ring, "runs" if runs else "ring", RING)


func _draw_face() -> void:
	draws += 1
	var face := Look.inter(650)
	# First all plates, then all pictures, then all words: in this order they are drawn together.
	for b in buttons:
		var cell := _cells.get(_plate(b), Rect2()) as Rect2
		var to: Rect2 = b.rect
		if to.size.x <= to.size.y + 0.5:
			_face.draw_texture_rect_region(_atlas, to, cell)
			continue
		var half := Vector2(cell.size.x * 0.5, cell.size.y)
		var r := to.size.y * 0.5
		_face.draw_texture_rect_region(_atlas, Rect2(to.position, Vector2(r, to.size.y)), Rect2(cell.position, half))
		_face.draw_texture_rect_region(_atlas, Rect2(to.position + Vector2(r, 0), Vector2(to.size.x - 2.0 * r, to.size.y)), Rect2(cell.position + Vector2(half.x - 0.5, 0), Vector2(1, half.y)))
		_face.draw_texture_rect_region(_atlas, Rect2(Vector2(to.end.x - r, to.position.y), Vector2(r, to.size.y)), Rect2(cell.position + Vector2(half.x, 0), half))
	for b in buttons:
		if not b.icon: continue
		var side := _picture(b)
		var at: Vector2 = b.rect.get_center() - Vector2.ONE * side * 0.5
		if b.word and b.seat == "top": at.x = b.rect.position.x + 11.0 * _unit
		elif b.word: at.y -= b.rect.size.y * 0.5 * 0.33
		_face.draw_texture_rect_region(_atlas, Rect2(at, Vector2.ONE * side), _cells.get("icon " + b.icon, Rect2()), _letters(b))
	for b in buttons:
		var middle: Vector2 = b.rect.get_center()
		if b.icon and b.seat == "top": middle.x += 12.0 * _unit
		elif b.icon: middle.y += _drop(b)
		for i in b.lines.size():
			var y: float = middle.y + (i - (b.lines.size() - 1) * 0.5) * b.points * 1.12
			Look.words(_face, Vector2(middle.x - Look.wide(b.lines[i], face, b.points) * 0.5, 0), y, b.lines[i], face, b.points, _letters(b))


func _plate(b: Dictionary) -> String: return "held" if _began.has(b.id) else "calls" if b.id in _now.get("calls", []) else "plain"


func _letters(b: Dictionary) -> Color: return _upon if _began.has(b.id) else _ink

extends RefCounted
## What to carry and when to reach for it. The trip owns portions, the place
## supplies seats, the rig and its gestures in Atum World own the actual reach.
const SideWindow := preload("res://addons/anka_world/gestures/window.gd")
const Serving := preload("res://addons/anka_world/gestures/serving.gd")
const Carry := preload("res://addons/anka_world/props/carry.gd")
const CarBody := preload("res://addons/anka_world/vehicles/car.gd")
const WORDS: Array[String] = ["window_open", "arm_out", "ordered", "seated_at_table", "ate", "sipped"]
const ACTIONS := ["sip", "eat"]

var window := SideWindow.new()
var serving := Serving.new()
var phase := 0.0
var chair := {}
var waiting := {}
var _game
var _pane := ""
var _active := ""
var _next := ""
var _meal := {}
var _props := {}
var _tasted := {}


func setup(game) -> void:
	_game = game
	if game.ride: _pane = SideWindow.pane(game.ride.car.sheet)
	for id in ACTIONS:
		var part := MeshInstance3D.new()
		part.name = "Drink" if id == "sip" else "Food"
		part.visible = false
		game.add_child(part)
		_props[id] = part


func of(folder: String) -> void:
	window.open(folder)
	serving.open(folder)


func prop(id: String) -> MeshInstance3D: return _props[id]


func pack() -> void:
	for id in ACTIONS:
		var item: Dictionary = _game.journey.trip.serving(id)
		if item.is_empty():
			_meal.erase(id)
			prop(id).visible = false
		elif _meal.get(id) != item:
			_meal[id] = item
			var total := maxi(1, int(_game.journey.trip.rules.items[item.kind].get("portions", 1)))
			prop(id).mesh = Carry.cup() if id == "sip" else Carry.sandwich(float(item.remaining) / total)


func act(id: String) -> void:
	if id == "window" and _pane != "":
		window.press()
		_game.hud.say("Window down" if window.wanted else "Window up", 1.8)
	elif id == "arm" and _pane != "" and _active == "":
		# A press and release can both arrive between frames on a slower page.
		window.arm(true)
	elif id in ACTIONS and _active != "":
		# A second key during the return stroke can ask for the other hand
		# action once. Key repeat must never consume a whole serving.
		if id != _active and _meal.has(id): _next = id
	elif id in ACTIONS:
		if not _meal.has(id):
			_game.hud.say("No drink left" if id == "sip" else "No food left", 1.8)
			return
		window.take_in()
		_active = id
		phase = 0.0


## The approach remains the standing point. A moved or occupied seat in a
## newer world cannot strand a saved player on the wrong side of a table.
func sit(venue: String, key: String, seat: Dictionary, keep_view := false) -> void:
	waiting = {}
	chair = seat.duplicate()
	chair["venue"] = venue
	chair["key"] = key
	if not keep_view:
		_game.yaw = chair.seat.basis.get_euler().y
		_game.yaw += float(chair.get("glance", 0.0))
		_game.pitch = -0.16
	_game.shoulder.reset()


func stand() -> void:
	waiting = {}
	if chair.is_empty(): return
	chair = {}
	_game.shoulder.reset()
	_game.walker.facing = _game.yaw


func clear() -> void:
	_next = ""
	stand()
	if phase >= 0.5: pack()
	_active = ""
	phase = 0.0
	hide()


func hide() -> void:
	for part: MeshInstance3D in _props.values(): part.visible = false


func hints(extra: Array) -> void:
	if _active != "": return
	for id in ["eat", "sip"]:
		if not _meal.has(id): continue
		var count: int = _meal[id].remaining
		extra.append(["3" if id == "eat" else "4", "%s (%d)" % ["Eat" if id == "eat" else "Sip", count]])


## The left hand is on the wheel again before the right hand lets go.
func step(dt: float, at_wheel: bool, blocked := false) -> void:
	if _pane != "":
		window.arm(at_wheel and not blocked and _active == "" and (_game.hud.keys.held("arm", "car") or _game.pilot.arm))
		if not at_wheel: window.take_in()
		window.step(dt, _game.ride.driver.speed())
		_game.ride.car.windows[_pane] = window.down
	if _active == "" or blocked or not window.clear() or _game._crossing != "": return
	var before := phase
	phase = minf(1.0, phase + dt / Serving.SECONDS)
	if before < 0.5 and phase >= 0.5:
		# The transaction happens just once. Reopening a save never resumes
		# a half-finished reach and can never charge this portion twice.
		var item: Dictionary = _game.journey.trip.take_portion(_active)
		if not item.is_empty():
			var word := "sipped" if _active == "sip" else "ate"
			_tasted[word] = item.source
			_game.journey.line.set_fact(word + "." + str(item.source))
			_game.journey.line.look()
			_game.ears.say("sip" if _active == "sip" else "crunch", 47.0)
			_game.hud.say("%s · %d left" % [item.name, item.remaining] if item.remaining else "Finished · " + str(item.name), 2.2)
			_game._save_now()
	if phase >= 1.0:
		_active = ""
		phase = 0.0
		pack()
		if _next != "":
			var action := _next
			_next = ""
			act(action)


func lay(how := "car") -> void:
	if how == "car" and _pane != "":
		window.pose(_game.you.rig, CarBody.rim_angle(_game.ride.car.wheel_angle))
	if _meal.is_empty(): return
	var held := _active if _active != "" else ("sip" if _meal.has("sip") else "eat")
	for id in _meal:
		var as_cup: bool = id == "sip"
		var part := prop(id)
		var rest := Transform3D.IDENTITY
		var loose := how == "foot"
		if how == "car":
			rest = (_game.ride.car.global_transform * _game.ride.car.springs.body()).translated_local(Serving.CUP if as_cup else Serving.FOOD)
		elif how == "seat":
			var key := "cup_rest" if as_cup else "food_rest"
			if chair.has(key):
				rest = chair[key]
			else:
				# A bench without a table. Keep the cup at the side.
				rest = chair.seat.translated_local(Vector3(0.34 if as_cup else 0.49, 0.076 if as_cup else 0.046, 0.0))
		part.visible = not loose or id == held
		if not part.visible: continue
		part.global_transform = serving.pose(_game.you.rig, how, id, phase if id == _active else 0.0, rest)


func let_go() -> bool:
	window.take_in()
	return window.clear() and _active == ""


func answers(word: String) -> bool:
	match word:
		"window_open": return window.down > 0.9
		"arm_out": return window.out()
		"ordered": return not _game.journey.paid_venues.is_empty()
		"seated_at_table": return not chair.is_empty()
		"ate", "sipped": return _tasted.has(word)
	return false


func words() -> Dictionary:
	var out := {}
	for word in WORDS: out[word] = answers(word)
	return out


func state() -> Dictionary:
	var out := window.state()
	out["tasted"] = _tasted.duplicate()
	if not waiting.is_empty(): out["chair"] = waiting.duplicate()
	elif not chair.is_empty(): out["chair"] = {"venue": chair.venue, "key": chair.key}
	return out


func restore(from) -> void:
	clear()
	var saved: Dictionary = from if from is Dictionary else {}
	window.restore(saved)
	_tasted = saved.tasted.duplicate() if saved.get("tasted") is Dictionary else {}
	if _pane != "": _game.ride.car.windows[_pane] = window.down
	pack()

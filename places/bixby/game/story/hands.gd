extends RefCounted
## What the hands do on the way: the window beside whoever drives and the arm that rests in it. Movements come from addons/anka_world/gestures, this says when.
##
##   hands.setup(game)                 # game: story.gd, for its car, figure, keys and notices
##   hands.of(folder)                  # after every change of figure
##   hands.act("window")               # a key was pressed
##   hands.step(dt, at_wheel, blocked) # every frame, before the figure is laid
##   hands.lay()                       # after it was
##   hands.answers("window_open")      # what a line that teaches these things may wait for: see WORDS
##   hands.state(), hands.restore(from)

const SideWindow := preload("res://addons/anka_world/gestures/window.gd")
const CarBody := preload("res://addons/anka_world/vehicles/car.gd")
## What can be asked of answers(). Each is true as long as it is so.
const WORDS: Array[String] = ["window_open", "arm_out"]

var window := SideWindow.new()
var _game
var _pane := ""


func setup(game) -> void:
	_game = game
	if game.ride: _pane = SideWindow.pane(game.ride.car.sheet)


func of(folder: String) -> void: window.open(folder)


func act(id: String) -> void:
	if id != "window" or _pane == "": return
	window.press()
	_game.hud.say("Window down" if window.wanted else "Window up", 1.8)


## `at_wheel`: somebody sits there and is not on their way through the door.
func step(dt: float, at_wheel: bool, blocked := false) -> void:
	if _pane == "": return
	window.arm(at_wheel and not blocked and _game.hud.keys.held("arm", "car"))
	if not at_wheel: window.take_in()
	window.step(dt, _game.ride.driver.speed())
	_game.ride.car.windows[_pane] = window.down


func lay() -> void:
	if _pane != "" and _game.you: window.pose(_game.you.rig, CarBody.rim_angle(_game.ride.car.wheel_angle))


## Whether both hands are free for the door. If not, they come in now: ask again.
func let_go() -> bool:
	if window.clear(): return true
	window.take_in()
	return false


func answers(word: String) -> bool:
	match word:
		"window_open": return window.down > 0.9
		"arm_out": return window.out()
	return false


func words() -> Dictionary:
	var out := {}
	for word in WORDS: out[word] = answers(word)
	return out


func state() -> Dictionary: return window.state()


func restore(from) -> void:
	window.restore(from if from is Dictionary else {})
	if _pane != "": _game.ride.car.windows[_pane] = window.down

extends Node
## Whether anybody looks. A browser stops drawing a page that is out of sight, but not its sound, and it may close such a page without a word. An app hears nothing from this.
##
##   var away := Away.new()
##   add_child(away)
##   away.left.connect(game.leave)      # save and pause now: there may be no later
##
## The sound is off meanwhile. What a game saves in this moment is only kept if the player comes back, since the engine writes to the browser's store when it next draws. So save what must not
## be lost, such as a purchase, when it happens.

signal left
signal back

var _heard: JavaScriptObject
var _gone := false
var _muted := false


func _ready() -> void:
	if not OS.has_feature("web"): return
	_heard = JavaScriptBridge.create_callback(func(_what): look(bool(JavaScriptBridge.eval("document.hidden"))))
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _heard)


## What the browser says, or a test.
func look(hidden: bool) -> void:
	if hidden == _gone: return
	_gone = hidden
	if hidden:
		_muted = AudioServer.is_bus_mute(0)
		AudioServer.set_bus_mute(0, true)
		left.emit()
	else:
		AudioServer.set_bus_mute(0, _muted)
		back.emit()

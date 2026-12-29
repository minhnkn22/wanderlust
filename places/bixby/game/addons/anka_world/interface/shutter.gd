extends Node
## A single frame from this viewport, with overlays out of sight. Nothing
## leaves the game. A renderer which stops drawing must not strand the HUD.

signal taken(image: Image)
var busy := false
var _hidden := []
var _until := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


## If accepted, taken fires once with the image, or null after two idle frames.
func take(overlays: Array) -> bool:
	if busy or not is_inside_tree() or DisplayServer.get_name() == "headless": return false
	busy = true
	for node in overlays:
		if is_instance_valid(node) and node.visible:
			_hidden.append(node)
			node.visible = false
	_until = Engine.get_process_frames() + 2
	set_process(true)
	RenderingServer.frame_post_draw.connect(_expose, CONNECT_ONE_SHOT)
	return true


func _expose() -> void:
	_restore()
	taken.emit(get_viewport().get_texture().get_image())


func _process(_dt: float) -> void:
	if busy and Engine.get_process_frames() >= _until:
		_restore()
		taken.emit(null)


func _restore() -> void:
	if RenderingServer.frame_post_draw.is_connected(_expose):
		RenderingServer.frame_post_draw.disconnect(_expose)
	for node in _hidden:
		if is_instance_valid(node): node.visible = true
	_hidden.clear()
	busy = false
	set_process(false)


func _exit_tree() -> void:
	_restore()

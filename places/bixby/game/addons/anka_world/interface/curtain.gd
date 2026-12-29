extends ColorRect
## Dark for a moment, while the world changes behind it.
##
##   layer.add_child(curtain)
##   curtain.across(func(): ride.rescue())

var seconds := 0.35
var busy := false
var _note := Label.new()


func _init() -> void:
	color = Color(0, 0, 0, 0)
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	visible = false
	_note.mouse_filter = MOUSE_FILTER_IGNORE
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.set_anchors_preset(PRESET_FULL_RECT)
	_note.add_theme_color_override("font_color", Color(0.75, 0.73, 0.69, 0.92))
	_note.add_theme_font_size_override("font_size", 15)
	_note.visible = false
	add_child(_note)


## Brief note over the closed curtain when loading or preparing takes a moment. Pass "" to clear.
func show_progress(words: String) -> void:
	_note.text = words
	_note.visible = words != ""


## Nothing happens twice: a second call before the light is back is left out.
func across(change: Callable) -> void:
	if busy: return
	busy = true
	visible = true
	await _to(1.0)
	if not is_inside_tree(): return
	await change.call()
	show_progress("")
	# The first picture after a jump may take longer than others. Nobody needs to see it.
	for i in 2: await get_tree().process_frame
	if not is_inside_tree(): return
	await _to(0.0)
	visible = false
	busy = false


func _to(alpha: float) -> void:
	var t := create_tween()
	t.tween_property(self, "color:a", alpha, seconds)
	await t.finished

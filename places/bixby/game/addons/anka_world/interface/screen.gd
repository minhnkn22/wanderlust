extends Control
## What choice.gd, story_card.gd, paper.gd, menu.gd and settings_screen.gd have in common, and what a screen of a game's own gets for nothing by building on it:
##
##   extends "res://addons/anka_world/interface/screen.gd"
##   func _build():                                    # again after every change of size, language or type
##       var rows := Look.stack(u(10))
##       frame().add_child(rows)
##       rows.add_child(press("stay", "map.stay", func(): shut()))
##   func open(): raise()
##
## Screens lie on a pile. Only the one on top hears keys, and only its clock runs. The first that `holds` stops the tree, and the last gives it back as it was, with the focus and the mouse.
## Put them into a CanvasLayer over the game, after what they shall cover. Words go through words.gd, so they may be keys, pairs or plain.

## It has gone, however that came about.
signal closed

const Look := preload("look.gd")
const Keys := preload("keys.gd")
const Words := preload("words.gd")

## Pixels of one point. 0 asks the screen, which says 2 on a Mac with a Retina screen and 3 on many phones, and 1 on Linux. A test or a capture sets it to draw as such a screen
## does on any machine, and so does a game on a system that cannot tell. Everything that lies over a game asks `point()`, which reads this.
static var density := 0.0
## Letters are never smaller than this many points, also in the smallest window.
const SMALLEST := 11.0
## Nothing that a finger presses is smaller than this many points.
const LEAST := 44.0
## What a notch or a rounded corner takes from the left, the top, the right and the bottom, as a Vector4 in pixels of the viewport. null asks the screen. `refresh_all()` after a change.
## No function on purpose: one written in place that a static variable still holds when the game ends breaks the memory of Godot 4.7.2.
static var insets = null
## The last thing that touched the game was a finger.
static var touch := false
const FITTED := "anka_points"
static var _pile: Array = []
static var _holding := false
static var _was_paused := false

## Nothing that belongs to the world goes on behind it. Set to false before opening for a question in the middle of a chase.
var holds := true
## The same words without the drawing, for checks.
var text: String: get = _said
var loc: set = _with_loc
## The game's own keys.gd, so that caps name the gamepad in hand. Without one it has a small one for itself.
var keys: set = _with_keys
## The focus goes here first. An id of `press`, or of anything with the meta "id".
var first := ""
## For a moment after opening nothing can be chosen, so that a key pressed for the last line of a talk does not answer the question after it.
var guard := 0.0
## The same for a finger, which strikes, steers and answers with one and the same tap: whoever taps five times a second has pressed again before anybody saw what came up.
var settles := 0.0

var _before := {}
var _stale := false
var _times := 0
var _age := 0.0
var _at := ""
# Long text that Page Up, Page Down and the right stick move, and up and down as well if there is nothing else to go to.
var _reader: ScrollContainer
var _only_reader := false
var _again := 0.0
var _tilt := 0.0
var _way := ""
# A screen that this one opened lies over it, and this is not drawn meanwhile.
var _away := false


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	process_mode = PROCESS_MODE_ALWAYS
	visible = false
	keys = Keys.new([])


# --- for the screens that build on this

## Makes what is seen, from data alone. Everything from before is gone by then.
func _build() -> void: pass


## The player wants to leave by Escape or the button at the right of a gamepad.
func _back() -> void: shut()


## A key or a button before anybody else has it. True if it was for this screen.
func _take(_event: InputEvent) -> bool: return false


## Time that runs only while this lies on top.
func _tick(_dt: float) -> void: pass


func say(what, vars := {}) -> String: return Words.say(loc, what, vars, keys.cap)


## Pixels for so many points.
func u(points := 1.0) -> float: return points * unit()


## Pixels of one point of this screen's layout: `point()`, and less in a window narrower than 360 points or lower than 320, where type and room shrink together, see `compact()`.
func unit() -> float:
	var real := point(self, _room())
	return real * compact(_room() / real)


## Pixels of `LEAST` real points, which a button keeps also in the smallest layout.
func least() -> float: return LEAST * point(self, _room())


## The one answer to how many pixels a point has, for everything that lies over a game, in a `room` of so many pixels: at least a real one, so that what a finger has to hit is large
## enough, and more in a large window, as 1280 by 720 points fill it. `density` overrides what the screen says.
static func point(on: Control, room: Vector2) -> float: return maxf(_density(on), minf(room.x / 1280.0, room.y / 720.0))


## Makes one unit of every screen and of whatever else lies over the game one point of the glass, and fills all of it, for a game that is drawn for one size and stretched (`canvas_items`): there a phone shows
## letters of 9 points between black bars. Call it when a finger begins to play and `unfit` when a key does. It follows the window until then. A screen of fewer points than `low` in height gets everything a little
## smaller. One with room for it, such as a tablet, is laid out at least `wide` units across, or the picture would be emptier than it was drawn. `real` is how many pixels a point has, 0 asks the screen.
static func fit_points(window: Window, wide := 1280.0, low_ := 360.0, real := 0.0) -> void:
	if not window.has_meta(FITTED):
		var again := _fit_again.bind(window)
		window.set_meta(FITTED, {"size": window.content_scale_size, "aspect": window.content_scale_aspect, "density": density, "again": again})
		window.size_changed.connect(again)
	window.get_meta(FITTED).how = [wide, low_, real]
	_fit_again(window)


## The window as it was before `fit_points`.
static func unfit(window: Window) -> void:
	if not window.has_meta(FITTED): return
	var was: Dictionary = window.get_meta(FITTED)
	# First, for the window tells that its size changed, which comes back here.
	window.remove_meta(FITTED)
	window.size_changed.disconnect(was.again)
	window.content_scale_size = was.size
	window.content_scale_aspect = was.aspect


static func _fit_again(window: Window) -> void:
	var how: Array = window.get_meta(FITTED).how
	var real: float = how[2] if how[2] > 0.0 else DisplayServer.screen_get_scale() if DisplayServer.get_name() != "headless" else 1.0
	var fits := units(Vector2(window.size) / maxf(1.0, real), how[0], how[1])
	if fits == Vector3.ZERO: return
	window.get_meta(FITTED).density = fits.z
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	# Setting it tells that the size changed, and that comes back here until nothing is new.
	if window.content_scale_size != Vector2i(Vector2(fits.x, fits.y).round()): window.content_scale_size = Vector2i(Vector2(fits.x, fits.y).round())


## How many units a glass of so many points is laid out as, and how many of them are a point, see `fit_points`.
static func units(points: Vector2, wide := 1280.0, low_ := 360.0) -> Vector3:
	if points.x < 2.0 or points.y < 2.0: return Vector3.ZERO
	var across := maxf(points.x, points.y)
	var high := minf(points.x, points.y)
	var k := maxf(1.0, low_ / high if high < 540.0 else wide / across)
	return Vector3(points.x * k, points.y * k, k)


## How much smaller a layout gets in a window of so many points: 1 from 360 by 320, less below, but never so much that the smallest kind of letters (14 points) falls under `SMALLEST`.
static func compact(room_points: Vector2) -> float:
	return clampf(minf(room_points.x / 360.0, room_points.y / 320.0), minf(1.0, SMALLEST / (14.0 * Look.text_scale)), 1.0)


## Little height, as on a phone that lies on its side. Then things stand beside each other that are otherwise above each other.
func low() -> bool: return _room().y / unit() < 540.0 and _room().x > _room().y * 1.2


## Little width, as on a phone that stands: fewer points across than a row of tools or two columns need.
func narrow() -> bool: return _room().x / unit() < 600.0


## Very little width, as in a small window on a desktop: plates and buttons keep half of the room around their words, so that the words keep theirs.
func tight() -> bool: return _room().x / point(self, _room()) < 360.0


## So little width for the letters that the player chose that pictures and longer words on buttons make way.
func cramped() -> bool: return tight() or _room().x / (unit() * Look.text_scale) < 360.0


func _room() -> Vector2: return size if size.x > 1.0 and size.y > 1.0 else Vector2(get_viewport_rect().size) if is_inside_tree() else Vector2(1280, 720)


static func _density(on: Control) -> float:
	if on.is_inside_tree() and on.get_viewport().has_meta(FITTED): return on.get_viewport().get_meta(FITTED).density
	if density > 0.0: return density
	if not on.is_inside_tree() or not on.get_viewport() is Window or DisplayServer.get_name() == "headless": return 1.0
	# What the project's own stretching already does is not done twice.
	return maxf(1.0, DisplayServer.screen_get_scale() / maxf(0.01, on.get_viewport().get_final_transform().x.x))


## What a notch takes from a `room` of so many pixels: left, top, right, bottom. In a browser it asks the page, so not in every picture.
static func cut_off(on: Control, room: Vector2) -> Vector4:
	if insets is Vector4: return insets
	if not on.get_viewport() is Window: return Vector4.ZERO
	if OS.has_feature("web"):
		# tools/play/web/shell.html knows what the page's own insets are, in its points.
		var told := str(JavaScriptBridge.eval("window.atumScreen ? window.atumScreen() : ''", true)).split_floats(",")
		if told.size() < 6 or told[4] <= 0.0: return Vector4.ZERO
		return Vector4(told[3], told[0], told[1], told[2]) * (room.x / told[4])
	if not (OS.has_feature("android") or OS.has_feature("ios")): return Vector4.ZERO
	var whole := Vector2(DisplayServer.screen_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if whole.x <= 0.0 or not safe.has_area(): return Vector4.ZERO
	return Vector4(safe.position.x, safe.position.y, whole.x - safe.end.x, whole.y - safe.end.y) * (room.x / whole.x)


## The part of the screen that nothing cuts off, with `margin` points around it.
func safe(margin := 0.0) -> Rect2:
	var cut := cut_off(self, _room())
	var out := Rect2(Vector2.ZERO, _room()).grow_individual(-maxf(cut.x, u(margin)), -maxf(cut.y, u(margin)), -maxf(cut.z, u(margin)), -maxf(cut.w, u(margin)))
	return out


## Points between a screen and the edges: less where there is little room either way.
func edge() -> float: return 8.0 if tight() else 16.0 if low() or narrow() else 36.0


## A container as large as that. What is put into it says with its size flags where it stands.
func frame(margin := -1.0) -> MarginContainer:
	var room := safe(edge() if margin < 0.0 else margin)
	var made := MarginContainer.new()
	made.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(made)
	made.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	made.add_theme_constant_override("margin_left", roundi(room.position.x))
	made.add_theme_constant_override("margin_top", roundi(room.position.y))
	made.add_theme_constant_override("margin_right", roundi(_room().x - room.end.x))
	made.add_theme_constant_override("margin_bottom", roundi(_room().y - room.end.y))
	return made


## What darkens the world and catches every click that misses.
func shade(colour := Look.shade) -> ColorRect:
	var made := ColorRect.new()
	made.color = colour
	add_child(made)
	made.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return made


## A button that can be found again by its id after the screen has been built anew. `icon` from look.gd.
func press(id: String, what, does: Callable, kind := "", icon := "") -> Button:
	var made := Button.new()
	made.set_meta("id", id)
	made.text = say(what)
	made.theme_type_variation = kind
	made.custom_minimum_size = Vector2.ONE * maxf(u(48), least())
	# Lets a finger that lands on it still pull the list.
	made.mouse_filter = MOUSE_FILTER_PASS
	if icon: made.icon = Look.icon(icon, u(20) * Look.text_scale)
	if icon: made.add_theme_constant_override("icon_max_width", roundi(u(20) * Look.text_scale))
	made.button_down.connect(made.set_meta.bind("held", true))
	made.button_up.connect(made.remove_meta.bind("held"))
	made.pressed.connect(func() -> void: if not early(): does.call())
	return attend(made)


## The same with nothing but an icon. Whoever cannot see it is told `what`.
func press_icon(id: String, icon: String, what, does: Callable, kind := "Cap") -> Button:
	var made := press(id, "", does, kind, icon)
	made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.accessibility_name = say(what)
	made.tooltip_text = made.accessibility_name
	return made


## A mouse that moves over something puts the focus there, so that there is never a second light on the screen.
func attend(control: Control) -> Control:
	control.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and not control.has_focus(true) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): control.grab_focus())
	return control


## Something that may be longer than the screen, in a window of its own. `fit` says how high that is. With a meta "id" it stays where it was when the screen is built anew.
func roll(inside: Control) -> ScrollContainer:
	var made: ScrollContainer = load("res://addons/anka_world/interface/pulled.gd").new()
	made.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	made.follow_focus = true
	made.size_flags_horizontal = SIZE_EXPAND_FILL
	inside.size_flags_horizontal = SIZE_EXPAND_FILL
	made.add_child(inside)
	return made


## Lets these windows, which stand beside each other in `plate`, be as high as what is in them, and the plate never higher than `most` pixels. A window with the meta "under" has that control below
## it in the same column.
func fit(plate: Control, rolls: Array, most: float) -> void:
	# A label knows how high it is only once it knows how wide, so this comes again until all agree. That happens before the picture is drawn.
	var again := func() -> void:
		if not is_instance_valid(plate) or not plate.is_inside_tree(): return
		var highest := 0.0
		for one in rolls: highest = maxf(highest, one.custom_minimum_size.y + _under(one))
		var rest := plate.get_combined_minimum_size().y - highest
		for one in rolls: one.custom_minimum_size.y = clampf(one.get_child(0).get_combined_minimum_size().y, 0.0, maxf(u(40), most - rest - _under(one)))
	plate.minimum_size_changed.connect(again)
	for one in rolls:
		one.get_child(0).minimum_size_changed.connect(again)
		one.get_child(0).resized.connect(again)
	again.call()


static func _under(one: Control) -> float:
	if not one.has_meta("under"): return 0.0
	return one.get_meta("under").get_combined_minimum_size().y + one.get_parent().get_theme_constant("separation")


## A row that can be pressed: a name, a quiet line under it, maybe a picture or the cap of a key before it. `barred` is how it looks when it can only be read, and why is for `under` to say.
## Words come ready. A Button cannot break lines of two kinds, so they lie in it and it grows with them.
func entry(id: String, says: String, under: String, barred: bool, does: Callable, kind := "Option", picture: Texture2D = null, mark := "") -> Button:
	var out := press(id, "", does, kind)
	var inside := MarginContainer.new()
	inside.mouse_filter = MOUSE_FILTER_IGNORE
	for side in [["left", 8 if tight() else 16], ["right", 8 if tight() else 16], ["top", 9], ["bottom", 9]]: inside.add_theme_constant_override("margin_" + side[0], roundi(u(side[1])))
	out.add_child(inside)
	inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var across := Look.stack(u(6 if tight() else 14), true)
	inside.add_child(across)
	# In a very narrow window, or a narrow one with large letters, the words need all of the width.
	if picture and not cramped():
		var image := TextureRect.new()
		image.texture = picture
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.custom_minimum_size = Vector2(u(112), u(63))
		image.size_flags_vertical = SIZE_SHRINK_CENTER
		image.clip_contents = true
		image.mouse_filter = MOUSE_FILTER_IGNORE
		if barred: image.modulate = Color(1, 1, 1, 0.45)
		across.add_child(image)
	if mark: across.add_child(cap(mark))
	var rows := Look.stack(0)
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	rows.size_flags_vertical = SIZE_SHRINK_CENTER
	across.add_child(rows)
	var name_ := Look.label(says, "Quiet" if barred else "")
	name_.add_theme_font_override("font", Look.inter(600))
	name_.add_theme_font_size_override("font_size", Look.points(18.5, unit()))
	rows.add_child(name_)
	if under: rows.add_child(Look.label(under, "Quiet"))
	if barred: across.add_child(Look.sign_of("lock", u(18) * Look.text_scale, Look.legible(Look.quiet, Look.lift())))
	out.accessibility_name = says + ("\n" + under if under else "")
	grow(out, inside, rows)
	return out


## Where one is among several, such as the page that is open: told by a line and by the weight of its letters, so not by a colour alone.
func here(button: Button, on := true) -> void:
	var box := Look.padded(Look.lift(), u(Look.corner * 0.6), u(8 if tight() else 16), u(10), Look.legible(Look.quiet, Look.lift(), 3.0))
	box.border_width_left = roundi(u(2))
	box.corner_radius_top_left = 0
	box.corner_radius_bottom_left = 0
	for state in ["normal", "hover"]:
		if on: button.add_theme_stylebox_override(state, box)
		else: button.remove_theme_stylebox_override(state)


## Lets a button be as high as what lies in it. `inner` is the part whose width changes.
func grow(button: Button, inside: Control, inner: Control) -> void:
	var again := func() -> void: if is_instance_valid(inside): button.custom_minimum_size.y = maxf(maxf(u(48), least()), inside.get_combined_minimum_size().y)
	inside.minimum_size_changed.connect(again)
	inner.resized.connect(again)
	again.call()


## The name of a page with the way back before it.
func head(says: String, does: Callable) -> Control:
	var out := Look.stack(u(6 if tight() else 14), true)
	var back := press_icon("back", "back", "ui.back", does)
	back.size_flags_vertical = SIZE_SHRINK_CENTER
	out.add_child(back)
	var name_ := Look.label(says, "Heading")
	name_.size_flags_vertical = SIZE_SHRINK_CENTER
	# Small enough for its longest word, which would otherwise be broken in a narrow window.
	var left := safe(edge()).size.x - theme.get_stylebox("panel", "Sheet").get_minimum_size().x - back.custom_minimum_size.x - u(20)
	whole_words(name_, left)
	out.add_child(name_)
	return out


## Makes the letters of a title smaller until its longest word fits into `width` pixels, so that no word is broken, and never smaller than `SMALLEST`.
func whole_words(title: Label, width: float) -> void:
	var kind := title.theme_type_variation if title.theme_type_variation else &"Label"
	var size_ := title.get_theme_font_size("font_size") if title.has_theme_font_size_override("font_size") else theme.get_font_size("font_size", kind)
	var face := title.get_theme_font("font") if title.has_theme_font_override("font") else theme.get_font("font", kind)
	title.add_theme_font_size_override("font_size", Look.whole(title.text, face, size_, width, ceili(SMALLEST * point(self, _room()))))


## What the keys of the moment do, in a quiet line: [["ui_accept", "ui.choose"], ["ui_cancel", "ui.back"]]. Nothing under a finger.
func hints(rows: Array) -> Control:
	var made := HFlowContainer.new()
	made.mouse_filter = MOUSE_FILTER_IGNORE
	made.add_theme_constant_override("h_separation", roundi(u(22)))
	# Nothing under a finger, and nothing in a window so small that the room is for what can be done.
	made.visible = not fingers() and not tight()
	for row in rows:
		var both := Look.stack(u(8), true)
		both.add_child(cap(name_of(row[0])))
		both.add_child(Look.label(say(row[1]), "Quiet", false))
		made.add_child(both)
	return made


## What a key of the screens themselves is called on the device in hand.
func name_of(action: String) -> String:
	if keys.using_pad(): return keys.label_of({"ui_accept": "pad:%d" % JOY_BUTTON_A, "ui_cancel": "pad:%d" % JOY_BUTTON_B, "ui_page_down": "pad:%d" % JOY_BUTTON_RIGHT_SHOULDER}[action])
	return {"ui_accept": "Enter", "ui_cancel": "Esc", "ui_page_down": "Page Down"}[action]


## A small plate with an icon of look.gd or a picture and a few words: something that one got, or that is so. Never wider than `most` pixels, where its words break.
func chip(says: String, icon := "", picture = null, most := INF) -> PanelContainer:
	var made := PanelContainer.new()
	made.mouse_filter = MOUSE_FILTER_IGNORE
	made.add_theme_stylebox_override("panel", Look.padded(Look.lift(), u(Look.corner * 0.6), u(8 if tight() else 12), u(6)))
	var across := Look.stack(u(8), true)
	made.add_child(across)
	var side := u(20) * minf(Look.text_scale, 1.3)
	if picture: across.add_child(Look.picture(picture, Vector2.ONE * side * 1.4, true))
	elif icon: across.add_child(Look.sign_of(icon, side, Look.legible(Look.accent, Look.lift(), 3.0)))
	for one in across.get_children(): one.size_flags_vertical = SIZE_SHRINK_CENTER
	var words := Look.label(says, "Strong")
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	var taken := made.get_theme_stylebox("panel").get_minimum_size().x + (side * 1.4 + u(8) if across.get_child_count() else 0.0)
	words.custom_minimum_size.x = minf(ceilf(Look.wide(says, Look.inter(650), Look.points(18, unit()))) + 2.0, most - taken)
	across.add_child(words)
	return made


## Somebody can see it: the window has the focus. What runs by itself waits for that.
func looked_at() -> bool: return not (get_viewport() is Window) or get_viewport().has_focus() or DisplayServer.get_name() == "headless"


func cap(words: String) -> PanelContainer:
	var made := PanelContainer.new()
	made.mouse_filter = MOUSE_FILTER_IGNORE
	made.size_flags_vertical = SIZE_SHRINK_CENTER
	made.add_theme_stylebox_override("panel", Look.padded(Look.lift(), u(5), u(8), u(2), Color(Look.ink, 0.3), maxf(1.0, u(1))))
	var label := Look.label(words, "Quiet", false)
	label.add_theme_font_override("font", Look.inter(700))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = u(12)
	made.add_child(label)
	return made


## The last thing that touched the game was a finger: on a screen, or on the buttons of touch.gd, which keys.gd knows of.
func fingers() -> bool: return touch or keys.device == "touch"


## Comes in softly, unless the player wants no movement.
func appear(what: CanvasItem, seconds := 0.18) -> void:
	# Only when it opens, never when it is built again.
	if Look.calm or _age > 0.0 or not is_inside_tree(): return
	what.modulate.a = 0.0
	create_tween().tween_property(what, "modulate:a", 1.0, seconds)


# --- opening and closing

func is_open() -> bool: return _pile.has(self)


## It has only just come up, and nothing can be chosen yet.
func early() -> bool: return _age < (maxf(guard, settles) if fingers() else guard)


func is_on_top() -> bool: return not _pile.is_empty() and _pile.back() == self


## Whether any screen wants the keys now. A game that goes on behind one asks this before it moves somebody.
static func any_open() -> bool: return not _pile.is_empty()


## The screen that hears the keys now, or null.
static func top() -> Control: return _pile.back() if not _pile.is_empty() else null


## Every open screen anew, after a game has changed its look.
static func refresh_all() -> void: for one in _pile: one.refresh()


## Shows itself over whatever is there. Once more only builds it anew.
func raise() -> void:
	if is_open():
		refresh()
		return
	assert(is_inside_tree(), "Put a screen into the tree before opening it")
	_before = {"focus": weakref(get_viewport().gui_get_focus_owner()), "mouse": Input.mouse_mode}
	_pile.append(self)
	get_viewport().gui_focus_changed.connect(_focus_went)
	visible = true
	_age = 0.0
	_at = ""
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_weigh(get_tree())
	_renew()


## Opens another screen over this one, which is not drawn until that closes: `_away` is true meanwhile, and `_build` asks for it.
func lay_over(other: Node, opens: Callable) -> void:
	_away = true
	_at = focused()
	if not other.is_inside_tree(): get_parent().add_child(other)
	if other.get_parent() == get_parent(): get_parent().move_child(other, get_index() + 1)
	other.loc = loc
	other.keys = keys
	other.holds = holds
	other.closed.connect(func() -> void:
		_away = false
		if is_open(): _renew(), CONNECT_ONE_SHOT)
	_renew()
	opens.call()


func shut() -> void:
	if not is_open(): return
	_leave()
	visible = false
	_clear()
	closed.emit()


func _leave() -> void:
	var place := _pile.find(self)
	_pile.remove_at(place)
	var view := get_viewport()
	if view and view.gui_focus_changed.is_connected(_focus_went): view.gui_focus_changed.disconnect(_focus_went)
	_weigh(get_tree())
	if place < _pile.size():
		# Another one lies on this. It gives back what this one found.
		_pile[place]._before = _before
		return
	if not _pile.is_empty():
		_pile.back()._focus_again()
		return
	if Input.mouse_mode != _before.mouse: Input.mouse_mode = _before.mouse
	var was = _before.focus.get_ref()
	if was and was.is_visible_in_tree() and was.focus_mode != FOCUS_NONE: was.grab_focus()
	elif view: view.gui_release_focus()


static func _weigh(tree: SceneTree) -> void:
	var hold := _pile.any(func(one): return one.holds)
	if hold == _holding: return
	_holding = hold
	if hold: _was_paused = tree.paused
	tree.paused = true if hold else _was_paused


func _exit_tree() -> void:
	if is_open(): _leave()
	visible = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_open(): refresh()


# --- building

## With the next picture. Nothing is pulled away under a hand that drags or that still holds a button down.
func refresh() -> void: _stale = true


# A button acts when it is let go. One that stays down when it is chosen says so by `is_pressed` all the time, so that alone does not tell. The first press of a gamepad changes the caps, and would be lost if that built the button anew.
func _in_hand() -> bool:
	var on := get_viewport().gui_get_focus_owner()
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or on is BaseButton and is_ancestor_of(on) and (on.has_meta("held") or not on.toggle_mode and on.is_pressed())


func _clear() -> void:
	_reader = null
	_only_reader = false
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _renew() -> void:
	_stale = false
	var down := {}
	for roll_ in find_children("*", "ScrollContainer", true, false): down[str(roll_.get_meta("id", ""))] = Vector2i(roll_.scroll_horizontal, roll_.scroll_vertical)
	var on_line := get_viewport().gui_get_focus_owner() as LineEdit
	var caret := on_line.caret_column if on_line and is_ancestor_of(on_line) and on_line.is_editing() else -1
	_clear()
	theme = Look.theme(unit(), tight())
	_build()
	_focus_again()
	on_line = get_viewport().gui_get_focus_owner() as LineEdit
	if caret >= 0 and on_line and is_ancestor_of(on_line):
		on_line.edit()
		on_line.caret_column = caret
	# Where it stood can be said only once it is as long as it was. The focus came before anything had its place, and may have pushed a new list away from its beginning.
	# Lines that break make rows higher a picture later, so it is said twice.
	_times += 1
	var mine := _times
	for i in 2:
		await get_tree().process_frame
		if mine != _times or not is_inside_tree(): return
		var on := get_viewport().gui_get_focus_owner()
		for roll_ in find_children("*", "ScrollContainer", true, false):
			var to: Vector2i = down.get(str(roll_.get_meta("id", "")), Vector2i.ZERO)
			# Reckoned within what is scrolled: Godot's ensure_control_visible still sees it where it was before the two lines below.
			if on and roll_.follow_focus and roll_.is_ancestor_of(on):
				var where: Vector2 = on.global_position - roll_.get_child(0).global_position
				to.x = clampi(to.x, ceili(where.x + on.size.x - roll_.size.x), maxi(ceili(where.x + on.size.x - roll_.size.x), floori(where.x)))
				to.y = clampi(to.y, ceili(where.y + on.size.y - roll_.size.y), maxi(ceili(where.y + on.size.y - roll_.size.y), floori(where.y)))
			roll_.scroll_horizontal = to.x
			roll_.scroll_vertical = to.y


func _said() -> String:
	var out := PackedStringArray()
	for node in find_children("*", "", true, false):
		if (node is Label or node is Button) and node.text and node.is_visible_in_tree(): out.append(node.text)
	return "\n".join(out)


func _with_loc(to) -> void:
	if loc and loc.changed.is_connected(_heard): loc.changed.disconnect(_heard)
	loc = to
	if loc: loc.changed.connect(_heard)
	refresh()


func _heard(_lang) -> void: refresh()


func _with_keys(to) -> void:
	if keys and keys.changed.is_connected(refresh): keys.changed.disconnect(refresh)
	keys = to if to else Keys.new([])
	keys.changed.connect(refresh)
	refresh()


# --- the focus

## The thing with this id, or null.
func part(id: String) -> Control:
	for node in find_children("*", "Control", true, false):
		if node.has_meta("id") and node.get_meta("id") == id: return node
	return null


func focused() -> String:
	var on := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return str(on.get_meta("id", "")) if on and is_ancestor_of(on) else ""


func _focus_again() -> void:
	if not is_on_top(): return
	for id in [_at, first]:
		var there := part(id) if id else null
		if there and there.focus_mode != FOCUS_NONE and there.is_visible_in_tree():
			there.grab_focus()
			# A line is not written in before somebody begins to: a phone would put its keyboard over the page.
			if there is LineEdit: there.unedit()
			return
	for node in find_children("*", "Control", true, false):
		if node.focus_mode == FOCUS_ALL and node.is_visible_in_tree():
			node.grab_focus()
			if node is LineEdit: node.unedit()
			return


func _focus_went(to: Control) -> void:
	if not is_on_top(): return
	if is_ancestor_of(to): _at = str(to.get_meta("id", ""))
	# An arrow at the end of a list finds the buttons of the game behind it.
	else: _focus_again()


# --- keys and time

func _input(event: InputEvent) -> void:
	if not is_on_top(): return
	keys.notice(event)
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_RIGHT_Y: _tilt = event.axis_value
	var finger := touch
	if event is InputEventScreenTouch or event is InputEventScreenDrag: finger = true
	# A finger also comes as a mouse, from a device that is none.
	elif (event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION) or event is InputEventKey or event is InputEventJoypadButton: finger = false
	if finger != touch:
		touch = finger
		refresh()
	# Refuse the press too, or a tap begun too soon can answer on release. Its mouse comes first.
	if (event is InputEventScreenTouch or event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION) and event.pressed and _age < maxf(guard, settles):
		get_viewport().set_input_as_handled()
		return
	if _take(event) or _common(event): get_viewport().set_input_as_handled()


func _common(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_cancel") or _pad(event, JOY_BUTTON_B, "ui_cancel") and event.pressed:
		_back()
		return true
	# Godot binds neither of the two to a gamepad.
	if _pad(event, JOY_BUTTON_A, "ui_accept"):
		var same := InputEventAction.new()
		same.action = "ui_accept"
		same.pressed = event.pressed
		get_viewport().push_input(same)
		return true
	if not _reader: return false
	var step := Vector2.ZERO
	if event.is_action_pressed("ui_page_down", true): step.y = _reader.size.y * 0.85
	elif event.is_action_pressed("ui_page_up", true): step.y = _reader.size.y * -0.85
	elif _only_reader:
		if event.is_action_pressed("ui_down", true): step.y = u(56)
		elif event.is_action_pressed("ui_up", true): step.y = u(-56)
	if step == Vector2.ZERO: return false
	scroll_by(step)
	return true


static func _pad(event: InputEvent, button: int, action: String) -> bool:
	return event is InputEventJoypadButton and event.button_index == button and not event.is_action(action)


func scroll_by(step: Vector2) -> void:
	if not _reader: return
	_reader.scroll_vertical += roundi(step.y)
	_reader.scroll_horizontal += roundi(step.x)


# What the buttons did not want must not reach the game, which may be going on. Letting go of a key may.
func _shortcut_input(event: InputEvent) -> void:
	if is_on_top() and event.is_pressed(): get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not is_open(): return
	if _stale and not _in_hand(): _renew()
	if not is_on_top(): return
	_age += _real(dt)
	var on := get_viewport().gui_get_focus_owner()
	if on == null or not is_ancestor_of(on): _focus_again()
	# Godot hides the focus from a mouse. Here it is the only light there is.
	elif not on.has_focus(true): on.grab_focus()
	_sticks(dt)
	_tick(dt)


# A fight may end in slow motion, and a hand does not slow down with it.
static func _real(dt: float) -> float: return dt / Engine.time_scale if Engine.time_scale > 0.0 else 1.0 / 60.0


# A held direction goes on after a moment, as a key does. Sliders do that by themselves.
func _sticks(dt: float) -> void:
	if not keys.using_pad(): return
	if absf(_tilt) > 0.25: scroll_by(Vector2(0, _tilt * u(900) * dt))
	var way := "ui_down" if Input.is_action_pressed("ui_down") else "ui_up" if Input.is_action_pressed("ui_up") else ""
	_again = 0.45 if way != _way else _again - dt
	_way = way
	if not way or _again > 0.0: return
	_again = 0.11
	var same := InputEventAction.new()
	same.action = way
	same.pressed = true
	get_viewport().push_input(same)

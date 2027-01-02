extends "screen.gd"
## The title and the pause menu. Its pages are data, and it decides nothing: it says what was picked and the game acts.
##
##   menu.title = "game.name"                                    # large over the title page. `line` is under it
##   menu.pages.title = {"rows": ["continue", "new", "chapters", "settings", "credits", "quit"]}
##   menu.pages.pause = {"rows": ["resume", "save", "load", "settings", {"id": "to_title", "loses": func(): return game.unsaved}]}
##   menu.pages.chapters = {"rows": [{"id": "act.2", "says": "act.2", "note": "act.2.place", "picture": photo, "shut": "act.2.later"}]}
##   menu.pages.load = {"slots": ["auto", "1", "2"], "keep": keep, "tells": func(data): return {"says": data.place, "note": data.day}}
##   menu.pages.save = {"slots": ["auto", "1", "2"], "keep": keep, "tells": ..., "writes": true, "own": ["auto"]}
##   menu.pages.credits = {"parts": [{"head": "Music", "rows": [["Harbour waltz", "A. Name · CC BY 4.0"]], "text": "..."}]}
##   menu.pages.settings = {"screen": settings_screen}           # or any other screen of the game's
##   menu.picked.connect(func(page, id): ...)
##   menu.open("title")
##
##   menu.pages.new = {"figure": node, "figure_says": func(): return menu.values.get("name", ""), "turns": true, "rows": [
##       {"id": "name", "write": true, "says": "hero.name", "value": "Ada", "most": 12, "check": func(text): return "" if free(text) else "hero.taken", "offers": ["Ada", "Ben"]},
##       {"id": "coat", "pick": [{"id": "red", "says": "coat.red", "colours": [Color.RED]}, {"id": "rain", "says": "coat.rain", "shut": "coat.later"}], "says": "hero.coat", "value": "red"},
##       {"id": "start", "main": true, "needs": ["name"]}]}
##   menu.changed.connect(func(id, value): dress(menu.values))
##   menu.pages.title.compose = {"side": "right", "stand": "bottom", "size": 76, "over": "game.studio", "note": "game.subtitle", "ground": 0.6, "plates": true}
##
## A row is a String, its id, or {"id", "says", "note", "picture", "icon", "shut", "on", "go", "loses", "main", "needs"}. Words that are left out come from `ui.menu.<id>` in words.gd. A row leads to the page `go`, or
## to the one with its own id if there is one. `shut` is why it cannot be pressed, `on` false leaves it out, and both may be Callables that are asked each time. `loses` asks the player first;
## it is true, or a Callable that says whether there is anything to lose now, or {"ask", "note", "yes", "no"} in words of its own.
## `icon` is one of look.gd. `main` is the one that goes on, and `needs` are rows that must be right first: pressed too early it leads to the first that is not.
##
## Two kinds of row hold a value, in `values` by id. `write` is a line to type a name into, with its letters counted up to `most` and what is wrong with it in words: nothing, too much, what loc.gd does not
## allow, or what `check` answers. `offers` are names that one button goes through, so that nobody needs letters, for a gamepad has none. `pick` is one of several: pictures, colours or words.
##
## `figure` stands beside a page, or above it where it is narrow: a Control of the game's own, such as a SubViewportContainer, which the menu keeps and frees at its end, or a Callable that makes one each time.
## true leaves the place free and the world undarkened, for a figure that stands in the world: `figure_room()` says where. `turns` adds a button to turn it. Dragging it turns it as well.
##
## `compose` sets the first page: the `side` (left, middle, right) and where it will `stand` (top, middle, bottom), the `size` of the name in points, words `over` it and a `note` under it, how dark the
## `ground` is from 0 to 1, how dark the `shade` over the whole picture is, `plates` under the rows, `wide` in points, or a `head` of the game's own: a Callable that gets the width and makes a Control.
##
## `resume`, Escape and the start button close a menu that was opened on any page but `title`.

signal picked(page: String, id: String)
## The light is on this row now, for a game that shows what it is about.
signal lit(page: String, id: String)
## A row that holds a value has another one. What is wrong is not told.
signal changed(id: String, value: Variant)
## The figure shall turn by so many points to the right, as far as somebody has dragged it.
signal turned(by: float)

const Choice := preload("choice.gd")
## How far one press of the button turns the figure, in points of dragging: a quarter, if 360 points are one turn.
const QUARTER := 90.0

## What the game is called, a line under it, and a picture that takes the place of the name.
var title = ""
var line = ""
var logo: Texture2D
## Behind the title page, if the game shows nothing there itself.
var backdrop: Texture2D
## The page that opened first is where the way back ends.
var pages := {}
## What the rows hold that one writes into or picks from: id -> value. It begins anew with `open`.
var values := {}
var _path: Array = []
# id -> the line to type into, and the one that says what is wrong with it
var _written := {}
var _caption: Label
var _place: Control
var _from := {}
## The question that lies over it now, or null.
var asking: Choice


func open(page := "pause") -> void:
	if not pages.has(page):
		push_warning("No page called %s. There are: %s" % [page, ", ".join(pages.keys())])
		return
	_path = [page]
	_from = {}
	values = {}
	_away = false
	first = ""
	_at = ""
	raise()


## The page that is open, or "".
func showing() -> String: return _path.back() if is_open() else ""


func go(page: String) -> void:
	var to: Dictionary = pages[page]
	if to.has("screen"):
		lay_over(to.screen, func() -> void:
			if to.screen.has_method("open"): to.screen.open()
			else: to.screen.raise())
		return
	_from[showing()] = focused()
	_path.append(page)
	_at = ""
	_renew()


func back() -> void:
	if _path.size() > 1:
		_path.pop_back()
		_at = _from.get(showing(), "")
		_renew()
	elif showing() != "title": shut()


## Asks before something is lost, and does it after a yes.
func sure(does: Callable, words := {}) -> void:
	asking = Choice.over(self, {"ask": words.get("ask", "ui.menu.lose"), "note": words.get("note", ""), "leave": "no", "first": "no", "vars": words.get("vars", {}), "options": [
		{"id": "no", "text": words.get("no", "ui.menu.lose_no")}, {"id": "yes", "text": words.get("yes", "ui.menu.lose_yes")}]},
		func(id: String) -> void: if id == "yes": does.call())


func _back() -> void: back()


func _clear() -> void:
	_written = {}
	_caption = null
	_place = null
	# The figure is made once.
	for page in pages.values():
		var figure := _own_figure(page)
		if figure and figure.get_parent(): figure.get_parent().remove_child(figure)
	super()


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	for page in pages.values():
		var figure := _own_figure(page)
		if figure and not figure.get_parent(): figure.free()


static func _own_figure(page: Dictionary) -> Control:
	var figure = page.get("figure")
	return figure if is_instance_valid(figure) and figure is Control else null


func _focus_went(to: Control) -> void:
	super(to)
	if is_on_top() and is_ancestor_of(to) and to.has_meta("row"): lit.emit(showing(), to.get_meta("row"))


# Keys in a line that one types into: a letter begins, Enter, an arrow or Escape end it, and none of them leaves the page.
func _typing(line_: LineEdit, event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not line_.is_editing() and event.unicode >= 32 and not event.is_command_or_control_pressed():
		line_.edit()
		line_.caret_column = line_.text.length()
		return false
	if not line_.is_editing(): return false
	if event.is_action_pressed("ui_cancel") or _pad(event, JOY_BUTTON_B, "ui_cancel") and event.pressed:
		line_.unedit()
		return true
	for way in [["ui_up", SIDE_TOP], ["ui_down", SIDE_BOTTOM]]:
		if not event.is_action_pressed(way[0]): continue
		line_.unedit()
		var next := line_.find_valid_focus_neighbor(way[1])
		if next: next.grab_focus()
		return true
	return false


func _take(event: InputEvent) -> bool:
	var on := get_viewport().gui_get_focus_owner()
	if on is LineEdit and _typing(on, event): return true
	if not event is InputEventJoypadButton or event.button_index != JOY_BUTTON_START or not event.pressed or _path[0] == "title": return false
	shut()
	return true


func _ask_now(what) -> Variant: return what.call() if what is Callable else what


func _press(row: Dictionary) -> void:
	if _closed(row): return
	var id: String = row.id
	for needed in row.get("needs", []):
		if not wrong(needed): continue
		if part(needed): part(needed).grab_focus()
		return
	var does := _pick.bind(id, str(row.get("go", id)))
	var loses = _ask_now(row.get("loses", false))
	if loses: sure(does, loses if loses is Dictionary else {})
	else: does.call()


func _pick(id: String, to: String) -> void:
	var page := showing()
	if id == "resume": shut()
	elif pages.has(to) and to != page:
		go(to)
		return
	picked.emit(page, id)


func _closed(row: Dictionary) -> String:
	var shut_ = _ask_now(row.get("shut", ""))
	return say("ui.not_now") if shut_ is bool and shut_ else "" if not shut_ else say(shut_)


# --- rows that hold a value

# The row with this id, on the page that is open or on one before it.
func _row_of(id: String) -> Dictionary:
	for i in range(_path.size() - 1, -1, -1): for row in pages[_path[i]].get("rows", []): if row is Dictionary and row.id == id: return row
	return {}


func _value(row: Dictionary) -> Variant:
	if not values.has(row.id):
		values[row.id] = _ask_now(row.get("value", ""))
		if row.has("pick") and not row.pick.any(func(one): return one.id == values[row.id]): values[row.id] = row.pick[0].id
	return values[row.id]


## What is wrong with the value of a row, in words, or "".
func wrong(id: String) -> String:
	var row := _row_of(id)
	if not row.has("write"): return ""
	var said := str(_value(row)).strip_edges()
	var most: int = row.get("most", 0)
	if not said: return say("ui.menu.name.empty")
	if most and letters(said) > most: return say("ui.menu.name.long", {"n": most})
	if row.has("check"):
		var answer = row.check.call(said)
		return say("ui.menu.name.not") if answer is bool and not answer else "" if answer is bool or not answer else say(answer)
	return "" if not loc or not loc.has_method("valid_name") or loc.valid_name(said) else say("ui.menu.name.not")


## Letters as somebody counts them who reads: one with its marks is one.
static func letters(said: String) -> int: return TextServerManager.get_primary_interface().string_get_character_breaks(said).size()


## Gives a row another value, as if the player had.
func put(id: String, to: Variant) -> void:
	values[id] = to.strip_edges() if to is String else to
	if _written.has(id): _tell(id)
	if _caption: _caption.text = say(_ask_now(pages[showing()].get("figure_says", "")))
	if not wrong(id): changed.emit(id, values[id])


# How many letters, and below them what is wrong or what there is to know.
func _tell(id: String) -> void:
	var its: Dictionary = _written[id]
	var row := _row_of(id)
	var why := wrong(id)
	var ground := Look.sheet()
	var colour := Look.legible(Look.danger if why else Look.quiet, ground)
	if its.count:
		its.count.text = "%d/%d" % [letters(str(values[id])), row.most]
		its.count.add_theme_color_override("font_color", colour)
	its.told.text = why if why else say(row.get("note", ""))
	its.told.add_theme_color_override("font_color", colour)
	its.told.get_parent().get_child(0).visible = why != ""
	for state in ["normal", "focus"]:
		var box := Look.padded(Look.lift(), u(Look.corner * 0.6), u(8 if tight() else 16), u(10), Look.legible(Look.danger if why else Look.accent if state == "focus" else Look.quiet, Look.lift(), 3.0), u(2.5 if state == "focus" or why else 1.0))
		its.line.add_theme_stylebox_override(state, box)


func _write(into: Control, row: Dictionary) -> void:
	var all := Look.stack(u(4))
	into.add_child(all)
	var top := Look.stack(u(10), true)
	all.add_child(top)
	top.add_child(Look.label(say(row.get("says", "ui.menu." + str(row.id))), "Quiet"))
	var count: Label = null
	if row.get("most"):
		count = Look.label("", "Quiet", false)
		top.add_child(count)
	var across := Look.stack(u(8), true)
	all.add_child(across)
	var line_ := LineEdit.new()
	line_.set_meta("id", row.id)
	line_.set_meta("row", row.id)
	line_.text = str(_value(row))
	line_.caret_column = line_.text.length()
	line_.custom_minimum_size = Vector2(u(80), maxf(u(48), least()))
	line_.size_flags_horizontal = SIZE_EXPAND_FILL
	line_.add_theme_font_override("font", Look.inter(600))
	line_.add_theme_font_size_override("font_size", Look.points(19, unit()))
	line_.add_theme_color_override("font_color", Look.legible(Look.ink, Look.lift()))
	line_.add_theme_color_override("caret_color", Look.legible(Look.accent, Look.lift(), 3.0))
	line_.add_theme_color_override("selection_color", Color(Look.accent, 0.35))
	line_.context_menu_enabled = false
	line_.select_all_on_focus = false
	line_.accessibility_name = say(row.get("says", "ui.menu." + str(row.id)))
	# A letter may be written with several marks of its own. What counts is said in words.
	line_.max_length = 4 * int(row.get("most", 0))
	line_.text_changed.connect(func(said: String) -> void: put(row.id, said))
	line_.text_submitted.connect(func(_said: String) -> void:
		line_.unedit()
		if wrong(row.id): return
		var next := line_.find_next_valid_focus()
		if next: next.grab_focus.call_deferred())
	across.add_child(line_)
	if row.get("offers"): across.add_child(press_icon(str(row.id) + ".other", "dice", "ui.menu.name.other", func() -> void:
		var offers: Array = row.offers
		var to: String = offers[(offers.find(values[row.id]) + 1) % offers.size()]
		line_.text = to
		line_.caret_column = to.length()
		put(row.id, to)))
	var under := Look.stack(u(6), true)
	all.add_child(under)
	under.add_child(Look.sign_of("warn", u(18) * Look.text_scale, Look.legible(Look.danger, Look.sheet(), 3.0)))
	var told := Look.label("", "Quiet")
	told.accessibility_live = AccessibilityServer.LIVE_POLITE
	under.add_child(told)
	_written[row.id] = {"line": line_, "count": count, "told": told}
	_tell(row.id)


func _pick_row(into: Control, row: Dictionary, room: float) -> void:
	if into.get_child_count() and not low():
		var apart := Control.new()
		apart.custom_minimum_size.y = u(4)
		into.add_child(apart)
	if row.get("says"): into.add_child(Look.label(say(row.says), "Quiet"))
	var tiles := HFlowContainer.new()
	tiles.mouse_filter = MOUSE_FILTER_IGNORE
	for gap in ["h_separation", "v_separation"]: tiles.add_theme_constant_override(gap, roundi(u(8)))
	into.add_child(tiles)
	var now = _value(row)
	for one in row.pick: tiles.add_child(_tile(row, one, one.id == now, room))
	if row.get("note"): into.add_child(Look.label(say(row.note), "Quiet"))


# One of several: a picture above its name, or colours before it. What is chosen has a tick, a line around it and heavier letters.
func _tile(row: Dictionary, one: Dictionary, on: bool, room: float) -> Button:
	var id := "%s.%s" % [row.id, one.id]
	var why := _closed(one)
	var made := press(id, "", func() -> void:
		if _closed(one): return
		put(row.id, one.id)
		_at = id
		_renew())
	made.set_meta("row", row.id)
	made.toggle_mode = true
	made.set_pressed_no_signal(on)
	var inside := MarginContainer.new()
	inside.mouse_filter = MOUSE_FILTER_IGNORE
	for side in [["left", 10], ["right", 10], ["top", 8], ["bottom", 8]]: inside.add_theme_constant_override("margin_" + side[0], roundi(u(side[1])))
	made.add_child(inside)
	var pictured: bool = one.get("picture") != null
	var both := Look.stack(u(6 if pictured else 10), not pictured)
	inside.add_child(both)
	var side := u(64 if low() or tight() else 84)
	var taken := u(20)
	if pictured:
		var image := Look.picture(one.picture, Vector2(side, side))
		image.size_flags_horizontal = SIZE_SHRINK_CENTER
		if why: image.modulate.a = 0.45
		both.add_child(image)
	elif one.get("colours"):
		var disc := Swatch.new()
		disc.colours = one.colours
		disc.line = Look.legible(Look.quiet, Look.lift(), 3.0)
		disc.custom_minimum_size = Vector2.ONE * u(26) * minf(Look.text_scale, 1.25)
		disc.size_flags_vertical = SIZE_SHRINK_CENTER
		disc.mouse_filter = MOUSE_FILTER_IGNORE
		if why: disc.modulate.a = 0.45
		both.add_child(disc)
		taken += disc.custom_minimum_size.x + u(10)
	var words := Look.stack(u(6), true)
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	words.alignment = BoxContainer.ALIGNMENT_CENTER if pictured else BoxContainer.ALIGNMENT_BEGIN
	both.add_child(words)
	var mark := u(18) * Look.text_scale
	if on: words.add_child(Look.sign_of("check", mark, Look.legible(Look.accent, Look.lit(), 3.0)))
	elif why: words.add_child(Look.sign_of("lock", mark, Look.legible(Look.quiet, Look.lift())))
	if on or why: taken += mark + u(6)
	var said := say(one.get("says", ""))
	var name_ := Look.label(said, "Quiet" if why else "")
	var face := Look.inter(700 if on else 550)
	name_.add_theme_font_override("font", face)
	name_.add_theme_font_size_override("font_size", Look.points(17, unit()))
	name_.size_flags_horizontal = SIZE_FILL
	name_.custom_minimum_size.x = minf(ceilf(Look.wide(said, face, Look.points(17, unit()))) + 2.0, room - taken)
	words.add_child(name_)
	if why:
		var reason := Look.label(why, "Quiet")
		reason.custom_minimum_size.x = minf(maxf(name_.custom_minimum_size.x, u(120)), room - u(20))
		var rows := Look.stack(u(2))
		inside.remove_child(both)
		rows.add_child(both)
		rows.add_child(reason)
		inside.add_child(rows)
	if on:
		for state in ["normal", "hover", "pressed", "hover_pressed"]: made.add_theme_stylebox_override(state, Look.padded(Look.lit(), u(Look.corner * 0.6), 0, 0, Look.legible(Look.accent, Look.lit(), 3.0), maxf(1.0, u(2))))
	else: for state in ["pressed", "hover_pressed"]: made.add_theme_stylebox_override(state, theme.get_stylebox("normal", "Button"))
	# It lies in the button, which grows with it.
	var again := func() -> void: if is_instance_valid(made): made.custom_minimum_size = inside.get_combined_minimum_size().max(Vector2.ONE * maxf(u(48), least()))
	inside.minimum_size_changed.connect(again)
	again.call()
	inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	made.accessibility_name = said + ("\n" + why if why else "")
	return made


# The colours of a cloth, in one disc.
class Swatch extends Control:
	var colours: Array = []
	var line := Color.WHITE
	func _draw() -> void:
		var half := size.x * 0.5
		for i in colours.size():
			var points := PackedVector2Array([Vector2(half, half)])
			if colours.size() == 1: points.clear()
			for k in 25: points.append(Vector2(half, half) + Vector2.from_angle(TAU * (i + k / 24.0) / colours.size() + PI * 0.5) * (half - 1.0))
			draw_colored_polygon(points if colours.size() > 1 else points.slice(0, 24), Color(colours[i]))
		draw_arc(Vector2(half, half), half - 1.0, 0, TAU, 32, line, maxf(1.0, size.x * 0.05), true)


# --- what is seen

func _name_of(page: String) -> String: return say(pages[page].get("says", "ui.menu." + page))


func _build() -> void:
	var page := showing()
	var root_page := _path.size() == 1
	if _path[0] == "title" and backdrop:
		var behind := TextureRect.new()
		behind.texture = backdrop
		behind.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		behind.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		behind.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(behind)
		behind.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# A title lets its picture be seen, and so does a figure that stands in the world. A game that waits steps back.
	var clear: bool = page == "title" or pages[page].get("figure") is bool and pages[page].figure
	var dark = _ask_now(pages[page].get("compose", {}).get("shade"))
	shade(Color(Look.shade, 0.0 if dark == null else float(dark)) if (clear or dark != null) and not _away else Look.shade)
	if _away: return
	if root_page and pages[page].has("rows"): _column(page)
	else: _page_sheet(page)


# The first page: a column at the left on a ground that fades towards the picture, or as the game composes it.
func _column(page: String) -> void:
	var how: Dictionary = pages[page].get("compose", {})
	var wide := u(float(how.get("wide", 430.0))) * lerpf(1.0, Look.text_scale, 0.7)
	var margin := edge() if tight() else 20.0 if low() or narrow() else 56.0
	var room := safe(margin)
	wide = minf(wide, room.size.x)
	# Where the column takes most of the width there are no sides.
	var side: String = how.get("side", "left") if room.size.x > wide * 1.25 else "left"
	# And there its picture is behind all of the words.
	var much := clampf(float(how.get("ground", 1.0)), 0.0 if room.size.x > wide * 1.25 else 0.88, 1.0)
	_ground(side, wide, room, much)
	var ground: Control = get_child(-1)
	var around := frame(margin)
	var all := Look.stack(u(6 if low() else 10))
	all.custom_minimum_size.x = wide
	all.size_flags_horizontal = {"left": SIZE_SHRINK_BEGIN, "middle": SIZE_SHRINK_CENTER, "right": SIZE_SHRINK_END}[side]
	all.size_flags_vertical = {"top": SIZE_SHRINK_BEGIN, "middle": SIZE_SHRINK_CENTER, "bottom": SIZE_SHRINK_END}[how.get("stand", "middle")]
	around.add_child(all)
	# Words that stand on a thin ground bring their own outline, for nobody knows what is behind them.
	var words := func(what, kind: String, points: float) -> Label:
		var made := Look.label(say(what), kind)
		made.add_theme_font_size_override("font_size", Look.points(points, unit()))
		if side == "middle": made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if much < 0.85:
			made.add_theme_color_override("font_outline_color", Look.sheet())
			made.add_theme_constant_override("outline_size", roundi(u(clampf(points * 0.16, 5.0, 9.0))))
		all.add_child(made)
		return made
	if page == "title":
		if how.get("over"): words.call(say(how.over).to_upper(), "Kicker", 15)
		if how.get("head") is Callable:
			all.add_child(how.head.call(wide))
		elif logo:
			var image := TextureRect.new()
			image.texture = logo
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
			image.custom_minimum_size = Vector2(wide, u(70 if low() else 140))
			image.accessibility_name = say(title)
			all.add_child(image)
		else:
			var large: Label = words.call(title, "Title", (28 if tight() else 32 if low() or narrow() else 54) * clampf(float(how.get("size", 54.0)) / 54.0, 0.5, 2.0))
			large.add_theme_constant_override("line_spacing", roundi(u(-4)))
			if how.has("size"): whole_words(large, wide)
		if line: words.call(line, "Kicker", 16)
		if how.get("note"): words.call(how.note, "Quiet", 15.5)
		if how: _spare(all, wide, room.size.y * (0.42 if low() or narrow() else 0.55))
	else: words.call(_name_of(page), "Title", 40)
	var gap := Control.new()
	gap.custom_minimum_size.y = u(2 if low() else 14)
	all.add_child(gap)
	var plates: bool = how.get("plates", false)
	var list := Look.stack(u(8 if plates else 2))
	_rows(list, pages[page].rows, "Option" if plates else "Row", wide)
	var long := roll(list)
	long.set_meta("id", "rows of " + showing())
	all.add_child(long)
	if not low(): all.add_child(hints([["ui_accept", "ui.choose"]] + ([] if page == "title" else [["ui_cancel", "ui.back"]])))
	fit(all, [long], safe(margin).size.y)
	appear(around)
	appear(ground)


# The rows are what the page is for. Where the words above them would take more than their part of the height, the quiet ones go, then the name gets smaller.
func _spare(all: Control, wide: float, most: float) -> void:
	var told: Array = all.get_children().filter(func(one): return one is Label)
	var high := func() -> float:
		var out := 0.0
		for one in all.get_children():
			if one.is_queued_for_deletion(): continue
			# The combined size is still that of a label one letter wide.
			if one is Label: one.size.x = wide
			out += (one.get_minimum_size() if one is Label else one.get_combined_minimum_size()).y + all.get_theme_constant("separation")
		return out
	var name_: Label = null
	for one in told: if one.theme_type_variation == &"Title": name_ = one
	# The last words first: a note, the line, and what stands over the name.
	told.reverse()
	for one in told:
		if one == name_ or high.call() <= most: continue
		all.remove_child(one)
		one.queue_free()
	while name_ and high.call() > most and name_.get_theme_font_size("font_size") > Look.points(22, unit()): name_.add_theme_font_size_override("font_size", floori(name_.get_theme_font_size("font_size") * 0.9))


# What the column stands on: dark under it, and nothing any more where the picture begins.
func _ground(side: String, wide: float, room: Rect2, much: float) -> void:
	var ground := TextureRect.new()
	var ramp := Gradient.new()
	var full := Color(Look.sheet(), much)
	var near := Color(Look.sheet(), 0.94 * much)
	var none := Color(Look.sheet(), 0.0)
	ramp.colors = PackedColorArray([none, near, full, near, none]) if side == "middle" else PackedColorArray([full, near, none])
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.5, 0.8, 1.0]) if side == "middle" else PackedFloat32Array([0.0, 0.68, 1.0])
	var fade := GradientTexture2D.new()
	fade.gradient = ramp
	fade.height = 1
	ground.texture = fade
	ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	ground.flip_h = side == "right"
	add_child(ground)
	ground.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var far := minf((wide + (room.position.x if side == "left" else _room().x - room.end.x)) / 0.68, _room().x)
	match side:
		"left": ground.offset_right = far - _room().x
		"right": ground.offset_left = _room().x - far
		"middle":
			var half := minf(wide / 0.6, _room().x) * 0.5
			ground.offset_left = room.get_center().x - half
			ground.offset_right = room.get_center().x + half - _room().x


# Any other page: one sheet in the middle, with its name and the way back above it, and maybe a figure beside it.
func _page_sheet(page: String) -> void:
	var what: Dictionary = pages[page]
	var plate := Look.panel("Sheet")
	plate.mouse_filter = MOUSE_FILTER_STOP
	var room := safe(edge()).size
	if what.get("figure"): room = _with_figure(what, plate, room)
	else: frame().add_child(plate)
	plate.custom_minimum_size.x = minf(room.x, u(780) * lerpf(1.0, Look.text_scale, 0.6))
	plate.size_flags_horizontal = SIZE_SHRINK_CENTER
	plate.size_flags_vertical = SIZE_SHRINK_CENTER
	var all := Look.stack(u(10 if low() else 16))
	plate.add_child(all)
	all.add_child(head(_name_of(page), back))
	var inside := Look.stack(u(8))
	if what.has("make"): inside.add_child(what.make.call(self))
	if what.has("slots"): _slots(inside, what)
	# What ends the page stays in sight below a list that scrolls, where there is height for it.
	var rows: Array = what.get("rows", [])
	var last := rows.filter(func(row): return row is Dictionary and row.get("main", false)) if not low() and not tight() else []
	if what.has("rows"): _rows(inside, rows.filter(func(row): return not row in last), "Option", plate.custom_minimum_size.x - theme.get_stylebox("panel", "Sheet").get_minimum_size().x - u(20))
	if what.has("parts"): _parts(inside, what.parts)
	# A bar beside them needs its own room.
	var clear := MarginContainer.new()
	clear.add_theme_constant_override("margin_right", roundi(u(8 if tight() else 12)))
	clear.add_child(inside)
	var long := roll(clear)
	inside.size_flags_horizontal = SIZE_EXPAND_FILL
	long.set_meta("id", "parts of " + showing())
	all.add_child(long)
	_reader = long
	_only_reader = what.has("parts")
	if last:
		var foot := MarginContainer.new()
		foot.add_theme_constant_override("margin_right", roundi(u(12)))
		var its := Look.stack(u(8))
		foot.add_child(its)
		_rows(its, last, "Option")
		all.add_child(foot)
	if not low(): all.add_child(hints(([] if what.has("parts") else [["ui_accept", "ui.choose"]]) + [["ui_cancel", "ui.back"]]))
	fit(plate, [long], room.y)
	# Somebody who comes to read or to choose does not begin on the way out.
	if not _at:
		for row in inside.find_children("*", "Control", true, false):
			if not (row is BaseButton or row is LineEdit): continue
			_at = str(row.get_meta("id", ""))
			break


# Puts the figure and the page beside each other, or the figure above the page, and answers how much is left for the page.
func _with_figure(what: Dictionary, plate: Control, room: Vector2) -> Vector2:
	var beside := low() or room.x / (unit() * Look.text_scale) >= 700.0
	var gap := u(10 if low() or narrow() else 20)
	var both := Look.stack(gap, beside)
	frame().add_child(both)
	var its := Vector2(minf(room.x * 0.36, u(420)), room.y) if beside else Vector2(room.x, clampf(room.y * 0.3, minf(u(96), room.y * 0.3), u(320)))
	var column := Look.stack(u(6))
	column.custom_minimum_size = its
	column.size_flags_vertical = SIZE_EXPAND_FILL if beside else SIZE_FILL
	both.add_child(column)
	both.add_child(plate)
	if what.get("figure_side", "left") == "right" and beside: both.move_child(column, 1)
	both.alignment = BoxContainer.ALIGNMENT_CENTER
	# The page fills what is left, with the words in the middle of it.
	plate.size_flags_horizontal = SIZE_SHRINK_CENTER
	_place = Control.new()
	_place.size_flags_vertical = SIZE_EXPAND_FILL
	_place.clip_contents = true
	_place.mouse_filter = MOUSE_FILTER_STOP
	_place.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT: turned.emit(event.relative.x / unit()))
	column.add_child(_place)
	var figure: Control = _own_figure(what)
	if what.figure is Callable: figure = Look.picture(what.figure, its)
	if figure:
		figure.custom_minimum_size = Vector2.ZERO
		_place.add_child(figure)
		figure.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		figure.mouse_filter = MOUSE_FILTER_IGNORE
	if what.get("figure_says") == null and not what.get("turns", false): return room - (Vector2(its.x + gap, 0) if beside else Vector2(0, its.y + gap))
	# Its name and the way to turn it stand on a plate of their own, for the world may be behind them.
	var under := PanelContainer.new()
	under.mouse_filter = MOUSE_FILTER_IGNORE
	under.size_flags_horizontal = SIZE_SHRINK_CENTER
	under.add_theme_stylebox_override("panel", Look.padded(Look.sheet(), u(Look.corner), u(8), u(4), Look.edge, maxf(1.0, u(1))))
	var across := Look.stack(u(8), true)
	under.add_child(across)
	if what.get("figure_says") != null:
		_caption = Look.label(say(_ask_now(what.figure_says)), "Strong")
		_caption.size_flags_vertical = SIZE_SHRINK_CENTER
		_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_caption.custom_minimum_size.x = minf(u(150), its.x - u(90 if what.get("turns", false) else 20))
		across.add_child(_caption)
	if what.get("turns", false): across.add_child(press_icon("turn", "turn", "ui.menu.turn", func() -> void: turned.emit(QUARTER)))
	column.add_child(under)
	return room - (Vector2(its.x + gap, 0) if beside else Vector2(0, its.y + gap))


## Where the figure stands, in pixels of this screen, for a game that shows it in its world. Empty without one. Known a picture after the page has opened.
func figure_room() -> Rect2: return _place.get_global_rect() if is_instance_valid(_place) else Rect2()


func _rows(into: Control, rows: Array, kind: String, room := INF) -> void:
	for given in rows:
		var row: Dictionary = given if given is Dictionary else {"id": given}
		if not _ask_now(row.get("on", true)) or row.id == "quit" and OS.has_feature("web"): continue
		if row.has("write"):
			_write(into, row)
			continue
		if row.has("pick"):
			_pick_row(into, row, room)
			continue
		var why := _closed(row)
		var says := say(row.get("says", "ui.menu." + str(row.id)))
		if row.get("main", false) and not why:
			var go_on := press(row.id, row.get("says", "ui.menu." + str(row.id)), _press.bind(row), "Primary")
			go_on.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			go_on.set_meta("row", row.id)
			into.add_child(go_on)
			continue
		var made := entry(row.id, says, _both([say(row.get("note", "")), why]), why != "", _press.bind(row), kind, row.get("picture"))
		made.set_meta("row", row.id)
		if row.get("icon") and not cramped():
			var inner: Control = made.get_child(0).get_child(0)
			var ground := Look.lift() if kind == "Option" else Look.sheet()
			inner.add_child(Look.sign_of(row.icon, u(28) * minf(Look.text_scale, 1.25), Look.legible(Look.quiet if why else Look.accent, ground, 3.0)))
			inner.move_child(inner.get_child(-1), 0)
		into.add_child(made)


static func _both(words: Array) -> String: return " · ".join(words.filter(func(w): return w != ""))


func _slots(into: Control, what: Dictionary) -> void:
	var there := {}
	for save in what.keep.all(what.slots): if not there.has(save.slot): there[save.slot] = save
	var writes: bool = what.get("writes", false)
	for slot in what.slots:
		var save: Dictionary = there.get(slot, {})
		var lost: bool = not save and what.keep.has(slot)
		var told: Dictionary = what.tells.call(save.data) if save and what.has("tells") else {}
		var name_: String = say("ui.slot.auto") if slot == "auto" else say("ui.slot.name", {"n": slot})
		var when := Time.get_datetime_string_from_unix_time(int(save.when) + Time.get_time_zone_from_system().bias * 60, true).left(16) if save else ""
		var why := ""
		if writes and slot in what.get("own", []): why = say("ui.slot.own")
		elif lost: why = say("ui.slot.unread")
		elif not save and not writes: why = say("ui.slot.empty")
		var note := _both([name_ if told.get("says") else "", say(told.get("note", "")) if told else "", when])
		var does := func() -> void:
			if why: return
			if writes and save: sure(picked.emit.bind(showing(), slot), {"ask": "ui.slot.over", "note": "ui.slot.over_note", "yes": "ui.slot.over_yes"})
			elif not writes and _path[0] != "title" and what.get("loses", true): sure(picked.emit.bind(showing(), slot))
			else: picked.emit(showing(), slot)
		into.add_child(entry(slot, say(told.says) if told.get("says") else name_, _both([note if save else say("ui.slot.empty") if not why else "", why]), why != "", does, "Option", told.get("picture")))


func _parts(into: Control, parts: Array) -> void:
	for part_ in parts:
		if part_.get("head"): into.add_child(Look.label(say(part_.head).to_upper(), "Kicker"))
		for row in part_.get("rows", []):
			var both := Look.stack(u(1))
			both.add_child(Look.label(say(row[0]), "Strong"))
			for more in row.slice(1): both.add_child(Look.label(say(more), "Quiet"))
			into.add_child(both)
		if part_.get("text"): into.add_child(Look.label(say(part_.text)))
		var gap := Control.new()
		gap.custom_minimum_size.y = u(10)
		into.add_child(gap)

extends PanelContainer
## One sheet that is drawn from data: a form, a receipt, a notice, a chat on a phone, a badge. paper.gd holds it up, and a game can also put it into a SubViewport and lay it on a desk of its world, so
## that both are the same sheet.
##
##   var leaf := Leaf.new()
##   leaf.loc = loc                                                       # or leaf.say = func(what, vars): ...
##   leaf.write({"heading": "pass.head", "stamp": "pass.valid", "fields": [{"label": "pass.name", "value": "pass.who", "mark": true}]})
##
## What a page may have, drawn in this order. Words are keys, pairs, plain words or a Callable that is asked each time that the sheet is written.
##   hole      true for the slot of a badge that hangs on a cord
##   heading   and `stamp`, words that stand crooked beside it
##   badge     {"picture", "name", "role", "number"}
##   image     a texture, or a Callable that makes a Control and gets its size. `shape` is width by height, `image_says` what is to be seen
##   rows      [[name, value]]
##   fields    [{"label", "value", "mark"}], each on a plate. `mark` puts a line around one
##   table     {"columns": [...], "rows": [[...] or {"cells", "mark"}], "right": [1]}. Where the columns have no room each row becomes a few lines
##   chat      [{"who", "when", "text", "own", "mark"}]. `own` stands at the right
##   text      and `sign`, in the type `face`
## Under all of it lies `under`, a texture or a Callable that makes a Control: a margin, a stain, a watermark. `sign_face` is another type for the signature.
## Its looks: `ground`, `ink`, `accent`, `edge` (a line around it), `bar` (a strip of the accent above), `round`, `ruled` (lines under the writing), `middle` (words in the middle), `wide` in points.

const Look := preload("look.gd")
const Words := preload("words.gd")

var loc
## How words are made. Without it `loc` is asked.
var say := Callable()
## Pixels of a point, how near the sheet is held, and how large the letters are that the player chose. A sheet in the world takes 1 for the last one.
var unit := 1.0
var near := 1.0
var letters := 1.0
## Pixels across. 0 takes `wide` of the page, or 600 points.
var across := 0.0
## Half the room around the words, in a very small window.
var tight := false
## How many lines of a chat are there, -1 for all.
var there := -1
var _vars := {}
var _of := {}
var _ground := Color.WHITE
var _ink := Color.BLACK
var _accent := Color.BLACK
# Pixels across within the margins.
var _inner := 0.0
var _talk: BoxContainer
var _dots: Control


# Somebody is writing.
class Dots extends Control:
	var colour := Color.WHITE
	var age := 0.0
	func _process(dt: float) -> void:
		age += dt
		queue_redraw()
	func _draw() -> void:
		for i in 3: draw_circle(Vector2(size.x * (0.2 + 0.3 * i), size.y * 0.5), size.y * 0.2, Color(colour, 0.9 if Look.calm else 0.45 + 0.45 * sin(age * 5.0 - i * 0.9)), true, -1.0, true)


# Lines under the writing. They hang in the label, so that each stands where its words do.
class Lines extends Control:
	var colour := Color.BLACK
	func _draw() -> void:
		var words: Label = get_parent()
		var step := words.get_line_height() + words.get_theme_constant("line_spacing")
		for i in words.get_line_count(): draw_rect(Rect2(0, words.get_line_height() + i * step, size.x, maxf(1.0, step * 0.04)), colour)


func write(page: Dictionary, vars := {}) -> void:
	_of = page
	_vars = vars
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_talk = null
	_dots = null
	mouse_filter = MOUSE_FILTER_PASS
	# A chat is a thing with a screen of its own, so it has the colours of the other panels unless the game says something else.
	var phone: bool = page.has("chat")
	_ground = Color(page.get("ground", Look.sheet() if phone else Look.paper), 1.0)
	_ink = Look.legible(page.get("ink", Look.ink if phone else Look.paper_ink), _ground)
	_accent = page.get("accent", Look.accent if phone else _ink)
	var wide: float = across if across > 0.0 else u(float(page.get("wide", 600.0)))
	custom_minimum_size.x = wide
	var box := Look.padded(_ground, u(float(page.get("round", 20.0 if phone else 14.0 if page.has("badge") else 3.0))), u(16 if tight else 22 if phone else 34), u(16 if tight else 20 if phone else 30))
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = roundi(u(14))
	if page.has("edge"):
		box.border_color = page.edge
		box.set_border_width_all(maxi(1, roundi(u(2))))
	if page.get("bar", false):
		box.border_color = Look.legible(_accent, _ground, 3.0)
		box.border_width_top = maxi(2, roundi(u(6)))
	add_theme_stylebox_override("panel", box)
	_inner = wide - box.get_minimum_size().x
	if page.get("under") != null:
		var under := Look.picture(page.under, Vector2.ZERO)
		under.clip_contents = false
		add_child(under)
	var rows := Look.stack(u(12) * sqrt(near))
	add_child(rows)
	if page.get("hole", false): rows.add_child(_hole())
	_head(rows)
	if page.get("badge"): rows.add_child(_badge(page.badge))
	if page.get("image") != null: rows.add_child(_image(page))
	if page.get("rows"): _plain_rows(rows, page.rows)
	for one in page.get("fields", []): rows.add_child(_field(one))
	if page.get("table"): rows.add_child(_table(page.table))
	if page.has("chat"):
		_talk = Look.stack(u(10) * sqrt(near))
		rows.add_child(_talk)
		for i in _shown(): _talk.add_child(_bubble(i))
	var face: Font = page.get("face", Look.inter(480))
	if page.get("text"):
		var words := line(page.text, 18, face)
		if page.get("middle", false): words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(words)
		if page.get("ruled", false):
			var lines := Lines.new()
			lines.colour = Color(_ink, 0.22)
			lines.mouse_filter = MOUSE_FILTER_IGNORE
			words.add_child(lines)
			lines.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			words.resized.connect(lines.queue_redraw)
	if page.get("sign"):
		var signed := line(page.sign, 20, page.get("sign_face", face))
		signed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if page.get("middle", false) else HORIZONTAL_ALIGNMENT_RIGHT
		rows.add_child(signed)


## Everything on a page in plain type, in the order in which it is drawn. `as_words` turns what it is given into words.
static func words_of(page: Dictionary, as_words: Callable) -> String:
	var out := PackedStringArray()
	for key in ["heading", "stamp"]: if page.get(key): out.append(as_words.call(page[key]))
	var badge: Dictionary = page.get("badge", {})
	for key in ["name", "role", "number"]: if badge.get(key): out.append(as_words.call(badge[key]))
	if page.get("image_says"): out.append(as_words.call(page.image_says))
	for row in page.get("rows", []): out.append(_pair(as_words.call(row[0]), as_words.call(row[1])))
	for one in page.get("fields", []): out.append(_pair(as_words.call(one.get("label", "")), as_words.call(one.get("value", ""))))
	var columns: Array = page.get("table", {}).get("columns", [])
	for row in page.get("table", {}).get("rows", []):
		var cells: Array = row.cells if row is Dictionary else row
		var said := PackedStringArray()
		for i in cells.size(): said.append(_pair(as_words.call(columns[i]) if i < columns.size() else "", as_words.call(cells[i])))
		out.append("\n".join(said))
	for one in page.get("chat", []):
		var when: String = as_words.call(one.get("when", ""))
		out.append(_pair(as_words.call(one.get("who", "")) + (" (%s)" % when if when else ""), as_words.call(one.get("text", ""))))
	for key in ["text", "sign"]: if page.get(key): out.append(as_words.call(page[key]))
	return "\n\n".join(out)


static func _pair(name_: String, value: String) -> String: return value if name_.strip_edges() == "" else name_ + ": " + value


func u(points := 1.0) -> float: return points * unit


# --- the lines of a chat, one after another

func _shown() -> int:
	var all: int = _of.get("chat", []).size()
	return all if there < 0 else mini(there, all)


## Another line of the chat. False if all are there.
func more() -> bool:
	if not _talk or there < 0 or there >= _of.get("chat", []).size(): return false
	write_dots(false)
	var made := _bubble(there)
	_talk.add_child(made)
	there += 1
	made.get_child(made.get_child_count() - 1).get_child(0).accessibility_live = AccessibilityServer.LIVE_POLITE
	if not Look.calm and is_inside_tree():
		made.modulate.a = 0.0
		made.create_tween().tween_property(made, "modulate:a", 1.0, 0.18)
	return true


## Three dots where the next line will stand, as long as somebody writes it.
func write_dots(on: bool) -> void:
	if is_instance_valid(_dots):
		_talk.remove_child(_dots)
		_dots.queue_free()
	_dots = null
	if not on or not _talk or there < 0 or there >= _of.get("chat", []).size(): return
	var own: bool = _of.chat[there].get("own", false)
	var plate := PanelContainer.new()
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", _cloud(own, false))
	plate.size_flags_horizontal = SIZE_SHRINK_END if own else SIZE_SHRINK_BEGIN
	var dots := Dots.new()
	dots.custom_minimum_size = Vector2(u(34), u(16)) * sqrt(near)
	dots.colour = Look.legible(_ink, _cloud_colour(own), 3.0)
	dots.mouse_filter = MOUSE_FILTER_IGNORE
	plate.add_child(dots)
	_dots = plate
	_talk.add_child(plate)


func _cloud_colour(own: bool) -> Color: return _ground.lerp(Color(_accent, 1.0), 0.34) if own else _ground.lerp(_ink, 0.1)


func _cloud(own: bool, marked: bool) -> StyleBoxFlat:
	var colour := _cloud_colour(own)
	var box := Look.padded(colour, u(14), u(10 if tight else 14), u(9), Look.legible(_accent, colour, 3.0) if marked else Color.TRANSPARENT, maxf(1.0, u(2)) if marked else 0.0)
	# The corner that points at whoever wrote it.
	if own: box.corner_radius_bottom_right = roundi(u(4))
	else: box.corner_radius_bottom_left = roundi(u(4))
	return box


func _bubble(i: int) -> Control:
	var one: Dictionary = _of.chat[i]
	var own: bool = one.get("own", false)
	var most := _inner * (0.96 if tight or _inner / (unit * letters * near) < 300.0 else 0.8)
	var out := Look.stack(u(2))
	out.size_flags_horizontal = SIZE_SHRINK_END if own else SIZE_SHRINK_BEGIN
	# Whoever writes twice is named once.
	var before: Dictionary = _of.chat[i - 1] if i > 0 else {}
	var who := " · ".join([_words(one.get("who", "")) if str(before.get("who", "")) != str(one.get("who", "")) else "", _words(one.get("when", ""))].filter(func(w): return w != ""))
	if who:
		var name_ := _line(who, 14, Look.inter(600), Look.legible(_ground.lerp(_ink, 0.62), _ground), most)
		name_.custom_minimum_size.x = minf(most, _wide(who, 14, Look.inter(600)))
		name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if own else HORIZONTAL_ALIGNMENT_LEFT
		name_.size_flags_horizontal = SIZE_SHRINK_END if own else SIZE_SHRINK_BEGIN
		out.add_child(name_)
	var plate := PanelContainer.new()
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	var box := _cloud(own, one.get("mark", false))
	plate.add_theme_stylebox_override("panel", box)
	plate.size_flags_horizontal = SIZE_SHRINK_END if own else SIZE_SHRINK_BEGIN
	var said := _words(one.get("text", ""))
	var room := most - box.get_minimum_size().x
	var words := _line(said, 17, Look.inter(500), Look.legible(_ink, _cloud_colour(own)), room)
	words.custom_minimum_size.x = minf(room, _wide(said, 17, Look.inter(500)))
	plate.add_child(words)
	out.add_child(plate)
	return out


# --- what else is on a sheet

func _words(what) -> String: return say.call(what, _vars) if say.is_valid() else Words.say(loc, what, _vars)


# Pixels of letters of so many points.
func _size(points: float) -> int: return maxi(1, roundi(points * unit * letters * near))


func _wide(said: String, points: float, face: Font) -> float:
	var out := 0.0
	for one in said.split("\n"): out = maxf(out, face.get_string_size(one, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(points)).x)
	return ceilf(out) + 2.0


## Words in the ink of the sheet, as tall as so many points and smaller where the longest word would not fit.
func line(what, points: float, face: Font, colour := _ink, room := 0.0) -> Label: return _line(_words(what), points, face, colour, room if room > 0.0 else _inner)


func _line(said: String, points: float, face: Font, colour: Color, room: float) -> Label:
	var made := Look.label(said)
	made.add_theme_font_override("font", face)
	made.add_theme_font_size_override("font_size", Look.whole(said, face, _size(points), room, ceili(11.0 * unit)))
	made.add_theme_color_override("font_color", colour)
	made.add_theme_constant_override("line_spacing", roundi(u(6) * near))
	return made


func _head(into: Control) -> void:
	if not _of.get("heading") and not _of.get("stamp"): return
	var stamp: Control = _stamp(_words(_of.stamp)) if _of.get("stamp") else null
	var heading: Label = line(_of.heading, 24, Look.TITLE) if _of.get("heading") else null
	if heading and _of.get("middle", false): heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var left := _inner - (stamp.custom_minimum_size.x + u(16) if stamp else 0.0)
	# Beside each other only where the heading still has real room and does not break into a skinny column of single words.
	var beside := false
	if heading and stamp and stamp.custom_minimum_size.x < _inner * 0.45 and left >= _inner * 0.5 and Array(heading.text.split(" ", false)).all(func(word): return _wide(word, 24, Look.TITLE) <= left):
		var h_size := heading.get_theme_font_size("font_size")
		var line_h := maxf(1.0, Look.TITLE.get_height(h_size))
		var full_lines := maxi(1, roundi(Look.TITLE.get_multiline_string_size(heading.text, HORIZONTAL_ALIGNMENT_LEFT, _inner, h_size).y / line_h))
		var beside_lines := maxi(1, roundi(Look.TITLE.get_multiline_string_size(heading.text, HORIZONTAL_ALIGNMENT_LEFT, left, h_size).y / line_h))
		beside = beside_lines <= maxi(2, full_lines)
	if beside:
		var both := Look.stack(u(16), true)
		both.add_child(heading)
		both.add_child(stamp)
		heading.size_flags_vertical = SIZE_SHRINK_CENTER
		stamp.size_flags_vertical = SIZE_SHRINK_BEGIN
		into.add_child(both)
		return
	if stamp:
		stamp.size_flags_horizontal = SIZE_SHRINK_END
		into.add_child(stamp)
	if heading: into.add_child(heading)


# A container straightens whatever it holds, so a crooked stamp hangs in a box of its own that is as large as it is.
func _stamp(said: String) -> Control:
	const LEAN := -0.06
	var colour := Look.legible(_accent, _ground.lerp(_accent, 0.05), 5.0)
	var plate := PanelContainer.new()
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	var box := Look.padded(_ground.lerp(colour, 0.05), u(5), u(10), u(4), colour, maxf(1.0, u(2.5)))
	plate.add_theme_stylebox_override("panel", box)
	var room := _inner * 0.9 - box.get_minimum_size().x
	var label := _line(said, 16, Look.TITLE, colour, room)
	label.custom_minimum_size.x = minf(room, _wide(said, 16, Look.TITLE))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(label)
	var out := Control.new()
	out.mouse_filter = MOUSE_FILTER_IGNORE
	out.add_child(plate)
	var fit := func() -> void:
		var its := plate.get_combined_minimum_size()
		plate.size = its
		var turned := Vector2(its.x * cos(LEAN) + its.y * absf(sin(LEAN)), its.y * cos(LEAN) + its.x * absf(sin(LEAN))).ceil()
		out.custom_minimum_size = turned
		plate.pivot_offset = its * 0.5
		plate.rotation = LEAN
		plate.position = (turned - its) * 0.5
	plate.minimum_size_changed.connect(fit)
	fit.call()
	return out


func _hole() -> Control:
	var made := Panel.new()
	made.mouse_filter = MOUSE_FILTER_IGNORE
	made.custom_minimum_size = Vector2(u(64), u(12))
	made.size_flags_horizontal = SIZE_SHRINK_CENTER
	made.add_theme_stylebox_override("panel", Look.box(Color(_ink, 0.35), u(6)))
	return made


func _badge(of: Dictionary) -> Control:
	var over := _inner / (unit * letters * near) < 340.0
	var both := Look.stack(u(10 if over else 20), not over)
	if of.get("picture") != null:
		var side := minf(u(132) * sqrt(near), _inner * (0.6 if over else 0.34))
		both.add_child(_picture(of.picture, Vector2(side, side * 1.2)))
	var words := Look.stack(u(4))
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	var room := _inner if over else _inner * 0.58
	if of.get("name"): words.add_child(line(of.name, 28, Look.TITLE, _ink, room))
	if of.get("role"): words.add_child(line(of.role, 18, Look.inter(600), Look.legible(_accent, _ground), room))
	if of.get("number"): words.add_child(line(of.number, 16, Look.inter(500), _faint(), room))
	both.add_child(words)
	return both


func _image(page: Dictionary) -> Control:
	var made := _picture(page.image, Vector2(_inner, _inner / maxf(0.2, float(page.get("shape", 1.8)))).floor())
	if page.get("image_says"): made.accessibility_name = _words(page.image_says)
	return made


func _picture(what, room: Vector2) -> Control:
	var made := Look.picture(what, room)
	made.size_flags_horizontal = SIZE_SHRINK_BEGIN
	made.size_flags_vertical = SIZE_SHRINK_BEGIN
	return made


func _faint() -> Color: return Look.legible(_ground.lerp(_ink, 0.55), _ground)


# On a narrow sheet the name of a row stands over its value, or short names would break inside their words.
func _over() -> bool: return _inner / (unit * letters) < 340.0


func _plain_rows(into: Control, given: Array) -> void:
	for row in given:
		var rule := ColorRect.new()
		rule.color = Color(_ink, 0.25)
		rule.custom_minimum_size.y = maxf(1.0, u(1))
		rule.mouse_filter = MOUSE_FILTER_IGNORE
		into.add_child(rule)
		into.add_child(_named(row[0], row[1], _inner, _faint()))
	# The words below them are not one more row.
	var apart := Control.new()
	apart.custom_minimum_size.y = u(2)
	apart.mouse_filter = MOUSE_FILTER_IGNORE
	into.add_child(apart)


func _named(name_, value, room: float, faint: Color) -> Control:
	var over := _over()
	var both := Look.stack(u(2) if over else u(14), not over)
	var said := line(name_, 15, Look.inter(500), faint, room if over else room * 0.32)
	said.size_flags_stretch_ratio = 0.5
	both.add_child(said)
	both.add_child(line(value, 18, Look.inter(650), _ink, room if over else room * 0.62))
	return both


func _field(one: Dictionary) -> Control:
	var marked: bool = one.get("mark", false)
	var ground := _ground.lerp(Color(_accent, 1.0) if marked else _ink, 0.12 if marked else 0.055)
	var out := PanelContainer.new()
	out.mouse_filter = MOUSE_FILTER_IGNORE
	var box := Look.padded(ground, u(4), u(8 if tight else 12), u(8), Look.legible(_accent, ground, 3.0) if marked else Color.TRANSPARENT, maxf(1.0, u(2)) if marked else 0.0)
	out.add_theme_stylebox_override("panel", box)
	var both := _named(one.get("label", ""), one.get("value", ""), _inner - box.get_minimum_size().x, Look.legible(ground.lerp(_ink, 0.6), ground))
	both.get_child(1).add_theme_color_override("font_color", Look.legible(_ink, ground))
	out.add_child(both)
	return out


func _table(of: Dictionary) -> Control:
	var columns: Array = of.get("columns", [])
	var given: Array = of.get("rows", []).map(func(row) -> Dictionary: return row if row is Dictionary else {"cells": row})
	var many := columns.size()
	for row in given: many = maxi(many, row.cells.size())
	var right: Array = of.get("right", [])
	var pad := u(8)
	var plain := Look.inter(500)
	var bold := Look.inter(700)
	# A column is at least as wide as its longest word, and gets its share of the rest by how much stands in it. An amount at the right never breaks.
	var least := []
	var whole := []
	for i in many:
		var words := 0.0
		var all := 0.0
		for row in [{"cells": columns, "head": true}] + given:
			if i >= row.cells.size(): continue
			var said := _words(row.cells[i])
			var face := bold if row.get("head", false) else plain
			all = maxf(all, _wide(said, 16, face))
			for word in said.split(" ", false): words = maxf(words, _wide(word, 16, face))
		least.append((all if i in right else words) + 2.0 * pad)
		whole.append(all + 2.0 * pad)
	var narrowest: float = least.reduce(func(a, b): return a + b, 0.0)
	if narrowest > _inner: return _told_rows(columns, given, right)
	var widest: float = whole.reduce(func(a, b): return a + b, 0.0)
	var share := clampf((_inner - narrowest) / maxf(1.0, widest - narrowest), 0.0, 1.0)
	var wide := []
	for i in many: wide.append(lerpf(least[i], whole[i], share))
	# Words of three lines and more in a narrow column are harder to read than no columns.
	for i in many: if whole[i] - 2.0 * pad > 1.9 * (wide[i] - 2.0 * pad): return _told_rows(columns, given, right)
	var used: float = wide.reduce(func(a, b): return a + b, 0.0)
	# What is left over goes to the first, whose words are the names of the rows.
	if many: wide[0] += maxf(0.0, _inner - used)
	var out := Look.stack(maxf(1.0, u(2)))
	var strong := Look.legible(_accent, _ground, 3.0)
	for row in ([{"cells": columns, "head": true}] if columns else []) + given:
		var top: bool = row.get("head", false)
		var marked: bool = row.get("mark", false)
		var ground: Color = strong if top else _ground.lerp(Color(_accent, 1.0), 0.16) if marked else _ground.lerp(_ink, 0.055)
		var plate := PanelContainer.new()
		plate.mouse_filter = MOUSE_FILTER_IGNORE
		var box := Look.padded(ground, 0, 0, u(7), strong if marked else Color.TRANSPARENT)
		if marked: box.border_width_left = roundi(u(4))
		plate.add_theme_stylebox_override("panel", box)
		var cells := Look.stack(0, true)
		plate.add_child(cells)
		for i in many:
			var cell := MarginContainer.new()
			cell.mouse_filter = MOUSE_FILTER_IGNORE
			for side in ["left", "right"]: cell.add_theme_constant_override("margin_" + side, roundi(pad))
			cell.custom_minimum_size.x = floorf(wide[i])
			var label := line(row.cells[i] if i < row.cells.size() else "", 16, bold if top or marked else plain, Look.legible(_ground if top else _ink, ground), wide[i] - 2.0 * pad)
			if i in right: label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cell.add_child(label)
			cells.add_child(cell)
		out.add_child(plate)
	return out


# The same table where there is no room for columns: each row on a plate, every cell after the name of its column.
func _told_rows(columns: Array, given: Array, right: Array) -> Control:
	var out := Look.stack(u(8))
	for row in given:
		var marked: bool = row.get("mark", false)
		var ground := _ground.lerp(Color(_accent, 1.0) if marked else _ink, 0.12 if marked else 0.055)
		var plate := PanelContainer.new()
		plate.mouse_filter = MOUSE_FILTER_IGNORE
		var box := Look.padded(ground, u(4), u(8 if tight else 12), u(8), Look.legible(_accent, ground, 3.0) if marked else Color.TRANSPARENT, maxf(1.0, u(2)) if marked else 0.0)
		plate.add_theme_stylebox_override("panel", box)
		var lines := Look.stack(u(4))
		plate.add_child(lines)
		var room := _inner - box.get_minimum_size().x
		for i in row.cells.size():
			if i == 0: lines.add_child(line(row.cells[0], 18, Look.inter(700), Look.legible(_ink, ground), room))
			else:
				if i < columns.size(): lines.add_child(line(columns[i], 14, Look.inter(500), Look.legible(ground.lerp(_ink, 0.6), ground), room))
				# An amount gets smaller letters before it breaks.
				lines.add_child(line(_words(row.cells[i]).replace(" ", "\u00a0") if i in right else row.cells[i], 17, Look.inter(600), Look.legible(_ink, ground), room))
		out.add_child(plate)
	return out

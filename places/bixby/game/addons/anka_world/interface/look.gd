extends RefCounted
## One look for all panels: type, colours, plates and icons. A game changes what it wants before it makes its panels: `Look.accent = Color("ff8844")`.

static var ink := Color("ffffff")
static var quiet := Color("c3d3df")
static var plate := Color("0c1c2de0")
static var glass := Color("0c1c2db0")
static var edge := Color(1, 1, 1, 0.13)
static var accent := Color("ffd75f")
static var fresh := Color("98f0ce")
static var route := Color("1069ff")
static var driven := Color("ffb256")
## For the screens that are read: what warns, what darkens the world behind them, and a sheet of paper with what is written on it.
static var danger := Color("ff8a7a")
static var shade := Color(0.01, 0.02, 0.04, 0.55)
static var paper := Color("f5efe0")
static var paper_ink := Color("2b2720")
## How round plates are, in points.
static var corner := 14.0
## What the player chose: letters from 0.8 to 1.5 of their size, and no movement that only decorates.
static var text_scale := 1.0:
	set(to): text_scale = clampf(to, 0.8, 1.5)
static var calm := false

static var TITLE: FontFile = preload("fonts/barlow/barlow-latin-700-normal.res")
static var STORY: FontFile = preload("fonts/barlow/barlow-latin-600-normal.res")
static var LOGO: FontFile = preload("fonts/barlow/barlow-latin-900-italic.res")
static var NUMBER: FontFile = preload("fonts/barlow/barlow-condensed-latin-700-italic.res")
static var PLAIN: FontFile = preload("fonts/inter/inter-latin-wght-normal.res")

const _PLAIN_FALLBACKS := [
	preload("fonts/inter/inter-vietnamese-wght-normal.res"),
	preload("fonts/inter/inter-latin-ext-wght-normal.res"),
]

## Drawn with one line 1.9 wide in a field of 24, as paths of an SVG. A game adds its own.
static var icons := {
	"battery": "M2 6h18v12H2z M22 10v4 M12 8l-3 4h4l-3 4",
	"food": "M5 3v7q3 3 6 0V3 M8 3v18 M18 3q-5 5-3 11h3 M18 3v18",
	"rest": "M21 13A9 9 0 0 1 11 3a9 9 0 1 0 10 10Z",
	"water": "M12 2C8 8 5 11 5 15a7 7 0 0 0 14 0c0-4-4-9-7-13z M8 15q0 3 3 3",
	"comfort": "M5 3h13v5H5z M4 11h16q0 7-9 7t-7-7z M9 18v3h7l-1-3 M8 5h2",
	"wheel": "M2.5 12a9.5 9.5 0 1 0 19 0 9.5 9.5 0 1 0-19 0 M3 11q9-4 18 0 M4 12q6 1 7 9 M20 12q-6 1-7 9 M11 12h2",
	"map": "M3 5l6-3 6 3 6-3v17l-6 3-6-3-6 3zM9 2v17m6-14v17",
	"sound": "M3 9h4l5-5v16l-5-5H3z M15.5 8.5q3 3.5 0 7 M18.5 5.5q6 6.5 0 13",
	"silent": "M3 9h4l5-5v16l-5-5H3z M16 9l6 6 M22 9l-6 6",
	"photo": "M3 7h4l2-3h6l2 3h4v13H3z M8 13a4 4 0 1 0 8 0 4 4 0 1 0-8 0",
	"pause": "M8 5v14 M16 5v14",
	"play": "M7 4l12 8-12 8z",
	"seat": "M6 4a2 2 0 1 1 4 0v2H6zM5 9l4 1 2 6h9v3H8zM7 21h13",
	"keys": "M1.5 5h21v14h-21z M5 9h1 M9 9h1 M13 9h1 M17 9h2 M5 12h1 M9 12h1 M13 12h1 M17 12h2 M8 16h8",
	"straight": "M12 21V3M5 10l7-7 7 7",
	"left": "M18 21v-8q0-5-5-5H4m6-6L4 8l6 6",
	"right": "M6 21v-8q0-5 5-5h9m-6-6 6 6-6 6",
	"around": "M19 21V9a7 7 0 0 0-14 0v7m-4-4 4 4 4-4",
	"arrive": "M5 22V3h15l-3 5 3 5H5",
	"book": "M12 6q-4-3-10-2v15q6-1 10 2 4-3 10-2V4q-6-1-10 2z M12 6v15",
	"next": "M9 5l7 7-7 7",
	"back": "M15 5l-7 7 7 7",
	"more": "M12 5v14 M5 12h14",
	"less": "M5 12h14",
	"close": "M6 6l12 12 M18 6L6 18",
	"check": "M5 12.5l4.5 4.5L19 7.5",
	"lock": "M6 11h12v9H6z M8.5 11V8a3.5 3.5 0 0 1 7 0v3",
	"chat": "M4 5h16v11H11l-5 4v-4H4z M8 9h8 M8 12h5",
	"text": "M5 6h14 M5 10.5h14 M5 15h14 M5 19.5h8",
	"star": "M12 3l2.7 5.8 6.3.8-4.6 4.4 1.2 6.3L12 17.2 6.4 20.3l1.2-6.3L3 9.6l6.3-.8z",
	"coin": "M3 12a9 9 0 1 0 18 0 9 9 0 1 0-18 0 M8 12a4 4 0 1 0 8 0 4 4 0 1 0-8 0",
	"dice": "M4 4h16v16H4z M8.5 8.5h.01 M15.5 8.5h.01 M12 12h.01 M8.5 15.5h.01 M15.5 15.5h.01",
	"warn": "M12 3.5L22 20H2z M12 10v4.5 M12 17h.01",
	"turn": "M20 12a8 8 0 1 1-2.4-5.7 M20 3v4h-4",
	"undo": "M9 5L4 10l5 5 M4 10h10a5.5 5.5 0 0 1 0 11h-3",
	"fist": "M6 10V7.5a1.6 1.6 0 0 1 3.2 0V10 M9.2 9V6a1.6 1.6 0 0 1 3.2 0v3 M12.4 9V6a1.6 1.6 0 0 1 3.2 0v3 M15.6 10V7.5a1.6 1.6 0 0 1 3.2 0V13q0 7-6.4 7T6 14v-4h5.5a2 2 0 0 1 0 4H9.5",
	"impact": "M12 2.5l2 5.2 5-2.6-2.4 5 5.2 1.9-5.2 2 2.4 5-5-2.5-2 5.2-2-5.2-5 2.5 2.4-5L2.2 12l5.2-1.9L5 5.1l5 2.6z",
	"shield": "M12 3l7.5 2.5V11q0 7-7.5 10.5Q4.5 18 4.5 11V5.5z",
	"dodge": "M11 6l-6 6 6 6 M19 6l-6 6 6 6",
	"grab": "M7 12V6a1.5 1.5 0 0 1 3 0v4 M10 10V4.5a1.5 1.5 0 0 1 3 0V10 M13 10V5.5a1.5 1.5 0 0 1 3 0V11 M16 11V8a1.5 1.5 0 0 1 3 0v6q0 7-6.5 7-4 0-6-3.5L3.5 13a1.6 1.6 0 0 1 2.7-1.6L7.5 13",
	"disarm": "M3 21l5.5-5.5 M6.5 13.5l4 4 M9 15L19 3q3 7-7.5 14.5 M3 3l18 18",
	"jump": "M5 13l7-7 7 7 M5 20l7-7 7 7",
	"crouch": "M5 6l7 7 7-7 M5 19h14",
	"drop": "M12 3v18 M5 14l7 7 7-7",
	"ladder": "M7 2.5v19 M17 2.5v19 M7 7h10 M7 12h10 M7 17h10",
	"hook": "M12 2v11 M12 13v4a4.5 4.5 0 0 1-9 0v-2 M3 15l-1.5 2.5 M3 15l2 2 M12 17a4.5 4.5 0 0 0 9 0v-2 M21 15l-2 2 M21 15l1.5 2.5",
	"brake": "M3 12a9 9 0 1 0 18 0 9 9 0 1 0-18 0 M10 17V7h3a3 3 0 0 1 0 6h-3",
	"eye": "M2 12q10-14 20 0-10 14-20 0z M9 12a3 3 0 1 0 6 0 3 3 0 1 0-6 0",
	"unseen": "M2 12q10-14 20 0-10 14-20 0z M9 12a3 3 0 1 0 6 0 3 3 0 1 0-6 0 M4 21L20 3",
	"shirt": "M8.5 3L2.5 6.5l2 5L7 10.5V21h10V10.5l2.5 1 2-5L15.5 3q-3.5 3.5-7 0z",
	"leave": "M11 3H4v18h7 M9 12h12 M16 7l5 5-5 5",
	"horse": "M8 21h11.5q1-13-7.5-16.5L10.5 2 9 5.5 3.5 12l2.5 2.5 4.5-2q.5 3.5-2.5 8.5z M10.5 8.5h.01",
	"dot": "M12 12h.01",
}
static var _bases: Array[FontFile] = []
static var _made := {}
static var _faces := {}
static var _extra_fallbacks: Array[Font] = []


static func _static_init() -> void:
	var pairs := [
		[TITLE, preload("fonts/barlow/barlow-vietnamese-700-normal.res"), preload("fonts/barlow/barlow-latin-ext-700-normal.res")],
		[STORY, preload("fonts/barlow/barlow-vietnamese-600-normal.res"), preload("fonts/barlow/barlow-latin-ext-600-normal.res")],
		[LOGO, preload("fonts/barlow/barlow-vietnamese-900-italic.res"), preload("fonts/barlow/barlow-latin-ext-900-italic.res")],
		[NUMBER, preload("fonts/barlow/barlow-condensed-vietnamese-700-italic.res"), preload("fonts/barlow/barlow-condensed-latin-ext-700-italic.res")],
		[PLAIN, _PLAIN_FALLBACKS[0], _PLAIN_FALLBACKS[1]],
	]
	_bases = [TITLE, STORY, LOGO, NUMBER, PLAIN]
	for row in pairs:
		var base: FontFile = row[0]
		var list := base.fallbacks.duplicate()
		for extra: Font in [row[1], row[2]]:
			if not list.has(extra): list.append(extra)
		base.fallbacks = list


## Appends a fallback font for another script (such as Japanese or Arabic) to every Look face.
static func add_fallback(font: Font) -> void:
	if font == null or _extra_fallbacks.has(font): return
	_extra_fallbacks.append(font)
	for base in _bases:
		var list := base.fallbacks.duplicate()
		if not list.has(font):
			list.append(font)
			base.fallbacks = list
	for weight in _faces:
		var face: FontVariation = _faces[weight]
		var list := face.fallbacks.duplicate()
		if not list.has(font):
			list.append(font)
			face.fallbacks = list


static func inter(weight: int) -> Font:
	if not _faces.has(weight):
		var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
		var face := FontVariation.new()
		face.base_font = PLAIN
		face.variation_opentype = {tag: weight}
		var fallbacks: Array[Font] = []
		for extra: Font in _PLAIN_FALLBACKS:
			var cut := FontVariation.new()
			cut.base_font = extra
			cut.variation_opentype = {tag: weight}
			fallbacks.append(cut)
		fallbacks.append_array(_extra_fallbacks)
		face.fallbacks = fallbacks
		_faces[weight] = face
	return _faces[weight]


## White, to be coloured when drawn, and made anew for each size, so that it is as sharp as the letters.
static func icon(name: String, points: float, width := 1.9) -> Texture2D:
	var key := "%s %d %.2f" % [name, ceili(points * 2.0), width]
	if not _made.has(key):
		var image := Image.new()
		image.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24'><path d='%s' fill='none' stroke='#fff' stroke-width='%.2f' stroke-linecap='round' stroke-linejoin='round'/></svg>" % [icons[name], width], points * 2.0 / 24.0)
		_made[key] = ImageTexture.create_from_image(image)
	return _made[key]


static func box(colour: Color, round: float, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var made := StyleBoxFlat.new()
	made.bg_color = colour
	made.set_corner_radius_all(int(round))
	made.corner_detail = 12
	if border.a > 0.0:
		made.set_border_width_all(1)
		made.border_color = border
	return made


static func wide(words: String, face: Font, points: float) -> float:
	return face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(points)).x


## `middle` is where the letters are centred from top to bottom, as capitals are.
static func words(on: CanvasItem, at: Vector2, middle: float, text: String, face: Font, points: float, colour: Color, room := -1.0) -> void:
	on.draw_string(face, Vector2(at.x, middle + points * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, room, roundi(points), colour, 3, 0)


# --- what the screens are made of: choice.gd, story_card.gd, paper.gd, menu.gd and settings_screen.gd

## A game's own type for titles and for what is read. The faces from here stay behind it, for letters that it lacks.
static func set_type(title: FontFile, plain: FontFile) -> void:
	for pair in [[title, _bases[0]], [plain, _bases[4]]]:
		var own: FontFile = pair[0]
		if own in _bases: continue
		var list := own.fallbacks.duplicate()
		for more: Font in [pair[1]] + pair[1].fallbacks:
			if not list.has(more): list.append(more)
		own.fallbacks = list
	TITLE = title
	PLAIN = plain
	_faces.clear()
	_themes.clear()


static func contrast(a: Color, b: Color) -> float:
	var x := a.srgb_to_linear().get_luminance()
	var y := b.srgb_to_linear().get_luminance()
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


## `colour` as it is if it can be read on `ground`, otherwise as little nearer to black or white as it takes. 4.5 for words, 3 for lines and marks.
static func legible(colour: Color, ground: Color, least := 4.5) -> Color:
	var far := Color.WHITE if contrast(Color.WHITE, ground) > contrast(Color.BLACK, ground) else Color.BLACK
	for i in 20:
		var now := Color(colour, 1.0).lerp(far, i * 0.05)
		if contrast(now, ground) >= least: return now
	return far


## A plate that words of any length stand on. Nothing of the world shows through, for nobody knows how bright it is there.
static func sheet() -> Color: return Color(plate, 1.0)


## What lies on a plate and can be pressed, and the same with the focus on it.
static func lift() -> Color: return Color(plate, 1.0).lerp(Color(ink, 1.0), 0.09)
static func lit() -> Color: return Color(plate, 1.0).lerp(Color(accent, 1.0), 0.2)


## A box with room inside it. `border` stands for its width in points, as `box` has always one of 1.
static func padded(colour: Color, round: float, x: float, y: float, edge_colour := Color.TRANSPARENT, border := 0.0) -> StyleBoxFlat:
	var made := box(colour, round)
	made.border_color = edge_colour
	made.set_border_width_all(roundi(border))
	made.content_margin_left = x
	made.content_margin_right = x
	made.content_margin_top = y
	made.content_margin_bottom = y
	return made


static var _themes := {}


## All the screens in one Godot Theme, for a point that is `unit` pixels. Words also follow `text_scale`. It comes from the colours and faces above and from nothing else.
## Kinds of Label: Title, Heading, Quiet, Kicker. Of Button: Row, Option, Primary, Cap. Of PanelContainer: Sheet, Band, Paper, Line, LineOn.
## `tight` is for a window of little more than 300 points across: plates and buttons keep half of the room around their words.
static func theme(unit: float, tight := false) -> Theme:
	var key := str([unit, tight, text_scale, ink, quiet, plate, accent, danger, paper, paper_ink, edge, corner, TITLE.get_instance_id(), PLAIN.get_instance_id()])
	if _themes.has(key): return _themes[key]
	# A window that is being dragged passes through many sizes.
	if _themes.size() > 7: _themes.clear()
	var made := Theme.new()
	_themes[key] = made
	var ground := Color(plate, 1.0)
	# Also on the row that has the focus.
	var soft := legible(legible(quiet, lift()), lit())
	var mark := legible(accent, ground, 3.0)
	var ring := legible(accent, lift(), 3.0)
	made.default_font = inter(500)
	made.default_font_size = points(18, unit)
	for row in [["Label", "", inter(500), 18, ink], ["Title", "Label", TITLE, 40, ink], ["Heading", "Label", TITLE, 25, ink], ["Quiet", "Label", inter(480), 15.5, soft],
			["Strong", "Label", inter(650), 18, ink], ["Kicker", "Label", inter(700), 14, legible(accent, ground)]]:
		if row[1]: made.set_type_variation(row[0], row[1])
		made.set_font("font", row[0], row[2])
		made.set_font_size("font_size", row[0], points(row[3], unit))
		made.set_color("font_color", row[0], Color(row[4], 1.0))
		made.set_constant("line_spacing", row[0], roundi(3.0 * unit))
	var u := unit
	# Room around words, across and down.
	var ax := (8.0 if tight else 16.0) * u
	var ay := 10.0 * u
	var none := padded(Color.TRANSPARENT, 0, ax, ay)
	var held := padded(lit(), corner * 0.6 * u, ax, ay)
	# The sign of the family: a bar at the left of whatever one is on.
	var on := padded(lit(), corner * 0.6 * u, ax, ay, mark)
	on.border_width_left = roundi(5 * u)
	# Straight, for a bar that follows a round corner curls up at its ends.
	on.corner_radius_top_left = 0
	on.corner_radius_bottom_left = 0
	var outline := padded(Color.TRANSPARENT, corner * 0.6 * u, ax, ay, ring, 2.5 * u)
	var around := padded(Color.TRANSPARENT, corner * 0.6 * u + 4 * u, ax, ay, mark, 2.5 * u)
	around.draw_center = false
	around.set_expand_margin_all(4 * u)
	var plain := padded(lift(), corner * 0.6 * u, ax, ay)
	var bright := Color(accent, 1.0)
	var upon := legible(ground, bright) if contrast(ground, bright) >= contrast(Color(ink, 1.0), bright) else legible(ink, bright)
	# normal, hover, pressed, focus, the letters, their size
	for row in [["Button", "", plain, plain, held, outline, ink, inter(600), 18], ["Row", "Button", none, none, held, on, ink, inter(600), 19],
			["Option", "Button", plain, plain, held, on, ink, inter(550), 18.5], ["Cap", "Button", plain, plain, held, outline, ink, inter(650), 16],
			["Primary", "Button", padded(bright, corner * 0.6 * u, ax * 1.5, ay), padded(bright, corner * 0.6 * u, ax * 1.5, ay), padded(bright.darkened(0.15), corner * 0.6 * u, ax * 1.5, ay), around, upon, inter(700), 18]]:
		if row[1]: made.set_type_variation(row[0], row[1])
		for state in [["normal", 2], ["hover", 3], ["pressed", 4], ["hover_pressed", 4], ["disabled", 2], ["focus", 5]]: made.set_stylebox(state[0], row[0], row[state[1]])
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
			made.set_color(state, row[0], Color(row[6], 1.0))
		for state in ["font_disabled_color", "icon_disabled_color"]: made.set_color(state, row[0], soft)
		made.set_font("font", row[0], row[7])
		made.set_font_size("font_size", row[0], points(row[8], unit))
		made.set_constant("h_separation", row[0], roundi(10 * u))
	var large := padded(sheet(), corner * u, (14.0 if tight else 28.0) * u, (14.0 if tight else 22.0) * u, edge, maxf(1.0, u))
	var band := padded(sheet(), 0, 0, 30 * u)
	var leaf := padded(Color(paper, 1.0), 3 * u, (16.0 if tight else 34.0) * u, (16.0 if tight else 30.0) * u)
	leaf.shadow_color = Color(0, 0, 0, 0.35)
	leaf.shadow_size = roundi(14 * u)
	for row in [["Sheet", large], ["Band", band], ["Paper", leaf], ["Line", padded(Color.TRANSPARENT, 0, ax, 8 * u)], ["LineOn", padded_as(on, 8 * u)]]:
		made.set_type_variation(row[0], "PanelContainer")
		made.set_stylebox("panel", row[0], row[1])
	made.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	made.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	for bar in ["VScrollBar", "HScrollBar"]:
		made.set_stylebox("scroll", bar, padded(Color(ink, 0.08), 3 * u, 3 * u, 3 * u))
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]: made.set_stylebox(state, bar, padded(Color(ink, 0.45), 3 * u, 3 * u, 3 * u))
	made.set_stylebox("slider", "HSlider", padded(Color(ink, 0.22), 3 * u, 0, 3 * u))
	for state in ["grabber_area", "grabber_area_highlight"]: made.set_stylebox(state, "HSlider", padded(mark, 3 * u, 0, 3 * u))
	for state in ["grabber", "grabber_highlight", "grabber_disabled"]: made.set_icon(state, "HSlider", _knob(roundi(22 * u), mark))
	return made


static func padded_as(like: StyleBoxFlat, y: float) -> StyleBoxFlat:
	var made: StyleBoxFlat = like.duplicate()
	made.content_margin_top = y
	made.content_margin_bottom = y
	return made


## Letters of so many points, as the player wants them.
static func points(size: float, unit: float) -> int: return maxi(1, roundi(size * unit * text_scale))


## The size at which the longest word of `said` fits into `width` pixels, from `size` down to `least`, so that no word is broken.
static func whole(said: String, face: Font, size: int, width: float, least: int) -> int:
	for word in said.replace("-", "- ").replace("\n", " ").split(" ", false):
		while size > least and face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width: size -= 1
	return size


static func _knob(side: int, colour: Color) -> Texture2D:
	var image := Image.new()
	image.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24'><circle cx='12' cy='12' r='11' fill='#%s'/></svg>" % colour.to_html(false), side / 24.0)
	return ImageTexture.create_from_image(image)


## Words of one of the kinds in `theme`, in as many lines as they need.
static func label(words_: String, kind := "", wrap := true) -> Label:
	var made := Label.new()
	made.text = words_
	made.theme_type_variation = kind
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


## A picture that is `room` pixels large: a texture, which is cut to that shape or with `whole` shown as a whole, or a Callable that makes a Control of the game's own, anew each time. It gets the room.
static func picture(what, room: Vector2, whole := false) -> Control:
	var made: Control = null
	if what is Callable: what = what.call(room) if what.get_argument_count() > 0 else what.call()
	if what is Control: made = what
	elif what is Texture2D:
		made = TextureRect.new()
		made.texture = what
		made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if whole else TextureRect.STRETCH_KEEP_ASPECT_COVERED
		made.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else: made = Control.new()
	made.custom_minimum_size = room
	made.clip_contents = true
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func stack(gap: float, across := false) -> BoxContainer:
	var made := BoxContainer.new()
	made.vertical = not across
	made.add_theme_constant_override("separation", roundi(gap))
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func panel(kind: String) -> PanelContainer:
	var made := PanelContainer.new()
	made.theme_type_variation = kind
	made.mouse_filter = Control.MOUSE_FILTER_PASS
	return made


## An icon as a thing of its own, `side` pixels wide.
static func sign_of(name: String, side: float, colour: Color) -> TextureRect:
	var made := TextureRect.new()
	made.texture = icon(name, side)
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.custom_minimum_size = Vector2(side, side)
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.modulate = colour
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


## Words under a scene, as the player set them: `size` from 0.8 to 1.5, `ground` how dark it is behind them. One definition for the game's own subtitles and for the sample in the settings.
static func subtitle(words_: String, unit: float, size := 1.0, ground := 0.7) -> PanelContainer:
	var made := PanelContainer.new()
	made.add_theme_stylebox_override("panel", padded(Color(0, 0, 0, ground), 6 * unit, 14 * unit, 7 * unit))
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := label(words_)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_theme_font_override("font", inter(600))
	line.add_theme_font_size_override("font_size", roundi(21 * unit * size))
	line.add_theme_color_override("font_color", Color.WHITE)
	# Without a ground the letters bring their own.
	line.add_theme_color_override("font_outline_color", Color.BLACK)
	line.add_theme_constant_override("outline_size", roundi(6 * unit * clampf(1.0 - ground, 0.0, 1.0)))
	made.add_child(line)
	return made

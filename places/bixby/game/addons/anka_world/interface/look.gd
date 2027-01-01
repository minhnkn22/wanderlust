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

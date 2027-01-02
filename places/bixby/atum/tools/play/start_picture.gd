extends SceneTree
## The name of the game on a plain ground, for the seconds before its first frame. Godot fills the window with this and nothing else until then.
##
##   godot --headless --path game --script .../start_picture.gd [-- --name "Name" --ground 0c1c2c --ink fffaf2]
##
## Writes start.png beside project.godot and names it there. The name is config/name unless --name says another.
## A game with a picture of its own (boot_splash/image) keeps it, unless that is the start.png of before.

const Look := preload("res://addons/anka_world/interface/look.gd")
const SIZE := Vector2i(1920, 1080)
const TO := "res://start.png"
## Letters this high, in the width that remains between the sides.
const TALL := 104
const ROOM := 1500.0


## The words in white on nothing, as large as `tall` and the width allow. Drawn letter by letter, because without a screen there is no canvas.
static func letters(words: String, font: Font, tall: int, room: float) -> Image:
	while tall > 12 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x > room: tall -= 2
	var server := TextServerManager.get_primary_interface()
	var line := TextLine.new()
	line.add_string(words, font, tall)
	var size := line.get_size()
	var image := Image.create(ceili(size.x) + tall, ceili(size.y) + tall, false, Image.FORMAT_LA8)
	image.fill(Color(1, 1, 1, 0))
	var pen := Vector2(tall * 0.5, tall * 0.5 + line.get_line_ascent())
	for glyph: Dictionary in server.shaped_text_get_glyphs(line.get_rid()):
		var face: RID = glyph.font_rid
		var at := Vector2i(tall, 0)
		if face.is_valid() and glyph.index != 0:
			server.font_render_glyph(face, at, glyph.index)
			var sheet: int = server.font_get_glyph_texture_idx(face, at, glyph.index)
			if sheet >= 0:
				var cut := Rect2i(server.font_get_glyph_uv_rect(face, at, glyph.index))
				var from: Image = server.font_get_texture_image(face, at, sheet)
				from.convert(Image.FORMAT_LA8)
				image.blend_rect(from, cut, Vector2i((pen + glyph.offset + server.font_get_glyph_offset(face, at, glyph.index)).round()))
		pen.x += glyph.advance * glyph.repeat
	return image.get_region(image.get_used_rect()) if image.get_used_rect().has_area() else image


static func picture(words: String, ground: Color, ink: Color) -> Image:
	var name := letters(words, Look.TITLE, TALL, ROOM)
	var image := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
	var at := (SIZE - name.get_size()) / 2
	# An image cuts what a screen rounds, and the edge of the picture would show.
	var half := Color(0.5, 0.5, 0.5, 0.0) / 255.0
	ground += half
	image.fill(ground)
	for y in name.get_height(): for x in name.get_width():
		var much := name.get_pixel(x, y).a
		if much > 0.0: image.set_pixel(at.x + x, at.y + y, ground.lerp(ink, much))
	return image


## project.godot with these lines under [application]. Godot's own way of saving it would sort the file anew and drop its comments.
static func told(text: String, lines: Dictionary) -> String:
	var out := PackedStringArray()
	var left := lines.duplicate()
	var here := false
	var found := false
	for line in text.split("\n"):
		if line.begins_with("["):
			if here: _rest(out, left)
			here = line.strip_edges() == "[application]"
			found = found or here
		elif here and line.contains("=") and lines.has(line.get_slice("=", 0).strip_edges()):
			var key := line.get_slice("=", 0).strip_edges()
			if left.has(key): out.append("%s=%s" % [key, left[key]])
			left.erase(key)
			continue
		out.append(line)
	if not found: out.append_array(["[application]", ""])
	if here or not found: _rest(out, left)
	return "\n".join(out)


## Before the empty lines that end a part.
static func _rest(out: PackedStringArray, left: Dictionary) -> void:
	var at := out.size()
	while at > 0 and out[at - 1].strip_edges().is_empty(): at -= 1
	for key in left: out.insert(at, "%s=%s" % [key, left[key]])
	left.clear()


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var said := func(key: String, otherwise: String) -> String: return args[args.find(key) + 1] if args.has(key) and args.find(key) + 1 < args.size() else otherwise
	var own := str(ProjectSettings.get_setting("application/boot_splash/image", ""))
	if own != "" and own != TO:
		print("START kept %s" % own)
		quit()
		return
	var words: String = said.call("--name", str(ProjectSettings.get_setting("application/config/name", "")))
	if words.strip_edges().is_empty():
		push_error("The game has no name: config/name in project.godot, or --name")
		quit(1)
		return
	var ground := Color.from_string(said.call("--ground", ""), ProjectSettings.get_setting("application/boot_splash/bg_color", Color("0c1c2c")))
	var ink := Color.from_string(said.call("--ink", ""), Color("fffaf2"))
	var wrong := picture(words, ground, ink).save_png(ProjectSettings.globalize_path(TO))
	var file := ProjectSettings.globalize_path("res://project.godot")
	var text := told(FileAccess.get_file_as_string(file), {
		"boot_splash/show_image": "true", "boot_splash/image": '"%s"' % TO, "boot_splash/stretch_mode": "1", "boot_splash/bg_color": var_to_str(ground)})
	var to := FileAccess.open(file, FileAccess.WRITE)
	if wrong or to == null:
		push_error("start.png or project.godot cannot be written")
		quit(1)
		return
	to.store_string(text)
	to.close()
	print("START %s, \"%s\"" % [TO, words])
	quit()

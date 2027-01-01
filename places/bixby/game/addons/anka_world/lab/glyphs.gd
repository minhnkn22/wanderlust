extends RefCounted
## Characters that a game shows and its fonts do not have. On a desktop Godot borrows such a character from the system and nobody notices. A browser has nothing to
## borrow from, and an empty box stands there.
##
##   var lacking := Glyphs.lacking([load("res://fonts/text.ttf")], "res://game", ["res://game/tests"])
##   # {"−": "res://game/hud.gd"}: the character, and where it was met first
##
## It reads what stands between quotes in scripts, scenes and resources, and every value of a JSON table. Comments are left out. It does not see what is put together
## while the game runs: char(0x2192), an escape such as \u2192, or text from a server.

## `skip` holds folders and files. `drawn` holds characters that the game draws by itself, without a font.
static func lacking(fonts: Array, folder: String, skip: Array = [], drawn := "") -> Dictionary:
	assert(not fonts.is_empty())
	var out := {}
	_folder(folder, fonts, skip, drawn, out)
	return out


static func _folder(path: String, fonts: Array, skip: Array, drawn: String, out: Dictionary) -> void:
	for name in DirAccess.get_directories_at(path):
		var at := path.path_join(name)
		if not name.begins_with(".") and at not in skip: _folder(at, fonts, skip, drawn, out)
	for name in DirAccess.get_files_at(path):
		var at := path.path_join(name)
		if at in skip: continue
		match name.get_extension():
			"gd", "tscn", "tres":
				for said in strings(FileAccess.get_file_as_string(at)): _see(said, at, fonts, drawn, out)
			"json":
				_value(JSON.parse_string(FileAccess.get_file_as_string(at)), at, fonts, drawn, out)


static func _value(value: Variant, at: String, fonts: Array, drawn: String, out: Dictionary) -> void:
	if value is String: _see(value, at, fonts, drawn, out)
	elif value is Dictionary:
		for key in value: _value(value[key], at, fonts, drawn, out)
	elif value is Array:
		for one in value: _value(one, at, fonts, drawn, out)


static func _see(said: String, at: String, fonts: Array, drawn: String, out: Dictionary) -> void:
	for c in said:
		if c.unicode_at(0) < 0x20 or out.has(c) or drawn.contains(c): continue
		for font: Font in fonts:
			if not font.has_char(c.unicode_at(0)):
				out[c] = at
				break


## What stands between quotes in a script, without its comments.
static func strings(source: String) -> PackedStringArray:
	var out := PackedStringArray()
	var i := 0
	while i < source.length():
		var c := source[i]
		if c == "#":
			i = source.find("\n", i)
			if i < 0: break
		elif c == "\"" or c == "'":
			var quote := c.repeat(3) if source.substr(i, 3) == c.repeat(3) else c
			var from := i + quote.length()
			var to := from
			while to < source.length() and source.substr(to, quote.length()) != quote: to += 2 if source[to] == "\\" else 1
			out.append(source.substr(from, to - from))
			i = to + quote.length()
		else: i += 1
	return out

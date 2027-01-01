extends RefCounted
## What the game says, out of data/words.json, which tools/words.py writes from the copywriter's sheet.
##   Words.line("hud.cruise_set", {"mph": 65})

const FILE := "res://data/words.json"
static var _all := {}


static func all() -> Dictionary:
	if _all.is_empty():
		var read = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if read is Dictionary: _all = read
	return _all


## Anything under a path such as "hud.tabs", or null.
static func at(path: String):
	var here = all()
	for part in path.split("."):
		if not here is Dictionary or not here.has(part): return null
		here = here[part]
	return here


static func line(path: String, with := {}) -> String:
	var said = at(path)
	if said == null:
		push_error("No words for " + path)
		return ""
	return String(said).format(with)

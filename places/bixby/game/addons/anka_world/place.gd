extends RefCounted
## Read mounted place package data under res://places/<id>/ and layer a game's own
## JSON overrides on top without touching any file in the place package.
##
## Merge follows RFC 7396 (JSON Merge Patch): dictionaries merge recursively, a null
## value in the overlay removes the key, and lists or scalar values replace wholesale.
## Neither input is mutated.


static func _valid_id(id: String) -> bool:
	if id.is_empty() or id.length() > 64:
		return false
	for i in id.length():
		var c := id.unicode_at(i)
		var ok := (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or (i > 0 and (c == 95 or c == 45))
		if not ok:
			return false
	return true


static func root(id: String) -> String:
	if not _valid_id(id):
		push_error("place.gd: invalid place id '%s'" % id)
		return ""
	return "res://places/" + id


static func path(id: String, rel: String) -> String:
	var base := root(id)
	if base.is_empty() or rel.is_empty() or rel.begins_with("/") or rel.contains("\\"):
		push_error("place.gd: invalid place path '%s' in '%s'" % [rel, id])
		return ""
	for part in rel.split("/"):
		if part.is_empty() or part == "." or part == "..":
			push_error("place.gd: unsafe place path '%s' in '%s'" % [rel, id])
			return ""
	return base + "/" + rel


static func _copy(value: Variant) -> Variant:
	if value is Dictionary or value is Array:
		return value.duplicate(true)
	return value


static func merge(base: Variant, over: Variant) -> Variant:
	if over is Dictionary and base is Dictionary:
		var out: Dictionary = base.duplicate(true)
		for key in over:
			var patch = over[key]
			if patch == null:
				out.erase(key)
			elif out.has(key) and out[key] is Dictionary and patch is Dictionary:
				out[key] = merge(out[key], patch)
			else:
				out[key] = _copy(patch)
		return out
	return _copy(over)


static func has(id: String) -> bool:
	if not _valid_id(id):
		return false
	return FileAccess.file_exists("res://places/" + id + "/place.package.json")


static func mounted() -> PackedStringArray:
	var out: Array[String] = []
	var dir := DirAccess.open("res://places")
	if dir == null:
		return PackedStringArray()
	for name in dir.get_directories():
		if name.begins_with("."):
			continue
		if has(name):
			out.append(name)
	out.sort()
	return PackedStringArray(out)


static func ref(id: String, value: String) -> String:
	if value.is_empty():
		return ""
	if value.begins_with("res://"):
		return value
	return path(id, value)


static func find(ids: Array, rel: String) -> String:
	var candidates: Array = ids if not ids.is_empty() else Array(mounted())
	for one in candidates:
		var pid := String(one)
		if exists(pid, rel):
			return path(pid, rel)
	return ""


static func exists(id: String, rel: String) -> bool:
	var file := path(id, rel)
	return not file.is_empty() and FileAccess.file_exists(file)


static func resolve(id: String, rel: String, overlay_path: String = "") -> String:
	if not overlay_path.is_empty() and FileAccess.file_exists(overlay_path):
		return overlay_path
	return path(id, rel)


static func read_json(res_path: String) -> Variant:
	if res_path.is_empty() or not FileAccess.file_exists(res_path):
		return null
	var text := FileAccess.get_file_as_string(res_path)
	var parser := JSON.new()
	var err := parser.parse(text)
	if err != OK:
		push_error("place.gd: invalid JSON in '%s' at line %d: %s" % [res_path, parser.get_error_line(), parser.get_error_message()])
		return null
	return parser.data


static func manifest(id: String) -> Dictionary:
	var file := path(id, "place.package.json")
	var data = read_json(file)
	return data if data is Dictionary else {}


static func load_data(id: String, rel: String, overlay_path: String = "") -> Variant:
	var file := path(id, rel)
	if file.is_empty():
		return null
	var base = read_json(file)
	var over = read_json(overlay_path) if not overlay_path.is_empty() else null
	if base == null:
		return _copy(over)
	if over == null:
		return _copy(base)
	return merge(base, over)


static func load_layers(id: String, rel: String, overlays: Array = []) -> Variant:
	var file := path(id, rel)
	if file.is_empty():
		return null
	var cur = read_json(file)
	for over_path in overlays:
		if not (over_path is String) or over_path.is_empty():
			continue
		var over = read_json(over_path)
		if over == null:
			continue
		cur = _copy(over) if cur == null else merge(cur, over)
	return _copy(cur)

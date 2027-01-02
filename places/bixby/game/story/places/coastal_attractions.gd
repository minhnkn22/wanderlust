extends Node3D
## Mounts every registered coastal attraction JSON that belongs to a road stretch.
## Connected through `story/through.gd` `landmarks` on `south`, `big_sur`, `central`, and `north`.

const Attraction := preload("res://story/places/attraction.gd")
const REGISTRY := "res://data/story/attractions/index.json"

static var _entries := []
static var _loaded := false


static func _all_entries() -> Array:
	if _loaded:
		return _entries
	_loaded = true
	if not FileAccess.file_exists(REGISTRY):
		return _entries
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY))
	if parsed is Dictionary and parsed.get("attractions") is Array:
		for path in parsed.attractions:
			var cfg := Attraction.load_config(str(path))
			if not cfg.is_empty():
				_entries.append(cfg)
	return _entries


static func stands_on(part: Node3D) -> bool:
	for cfg in _all_entries():
		if Attraction.matches_part(cfg, part):
			return true
	return false


func setup(part: Node3D) -> bool:
	var any := false
	for cfg in _all_entries():
		if not Attraction.matches_part(cfg, part):
			continue
		var attr := Attraction.new()
		if attr.setup(part, cfg):
			any = true
	# This helper node only dispatches per-attraction children; free itself cleanly.
	queue_free()
	return any


func all() -> void:
	pass

extends RefCounted
## Versioned saves over interface/keep.gd: migrates older saves, salvages partial or
## junk saves without losing valid progress, refuses saves in the middle of a conversation.

const Keep := preload("../interface/keep.gd")

const FORMAT_VERSION := 2

var keep: Keep
var version := FORMAT_VERSION
var last_trouble := ""
var last_migration := {}
var _upgrade_extra: Callable
var _steps := {}
var _legacy_sources: Array[Dictionary] = []


func register_step(to_version: int, fn: Callable) -> void:
	if to_version > 0 and fn.is_valid():
		_steps[to_version] = fn
		if keep != null:
			keep.add_step(to_version, fn)


func register_legacy(source: Dictionary) -> void:
	if not source.is_empty():
		_legacy_sources.append(source.duplicate(true))


func setup(path: String, save_version := FORMAT_VERSION, upgrade_fn := Callable()) -> void:
	version = maxi(1, save_version)
	_upgrade_extra = upgrade_fn
	keep = Keep.new(path, version, _upgrade_tail)
	keep.add_step(2, _step_to_v2)
	for v in _steps:
		keep.add_step(int(v), _steps[v])


static func _step_to_v2(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	if not out.has("journal"): out["_legacy_journal"] = true
	if not out.has("met"): out["met"] = []
	if not out.has("notices"): out["notices"] = []
	if not out.has("extra"): out["extra"] = {}
	return out


func _upgrade_tail(from_version: int, data: Dictionary) -> Variant:
	var out := data.duplicate(true)
	if _upgrade_extra.is_valid():
		var migrated: Variant = _upgrade_extra.call(from_version, out)
		if not migrated is Dictionary:
			return null
		out = migrated
	out["version"] = version
	return out


static func template(default_hour: float, default_player: Dictionary, default_stop: String = "") -> Dictionary:
	return {
		"version": FORMAT_VERSION,
		"line": {},
		"regard": {},
		"schedule": {},
		"journal": {},
		"clock": {"day": 0, "hour": float(default_hour)},
		"clock_text": "",
		"stop_name": default_stop,
		# Keep.read fills missing and mistyped fields. Only yaw is optional.
		"player": {"yaw": default_player.get("yaw", 0.0)},
		"moved": false,
		"finished": false,
		"met": [],
		"notices": [],
		"mechanics": {},
		"extra": {},
	}


static func sanitize(data: Dictionary, hours_per_day: float, default_hour: float, default_player: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	var clk: Variant = out.get("clock")
	if not clk is Dictionary: clk = {}
	var day_raw: Variant = clk.get("day", 0)
	var day := int(day_raw) if (day_raw is int or (day_raw is float and is_finite(day_raw))) else 0
	var hour_raw: Variant = clk.get("hour", default_hour)
	var hour := float(hour_raw) if ((hour_raw is float or hour_raw is int) and is_finite(float(hour_raw))) else float(default_hour)
	out["clock"] = {"day": maxi(0, day), "hour": fposmod(hour, maxf(1.0, hours_per_day))}
	var p: Variant = out.get("player")
	if not p is Dictionary: p = default_player.duplicate(true)
	else:
		p = p.duplicate(true)
		var at: Variant = p.get("at")
		var valid_at: bool = at is Array and at.size() >= 3 and _finite_num(at[0]) and _finite_num(at[1]) and _finite_num(at[2])
		if not valid_at and default_player.has("at"): p["at"] = default_player.at.duplicate()
		if p.has("yaw") and not _finite_num(p.yaw): p["yaw"] = float(default_player.get("yaw", 0.0))
	out["player"] = p
	for dict_key in ["line", "regard", "schedule", "journal", "mechanics", "extra"]:
		if not out.get(dict_key) is Dictionary: out[dict_key] = {}
	for arr_key in ["met", "notices"]:
		var raw_arr: Variant = out.get(arr_key)
		var clean: Array = []
		if raw_arr is Array:
			for item in raw_arr:
				if item is String and item != "": clean.append(item)
		out[arr_key] = clean
	out["moved"] = bool(out.get("moved", false))
	out["finished"] = bool(out.get("finished", false))
	return out


static func valid_vec3(v: Variant) -> bool:
	return v is Array and v.size() == 3 and _finite_num(v[0]) and _finite_num(v[1]) and _finite_num(v[2])


static func _finite_num(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))


func write_slot(slot: String, can_save: bool, make_snapshot: Callable) -> bool:
	last_trouble = ""
	if not can_save:
		last_trouble = "hud.cant_save"
		return false
	var snap: Dictionary = make_snapshot.call()
	snap["version"] = version
	var ok := keep.write(slot, snap)
	if not ok: last_trouble = keep.trouble
	return ok


func read_slot(slot: String, like: Dictionary) -> Dictionary:
	last_trouble = ""
	var data := keep.read(slot, like)
	last_trouble = keep.trouble
	last_migration = keep.last_migration.duplicate(true)
	return data


## Strictly read-only import from registered legacy save sources, brought forward through numbered steps.
func import_legacy(like := {}) -> Dictionary:
	var imported := Keep.import_legacy(_legacy_sources)
	if not imported.get("ok", false):
		return {}
	var data: Dictionary = imported.data
	var from_v := int(data.get("version", 1))
	if from_v > version:
		last_trouble = Keep.NEWER
		return {}
	if keep != null:
		if from_v < version:
			data = keep.migrate(from_v, data)
			last_migration = keep.last_migration.duplicate(true)
			if not bool(last_migration.get("ok", false)):
				return {}
	if not like.is_empty():
		Keep._odd(data, like)
	data["version"] = version
	imported["data"] = data
	return imported

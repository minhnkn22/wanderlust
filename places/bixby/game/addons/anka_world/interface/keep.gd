extends RefCounted
## Saved games that survive a crash, a full disk and the next version of the game.
##
##   var keep := Keep.new("user://my-place", 2, func(from, data): if from < 2: data.coins = 0; return data)
##   var data := keep.read("auto", snapshot())  # {} if there is none
##   keep.write("auto", {"car": car.transform, "hour": clock.hour})
##   func _process(dt): keep.tick(dt, snapshot) # every `every` seconds into "auto"
##   func _notification(what): if what == NOTIFICATION_WM_CLOSE_REQUEST: keep.write("auto", snapshot())
##   for save in keep.all(["auto", "manual"]):      # at the start
##       if go_on(save.data): break
##       keep.aside(save)
##
## A file is written beside the old one, read back, and only then takes its name. The one before stays as .old and is read if the newest is damaged. A save from a
## newer version of the game is never read and never written over.

const MARK := "ATUMKEEP"
# When it was saved, to the millionth of a second. Files have whole seconds.
const WHEN := "keep saved at"
const SHUT := "The last save cannot be opened. It is left as it is, and nothing is saved over it"
const NEWER := "This save belongs to a newer version of the game"

var every := 12.0
## Reads a file from before the game used this: takes its path and gives a Dictionary, or null if it is no such file. What it gives counts as version 0.
var foreign := Callable()
## Numbered migration steps: target_version (int) -> Callable(data: Dictionary) -> Dictionary (or null to refuse).
var steps := {}
## Record of the last migration run on read()/all(): {from, to, applied, ok}.
var last_migration := {}
## Why the last read or write did not do what was asked, for the player to read. Empty if all is well.
var trouble := ""
var _path: String
var _version: int
var _upgrade: Callable
var _since := 0.0
# Slots with something in them that this game has not got to see, and why.
var _shut := {}
static var _last := 0.0


func _init(path: String, version := 1, upgrade := Callable()) -> void:
	_path = path
	_version = version
	_upgrade = upgrade


## Registers a numbered migration step bringing a save into `to_version`.
## Steps run in ascending version order (`from_version < v <= version`) on a deep copy without touching the source file.
func add_step(to_version: int, fn: Callable) -> void:
	if to_version > 0 and fn.is_valid():
		steps[to_version] = fn


## Runs numbered migration steps (then any legacy `upgrade` callback) on a deep copy of `data`.
## Returns the migrated Dictionary, or `{}` with `last_migration.ok == false` if a step refuses/returns non-Dictionary.
func migrate(from_version: int, data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	var applied: Array[int] = []
	if from_version < _version:
		var versions: Array[int] = []
		for k in steps:
			var v := int(k)
			if v > from_version and v <= _version:
				versions.append(v)
		versions.sort()
		for v in versions:
			var fn: Callable = steps[v]
			var next: Variant = fn.call(out) if fn.is_valid() else null
			if not next is Dictionary:
				last_migration = {"from": from_version, "to": _version, "applied": applied, "ok": false}
				return {}
			out = {}.merged(next)
			applied.append(v)
		if _upgrade.is_valid():
			var up: Variant = _upgrade.call(from_version, out)
			if not up is Dictionary:
				last_migration = {"from": from_version, "to": _version, "applied": applied, "ok": false}
				return {}
			out = {}.merged(up)
	last_migration = {"from": from_version, "to": _version, "applied": applied, "ok": true}
	return out


func file(slot: String) -> String: return "%s.%s" % [_path, slot]


func write(slot: String, data: Dictionary) -> bool:
	trouble = ""
	var path := file(slot)
	# Nothing is put in the place of what this game could not read, not even once it could: whoever plays began without it. Read it first.
	if _shut.has(slot): return _fail(_shut[slot])
	for name in [path, path + ".old"]:
		var there := _look(name)
		if there.get("locked", false): return _bar(slot, SHUT)
		if there.get("version", 0) > _version: return _bar(slot, NEWER)
	_last = maxf(Time.get_unix_time_from_system(), _last + 1e-5)
	var whole := {}.merged(data)
	whole[WHEN] = _last
	var body := var_to_bytes(whole)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var out := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not out: return _fail()
	out.store_buffer(MARK.to_ascii_buffer())
	out.store_32(_version)
	out.store_buffer(_sum(body))
	out.store_buffer(body)
	out.flush()
	var fine := out.get_error() == OK
	out.close()
	if not fine or _look(path + ".tmp").get("data") == null: return _fail()
	# A damaged one is no reserve, but somebody may still get something out of it.
	if FileAccess.file_exists(path) and DirAccess.rename_absolute(path, path + (".old" if _look(path).get("data") != null else ".damaged")) != OK: return _fail()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK or _fail()


## The game cannot use what it has read, such as a place that is not there today. Nothing is saved over it until somebody reads it again.
func refuse(slot: String, why: String) -> void: _bar(slot, why)


func _bar(slot: String, why: String) -> bool:
	_shut[slot] = why
	return _fail(why)


func _fail(why := "Could not save") -> bool:
	trouble = why
	return false


## What was saved, or {}. `like` is what the game would save now: whatever the file lacks, or has as something else, is taken from there, so that a game which
## has learned to keep more still reads its old saves. What the file has besides is kept.
func read(slot: String, like := {}) -> Dictionary:
	trouble = ""
	_shut.erase(slot)
	var path := file(slot)
	for name in [path, path + ".old"]:
		var found := _look(name)
		if found.get("version", 0) > _version:
			_bar(slot, NEWER)
			return {}
		if found.get("data") == null:
			if found.get("locked", false): _bar(slot, SHUT)
			elif FileAccess.file_exists(name) and name == path:
				trouble = "The last save was damaged"
				DirAccess.copy_absolute(name, path + ".damaged")
			continue
		# Without the types that a typed one insists on.
		var data := {}.merged(found.data)
		last_migration = {"from": found.version, "to": _version, "applied": [], "ok": true}
		if found.version < _version and (not steps.is_empty() or _upgrade.is_valid()):
			data = migrate(found.version, data)
			if not bool(last_migration.get("ok", false)):
				_bar(slot, SHUT)
				return {}
		if _odd(data, like):
			trouble = "Part of the last save could not be read"
			DirAccess.copy_absolute(name, path + ".damaged")
		return data
	return {}


# Completes `data`, and says whether anything in it was of the wrong kind.
static func _odd(data: Dictionary, like: Dictionary) -> bool:
	var odd := false
	for key in like:
		if not data.has(key): data[key] = like[key]
		elif like[key] is Dictionary and data[key] is Dictionary:
			data[key] = {}.merged(data[key])
			odd = _odd(data[key], like[key]) or odd
		elif not _same_kind(data[key], like[key]):
			data[key] = like[key]
			odd = true
	return odd


static func _same_kind(a, b) -> bool:
	if a is int and b is float: return true
	if typeof(a) != typeof(b): return false
	if a is float: return is_finite(a)
	return a.is_finite() if a is Vector2 or a is Vector3 or a is Transform3D or a is Basis or a is Quaternion else true


## All that can be read in these slots, [{"slot", "data", "file", "when"}, ...], the newest first, whether it is a slot's last one or the one before. For a game that finds out only when it tries
## whether a place is still there, and goes on with the first that will do. A failed migration of the current save bars overwriting it, just as in read().
func all(slots: Array) -> Array:
	var out := []
	for slot in slots:
		var read_current := false
		for more in ["", ".old"]:
			var found := _look(file(slot) + more)
			if found.get("version", 0) > _version or found.get("data") == null: continue
			var data := {}.merged(found.data)
			if found.version < _version and (not steps.is_empty() or _upgrade.is_valid()):
				data = migrate(found.version, data)
				if not bool(last_migration.get("ok", false)):
					if not read_current: _shut[slot] = SHUT
					continue
			read_current = true
			# Two files of one second from before the time was written down: the slot's last one is the newer.
			out.append({"slot": slot, "file": file(slot) + more, "when": found.when - (0.5 if more else 0.0) * float(found.when == floorf(found.when)),
				"version": found.version, "data": data})
	out.sort_custom(func(a, b): return a.when > b.when)
	return out


## One of `all` that the game cannot go on with, such as a trip to a place that is not there today. A copy of it stays under a name of its own, `auto.1a2b3c4d.aside`, and saving goes on.
func aside(save: Dictionary) -> bool:
	var to := "%s.%s.aside" % [file(save.slot), FileAccess.get_sha256(save.file).left(8)]
	var ok := FileAccess.file_exists(to) or DirAccess.copy_absolute(save.file, to) == OK
	if ok:
		_shut.erase(save.slot)
		trouble = ""
	return ok


func has(slot: String) -> bool:
	return FileAccess.file_exists(file(slot)) or FileAccess.file_exists(file(slot) + ".old")


## Every frame. `make` is only called when it is time. False if a save was due and failed.
func tick(dt: float, make: Callable, slot := "auto") -> bool:
	_since += dt
	if _since < every: return true
	_since = 0.0
	return write(slot, make.call())


static func _sum(body: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	if not body.is_empty(): hash.update(body)
	return hash.finish()


## A file that Godot's own store_var wrote, for `foreign`. How long it is stands at its head, so half of one is known without a word from the engine.
static func stored_var(path: String) -> Variant:
	var from := FileAccess.open(path, FileAccess.READ)
	if from == null or from.get_length() <= 4 or from.get_32() != from.get_length() - 4: return null
	from.seek(0)
	return from.get_var(false)


## Strictly read-only import from legacy save prefixes without modifying or creating any file beside them.
## `sources`: Array of `{id, path, version?, slots?, foreign?, match?: Callable(data) -> bool, convert: Callable(data) -> Dictionary}`.
## Returns `{ok: true, source, file, when, data}` for the newest matching save, or `{}` when none matches.
static func import_legacy(sources: Array) -> Dictionary:
	var newest := {}
	for raw in sources:
		if not raw is Dictionary:
			continue
		var spath := str(raw.get("path", ""))
		var convert: Callable = raw.get("convert", Callable())
		if spath == "" or not convert.is_valid():
			continue
		var reader := new(spath, int(raw.get("version", 1)))
		var foreign_cb: Callable = raw.get("foreign", Callable())
		if foreign_cb.is_valid():
			reader.foreign = foreign_cb
		var slots: Array = raw.get("slots", ["auto", "manual"])
		var match_cb: Callable = raw.get("match", Callable())
		for row in reader.all(slots):
			if not newest.is_empty() and row.when <= newest.when: break
			if not row.get("data") is Dictionary:
				continue
			if match_cb.is_valid() and not bool(match_cb.call(row.data)):
				continue
			var converted: Variant = convert.call(row.data.duplicate(true))
			if converted is Dictionary and not converted.is_empty():
				newest = {
					"ok": true,
					"source": str(raw.get("id", spath)),
					"file": str(row.file),
					"when": float(row.when),
					"data": converted,
				}
				break
	return newest


# { version, data }, where data is null if the file is no whole save, or { locked } if it cannot be opened.
func _look(path: String) -> Dictionary:
	var from := FileAccess.open(path, FileAccess.READ)
	if not from: return {"locked": true} if FileAccess.file_exists(path) else {}
	if from.get_length() < MARK.length() + 36 or from.get_buffer(MARK.length()).get_string_from_ascii() != MARK:
		from.close()
		var before: Variant = foreign.call(path) if foreign.is_valid() else null
		return {"version": 0, "data": before, "when": float(FileAccess.get_modified_time(path))} if before is Dictionary else {}
	var out := {"version": from.get_32(), "data": null}
	var sum := from.get_buffer(32)
	var body := from.get_buffer(from.get_length() - from.get_position())
	if sum != _sum(body): return out
	# Never objects: a save is somebody else's file.
	var data = bytes_to_var(body)
	if data is Dictionary:
		var when: Variant = data.get(WHEN)
		out.when = when if when is float and is_finite(when) else float(FileAccess.get_modified_time(path))
		# Whatever is saved from now on is newer, even if the clock was wrong that day.
		_last = maxf(_last, out.when)
		data.erase(WHEN)
		out.data = data
	return out

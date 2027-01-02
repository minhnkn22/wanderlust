extends RefCounted
## Immutable after loading (except via explicit add_file/add_data/use_style).
## Share one per stance. Extension books get first choice.

const FORMS := "res://addons/anka_world/fighting/forms/"
const SHUFFLE := [
	[0.0, {}],
	[0.115, {"lf": Vector3(0.13, 0.15, 0.31), "hip": Vector3(0, -0.11, 0.01)}],
	[0.23, {"hip": Vector3(0, -0.08, 0.02)}],
	[0.345, {"rf": Vector3(-0.19, 0.15, -0.19), "hip": Vector3(0, -0.11, 0.01)}],
	[0.46, {}],
]

var moves := {}
var hits := {}
var contact := {}
var blend_s := {}
var steps := {}
var props := {}
var sources := {}
var from := {}
var rules := []
var style_rules := {}
var prop_rules := {}
var mirrored: bool
var _file_rules := {}
var _base_rules := []


func _init(southpaw := false, extra_files := []):
	mirrored = southpaw
	var files := DirAccess.get_files_at(FORMS)
	files.sort()
	for file in files:
		if not file.ends_with(".json"): continue
		add_file(FORMS + file)
	for path in extra_files:
		add_file(str(path))
	_rebuild_tables()
	ensure_shuffles()


func add_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		push_error("Missing fighting book " + path)
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	var book_name := path.get_file().get_basename()
	return add_data(data, book_name)


func add_data(data, book_name := "custom") -> bool:
	if not data is Dictionary or not data.has_all(["moves", "hits", "contact", "rules"]):
		push_error("Invalid fighting book " + book_name)
		return false
	if data.has("sources"):
		sources[book_name] = data.sources
	for id in data.moves:
		var move: Array = data.moves[id].duplicate(true)
		for i in range(2, move.size()):
			var pose: Dictionary = move[i][1]
			for key in pose:
				var v = pose[key]
				if v is Array and v.size() >= 3:
					pose[key] = Vector3(float(v[0]), float(v[1]), float(v[2]))
		if moves.has(id):
			push_error("Duplicate fighting clip " + id)
			continue
		moves[id] = move
	for id in data.hits:
		var hit: Dictionary = data.hits[id].duplicate(true)
		if mirrored and hit.has("feel") and hit.feel is Array and hit.feel.size() >= 3:
			var limb: String = hit.feel[2]
			hit.feel[2] = ("R" if limb.begins_with("L") else "L") + limb.substr(1)
		hits[id] = hit
		from[id] = book_name
	contact.merge(data.contact, true)
	blend_s.merge(data.get("blend_s", {}), true)
	steps.merge(data.get("steps", {}), true)
	props.merge(data.get("props", {}), true)
	var file_rows: Array = data.rules.duplicate(true)
	_file_rules[book_name] = file_rows
	var opt_in: bool = bool(data.get("opt_in", false)) or data.has("style")
	if not opt_in:
		_base_rules = file_rows + _base_rules
		rules = _base_rules.duplicate(true)
	if data.has("style"):
		style_rules[str(data.style)] = file_rows
	_validate_new(data)
	_rebuild_tables()
	return true


func _validate_new(data: Dictionary) -> void:
	for rule in data.rules:
		var sequence: Array = rule.use if rule.use is Array else [rule.use]
		for id in sequence:
			if not hits.has(id): push_error("Unknown fighting hit " + str(id))
	for id in data.hits:
		var hit: Dictionary = hits[id]
		if not moves.has(id) or not contact.has(id) or not moves.has(hit.receive) or float(hit.next) < float(contact[id]):
			push_error("Incomplete fighting hit " + str(id))


func _rebuild_tables() -> void:
	var box_rows: Array = _file_rules.get("boxing", [])
	var mt_rows: Array = _file_rules.get("muay_thai", [])
	var holds: Array = mt_rows.filter(func(row): return row.when.get("clip") == "grab" or row.when.get("answer") == "clinch")
	if not box_rows.is_empty():
		style_rules["boxing"] = holds + box_rows
	if not mt_rows.is_empty():
		style_rules["muay_thai"] = mt_rows + box_rows
	if _file_rules.has("wing_chun"):
		style_rules["wing_chun"] = holds + _file_rules["wing_chun"] + mt_rows + box_rows
	prop_rules.clear()
	for rows in _file_rules.values():
		for row in rows:
			if not row.when.has("prop"): continue
			var kind := str(row.when.prop)
			if not prop_rules.has(kind): prop_rules[kind] = []
			var when: Dictionary = row.when.duplicate()
			when.erase("prop")
			prop_rules[kind].append({"when": when, "use": row.use})


## Adds looping guard-shuffle clips (`<guard>_walk`) for every known guard pose.
func ensure_shuffles() -> void:
	var guards := ["fists", "wc_guard"]
	for row in props.values():
		if row is Dictionary and row.has("guard"):
			guards.append(str(row.guard))
	for guard: String in guards:
		var walk_id: String = guard + "_walk"
		if moves.has(walk_id) or not moves.has(guard): continue
		var stands: Dictionary = moves[guard][2][1]
		var out: Array = [0.46, true]
		for key in SHUFFLE:
			var pose := stands.merged({"lf": Vector3(0.13, 0.1, 0.25), "rf": Vector3(-0.19, 0.1, -0.25), "hip": Vector3(0, -0.09, 0)}, true)
			pose.merge(key[1], true)
			out.append([key[0], pose])
		moves[walk_id] = out


## Ordered selection rules for a fighting style or held prop kind.
func rules_for(style := "muay_thai", prop_kind := "") -> Array:
	if prop_kind != "" and prop_rules.has(prop_kind):
		return prop_rules[prop_kind]
	return style_rules.get(style, _base_rules)


## Switches the active rules table to `style` (or `prop_kind` when held).
func use_style(style := "muay_thai", prop_kind := "") -> void:
	rules = rules_for(style, prop_kind).duplicate(true)


## Which way a held prop points at `t` seconds of a move, in +Z model space. Zero if unspecified.
static func tip(move: Array, t: float, mirror := false) -> Vector3:
	if move.size() < 3 or not (move[2][1] is Dictionary) or not move[2][1].has("tip"):
		return Vector3.ZERO
	var i := 2
	while i < move.size() - 2 and t > float(move[i + 1][0]):
		i += 1
	var a: Vector3 = (move[i][1].tip as Vector3).normalized()
	var b: Vector3 = (move[i + 1][1].tip as Vector3).normalized()
	var span := maxf(float(move[i + 1][0]) - float(move[i][0]), 1e-5)
	var u := clampf((t - float(move[i][0])) / span, 0.0, 1.0)
	var dir := a.slerp(b, u).normalized() if a.dot(b) > -0.999 else a
	if mirror: dir.x = -dir.x
	return dir


func choose(context: Dictionary, knows: Callable) -> Array:
	for rule in rules:
		if _matches(rule.when, context, knows):
			return rule.use.duplicate() if rule.use is Array else [rule.use]
	return []


func _matches(when: Dictionary, context: Dictionary, knows: Callable) -> bool:
	for key in when:
		var want = when[key]
		var have = context.get(key)
		match key:
			"knows":
				if not knows.call(want): return false
			"keys":
				if not have.ends_with(want): return false
			"history":
				if have.slice(-want.size()) != want: return false
			"distance", "across":
				if have < want[0] or have > want[1]: return false
			_:
				if have != want: return false
	return true

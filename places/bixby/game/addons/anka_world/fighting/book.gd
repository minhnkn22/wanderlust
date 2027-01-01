extends RefCounted
## Immutable after loading. Share one per stance. Extension books get first choice.

const FORMS := "res://addons/anka_world/fighting/forms/"
var moves := {}
var hits := {}
var contact := {}
var blend_s := {}
var rules := []
var mirrored: bool


func _init(southpaw := false):
	mirrored = southpaw
	var files := DirAccess.get_files_at(FORMS)
	files.sort()
	for file in files:
		if not file.ends_with(".json"): continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(FORMS + file))
		if not data is Dictionary or not data.has_all(["moves", "hits", "contact", "rules"]):
			push_error("Invalid fighting book " + file)
			continue
		for id in data.moves:
			var move: Array = data.moves[id]
			for i in range(2, move.size()):
				var pose: Dictionary = move[i][1]
				for key in pose:
					var v = pose[key]
					if v is Array: pose[key] = Vector3(v[0], v[1], v[2])
			if moves.has(id):
				push_error("Duplicate fighting clip " + id)
				continue
			moves[id] = move
		hits.merge(data.hits)
		contact.merge(data.contact)
		blend_s.merge(data.get("blend_s", {}))
		rules = data.rules + rules
	for rule in rules:
		var sequence: Array = rule.use if rule.use is Array else [rule.use]
		for id in sequence:
			if not hits.has(id): push_error("Unknown fighting hit " + id)
	for id in hits:
		var hit: Dictionary = hits[id]
		if not moves.has(id) or not contact.has(id) or not moves.has(hit.receive) or hit.next < contact[id]:
			push_error("Incomplete fighting hit " + id)
		if mirrored:
			var limb: String = hit.feel[2]
			hit.feel[2] = ("R" if limb.begins_with("L") else "L") + limb.substr(1)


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

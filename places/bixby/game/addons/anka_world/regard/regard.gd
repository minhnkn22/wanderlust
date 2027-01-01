extends RefCounted
## One relationship. Only the caller's state needs to travel with the save.
var _rules: Dictionary
var _state: Dictionary


func _init(rules: Dictionary, state: Dictionary) -> void:
	_rules = rules
	_state = state


func move(by: int) -> void:
	_state.bond = clampi(int(_state.get("bond", 0)) + by, int(_rules.min), int(_rules.max))


func chapter() -> int:
	return int(_state.get("chapter", 0))


func bond() -> int:
	var raw := int(_state.get("bond", 0))
	var caps: Array = _rules.get("caps", [])
	return mini(raw, int(caps[chapter()])) if chapter() < caps.size() else raw


## Progress counts distinct milestones reached, never repeat completions.
func _ready(last: Dictionary, day: int, progress: int, days: int, advance: bool) -> bool:
	if last.is_empty(): return true
	if day - int(last.day) < maxi(days, int(advance)): return false
	return not advance or progress > int(last.progress)


func visit(event: String, day: int, progress: int) -> bool:
	var path: Array = _rules.get("chapters", [])
	var index := chapter()
	if index >= path.size() or event != path[index] or bond() < 0: return false
	if not _ready(_state.get("visit", {}), day, progress, 1, true): return false
	_state.chapter = index + 1
	_state.visit = {"day": day, "progress": progress}
	return true


## Check inventory before offering a gift. Spend it only on a nonempty result.
func act(action: String, day: int, progress: int, item := "") -> Dictionary:
	if not _rules.actions.has(action): return {}
	var row: Dictionary = _rules.actions[action]
	var before := bond()
	if before < row.get("from", _rules.min) or before > row.get("through", _rules.max): return {}
	if chapter() < row.get("chapter", 0): return {}
	var group: String = row.get("group", action)
	var last: Dictionary = _state.get("actions", {}).get(group, {})
	if not _ready(last, day, progress, int(row.get("days", 0)), row.get("progress", false)): return {}
	var gain := int(row.get("gain", 0))
	if row.has("items"):
		if not row.items.has(item): return {}
		gain = int(row.items[item])
	var tier := ""
	for step: Array in row.get("tiers", []):
		if before >= step[0]: tier = step[1]
	move(gain)
	_state.get_or_add("actions", {})[group] = {"day": day, "progress": progress}
	return {"bond": bond(), "tier": tier}

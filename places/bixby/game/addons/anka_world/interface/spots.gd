extends RefCounted
## What can be done where the player stands: one key, one label, one thing at a time. Errands, shops, seats and people all offer theirs here.
##
##   spots.offer("errand.bag", at, 1.8, "prompt.take_bag", _take_bag)
##   spots.offer("bench.sit", node, 2.2, "prompt.sit", _sit, {"who": "Host"})    # a node is followed
##   spots.drop("errand.bag")        spots.clear("errand.")

const FLAT := Vector3(1, 0, 1)
var rows := {}


## `more.car` is "only" for what is done from the seat, or "also". Otherwise the player has to be on foot. `more.first` puts it before others in reach.
## `more.action` names the key row id for prompts (optional, e.g. "use" or "enter").
func offer(id: String, at, radius: float, label, does: Callable, vars := {}, more := {}) -> void:
	rows[id] = {"id": id, "at": at, "radius": radius, "label": label, "does": does, "vars": vars, "car": more.get("car", "no"), "first": more.get("first", false), "action": more.get("action", "")}


func drop(id: String) -> void: rows.erase(id)


func clear(prefix := "") -> void:
	for id in rows.keys(): if prefix == "" or id.begins_with(prefix): rows.erase(id)


func near(at: Vector3, seated := false) -> Dictionary:
	var best := {}
	var least := INF
	for id in rows.keys():
		var row: Dictionary = rows[id]
		if not row.does.is_valid() or (not row.at is Vector3 and not is_instance_valid(row.at)):
			rows.erase(id)
			continue
		if row.car == "no" and seated or row.car == "only" and not seated: continue
		var there: Vector3 = row.at if row.at is Vector3 else row.at.global_position
		var gap := ((there - at) * FLAT).length()
		if gap > row.radius: continue
		if row.first: gap -= 100.0
		if gap < least:
			least = gap
			best = row
	return best


## Does what is nearest. False if there is nothing.
func use(at: Vector3, seated := false) -> bool:
	var row := near(at, seated)
	if not row: return false
	row.does.call()
	return true


## What to show for the nearest spot, merged with `cap` resolved through `cap_of` (such as `keys.cap`).
## Empty when nothing is in reach.
func hint(at: Vector3, seated := false, cap_of := Callable(), action := "use") -> Dictionary:
	var row := near(at, seated)
	if row.is_empty(): return {}
	var act: String = str(row.get("action", ""))
	if act.is_empty(): act = action
	var key_cap: String = str(cap_of.call(act)) if cap_of.is_valid() and not act.is_empty() else ""
	return row.merged({"cap": key_cap})

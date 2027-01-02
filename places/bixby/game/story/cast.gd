extends RefCounted
## People whose faces bear being looked at from an arm's length (people/performer.gd of Atum World), for whoever owns their packs.
##
##   Cast.tend(later, places, face)      now and then: brings those whom a place asks for in close_ups(), part -> what to do with them when they are here
##   Cast.dress_up(you, face, colours)   the same for the one who travels
##
## Their packs are private and never lie in this repository: places/bixby/CAST.md says where they come from, how they get into a build of one's own, and what
## must never be committed. Without them nothing here does anything, and the people of the repository stand where they always stood.
## data/cast.json says which number plays which part and what they wear. It holds no name and nothing that describes anybody.

const SHEET := "res://data/cast.json"
## Where a build of one's own brings them along, and the word by which it says that it does. A checkout finds them by WANDERLUST_CAST.
const INSIDE := "res://data/cast"
const WORD := "packs.json"
const PERFORMER := "res://addons/anka_world/people/performer.gd"
const FIGURE := "res://addons/anka_world/people/player_close.gd"
const Player := preload("res://addons/anka_world/people/player.gd")
const Later := preload("res://addons/anka_world/onward/later.gd")

static var _sheet := {}
static var _taken := ""
# An engine from before performer.gd has neither.
static var _performer: GDScript = load(PERFORMER) if ResourceLoader.exists(PERFORMER) else null
static var _figure: GDScript = load(FIGURE) if ResourceLoader.exists(FIGURE) else null


static func folder() -> String:
	var own := OS.get_environment("WANDERLUST_CAST")
	return own if own != "" else INSIDE


## Whether this game has packs at all.
static func here() -> bool: return _performer != null and (OS.get_environment("WANDERLUST_CAST") != "" or FileAccess.file_exists(INSIDE.path_join(WORD)))


static func sheet() -> Dictionary:
	if _sheet.is_empty():
		var read = JSON.parse_string(FileAccess.get_file_as_string(SHEET))
		if read is Dictionary: _sheet = read
	return _sheet


static func plan(part: String) -> Dictionary: return sheet().get("parts", {}).get(part, {})


## The faces that somebody who travels as `who` may have, in their order. None without packs.
static func faces(who := "") -> Array: return sheet().get("travellers", []).filter(func(one): return who == "" or one.of == who) if here() else []


static func face(id: String) -> Dictionary:
	for one: Dictionary in sheet().get("travellers", []): if one.who == id: return one
	return {}


static func figure() -> Player: return _figure.new() if _figure else Player.new()


## Whose face the one who travels has now, or "".
static func worn(you: Node) -> String: return str(you.close.get_meta(&"who", "")) if you and you.get("close") != null else ""


## Brings all that `plan` needs and then calls `then`, a frame or some minutes later. Never, if there are no packs.
static func bring(later: Node, plan_: Dictionary, then: Callable, away := 30.0) -> void:
	if plan_.is_empty() or not here(): return
	var wanted: Dictionary = _performer.folders(folder(), plan_)
	var left := [wanted.size()]
	for at: String in wanted:
		later.bring(at, func() -> void:
			left[0] -= 1
			if left[0] == 0: _line(later).read(_performer, folder(), plan_, then), away, wanted[at])


static func _line(later: Node) -> Line:
	var line := later.get_node_or_null(^"Cast") as Line
	if line == null:
		line = Line.new()
		line.name = "Cast"
		later.add_child(line)
	return line


## Who is being read, one after the other: each is a third of a second for a browser, spread over as many frames as there are files. It goes with the game.
class Line:
	extends Node
	var waiting: Array[Dictionary] = []

	func read(performer: GDScript, from: String, plan_: Dictionary, then: Callable) -> void:
		waiting.append({"plan": plan_, "then": then})
		if waiting.size() > 1: return
		while not waiting.is_empty():
			var next: Dictionary = waiting[0]
			if next.then.is_valid() and performer.there(from, next.plan):
				var held: Array = await performer.prepare(from, next.plan)
				if next.then.is_valid(): next.then.call()
				held.clear()
			waiting.pop_front()


## Places may have a method close_ups(): {part of data/cast.json: what to call with the performer when they are here}. The place then puts them where the other stood.
## Who travels with the face `taken` does not meet themselves there.
static func tend(later: Node, places: Array, taken := "") -> void:
	_taken = taken
	if not here(): return
	for place in places:
		if not is_instance_valid(place) or not place.has_method("close_ups") or place.has_meta(&"close_ups"): continue
		place.set_meta(&"close_ups", true)
		var wanted: Dictionary = place.close_ups()
		for part: String in wanted:
			var whom: Callable = wanted[part]
			bring(later, plan(part), _enter.bind(part, whom))


static func _enter(part: String, whom: Callable) -> void:
	if not whom.is_valid() or plan(part).get("who", "") == _taken: return
	var one: Node3D = _performer.new()
	one.name = part.to_pascal_case()
	if one.open(folder(), plan(part), hash(part)): whom.call(one)
	else: one.free()


## Gives the one who travels a face, if it is here, and colours: part -> Color, as traveller.gd has them. Hair and skin that are missing are their own.
static func dress_up(you: Player, id: String, colours: Dictionary) -> bool:
	if _figure == null or not you is Player or not you.has_method("become"): return false
	var one := face(id)
	if one.is_empty() or not here():
		you.be_plain()
		return false
	if worn(you) != id:
		if not you.become(folder(), one): return false
		you.close.set_meta(&"who", id)
	var on := {}
	for slot: String in one.get("dyes", {}): on[slot] = Color(one.dyes[slot])
	for pair: Array in [["top", "top"], ["bottoms", "legs"], ["shoes", "shoes"]]:
		if colours.has(pair[0]): on[pair[1]] = colours[pair[0]]
	you.close.dye(on)
	you.close.hair_as(colours.get("hair"))
	you.close.tint(colours.get("skin"))
	return true

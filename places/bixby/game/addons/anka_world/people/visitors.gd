extends Node3D
## People who stand about at places of their own: at a lookout, before a shop, two who talk. All of them solid.
##
##   visitors.set_down(rows, "res://assets/people/lookout", town.footing)
##       rows: [{"at": [x, z], "yaw": 0 looks north, "who": folder in the shelf, "habits": {"look": 2, "picture": 1}}, ...]
##   visitors.step(delta, eye)                        # every drawn frame
##
## Measure where people stand, or say that you chose it. standing.gd says what one of them can do.

const Standing := preload("standing.gd")
## Metres from which on nobody is drawn, and up to which each moves in every frame. Further off a third of that is enough.
const FAR := 260.0
const NEAR := 30.0

var people: Array[Standing] = []
## Whether they are here at all. Gone, nobody is drawn, moves or stands in the way. They come back to where they were.
var here := true: set = _come
var _footing
var _solid := []
var _late := PackedFloat32Array()
var _turn := 0
var _batch := 0
## The usual one-draw people are there even while more costly ones arrive.
var loading := false
## Only those requested by a row's "like", indexed by the same key as their block.
var _close := {}
var _wanted := {}
var _book
## Start dressing people before the eye reaches them. Keep the current group warm on a short detour.
const PREPARE := 85.0
const FORGET := 120.0


class Close:
	var actor: Node3D
	var figure: Node3D
	var plain: Mesh

	func show(one: Standing, detailed: bool) -> void:
		if not is_instance_valid(actor):
			one.mesh = plain
			return
		if actor.visible == detailed: return
		one.mesh = null if detailed else plain
		actor.visible = detailed
		actor.process_mode = Node.PROCESS_MODE_INHERIT if detailed else Node.PROCESS_MODE_DISABLED
		if detailed: figure.snap()

var _arrival := 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: _lift()


func _come(there: bool) -> void:
	if there == here: return
	here = there
	visible = there
	if there:
		for i in people.size(): _block(i)
	else:
		for i in people.size():
			if is_instance_valid(people[i]) and _close.has(_solid[i]): _close[_solid[i]].show(people[i], false)
		if is_instance_valid(_footing):
			for name in _solid: _footing.blocks.erase(name)


## One of them goes, or comes back to where they were: somebody who sat where the player sits now.
func send(one: Standing, there: bool) -> void:
	var i := people.find(one)
	if i < 0: return
	one.visible = there
	if not there and _close.has(_solid[i]): _close[_solid[i]].show(one, false)
	if here and there: _block(i)
	elif is_instance_valid(_footing): _footing.blocks.erase(_solid[i])


func _block(i: int) -> void:
	if is_instance_valid(_footing) and is_instance_valid(people[i]) and people[i].visible:
		_footing.blocks[_solid[i]] = {"at": people[i].position + Vector3.UP * 0.9, "size": Vector3(0.5, 1.8, 0.4), "rotation": people[i].rotation.y}


# Whoever is not there any more stops nobody.
func _lift() -> void:
	if is_instance_valid(_footing):
		for name in _solid: _footing.blocks.erase(name)
	_solid.clear()


## On the ground of `footing`, which knows them from then on as blocks. Somebody whose folder is not there is left out, and so is who would stand on no ground.
## With a People library, rows naming a "like" get an animated close view. Use only for a handful of people.
func set_down(rows: Array, shelf: String, footing, library = null, gently := false) -> void:
	# Older callers use the fourth argument for incremental loading.
	if library is bool:
		gently = library
		library = null
	_batch += 1
	if not _close.is_empty() and not loading: _book.forget()
	loading = false
	_close.clear()
	_wanted.clear()
	_book = library
	_arrival += 1
	var arrival := _arrival
	_lift()
	_footing = footing
	if transform != Transform3D.IDENTITY: push_warning("Visitors stand in the footing's own frame. Move the parent of both, or they are drawn beside their blocks")
	for one in people:
		if is_instance_valid(one):
			one.hide()
			one.queue_free()
	people.clear()
	_late.clear()
	var since := Time.get_ticks_msec()
	for i in rows.size():
		if gently and i > 0 and Time.get_ticks_msec() - since >= 10:
			await get_tree().process_frame
			if arrival != _arrival or not is_inside_tree() or not is_instance_valid(footing): return
			since = Time.get_ticks_msec()
		var row: Dictionary = rows[i]
		var folder: String = shelf.path_join(row.who)
		var high: float = footing.floor_height_at(Vector3(row.at[0], row.get("y", 1e4), row.at[1]))
		if is_nan(high):
			push_warning("No ground under visitor %d" % i)
			continue
		var one := Standing.new()
		add_child(one)
		one.habits = row.get("habits", {})
		if not one.open(folder, hash([i, row.at])):
			one.free()
			continue
		one.transform = Transform3D(Basis(Vector3.UP, row.yaw), Vector3(row.at[0], high, row.at[1]))
		one.visibility_range_end = FAR
		people.append(one)
		_late.append(0.0)
		_solid.append("visitor %d.%d" % [get_instance_id(), i])
		if here: _block(people.size() - 1)
		if library and row.has("like") and library.offers(row.like):
			_wanted[_solid.back()] = {"look": {"like": row.like, "seed": hash([i, row.at])}, "group": row.get("group", "idle")}
	_late.resize(people.size())
	_late.fill(0.0)


# Only one load at a time. A late result must never appear on a new visitor with the same index.
func _dress(one: Standing, key: String, library, batch: int) -> void:
	var wanted: Dictionary = _wanted[key]
	loading = true
	await library.prepare(wanted.look)
	var spawned: bool = library.has_method("spawn")
	var actor = library.spawn(wanted.look) if spawned else library.person(wanted.look)
	if batch != _batch:
		if actor: actor.free()
		if library != _book or (_close.is_empty() and not loading): library.forget()
		return
	loading = false
	if actor == null or not is_instance_valid(one) or one.is_queued_for_deletion():
		if actor: actor.free()
		_wanted.erase(key)
		if _close.is_empty(): library.forget()
		return
	var detail := Close.new()
	detail.plain = one.mesh
	detail.actor = actor
	detail.figure = actor.figure if spawned else actor
	_close[key] = detail
	# Old libraries hand back the +Z figure itself.
	if not spawned:
		actor.rotation.y = PI
		actor.walks = false
	detail.figure.floor_at = _ground.bind(one.position.y)
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	actor.visible = false
	one.add_child(actor)
	detail.figure.mingle(wanted.group, "Listen" if wanted.group == "talk" else "Idle")


# Feet can land on different heights. By a ledge or a missing ground tile use the centre's height.
func _ground(world: Vector3, base: float) -> float:
	var local := to_local(world)
	var y: float = _footing.floor_height_at(local) if is_instance_valid(_footing) else NAN
	local.y = y if is_finite(y) and absf(y - base) < 0.25 else base
	return to_global(local).y


## `eye` in this node's own frame.
func step(dt: float, eye: Vector3) -> void:
	tidy()
	if not here: return
	_turn += 1
	var next := -1
	var nearest := PREPARE
	var had_people := not _close.is_empty()
	for i in people.size():
		_late[i] += dt
		var away := people[i].position.distance_to(eye)
		if _close.has(_solid[i]):
			var detail: Close = _close[_solid[i]]
			if away > FORGET:
				detail.show(people[i], false)
				if is_instance_valid(detail.actor): detail.actor.queue_free()
				_close.erase(_solid[i])
			# Hysteresis keeps a moving eye at the changeover from flashing between two people.
			if away <= FORGET: detail.show(people[i], people[i].visible and away < (NEAR * 1.2 if people[i].mesh == null else NEAR))
			if people[i].mesh == null:
				_late[i] = 0.0
				continue
		elif not loading and away < nearest and people[i].visible and _wanted.has(_solid[i]):
			nearest = away
			next = i
		if away > NEAR and (_turn + i) % (3 if away < FAR else 30): continue
		people[i].step(_late[i])
		_late[i] = 0.0
	if had_people and _close.is_empty() and not loading: _book.forget()
	if next >= 0: _dress(people[next], _solid[next], _book, _batch)


## Whoever was freed by somebody else stops nobody either. step() does this.
func tidy() -> void:
	var had_people := not _close.is_empty()
	for i in range(people.size() - 1, -1, -1):
		if is_instance_valid(people[i]): continue
		if is_instance_valid(_footing): _footing.blocks.erase(_solid[i])
		_close.erase(_solid[i])
		_wanted.erase(_solid[i])
		for list in [people, _solid]: list.remove_at(i)
		_late.remove_at(i)
	if had_people and _close.is_empty() and not loading: _book.forget()

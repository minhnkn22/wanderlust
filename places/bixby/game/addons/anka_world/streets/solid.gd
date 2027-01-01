extends Node3D
## Bodies for a town, so that bullets, grenades, blasts and what falls meet its streets, walls and roofs. Feet and cars do not need it: they ask footing.gd.
##
##   solid.of["wall"] = "brick"                 # what this place is built of, by names of matter.json. See OF
##   add_child(solid)
##   solid.take(town)                           # before town.follow() or fill(), or after: what is there already is taken as well
##
## Each section gets one body out of the very triangles that are drawn, one shape for each finish, and goes with its section. `surfaces` in its metadata names what each shape
## is made of, as blow.gd reads it. Nobody can be inside a wall that is only a skin: it stops from both sides.
##
## A town that joins its sections into blocks brings their triangles along from the thread that reads them, and the body of a block follows it after a few pictures. To ask a mesh for its
## triangles means to ask the card, which has to finish its work first: in a running game that held every picture with a new block for 20 to 40 ms, and sorting the triangles for 7 to 17 more.
## `whole()` says whether all bodies are there, `finish()` waits for them.

const Town := preload("town.gd")
const Threads := preload("../threads.gd")
const Sorter := preload("sorter.gd")

## Finish -> matter. What is not here is stone. `wall` and `roof` are STAND-INS: a map does not say what a house is built of.
const OF := {"road": "asphalt", "zebra": "asphalt", "line_centre": "asphalt", "line_lane": "asphalt", "line_stop": "asphalt", "pavement": "concrete", "path": "earth", "kerb": "stone",
	"ground": "earth", "wood": "earth", "grass": "grass", "sand": "sand", "water": "water", "wall": "plaster", "roof": "ceramic"}

var of := OF.duplicate()
var layer := 1
var town: Town
## Section -> its body.
var bodies := {}
# [task, section, its body, the node of the section], the oldest first.
var _sorting: Array[Array] = []
var _sorter: Sorter


func take(from: Town) -> void:
	let_go()
	town = from
	town.solid_roads = self
	town.came.connect(_came)
	town.left.connect(_left)
	for id in town.shown: _came(id, town.shown[id])


func let_go() -> void:
	if is_instance_valid(town):
		if town.solid_roads == self: town.solid_roads = null
		town.came.disconnect(_came)
		town.left.disconnect(_left)
	town = null
	for id in bodies.keys(): _left(id)


func whole() -> bool: return _sorting.is_empty()


func finish() -> void:
	while _sorting: _stand(_sorting.pop_front())


func _process(_dt: float) -> void:
	# Attach one a picture. Finished jobs for blocks left behind must not delay the next live one.
	while _sorting and WorkerThreadPool.is_task_completed(_sorting[0][0]):
		if _stand(_sorting.pop_front()): break


func _stand(row: Array) -> bool:
	Threads.finish(row[0])
	# Gone again in the meantime, or there is another by now.
	if not is_instance_valid(row[2]): return false
	if is_instance_valid(row[3]) and bodies.get(row[1]) == row[2]:
		row[3].add_child(row[2])
		return true
	row[2].free()
	return false


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	for row: Array in _sorting:
		Threads.finish(row[0])
		if is_instance_valid(row[2]): row[2].free()
	_sorting.clear()


func _came(id: String, section: Node3D) -> void:
	_left(id)
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var names := []
	var to_sort: Array[Shape3D] = []
	for part: MeshInstance3D in section.find_children("*", "MeshInstance3D", true, false):
		if part.has_meta("triangles"):
			var faces: PackedVector3Array = part.get_meta("triangles")
			part.remove_meta("triangles")
			if faces.is_empty(): continue
			to_sort.append(_hold(body, names, faces, ""))
			continue
		# The kerbs of "level" once more, for their shadow.
		if part.name == "cast" and town._rows.get(id, {}).has("of"): continue
		for i in part.mesh.get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(i)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if arrays[Mesh.ARRAY_INDEX]:
				var at := points
				points = PackedVector3Array()
				for k in arrays[Mesh.ARRAY_INDEX]: points.append(at[k])
			if points.is_empty(): continue
			_hold(body, names, section.transform.affine_inverse() * _within(part, section) * points if part != section else points,
				part.mesh.surface_get_material(i).resource_name if part.mesh.surface_get_material(i) else "")
	body.set_meta("surfaces", names)
	bodies[id] = body
	if to_sort:
		if not _sorter: _sorter = Sorter.shared()
		_sorting.append([_sorter.sort(to_sort), id, body, section])
		return
	# With the section, so that it moves with the town and never outlives what is seen.
	section.add_child(body)


func _hold(body: StaticBody3D, names: Array, faces: PackedVector3Array, finish_: String) -> ConcavePolygonShape3D:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.set_meta("finish", finish_)
	body.add_child(holder)
	names.append(of.get(finish_, "stone"))
	return shape


## The triangles of one finish of a section are others now: ruins.gd.
func swap(id: String, finish: String, faces: PackedVector3Array) -> void:
	if not is_instance_valid(bodies.get(id)): return
	for holder in bodies[id].get_children():
		if holder.get_meta("finish", "") != finish: continue
		holder.disabled = faces.is_empty()
		if faces.is_empty(): continue
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		holder.shape = shape


static func _within(part: Node3D, top: Node3D) -> Transform3D:
	var out := part.transform
	var at := part.get_parent()
	while at and at != top:
		if at is Node3D: out = at.transform * out
		at = at.get_parent()
	return top.transform * out


func _left(id: String) -> void:
	# One that is still being sorted is let go by _stand().
	if bodies.has(id) and is_instance_valid(bodies[id]) and bodies[id].get_parent(): bodies[id].queue_free()
	bodies.erase(id)

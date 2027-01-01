extends Node3D
## Bodies for cars, so that they stop bullets and fragments and feel what hits them: those that drive, those that stand and the player's own.
##
##   hulls.sync(Hulls.driving(traffic, models) + Hulls.standing(lot) + [{"id": "own", "folder": mine, "at": ride.car.transform}], eye)   # every physics frame, after the traffic has moved
##   hulls.struck.connect(func(id, blow, surface): ...)                                               # by the id of the row
##
## A hull is the light copy that is drawn from afar, `far.glb.bin`, one shape for each finish, so glass is glass and a tyre is rubber. Cars of one folder share their shapes. The hull is as
## stiff as the drawing: doors stay shut and wheels straight, but `bend` pushes it in as a wreck.gd says. Nobody is moved by a blow here: see the signal.
##
##   hulls.prepare(models.map(func(m): return m.folder))       # once, and as early as one likes: every kind is read and sorted on another thread, one after the other
##
## Otherwise the first car of a kind that comes near holds its picture for some 55 ms in a running game, most of it to ask the card for the triangles of fifty small parts.

const Threads := preload("../threads.gd")
const Sorter := preload("sorter.gd")
const Blow := preload("../blow.gd")
const Car := preload("../vehicles/car.gd")
const Bodywork := preload("../dressing/bodywork.gd")

## Metres from the eye within which a car has its body at once, ready or not.
const TOUCH := 8.0

signal struck(id: Variant, blow: Dictionary, surface: String)
## A car has a body now, a whole one: whoever knows better bends it.
signal made(id: Variant)

## Metres from the eye within which cars have bodies.
var reach := 150.0
var layer := 1
## id -> body.
var bodies := {}
# A dynamic chassis owns these vehicles, including their incoming blows.
var _suspended := {}

func suspend(id, paused: bool) -> void:
	if not paused:
		_suspended.erase(id)
		return
	_suspended[id] = true
	if bodies.has(id): bodies[id].collision_layer = 0
	_drop(id)

var _folder := {}
var _bends := {} # id -> what a thread makes of it, or what waits for one
static var _made := {}
# Folders that wait to be read, the task that reads the first of them or sorts its triangles, and what came of it.
var _due: Array[String] = []
var _task := -1
var _read := {}
var _sorter: Sorter


class Feels:
	var id: Variant
	var hulls: WeakRef
	func struck(blow: Dictionary) -> Dictionary:
		var to = hulls.get_ref()
		if to: to.struck.emit(id, blow, Blow.surface(blow.on, blow.shape, "metal"))
		return {}


## One row for each car: `id`, `folder`, and `at`, on the ground under the middle of its axles, as car.gd is placed.
func sync(rows: Array, eye: Vector3) -> void:
	var there := {}
	for row in rows:
		if _suspended.has(row.id) or row.at.origin.distance_to(eye) > reach: continue
		there[row.id] = true
		if _folder.get(row.id) != row.folder:
			# In the making: a few pictures more, unless somebody can touch it already.
			if row.at.origin.distance_to(eye) > TOUCH and _first(row.folder): continue
			_make(row.id, row.folder)
		if bodies.has(row.id): bodies[row.id].transform = row.at
	for id in _folder.keys(): if not there.has(id): _drop(id)


func folder(id) -> String: return _folder.get(id, "")


## A car was pushed in: its hull follows, some tenths of a second later, since another thread bends it. Null for a whole one. See ../vehicles/wreck.gd.
func bend(id, wreck) -> void:
	if not bodies.has(id): return
	if wreck == null or wreck.whole():
		_bends.erase(id)
		_wear(id, shapes(_folder[id]).shapes)
		return
	var faces: Array = shapes(_folder[id]).shapes.map(func(shape): return shape.get_faces())
	var job := {"out": [], "body": bodies[id]}
	job.task = WorkerThreadPool.add_task(_push_in.bind(wreck.snapshot(), faces, job))
	_waits.append(job)
	_bends[id] = job


var _waits := []
static func _push_in(wreck, faces: Array, job: Dictionary) -> void:
	var out := []
	for points: PackedVector3Array in faces:
		var seen := {}
		for i in points.size():
			# Six triangles share a corner.
			var p := points[i]
			var q = seen.get(p)
			if q == null:
				q = p + wreck.at(p)
				seen[p] = q
			points[i] = q
		out.append(points)
	job.out = out


func _wear(id, all: Array) -> void:
	for i in all.size(): bodies[id].get_child(i).shape = all[i]


## Makes the bodies of these folders ready beside the game. A car that comes near before the turn of its kind brings it forward, and has its body some tenths of a second later. One within TOUCH is read at once.
func prepare(folders: Array) -> void:
	for one: String in folders: if not _made.has(one) and not one in _due: _due.append(one)


func prepared() -> bool: return _due.is_empty()


# Whether this one is still to be made. It is the next then, behind the one that a thread has now.
func _first(folder_: String) -> bool:
	var at := _due.find(folder_)
	if at < 0 or _made.has(folder_): return false
	if at > 1:
		_due.remove_at(at)
		_due.insert(1, folder_)
	return true


func _process(_dt: float) -> void:
	if _due.is_empty(): return
	if _task < 0:
		if _made.has(_due[0]): _due.pop_front()
		else: _begin(_due[0])
		return
	if not WorkerThreadPool.is_task_completed(_task): return
	Threads.finish(_task)
	_task = -1
	if not _read.has("shapes"):
		if not _read.has("points"):
			# One that only shapes() knows to read, or to complain about.
			if not _made.has(_due[0]): shapes(_due[0])
			_due.pop_front()
			return
		_read.merge(_shaped(_read.points))
		if not _sorter: _sorter = Sorter.shared()
		var all: Array[Shape3D] = []
		all.assign(_read.shapes)
		_task = _sorter.sort(all)
		return
	var folder_: String = _due.pop_front()
	if not _made.has(folder_): _made[folder_] = {"shapes": _read.shapes, "surfaces": _read.surfaces, "box": _read.box}


func _begin(folder_: String) -> void:
	var out := {}
	_read = out
	var path: String = "" if Car.Folder.wrong(folder_) else Car.Folder.files(folder_, "far.glb.bin")[0]
	var sheet := Car.sheet_of(folder_) if FileAccess.file_exists(path) else {}
	# The thread gets words only, and no dictionary that others read.
	var matters := {}
	for finish: String in sheet.get("finishes", {}): matters[finish] = matter_of(finish, sheet.finishes[finish])
	var without := PackedStringArray(sheet.get("without", []))
	_task = WorkerThreadPool.add_task(func() -> void: _points(path, matters, without, out), true)


# What shapes() gathers, out of the file itself: no mesh is made, so nobody has to ask the card for it.
static func _points(path: String, matters: Dictionary, without: PackedStringArray, out: Dictionary) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if path == "" or doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state) != OK: return
	var nodes: Array[GLTFNode] = state.get_nodes()
	var meshes: Array[GLTFMesh] = state.get_meshes()
	var points := {}
	for node: GLTFNode in nodes:
		if node.mesh < 0: continue
		var name: String = node.resource_name
		var skip := false
		for word: String in without: if name.match(word): skip = true
		if skip: continue
		var place: Transform3D = node.xform
		var up: int = node.parent
		while up >= 0:
			var above: GLTFNode = nodes[up]
			var its: Transform3D = above.xform
			place = its * place
			up = above.parent
		var finish := name.get_slice("_", 1)
		var matter: String = matters.get(finish, "rubber" if finish == "rubber" else "metal")
		var all: PackedVector3Array = points.get(matter, PackedVector3Array())
		var mesh: ImporterMesh = meshes[node.mesh].mesh
		for i: int in mesh.get_surface_count():
			var arrays: Array = mesh.get_surface_arrays(i)
			var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(at.size()))
			var faces := PackedVector3Array()
			faces.resize(index.size())
			for k: int in index.size(): faces[k] = at[index[k]]
			all.append_array(place * faces)
		points[matter] = all
	out.points = points


func _physics_process(_dt: float) -> void:
	for job in _waits.duplicate():
		if not job.has("made"):
			if not WorkerThreadPool.is_task_completed(job.task): continue
			Threads.finish(job.task)
			job.made = []
		var ids := _bends.keys().filter(func(id): return is_same(_bends[id], job) and is_same(bodies.get(id), job.body))
		if ids and job.made.size() < job.out.size():
			# One shape a frame: the engine sorts its triangles while everybody waits.
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(job.out[job.made.size()])
			job.made.append(shape)
			return
		_waits.erase(job)
		for id in ids:
			_bends.erase(id)
			_wear(id, job.made)
		return


func _exit_tree() -> void:
	if _task >= 0: Threads.finish(_task)
	_task = -1
	_due.clear()
	for job in _waits: if not job.has("made"): Threads.finish(job.task)
	_waits.clear()
	_bends.clear()


func _drop(id) -> void:
	_bends.erase(id)
	if bodies.has(id): bodies[id].queue_free()
	bodies.erase(id)
	_folder.erase(id)


func _make(id, folder: String) -> void:
	_drop(id)
	_folder[id] = folder
	var of := shapes(folder)
	if of.is_empty(): return
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	for shape in of.shapes:
		var holder := CollisionShape3D.new()
		holder.shape = shape
		body.add_child(holder)
	body.set_meta("surfaces", of.surfaces)
	body.set_meta("box", of.box) # for blasts
	var feels := Feels.new()
	feels.id = id
	feels.hulls = weakref(self)
	body.set_meta("car", id)
	Blow.feel(body, feels)
	bodies[id] = body
	add_child(body)
	made.emit(id)


## {shapes, surfaces} of a car's folder, made once, or {} if it has no light copy.
static func shapes(folder: String) -> Dictionary:
	if _made.has(folder): return _made[folder]
	var path := "" if Car.Folder.wrong(folder) else Car.Folder.files(folder, "far.glb.bin")[0]
	if not FileAccess.file_exists(path):
		push_error("No light copy of %s, so nothing stops at it" % folder)
		_made[folder] = {}
		return {}
	var sheet := Car.sheet_of(folder)
	var points := {}
	var model := Bodywork.read(path)
	Car.Folder.fit(model, sheet, null)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var finish := String(part.name).get_slice("_", 1)
		var matter := matter_of(finish, sheet.finishes.get(finish, {}))
		if not points.has(matter): points[matter] = PackedVector3Array()
		var place := part.transform
		var up := part.get_parent()
		while up and up != model:
			if up is Node3D: place = up.transform * place
			up = up.get_parent()
		points[matter].append_array(place * part.mesh.get_faces())
	model.free()
	_made[folder] = _shaped(points)
	return _made[folder]


static func _shaped(points: Dictionary) -> Dictionary:
	var out := {"shapes": [], "surfaces": [], "box": AABB()}
	for matter in points:
		if out.shapes.is_empty(): out.box = AABB(points[matter][0], Vector3.ZERO)
		for p in points[matter]: out.box = out.box.expand(p)
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(points[matter])
		out.shapes.append(shape)
		out.surfaces.append(matter)
	return out


static func matter_of(finish: String, row: Dictionary) -> String:
	if row.has("matter"): return row.matter
	if row.get("kind") in ["glass", "lamp"]: return "glass"
	return "rubber" if finish == "rubber" else "metal"


static func driving(traffic, models: Array) -> Array:
	var out := []
	for v in traffic.vehicles:
		if v.away or not v.kind.has("model"): continue
		var folder: String = models[v.kind.model].folder
		out.append({"id": v.id, "folder": folder, "at": axles_of(folder, traffic.pose(v))})
	return out


## Cars that streets/lot_cars.gd has put somewhere.
static func standing(lot) -> Array:
	return range(lot.cars.size()).map(func(i): return {"id": [lot.get_instance_id(), i], "folder": lot.cars[i].folder, "at": lot.cars[i].at})


# From the middle of the body, which the traffic knows, to that of the axles.
static var _ends := {}
static func axles_of(folder: String, at: Transform3D) -> Transform3D:
	if not _ends.has(folder): _ends[folder] = Car.ends(Car.sheet_of(folder))
	return at.translated_local(Vector3(0, 0, (_ends[folder].x - _ends[folder].y) * 0.5))

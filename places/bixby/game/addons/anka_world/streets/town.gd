extends Node3D
## A town made by tools/streets, shown in sections around whoever moves through it.
##
##   var town := Town.new()
##   add_child(town)
##   town.materials = {"road": asphalt, "wall": plaster}       # by finish, plain colours for the rest
##   town.open("res://data/town")
##   town.follow(camera.position)                              # every frame
##
## Reading a large one takes a while, which another thread can spend: town.take(Town.read("res://data/town")). `own` keeps it to a part of its ground, where another town goes on.

signal came(id: String, node: Node3D)
signal left(id: String)

const Footing := preload("footing.gd")
const Network := preload("network.gd")
const Threads := preload("../threads.gd")
const Heights := preload("../landscape/heights.gd")
# Plain and honest, until a place brings its own surfaces. As light as worn asphalt, old concrete and dry soil are in
# the sun: darker ones turn black in the shade of a house.
const PLAIN := {
	"road": Color("5f5e5c"), "concrete_road": Color("a19c91"), "pavement": Color("a39e92"), "path": Color("a0988a"), "kerb": Color("aeaaa0"),
	"ground": Color("7f7564"), "grass": Color("56653a"), "wood": Color("475432"), "sand": Color("b8a583"),
	"water": Color("24404a"), "wall": Color("b5ab99"), "roof": Color("7d6f63"), "zebra": Color("d2d0c8"),
	"line_centre": Color("d2d0c8"), "line_lane": Color("d2d0c8"), "line_stop": Color("d2d0c8")}

var materials := {}
## Only sections that begin in here are drawn, in its own metres. Wheels and feet know the rest as well.
var own := Rect2(-1e9, -1e9, 2e9, 2e9)
## Finishes that somebody else draws, such as "wall" and "roof" where fronts/ has the houses.
var without := []
## Metres around the point that follow() gets, to the edge of a section.
var reach := 320.0
## Optional onward/later.gd node for fetching missing section .glb.bin files on demand.
var later: Node = null
## Original res:// folder for remote section fetches when `folder` points to a staged temp directory.
var remote_folder := ""
## When true, parse one section directly per follow() call without WorkerThreadPool (threadless web).
var incremental := OS.has_feature("web")
var folder := ""
var plan := {}
var footing: Footing
## The open ground around it, for land.take(), or {}.
var ground := {}
## Present while a Solid supplies the collision geometry for this town.
var solid_roads: Node
var shown := {}
var _rows := {}
var _task := -1
var _loading := ""
var _made: Node3D
var _plain := {}
var _asking := {}
var _ready := {}
var _gen := 0
var _preloaded_net: Network = null


func open(at: String) -> bool: return take(read(at))


## All that has to be read before anything is drawn: { folder, plan, footing, and land in open country }, or {} if there is no town.
static func read(at: String) -> Dictionary:
	var got = JSON.parse_string(FileAccess.get_file_as_string(at.path_join("town.json")))
	if not got is Dictionary or got.get("version") != 1.0:
		push_error("No town of version 1 in " + at)
		return {}
	var out := {"folder": at, "plan": got, "footing": Footing.new()}
	if got.has("land"):
		out.land = Heights.read(got.land, at)
		if out.land.is_empty(): return {}
	out.footing.open(got, at, out.land.heights if out.has("land") else null)
	return out


## Same as read(), from already-fetched buffers (avoids keeping town files in browser MEMFS).
static func read_from_bytes(at: String, town_text: String, levels_bytes: PackedByteArray, walls_bytes: PackedByteArray, land_bytes := PackedByteArray()) -> Dictionary:
	var got = JSON.parse_string(town_text)
	if not got is Dictionary or got.get("version") != 1.0:
		push_error("No town of version 1 in " + at)
		return {}
	var out := {"folder": at, "plan": got, "footing": Footing.new()}
	var needs_land: bool = got.has("land") or (got.get("slope") is Dictionary and got.slope.get("over") == "land")
	if needs_land:
		if not got.has("land") or land_bytes.is_empty():
			push_warning("Town in %s requires land bytes" % at)
			return {}
		var dec := Heights.Decoder.begin_bytes(got.land, land_bytes, Heights)
		while not dec.done: dec.step(0)
		if dec.result.is_empty(): return {}
		out.land = dec.result
	out.footing.open_from_bytes(got, at, levels_bytes, walls_bytes, out.land.heights if out.has("land") else null)
	return out


## Supplies a pre-parsed Network (e.g. streamed via Later) so network() and footing._find_streets() need no network.json on disk.
func set_network(net: Network) -> void:
	_preloaded_net = net
	if footing: footing.set_network(net)


func take(got: Dictionary) -> bool:
	close()
	if got.is_empty(): return false
	folder = got.folder
	plan = got.plan
	for row in plan.sections:
		if own.has_point(Vector2(row.at[0], row.at[1])): _rows[row.id] = row
	footing = got.footing
	ground = got.get("land", {})
	return true


func _cancel_sections() -> void:
	_gen += 1
	if is_instance_valid(later):
		for path in _asking.values(): later.cancel(path)
	_asking.clear()


func close() -> void:
	_wait()
	_cancel_sections()
	_ready.clear()
	for id in shown.keys(): _drop(id)
	_rows.clear()
	_preloaded_net = null
	plan = {}


func _exit_tree() -> void:
	_wait()
	_cancel_sections()


func network() -> Network:
	if _preloaded_net != null:
		return _preloaded_net
	var net := Network.new()
	net.open(folder)
	if footing: footing.set_network(net)
	return net


## Whoever built the place must be named in it.
func credit() -> String:
	return plan.map.credit


func box(id: String) -> AABB:
	var row: Dictionary = _rows[id]
	var low := Vector3(row.low[0], row.low[1], row.low[2])
	return AABB(low, Vector3(row.high[0], row.high[1], row.high[2]) - low)


func distance(id: String, at: Vector3) -> float:
	var b := box(id)
	return Vector2(maxf(maxf(b.position.x - at.x, at.x - b.end.x), 0.0), maxf(maxf(b.position.z - at.z, at.z - b.end.z), 0.0)).length()


## Fetches the nearest missing section on another thread, one at a time, and lets go of far ones.
func follow(at: Vector3) -> void:
	if is_inside_tree(): at -= global_position
	for id in shown.keys():
		if distance(id, at) > reach * 1.2: _drop(id)
	if later != null:
		_follow_later(at)
		return
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task): return
		_finish()
	var best := ""
	var near := reach
	for id in _rows:
		if shown.has(id): continue
		var d := distance(id, at)
		if d < near:
			near = d
			best = id
	if best:
		if incremental: _load_inline(best)
		else: _start(best)


func _remote_path(id: String) -> String:
	var base := remote_folder if not remote_folder.is_empty() else folder
	return base.path_join(id + ".glb.bin")


func _follow_later(at: Vector3) -> void:
	for id in _ready.keys():
		if distance(id, at) > reach * 1.2: _ready.erase(id)
	for id in _asking.keys():
		if distance(id, at) > reach * 1.2:
			later.cancel(_asking[id])
			_asking.erase(id)
	# Parse at most one arrived section per frame so frame time stays flat.
	if not _ready.is_empty():
		var best_ready := ""
		var best_d := INF
		for id in _ready:
			var d := distance(id, at)
			if d < best_d:
				best_d = d
				best_ready = id
		if best_ready:
			var bytes: PackedByteArray = _ready[best_ready]
			_ready.erase(best_ready)
			_mount_section(best_ready, _read_bytes(bytes, bool(plan.get("packed", false))))
	# Keep up to 3 nearest missing sections in flight via later (local files resolve synchronously in ask()).
	var missing := []
	for id in _rows:
		if shown.has(id) or _asking.has(id) or _ready.has(id): continue
		var d := distance(id, at)
		if d < reach: missing.append([d, id])
	missing.sort_custom(func(a, b): return a[0] < b[0])
	var budget := 3 - _asking.size()
	for pair in missing:
		var id: String = pair[1]
		var local := folder.path_join(id + ".glb.bin")
		if FileAccess.file_exists(local):
			_load_inline(id)
			return
		if budget <= 0: break
		budget -= 1
		var rpath := _remote_path(id)
		var gen := _gen
		_asking[id] = rpath
		later.ask(rpath, func(bytes: PackedByteArray) -> bool:
			if gen != _gen or not _asking.has(id): return true
			_asking.erase(id)
			if bytes.is_empty(): return false
			_ready[id] = bytes
			return true, float(pair[0]))


func _load_inline(id: String) -> void:
	var path := folder.path_join(id + ".glb.bin")
	_mount_section(id, _read(path, bool(plan.get("packed", false))))


## Everything within reach at once: for a first picture, behind a curtain.
func fill(at: Vector3) -> void:
	if later != null:
		# Remote sections stream via follow(); load any already-local ones now.
		if is_inside_tree(): at -= global_position
		for id in _rows:
			if shown.has(id) or distance(id, at) >= reach: continue
			if FileAccess.file_exists(folder.path_join(id + ".glb.bin")): _load_inline(id)
		return
	while true:
		_wait()
		follow(at)
		if _task < 0 and (not incremental or complete(at)): return


func complete(at: Vector3) -> bool:
	if is_inside_tree(): at -= global_position
	return _task < 0 and not _rows.keys().any(func(id): return not shown.has(id) and distance(id, at) < reach)


## True when every section within `near_reach` metres of `at` is already shown.
func complete_near(at: Vector3, near_reach: float) -> bool:
	if is_inside_tree(): at -= global_position
	var lim := minf(reach, near_reach)
	return _task < 0 and not _rows.keys().any(func(id): return not shown.has(id) and distance(id, at) < lim)


func _start(id: String) -> void:
	_loading = id
	var path := folder.path_join(id + ".glb.bin")
	var packed: bool = plan.get("packed", false)
	_task = Threads.loading(func(): _made = _read(path, packed))


static func _read(path: String, packed: bool) -> Node3D:
	return _read_bytes(FileAccess.get_file_as_bytes(path), packed)


static func _read_bytes(data: PackedByteArray, packed: bool) -> Node3D:
	if data.is_empty(): return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if packed: data = data.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
	if data.is_empty() or doc.append_from_buffer(data, "", state) != OK: return null
	var node := doc.generate_scene(state)
	var more := _carried(data)
	if node and more: node.set_meta("carried", more)
	return node


# Pictures that a section brings along behind its meshes, by the four letters that tools/streets/carry.py gave them.
static func _carried(data: PackedByteArray) -> Dictionary:
	var out := {}
	var at := 12
	while at + 8 <= data.size():
		var long := data.decode_u32(at)
		if at + 8 + long > data.size(): break
		var name := data.slice(at + 4, at + 8)
		# The glTF's own two, "JSON" and "BIN".
		if name[0] != 0x4A and name[3] != 0: out[name.get_string_from_ascii()] = data.slice(at + 8, at + 8 + long)
		at += 8 + long
	return out


func _wait() -> void:
	if _task >= 0: _finish()


func _finish() -> void:
	Threads.finish(_task)
	_task = -1
	var node := _made
	_made = null
	_mount_section(_loading, node)


func _mount_section(id: String, node: Node3D) -> void:
	if node == null:
		push_error("Unreadable section " + id)
		_rows.erase(id)
		return
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in range(mesh.mesh.get_surface_count() - 1, -1, -1):
			if mesh.mesh.surface_get_material(i).resource_name in without: mesh.mesh.surface_remove(i)
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, material(mesh.mesh.surface_get_material(i).resource_name))
	node.name = id
	shown[id] = node
	add_child(node)
	came.emit(id, node)


func _drop(id: String) -> void:
	shown[id].queue_free()
	shown.erase(id)
	left.emit(id)


func material(finish: String) -> Material:
	if materials.has(finish): return materials[finish]
	if not _plain.has(finish):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = PLAIN.get(finish, Color(0.5, 0.5, 0.5))
		mat.roughness = 0.12 if finish == "water" else 0.9
		_plain[finish] = mat
	return _plain[finish]

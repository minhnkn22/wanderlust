extends Node3D
## Vehicles some way off: all of one folder in one stretch of street are one draw, each with its own paint, lamps and number. For streets/fleet.gd.
##
##   distant.add("res://assets/cars/van")                       # far.glb.bin by tools/vehicles/far.py, or drawn by hand
##   distant.begin()
##   distant.put("res://assets/cars/van", at, Color("#804020"), distant.LIT.on | distant.LIT.slow)
##   distant.put("res://assets/cars/van", at, Color("#804020"), 0, {"roof": "#e9eaea"})      # `also` of a colour in a sheet's `paints`, or "same"
##   distant.finish()
##
## In the place of `also` it takes PLAIN for a car a hundred metres off, whose shadow is that of its hull, and SHADE for the shadow alone, as `throw` does.
##
## Whoever stands need not be put again each frame: what is said between hold(folder, id) and done() stays, until let(id) or the next hold.

const Surroundings := preload("../surroundings.gd")
const Threads := preload("../threads.gd")
const Folder := preload("folder.gd")
const Look := preload("distant.gdshader")
const Plate := preload("distant_plate.gdshader")
const Shade := preload("distant_shade.gdshader")
const Foot := preload("../lighting/foot.gd")
const Car := preload("car.gd")
enum {FINE, PLAIN, SHADE}
const LIT := {"on": 1, "slow": 2, "left": 4, "right": 8, "beam": 16}
const KINDS := {"paint": 1, "glass": 2}
# Finishes of kind "lamp", by the start of their names.
const LAMPS := {"drl": 3, "beam": 8, "reverse": 9, "tail": 4, "turn-l": 5, "turn-r": 6, "brake": 7}
# Combined indicator and running/tail lamp. Test the corner before the shorter turn-r prefix.
const COMBINED := {"turn-fl": 12, "turn-fr": 13, "turn-rl": 14, "turn-rr": 15}
# Finishes of one car that may take another colour than the file has, and how many sets of such colours a folder may be seen in.
const SLOTS := 4
const SETS := 16
const SET := 32      # beside LIT in the same number
const CELL := Vector2i(128, 64)
const ACROSS := 8

var models := {}
## How rough the clear coat of a copy is, 0.05 as on a whole car to 1. Set it before add(). See distant.gdshader.
var coat_rough := 0.35
## How many metres of street share a draw. Each stretch has a box of its own, so the engine leaves out those behind the eye, and in each shadow map those out of its light. Set it before add().
var stretch := 80.0
## Who takes a picture of the street for paint to mirror (a surroundings.gd that vehicles share), or nobody. Near vehicles are light copies in it too. All of them stand there one by one, each with a
## box of its own: all six sides of such a picture are drawn in one frame, and a batch as large as the street was drawn whole in each.
var picture: ReflectionProbe:
	set(to):
		if to == picture: return
		picture = to
		for folder in models: _dress(models[folder])
var _plates := MultiMeshInstance3D.new()
var _cells := {}
var _task := -1
var _page: Array[Image] = [null]
var _signs := []
# The dark beneath them, whatever the ground there is.
var _foot := Foot.new()
var _feet := []
var _feet_kept := []
## Copies, shadows and plates written to the card since the last begin(), for a test: most of a street stands and is not among them.
var written := 0
# { id: { folder, rows, mids, thrown, hulls, signs } } of those that stand, whom put() speaks of now, if not of one for this frame alone, whether one has come or gone.
var _held := {}
var _now = null
var _signs_kept := []
var _touched := false
# What lies on the card for those that stand, by node.
var _card := {}
var _boxes := {}
# Each list of a folder, and the node that the draws of its stretches are made after. That one is never drawn itself.
const LISTS := {"rows": "node", "mids": "mid", "thrown": "shade", "hulls": "plain"}
# The stretches with somebody who moves, or where one has come or gone.
var _busy := {}


# What one draw holds: those of one list of a folder that are in one stretch.
class Part:
	var folder: String
	var list: String
	var where: Vector2i
	var node: MultiMeshInstance3D
	var long := 0.0
	var say := Callable()
	var kept := []
	var rows := []
	var changed := false


func _init() -> void:
	_plates.multimesh = MultiMesh.new()
	_plates.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_plates.multimesh.use_custom_data = true
	_plates.multimesh.mesh = QuadMesh.new()
	_plates.material_override = ShaderMaterial.new()
	_plates.material_override.shader = Plate
	_plates.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plates.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	add_child(_plates)
	add_child(_foot)


## Read the two levels once during frame-budgeted loading. A model may only have a far copy.
static func kept(folder: String) -> Array:
	if not FileAccess.file_exists(folder.path_join("sheet.json")) or Folder.wrong(folder) != "": return []
	var files := Folder.files(folder, "far.glb.bin")
	if not FileAccess.file_exists(files[0]): return []
	var sheet := Folder.sheet(folder)
	var slots := changing(sheet)
	var mid := richer(folder)
	return [whole(files, sheet, slots), whole(PackedStringArray([mid]), sheet, slots) if mid else null]


## False if that folder has no far copy. `later`: somebody brings the richer one afterwards, see give().
func add(folder: String, later := false, ready := []) -> bool:
	if models.has(folder): return true
	if not FileAccess.file_exists(folder.path_join("sheet.json")) or Folder.wrong(folder) != "": return false
	var files := Folder.files(folder, "far.glb.bin")
	if not FileAccess.file_exists(files[0]): return false
	var sheet := Folder.sheet(folder)
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_custom_data = true
	node.multimesh.use_colors = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var slots := changing(sheet)
	node.multimesh.mesh = ready[0] if ready else whole(files, sheet, slots)
	node.material_override = ShaderMaterial.new()
	node.material_override.shader = Look
	node.material_override.set_shader_parameter("coat_rough", coat_rough)
	node.visible = false
	# Shadows have a copy of their own: it also stands where a whole vehicle does, and only as far off as somebody sees a shadow.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	var shade := MultiMeshInstance3D.new()
	shade.multimesh = MultiMesh.new()
	shade.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var box := hull(node.multimesh.mesh)
	shade.multimesh.mesh = sealed(node.multimesh.mesh, not sheet.has("rider"), box)
	shade.material_override = ShaderMaterial.new()
	shade.material_override.shader = Shade
	# Two wheels are thin, and would lose half their shadow.
	shade.material_override.set_shader_parameter("inset", 0.012 if sheet.has("rider") else 0.025)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.visible = false
	add_child(shade)
	var plain := _twin(shade, box)
	models[folder] = {"node": node, "mid": null, "single": [], "mids": [], "shade": shade, "plain": plain, "thrown": [], "hulls": [], "long": node.multimesh.mesh.get_aabb().size.length() * 1.5, "rows": [], "kept": {"rows": [], "mids": [], "thrown": [], "hulls": []}, "parts": {"rows": {}, "mids": {}, "thrown": {}, "hulls": {}}, "spare": {"rows": [], "mids": [], "thrown": [], "hulls": []}, "slots": slots, "sets": {({}).hash(): 0}, "others": PackedVector4Array()}
	models[folder].others.resize(SLOTS * SETS)
	_dress(models[folder])
	var numbers := Car.shaded(sheet)
	models[folder].foot = null if numbers.is_empty() else Color(_foot.kind(numbers), 0, 0, 0)
	# A richer copy for those a few steps away, if the folder has one of its own: a taxi does not borrow that of the plain car.
	if ready and ready[1]: give(folder, ready[1])
	elif not later and richer(folder): give(folder, whole(PackedStringArray([richer(folder)]), sheet, slots))
	return true


## Where the richer copy of a folder lies, or nothing.
static func richer(folder: String) -> String:
	var path := folder.path_join("mid.glb.bin")
	return path if FileAccess.file_exists(path) else ""


## The richer copy of a folder that was added without it, made by `whole` on another thread. It wears the same finishes and throws no shadow: the light one does.
func give(folder: String, mesh: ArrayMesh) -> void:
	var model: Dictionary = models[folder]
	# A fleet can dress again with the same folder. Keep its draws, including those waiting for another stretch.
	if model.mid:
		model.mid.multimesh.mesh = mesh
		for part: Part in model.parts.mids.values(): part.node.multimesh.mesh = mesh
		for spare in model.spare.mids: spare.multimesh.mesh = mesh
		return
	var node: MultiMeshInstance3D = model.node
	var mid := _twin(node, mesh)
	# Paint mirrors the light copy in its place.
	mid.layers = Surroundings.LAYER | Surroundings.OTHERS
	model.mid = mid


# They mirror the street as whole ones do, and are light enough to be in that picture themselves, if nobody stands there for them.
func _dress(model: Dictionary) -> void:
	model.node.layers = Surroundings.LAYER | (Surroundings.OTHERS if picture else 1)
	for node in model.parts.rows.values().map(func(part): return part.node) + model.spare.rows: node.layers = model.node.layers
	if picture: return
	for one in model.single: one.queue_free()
	model.single.clear()


# Whoever may be in the picture that `picture` takes next, as far as it sees.
func _pose(model: Dictionary) -> void:
	var see := AABB(picture.global_position, Vector3.ZERO).grow(picture.max_distance + model.long)
	var used := 0
	for list: Array in [model.kept.rows, model.rows, model.kept.mids, model.mids]:
		for row in list:
			if not see.has_point(row[0].origin): continue
			if used == model.single.size():
				var one := _twin(model.node, model.node.multimesh.mesh)
				one.multimesh.instance_count = 1
				one.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
				if one.multimesh.use_colors: one.multimesh.set_instance_color(0, Color.WHITE)
				one.custom_aabb = one.multimesh.mesh.get_aabb()
				one.layers = Surroundings.PAINT
				one.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				one.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
				model.single.append(one)
			var node: MultiMeshInstance3D = model.single[used]
			node.transform = row[0]
			node.multimesh.set_instance_custom_data(0, told(row))
			node.visible = true
			used += 1
	for i in range(used, model.single.size()): model.single[i].visible = false


func _twin(node: MultiMeshInstance3D, mesh: ArrayMesh) -> MultiMeshInstance3D:
	var out: MultiMeshInstance3D = node.duplicate()
	out.multimesh = MultiMesh.new()
	out.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	out.multimesh.use_custom_data = node.multimesh.use_custom_data
	out.multimesh.use_colors = node.multimesh.use_colors
	out.multimesh.mesh = mesh
	add_child(out)
	return out


## The finishes that a colour in `paints` brings along, and any second paint.
static func changing(sheet: Dictionary) -> Array:
	var out := []
	var paints = sheet.get("paints", [])
	for one in paints.values() if paints is Dictionary else paints:
		if one is Dictionary:
			for finish in one.get("also", {}): if finish not in out: out.append(finish)
	for finish in sheet.finishes:
		if sheet.finishes[finish].kind == "paint" and finish != "paint" and finish not in out: out.append(finish)
	assert(out.size() <= SLOTS, "%s: too many finishes that change colour" % sheet.get("id", ""))
	return out


# Which set of other colours that is, 0 for the file's own. A new one is told to the folder's material once.
func _coats(folder: String, also: Dictionary) -> int:
	var model: Dictionary = models[folder]
	var key := also.hash()
	if model.sets.has(key): return model.sets[key]
	var set_: int = model.sets.size()
	if set_ >= SETS:
		if set_ == SETS: push_warning("%s is seen in more than %d sets of colours: the rest look like the file" % [folder, SETS])
		model.sets[key] = 0
		return 0
	for finish in also:
		var slot: int = model.slots.find(finish)
		if slot < 0: continue
		var colour = also[finish]
		var same: bool = colour is String and colour == "same"
		var to: Color = Color.BLACK if same else (colour if colour is Color else Color(colour)).srgb_to_linear()
		model.others[set_ * SLOTS + slot] = Vector4(to.r, to.g, to.b, 2.0 if same else 1.0)
	model.node.material_override.set_shader_parameter("others", model.others)
	model.sets[key] = set_
	return set_


## The pictures that plates may show, for `sign_`.
func plates(pictures: Array) -> void:
	_cells.clear()
	if pictures.is_empty(): return
	var down := ceili(pictures.size() / float(ACROSS))
	# The renderer gives back what it has only here. All after that goes on beside the rest of the start: half a second for some hundreds of numbers.
	var images: Array[Image] = []
	for i in pictures.size():
		images.append((pictures[i].get_image() if pictures[i] is Texture2D else pictures[i]).duplicate())
		_cells[pictures[i]] = Color(i % ACROSS, i / ACROSS, 0, 0)
	_wait()
	var out: Array[Image] = [null]
	_page = out
	_task = WorkerThreadPool.add_task(func() -> void: out[0] = _paint(images, down))
	_plates.material_override.set_shader_parameter("cells", Vector2(ACROSS, down))


static func _paint(images: Array[Image], down: int) -> Image:
	var page := Image.create(CELL.x * ACROSS, CELL.y * down, false, Image.FORMAT_RGB8)
	for i: int in images.size():
		var one: Image = images[i]
		one.clear_mipmaps()
		if one.detect_alpha():
			# Signs are clear between their letters, and dark behind.
			one.convert(Image.FORMAT_RGBA8)
			var dark := Image.create(one.get_width(), one.get_height(), false, Image.FORMAT_RGBA8)
			dark.fill(Color(0.015, 0.015, 0.017))
			dark.blend_rect(one, Rect2i(Vector2i.ZERO, one.get_size()), Vector2i.ZERO)
			one = dark
		one.convert(Image.FORMAT_RGB8)
		one.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
		page.blit_rect(one, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % ACROSS, i / ACROSS) * CELL)
	page.generate_mipmaps()
	return page


# The page of numbers, once it is painted.
func _wait() -> void:
	if _task < 0: return
	Threads.finish(_task)
	_task = -1
	_plates.material_override.set_shader_parameter("plates", ImageTexture.create_from_image(_page[0]))


func _exit_tree() -> void: _wait()


# The parts of a file by name, in main memory. A scene made of them would put each part on the card, only for whole() to ask for it back: the card finishes all its work before each
# answer, and a game stood still for 0.4 to 1.2 ms some thirty times for every vehicle that another thread read.
static func _read(path: String) -> Node:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var error := doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state)
	assert(error == OK, path)
	var root := Node.new()
	var meshes := state.get_meshes()
	for one: GLTFNode in state.get_nodes():
		if one.mesh < 0: continue
		var part := ImporterMeshInstance3D.new()
		part.name = one.resource_name
		part.mesh = meshes[one.mesh].mesh
		root.add_child(part)
	return root


static func lamp_kind(finish: String, own_turns: Array, separate_stop := false) -> int:
	for corner in COMBINED:
		if finish.begins_with(corner):
			if corner[5] in own_turns: return 5 if corner[6] == "l" else 6
			# A separate brake leaves the red running light at its usual power (lights.gd).
			if separate_stop and corner[5] == "r": return 17 if corner[6] == "l" else 18
			return COMBINED[corner]
	if separate_stop and finish.begins_with("tail"): return 16
	for name in LAMPS:
		if finish.begins_with(name): return LAMPS[name]
	return 0


## Every part and finish of a light copy in one surface, for distant.gdshader: of one file, or of a car's and what another adds to it.
static func whole(files: PackedStringArray, sheet: Dictionary, slots := []) -> ArrayMesh:
	var root := _read(files[0])
	Folder.fit(root, sheet, _read(files[1]) if files.size() > 1 else null, "ImporterMeshInstance3D")
	var at := PackedVector3Array()
	var out := PackedVector3Array()
	var shade := PackedColorArray()
	var looks := PackedByteArray()
	var index := PackedInt32Array()
	for part: ImporterMeshInstance3D in root.get_children():
		var finish := String(part.name).get_slice("_", 1)
		var row: Dictionary = sheet.finishes.get(finish, {"kind": "trim"})
		if row.kind == "inside": continue
		var kind: int = KINDS.get(row.kind, 0)
		# Only the finish called paint takes the car's own colour. A white roof stays white, unless `also` says otherwise.
		if row.kind == "paint" and finish != "paint": kind = 10
		if row.kind == "lamp":
			kind = lamp_kind(finish, sheet.get("lights", {}).get("own_turns", []), sheet.finishes.has("brake"))
		if row.kind == "glass" and finish != "windscreen" and sheet.get("lights", {}).has("saloon"): kind = 11
		# Clear covers of lamps would hide them.
		if row.kind == "glass" and (row.get("lamp", false) or row.get("passes", 0.0) > 0.8): continue
		var arrays := part.mesh.get_surface_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var seen = arrays[Mesh.ARRAY_COLOR]
		var own := Color(row.get("pigment", "#202020")) if row.get("pigment", "#202020") is String else Color(0.1, 0.1, 0.1)
		var look := PackedByteArray([roundi(row.get("rough", 0.5) * 255), roundi(row.get("metal", 0.0) * 255), kind, slots.find(finish) + 1])
		var from := at.size()
		at.append_array(points)
		out.append_array(arrays[Mesh.ARRAY_NORMAL])
		var same := PackedInt32Array()
		same.resize(points.size())
		same.fill(look.decode_s32(0))
		looks.append_array(same.to_byte_array())
		for i in points.size():
			own.a = seen[i].r if seen else 1.0
			shade.append(own)
		for i in arrays[Mesh.ARRAY_INDEX]: index.append(from + i)
	root.free()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_NORMAL] = out
	arrays[Mesh.ARRAY_COLOR] = shade
	arrays[Mesh.ARRAY_CUSTOM0] = looks
	arrays[Mesh.ARRAY_INDEX] = index
	return _surface(arrays)


# On Compatibility the packed material lost its lamp and paint channels in a
# MultiMesh. Expand only there, keeping the compact layout on Vulkan and Metal.
static func _surface(arrays: Array) -> ArrayMesh:
	var format := Mesh.ARRAY_CUSTOM_RGBA8_UNORM
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		format = Mesh.ARRAY_CUSTOM_RGBA_FLOAT
		if arrays[Mesh.ARRAY_CUSTOM0] is PackedByteArray:
			var values := PackedFloat32Array()
			for byte in arrays[Mesh.ARRAY_CUSTOM0]: values.append(byte / 255.0)
			arrays[Mesh.ARRAY_CUSTOM0] = values
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


## Every drawn frame: begin, put and sign_ all that are there, finish.
func begin() -> void:
	written = 0
	for folder in models:
		models[folder].rows.clear()
		models[folder].mids.clear()
		models[folder].thrown.clear()
		models[folder].hulls.clear()
	for part: Part in _busy: part.rows.clear()
	_signs.clear()
	_feet.clear()


## `near`: the richer copy, mid.glb.bin, if the folder has one. `lamps` adds up what is lit, of LIT. `also`: colours of other finishes, or "same" for the paint's. In its place FINE, PLAIN or SHADE.
## `shadow`: whether it throws one, and `plain`: that of its hull, as PLAIN always does.
func put(folder: String, at: Transform3D, paint: Color, lamps := 0, also = {}, shadow := true, plain := false, near := false) -> void:
	var how: int = also if also is int else FINE
	if shadow or how == SHADE: throw(folder, at, plain or how == PLAIN)
	if how == SHADE: return
	# A hundred metres off nobody sees it.
	if how == FINE and models[folder].foot != null: (_feet if _now == null else _now.feet).append([at, models[folder].foot])
	_go(folder, "mids" if near and models[folder].mid else "rows", [at, paint, lamps, _coats(folder, also) if also is Dictionary and also else 0], at.origin)


func _go(folder: String, list: String, row, at: Vector3) -> void:
	if _now != null:
		_now[list].append(row)
		return
	var model: Dictionary = models[folder]
	model[list].append(row)
	# Some hundred times a frame, so it looks itself before it asks.
	var part: Part = model.parts[list].get(Vector2i(roundi(at.x / stretch), roundi(at.z / stretch)))
	if part == null: part = _part(folder, list, at)
	if part.rows.is_empty(): _busy[part] = true
	part.rows.append(row)


# The draw that holds whoever stands there.
func _part(folder: String, list: String, at: Vector3) -> Part:
	var model: Dictionary = models[folder]
	var where := Vector2i(roundi(at.x / stretch), roundi(at.z / stretch))
	var part: Part = model.parts[list].get(where)
	if part: return part
	part = Part.new()
	part.folder = folder
	part.list = list
	part.where = where
	part.long = model.long
	if list == "rows" or list == "mids": part.say = told
	var like: MultiMeshInstance3D = model[LISTS[list]]
	part.node = model.spare[list].pop_back() if model.spare[list] else _twin(like, like.multimesh.mesh)
	part.node.visible = true
	model.parts[list][where] = part
	return part


func _stir(part: Part) -> void:
	part.changed = true
	_busy[part] = true


## Until done(), put() and sign_() speak of one vehicle that stands, and stays as it is.
func hold(folder: String, id) -> void:
	let(id)
	_now = {"folder": folder, "rows": [], "mids": [], "thrown": [], "hulls": [], "signs": [], "feet": []}
	_held[id] = _now


func done() -> void:
	for list: String in LISTS:
		models[_now.folder].kept[list].append_array(_now[list])
		for row in _now[list]:
			var part := _part(_now.folder, list, row.origin if row is Transform3D else row[0].origin)
			part.kept.append(row)
			_stir(part)
	_signs_kept.append_array(_now.signs)
	_feet_kept.append_array(_now.feet)
	_touched = true
	_now = null


## It does not stand there any more.
func let(id) -> void:
	if not _held.has(id): return
	var one: Dictionary = _held[id]
	_held.erase(id)
	for list: String in LISTS:
		_take(models[one.folder].kept[list], one[list])
		for row in one[list]:
			var part := _part(one.folder, list, row.origin if row is Transform3D else row[0].origin)
			_take(part.kept, [row])
			_stir(part)
	_take(_signs_kept, one.signs)
	_take(_feet_kept, one.feet)
	_touched = true


# The last one goes where the one that leaves was, so that nobody else has to be written again.
static func _take(from: Array, rows: Array) -> void:
	for row in rows:
		var i := from.find(row)
		from[i] = from[-1]
		from.pop_back()


## The shadow of a whole vehicle of that folder. A light copy throws its own: see `put`. `plain`: that of its hull, for one so far off that nobody sees the difference.
func throw(folder: String, at: Transform3D, plain := false) -> void:
	_go(folder, "hulls" if plain else "thrown", at, at.origin)


## The same shape with one corner in each place, and there the mean of all the ways that it faces. A copy has several where two finishes or the two sides of a crease meet, and the shadow, which is
## drawn a little in along them, opened there in cracks that let the sun through. `filled`: with a smaller hull inside, which stops the light at joints whose corners do not meet, and where a clear
## pane was left out. Not for two wheels, through which one sees.
static func sealed(mesh: ArrayMesh, filled := false, inside: ArrayMesh = null) -> ArrayMesh:
	var from := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
	var at := PackedVector3Array()
	var sums := PackedVector3Array()
	var which := {}
	var to := PackedInt32Array()
	for i in points.size():
		var p := points[i]
		if not which.has(p):
			which[p] = at.size()
			at.append(p)
			sums.append(Vector3.ZERO)
		to.append(which[p])
		sums[which[p]] += normals[i]
	for i in sums.size():
		# Both sides of a thin sheet in one place cancel out: that corner stays where it is.
		sums[i] = sums[i].normalized() if sums[i].length() > 0.05 else Vector3.ZERO
	var index := PackedInt32Array()
	for i: int in from[Mesh.ARRAY_INDEX]: index.append(to[i])
	if filled:
		var box := mesh.get_aabb()
		var foot := Vector3(0, box.position.y + box.size.y * 0.3, box.get_center().z)
		for p: Vector3 in (inside if inside else hull(mesh)).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			index.append(at.size())
			at.append(foot + (p - foot) * Vector3(0.82, 0.8, 0.93))
			sums.append(Vector3.ZERO)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_NORMAL] = sums
	arrays[Mesh.ARRAY_INDEX] = index
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


## A vehicle as its shadow has it from far off: twelve slices along its length, each as wide and high as what lies in it. Three hundred light copies of 2,500 to 15,000 triangles, drawn into four
## shadow maps, were two thirds of all shadows in a street, and most of them stood 100 m away.
static func hull(mesh: ArrayMesh) -> ArrayMesh:
	const MANY := 12
	var body := mesh.surface_get_arrays(0)
	var at: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = body[Mesh.ARRAY_INDEX]
	var box := mesh.get_aabb()
	var high := box.position.y + box.size.y * 0.55
	# Of each slice: foot, top, half width below and half width above.
	var rows := []
	for i in MANY: rows.append([INF, -INF, 0.0, 0.0])
	var say := func(p: Vector3) -> void:
		var row: Array = rows[clampi(int((p.z - box.position.z) / box.size.z * MANY), 0, MANY - 1)]
		row[0] = minf(row[0], p.y)
		row[1] = maxf(row[1], p.y)
		if p.y < high: row[2] = maxf(row[2], absf(p.x))
		else: row[3] = maxf(row[3], absf(p.x))
	# Large panels have no corner in some slices, so their edges are asked on the way.
	for i in range(0, index.size(), 3):
		for k in 3:
			var a := at[index[i + k]]
			var b := at[index[i + (k + 1) % 3]]
			var steps := clampi(ceili(absf(a.z - b.z) / box.size.z * MANY * 2.0), 1, MANY * 2)
			for s in steps: say.call(a.lerp(b, s / float(steps)))
	var out := PackedVector3Array()
	var ring := func(row: Array, z: float) -> Array:
		if row[0] == INF: return []
		var middle := clampf(high, row[0], row[1])
		var up: float = row[3] if row[3] > 0.0 else row[2]
		return [Vector3(-row[2], row[0], z), Vector3(row[2], row[0], z), Vector3(row[2], middle, z), Vector3(up, row[1], z), Vector3(-up, row[1], z), Vector3(-row[2], middle, z)]
	var face := func(a: Vector3, b: Vector3, c: Vector3) -> void: out.append_array(PackedVector3Array([a, b, c]))
	var last := []
	for i in MANY:
		# Between two slices the hull steps, as a bonnet does before a cabin.
		var from: float = box.position.z + box.size.z * i / MANY
		var one: Array = ring.call(rows[i], from + box.size.z * 0.5 / MANY)
		if one.is_empty(): continue
		if last.is_empty():
			for k in range(1, 5): face.call(one[0], one[k], one[k + 1])
		else:
			for k in 6:
				face.call(last[k], one[k], one[(k + 1) % 6])
				face.call(last[k], one[(k + 1) % 6], last[(k + 1) % 6])
		last = one
	for k in range(1, 5): face.call(last[0], last[k + 1], last[k])
	# To the very ends.
	for i in out.size():
		if out[i].z < box.position.z + box.size.z * 0.75 / MANY: out[i].z = box.position.z
		elif out[i].z > box.end.z - box.size.z * 0.75 / MANY: out[i].z = box.end.z
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out
	var normals := PackedVector3Array()
	normals.resize(out.size())
	arrays[Mesh.ARRAY_NORMAL] = normals
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


## A plate with its middle at `at`, its face towards +Z. One that `glows` is a display.
func sign_(at: Transform3D, size: Vector2, picture, glows := false) -> void:
	if _cells.has(picture): (_signs if _now == null else _now.signs).append([at.scaled_local(Vector3(size.x, size.y, 1.0)), _cells[picture] + Color(0, 0, 1.0 if glows else 0.0, 0)])


func finish() -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task): _wait()
	# Nobody else sees them, so between two pictures they may stand where they were.
	var posing: bool = picture != null and not picture.whole()
	for part: Part in _busy.keys():
		_lay(part.node, part.kept, part.rows, part.long, part.changed, part.say)
		part.changed = false
		if part.rows: continue
		_busy.erase(part)
		if part.kept: continue
		# Nobody is left there. The next stretch takes the node.
		part.node.visible = false
		models[part.folder].spare[part.list].append(part.node)
		models[part.folder].parts[part.list].erase(part.where)
	if posing: for folder in models: _pose(models[folder])
	_write(_plates, _signs_kept, _signs, _touched, func(row): return row[1])
	_write(_foot, _feet_kept, _feet, _touched, func(row): return row[1])
	_touched = false


func _lay(node: MultiMeshInstance3D, kept: Array, rows: Array, long: float, changed: bool, say := Callable()) -> void:
	if _write(node, kept, rows, changed, say): _bound(node, kept, rows, long, changed, say.is_valid())


# Those that stand come first, and of them only those are written whose place on the card has another. After them come all others. False if there was nothing to write. Rows are transforms, or
# begin with one if `say` tells the rest.
func _write(node: MultiMeshInstance3D, kept: Array, rows: Array, changed: bool, say := Callable()) -> bool:
	var many := node.multimesh
	var from := kept.size()
	var count := from + rows.size()
	if many.instance_count < count:
		# Room for more is made in steps, since it empties the buffer.
		many.instance_count = count + 8
		_card.erase(node)
		changed = true
	if many.visible_instance_count != count: many.visible_instance_count = count
	elif rows.is_empty() and not changed: return false
	if changed:
		var there: Array = _card.get(node, [])
		for i in from:
			if i < there.size() and is_same(there[i], kept[i]): continue
			_tell(many, i, kept[i], say)
		_card[node] = kept.duplicate()
	for i in rows.size(): _tell(many, from + i, rows[i], say)
	return true


func _tell(many: MultiMesh, i: int, row, say: Callable) -> void:
	written += 1
	if say.is_null(): many.set_instance_transform(i, row)
	else:
		many.set_instance_transform(i, row[0])
		if many.use_colors: many.set_instance_color(i, Color.WHITE)
		many.set_instance_custom_data(i, say.call(row))


# The engine asks for each eye and each of its shadow maps whether a node reaches into it, by the node's box and not by that of each vehicle in it. Told how far those really stand, it leaves out a
# street behind the camera, and the far maps skip the near ones. `told_`: rows begin with their transform.
func _bound(node: MultiMeshInstance3D, kept: Array, all: Array, long: float, changed: bool, told_: bool) -> void:
	if kept.is_empty() and all.is_empty(): return
	if changed and kept: _boxes[node] = _round(kept, told_)
	var box: AABB = _boxes[node] if kept else _round(all, told_)
	if kept and all: box = box.merge(_round(all, told_))
	node.custom_aabb = box.grow(long)


static func _round(rows: Array, told_: bool) -> AABB:
	var least: Vector3 = rows[0][0].origin if told_ else rows[0].origin
	var most := least
	for row in rows:
		var at: Vector3 = row[0].origin if told_ else row.origin
		least = least.min(at)
		most = most.max(at)
	return AABB(least, most - least)


# What the shader is told of one car.
static func told(row: Array) -> Color: return Color(row[1].srgb_to_linear(), row[2] + row[3] * SET)

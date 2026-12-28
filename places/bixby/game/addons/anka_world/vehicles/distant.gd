extends Node3D
## Vehicles some way off: all of one folder are one draw, each with its own paint, lamps and number. For streets/fleet.gd.
##
##   distant.add("res://assets/cars/van")                       # far.glb.bin by tools/vehicles/far.py, or drawn by hand
##   distant.begin()
##   distant.put("res://assets/cars/van", at, Color("#804020"), distant.LIT.on | distant.LIT.slow)
##   distant.finish()
##
## A car a hundred metres off is a few pixels high: `put` it as PLAIN, and it is drawn from `plain.glb.bin`, with a fifth of its triangles. As SHADE only its shadow is there, for a whole
## car that throws none of its own: hundreds of thousands of triangles are a lot for a shadow. As CAST the same with those few triangles, for cars that stand in rows: a sun with four
## steps draws every one of them four times. `throws` takes the FINE ones' own away.

const Look := preload("distant.gdshader")
const Plate := preload("distant_plate.gdshader")
enum {FINE, PLAIN, SHADE, CAST}
## Where a corner's finish and colour are written: eight bytes in two pairs of texture coordinates, two bytes a number (a + b / 256).
## They were a custom channel and the corner's colour, neither of which the Compatibility renderer hands to a shader of many instances:
## every car was black there.
const LOOKS := "uv"
const LIT := {"on": 1, "slow": 2, "left": 4, "right": 8, "beam": 16}
const KINDS := {"paint": 1, "glass": 2}
# Finishes of kind "lamp", by the start of their names.
const LAMPS := {"drl": 3, "beam": 8, "reverse": 9, "tail": 4, "turn-l": 5, "turn-fl": 5, "turn-rl": 5, "turn-r": 6, "turn-fr": 6, "turn-rr": 6, "brake": 7}
const CELL := Vector2i(128, 64)
const ACROSS := 8

var models := {}
var _plates := MultiMeshInstance3D.new()
var _cells := {}
var _signs := []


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


## False if that folder has no far copy.
func add(folder: String) -> bool:
	if models.has(folder): return true
	var file := folder.path_join("far.glb.bin")
	if not FileAccess.file_exists(file): return false
	var sheet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("sheet.json")))
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_custom_data = true
	node.multimesh.mesh = whole(file, sheet)
	node.material_override = ShaderMaterial.new()
	node.material_override.shader = Look
	# They are where their transforms say, which the engine would have to add up each frame.
	node.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	add_child(node)
	models[folder] = {"node": node, "rows": []}
	return true


## The same model drawn another way. Made when the first one is wanted, the plain one in some hundredths of a second: ask behind a curtain, and nobody waits.
func other(folder: String, how: int) -> Dictionary:
	var key: String = folder + ["", " plain", " shade", " cast"][how]
	if not models.has(key):
		var near: MultiMeshInstance3D = models[folder].node
		var node := near.duplicate()
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.use_custom_data = true
		# The same mesh throws the shadow, if it is drawn that way as well.
		var twin := folder + (" cast" if how == PLAIN else " plain")
		if how == SHADE: node.multimesh.mesh = near.multimesh.mesh
		elif models.has(twin): node.multimesh.mesh = models[twin].node.multimesh.mesh
		elif FileAccess.file_exists(folder.path_join("plain.glb.bin")): node.multimesh.mesh = whole(folder.path_join("plain.glb.bin"), JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("sheet.json"))))
		else: node.multimesh.mesh = simplified(near.multimesh.mesh)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if how == PLAIN else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(node)
		models[key] = {"node": node, "rows": []}
	return models[key]


## Whether those of that folder that are drawn FINE throw a shadow of their own.
func throws(folder: String, on: bool) -> void:
	models[folder].node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# Two numbers of 0 to 255 in one.
static func _two(a: float, b: float) -> float:
	return float(clampi(roundi(a), 0, 255)) + clampi(roundi(b), 0, 255) / 256.0


## For a folder without a plain copy: the same mesh with fewer triangles, down to about `share` of them, but no further than it keeps its size.
static func simplified(mesh: ArrayMesh, share := 0.1) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "", mesh.surface_get_format(0))
	maker.generate_lods(60.0, 25.0, [])
	var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var best := all
	for i in maker.get_surface_lod_count(0):
		var some := maker.get_surface_lod_indices(0, i)
		var box := AABB(at[some[0]], Vector3.ZERO)
		for k in some: box = box.expand(at[k])
		# After the first the next may be the car without its wheels or its boot. A third of a metre is a mirror.
		if i == 0 or (some.size() > all.size() * share * 0.7 and box.size.distance_to(mesh.get_aabb().size) < 0.3): best = some
	# Only the corners it still uses: the others are memory for nothing.
	var to := PackedInt32Array()
	to.resize(arrays[Mesh.ARRAY_VERTEX].size())
	to.fill(-1)
	var kept := PackedInt32Array()
	for i in best.size():
		var from := best[i]
		if to[from] < 0:
			to[from] = kept.size()
			kept.append(from)
		best[i] = to[from]
	for what in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var every = arrays[what]
		var some = every.duplicate()
		some.resize(kept.size())
		for i in kept.size(): some[i] = every[kept[i]]
		arrays[what] = some
	arrays[Mesh.ARRAY_TANGENT] = null
	arrays[Mesh.ARRAY_INDEX] = best
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## The pictures that plates may show, for `sign_`.
func plates(pictures: Array) -> void:
	_cells.clear()
	if pictures.is_empty(): return
	var down := ceili(pictures.size() / float(ACROSS))
	var page := Image.create(CELL.x * ACROSS, CELL.y * down, false, Image.FORMAT_RGB8)
	for i in pictures.size():
		var one: Image = (pictures[i].get_image() if pictures[i] is Texture2D else pictures[i]).duplicate()
		one.clear_mipmaps()
		one.convert(Image.FORMAT_RGB8)
		one.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
		page.blit_rect(one, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % ACROSS, i / ACROSS) * CELL)
		_cells[pictures[i]] = Color(i % ACROSS, i / ACROSS, 0, 0)
	page.generate_mipmaps()
	_plates.material_override.set_shader_parameter("plates", ImageTexture.create_from_image(page))
	_plates.material_override.set_shader_parameter("cells", Vector2(ACROSS, down))


## Its light copy and its plain one, for whoever wants them in memory before the first car comes, or while no car is there. All cars of a folder share them, wherever they stand.
static func kept(folder: String) -> Array:
	var sheet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("sheet.json")))
	return ["far.glb.bin", "plain.glb.bin"].map(func(name): return folder.path_join(name)).filter(FileAccess.file_exists).map(func(path): return whole(path, sheet))


# path -> weakref of its mesh
static var _read := {}


## Every part and finish of a file in one surface, for distant.gdshader. The same mesh for everybody, as long as somebody has it.
static func whole(path: String, sheet: Dictionary) -> ArrayMesh:
	var there: ArrayMesh = _read[path].get_ref() if _read.has(path) else null
	if there == null:
		there = _whole(path, sheet)
		_read[path] = weakref(there)
	return there


static func _whole(path: String, sheet: Dictionary) -> ArrayMesh:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var error := doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state)
	assert(error == OK, path)
	var root := doc.generate_scene(state)
	var at := PackedVector3Array()
	var out := PackedVector3Array()
	var looks := PackedVector2Array()
	var kinds := PackedVector2Array()
	var index := PackedInt32Array()
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var finish := String(part.name).get_slice("_", 1)
		var row: Dictionary = sheet.finishes.get(finish, {"kind": "trim"})
		if row.kind == "inside": continue
		var kind: int = KINDS.get(row.kind, 0)
		# Only the finish called paint takes the car's own colour. A white roof stays white.
		if row.kind == "paint" and finish != "paint": kind = 10
		if row.kind == "lamp":
			for name in LAMPS:
				if finish.begins_with(name): kind = LAMPS[name]
		# Clear covers of lamps would hide them.
		if row.kind == "glass" and (row.get("lamp", false) or row.get("passes", 0.0) > 0.8): continue
		var arrays := part.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var seen = arrays[Mesh.ARRAY_COLOR]
		var own := Color(row.get("pigment", "#202020")) if row.get("pigment", "#202020") is String else Color(0.1, 0.1, 0.1)
		var look := Vector2(_two(row.get("rough", 0.5) * 255.0, row.get("metal", 0.0) * 255.0), _two(kind, row.get("flake", 0.0) * 255.0))
		var from := at.size()
		at.append_array(points)
		out.append_array(arrays[Mesh.ARRAY_NORMAL])
		for i in points.size():
			looks.append(look)
			kinds.append(Vector2(_two(own.r * 255.0, own.g * 255.0), _two(own.b * 255.0, (seen[i].r if seen else 1.0) * 255.0)))
		for i in arrays[Mesh.ARRAY_INDEX]: index.append(from + i)
	root.free()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_NORMAL] = out
	arrays[Mesh.ARRAY_TEX_UV] = looks
	arrays[Mesh.ARRAY_TEX_UV2] = kinds
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Every drawn frame: begin, put and sign_ all that are there, finish.
func begin() -> void:
	for folder in models: models[folder].rows.clear()
	_signs.clear()


## `lamps` adds up what is lit, of LIT. `how` is FINE, PLAIN, SHADE or CAST.
func put(folder: String, at: Transform3D, paint: Color, lamps := 0, how := FINE) -> void:
	(other(folder, how) if how else models[folder]).rows.append([at, paint, lamps])


## A plate with its middle at `at`, its face towards +Z.
func sign_(at: Transform3D, size: Vector2, picture) -> void:
	if _cells.has(picture): _signs.append([at.scaled_local(Vector3(size.x, size.y, 1.0)), _cells[picture]])


func finish() -> void:
	for folder in models:
		var rows: Array = models[folder].rows
		var to := _room(models[folder].node.multimesh, rows.size())
		for i in rows.size():
			var coat: Color = rows[i][1].srgb_to_linear()
			coat.a = rows[i][2]
			to.set_instance_transform(i, rows[i][0])
			to.set_instance_custom_data(i, coat)
	var to := _room(_plates.multimesh, _signs.size())
	for i in _signs.size():
		to.set_instance_transform(i, _signs[i][0])
		to.set_instance_custom_data(i, _signs[i][1])


# Room for more is made in steps, since it empties the buffer.
static func _room(of: MultiMesh, count: int) -> MultiMesh:
	if of.instance_count < count: of.instance_count = count + 8
	of.visible_instance_count = count
	return of

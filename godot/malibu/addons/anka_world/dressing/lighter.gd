extends RefCounted
## The lighter copies of a model's meshes for distance, kept in a file beside it. Making them takes a browser one to three tenths of a second for each car, every time the game starts;
## reading them takes a few milliseconds.
##
##   body.glb.bin  ->  body.lighter.bin       godot --headless --path GAME --script res://addons/anka_world/dressing/lighter_files.gd -- FOLDER ...
##
## bodywork.gd reads them by itself. A model without such a file, or with one of another model, gets its copies made as before.


static func beside(path: String) -> String: return path.trim_suffix(".bin").trim_suffix(".glb") + ".lighter.bin"


## Makes them. False if this model's own corners were changed on the way, for then they do not fit what the file holds.
static func make(mesh: ImporterMesh) -> bool:
	var count := range(mesh.get_surface_count()).map(func(i): return mesh.get_surface_arrays(i)[Mesh.ARRAY_VERTEX].size())
	mesh.generate_lods(25.0, 60.0, [])
	return count == range(mesh.get_surface_count()).map(func(i): return mesh.get_surface_arrays(i)[Mesh.ARRAY_VERTEX].size())


static func write(path: String, meshes: Array) -> bool:
	var out := []
	for mesh: ImporterMesh in meshes:
		if mesh.get_blend_shape_count() or not make(mesh): return false
		out.append(range(mesh.get_surface_count()).map(func(i): return range(mesh.get_surface_lod_count(i)).map(func(k): return [mesh.get_surface_lod_size(i, k), mesh.get_surface_lod_indices(i, k)])))
	var file := FileAccess.open(beside(path), FileAccess.WRITE)
	return file != null and file.store_var({"of": _mark(FileAccess.get_file_as_bytes(path)), "meshes": out})


## What was kept for this model, or [].
static func read(path: String, bytes: PackedByteArray) -> Array:
	if not FileAccess.file_exists(beside(path)): return []
	var file := FileAccess.open(beside(path), FileAccess.READ)
	var kept: Variant = file.get_var()
	return kept.meshes if kept is Dictionary and kept.get("of") == _mark(bytes) else []


static func give(mesh: ImporterMesh, kept: Array) -> bool:
	if kept.size() != mesh.get_surface_count() or mesh.get_blend_shape_count(): return false
	var rows := range(kept.size()).map(func(i): return [mesh.get_surface_primitive_type(i), mesh.get_surface_arrays(i), kept[i], mesh.get_surface_material(i), mesh.get_surface_name(i), mesh.get_surface_format(i)])
	mesh.clear()
	for row in rows:
		var lods := {}
		for one in row[2]: lods[one[0]] = one[1]
		mesh.add_surface(row[0], row[1], [], lods, row[3], row[4], row[5])
	return true


# Tells a model that was made again.
static func _mark(bytes: PackedByteArray) -> Array: return [bytes.size(), hash(bytes)]


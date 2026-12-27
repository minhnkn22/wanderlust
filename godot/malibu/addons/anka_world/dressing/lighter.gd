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
	var body := var_to_bytes({"of": _mark(FileAccess.get_file_as_bytes(path)), "meshes": out})
	return file != null and file.store_64(hash(body)) and file.store_buffer(body)


## What was kept for this model, or [] if there is nothing, or it is damaged, or of another model.
static func read(path: String, bytes: PackedByteArray) -> Array:
	var all := FileAccess.get_file_as_bytes(beside(path)) if FileAccess.file_exists(beside(path)) else PackedByteArray()
	if all.size() < 16 or all.decode_u64(0) != hash(all.slice(8)): return []
	var kept: Variant = bytes_to_var(all.slice(8))
	return kept.meshes if kept is Dictionary and kept.get("of") == _mark(bytes) and kept.get("meshes") is Array else []


## Takes the copies over. False, and the mesh is as it was, if they do not fit.
static func give(mesh: ImporterMesh, kept: Variant) -> bool:
	if not kept is Array or kept.size() != mesh.get_surface_count() or mesh.get_blend_shape_count(): return false
	for surface in kept:
		if not surface is Array or not surface.all(func(one): return one is Array and one.size() == 2 and one[0] is float and one[1] is PackedInt32Array and one[1].size() % 3 == 0): return false
	var rows := range(kept.size()).map(func(i): return [mesh.get_surface_primitive_type(i), mesh.get_surface_arrays(i), kept[i], mesh.get_surface_material(i), mesh.get_surface_name(i), mesh.get_surface_format(i)])
	mesh.clear()
	for row in rows:
		var lods := {}
		for one in row[2]: lods[one[0]] = one[1]
		mesh.add_surface(row[0], row[1], [], lods, row[3], row[4], row[5])
	return true


# Tells a model that was made again.
static func _mark(bytes: PackedByteArray) -> Array: return [bytes.size(), hash(bytes)]


extends SceneTree
## Packs imported meshes of a disposable COPY of a project for phones:
##   godot --headless --path COPY --script /path/to/tools/play/thin.gd -- res://art/buildings [res://art/props ...]
## Keeps the same points, triangles, materials and LODs in roughly half the
## graphics memory: vertex attributes compress from 40 to 24 bytes per vertex
## and the duplicate shadow_mesh copy is dropped so shadows draw from the main mesh.


func _init() -> void:
	var dirs := OS.get_cmdline_user_args()
	if dirs.is_empty():
		printerr("Usage: godot --headless --path COPY --script thin.gd -- res://folder [res://folder ...]")
		quit(1)
		return
	var scenes := 0
	var before := 0
	var after := 0
	for raw in dirs:
		var dir := raw if raw.ends_with("/") else raw + "/"
		if not DirAccess.dir_exists_absolute(dir):
			push_error("thin.gd: missing directory " + raw)
			quit(1)
			return
		for model in _models(dir):
			var facts := ConfigFile.new()
			if facts.load(model + ".import") != OK: continue
			var path: String = facts.get_value("remap", "path", "")
			if path.is_empty(): continue
			var loaded := load(path)
			if not (loaded is PackedScene): continue
			var root: Node = (loaded as PackedScene).instantiate()
			for it in _meshes(root):
				var was := it.mesh as ArrayMesh
				if was == null: continue
				before += _weight(was)
				if not _is_thin(was): it.mesh = _thin(was)
				after += _weight(it.mesh)
			var packed := PackedScene.new()
			if packed.pack(root) != OK or ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS) != OK:
				push_error("thin.gd: could not write " + path)
				root.free()
				quit(1)
				return
			root.free()
			scenes += 1
	print("thin.gd: %d scenes, %d -> %d bytes (%d MB -> %d MB)" % [scenes, before, after, before >> 20, after >> 20])
	quit()


func _models(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".glb") or file.ends_with(".gltf"):
			out.append(dir + file)
	for sub in DirAccess.get_directories_at(dir):
		if sub.begins_with("."): continue
		out.append_array(_models(dir + sub + "/"))
	return out


func _meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if root is MeshInstance3D: out.append(root)
	for child in root.find_children("*", "MeshInstance3D", true, false):
		out.append(child as MeshInstance3D)
	return out


func _is_thin(mesh: ArrayMesh) -> bool:
	return mesh.shadow_mesh == null and range(mesh.get_surface_count()).all(
		func(s: int) -> bool: return mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES != 0
	)


func _thin(was: ArrayMesh) -> ArrayMesh:
	var made := ArrayMesh.new()
	made.resource_name = was.resource_name
	for s in was.get_surface_count():
		var arrays := was.surface_get_arrays(s)
		var flags := was.surface_get_format(s) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
		# Only surfaces with both normals and tangents compress cleanly.
		if arrays[Mesh.ARRAY_NORMAL] != null and arrays[Mesh.ARRAY_TANGENT] != null:
			flags |= Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
		var lods := {}
		var facts := RenderingServer.mesh_get_surface(was.get_rid(), s)
		for level: Dictionary in facts.get("lods", []):
			lods[level.edge_length] = _numbers(level.index_data, facts.vertex_count)
		made.add_surface_from_arrays(was.surface_get_primitive_type(s), arrays, [], lods, flags)
		made.surface_set_name(s, was.surface_get_name(s))
		made.surface_set_material(s, was.surface_get_material(s))
	if made.get_aabb().size.distance_to(was.get_aabb().size) > 0.01:
		push_error("thin.gd: mesh changed size: " + was.resource_name)
	return made


## Up to 65,536 vertices Godot stores LOD indices as uint16.
func _numbers(raw: PackedByteArray, points: int) -> PackedInt32Array:
	if points > 65536: return raw.to_int32_array()
	var out := PackedInt32Array()
	out.resize(raw.size() / 2)
	for i in out.size(): out[i] = raw.decode_u16(i * 2)
	return out


func _weight(mesh: ArrayMesh) -> int:
	var sum := 0
	for m: ArrayMesh in [mesh, mesh.shadow_mesh]:
		if m == null: continue
		for s in m.get_surface_count():
			var facts := RenderingServer.mesh_get_surface(m.get_rid(), s)
			sum += facts.vertex_data.size() + facts.get("attribute_data", PackedByteArray()).size() + facts.index_data.size()
			for level: Dictionary in facts.get("lods", []): sum += level.index_data.size()
	return sum

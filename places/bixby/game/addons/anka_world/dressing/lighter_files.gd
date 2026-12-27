extends SceneTree
# godot --headless --path GAME --script res://addons/anka_world/dressing/lighter_files.gd -- FOLDER ...
# Writes the lighter copies (lighter.gd) beside every model of these folders that is large enough to be worth a file of its own.

const Lighter := preload("lighter.gd")
const WORTH := 20000


func _initialize() -> void:
	var count := 0
	var size := 0
	for folder in OS.get_cmdline_user_args():
		for path in _models(folder):
			var state := GLTFState.new()
			if GLTFDocument.new().append_from_buffer(FileAccess.get_file_as_bytes(path), "", state) != OK: continue
			var meshes: Array = state.get_meshes().map(func(entry): return entry.mesh)
			var corners := 0
			for mesh: ImporterMesh in meshes: for i in mesh.get_surface_count(): corners += mesh.get_surface_arrays(i)[Mesh.ARRAY_VERTEX].size()
			if corners < WORTH or not Lighter.write(path, meshes): continue
			count += 1
			size += FileAccess.get_file_as_bytes(Lighter.beside(path)).size()
	print("Lighter copies of %d models, %.1f MB" % [count, size / 1e6])
	quit()


func _models(path: String) -> Array:
	if path.ends_with(".glb.bin"): return [path]
	var out: Array = Array(DirAccess.get_files_at(path)).filter(func(f): return f.ends_with(".glb.bin")).map(func(f): return path.path_join(f))
	for more in DirAccess.get_directories_at(path): out.append_array(_models(path.path_join(more)))
	return out

extends SceneTree
## Turns every shader file of this project for the simple renderer (simple.gd says why). It writes over them: run it in the copy that goes to the browser, once.
##
##     godot --headless --path COPY --script res://addons/anka_world/display/simple_files.gd
const Simple := preload("simple.gd")

func _init() -> void:
	var files := {}
	_gather("res://", files)
	var given := Simple.calls(files.values())
	var changed := 0
	for path: String in files:
		if path.ends_with("simple.gdshaderinc"): continue
		var code := Simple.turned(files[path], given)
		if code == files[path]: continue
		changed += 1
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(code)
	for f in given:
		if given[f].has(true): print("  ", f, " takes ", "colours alone" if not given[f].has(false) else "colours and other pictures")
	print("Turned %d of %d shader files" % [changed, files.size()])
	quit()


func _gather(folder: String, files: Dictionary) -> void:
	for name in DirAccess.get_files_at(folder):
		if name.get_extension() in ["gdshader", "gdshaderinc"]: files[folder.path_join(name)] = FileAccess.get_file_as_string(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		if not name.begins_with("."): _gather(folder.path_join(name), files)

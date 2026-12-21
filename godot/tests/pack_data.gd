extends SceneTree
# Load with --main-pack and run from an empty directory. Read the staged
# and shipped data through separate absolute and res:// paths.
func inventory(folder: String, prefix := "") -> Dictionary:
	var files := {}
	for name in DirAccess.get_files_at(folder):
		if name.get_extension() in ["bin", "json", "txt"]:
			files[prefix + name] = folder.path_join(name)
	for name in DirAccess.get_directories_at(folder):
		files.merge(inventory(folder.path_join(name), prefix + name + "/"))
	return files


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path():
		printerr("Supply the generated data directory as an absolute path")
		quit(1)
		return
	var source := inventory(args[0])
	var packaged := inventory("res://data")
	if not source.has("world.json") or source.size() != packaged.size():
		printerr("Unexpected project or different data counts ",source.size()," / ",packaged.size())
		quit(1)
		return
	var nested := 0
	for key in source:
		var digest := FileAccess.get_sha256(source[key])
		if digest.is_empty() or not packaged.has(key) or FileAccess.get_sha256(packaged[key]) != digest:
			printerr("Missing or changed packaged data: ",key)
			quit(1)
			return
		if key.begins_with("architecture/"): nested += 1
	if source.has("architecture.json") and nested == 0:
		printerr("Architecture manifest without section data")
		quit(1)
		return
	print("Verified package data ",source.size()," files including ",nested," architectural sections")
	quit()

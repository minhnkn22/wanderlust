extends SceneTree
# godot --headless --script parcel.gd -- FOLDER res://data/people OUT.pck
# Puts a folder into one file that a game takes in later under the name it always had (onward/later.gd, bring).


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var parcel := PCKPacker.new()
	if a.size() != 3 or parcel.pck_start(a[2]) != OK:
		printerr("parcel.gd -- FOLDER res://NAME OUT.pck")
		return quit(1)
	var count := _add(parcel, a[0], a[1])
	var ok: bool = count > 0 and parcel.flush() == OK
	print("%d files of %s in %s" % [count, a[1], a[2].get_file()] if ok else "Nothing was packed")
	quit(0 if ok else 1)


func _add(parcel: PCKPacker, folder: String, name: String) -> int:
	var count := 0
	for file in DirAccess.get_files_at(folder):
		if file.begins_with(".") or parcel.add_file(name.path_join(file), folder.path_join(file)) != OK: continue
		count += 1
	for more in DirAccess.get_directories_at(folder): count += _add(parcel, folder.path_join(more), name.path_join(more))
	return count

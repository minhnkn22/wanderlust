extends SceneTree
## Write the engine's own notices for the private offline archive.


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var f := FileAccess.open(folder.path_join("Godot.txt"), FileAccess.WRITE)
	f.store_line("Godot "+str(Engine.get_version_info().string))
	f.store_line(Engine.get_license_text())
	f.close()
	var notes := FileAccess.open(folder.path_join("Godot-third-party.json"), FileAccess.WRITE)
	notes.store_string(JSON.stringify({"components":Engine.get_copyright_info(),"licenses":Engine.get_license_info()},"  "))
	notes.close()
	quit()

extends SceneTree
# A font as a resource that Godot reads as it lies there. A .woff2 has to be imported first, and every script that shows words fails in a fresh checkout.
#   godot --headless --script tools/fonts.gd -- FONT.woff2 ... FOLDER


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var to := args[args.size() - 1]
	for i in args.size() - 1:
		var font := FontFile.new()
		font.data = FileAccess.get_file_as_bytes(args[i])
		font.generate_mipmaps = false
		var file := to.path_join(args[i].get_file().get_basename() + ".res")
		if font.data.is_empty() or font.get_font_name() == "" or ResourceSaver.save(font, file) != OK:
			printerr("ERROR: no font in ", args[i])
			quit(1)
			return
		print(file, "  ", font.get_font_name(), " ", font.get_font_style_name())
	quit()

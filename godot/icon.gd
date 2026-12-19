extends SceneTree

# Render the web game's own compass at the Mac icon and boot splash sizes.
func _initialize():
	var paths = OS.get_cmdline_user_args()
	var svg = FileAccess.get_file_as_string(paths[0])
	var img = Image.new()
	if img.load_svg_from_string(svg, 1024.0 / 96.0) != OK:
		quit(1)
		return
	if img.save_png(paths[1].path_join("compass.png")) != OK:
		quit(1)
		return
	img.resize(160,160,Image.INTERPOLATE_LANCZOS)
	quit(img.save_png(paths[1].path_join("splash.png")))

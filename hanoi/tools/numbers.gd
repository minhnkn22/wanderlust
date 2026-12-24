extends SceneTree
# How fast the showcase drive runs on this computer: godot --path game --script "$PWD/tools/numbers.gd" -- [--middle | --cheap]
# Stands behind the VF 7 in each view of data/drive.json, lets the place settle, then counts two seconds without waiting for the screen.
# Prints a table and adds it to numbers.txt beside this folder.

const Hud := preload("res://place/hud.gd")


func _initialize() -> void: run.call_deferred()


func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var args := OS.get_cmdline_user_args()
	var level := "cheap" if args.has("--cheap") else "middle" if args.has("--middle") else "full"
	var main = load("res://main.tscn").instantiate()
	main.saves = "user://hanoi-numbers"
	root.add_child(main)
	await process_frame
	var screen := root.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, true)
	var out := PackedStringArray(["", "%s   %s   %s, %d x %d, %s" % [Time.get_datetime_string_from_system(), level, RenderingServer.get_video_adapter_name(), root.size.x, root.size.y, OS.get_processor_name()],
		"%-22s %8s %10s %9s   %s" % ["view", "a second", "95 in 100", "card", "what is drawn"]])
	for view in JSON.parse_string(FileAccess.get_file_as_string("res://data/drive.json")).views:
		main.set_process(false)
		main.show_view(view)
		main.set_process(true)
		for i in 90: await process_frame
		var times := PackedFloat32Array()
		var card := 0.0
		var from := Time.get_ticks_usec()
		var was := from
		while was - from < 2e6 or times.size() < 5:
			await process_frame
			var now := Time.get_ticks_usec()
			times.append((now - was) / 1000.0)
			card += RenderingServer.viewport_get_measured_render_time_gpu(screen)
			was = now
		times.sort()
		out.append("%-22s %8.0f %7.0f ms %6.0f ms   %s" % [view.says, times.size() * 1e6 / (was - from), times[int(times.size() * 0.95)], card / times.size(), Hud.cost(root.get_viewport())])
		print(out[-1])
	var path := ProjectSettings.globalize_path("res://").path_join("../numbers.txt")
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	file.seek_end()
	file.store_string("\n".join(out) + "\n")
	print("Written to ", path.simplify_path())
	# Godot may never close while a task still waits for its turn.
	preload("res://addons/anka_world/threads.gd").settle()
	quit()

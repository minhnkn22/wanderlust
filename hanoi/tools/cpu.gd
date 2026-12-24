extends SceneTree
# Processor time of this process for each frame at the places of data/drive.json, without a screen, whatever else runs on the machine. Reads /proc, so on Linux alone:
#   godot --headless --path game --script $PWD/tools/cpu.gd
# Measure two states at the same time, not one after the other: a busy machine alone makes a third of difference.
func _initialize() -> void: run.call_deferred()
func line(at: String) -> String: return FileAccess.open(at, FileAccess.READ).get_line()
func ticks() -> Vector2:
	var all := line("/proc/self/stat").split(") ")[1].split(" ")
	return Vector2(int(all[11]), int(all[12]))
func main_ticks() -> int:
	var pid := str(OS.get_process_id())
	var all := line("/proc/%s/task/%s/stat" % [pid, pid]).split(") ")[1].split(" ")
	return int(all[11]) + int(all[12])
func run() -> void:
	var main = load("res://main.tscn").instantiate()
	main.saves = "user://hanoi-cpu"
	root.add_child(main)
	await process_frame
	for view in JSON.parse_string(FileAccess.get_file_as_string("res://data/drive.json")).views:
		if view.says.ends_with("night"): continue
		main.set_process(false); main.show_view(view); main.set_process(true)
		for i in 20: await process_frame
		var a := main_ticks(); var b := ticks()
		for i in 60: await process_frame
		print("%-16s main thread %.1f ms, all threads %.1f ms a frame" % [view.says, (main_ticks() - a) * 10.0 / 60, (ticks().x + ticks().y - b.x - b.y) * 10.0 / 60])
	quit()

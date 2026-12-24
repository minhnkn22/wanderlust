extends SceneTree
## How fast it draws while a car crosses the bridge: needs a graphics card. Run with --disable-vsync. Prints milliseconds a frame, on the whole and at worst.
##   $GODOT --path game --disable-vsync --script ../tests/pace.gd -- [seconds]

var main: Node
var times := PackedFloat32Array()
var last := 0
var ready_ := 0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	main.saves = "user://pace"
	root.add_child(main)
	process_frame.connect(step)


func step() -> void:
	var now := Time.get_ticks_usec()
	if ready_ == 0:
		var ride = main.ride
		main.walker.place(ride.car.position + Vector3(1.5, 0, 0))
		ride.enter(main.camera)
		ride.wander()
		ready_ = now
	var gone := (now - ready_) * 1e-6
	if gone > 3.0: times.append((now - last) * 0.001)
	last = now
	var args := OS.get_cmdline_user_args()
	if gone < (float(args[0]) if args else 25.0): return
	process_frame.disconnect(step)
	times.sort()
	var sum := 0.0
	for t in times: sum += t
	print("PACE %d frames, mean %.1f ms, half %.1f, 99 of 100 within %.1f, worst %.1f; %d draws, %.2f M triangles, car at %s" % [times.size(), sum / times.size(), times[times.size() / 2], times[times.size() * 99 / 100], times[-1],
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) * 1e-6, main.ride.car.position])
	quit()

extends SceneTree
## How evenly it draws while a car drives over the end of a stretch into the next, which is read meanwhile: needs a graphics card. Run with --disable-vsync.
##   $GODOT --path game --disable-vsync --script ../tests/seam_pace.gd [-- LINE]
## LINE counts the ends of stretches from the north, 0 by itself.

const SECONDS := 32.0
# At this second the next stretch is let go, so that it has to be fetched again in sight.
const AGAIN := 4.0
var main: Node
var times := PackedFloat32Array()
var last := 0
var begun := 0
var was := {}
var next := ""
var over := 0.0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	# Never where an earlier run ended.
	main.saves = OS.get_cache_dir().path_join("bixby-pace-%d/game" % OS.get_process_id())
	root.add_child(main)
	process_frame.connect(step)


func step() -> void:
	var now := Time.get_ticks_usec()
	var road = main.road
	if begun == 0:
		# In the lane that goes on, half a minute before the line.
		var args := OS.get_cmdline_user_args()
		var line := int(args[0]) if args else 0
		if line < 0 or line + 1 >= road.list.size(): return fail("There is no line %d" % line)
		next = road.list[line + 1].id
		if line: main.open_at(road.list[line].id, Vector3.ZERO)
		var net = road.here.net
		var on: Dictionary = net.nearest(Vector3(9, 170.7, 1590), Vector3(0, 0, 1)) if line == 0 else before(net, road.onward())
		if on.is_empty() or on.get("lane", -1) < 0: return fail("No lane leads to line %d" % line)
		main.ride.set_down(Transform3D(Basis.looking_at(net.way(on.lane, on.s) * Vector3(1, 0, 1)), net.point(on.lane, on.s)))
		main.walker.place(main.ride.car.position + Vector3(1.5, 0, 0))
		main.ride.enter(main.camera)
		if not main.go_on(): return fail("The car finds no way")
		road.fill(main.ride.car.position)
		begun = Time.get_ticks_usec()
		last = begun
		return
	var gone := (now - begun) * 1e-6
	var took := (now - last) * 0.001
	last = now
	if gone > 1.0: times.append(took)
	if over == 0.0 and road.here.id == next: over = gone
	var is_ := {"here": road.here.id, "there": road.stretches.keys(), "seen": road.stretches.values().map(func(one): return one.visible), "reads": road._task >= 0}
	if took > 34.0 or str(is_) != str(was): print("%.2f s %.0f ms %s at %.0f m/s" % [gone, took, is_, main.ride.driver.speed()])
	was = is_
	if gone > AGAIN and gone - took * 0.001 <= AGAIN: road._leave(next)
	if gone < SECONDS: return
	if over == 0.0: return fail("It never came to %s, but stands in %s" % [next, road.here.id])
	process_frame.disconnect(step)
	times.sort()
	var sum := 0.0
	for t in times: sum += t
	print("SEAM PACE over the line after %.0f s, %d frames, mean %.1f ms, 99 of 100 within %.1f, worst %.1f; %d draws, %.2f M triangles, %.0f MB of textures, %.0f MB of meshes, %.0f MB of memory" % [over, times.size(), sum / times.size(), times[times.size() * 99 / 100], times[-1],
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) * 1e-6, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, OS.get_static_memory_usage() / 1048576.0])
	leave(0)


func fail(why: String) -> void:
	process_frame.disconnect(step)
	push_error(why)
	leave(1)


func leave(code: int) -> void:
	if DirAccess.dir_exists_absolute(main.saves.get_base_dir()):
		for file in DirAccess.get_files_at(main.saves.get_base_dir()): DirAccess.remove_absolute(main.saves.get_base_dir().path_join(file))
		DirAccess.remove_absolute(main.saves.get_base_dir())
	quit(code)


# Seven hundred metres before a point of the road, in the widest road's lane that leads there.
func before(net, to: Vector3) -> Dictionary:
	var best := {"away": INF}
	for id in net.lanes.size():
		if net.is_turn(id) or net.lanes[id].kind != "primary": continue
		for i in int(net.length(id) / 5.0):
			var p: Vector3 = net.point(id, i * 5.0)
			var off := absf(p.distance_to(to) - 700.0)
			if off < best.away and net.way(id, i * 5.0).dot(to - p) > 0.0: best = {"away": off, "lane": id, "s": i * 5.0}
	return best

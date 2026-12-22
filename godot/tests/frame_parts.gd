extends SceneTree
# What each part of a view costs. Parts are switched off one at a time,
# alternating with the whole picture inside one run so drift cancels. Parts
# overlap, so they don't add up to the whole. Metal has no GPU timers: this is
# the mean uncapped frame, and wants an otherwise idle machine.
#   godot --path PROJECT --script frame_parts.gd -- --capture-trial [--economy]
#     [--views wheel,pier]
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
const Pace = preload("res://addons/anka_world/lab/pace.gd")
const FRAMES := 30
const SETTLE := 6
var scene
var target: SubViewport
var hidden := []
var whole := 0
var part_now := ""


func _initialize():
	run.call_deferred()


func hide(nodes: Array) -> void:
	for node in nodes:
		if node and node.visible:
			node.visible = false
			hidden.append(node)


func lights(kinds: Array) -> Array:
	return scene.find_children("*", "Light3D", true, false).filter(func(l): return l.get_class() in kinds)


# Everything that reappears by itself each frame is hidden again in time().
func off(part: String) -> void:
	part_now = part
	match part:
		"mirrors": for v in scene.mirrors.views: v.viewport.get_parent().remove_child(v.viewport)
		"sun shadow": scene.pacific.sun.shadow_enabled = false
		"lamps": hide(lights(["OmniLight3D", "SpotLight3D"]))
		"lamp shadows":
			for l in lights(["OmniLight3D", "SpotLight3D"]):
				if l.shadow_enabled:
					l.shadow_enabled = false
					hidden.append(l)
		"msaa": target.msaa_3d = Viewport.MSAA_DISABLED
		"quarter pixels": target.scaling_3d_scale = 0.5
		"world": scene.game.camera.cull_mask = 2
		_: hide(groups()[part])


func on(part: String) -> void:
	match part:
		"mirrors": for v in scene.mirrors.views: scene.add_child(v.viewport)
		"sun shadow": scene.pacific.sun.shadow_enabled = true
		"lamp shadows": for l in hidden: l.shadow_enabled = true
		"msaa": target.msaa_3d = Viewport.MSAA_2X
		"quarter pixels": target.scaling_3d_scale = 1.0
		"world": scene.game.camera.cull_mask = whole
		_: for node in hidden: node.visible = true
	hidden.clear()


func groups() -> Dictionary:
	return {
		"cabin": [scene.cabin],
		"people": [scene.people],
		"ocean and sun": [scene.pacific],
		"scenery": [scene.scenery],
	}


func run():
	var args := OS.get_cmdline_user_args()
	var ids: Array = args[args.find("--views") + 1].split(",") if args.has("--views") else ["15444-14-normal-driver", "wheel", "pier"]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await process_frame
	target = CaptureLab.attach(root)
	scene = load("res://main.tscn").instantiate()
	target.add_child(scene)
	var game = scene.game
	assert(game.capture)
	whole = game.camera.cull_mask
	RenderingServer.viewport_set_measure_render_time(target.get_viewport_rid(), true)
	var parts := ["mirrors", "sun shadow", "lamps", "lamp shadows", "msaa", "quarter pixels", "world", "cabin", "people", "ocean and sun", "scenery"]
	for view in JSON.parse_string(FileAccess.get_file_as_string("res://data/views.json")):
		if view.id not in ids: continue
		game.preset(view.preset)
		game.hour = view.hour
		game.rain = view.get("rain", 0.0)
		if view.has("car"):
			game.car.position = scene.scenery.vector(view.car)
			game.car.rotation.y = view.heading
		if view.has("eye"):
			game.camera.global_position = scene.scenery.vector(view.eye)
			if view.has("aim"): game.camera.look_at(scene.scenery.vector(view.aim))
			else: game.camera.rotation = scene.scenery.vector(view.angle)
			game.camera.fov = view.fov
		scene.sync_world(0.016, true)
		for i in 40: await CaptureLab.draw(self)
		var whole_now := await time()
		print("PARTS %s  whole %.1f ms  p95 %.1f  cpu %.1f  calls %d  Mtri %.1f" % ([view.id] + whole_now))
		for part in parts:
			off(part)
			var without := await time()
			on(part)
			var after := await time()
			var row := [part]
			for i in 5: row.append((whole_now[i] + after[i]) / 2 - without[i])
			print("  %-14s %5.1f ms  p95 %5.1f  cpu %5.1f  calls %6d  Mtri %4.1f" % row)
			whole_now = after
	print("PARTS done")
	quit()


# Mean and p95 milliseconds, then means of CPU draw time, calls and triangles.
func time() -> Array:
	var sums := [0.0, 0.0, 0.0]
	# The game shows its parts again as it runs, so hide them last.
	var again := func():
		for node in hidden:
			if part_now != "lamp shadows": node.visible = false
			else: node.shadow_enabled = false
	# Skip the baseline draw and settling frames, exactly as Pace does.
	# Reading before the first draw includes the preceding configuration.
	var remaining := [SETTLE + 1]
	var record := func():
		if remaining[0] > 0:
			remaining[0] -= 1
			return
		sums[0] += RenderingServer.viewport_get_measured_render_time_cpu(target.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()
		sums[1] += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		sums[2] += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6
	RenderingServer.frame_pre_draw.connect(again)
	RenderingServer.frame_post_draw.connect(record)
	var got: Dictionary = await Pace.measure(self, Callable(), FRAMES, SETTLE)
	RenderingServer.frame_post_draw.disconnect(record)
	RenderingServer.frame_pre_draw.disconnect(again)
	return [got.mean, got.p95, sums[0] / FRAMES, sums[1] / FRAMES, sums[2] / FRAMES]

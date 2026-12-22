extends SceneTree
# What each part of a view costs. Parts are switched off one at a time,
# alternating with the whole picture inside one run so drift cancels. Parts
# overlap, so they don't add up to the whole. Metal has no GPU timers: this is
# the uncapped frame interval, and wants an otherwise idle machine.
#   godot --path PROJECT --script frame_parts.gd -- --capture-trial [--economy]
#     [--views wheel,pier]
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
const FRAMES := 16
const SKIP := 5
var scene
var target: SubViewport
var hidden := []
var whole := 0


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
		var base := await time()
		print("PARTS %s  whole %.1f ms  cpu draw %.1f  script %.1f  calls %d  Mtri %.1f" % [view.id, base[0], base[1], base[2], base[3], base[4]])
		for part in parts:
			var before := await time()
			off(part)
			var without := await time()
			on(part)
			var after := await time()
			print("  %-14s %5.1f ms  cpu %5.1f  calls %6d  Mtri %4.1f" % [part, (before[0] + after[0]) / 2 - without[0], (before[1] + after[1]) / 2 - without[1], (before[3] + after[3]) / 2 - without[3], (before[4] + after[4]) / 2 - without[4]])
	print("PARTS done")
	quit()


func time() -> Array:
	var rows := [[], [], [], [], []]
	var last := Time.get_ticks_usec()
	for i in FRAMES:
		await process_frame
		for node in hidden:
			if node is Node3D and node.visible and not node is Light3D: node.visible = false
		var began := Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		var now := Time.get_ticks_usec()
		if i >= SKIP:
			rows[0].append((now - last) / 1000.0)
			rows[1].append(RenderingServer.viewport_get_measured_render_time_cpu(target.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu())
			rows[2].append((began - last) / 1000.0)
			rows[3].append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			rows[4].append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6)
		last = now
	return rows.map(func(r): r.sort(); return r[r.size() / 2])

# tests/streets_drive.gd with a mode more, for my stage alone: ?cost=100,250 hides one kind of thing after the other and says what a frame takes without it
import sys
s=open(sys.argv[1]).read()
a='	if asked("views", ""):\n'; assert s.count(a)==1
s=s.replace(a,'''	if asked("cost", ""):
		if asked("half", ""):
			get_window().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			get_window().scaling_3d_scale = .5
		for one in asked("cost", "").split(",", false): await cost(float(one), rig)
		await get_tree().create_timer(1.0).timeout
		return tell("log", "END")
'''+a,1)
s+='''

func span(many := 60) -> float:
	for i in 8: await get_tree().process_frame
	var got := PackedFloat32Array()
	var last := Time.get_ticks_usec()
	for i in many:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		got.append((now - last) / 1000.0)
		last = now
	var sum := 0.0
	for one in got: sum += one
	return sum / many


func cost(at: float, rig) -> void:
	stand(at)
	await settle()
	for i in 30: await get_tree().process_frame
	var some := {"trees": [streets.trees], "shrubs": [streets.shrubs], "hedges": [streets.hedges], "blades": [streets.turf], "homes": [], "plain houses": [], "street things": [], "cars": [], "ground": town.shown.values()}
	for part in streets.parts:
		for pair in [["homes", part.homes], ["plain houses", part.houses], ["street things", part.things], ["street things", part.signals], ["cars", part.parked]]:
			if pair[1]: some[pair[0]].append(pair[1])
	var r := RenderingServer
	var window := get_window()
	var size: Vector2i = window.size
	var base := await span()
	var draws: int = r.get_rendering_info(r.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var tris: int = r.get_rendering_info(r.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	tell("log", "at %d m, %s times %.2f: %.1f ms, %d draws, %d triangles" % [at, size, window.scaling_3d_scale, base, draws, tris])
	var out := []
	for name in some:
		var nodes: Array = some[name].filter(func(one): return one is Node3D and one.visible)
		for one in nodes: one.visible = false
		var ms := await span()
		out.append("%s %.1f ms %d draws %d k" % [name, base - ms, draws - r.get_rendering_info(r.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), (tris - r.get_rendering_info(r.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)) / 1000])
		for one in nodes: one.visible = true
	rig.sun.shadow_enabled = false
	out.append("shadow of the sun %.1f ms %d draws %d k" % [base - await span(), draws - r.get_rendering_info(r.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), (tris - r.get_rendering_info(r.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)) / 1000])
	rig.sun.shadow_enabled = true
	var samples := window.msaa_3d
	window.msaa_3d = Viewport.MSAA_2X
	out.append("2 samples and not %d %.1f ms" % [1 << samples, base - await span()])
	window.msaa_3d = Viewport.MSAA_DISABLED
	out.append("1 sample %.1f ms" % (base - await span()))
	window.msaa_3d = samples
	out.append("again as at first %.1f ms" % await span())
	tell("log", "less without: " + ", ".join(out))
'''
open(sys.argv[2],"w").write(s)

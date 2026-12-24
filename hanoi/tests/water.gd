extends SceneTree
## Whether every lake lies open. The sheet of plain land under the town (place/delta.gdshader) is higher than the water, and leaves a hole wherever its plan says water.
## None of the other checks sees when that fails: it did once, for a day.
##   godot --headless --path game --script $PWD/tests/water.gd -- --parts finish,ground

const WATER := 9


func _initialize() -> void: run.call_deferred()


func run() -> void:
	var main = load("res://main.tscn").instantiate()
	main.saves = "user://hanoi-test"
	root.add_child(main)
	await process_frame
	var plan: Image
	var box: Vector4
	var sheet := 0.0
	for node: MeshInstance3D in main.parts.ground.find_children("*", "MeshInstance3D", true, false):
		var look := node.material_override as ShaderMaterial
		if look and look.shader.resource_path.ends_with("delta.gdshader"):
			plan = look.get_shader_parameter("anka_lies_map").get_image()
			box = look.get_shader_parameter("anka_lies_frame")
			sheet = node.global_position.y
	if plan == null:
		print("WATER FAILED no plan of the land")
		quit(1)
		return
	var open := 0.0
	var covered := 0.0
	var worst := 0.0
	var rows := []
	for node: MeshInstance3D in main.parts.ground.lakes.find_children("*", "MeshInstance3D", true, false):
		var free := 0.0
		var under := 0.0
		var middle := Vector3.ZERO
		for s in node.mesh.get_surface_count():
			var look := node.get_active_material(s) as ShaderMaterial
			if look == null or not look.shader.resource_path.ends_with("still.gdshader"): continue
			var told := node.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = told[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = told[Mesh.ARRAY_INDEX] if told[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
			for k in range(0, order.size() - 2, 3):
				var a: Vector3 = node.global_transform * points[order[k]]
				var b: Vector3 = node.global_transform * points[order[k + 1]]
				var c: Vector3 = node.global_transform * points[order[k + 2]]
				var area := (b - a).cross(c - a).length() * 0.5
				# Large triangles are asked at several spots.
				var many := clampi(ceili(sqrt(area) / 3.0), 1, 24)
				var part := area / many / many
				for i in many:
					for j in many:
						var u := (i + 0.5) / many
						var v := (j + 0.5) / many
						if u + v > 1.0:
							u = 1.0 - u
							v = 1.0 - v
						var p := a + (b - a) * u + (c - a) * v
						var at := Vector2i(floori((p.x - box.x) / box.z * plan.get_width()), floori((p.z - box.y) / box.w * plan.get_height()))
						middle += p * part
						if p.y > sheet + 0.01 or Rect2i(Vector2i.ZERO, plan.get_size()).has_point(at) and roundi(plan.get_pixelv(at).r * 255.0) == WATER: free += part
						else: under += part
		if free + under == 0.0: continue
		open += free
		covered += under
		rows.append([node.name, free + under, under / (free + under), middle / (free + under)])
		if free + under > 200.0: worst = maxf(worst, under / (free + under))
	rows.sort_custom(func(a, b): return a[1] > b[1])
	for row in rows.slice(0, 40 if OS.get_cmdline_user_args().has("--all") else 3): print("%s  %.0f m2 around %.0f, %.2f, %.0f  %.0f %% under the land" % [row[0], row[1], row[3].x, row[3].y, row[3].z, row[2] * 100.0])
	# The map counts in squares of a metre, so a little of each edge lies under it, where the bank is.
	var ok := open > 10000.0 and covered < 0.05 * (open + covered) and worst < 0.35
	print("%s %d lakes, %.0f m2 of water lie open, %.0f under the land, at worst %.0f %% of one" % ["WATER OK" if ok else "WATER FAILED", rows.size(), open, covered, worst * 100.0])
	quit(0 if ok else 1)

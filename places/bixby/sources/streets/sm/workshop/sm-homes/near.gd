extends SceneTree
const Town := preload("res://addons/anka_world/streets/town.gd")
func _initialize() -> void: run.call_deferred()
func walk(n: Node, p: Vector2) -> void:
	if n is MultiMeshInstance3D and n.multimesh:
		for i in n.multimesh.instance_count:
			var t: Transform3D = n.global_transform * n.multimesh.get_instance_transform(i)
			if Vector2(t.origin.x, t.origin.z).distance_to(p) < 9.0: print("MM ", n.get_path(), " ", t.origin, " ", n.multimesh.mesh.get_aabb())
	elif n is MeshInstance3D and n.mesh:
		var b: AABB = n.global_transform * n.get_aabb()
		if b.size.x < 40 and Rect2(b.position.x, b.position.z, b.size.x, b.size.z).grow(6.0).has_point(p): print("MI ", n.get_path(), " ", b)
		if Rect2(b.position.x, b.position.z, b.size.x, b.size.z).has_point(p):
			for k in n.mesh.get_surface_count():
				var seen := 0; var low := 1e9; var top := -1e9; var some := []
				for v in n.mesh.surface_get_arrays(k)[0]:
					var w: Vector3 = n.global_transform * v
					if Vector2(w.x, w.z).distance_to(p) < 8.0:
						seen += 1; low = minf(low, w.y); top = maxf(top, w.y); if some.size() < 4: some.append(w)
				if seen and top - low > .8: print("BIG ", n.get_path(), " ", k, " ", seen, " ", low, "..", top, " ", some)
	for c in n.get_children(): walk(c, p)
func run() -> void:
	var town := Town.new(); root.add_child(town); town.open("res://data/story/sm")
	var streets: Node3D = load("res://story/places/sm_streets.tscn").instantiate(); root.add_child(streets); streets.dress(town)
	var cafe: Node3D = load("res://story/places/sm_bubueys.tscn").instantiate(); cafe.position = Vector3(-163.758, 47.68, -1182.714); root.add_child(cafe)
	town.fill(Vector3(-164, 49, -1190)); streets.arrive()
	for i in 10: await process_frame
	walk(root, Vector2(-161.0, -1216.5)); quit()

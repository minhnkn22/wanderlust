extends SceneTree
# The walker's floor against the meshes that are drawn. Two shipped
# sections are decoded and every sampled foot position is compared with
# the highest drawn surface under it: never below it, never hovering.
const Road = preload("res://road.gd")
const SECTIONS := ["r53", "r61"]
const SKIP := ["canopy", "glass", "coastalRock"]
var tris := {}


func _initialize():
	call_deferred("test")


func test():
	quit(1)
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	var road := Road.new(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	assert(not road.footing.is_empty(), "the build lacks data/footing.json")
	assert(road.footing.samples.size() == int(road.footing.rows) * int(road.footing.width) * 2)
	var bounds := []
	for part in world.parts:
		if not SECTIONS.has(part.id): continue
		bounds.append(Rect2(part.min[0], part.min[2], part.max[0] - part.min[0], part.max[2] - part.min[2]).grow(-12))
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		assert(doc.append_from_buffer(FileAccess.get_file_as_bytes("res://data/" + part.id + ".glb.bin"), "", state) == OK)
		var scene := doc.generate_scene(state)
		for node in scene.find_children("*", "MeshInstance3D", true, false):
			var xf: Transform3D = node.transform
			var parent = node.get_parent()
			while parent is Node3D:
				xf = parent.transform * xf
				parent = parent.get_parent()
			var box: AABB = xf * node.get_aabb()
			if box.position.y > 0.6 or box.end.y < -1.0: continue
			for i in node.mesh.get_surface_count():
				var mat = node.mesh.surface_get_material(i)
				var spec: Dictionary = world.specs.get(mat.resource_name, {}) if mat else {}
				if spec.is_empty() or spec.kind in SKIP or spec.transparent or spec.alpha > 0: continue
				collect(xf, node.mesh.surface_get_arrays(i), spec.kind == "terrain")
		scene.free()
	var checked := 0
	var slabs := 0
	var worst_sunk := 0.0
	var worst_float := 0.0
	var inside := {}
	for s in range(int(road.data.start) + 3, int(road.data.end) - 3, 2):
		var centre := road.frame(s + 0.37).origin
		if not bounds.any(func(b): return b.has_point(Vector2(centre.x, centre.z))): continue
		for x in [-8.6, -7.4, -6.5, -5.8, -3.0, 0.0, 3.0, 5.6, 6.5, 6.9, 7.6, 8.6]:
			var p := road.pose(s + 0.37, x).origin
			if road.blocked(p, 0.245, s + 0.37): continue
			var floor := road.floor_y(p, s + 0.37)
			# A shoe, not a point: slabs have 2 cm expansion joints.
			var top := -INF
			var soil := true
			for along in [-0.1, 0.0, 0.1]:
				var q: Vector3 = p - road.frame(s + 0.37).basis.z * float(along)
				var list: Array = tris.get(Vector2i(floori(q.x), floori(q.z)), [])
				for t in list:
					var hit = Geometry3D.ray_intersects_triangle(Vector3(q.x, 10, q.z), Vector3.DOWN, t[0], t[1], t[2])
					if hit == null:
						hit = Geometry3D.ray_intersects_triangle(Vector3(q.x, -10, q.z), Vector3.UP, t[0], t[1], t[2])
					if hit == null: continue
					# Taller than a step is an obstacle, which is the collision
					# data's business. Count the ones a walker can stand inside.
					if hit.y > road.footing.high:
						if hit.y < floor + 0.6: inside[Vector2(s, x)] = true
					elif hit.y > top:
						top = hit.y
						soil = t[3]
			if top == -INF: continue
			checked += 1
			worst_sunk = maxf(worst_sunk, top - floor)
			assert(floor > top - 0.004, "feet %.3f under the drawn surface %.3f at %d %+.1f" % [floor, top, s, x])
			# Terrain may belong to a slab in a section this test did not load.
			if not soil:
				slabs += 1
				if top >= -0.02: worst_float = maxf(worst_float, floor - top)
				# Below the road datum a loaded footing can lie under unloaded soil.
				assert(floor - top < 0.045 or top < -0.02, "feet hover %.3f over the drawn surface at %d %+.1f" % [floor - top, s, x])
	assert(checked > 1500 and slabs > 1000, "too few samples: %d, %d" % [checked, slabs])
	print(checked, " foot positions in ", SECTIONS, ": none under the drawn surface, at most ",
		snappedf(worst_float, 0.001), " m above a slab, kerb or road. ", inside.size(),
		" unblocked positions stand inside a drawn object taller than a step")
	quit(0)


func collect(xf: Transform3D, arrays: Array, soil: bool):
	var verts: PackedVector3Array = xf * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var index = arrays[Mesh.ARRAY_INDEX]
	var n: int = index.size() if index else verts.size()
	for i in range(0, n, 3):
		var a := verts[index[i] if index else i]
		var b := verts[index[i + 1] if index else i + 1]
		var c := verts[index[i + 2] if index else i + 2]
		if minf(a.y, minf(b.y, c.y)) > 0.6 or maxf(a.y, maxf(b.y, c.y)) < -1.0: continue
		var normal := (b - a).cross(c - a)
		if absf(normal.y) < 0.6 * normal.length(): continue
		var x0 := floori(minf(a.x, minf(b.x, c.x)))
		var x1 := floori(maxf(a.x, maxf(b.x, c.x)))
		var z0 := floori(minf(a.z, minf(b.z, c.z)))
		var z1 := floori(maxf(a.z, maxf(b.z, c.z)))
		if (x1 - x0 + 1) * (z1 - z0 + 1) > 1024: continue
		for x in range(x0, x1 + 1):
			for z in range(z0, z1 + 1):
				var key := Vector2i(x, z)
				if not tris.has(key): tris[key] = []
				tris[key].append([a, b, c, soil])

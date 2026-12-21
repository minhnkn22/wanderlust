extends SceneTree

# Build tool: node godot/build.mjs runs this inside the generated project
# (--path, so sections import as runtime meshes) after the route is exported.
# It records the highest drawn, upward-facing surface under every corridor
# sample so a walker stands on the slab, kerb or shoulder that is actually
# rendered instead of on a height rule kept beside the art. The grid is in
# route coordinates (station, lateral), so another route with the same
# data layout needs no code.
const LOW := -0.45 # metres below the road datum still treated as footing
const HIGH := 0.16 # anything taller is an obstacle, not a step
const CELL := 1.0
const STEP := 0.5 # metres of station per row
const PITCH := 0.05 # metres of lateral per column
const SOLE := [-0.1, 0.0, 0.1] # a shoe bridges expansion joints
const REACH := 9.5 # metres either side of the centreline
const SKIP := ["canopy", "glass", "coastalRock"]

var buckets := {}
var want := {}


func _initialize():
	var dir: String = OS.get_cmdline_user_args()[0]
	var route: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("route.json")))
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("world.json")))
	var began := Time.get_ticks_msec()
	var width := int(round(2 * REACH / PITCH)) + 1
	var frames := []
	var last: int = route.samples.size() - 1
	for r in int(last / STEP) + 1:
		var u := r * STEP
		var i := mini(floori(u), last - 1)
		var a: Array = route.samples[i]
		var b: Array = route.samples[i + 1]
		# The same interpolation as road.gd frame().
		var at := Transform3D(Basis(Vector3.UP, lerp_angle(a[2], b[2], u - i)),
			Vector3(a[0], 0, a[1]).lerp(Vector3(b[0], 0, b[1]), u - i))
		frames.append(at)
		for x in range(-int(REACH) - 1, int(REACH) + 2):
			var p: Vector3 = at.origin + at.basis.x * x
			for dx in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					want[Vector2i(floori(p.x / CELL) + dx, floori(p.z / CELL) + dz)] = true
	var kept := 0
	for part in world.parts:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var bytes := FileAccess.get_file_as_bytes(dir.path_join(part.id + ".glb.bin"))
		if doc.append_from_buffer(bytes, "", state) != OK:
			push_error("Unreadable section " + str(part.id))
			quit(1)
			return
		var scene := doc.generate_scene(state)
		for node in scene.find_children("*", "MeshInstance3D", true, false):
			var xf: Transform3D = node.transform
			var parent = node.get_parent()
			while parent is Node3D:
				xf = parent.transform * xf
				parent = parent.get_parent()
			var box: AABB = xf * node.get_aabb()
			if box.position.y > HIGH or box.end.y < LOW: continue
			for i in node.mesh.get_surface_count():
				var mat = node.mesh.surface_get_material(i)
				var spec: Dictionary = world.specs.get(mat.resource_name, {}) if mat else {}
				if spec.is_empty() or spec.kind in SKIP or spec.transparent or spec.alpha > 0:
					continue
				kept += collect(xf, node.mesh.surface_get_arrays(i))
		scene.free()
	var out := PackedByteArray()
	out.resize(frames.size() * width * 2)
	var filled := 0
	for r in frames.size():
		var at: Transform3D = frames[r]
		for c in width:
			var top := -INF
			for along in SOLE:
				var p: Vector3 = at.origin + at.basis.x * (-REACH + c * PITCH) - at.basis.z * along
				var tris: PackedVector3Array = buckets.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), PackedVector3Array())
				var from := Vector3(p.x, 10, p.z)
				var under := Vector3(p.x, -10, p.z)
				for i in range(0, tris.size(), 3):
					# Scenery is drawn double-sided and the ray test is not.
					var hit = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, tris[i], tris[i + 1], tris[i + 2])
					if hit == null:
						hit = Geometry3D.ray_intersects_triangle(under, Vector3.UP, tris[i], tris[i + 1], tris[i + 2])
					if hit != null and hit.y > top and hit.y <= HIGH and hit.y >= LOW: top = hit.y
			if top > -INF: filled += 1
			out.encode_s16((r * width + c) * 2, roundi(top * 1000) if top > -INF else -32768)
	var file := FileAccess.open(dir.path_join("footing.bin"), FileAccess.WRITE)
	file.store_buffer(out)
	file.close()
	file = FileAccess.open(dir.path_join("footing.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"version": 1, "file": "footing.bin", "start": route.start, "step": STEP,
		"rows": frames.size(), "lateral": -REACH, "pitch": PITCH, "width": width,
		"low": LOW, "high": HIGH,
	}))
	file.close()
	print("Footing ", frames.size(), "x", width, " · ", kept, " triangles · ",
		snappedf(100.0 * filled / (frames.size() * width), 0.1), "% covered · ",
		Time.get_ticks_msec() - began, " ms")
	quit()


func collect(xf: Transform3D, arrays: Array) -> int:
	var verts: PackedVector3Array = xf * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var index = arrays[Mesh.ARRAY_INDEX]
	var n: int = index.size() if index else verts.size()
	var kept := 0
	for i in range(0, n, 3):
		var a := verts[index[i] if index else i]
		var b := verts[index[i + 1] if index else i + 1]
		var c := verts[index[i + 2] if index else i + 2]
		var high := maxf(a.y, maxf(b.y, c.y))
		var low := minf(a.y, minf(b.y, c.y))
		if low > HIGH or high < LOW: continue
		var normal := (b - a).cross(c - a)
		# Either winding: the sample keeps the highest hit inside the band.
		if absf(normal.y) < 0.6 * normal.length(): continue
		var x0 := floori(minf(a.x, minf(b.x, c.x)) / CELL)
		var x1 := floori(maxf(a.x, maxf(b.x, c.x)) / CELL)
		var z0 := floori(minf(a.z, minf(b.z, c.z)) / CELL)
		var z1 := floori(maxf(a.z, maxf(b.z, c.z)) / CELL)
		if (x1 - x0 + 1) * (z1 - z0 + 1) > 4096: continue
		var used := false
		for x in range(x0, x1 + 1):
			for z in range(z0, z1 + 1):
				var key := Vector2i(x, z)
				if not want.has(key): continue
				if not buckets.has(key): buckets[key] = PackedVector3Array()
				buckets[key].append_array(PackedVector3Array([a, b, c]))
				used = true
		if used: kept += 1
	return kept

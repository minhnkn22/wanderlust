extends RefCounted
## A triangle mesh and a small spatial index into those same faces for feet and wheels.
## The index has two scales. Large triangles out on the hills cost little in the finer grid.
const SMALL := 32.0
const LARGE := 256.0

var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var triangles := PackedInt32Array()
var _near := {}
var _far := {}
var _next := PackedInt32Array()
var _drawn: ArrayMesh


## Faces in clockwise order as seen from above. Return false for a folded or empty triangle.
func add(a: int, b: int, c: int) -> bool:
	var p := points[a]
	var q := points[b]
	var r := points[c]
	if (r - p).cross(q - p).y <= 0.0: return false
	var face := triangles.size()
	triangles.append(a)
	triangles.append(b)
	triangles.append(c)
	var low := Vector2(minf(p.x, minf(q.x, r.x)), minf(p.z, minf(q.z, r.z)))
	var high := Vector2(maxf(p.x, maxf(q.x, r.x)), maxf(p.z, maxf(q.z, r.z)))
	var far := maxf(high.x - low.x, high.y - low.y) > 2.0 * SMALL
	var cells := _far if far else _near
	var step := LARGE if far else SMALL
	# Include points within a fraction of a millimetre of an edge on either side of a cell line.
	var first := Vector2i(((low - Vector2.ONE * .0005) / step).floor())
	var last := Vector2i(((high + Vector2.ONE * .0005) / step).floor())
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var key := Vector2i(x, z)
			var head: int = cells.get(key, -1)
			cells[key] = _next.size()
			_next.append(face)
			_next.append(head)
	return true


## Height and the index of the closest vertex in that triangle. Outside the mesh, NAN and -1.
func sample(x: float, z: float, near_y := NAN) -> Vector2:
	var p := Vector2(x, z)
	var here := _sample(p, _near.get(Vector2i((p / SMALL).floor()), -1), near_y)
	if here.y >= 0.0 and not is_finite(near_y): return here
	var there := _sample(p, _far.get(Vector2i((p / LARGE).floor()), -1), near_y)
	if here.y < 0.0 or absf(there.x - near_y) < absf(here.x - near_y): return there
	return here


## A point can be a long way off the pavement. A clear square wholly
## inside an empty index cell needs no further triangle lookups.
func empty_cell(p: Vector2, radius: float) -> bool:
	if not _far.is_empty(): return false
	var a := Vector2i(((p-Vector2.ONE*radius)/SMALL).floor())
	var b := Vector2i(((p+Vector2.ONE*radius)/SMALL).floor())
	if _near.has(a) or _near.has(b): return false
	if a.x == b.x and a.y == b.y: return true
	if b.x-a.x > 1 or b.y-a.y > 1: return false
	return not _near.has(Vector2i(a.x,b.y)) and not _near.has(Vector2i(b.x,a.y))


## Offsets of triangles whose cells touch a local rectangle. A large face
## can be indexed under more than one cell, including at the edge of a lot.
func touching(area: Rect2) -> Array:
	if not area.has_area() or not area.end.is_finite() or not area.position.is_finite(): return []
	if area.size.x > 4096. or area.size.y > 4096.: return []
	var found := {}
	for step: float in [SMALL,LARGE]:
		var cells := _near if step == SMALL else _far
		for x in range(floori(area.position.x/step),floori(area.end.x/step)+1):
			for z in range(floori(area.position.y/step),floori(area.end.y/step)+1):
				var head: int = cells.get(Vector2i(x,z),-1)
				while head >= 0:
					found[_next[head]] = true
					head = _next[head+1]
	return found.keys()


func _sample(p: Vector2, head: int, near_y: float) -> Vector2:
	var out := Vector2(NAN, -1)
	while head >= 0:
		var face := _next[head]
		head = _next[head + 1]
		var i := triangles[face]
		var j := triangles[face + 1]
		var k := triangles[face + 2]
		var a := points[i]
		var b := points[j]
		var c := points[k]
		var u := Vector2(b.x - a.x, b.z - a.z)
		var v := Vector2(c.x - a.x, c.z - a.z)
		var d := p - Vector2(a.x, a.z)
		var t := d.cross(v)
		var s := u.cross(d)
		var area := u.cross(v)
		var slack := area * .0001
		if t < -slack or s < -slack or t + s > area + slack: continue
		var best := i if area - t - s > maxf(t, s) else j if t > s else k
		var y := a.y + (t * (b.y - a.y) + s * (c.y - a.y)) / area
		if not is_finite(near_y): return Vector2(y, best)
		if out.y < 0 or absf(y - near_y) < absf(out.x - near_y): out = Vector2(y, best)
	return out


func mesh() -> ArrayMesh:
	if _drawn: return _drawn
	if triangles.is_empty(): return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = triangles
	if not colors.is_empty(): arrays[Mesh.ARRAY_COLOR] = colors
	if not uv.is_empty(): arrays[Mesh.ARRAY_TEX_UV] = uv
	if not uv2.is_empty(): arrays[Mesh.ARRAY_TEX_UV2] = uv2
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Contact surfaces still need their exact triangles for sampling. The
	# other batches are complete at first draw and can share one upload.
	if _next.is_empty():
		_drawn = made
		points = PackedVector3Array()
		normals = PackedVector3Array()
		colors = PackedColorArray()
		uv = PackedVector2Array()
		uv2 = PackedVector2Array()
		triangles = PackedInt32Array()
	return made


## Plain walls and roofs have no contact faces. A matching oriented box stops a body.
func panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 1.e-8: return
	var reverse := normal.dot(outward) < 0.0
	normal = normal.normalized() * (-1.0 if reverse else 1.0)
	var first := points.size()
	for p in [a, b, c, d]:
		points.append(p)
		normals.append(normal)
	var wide := b.distance_to(a)
	var high := d.distance_to(a)
	uv.append(Vector2(0, high))
	uv.append(Vector2(wide, high))
	uv.append(Vector2(wide, 0))
	uv.append(Vector2.ZERO)
	for i in ([0, 2, 1, 0, 3, 2] if reverse else [0, 1, 2, 0, 2, 3]):
		triangles.append(first + i)

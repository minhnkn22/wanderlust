extends RefCounted
## A parking court or a paved approach is a finish over the terrain, not
## another driveable level. Clip each polygon to the very same triangles
## that carry the feet and wheels, including across a grade break.
const Surface := preload("profile_surface.gd")
const Bits := preload("../display/bits.gd")
const BATCH := 24

var paving := Surface.new()
var paint := Surface.new()
var walks := Surface.new()


func prepare(field: Surface, marks: Dictionary, bits: Bits) -> void:
	for layer in ["paving","paint","walks"]:
		var surface := paving if layer == "paving" else paint if layer == "paint" else walks
		var lift := .032 if layer == "paint" else .018
		for raw: Array in marks.get(layer,[]):
			if raw.size() < 6 or raw.size()%2 != 0: continue
			var path := PackedVector2Array()
			for i in range(0,raw.size(),2): path.append(Vector2(raw[i],raw[i+1]))
			var box := Rect2(path[0],Vector2.ZERO)
			for p in path: box = box.expand(p)
			var faces := field.touching(box)
			for i in range(0,faces.size(),BATCH):
				bits.add(_cover.bind(field,surface,path,box,lift,faces.slice(i,i+BATCH)))


func _cover(field: Surface, out: Surface, path: PackedVector2Array,
		box: Rect2, lift: float, faces: Array) -> void:
	for index: int in faces:
		var a := field.points[field.triangles[index]]
		var b := field.points[field.triangles[index+1]]
		var c := field.points[field.triangles[index+2]]
		var p := Vector2(a.x,a.z)
		var q := Vector2(b.x,b.z)
		var r := Vector2(c.x,c.z)
		if not Rect2(p,Vector2.ZERO).expand(q).expand(r).intersects(box): continue
		var up := (c-a).cross(b-a).normalized()
		if up.y < .55: continue
		for ring in Geometry2D.intersect_polygons(path,PackedVector2Array([p,q,r])):
			var indices := Geometry2D.triangulate_polygon(ring)
			if indices.is_empty(): continue
			var base := out.points.size()
			for v in ring:
				var y := a.y - Vector2(up.x,up.z).dot(v-p)/up.y
				out.points.append(Vector3(v.x,y+lift,v.y))
				out.normals.append(up)
				out.uv.append(v)
			for k in range(0,indices.size(),3):
				# Accept only nonempty faces and use the field's winding.
				var x := base+indices[k]
				var y := base+indices[k+1]
				var z := base+indices[k+2]
				if not out.add(x,y,z): out.add(x,z,y)

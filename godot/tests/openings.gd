extends SceneTree
const Windows = preload("res://openings.gd")

func quad(x: float, z: float, width: float, height := 2.0) -> PackedVector3Array:
	var a := Vector3(x,.5,z)
	var b := a+Vector3.RIGHT*width
	return PackedVector3Array([a,b,b+Vector3.UP*height,a,b+Vector3.UP*height,a+Vector3.UP*height])

func box(x: float) -> PackedVector3Array:
	var front := quad(x,0,2)
	var back := quad(x+2,.06,-2)
	var points := front+back
	var corners := [0,1,2,5,0]
	for i in 4:
		var a := front[corners[i]]
		var b := front[corners[i+1]]
		var depth := Vector3.BACK*.06
		points.append_array(PackedVector3Array([a,b,b+depth,a,b+depth,a+depth]))
	return points

func _init():
	quit(1)
	for gap in [.075,.25]:
		var points := quad(0,0,2)+quad(2+gap,0,2)+quad(4+2*gap,.1,2)+quad(7,0,.06)
		for heading in [0.,1.7,-2.1]:
			var posed := Transform3D(Basis(Vector3.UP,heading),Vector3(1041,3,-204))*points
			var seeds := PackedColorArray()
			var data := Windows.layout(posed,seeds)
			assert(data.size()==24 and seeds.size()==24)
			assert(absf(data[0].y-4.-gap)<.001)
			assert(absf(data[6].x-data[1].x-gap)<.001)
			assert(absf(data[12].y-2.)<.001 and data[18].y==0.)
			for k in 12: assert(seeds[k]==seeds[0])
			assert(data==Windows.layout(posed,seeds))
	# Only the 36-vertex stride can join corresponding faces across boxes.
	var boxes := box(0)+box(2.075)+box(4.15)
	var colors := PackedColorArray()
	var layout := Windows.layout(boxes,colors)
	for start in [0,36,72]:
		for face in [0,6]:
			assert(is_equal_approx(layout[start+face].y,6.15))
			assert(colors[start+face]==colors[face])
		for k in range(12,36): assert(layout[start+k]==Vector2.ZERO)
	assert(is_equal_approx(layout[36].x-layout[1].x,.075))
	print("Three six-face boxes shared front and rear rooms, excluding returns")
	var shader := load("res://facade.gdshader") as Shader
	assert(shader and shader.get_shader_uniform_list().size()>=6)
	print("Two opening spacings, six placements, depth break, narrow return, stable seeds and shader passed")
	quit(0)

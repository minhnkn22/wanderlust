extends SceneTree
const Windows = preload("res://openings.gd")

func quad(x: float, z: float, width: float, height := 2.0) -> PackedVector3Array:
	var a := Vector3(x,.5,z)
	var b := a+Vector3.RIGHT*width
	return PackedVector3Array([a,b,b+Vector3.UP*height,a,b+Vector3.UP*height,a+Vector3.UP*height])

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
	var shader := load("res://facade.gdshader") as Shader
	assert(shader and shader.get_shader_uniform_list().size()>=6)
	print("Two opening spacings, six placements, depth break, narrow return, stable seeds and shader passed")
	quit(0)

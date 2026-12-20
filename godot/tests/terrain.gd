extends SceneTree
# Compare the moving browser grid with Godot's fixed survey origin using the
# real scans at mip 0. Sample positions and normals are from the terrain GLBs.
const ORIGIN := Vector3(-15000, 0, -3000)
var web := []
var native := []

func texel(img: Image, x: int, y: int) -> Color:
	return img.get_pixel(posmod(x, img.get_width()), posmod(y, img.get_height())).srgb_to_linear()

func scan(images: Array, id: int, u: float, v: float) -> Color:
	var img: Image = images[id]
	if is_same(images, native) and id != 2:
		v = -v
	var x := u * img.get_width() - 0.5
	var y := v * img.get_height() - 0.5
	var i := floori(x)
	var j := floori(y)
	var a := texel(img,i,j).lerp(texel(img,i+1,j),x-i)
	var b := texel(img,i,j+1).lerp(texel(img,i+1,j+1),x-i)
	return a.lerp(b,y-j)

func sample_at(images: Array, grid: Vector3, axis: Vector3) -> Vector3:
	var x := grid.x
	var y := grid.y
	var z := grid.z
	var w := (axis * axis) * (axis * axis)
	w /= w.x + w.y + w.z
	var rock := scan(images,0,22*x-5*z+4*y,5*x+22*z-3*y)*w.y
	rock += scan(images,0,14*z+5*y,-2*z+23*y)*w.x
	rock += scan(images,0,17*x-4*y,3*x+26*y)*w.z
	var crust := clampf(.63*rock.r+1.89*rock.g+.84*rock.b,.03,1.)
	var shade := smoothstep(.036,.122,scan(images,1,6*x-3*z+4*y,3*x+6*z-3*y).g)
	var variation := scan(images,2,4*x-z,x+4*z).g
	var talus := clampf(.18*(shade-.5)+.22*(variation-.15)+.17*(crust-.46),-.15,.2)
	return Vector3(crust, shade, smoothstep(.085,.385,1.-absf(axis.y)+talus))

func _initialize():
	var shader: Shader = load("res://ground.gdshader")
	if not shader or shader.get_shader_uniform_list().is_empty():
		quit(1)
		return
	for name in ["aerial_rocks_02", "rocky_terrain_02", "grass_path_3"]:
		var path := OS.get_cmdline_user_args()[0].path_join(name+".webp")
		var img := Image.new()
		if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
			quit(1)
			return
		native.append(img.duplicate())
		img.flip_y()
		web.append(img)
	native[2].flip_y()
	var failed := false
	for row in [
		["road cut", Vector3(904,5.081478,-96), Vector3(-.220555,.514257,.828791), Vector3(925,1,-54), true],
		["pier hillside", Vector3(-1300,22.89,-20), Vector3(.043297,.879711,.473533), Vector3(-1260,2,107), false],
		["Carbon shelf", Vector3(980.25,-1.456573,12), Vector3(-.05073,.9701,.237346), Vector3(980,0,13), false],
	]:
		var p: Vector3 = row[1]
		var axis: Vector3 = row[2].normalized()
		var eye: Vector3 = row[3]
		var moving := (p-eye+(eye+ORIGIN).posmod(512.))/512.
		var fixed := (p+ORIGIN.posmod(512.))/512.
		var expected := sample_at(web,moving,axis)
		var actual := sample_at(native,fixed,axis)
		var delta := expected.distance_to(actual)
		print(row[0], " crust, brush shade, rock band ", actual, " error ", delta)
		var rock_error := 1.-actual.z if row[4] else actual.z
		if not actual.is_finite() or not expected.is_finite() or delta > .001 or rock_error > .1:
			failed = true
	quit(1 if failed else 0)

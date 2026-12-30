extends MeshInstance3D
## Somebody seen from the street and never spoken to: a driver behind glass, a rider. One still mesh in the pose that tools/people/seat.py
## gave it, one picture, one draw. Only the head turns.
##
##   var driver := Seated.new()
##   car.add_child(driver)
##   driver.open("res://assets/people/m08")
##   driver.position = eyes            # the origin is between the eyes, -Z is ahead
##   driver.look(0.4)                  # radians to the left
##
## Somebody who walks, or is seen from close by, needs person.gd.

const Painted := preload("seated.gdshader")
const Bodywork := preload("../dressing/bodywork.gd")

# Folder -> mesh, look, seat and optionally the person alone. One of each, however many drive.
static var _seen := {}
var _turned := 0.0


## Reads somebody beforehand, so that the first car with them in it does not wait for that: 20 ms.
static func know(folder: String) -> void:
	if _seen.has(folder): return
	var from := Bodywork.read(folder.path_join("person.glb.bin"))
	var image := Image.new()
	image.load_webp_from_buffer(FileAccess.get_file_as_bytes(folder.path_join("person.webp.bin")))
	image.generate_mipmaps()
	var skin := ShaderMaterial.new()
	skin.shader = Painted
	skin.set_shader_parameter("map", ImageTexture.create_from_image(image))
	# Body, head and hair stand side by side in squares, over a strip of 16 for the seat and the wheel.
	if image.get_width() > (image.get_height() - 16) * 2: skin.set_shader_parameter("hair", 2.0 / 3.0)
	skin.set_shader_parameter("neck", Vector3(0, -0.17, 0.09))
	var chair := from.find_child("chair*", true, false)
	_seen[folder] = [from.find_child("person*", true, false).mesh, skin, chair.mesh if chair else null]
	from.free()


func open(folder: String, furnished := false) -> void:
	know(folder)
	var saved: Array = _seen[folder]
	if furnished and saved.size() == 3:
		# seat.py maps the steering wheel to the last sixteen rows. A detailed
		# cabin already has one. Keep the mesh of the other drivers intact.
		var page: Texture2D = saved[1].get_shader_parameter("map")
		var edge := 1.0 - 16.0 / page.get_height()
		var arrays: Array = saved[0].surface_get_arrays(0)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i in range(0, all.size(), 3):
			if uv[all[i]].y < edge: kept.append_array(all.slice(i, i + 3))
		arrays[Mesh.ARRAY_INDEX] = kept
		var figure := ArrayMesh.new()
		figure.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		saved.append(figure)
	mesh = saved[3 if furnished else 0]
	material_override = saved[1]


## The seat alone, for the place beside them. Null if the person came without one.
static func chair(folder: String) -> MeshInstance3D:
	if not _seen.has(folder) or not _seen[folder][2]: return null
	var out := MeshInstance3D.new()
	out.mesh = _seen[folder][2]
	out.material_override = _seen[folder][1]
	return out


## The head, radians to the left.
func look(turn: float) -> void:
	if is_equal_approx(turn, _turned): return
	_turned = turn
	set_instance_shader_parameter("turn", turn)

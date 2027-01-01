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

const Simple := preload("../display/simple.gd")
const Pictures := preload("../pictures.gd")
const Painted := preload("seated.gdshader")
const Bodywork := preload("../dressing/bodywork.gd")

# Folder -> weakref(mesh), weakref(look), weakref(chair), weakref(mesh without the wheel). Shared while anyone holds them, then released.
static var _seen := {}
## The folder they came from.
var who := ""
## Whether this one sits in a cabin that has a steering wheel of its own.
var furnished := false
var _turned := 0.0
var _whole: Mesh
var _chair_mesh: Mesh
var _skin: ShaderMaterial


## Reads somebody beforehand, so that the first car with them in it does not wait for that: 20 ms.
## Mesh, look and chair stay as long as somebody keeps what this returns.
static func know(folder: String) -> Array:
	var cached: Array = _seen.get(folder, [])
	if not cached.is_empty():
		var kept := cached.slice(0, 3).map(func(one): return one.get_ref() if one else null)
		if kept[0] and kept[1] and (kept[2] or not cached[2]): return kept
	var from := Bodywork.read(folder.path_join("person.glb.bin"))
	var tex := Pictures.load_texture(folder.path_join("person.webp.bin"))
	var skin := ShaderMaterial.new()
	skin.shader = Painted
	skin.set_shader_parameter("map", tex)
	# Body, head and hair stand side by side in squares, over a strip of 16 for the seat and the wheel.
	if tex.get_width() > (tex.get_height() - 16) * 2: skin.set_shader_parameter("hair", 2.0 / 3.0)
	skin.set_shader_parameter("neck", Vector3(0, -0.17, 0.09))
	var person: Mesh = from.find_child("person*", true, false).mesh
	var node := from.find_child("chair*", true, false)
	var seat: Mesh = node.mesh if node else null
	_seen[folder] = [weakref(person), weakref(skin), weakref(seat) if seat else null, null]
	from.free()
	return [person, skin, seat]


func open(folder: String, in_cabin := false) -> void:
	who = folder
	furnished = in_cabin
	var parts := know(folder)
	_whole = parts[0]
	# Simple.tell gives each head and chair a private copy for shading.
	# The source in the weak cache still needs an owner until they leave.
	_skin = parts[1]
	_chair_mesh = parts[2]
	mesh = _without_wheel(folder, _whole, _skin) if furnished else _whole
	material_override = _skin


# seat.py maps the steering wheel to the last sixteen rows. A detailed
# cabin already has one. The mesh of the other drivers stays intact.
static func _without_wheel(folder: String, whole: Mesh, skin: ShaderMaterial) -> Mesh:
	var cached: WeakRef = _seen[folder][3]
	var kept: Mesh = cached.get_ref() if cached else null
	if kept: return kept
	var page: Texture2D = skin.get_shader_parameter("map")
	var edge := 1.0 - 16.0 / page.get_height()
	var arrays: Array = whole.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var stays := PackedInt32Array()
	for i in range(0, all.size(), 3):
		if uv[all[i]].y < edge: stays.append_array(all.slice(i, i + 3))
	arrays[Mesh.ARRAY_INDEX] = stays
	var figure := ArrayMesh.new()
	figure.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_seen[folder][3] = weakref(figure)
	return figure


## Enough for a fleet to keep the model reusable after this car is gone.
func shared_parts() -> Array:
	return [_whole, _skin, _chair_mesh, mesh]


## The seat alone, for the place beside them. Null if the person came without one.
static func chair(folder: String) -> MeshInstance3D:
	var cached: Array = _seen.get(folder, [])
	if cached.is_empty() or cached[2] == null: return null
	var kept_chair: Mesh = cached[2].get_ref()
	var kept_skin: Material = cached[1].get_ref()
	if kept_chair == null or kept_skin == null: return null
	var out := MeshInstance3D.new()
	out.mesh = kept_chair
	out.material_override = kept_skin
	return out


## The head, radians to the left.
func look(turn: float) -> void:
	if is_equal_approx(turn, _turned): return
	_turned = turn
	Simple.tell(self, "turn", turn)

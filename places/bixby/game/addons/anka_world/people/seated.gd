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

# Folder -> weakref(mesh), weakref(look) and weakref(chair). Shared while anyone of that folder lives, then released.
static var _seen := {}
## The folder they came from.
var who := ""
var _turned := 0.0
var _chair_mesh: Mesh
var _skin: ShaderMaterial


func open(folder: String) -> void:
	who = folder
	var cached: Array = _seen.get(folder, [])
	var kept_mesh: Mesh = cached[0].get_ref() if cached.size() == 3 else null
	var kept_skin: Material = cached[1].get_ref() if cached.size() == 3 else null
	var kept_chair: Mesh = cached[2].get_ref() if cached.size() == 3 and cached[2] != null else null
	if kept_mesh == null or kept_skin == null:
		var from := Bodywork.read(folder.path_join("person.glb.bin"))
		var tex := Pictures.load_texture(folder.path_join("person.webp.bin"))
		var skin := ShaderMaterial.new()
		skin.shader = Painted
		skin.set_shader_parameter("map", tex)
		# Body, head and hair stand side by side in squares, over a strip of 16 for the seat and the wheel.
		if tex.get_width() > (tex.get_height() - 16) * 2: skin.set_shader_parameter("hair", 2.0 / 3.0)
		skin.set_shader_parameter("neck", Vector3(0, -0.17, 0.09))
		var chair_node := from.find_child("chair*", true, false)
		kept_mesh = from.find_child("person*", true, false).mesh
		kept_skin = skin
		kept_chair = chair_node.mesh if chair_node else null
		_seen[folder] = [weakref(kept_mesh), weakref(kept_skin), weakref(kept_chair) if kept_chair else null]
		from.free()
	mesh = kept_mesh
	# Simple.tell gives each head and chair a private copy for shading.
	# The source in the weak cache still needs an owner until they leave.
	_skin = kept_skin
	material_override = kept_skin
	_chair_mesh = kept_chair


## Enough for a fleet to keep the model reusable after this car is gone.
func shared_parts() -> Array:
	return [mesh, _skin, _chair_mesh]


## The seat alone, for the place beside them. Null if the person came without one.
static func chair(folder: String) -> MeshInstance3D:
	var cached: Array = _seen.get(folder, [])
	if cached.size() != 3 or cached[2] == null: return null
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

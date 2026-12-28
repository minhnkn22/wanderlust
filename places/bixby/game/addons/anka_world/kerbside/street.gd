extends Node3D
## What stands beside the streets of a town, made by tools/kerbside/street.py: poles and wires, lamps, stop signs, bus stops, bins, flat bridges overhead.
##
##   var things := Street.new()
##   add_child(things)
##   things.open("res://data/street", town.footing)       # trunks, posts and walls stop feet and wheels from then on
##   things.night(1.0)                                    # its lamps are lit. `lamps` are the places where they shine, for lights such as roadside/lamps.gd
##
## Each square of the town is one node with one surface for all that is painted, one for wires and one for lamps' glass, and those further off than `reach` are not drawn. Nothing here has to be
## called in a frame.

const Simple := preload("../display/simple.gd")
const Wire := preload("wire.gdshader")
const Glass := preload("../props/lamp_glass.gdshader")
const Rehearsal := preload("../display/rehearsal.gd")

## Metres from which on a square is not drawn, and how far one sees its wires. Set them before open().
var reach := 420.0
var wires := 190.0
var lamps: Array[Vector3] = []
var glass := ShaderMaterial.new()
var paint: Material
var _wire := ShaderMaterial.new()


func _init() -> void:
	glass.shader = Glass
	_wire.shader = Wire
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.roughness = 0.78
	# Below a bridge nothing mirrors the horizon, and no material here knows that it is below one.
	look.metallic_specular = 0.12
	paint = Simple.tinted(look)


func open(folder: String, footing: Object = null) -> bool:
	var read = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("street.json")))
	if not read is Dictionary or read.get("version") != 1.0:
		push_error("Nothing of version 1 to stand beside a street in " + folder)
		return false
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(folder.path_join("street.glb.bin")), "", state) != OK:
		push_error("Unreadable: " + folder.path_join("street.glb.bin"))
		return false
	for one: GLTFMesh in state.meshes: _square(one.mesh)
	for at in read.lamps: lamps.append(Vector3(at[0], at[1], at[2]))
	if footing:
		footing.add_posts(read.posts)
		footing.add_walls(read.walls)
	return true


# Wires are another node, for they are gone long before the poles are.
func _square(from: ImporterMesh) -> void:
	var solid := ArrayMesh.new()
	var thin := ArrayMesh.new()
	for i in from.get_surface_count():
		var name: String = from.get_surface_material(i).resource_name
		var into := thin if name == "wire" else solid
		into.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, from.get_surface_arrays(i))
		into.surface_set_material(into.get_surface_count() - 1, _wire if name == "wire" else glass if name == "lamp.glass" else paint)
	for mesh: ArrayMesh in [solid, thin]:
		if mesh.get_surface_count() == 0: continue
		var node := MeshInstance3D.new()
		node.mesh = mesh
		var half := mesh.get_aabb().size.length() * 0.5
		node.visibility_range_end = (wires if mesh == thin else reach) + half
		if mesh == thin: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


## Behind a curtain, at the eye in the world: the shaders of paint, wires and lamps are made now and not when the first square comes near.
func rehearse(eye: Vector3) -> void: Rehearsal.of(self, eye)


## How much the lamps burn, 0 by day.
func night(share: float) -> void:
	glass.set_shader_parameter("night", share)


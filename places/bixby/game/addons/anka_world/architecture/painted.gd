extends RefCounted
## The looks of a street of row houses made by tools/houses/row.py: paint that knows what it lies on, and glass with a room behind it.
##
##   var looks := Painted.new()
##   looks.setup(palette, scans.surface("white_stucco_02"), 1.8)        # the picture of the palettes; a scanned stucco and its size
##   for mesh in row: Painted.dress(mesh, {"paint": looks.wall, "window": looks.glass})
##   looks.light(sky_top, sky_low, daylight, lamps)                      # whenever the hour changes
##
## `dress` gives every surface the material of its finish, and leaves alone what it does not know.
const WALL := preload("painted.gdshader")
const GLASS := preload("sash.gdshader")

var wall := ShaderMaterial.new()
var glass := ShaderMaterial.new()


func _init() -> void:
	wall.shader = WALL
	glass.shader = GLASS


## `stucco`: a material of environment/scanned.gd, whose pictures are taken. `mean`: the mean of its colour, linear.
func setup(palette: Texture2D, stucco: BaseMaterial3D, metres := 1.8, mean := Color(0.8, 0.8, 0.8), age := 0.55) -> void:
	wall.set_shader_parameter("palette", palette)
	if stucco:
		wall.set_shader_parameter("relief", stucco.normal_texture)
		wall.set_shader_parameter("grain", stucco.albedo_texture)
	wall.set_shader_parameter("metres", metres)
	wall.set_shader_parameter("mean_colour", mean)
	wall.set_shader_parameter("age", age)


## What the glass mirrors: the sky overhead and low down, in the scene's units. `daylight` 1 to 0, `lamps` how bright lit rooms are.
func light(sky_top: Color, sky_low: Color, daylight: float, lamps: float, street := Color(0.3, 0.29, 0.27)) -> void:
	glass.set_shader_parameter("sky_top", Vector3(sky_top.r, sky_top.g, sky_top.b))
	glass.set_shader_parameter("sky_low", Vector3(sky_low.r, sky_low.g, sky_low.b))
	glass.set_shader_parameter("street", Vector3(street.r, street.g, street.b))
	glass.set_shader_parameter("day_share", daylight)
	glass.set_shader_parameter("lamps", lamps)


static func dress(scene: Node, looks: Dictionary) -> void:
	var nodes := scene.find_children("*", "MeshInstance3D", true, false)
	if scene is MeshInstance3D: nodes.append(scene)
	for node: MeshInstance3D in nodes:
		for i in node.mesh.get_surface_count():
			var finish: String = node.mesh.surface_get_material(i).resource_name
			if looks.has(finish): node.set_surface_override_material(i, looks[finish])

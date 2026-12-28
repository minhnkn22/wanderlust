extends Node3D
## Streets of small houses made by tools/houses/homes.py: every wall below the roof that a survey saw, with windows, doors, porches and gutters.
##
##   var homes := Homes.new()
##   add_child(homes)
##   homes.open(FOLDER, town.footing)                               # or begin(folder, bits, footing) for a few milliseconds in a frame: display/bits.gd
##   homes.light(sky_top, sky_low, daylight, lamps)                  # whenever the hour changes, as painted.gd has it
##
## Each square of the town is one node for what one sees from afar and one for what one sees within `fine` metres, with at most three surfaces each: paint, roofs and glass. Nothing has to be called
## in a frame.
const Painted := preload("painted.gd")
const Roofing := preload("roofing.gdshader")
const Bits := preload("../display/bits.gd")
const Glb := preload("../display/glb_meshes.gd")
const Rehearsal := preload("../display/rehearsal.gd")

## Metres from which on a square is not drawn, from which on its sills, bars, gutters and vents are not, and up to which it throws a shadow. Set them before open().
var reach := 420.0
var fine := 62.0
var looks := Painted.new()
var roofs := ShaderMaterial.new()
var told := {}


func _init() -> void:
	roofs.shader = Roofing


## `footing`, streets/footing.gd or whatever takes walls as it does, learns what stops feet and wheels. Without it one walks through the houses.
func open(folder: String, footing: Object = null) -> bool:
	var bits := Bits.new()
	var well := begin(folder, bits, footing)
	bits.all()
	return well


func begin(folder: String, bits: Bits, footing: Object = null) -> bool:
	var read = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("homes.json")))
	if not read is Dictionary or read.get("version") != 1.0:
		push_error("No houses of version 1 in " + folder)
		return false
	told = read
	var file := Glb.open(folder.path_join("homes.glb.bin"))
	if file == null:
		push_error("Unreadable: " + folder.path_join("homes.glb.bin"))
		return false
	looks.wall.set_shader_parameter("palette", _palette(told.palette))
	# The walls first: what one sees is to be solid.
	if footing: bits.each(told.walls, 60, func(some): footing.add_walls(some))
	for i in file.count: bits.add(func(): _square(file.name_of(i), file.surfaces(i)))
	return true


## A scan of stucco for the grain of the walls: its colours, its relief, how many metres it measures, and the mean of its colour in linear light.
func stucco(colours: Texture2D, relief: Texture2D, metres: float, mean: Color) -> void:
	looks.wall.set_shader_parameter("grain", colours)
	looks.wall.set_shader_parameter("relief", relief)
	looks.wall.set_shader_parameter("metres", metres)
	looks.wall.set_shader_parameter("mean_colour", mean)


# The picture of all paints, a point for each.
static func _palette(rows: Array) -> ImageTexture:
	var side := int(sqrt(rows.size() / 3.0))
	var data := PackedByteArray()
	for v in rows: data.append(int(v))
	return ImageTexture.create_from_image(Image.create_from_data(side, side, false, Image.FORMAT_RGB8, data))


func _square(title: String, surfaces: Array) -> void:
	var mesh := ArrayMesh.new()
	for part in surfaces:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part[1])
		mesh.surface_set_material(mesh.get_surface_count() - 1, looks.glass if part[0] == "glass" else roofs if part[0] == "roofing" else looks.wall)
	var node := MeshInstance3D.new()
	node.name = title.replace("/", "_")
	node.mesh = mesh
	var half := mesh.get_aabb().size.length() * 0.5
	if title.ends_with("fine"):
		node.visibility_range_end = fine + half
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else: node.visibility_range_end = reach + half
	add_child(node)


## Behind a curtain, at the eye in the world: the three shaders are made now and not when the first house comes near.
func rehearse(eye: Vector3) -> void: Rehearsal.of(self, eye)


## What the windows mirror and how bright rooms are: see painted.gd.
func light(sky_top: Color, sky_low: Color, daylight: float, lamps: float) -> void: looks.light(sky_top, sky_low, daylight, lamps)

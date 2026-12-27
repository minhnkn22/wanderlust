extends Node3D
## Fort Point's own things beside the ground, the streets, the sea and the hills that the engine's stretch brings out of
## data/story/sf_fort: the Golden Gate Bridge from its sheet of measures, its floodlights and the fort. Mounted like any
## other place ("extras" in journey.json) at the middle of the stretch, or by anybody who has a rig and no story.
const Suspension := preload("res://addons/anka_world/streets/suspension.gd")
const HERE := "res://data/story/sf_fort/"

## Whole, for the curtain of a journey.
var around := false
var place := {}
var bridge: Suspension
var floods: Array[SpotLight3D] = []
var bounce: Array[OmniLight3D] = []
var fort: Node3D
var _paint: StandardMaterial3D
var _rig: Node
var _lit := Vector3.INF


func _ready() -> void:
	place = JSON.parse_string(FileAccess.get_file_as_string(HERE + "place.json"))
	_raise_fort()
	_lay_shore()
	var where: Dictionary = place.bridge
	bridge = Suspension.new()
	add_child(bridge)
	if not bridge.open(str(where.folder)):
		push_error("The bridge failed to open: " + str(where.folder))
		around = true
		return
	bridge.position = Vector3(where.at[0], where.at[1], where.at[2])
	# x east, -z north, and the bridge's own -z along it to the north.
	bridge.rotation.y = deg_to_rad(float(where.bearing))
	var span: float = bridge.measures.main_span
	# Floodlights at the road beside each tower, shining up its legs, as the real ones do: four to a tower's two faces.
	for tower: float in [0.0, span]:
		for off: float in [-48.0, 48.0]:
			var flood := SpotLight3D.new()
			flood.spot_range = 300.0
			flood.spot_angle = 44.0
			flood.spot_attenuation = 0.4
			flood.light_color = Color(1.0, 0.86, 0.66)
			flood.shadow_enabled = false
			bridge.add_child(flood)
			flood.look_at_from_position(along(tower + off, 0.0, 77.0), along(tower, 0.0, 150.0))
			floods.append(flood)
	# What the road's lamps and the city throw back under the deck, where the legs would stand pure black: one dim light below the
	# road at the south tower and one at the arch over the fort, the two that a visitor stands near. Inferred, not measured.
	for at: Vector3 in [Vector3(0.0, 0.0, 38.0), Vector3(-400.0, 0.0, 30.0)]:
		var glow := OmniLight3D.new()
		glow.omni_range = 220.0
		glow.omni_attenuation = 0.6
		glow.light_color = Color(1.0, 0.72, 0.5)
		glow.shadow_enabled = false
		glow.light_specular = 0.0
		bridge.add_child(glow)
		glow.position = Vector3(at.y, at.z, -at.x)
		bounce.append(glow)
	around = true


## A file of the tools with the materials of its surfaces by name; what has none takes the colour of its points.
func _built(path: String, materials := {}) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state) != OK:
		push_error("Unreadable " + path)
		return null
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.85
	var made := doc.generate_scene(state)
	add_child(made)
	for mesh: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, materials.get(mesh.mesh.surface_get_material(i).resource_name, _paint))
	return made


## The fort as fort.py built it: brick with its picture, everything else in the colour of its points.
func _raise_fort() -> void:
	var read = JSON.parse_string(FileAccess.get_file_as_string(HERE + "fort/fort.json"))
	if not read is Dictionary: return
	var brick := StandardMaterial3D.new()
	brick.roughness = 0.9
	var picture := Image.new()
	if picture.load_jpg_from_buffer(FileAccess.get_file_as_bytes(HERE + "fort/" + str(read.brick.picture))) == OK:
		picture.generate_mipmaps()
		brick.albedo_texture = ImageTexture.create_from_image(picture)
		brick.uv1_scale = Vector3.ONE / float(read.brick.metres)
		brick.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	fort = _built(HERE + "fort/" + str(read.file), {"brick": brick})


## The posts and their chain at the road's edge, and the boulders below it: every stone a copy of one of four shapes, where shore.py laid it.
func _lay_shore() -> void:
	var read = JSON.parse_string(FileAccess.get_file_as_string(HERE + "shore/shore.json"))
	if not read is Dictionary: return
	_built(HERE + "shore/" + str(read.file))
	var rows: Array = read.get("stones_at", [])
	var rock := StandardMaterial3D.new()
	rock.vertex_color_use_as_albedo = true
	rock.albedo_color = Color(str(read.get("tone", "#6a6860")))
	rock.roughness = 0.8
	var shapes := 4
	var random := RandomNumberGenerator.new()
	random.seed = 1937
	for shape in shapes:
		var mine := rows.filter(func(row): return int(absf(row[0] * 7.0 + row[2] * 13.0)) % shapes == shape)
		if mine.is_empty(): continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = _stone(random)
		many.instance_count = mine.size()
		for i in mine.size():
			var row: Array = mine[i]
			many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, row[6]).scaled(Vector3(row[3], row[4], row[5])), Vector3(row[0], row[1], row[2])))
			many.set_instance_color(i, Color(row[7], row[7], row[7]))
		var stones := MultiMeshInstance3D.new()
		stones.multimesh = many
		stones.material_override = rock
		add_child(stones)


## A broken stone a metre across: a ball of twelve corners, each pushed in or out, with flat faces.
static func _stone(random: RandomNumberGenerator) -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var corners: Array[Vector3] = []
	for c: Vector3 in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
		corners.append(c.normalized() * 0.5 * random.randf_range(0.72, 1.18))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]:
		var a := corners[f[0]]
		var b := corners[f[2]]
		var c := corners[f[1]]
		var normal := (c - a).cross(b - a).normalized()
		if normal.dot(a + b + c) < 0.0:
			var swap := b
			b = c
			c = swap
			normal = -normal
		for p: Vector3 in [a, b, c]:
			tool.set_normal(normal)
			tool.set_color(Color.WHITE)
			tool.add_vertex(p)
	return tool.commit()


## A point of the bridge in the world: metres along it from the south tower, across to the east, and up.
func along(s: float, t: float, height: float) -> Vector3:
	return bridge.to_global(Vector3(t, height, -s))


func set_hour(_hour: float) -> void:
	_lit = Vector3.INF


func lit_by(rig: Node) -> void:
	_rig = rig
	_lit = Vector3.INF


func arrive() -> void:
	light()


## From dusk on the lamps burn and the towers stand in their floodlights.
func light() -> void:
	if _rig == null or bridge == null or bridge.strand == null: return
	_lit = _rig.sun_direction
	var night: float = 1.0 - smoothstep(0.02, 0.25, _rig.day)
	bridge.strand.set_shader_parameter("lamps", 40.0 * night)
	for flood in floods:
		flood.visible = night > 0.01
		flood.light_energy = 22.0 * night
	for glow in bounce:
		glow.visible = night > 0.01
		glow.light_energy = 1.6 * night


func _process(_dt: float) -> void:
	if _rig and _lit.distance_squared_to(_rig.sun_direction) > 0.00002: light()

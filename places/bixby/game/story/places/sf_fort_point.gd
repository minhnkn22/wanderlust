extends Node3D
## Fort Point's own things beside the ground, the streets, the sea and the hills that the engine's stretch brings out of
## data/story/sf_fort: the Golden Gate Bridge from its sheet of measures, its floodlights and the fort. Mounted like any
## other place ("extras" in journey.json) at the middle of the stretch, or by anybody who has a rig and no story.
const Suspension := preload("res://addons/anka_world/streets/suspension.gd")
const Stones := preload("res://addons/anka_world/stones/stones.gd")
const Pictures := preload("res://addons/anka_world/pictures.gd")
const HERE := "res://data/story/sf_fort/"

## Whole, for the curtain of a journey.
var around := false
var place := {}
var bridge: Suspension
var floods: Array[SpotLight3D] = []
var bounce: Array[OmniLight3D] = []
var fort: Node3D
var stones: Stones
## The layer of what the towers' lights leave out.
const APART := 1 << 4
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
			flood.light_cull_mask = 0xFFFFF ^ APART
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
		glow.light_cull_mask = 0xFFFFF ^ APART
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
	# As a plain picture or packed for the graphics card, as a page for a browser has it.
	var picture := Pictures.load_texture(HERE + "fort/" + str(read.brick.picture))
	if picture:
		brick.albedo_texture = picture
		brick.uv1_scale = Vector3.ONE / float(read.brick.metres)
		brick.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	fort = _built(HERE + "fort/" + str(read.file), {"brick": brick})


## The posts and their chain at the road's edge, and the boulders below it.
func _lay_shore() -> void:
	var read = JSON.parse_string(FileAccess.get_file_as_string(HERE + "shore/shore.json"))
	if not read is Dictionary: return
	_built(HERE + "shore/" + str(read.file))
	# Scanned boulders where shore.py laid them. In the water they stand on the bed, or hang half out of it where that lies deep.
	var story := get_parent()
	if not ("road" in story) or story.road == null: return
	var road: Node = story.road
	var level := float(place.sea.level)
	stones = Stones.new()
	add_child(stones)
	if not stones.open(str(read.get("pack", "res://assets/stones/boulders"))):
		stones.queue_free()
		stones = null
		return
	stones.lay(read.get("stones_at", []), func(x: float, z: float) -> float: return maxf(road.height_at(x, z), level - 0.45),
		{"tones": read.get("tones", []).map(func(tone): return Color(str(tone))), "tide": float(read.get("tide", level + 0.75)), "reach": 320.0, "cell": 48.0})
	# The towers' lights do not reach down here, and in a browser every light is a second drawing of all it may touch:
	# the stones stand on a layer of their own that those lights leave out.
	stones.child_entered_tree.connect(_apart)
	_apart(stones)


func _apart(node: Node) -> void:
	if node is VisualInstance3D: node.layers = APART
	for child in node.get_children(): _apart(child)


## A point of the bridge in the world: metres along it from the south tower, across to the east, and up.
func along(s: float, t: float, height: float) -> Vector3:
	return bridge.to_global(Vector3(t, height, -s))


func set_hour(_hour: float) -> void:
	_lit = Vector3.INF


func lit_by(rig: Node) -> void:
	# The stones stand in the same air as the ground they lie on.
	if stones and rig != _rig and rig.has_method("bind"):
		for mat in stones.materials: rig.bind(mat)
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

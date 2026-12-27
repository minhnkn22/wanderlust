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
var _rig: Node
var _lit := Vector3.INF


func _ready() -> void:
	place = JSON.parse_string(FileAccess.get_file_as_string(HERE + "place.json"))
	_raise_fort()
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


## The fort as fort.py built it: brick with its picture, everything else in the colour of its points.
func _raise_fort() -> void:
	var read = JSON.parse_string(FileAccess.get_file_as_string(HERE + "fort/fort.json"))
	if not read is Dictionary: return
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(HERE + "fort/" + str(read.file)), "", state) != OK:
		push_error("Unreadable fort")
		return
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.85
	var brick := StandardMaterial3D.new()
	brick.roughness = 0.9
	var picture := Image.new()
	if picture.load_jpg_from_buffer(FileAccess.get_file_as_bytes(HERE + "fort/" + str(read.brick.picture))) == OK:
		picture.generate_mipmaps()
		brick.albedo_texture = ImageTexture.create_from_image(picture)
		brick.uv1_scale = Vector3.ONE / float(read.brick.metres)
		brick.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var all := {"plain": paint, "brick": brick}
	fort = doc.generate_scene(state)
	add_child(fort)
	for mesh: MeshInstance3D in fort.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, all.get(mesh.mesh.surface_get_material(i).resource_name, paint))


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

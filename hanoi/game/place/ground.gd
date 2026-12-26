extends Node3D
## The lakes of Ocean Park, stripes at its crossings and the flat land around it, out of data/surfaces.json and data/ground/ (tools/green.py). The level
## ground itself is laid by place/finish.gd.

const Paving := preload("res://addons/anka_world/paving/paving.gd")
const Lagoon := preload("res://addons/anka_world/lagoon/lagoon.gd")
const Relief := preload("res://addons/anka_world/shore/sand_relief.gd")
const SCANS := "res://assets/scans"
const DATA := "res://data/ground/"
const FINISH := "res://data/finish/"
var paving: Paving
var lakes := Lagoon.new()
var surfaces: Dictionary
var relief := Relief.new()
var beach := ShaderMaterial.new()
var _rim := MeshInstance3D.new()
var _main


static func colour(v: Array) -> Color:
	return Color(v[0], v[1], v[2])


func setup(main) -> void:
	_main = main
	surfaces = JSON.parse_string(FileAccess.get_file_as_string("res://data/surfaces.json"))
	var finish: Node3D = main.parts.finish.finish
	if finish.book.is_empty(): return
	paving = finish.paving
	# The town's own water lies flat and level with the streets. The lakes below take its place.
	main.town.without.append("water")
	laid()
	add_child(lakes)
	lakes.open(DATA + "shores.glb.bin", surfaces.water, SCANS)
	sand(finish)
	around(main, finish)


## Level sand as people leave it, in place of the flat finish: its own mesh in each square of the town.
func sand(finish: Node3D) -> void:
	add_child(relief)
	relief.setup(Relief.scanned("res://assets/sand/beach", PackedVector2Array([Vector2.ZERO, Vector2.RIGHT]), 1024 if finish.cheap else 2048))
	beach.shader = preload("sand.gdshader")
	beach.set_shader_parameter("low", Paving.linear(surfaces.rows.sand.low))
	beach.set_shader_parameter("high", Paving.linear(surfaces.rows.sand.high))
	var tones: Dictionary = finish.how.ground.rows.grass
	var at: Array = JSON.parse_string(FileAccess.get_file_as_string(DATA + "plants.json")).town.near
	beach.set_shader_parameter("lawn", Paving.map(DATA + "lawn.bin"))
	beach.set_shader_parameter("lawn_town", Vector4(at[0], at[1], at[2], at[3]))
	beach.set_shader_parameter("grass_low", Paving.linear(tones.low))
	beach.set_shader_parameter("grass_high", Paving.linear(tones.high))
	relief.bind(beach)
	if relief.settling(): RenderingServer.frame_post_draw.connect(_settle)
	finish.still.bind(beach)
	_main.town.together.marks.erase("sand")
	_main.town.materials["sand"] = beach


# Its squares are drawn once by the graphics card and then read back. Only a picture that was really drawn counts, whoever asked for it: a window, a
# capture or somebody's browser.
func _settle() -> void:
	relief.update()
	if not relief.settling(): RenderingServer.frame_post_draw.disconnect(_settle)


func lit(_sun: float) -> void:
	beach.set_shader_parameter("sun", _main.rig.sun_direction)
	# The wind drops in the evening, and the lakes draw the towers out into long lights.
	var calm: float = lerpf(1.0, surfaces.evening.wind, smoothstep(0.0, -0.12, _sun))
	for key in surfaces.water: if lakes.materials.has(key): lakes.materials[key].set_shader_parameter("wind", surfaces.water[key].wind * calm)


## Stripes at the crossings that the map names, as pieces laid a centimetre over the road.
func laid() -> void:
	var plan = JSON.parse_string(FileAccess.get_file_as_string(DATA + "crossings.json"))
	if not plan is Dictionary: return
	var how: Dictionary = surfaces.zebra
	var step: float = how.stripe + how.gap
	var stripes := []
	for row in plan.rows:
		var many := floori((row[3] - 0.5) / step)
		var pose := Transform3D(Basis(Vector3.UP, row[2]), Vector3(row[0], 0.012, row[1]))
		for k in many: stripes.append([pose * Transform3D(Basis(), Vector3(0, 0, (k - (many - 1) * 0.5) * step)), how.depth, how.stripe])
	pieces(stripes, "zebra")


func pieces(rows: Array, finish: String) -> void:
	var blocks := {}
	for row in rows:
		var key := Vector2i(floori(row[0].origin.x / 300.0), floori(row[0].origin.z / 300.0))
		if not blocks.has(key): blocks[key] = PackedVector3Array()
		var c := []
		for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: c.append(row[0] * Vector3(q[0] * row[1] * 0.5, 0, q[1] * row[2] * 0.5))
		blocks[key].append_array([c[0], c[1], c[2], c[0], c[2], c[3]])
	var tone: Dictionary = surfaces.paint[finish]
	var look := paving.material("road", colour(tone.tone), tone.left)
	for corners in blocks.values():
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = corners
		var up := PackedVector3Array()
		up.resize(corners.size())
		up.fill(Vector3.UP)
		data[Mesh.ARRAY_NORMAL] = up
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = look
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 700.0
		add_child(node)


## The town's plan for where its sections are not loaded, and the fields and villages of the delta beyond the map.
func around(main, finish: Node3D) -> void:
	var look := ShaderMaterial.new()
	look.shader = preload("delta.gdshader")
	# Where water and roads are is the engine's to say, which sort of plain ground is our own map's.
	finish.tell_lies(look)
	var land := Image.new()
	land.load_webp_from_buffer(FileAccess.get_file_as_bytes(DATA + "land.bin"))
	land.convert(Image.FORMAT_R8)
	look.set_shader_parameter("land", ImageTexture.create_from_image(land))
	if finish.drifting(): look.set_shader_parameter("drifts", finish.drifting().drifts)
	var town: Array = finish.book.maps.town
	look.set_shader_parameter("town", Vector4(town[0], town[1], town[2], town[3]))
	var tones := PackedVector3Array()
	var rows: Dictionary = finish.how.ground.rows
	for name in rows: tones.append((Paving.linear(rows[name].low) + Paving.linear(rows[name].high)) * 0.5)
	while tones.size() < 16: tones.append(Vector3.ONE * 0.2)
	var drift := PackedVector4Array()
	for name in rows: drift.append(Paving.drift_of(rows[name]))
	drift.resize(16)
	look.set_shader_parameter("drift", drift)
	look.set_shader_parameter("tones", tones)
	# Which row stands for a finish of the town's plan: nothing, road, pavement, path, kerb, plain ground, grass, wood, sand, water, house.
	var row_of := PackedInt32Array()
	for name in ["grass", "road", "pavement", "path", "kerb", "yard", "grass", "leaves", "sand", "grass", "concrete"]: row_of.append(rows.keys().find(name))
	look.set_shader_parameter("row_of", row_of)
	var plane := PlaneMesh.new()
	plane.size = Vector2(40000, 40000)
	plane.subdivide_width = 40
	plane.subdivide_depth = 40
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.material_override = look
	node.position.y = -0.04
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	# From the air the fields must reach the horizon, or a bare band shows under it.
	main.camera.far = 20000.0
	# The last strip between those fields and eye level, twenty kilometres away and all haze.
	var ring := CylinderMesh.new()
	ring.top_radius = 19000.0
	ring.bottom_radius = 19000.0
	ring.height = 1.0
	ring.cap_top = false
	ring.cap_bottom = false
	var haze := ShaderMaterial.new()
	haze.shader = preload("rim.gdshader")
	main.rig.bind(haze)
	main.rig.bind(look)
	_rim.mesh = ring
	_rim.material_override = haze
	_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rim)
	villages()


func step(_dt: float, eye: Vector3) -> void:
	beach.set_shader_parameter("wet", _main.wet.amount)
	_rim.position = Vector3(eye.x, eye.y * 0.5, eye.z)
	_rim.scale.y = maxf(eye.y, 0.1)


func fill(eye: Vector3) -> void: step(0.0, eye)


## Low houses with their trees, as villages of the delta lie: every kilometre or so, 200 to 500 m across. Invented, but for the way they lie.
func villages() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var row: Dictionary = surfaces.villages
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	many.mesh = box
	var poses: Array[Transform3D] = []
	var half := Vector2(1660, 1300)
	for i in int(row.count):
		var turn := i * 2.39996
		var far: float = 1900.0 + 5200.0 * float(i) / float(row.count)
		var at: Vector2 = Vector2(cos(turn), sin(turn) * 0.92) * far + Vector2(dice.randf_range(-300, 300), dice.randf_range(-300, 300))
		var size := dice.randf_range(110, 260)
		var lie := dice.randf() * PI
		for k in int(size * size * PI / 260.0 * row.houses):
			var p: Vector2 = Vector2(dice.randfn(0, 0.5), dice.randfn(0, 0.5)) * size + at
			if absf(p.x) < half.x and absf(p.y) < half.y: continue
			var tall := 3.2 * dice.randi_range(1, 4) + 1.0
			poses.append(Transform3D(Basis(Vector3.UP, lie + (PI / 2 if dice.randf() < 0.5 else 0.0) + dice.randfn(0, 0.08)).scaled_local(Vector3(dice.randf_range(4, 7), tall, dice.randf_range(9, 16))), Vector3(p.x, tall * 0.5, p.y)))
	many.instance_count = poses.size()
	for i in poses.size():
		many.set_instance_transform(i, poses[i])
		var tone: Array = row.tones[dice.randi() % row.tones.size()]
		many.set_instance_color(i, colour(tone))
	var look := ShaderMaterial.new()
	look.shader = preload("village.gdshader")
	_main.rig.bind(look)
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

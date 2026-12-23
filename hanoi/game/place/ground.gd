extends Node3D
## The ground of Ocean Park, its lakes, and the flat land around it, out of data/surfaces.json and data/ground/ (tools/green.py).

const Paving := preload("res://addons/anka_world/paving/paving.gd")
const Lagoon := preload("res://addons/anka_world/lagoon/lagoon.gd")
const SCANS := "res://assets/scans"
const DATA := "res://data/ground/"
var paving := Paving.new()
var lakes := Lagoon.new()
var surfaces: Dictionary
var _rim := MeshInstance3D.new()


static func colour(v: Array) -> Color:
	return Color(v[0], v[1], v[2])


func setup(main) -> void:
	surfaces = JSON.parse_string(FileAccess.get_file_as_string("res://data/surfaces.json"))
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + "plants.json"))
	var town: Array = book.town.land
	var close: Array = book.town.near
	var maps := {"town_near": Vector4(close[0], close[1], close[2], close[3]), "land": Paving.map(DATA + "land.bin"), "near_": Paving.map(DATA + "near.bin"), "town": Vector4(town[0], town[1], town[2], town[3])}
	paving.open(SCANS, surfaces.rows, maps)
	var split: Dictionary = surfaces.split
	paving.split(split.paved, split.lawn, split.edge, split.metres[0], split.metres[1])
	for finish in ["road", "pavement", "path", "kerb", "sand", "wood"]: main.town.materials[finish] = paving.material(finish)
	main.town.materials.grass = paving.material("lawn")
	main.town.materials.ground = paving.material("")
	for finish in surfaces.paint:
		var row: Dictionary = surfaces.paint[finish]
		main.town.materials[finish] = paving.material("road", colour(row.tone), row.left)
	# The town's own water lies flat and level with the streets. The lakes below take its place.
	var nothing := ShaderMaterial.new()
	nothing.shader = Shader.new()
	nothing.shader.code = "shader_type spatial; render_mode unshaded, shadows_disabled; void vertex() { VERTEX = vec3(0.0); }"
	main.town.materials.water = nothing
	laid()
	add_child(lakes)
	lakes.open(DATA + "shores.glb.bin", surfaces.water, SCANS)
	around(main, maps)
	# Air as thick as the aerosol says, in a layer that thins out by 1/e every 1200 m: 0.45 of optical depth is a view of ten kilometres.
	main.rig.environment.fog_enabled = true
	main.rig.environment.fog_density = main.place.aerosol_depth.value / 1200.0


## Stripes at the crossings that the map names, and mended squares of asphalt, as pieces laid a centimetre over the road.
func laid() -> void:
	var plan = JSON.parse_string(FileAccess.get_file_as_string(DATA + "set.json"))
	if not plan is Dictionary: return
	var how: Dictionary = surfaces.zebra
	var step: float = how.stripe + how.gap
	var stripes := []
	for row in plan.get("zebras", []):
		var many := floori((row[3] - 0.5) / step)
		var pose := Transform3D(Basis(Vector3.UP, row[2]), Vector3(row[0], 0.012, row[1]))
		for k in many: stripes.append([pose * Transform3D(Basis(), Vector3(0, 0, (k - (many - 1) * 0.5) * step)), how.depth, how.stripe])
	pieces(stripes, "zebra")
	var mended := []
	for row in plan.get("mended", []): mended.append([Transform3D(Basis(Vector3.UP, row[2]), Vector3(row[0], 0.006, row[1])), row[3], row[4]])
	pieces(mended, "mended")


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
func around(main, maps: Dictionary) -> void:
	var look := ShaderMaterial.new()
	look.shader = preload("delta.gdshader")
	for key in maps: look.set_shader_parameter(key, maps[key])
	var tones := PackedVector3Array()
	for name in surfaces.rows: tones.append((Paving.linear(surfaces.rows[name].low) + Paving.linear(surfaces.rows[name].high)) * 0.5)
	while tones.size() < 16: tones.append(Vector3.ONE * 0.2)
	look.set_shader_parameter("tones", tones)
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
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	haze.albedo_color = Color(0.5, 0.52, 0.55)
	_rim.mesh = ring
	_rim.material_override = haze
	_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rim)
	villages()


func step(_dt: float, eye: Vector3) -> void:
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
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

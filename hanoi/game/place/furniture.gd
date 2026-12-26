extends Node3D
## Street furniture of Ocean Park: lamps, signs, stops, courts, benches and the rest, set by tools/furniture.py in the styles of data/furniture.json.

const Kit := preload("res://addons/anka_world/roadside/kit.gd")
const Bench := preload("res://addons/anka_world/props/bench.gd")
const Grove := preload("res://addons/anka_world/planting/grove.gd")
const Courts := preload("res://addons/anka_world/roadside/courts.gd")
const Lamps := preload("res://addons/anka_world/roadside/lamps.gd")
const Foot := preload("res://addons/anka_world/lighting/foot.gd")
const DATA := "res://data/ground/"
## What takes the sky from the ground at its foot and is round enough, or thin enough, to pass for a post.
const UPRIGHT := ["lamp", "lamp_double", "lamp_low", "lamp_park", "post", "signal", "bollard", "cable_pole", "bin", "planter", "hut", "parasol"]
## And what stands square on it, or on several feet.
const STANDS := ["bench", "booth", "cabin", "gate", "shelter", "charger", "scooter_box", "lounger"]
## Metres to which things throw a shadow.
const SHADE := 70.0
const BLOCK := 200.0
var book: Dictionary
var ware := ShaderMaterial.new()
var plates := ShaderMaterial.new()
var lamps := Lamps.new()
var foot := Foot.new()
var _signals: Array = []
var _clock := 0.0


func setup(main) -> void:
	book = JSON.parse_string(FileAccess.get_file_as_string("res://data/furniture.json"))
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + "set.json"))
	ware.shader = preload("res://addons/anka_world/roadside/ware.gdshader")
	plates.shader = preload("res://addons/anka_world/roadside/plate.gdshader")
	plates.set_shader_parameter("map", Grove.picture(DATA + "signs.bin"))
	for kind in plan.set:
		var poses: Array[Transform3D] = []
		for row in plan.set[kind]: poses.append(pose(row))
		var mesh := make(kind)
		if mesh: spread(mesh, poses, ware, book.seen.get(kind, 250.0), kind)
		if mesh and kind in UPRIGHT: foot.plant(Foot.upright_as(mesh), poses)
		if mesh and kind in STANDS:
			for one in Foot.feet_of(mesh): foot.plant(one[0], poses.map(func(p): return p * one[1]))
		# Each of the three poles that hold a young tree.
		if kind == "stakes":
			for k in 3: foot.plant(Foot.upright(0.028, 1.6), poses.map(func(p): return p * Transform3D(Basis(), Basis(Vector3.UP, k * TAU / 3.0 + 0.4) * Vector3(book.styles.stakes.foot, 0, 0))))
		var style: Dictionary = book.styles.get(kind, {})
		if style.get("mesh", false):
			var wire := ShaderMaterial.new()
			wire.shader = preload("res://addons/anka_world/roadside/mesh_fence.gdshader")
			wire.set_shader_parameter("tone", Color(style.tone))
			spread(Kit.pane(style.long, style.high - 0.1, 0.08), poses, wire, book.seen.get(kind, 250.0), kind + " mesh", false)
	for row in plan.get("roofs", []):
		var one: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, row.turn), Vector3(row.at[0], 0, row.at[1]))]
		spread(Kit.open_roof(book.styles.get("open_roof", {}).merged(row, true)), one, ware, 900.0, "open roof")
	signs(plan)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.65, 0.66, 0.25)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var back: Array[Transform3D] = []
	for row in plan.set.get("shelter", []): back.append(pose(row) * Transform3D(Basis(), Vector3(-0.1, 0, -0.6)))
	spread(Kit.pane(3.0, 1.75, 0.35), back, glass, 200.0, "shelter glass", false)
	var courts := Courts.new()
	add_child(courts)
	courts.setup(plan.courts, ware, book.get("courts", {}))
	add_child(lamps)
	add_child(foot)
	var lit_ := []
	for kind in ["lamp", "lamp_double", "lamp_low", "lamp_park"]:
		var style: Dictionary = book.styles[kind]
		for row in plan.set.get(kind, []):
			for arm in int(style.get("arms", 1)): lit_.append([pose(row) * Kit.lamp_at(style, arm), style.height])
	lamps.setup(lit_, book.get("night", {}))
	var walls: Array = main.parts.finish.fronts.materials() if main.parts.has("finish") else []
	var leaves: Array = main.parts.finish.finish.grove.materials() if main.parts.has("finish") else []
	lamps.reach([ware] + walls + leaves + ([main.parts.ground.beach] if main.parts.has("ground") else []))
	_signals = plan.set.get("signal", [])
	signal_lights()
	cables(plan)


static func pose(row: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, row[3]), Vector3(row[0], row[1], row[2]))


func make(kind: String) -> ArrayMesh:
	if kind == "bench": return bench()
	var style: Dictionary = book.styles.get(kind, {})
	if not style.has("make"):
		push_error("No style for " + kind)
		return null
	if has_method("_" + style.make): return call("_" + style.make, style)
	if style.make == "post": return Kit.post(2.75, 0.038, style.get("banded", false))
	return Kit.new().call(style.make, style)


## One metre of a high kerb of cast stone, bevelled towards the road (+Z or -Z, it is the same on both sides).
func _kerb_high(style: Dictionary) -> ArrayMesh:
	var s := Kit.Shapes.new()
	s.bar(Transform3D(Basis(), Vector3(0, style.high * 0.5 - 0.03, 0)), Vector3(1.0, style.high + 0.06, style.wide), Kit.tone(style.tone, 0.9), 0.02)
	return Kit._done(s)


## Three poles that hold a young tree, tied to it at breast height.
func _stakes(style: Dictionary) -> ArrayMesh:
	var s := Kit.Shapes.new()
	for k in 3:
		var out := Basis(Vector3.UP, k * TAU / 3.0 + 0.4) * Vector3(style.foot, 0, 0)
		var top := Vector3(0, style.high, 0) + out.normalized() * 0.09
		var way := top - out
		var turn := Basis(Quaternion(Vector3.UP, way.normalized()))
		s.bar(Transform3D(turn, (top + out) * 0.5), Vector3(0.055, way.length(), 0.055), Kit.tone(style.tone, 0.9), 0.012)
	return Kit._done(s)


func bench() -> ArrayMesh:
	var style: Dictionary = book.styles.get("bench", {})
	var mesh := Bench.build(style)
	for i in mesh.get_surface_count(): mesh.surface_set_material(i, ware)
	return mesh


## One picture for each block of the town, so that what is far or behind costs nothing.
func spread(mesh: ArrayMesh, poses: Array[Transform3D], look: Material, seen: float, title: String, shade := true, custom := PackedColorArray()) -> void:
	var blocks := {}
	var side := clampf(seen * 0.6, 50.0, BLOCK)
	for i in poses.size():
		var key := Vector2i(floori(poses[i].origin.x / side), floori(poses[i].origin.z / side))
		if not blocks.has(key): blocks[key] = []
		blocks[key].append(i)
	for key in blocks:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = not custom.is_empty()
		many.mesh = mesh
		many.instance_count = blocks[key].size()
		for k in blocks[key].size():
			many.set_instance_transform(k, poses[blocks[key][k]])
			if custom.size(): many.set_instance_custom_data(k, custom[blocks[key][k]])
		var node := MultiMeshInstance3D.new()
		node.name = title
		node.multimesh = many
		node.material_override = look
		# Distance is measured to the middle of the block.
		node.visibility_range_end = seen + side * 0.7
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		if not shade: continue
		# The shadow of a post is seen for a stone's throw, a crane's from anywhere.
		var throws := MultiMeshInstance3D.new()
		throws.name = title + " shade"
		throws.multimesh = many
		throws.material_override = look
		throws.visibility_range_end = (SHADE if mesh.get_aabb().size.y < 15.0 else seen) + side * 0.7
		throws.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(throws)


func signs(plan: Dictionary) -> void:
	var poses: Array[Transform3D] = []
	var cells := PackedColorArray()
	for row in plan.signs:
		poses.append(Transform3D(Basis(Vector3.UP, row[4]).scaled_local(Vector3(row[5], row[6], 1.0)), Vector3(row[1], row[2], row[3])))
		var c: Array = plan.cells[int(row[0])]
		cells.append(Color(c[0], c[1], c[2], c[3]))
	var screen: int = plan.names.find("charger")
	for row in plan.set.get("charger", []):
		var c: Array = plan.cells[screen]
		poses.append(pose(row) * Transform3D(Basis.from_scale(Vector3(0.34, 0.68, 1)), Vector3(0, 1.45, 0.256)))
		cells.append(Color(c[0], c[1], c[2], c[3]))
	spread(Kit.pane(1.0, 1.0, -0.5, true), poses, plates, 260.0, "signs", false, cells)


## The lamps of the traffic lights: red, amber, green, in time with nobody yet.
func signal_lights() -> void:
	var poses: Array[Transform3D] = []
	var tones := PackedColorArray()
	for i in _signals.size():
		for at in Kit.signal_lamps():
			for k in 3:
				poses.append(pose(_signals[i]) * Transform3D(Basis(Vector3.RIGHT, PI / 2), at + Vector3(0, 0.32 - 0.32 * k, 0.1)))
				tones.append(Color(k, absf(cos(_signals[i][3])) > 0.7, 0, 0))
	if poses.is_empty(): return
	var disc := CylinderMesh.new()
	disc.top_radius = 0.12
	disc.bottom_radius = 0.12
	disc.height = 0.02
	disc.radial_segments = 14
	disc.rings = 1
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, disc.get_mesh_arrays())
	var look := ShaderMaterial.new()
	look.shader = preload("res://addons/anka_world/roadside/signal.gdshader")
	spread(mesh, poses, look, 400.0, "signal lights", false, tones)


func cables(plan: Dictionary) -> void:
	var spans := []
	for s in plan.cables:
		for off in [-0.5, 0.0, 0.5]:
			var a := Vector3(s[0], 8.35, s[1])
			var b := Vector3(s[2], 8.35, s[3])
			var side: Vector3 = (b - a).cross(Vector3.UP).normalized() * off
			spans.append([a + side, b + side])
	if spans.is_empty(): return
	var node := MeshInstance3D.new()
	node.mesh = Kit.cables(spans)
	node.material_override = ware
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func lit(sun: float) -> void:
	# Lamps come on a little after sunset.
	var night := smoothstep(0.03, -0.06, sun)
	ware.set_shader_parameter("lit", 6.0 * night)
	plates.set_shader_parameter("glow", 0.04 * night)
	lamps.night = night


func step(_dt: float, eye: Vector3) -> void:
	lamps.update(eye)
	foot.follow(eye)


func fill(eye: Vector3) -> void:
	lamps.update(eye)
	foot.follow(eye)

extends RefCounted
## Data-driven melee and thrown fight props: dimensions, stand-in procedural geometry,
## hand-hollow alignment onto clip `tip` directions, and ground RigidBody3D wrapping.
## Zero game names; games may register custom props and meshes via Props.register().

const Book := preload("book.gd")
const Motions := preload("motions.gd")

const CATALOG_PATH := "res://addons/anka_world/fighting/props.json"
## Standard 0.83 m tapered club/bat profile (stand-in: radius in m by length in m).
const TAPERED_PROFILE := [
	[0.0, 0.0], [0.004, 0.022], [0.016, 0.025], [0.026, 0.017], [0.04, 0.0125],
	[0.28, 0.0135], [0.42, 0.019], [0.54, 0.029], [0.62, 0.0335], [0.79, 0.034],
	[0.815, 0.030], [0.828, 0.016], [0.83, 0.0],
]

static var _loaded := false
static var _catalog := {}
static var _sources := {}
static var _meshes := {}


class PropNode extends Node3D:
	var kind := ""
	var spec := {}

	## World-space strike zone along +Y from the hand hollow.
	func far() -> Vector3:
		return global_transform * Vector3(0.0, float(spec.get("hits", 0.5)), 0.0)


static func _ensure() -> void:
	if _loaded: return
	_loaded = true
	if not FileAccess.file_exists(CATALOG_PATH):
		push_error("Missing fighting props catalog " + CATALOG_PATH)
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	if not data is Dictionary or not data.has("props"):
		push_error("Invalid fighting props catalog " + CATALOG_PATH)
		return
	_sources = data.get("sources", {}).duplicate(true)
	for kind in data.props:
		_catalog[str(kind)] = (data.props[kind] as Dictionary).duplicate(true)


## Registers or overrides a prop kind at runtime. Supply `grip`, `tip`, `hits`, `thick`, `mass`,
## optional `guard`, `block`, `throwable`, `builder` (Callable returning Node3D), and `source`.
static func register(kind: String, spec_in: Dictionary) -> void:
	_ensure()
	_catalog[kind] = spec_in.duplicate(true)
	if spec_in.has("source"):
		_sources[kind] = str(spec_in.source)
	_meshes.erase(kind)


static func has_kind(kind: String) -> bool:
	_ensure()
	return _catalog.has(kind)


static func spec(kind: String) -> Dictionary:
	_ensure()
	return _catalog.get(kind, {})


static func known() -> Array:
	_ensure()
	return _catalog.keys()


static func sources() -> Dictionary:
	_ensure()
	return _sources.duplicate(true)


## Builds a PropNode with origin at the right-hand grip hollow and +Y running toward the striking end.
## Pass `custom_node` to supply a bespoke game mesh instead of the stand-in geometry.
static func make(kind: String, custom_node: Node3D = null) -> PropNode:
	_ensure()
	if not _catalog.has(kind):
		push_error("Unknown fighting prop kind: " + kind)
		return null
	var row: Dictionary = _catalog[kind]
	var out := PropNode.new()
	out.kind = kind
	out.spec = row.duplicate(true)
	out.name = kind.capitalize()
	if custom_node != null:
		if not bool(row.get("pre_aligned", false)):
			custom_node.position.y -= float(row.get("grip", 0.0))
		out.add_child(custom_node)
		return out
	if row.has("builder") and row.builder is Callable and (row.builder as Callable).is_valid():
		var built: Node3D = (row.builder as Callable).call(row)
		if built != null:
			out.add_child(built)
			return out
	if not _meshes.has(kind):
		_meshes[kind] = _build_mesh(row)
	var seen := MeshInstance3D.new()
	seen.mesh = _meshes[kind]
	seen.position.y = -float(row.get("grip", 0.0))
	out.add_child(seen)
	return out


## Wraps a PropNode into a loose ground/flying RigidBody3D (layer 0 so walkers do not trip on it).
static func loose(what: Node3D, velocity := Vector3.ZERO, place := Transform3D.IDENTITY, scenery_mask := 1) -> RigidBody3D:
	_ensure()
	var kind: String = what.kind if "kind" in what else str(what.get_meta("prop", ""))
	var row: Dictionary = _catalog.get(kind, {"grip": 0.15, "tip": 0.55, "thick": 0.03, "mass": 0.8})
	var body := RigidBody3D.new()
	var at := place if place != Transform3D.IDENTITY else ((what.global_transform if what.is_inside_tree() else what.transform).orthonormalized())
	body.mass = maxf(float(row.get("mass", 0.8)), 0.1)
	body.collision_layer = 0
	body.collision_mask = scenery_mask
	body.angular_damp = 1.5
	body.linear_damp = 0.4
	body.set_meta("prop", kind)
	var shape := CollisionShape3D.new()
	var length := float(row.get("grip", 0.15)) + float(row.get("tip", 0.55))
	var thick := float(row.get("thick", 0.03))
	if str(row.get("shape", "")) == "box" and row.has("box"):
		var b: Array = row.box
		var box := BoxShape3D.new()
		box.size = Vector3(float(b[0]), float(b[1]), float(b[2]))
		shape.shape = box
	else:
		var cap := CapsuleShape3D.new()
		cap.radius = thick
		cap.height = maxf(length, thick * 2.1)
		shape.shape = cap
	shape.position.y = (float(row.get("tip", 0.55)) - float(row.get("grip", 0.15))) * 0.5
	body.add_child(shape)
	if what.get_parent():
		what.get_parent().remove_child(what)
	body.add_child(what)
	what.transform = Transform3D.IDENTITY
	body.transform = at
	body.linear_velocity = velocity
	body.angular_velocity = Vector3(velocity.z, 0.6, -velocity.x) * 1.4
	return body


## Aligns a held prop inside `figure` to the live hand bone's fist hollow and clip `tip` direction.
## Returns the updated smoothed aim direction (in figure +Z space).
static func carry(prop: Node3D, rig: Skeleton3D, figure: Node3D, clip: String, t: float, book: Book, leaned: float, prev_aim: Vector3, hand_side := "Right", bone_names := {}) -> Vector3:
	if not is_instance_valid(prop) or not is_instance_valid(rig) or not is_instance_valid(figure):
		return prev_aim
	var s := "L" if hand_side.begins_with("L") or hand_side == "left" else "R"
	var map := bone_names if not bone_names.is_empty() else Motions.humanoid()
	var hand_idx := rig.find_bone(map.get(s + " Hand", ("Left" if s == "L" else "Right") + "Hand"))
	if hand_idx < 0: return prev_aim
	var meta_key := "_fight_fist_" + s
	var fist: Dictionary = rig.get_meta(meta_key) if rig.has_meta(meta_key) else Motions.fist(rig, s, map)
	if not rig.has_meta(meta_key):
		rig.set_meta(meta_key, fist)
	var hand := figure.global_transform.affine_inverse() * rig.global_transform * rig.get_bone_global_pose(hand_idx)
	var want := Book.tip(book.moves[clip], t, book.mirrored) if book != null and book.moves.has(clip) else Vector3.ZERO
	var says := want != Vector3.ZERO
	if not says:
		want = (hand.basis * (fist.along as Vector3)).normalized()
	var aim := prev_aim if prev_aim.length_squared() > 1e-4 else want
	var soon := says and t > 0.06
	aim = want if soon else (aim.slerp(want, 0.35).normalized() if aim.dot(want) > -0.99 else want)
	var points := aim.rotated(Vector3.RIGHT, leaned) if says else aim
	var side := points.cross(Vector3.FORWARD if absf(points.z) < 0.9 else Vector3.RIGHT).normalized()
	prop.transform = Transform3D(Basis(side, points, side.cross(points)), hand * (fist.middle as Vector3))
	return aim


static func clear_cache() -> void:
	_meshes.clear()


static func _build_mesh(row: Dictionary) -> ArrayMesh:
	var shape := str(row.get("shape", "tapered"))
	var main_col := str(row.get("color", "#c9ced6"))
	var grip_col := str(row.get("grip_color", "#20242b"))
	var accent_col := str(row.get("accent_color", "#d64848"))
	if shape == "box":
		var mesh := ArrayMesh.new()
		var b: Array = row.get("box", [0.10, 0.21, 0.06])
		var block := BoxMesh.new()
		block.size = Vector3(float(b[0]), float(b[1]), float(b[2]))
		var tool := SurfaceTool.new()
		tool.append_from(block, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, float(b[1]) * 0.5, 0.0)))
		tool.set_material(_paint(main_col, 0.95, 0.0))
		tool.commit(mesh)
		return mesh
	if shape == "pole":
		var mesh := ArrayMesh.new()
		var total := float(row.get("grip", 0.32)) + float(row.get("tip", 1.26))
		var r := float(row.get("thick", 0.025)) * 0.55
		var segs := maxi(3, int(round(total / 0.25)))
		var pole := [[0.0, 0.0], [0.004, r]]
		for i in segs:
			var a := total * float(i) / float(segs)
			var b := total * float(i + 1) / float(segs)
			pole.append_array([[a + 0.01, r], [b - 0.014, r * 0.96], [b - 0.006, r * 1.16], [b, r * 1.16]])
		pole.append([total + 0.002, 0.0])
		_turned(mesh, pole, _paint(main_col, 0.58, 0.0), 12)
		var band_a := clampf(total * 0.75, 0.1, total - 0.08)
		_turned(mesh, [[band_a, r * 1.15], [band_a + 0.025, r * 1.32], [band_a + 0.05, r * 1.15]], _paint(accent_col, 0.78, 0.0), 12)
		return mesh
	# Default: tapered bat/club scaled to spec length.
	var mesh := ArrayMesh.new()
	var total_len := float(row.get("grip", 0.17)) + float(row.get("tip", 0.66))
	var scale_len := total_len / 0.83
	var scaled := []
	for pt in TAPERED_PROFILE:
		scaled.append([float(pt[0]) * scale_len, float(pt[1])])
	var grip_end := 0.28 * scale_len
	_turned(mesh, scaled.filter(func(p): return p[0] <= grip_end + 0.002), _paint(grip_col, 0.92, 0.0), 16)
	_turned(mesh, scaled.filter(func(p): return p[0] >= grip_end - 0.002), _paint(main_col, 0.36, 0.7), 16)
	var stripe_a := 0.54 * scale_len
	var stripe_b := 0.56 * scale_len
	_turned(mesh, [[stripe_a, 0.0295], [stripe_b, 0.031]], _paint(accent_col, 0.5, 0.0), 16)
	return mesh


static func _turned(mesh: ArrayMesh, rows: Array, paint: Material, sides := 16) -> void:
	if rows.size() < 2: return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, rows.size()):
		for s in sides:
			for corner in [[i - 1, s], [i, s], [i, s + 1], [i - 1, s], [i, s + 1], [i - 1, s + 1]]:
				var turn := TAU * float(corner[1]) / float(sides)
				var row: Array = rows[corner[0]]
				var slope := (float(rows[i][1]) - float(rows[i - 1][1])) / maxf(float(rows[i][0]) - float(rows[i - 1][0]), 1e-4)
				tool.set_normal(Vector3(cos(turn), -slope, sin(turn)).normalized())
				tool.add_vertex(Vector3(cos(turn) * float(row[1]), float(row[0]), sin(turn) * float(row[1])))
	tool.set_material(paint)
	tool.commit(mesh)


static func _paint(color_str: String, rough: float, metal := 0.0) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = Color(color_str)
	out.roughness = rough
	out.metallic = metal
	out.cull_mode = BaseMaterial3D.CULL_DISABLED
	return out

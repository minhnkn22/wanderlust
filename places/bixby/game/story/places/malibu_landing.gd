extends Node3D
## Malibu Pier on the surveyed southern road, as wide and long as the browser game has it: gate, shore houses, 160 m of walk and the two
## houses at its end. sources/through/malibu_landing/ bakes it from src/pier.js and says what was measured.
##
##   func _on_came(part):                                      # the road's `came`: more than once for one stretch, and for all of them
##       if Landing.stands_on(part): Landing.new().setup(part) # hangs itself on the stretch and goes with it
##   landing.light(night)                                      # 0 by day, 1 after dark: whenever it changes
##
## It is built bit by bit, some milliseconds a frame; `all()` finishes it behind a curtain. The stretch keeps feet and wheels: `part.town.footing`.
const Bits := preload("res://addons/anka_world/display/bits.gd")
const Pictures := preload("res://addons/anka_world/pictures.gd")
const Panels := preload("res://addons/anka_world/landscape/profile_surface.gd")
const Look := preload("res://data/story/malibu_landing/pier.gdshader")
const DATA := "res://data/story/malibu_landing/"
const NAME := &"MalibuLanding"
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_SNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
const FADE := 12.0

## Everything a caller may want to bind once more, such as weather.
var materials: Array[ShaderMaterial] = []
## Whether it is all there.
var whole := false
var budget_ms := 2.5

static var _told := {}
var _place := {}
var _part: Node3D
var _bits := Bits.new()
var _mat := ShaderMaterial.new()
var _lamps: Array[OmniLight3D] = []
var _night := 0.0
var _boxes := {}


## Paving between the highway and the planks: footing.gd asks `at.has_point` and then `height`.
class Forecourt extends RefCounted:
	var paving := Panels.new()
	var land: RefCounted
	var frame := Transform3D.IDENTITY
	var rect := Rect2()

	func has_point(p: Vector2) -> bool:
		if not rect.has_point(p): return false
		var q := frame * Vector3(p.x, 0.0, p.y)
		# The highway's own triangles go first, so there is one answer along their edge.
		return is_finite(paving.sample(q.x, q.z).x) and not is_finite(land.road_height(p.x, p.y))

	func height(x: float, z: float) -> float:
		var q := frame * Vector3(x, 0.0, z)
		return paving.sample(q.x, q.z).x - frame.origin.y


static func place() -> Dictionary:
	if _told.is_empty(): _told = JSON.parse_string(FileAccess.get_file_as_string(DATA + "place.json"))
	return _told


## The pier's frame in the metres of a stretch, wherever that stretch has its zero.
static func frame(part: Node3D) -> Transform3D:
	var told := place()
	return Transform3D(Basis(Vector3.UP, told.yaw), Vector3(told.at[0] - part.at.x, told.deck, told.at[1] - part.at.y))


## Whether the road passes the gate on this stretch, and no pier stands there yet. Two resident neighbours can never both say yes: only one
## has the pavement abreast of the gate, and at a join the first to be asked keeps it.
static func stands_on(part: Node3D, but: Node = null) -> bool:
	if part == null or not part.get("scene") or not part.scene.has_method("road_height"): return false
	var gate := frame(part) * Vector3(place().road[0], 0.0, place().road[1])
	if not is_finite(part.scene.road_height(gate.x, gate.z)): return false
	var beside: Array = part.get_parent().get_children() if part.get_parent() else [part]
	for one: Node in beside:
		if one.is_queued_for_deletion(): continue
		var there := one.get_node_or_null(NodePath(NAME))
		if there and there != but and not there.is_queued_for_deletion(): return false
	return true


## Before or after it hangs on the stretch. False, and it frees itself, where it does not belong.
func setup(part: Node3D) -> bool:
	if _part: return _part == part
	if (get_parent() != null and get_parent() != part) or not stands_on(part, self):
		queue_free()
		return false
	name = NAME
	if get_parent() == null: part.add_child(self)
	_part = part
	_place = place()
	add_to_group("coastal_lights")
	transform = frame(part)
	_materials()
	_bits.add(_clear_plants)
	_bits.add(_contact)
	_bits.add(_forecourt)
	_bits.add(_picture.bind("planks"))
	_bits.add(_picture.bind("signs"))
	_bits.add(_open.bind("pier.bin", _piece))
	_bits.add(_open.bind("palms.bin", _palms))
	_bits.add(_lights)
	set_process(true)
	return true


func _process(_dt: float) -> void:
	if _part == null: return
	# A stretch lets go of its ground a moment before it goes.
	if _part.scene == null: _bits.drop()
	if _bits.more(budget_ms): return
	whole = true
	set_process(false)


func all() -> void:
	_bits.all()
	whole = true
	set_process(false)


## 0 by day, 1 in the dark.
func light(night: float) -> void:
	_night = clampf(night, 0.0, 1.0)
	_mat.set_shader_parameter("night", _night)
	for lamp in _lamps:
		lamp.visible = _night > 0.02
		lamp.light_energy = _night * float(lamp.get_meta(&"power"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _bits: _bits.drop()


func _materials() -> void:
	_mat.shader = Look
	_mat.set_shader_parameter("sea", _part.scene.sea_level)
	_mat.set_shader_parameter("puddles", 0.35)
	_mat.set_shader_parameter("night", _night)
	materials = [_mat]
	# The stretch tells its materials when the zero of the world moves.
	_part.materials.append(_mat)
	_mat.set_shader_parameter("anka_origin", Vector2(_part.at) - Vector2(_part.position.x, _part.position.z))
	var road := _part.get_parent()
	var look = road.get("look") if road else null
	if look is Dictionary and look.has("bind"):
		look.bind.call(_mat)
		_mat.set_shader_parameter("anka_air_share", 1.0)


func _picture(which: String) -> void:
	_mat.set_shader_parameter(which, Pictures.load_texture(DATA + which + ".bin"))


# -- What it shows --

## Hands each mesh of a file to `work`, one bit each: bake.mjs wrote it.
func _open(file: String, work: Callable) -> void:
	var raw := FileAccess.get_file_as_bytes(DATA + file)
	if raw.slice(0, 4).get_string_from_ascii() != "MLP1":
		push_error("No pier in " + file)
		return
	var head := 8 + raw.decode_u32(4)
	for row: Dictionary in JSON.parse_string(raw.slice(8, head).get_string_from_utf8()).meshes:
		_bits.add(func(): work.call(row, _mesh(row, raw.slice(head + int(row.at), head + int(row.at) + int(row.packed)))))


static func _mesh(row: Dictionary, packed: PackedByteArray) -> ArrayMesh:
	var data := packed.decompress(int(row.bytes), FileAccess.COMPRESSION_DEFLATE)
	var n := int(row.vertices)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data.slice(0, 12 * n).to_vector3_array()
	arrays[Mesh.ARRAY_CUSTOM1] = data.slice(12 * n, 16 * n)
	arrays[Mesh.ARRAY_CUSTOM0] = data.slice(16 * n, 20 * n)
	arrays[Mesh.ARRAY_TEX_UV] = data.slice(20 * n, 28 * n).to_vector2_array()
	arrays[Mesh.ARRAY_INDEX] = data.slice(28 * n).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, FORMAT)
	return mesh


static func _vec(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])


func _piece(row: Dictionary, mesh: ArrayMesh) -> void:
	var far: bool = row.name.ends_with("_far")
	var key: String = row.name.trim_suffix("_far")
	var near: float = _place.near[key]
	if not far: _boxes[key] = AABB(_vec(row.low), _vec(row.high) - _vec(row.low))
	var body := MeshInstance3D.new()
	body.name = row.name
	body.mesh = mesh
	body.material_override = _mat
	# Both are measured to the middle of one box, or there would be a place where neither shows.
	body.custom_aabb = _boxes[key]
	# One or the other, by the way to its middle, with some metres in which neither flickers.
	body.visibility_range_begin = near if far else 0.0
	body.visibility_range_end = float(_place.far) if far else near
	body.visibility_range_begin_margin = FADE if far else 0.0
	body.visibility_range_end_margin = 0.0 if far else FADE
	if far: body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)


## The palms that the laser saw along the highway and the beach here, each on the drawn ground.
func _palms(row: Dictionary, mesh: ArrayMesh) -> void:
	var roots: Array[Transform3D] = []
	for palm: Array in _place.palms:
		if palm[0] != row.name: continue
		var p := transform * Vector3(palm[1], 0.0, palm[2])
		var y: float = _part.scene.terrain_height(p.x, p.z)
		if not is_finite(y) or y < _part.scene.sea_level + 0.4 or is_finite(_part.scene.road_height(p.x, p.z)): continue
		var wide: float = palm[3] * (1.3 if row.name == "date" else 1.0)
		var stand := Basis(Vector3.UP, palm[1] * 1.7) * Basis.from_scale(Vector3(wide, palm[3], wide))
		roots.append(Transform3D(stand, transform.basis.inverse() * (Vector3(p.x, y, p.z) - position)))
	if roots.is_empty(): return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = roots.size()
	for i in roots.size(): many.set_instance_transform(i, roots[i])
	var grove := MultiMeshInstance3D.new()
	grove.name = "Palms_" + row.name
	grove.multimesh = many
	grove.material_override = _mat
	add_child(grove)


func _lights() -> void:
	for row: Array in _place.lights:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(row[0], row[1], row[2])
		lamp.omni_range = row[3]
		lamp.light_color = Color(1.0, 0.74, 0.43)
		lamp.shadow_enabled = false
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 90.0
		lamp.distance_fade_length = 40.0
		lamp.set_meta(&"power", row[4])
		_lamps.append(lamp)
		add_child(lamp)
	light(_night)


# -- What one stands on and runs into --

func _contact() -> void:
	var footing: RefCounted = _part.town.footing
	var turned := transform.basis
	for d: Array in _place.decks:
		var mid := transform * Vector3((d[0] + d[2]) * 0.5, 0.0, (d[1] + d[3]) * 0.5)
		var half := Vector2(d[2] - d[0], d[3] - d[1]) * 0.5
		# Whoever is on the sand is asked for with their own height, and stays there.
		footing.floors.append({"min_x": mid.x - half.x, "max_x": mid.x + half.x, "min_z": mid.z - half.y, "max_z": mid.z + half.y,
				"y": position.y, "rotation": _place.yaw, "low": position.y - _place.under, "high": 1e6})
	var told: Dictionary = _place.contact
	var boxes := []
	for b: Array in told.boxes:
		boxes.append({"at": transform * Vector3(b[0], b[4] * 0.5 - 0.1, b[1]), "size": Vector3(b[2], b[4] + 0.2, b[3]), "rotation": _place.yaw})
	footing.add_boxes(boxes)
	var walls := []
	for r: Array in told.rails:
		var a := transform * Vector3(r[0], 0.0, r[1])
		var b := transform * Vector3(r[2], 0.0, r[3])
		walls.append([a.x, a.z, b.x, b.z, position.y + told.rail_top, _part.scene.sea_level - 20.0 if r[4] else position.y - told.rail_foot])
	for q: Array in told.posts:
		var p := transform * Vector3(q[0], 0.0, q[1])
		for axis: Vector3 in [turned.x, turned.z]:
			var by: Vector3 = axis * (float(q[2]) * 0.5)
			walls.append([p.x - by.x, p.z - by.z, p.x + by.x, p.z + by.z, position.y + q[3], position.y - 0.3])
	footing.add_walls(walls)


## The strip from the edge of the highway to the first plank, whose grade follows the highway's.
func _forecourt() -> void:
	var how: Dictionary = _place.forecourt
	var land: RefCounted = _part.scene
	var court := Forecourt.new()
	court.land = land
	court.frame = transform.affine_inverse()
	var paving := court.paving
	var skirt := Panels.new()
	var rows := []
	var box := Rect2()
	var u: float = -how.half
	while u <= how.half + 0.01:
		# The last of the pavement on the way from its middle to the planks.
		var v: float = how.from
		if not is_finite(_road_at(u, v)):
			push_warning("No highway abreast of Malibu Pier")
			return
		while v < how.to and is_finite(_road_at(u, v + 0.05)): v += 0.05
		if v > how.to - 0.3: return
		var y := _road_at(u, v)
		rows.append([Vector3(u, y, v), Vector3(u, lerpf(y, 0.0, 0.62) - 0.004, lerpf(v, how.to, 0.6)), Vector3(u, -0.012, how.to + 0.03)])
		u += how.step
	for row: Array in rows:
		for i in 3:
			paving.points.append(row[i])
			paving.normals.append(Vector3.UP)
			paving.uv.append(Vector2.ZERO)
			var p := transform * (row[i] as Vector3)
			box = Rect2(p.x, p.z, 0.0, 0.0) if not box.has_area() and paving.points.size() == 1 else box.expand(Vector2(p.x, p.z))
	for i in rows.size() - 1:
		for k in 2:
			var a := 3 * i + k
			for t: Array in [[a, a + 3, a + 4], [a, a + 4, a + 1]]:
				if not paving.add(t[0], t[1], t[2]): paving.add(t[0], t[2], t[1])
	for side: Array in [rows[0], rows[-1]]:
		for k in 2:
			var a: Vector3 = side[k]
			var b: Vector3 = side[k + 1]
			var deep := []
			for p: Vector3 in [a, b]:
				var q := transform * p
				var y: float = land.terrain_height(q.x, q.z)
				deep.append(Vector3(p.x, minf(p.y - 0.1, (y - position.y if is_finite(y) else p.y) - 0.3), p.z))
			skirt.panel(a, b, deep[1], deep[0], Vector3(signf(a.x), 0.0, 0.0))
	court.rect = box.grow(0.05)
	_part.town.footing.places.append({"at": court, "height": court.height})
	var points := paving.points.duplicate()
	points.append_array(skirt.points)
	var index := paving.triangles.duplicate()
	for i in skirt.triangles: index.append(i + paving.points.size())
	var tone := PackedByteArray([0, 0, 0, 16]) # as bake.mjs packs it: the root of the light, and plain paint
	for i in 3: tone[i] = roundi(sqrt(how.colour[i]) * 255.0)
	var paint := PackedByteArray()
	var normals := PackedByteArray()
	for i in points.size():
		paint.append_array(tone)
		var n: Vector3 = paving.normals[i] if i < paving.normals.size() else skirt.normals[i - paving.normals.size()]
		normals.append_array(PackedByteArray([roundi(n.x * 127.0) & 255, roundi(n.y * 127.0) & 255, roundi(n.z * 127.0) & 255, 0]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_CUSTOM0] = paint
	arrays[Mesh.ARRAY_CUSTOM1] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, FORMAT)
	var body := MeshInstance3D.new()
	body.name = "Forecourt"
	body.mesh = mesh
	body.material_override = _mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.visibility_range_end = 900.0
	add_child(body)


## The highway's height there over the planks, in the pier's metres, or NAN beside it.
func _road_at(u: float, v: float) -> float:
	var p := transform * Vector3(u, 0.0, v)
	return _part.scene.road_height(p.x, p.z) - position.y


# -- What the survey saw from the air and the pier now is --

func _in(areas: Array, p: Vector3) -> bool:
	var q := transform.affine_inverse() * p
	for a: Array in areas:
		if q.x > a[0] and q.x < a[2] and q.z > a[1] and q.z < a[3]: return true
	return false


## No cypress through the planks: roots that the section guessed inside the footprint.
func _clear_plants() -> void:
	var growth = _part.scene.get("growth")
	if growth == null: return
	var stride: int = growth.STRIDE
	var box := Rect2()
	for key: Vector2i in growth._cells.keys():
		var rows: PackedFloat32Array = growth._cells[key]
		var kept := PackedFloat32Array()
		for i in range(0, rows.size(), stride):
			if _in(_place.bare, Vector3(rows[i + 1], 0.0, rows[i + 3])): continue
			kept.append_array(rows.slice(i, i + stride))
		if kept.size() == rows.size(): continue
		growth._cells[key] = kept
		var cell := Rect2(Vector2(key) * float(growth.CELL), Vector2.ONE * float(growth.CELL))
		box = box.merge(cell) if box.has_area() else cell
	var road := _part.get_parent()
	var grove = road.get("_foliage") if road else null
	if grove and box.has_area(): grove.forget(Rect2(box.position + Vector2(_part.position.x, _part.position.z), box.size))

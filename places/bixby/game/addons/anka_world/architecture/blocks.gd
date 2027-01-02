extends Node3D
## Far merged blocks of authored kit houses built offline by tools/houses/far_blocks.py.
##
##   var far := preload("res://addons/anka_world/architecture/blocks.gd").new()
##   add_child(far)
##   far.open(meta_path, bin_path)                         # plain.json + plain.bin from far_blocks.py
##   far.build(buildings)                                  # one draw call per block_size cell
##   far.attach_near(near_node, building_pos, height)      # switches near -> far without popping
##   far.zoom(scope_factor)                                # optional: scope/telephoto range scale
##
## Every block is one MeshInstance3D with one surface (1 draw call per block, or fewer if
## block_size spans several blocks or is <= 0 to merge everything into one mesh). Buildings
## taller than `tall_limit` are skipped so skyline landmarks stay detailed.

const FLOATS := 14
const SHADER := preload("blocks.gdshader")

## Side of one merged block cell in metres. Set <= 0.0 to merge the whole district into one mesh.
var block_size := 64.0
## No house turns into its far form nearer to the eye than this many metres. Godot counts from the middle of a
## block, so half the diagonal of the block is added, and the near houses in its middle stay that much longer.
var switch_distance := 110.0
## Cross-fade / hysteresis margin in metres around switch_distance so transitions do not pop.
var fade_margin := 12.0
## Fade mode applied to far blocks (VISIBILITY_RANGE_FADE_DEPENDENCIES cross-fades with attached near nodes).
var fade_mode := GeometryInstance3D.VISIBILITY_RANGE_FADE_DEPENDENCIES
## Optional maximum building height (metres) eligible for far blocks. Taller landmarks stay detailed.
var tall_limit := INF
## Shadow setting for far block meshes (off by default: distant blocks lie beyond shadow cascades).
var cast_shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
## Generate mesh tangents (enable when supplying a custom normal-mapped material).
var generate_tangents := false
## Material applied to far blocks. Null creates a ShaderMaterial on blocks.gdshader.
var material: Material = null

## Built block nodes keyed by Vector2i cell coordinate.
var blocks := {}
## Per-form bounds from plain.json: form_name -> {"min": Vector3, "max": Vector3}.
var bounds := {}
## Summary of the most recent build().
var stats := {}
## Reason the last open() returned false, empty on success.
var why := ""

var _forms := {}
var _zoom := 1.0
var _default_material: ShaderMaterial = null
static var _cache := {}


## Loads offline-baked plain.json + plain.bin into memory (cached by path).
func open(meta_path: String, bin_path: String) -> bool:
	why = ""
	var key := meta_path + "|" + bin_path
	if _cache.has(key):
		var cached: Dictionary = _cache[key]
		_forms = cached.forms
		bounds = cached.bounds
		return true
	if not FileAccess.file_exists(meta_path) or not FileAccess.file_exists(bin_path):
		why = "Far blocks pack missing: %s / %s" % [meta_path, bin_path]
		return false
	var meta = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	if not meta is Dictionary or int(meta.get("floats", 0)) != FLOATS or not meta.get("rows") is Dictionary:
		why = "Invalid far blocks metadata: " + meta_path
		return false
	var count := int(meta.get("count", 0))
	var compressed := FileAccess.get_file_as_bytes(bin_path)
	var raw := PackedFloat32Array()
	if count > 0:
		var decompressed := compressed.decompress(count * FLOATS * 4, FileAccess.COMPRESSION_GZIP)
		if decompressed.size() != count * FLOATS * 4:
			why = "Corrupt far blocks binary: " + bin_path
			return false
		raw = decompressed.to_float32_array()
	var parsed_forms := {}
	var parsed_bounds := {}
	var meta_bounds: Dictionary = meta.get("bounds", {})
	for kind: String in meta.rows:
		var entry: Array = meta.rows[kind]
		var form := _unpack_form(raw, int(entry[0]), int(entry[1]))
		parsed_forms[kind] = form
		if meta_bounds.has(kind):
			var b: Dictionary = meta_bounds[kind]
			parsed_bounds[kind] = {
				"min": Vector3(b.min[0], b.min[1], b.min[2]),
				"max": Vector3(b.max[0], b.max[1], b.max[2]),
			}
		else:
			parsed_bounds[kind] = _measure_bounds(form[0])
	_cache[key] = {"forms": parsed_forms, "bounds": parsed_bounds}
	_forms = parsed_forms
	bounds = parsed_bounds
	return true


## Loads forms directly from memory: {name: PackedFloat32Array (14 floats/vertex)}.
func load_forms(packed: Dictionary) -> void:
	_forms = {}
	bounds = {}
	for kind: String in packed:
		var raw: PackedFloat32Array = packed[kind]
		var n := raw.size() / FLOATS
		var form := _unpack_form(raw, 0, n)
		_forms[kind] = form
		bounds[kind] = _measure_bounds(form[0])


func has_form(kind: String) -> bool:
	return _forms.has(kind)


## Height of a baked form above its lowest vertex, or 0 if unknown.
func form_height(kind: String) -> float:
	if not bounds.has(kind): return 0.0
	var b: Dictionary = bounds[kind]
	return (b.max as Vector3).y - (b.min as Vector3).y


## Block cell for a world/local XZ position.
func cell_of(pos: Vector3) -> Vector2i:
	if block_size <= 0.0: return Vector2i.ZERO
	var inv := 1.0 / block_size
	return Vector2i(floori(pos.x * inv), floori(pos.z * inv))


## Returns the far block MeshInstance3D covering a building at `pos` with `height`, or null.
func block_for(pos: Vector3, height := 0.0) -> MeshInstance3D:
	if height > tall_limit: return null
	return blocks.get(cell_of(pos))


## Ensures the default ShaderMaterial exists and returns the active material.
func active_material() -> Material:
	if material != null: return material
	if _default_material == null:
		_default_material = ShaderMaterial.new()
		_default_material.shader = SHADER
	return _default_material


## Binds environment/field.gd (or environment/still.gd) to the default material.
func bind_field(field: Object) -> void:
	var mat := active_material()
	if field != null and mat is ShaderMaterial and field.has_method("bind"):
		field.bind(mat)


## Binds lighting/light_rig.gd to the default material so aerial perspective matches the sky.
func bind_rig(rig: Object, air_share := 1.0) -> void:
	var mat := active_material()
	if rig != null and mat is ShaderMaterial and rig.has_method("bind"):
		rig.bind(mat)
		mat.set_shader_parameter("anka_air_share", air_share)


## Updates night window illumination on the default material.
func set_night(level: float, glow := 1.3, lit_share := 0.45) -> void:
	var mat := active_material()
	if mat is ShaderMaterial:
		mat.set_shader_parameter("anka_blocks_night", clampf(level, 0.0, 1.0))
		mat.set_shader_parameter("anka_blocks_glow", glow)
		mat.set_shader_parameter("anka_blocks_lit_share", clampf(lit_share, 0.0, 1.0))


## Builds one merged MeshInstance3D per non-empty block cell.
## Each item in `buildings` is a Dictionary:
##   type: String, at: Vector3 | [x, y, z], yaw: float (default 0),
##   stretch: float (default 1, X scale) or scale: Vector3 | [sx, sy, sz],
##   height: float (optional, overrides form height for tall_limit check),
##   tint: Color (optional multiplier on vertex RGB).
func build(buildings: Array) -> Dictionary:
	clear()
	var t0 := Time.get_ticks_usec()
	var mat := active_material()
	var grouped := {}      # cell -> Array of [form, Transform3D, normal_basis, flip_winding, tint, luck]
	var counts := {}       # cell -> int vertex count
	var merged_buildings := 0
	var skipped_tall := 0
	var skipped_missing := 0

	for b: Dictionary in buildings:
		var kind: String = str(b.get("type", ""))
		if not _forms.has(kind):
			skipped_missing += 1
			continue
		var form: Array = _forms[kind]
		var verts: PackedVector3Array = form[0]
		if verts.is_empty():
			continue
		var sc := _read_scale(b)
		if absf(sc.x) < 1e-4 or absf(sc.y) < 1e-4 or absf(sc.z) < 1e-4:
			continue
		var h := float(b.get("height", form_height(kind) * absf(sc.y)))
		if h > tall_limit:
			skipped_tall += 1
			continue
		var origin := _read_vec3(b.get("at", Vector3.ZERO))
		var yaw := float(b.get("yaw", 0.0))
		var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(sc)
		var xform := Transform3D(basis, origin)
		# Inverse-transpose preserves surface normals under non-uniform stretch/scale.
		var inv_t := basis.inverse().transposed()
		var flip := basis.determinant() < 0.0
		var tint: Color = b.get("tint", Color.WHITE)
		var cell := cell_of(origin)
		if not grouped.has(cell):
			grouped[cell] = []
			counts[cell] = 0
		# Houses of one kind light windows of their own at night.
		var luck := fposmod(origin.x * 0.1931 + origin.y * 0.0717 + origin.z * 0.3173, 1.0)
		grouped[cell].append([form, xform, inv_t, flip, tint, luck])
		counts[cell] += verts.size()
		merged_buildings += 1

	var total_triangles := 0
	for cell: Vector2i in grouped:
		var n_verts: int = counts[cell]
		if n_verts <= 0:
			continue
		var out_v := PackedVector3Array()
		var out_n := PackedVector3Array()
		var out_uv := PackedVector2Array()
		var out_uv2 := PackedVector2Array()
		var out_c := PackedColorArray()
		out_v.resize(n_verts)
		out_n.resize(n_verts)
		out_uv.resize(n_verts)
		out_uv2.resize(n_verts)
		out_c.resize(n_verts)

		var write_at := 0
		for entry: Array in grouped[cell]:
			var form: Array = entry[0]
			var xform: Transform3D = entry[1]
			var inv_t: Basis = entry[2]
			var flip: bool = entry[3]
			var tint: Color = entry[4]
			var luck: float = entry[5]
			var fv: PackedVector3Array = form[0]
			var fn: PackedVector3Array = form[1]
			var fuv: PackedVector2Array = form[2]
			var fuv2: PackedVector2Array = form[3]
			var fc: PackedColorArray = form[4]
			var m := fv.size()
			var tinted := tint != Color.WHITE
			if not flip:
				for k in m:
					out_v[write_at + k] = xform * fv[k]
					out_n[write_at + k] = (inv_t * fn[k]).normalized()
					out_uv[write_at + k] = fuv[k]
					out_uv2[write_at + k] = fuv2[k] if fuv2[k].x > -0.5 else Vector2(fuv2[k].x, fposmod(fuv2[k].y + luck, 1.0))
					var col := fc[k]
					out_c[write_at + k] = Color(col.r * tint.r, col.g * tint.g, col.b * tint.b, col.a) if tinted else col
			else:
				# Negative scale reverses handedness: swap vertices 1 and 2 of each triangle.
				for k in range(0, m, 3):
					for j in 3:
						var src := k + (0 if j == 0 else (2 if j == 1 else 1))
						out_v[write_at + k + j] = xform * fv[src]
						out_n[write_at + k + j] = (inv_t * fn[src]).normalized()
						out_uv[write_at + k + j] = fuv[src]
						out_uv2[write_at + k + j] = fuv2[src] if fuv2[src].x > -0.5 else Vector2(fuv2[src].x, fposmod(fuv2[src].y + luck, 1.0))
						var col := fc[src]
						out_c[write_at + k + j] = Color(col.r * tint.r, col.g * tint.g, col.b * tint.b, col.a) if tinted else col
			write_at += m

		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = out_v
		arrays[Mesh.ARRAY_NORMAL] = out_n
		arrays[Mesh.ARRAY_TEX_UV] = out_uv
		arrays[Mesh.ARRAY_TEX_UV2] = out_uv2
		arrays[Mesh.ARRAY_COLOR] = out_c
		var mesh: ArrayMesh
		if generate_tangents:
			var tool := SurfaceTool.new()
			tool.create_from_arrays(arrays)
			tool.generate_tangents()
			mesh = tool.commit()
		else:
			mesh = ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, mat)

		var node := MeshInstance3D.new()
		node.name = "block_%d_%d" % [cell.x, cell.y]
		node.mesh = mesh
		node.cast_shadow = cast_shadow
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_apply_range(node)
		add_child(node)
		blocks[cell] = node
		total_triangles += n_verts / 3

	stats = {
		"blocks": blocks.size(),
		"draw_calls": blocks.size(),
		"buildings": merged_buildings,
		"skipped_tall": skipped_tall,
		"skipped_missing": skipped_missing,
		"triangles": total_triangles,
		"build_ms": (Time.get_ticks_usec() - t0) * 0.001,
	}
	return stats


## Wires a near GeometryInstance3D to its block's far mesh via visibility_parent so
## Godot hides the near mesh when the far block appears (and cross-fades across fade_margin).
## Both this node and `near_node` must be in the SceneTree.
func attach_near(near_node: GeometryInstance3D, pos: Vector3, height := 0.0) -> bool:
	var far := block_for(pos, height)
	if far == null:
		return false
	return attach_near_block(near_node, far)


## Wires a near node directly to a specific block MeshInstance3D.
func attach_near_block(near_node: GeometryInstance3D, far: MeshInstance3D) -> bool:
	if near_node == null or far == null or not near_node.is_inside_tree() or not far.is_inside_tree():
		return false
	near_node.visibility_parent = near_node.get_path_to(far)
	near_node.visibility_range_fade_mode = fade_mode
	return true


## Scales switch distance and fade margin for telephoto / scope zoom without mutating base settings.
func zoom(factor: float) -> void:
	factor = maxf(factor, 0.1)
	if is_equal_approx(factor, _zoom): return
	_zoom = factor
	for node: MeshInstance3D in blocks.values():
		_apply_range(node)


## Updates switch distance (and optionally fade margin) on all built blocks.
func set_switch_distance(distance: float, margin := -1.0) -> void:
	switch_distance = maxf(distance, 0.0)
	if margin >= 0.0:
		fade_margin = margin
	for node: MeshInstance3D in blocks.values():
		_apply_range(node)


## Removes all generated block nodes from this parent.
func clear() -> void:
	for node: MeshInstance3D in blocks.values():
		if is_instance_valid(node):
			if node.get_parent() == self:
				remove_child(node)
			node.queue_free()
	blocks.clear()
	stats = {}


## Releases the static pack cache (call on world teardown or in tests).
static func clear_cache() -> void:
	_cache.clear()


func _apply_range(node: MeshInstance3D) -> void:
	var box := node.get_aabb().size
	node.visibility_range_begin = switch_distance * _zoom + Vector2(box.x, box.z).length() * 0.5
	node.visibility_range_begin_margin = fade_margin * _zoom
	node.visibility_range_fade_mode = fade_mode


static func _read_vec3(v: Variant) -> Vector3:
	if v is Vector3: return v
	if v is Array and v.size() >= 3: return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return Vector3.ZERO


static func _read_scale(b: Dictionary) -> Vector3:
	if b.has("scale"):
		var s = b.scale
		if s is Vector3: return s
		if s is Array and s.size() >= 3: return Vector3(float(s[0]), float(s[1]), float(s[2]))
		if s is float or s is int: return Vector3.ONE * float(s)
	return Vector3(float(b.get("stretch", 1.0)), 1.0, 1.0)


static func _unpack_form(raw: PackedFloat32Array, first: int, many: int) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var cols := PackedColorArray()
	verts.resize(many)
	norms.resize(many)
	uvs.resize(many)
	uv2s.resize(many)
	cols.resize(many)
	var base := first * FLOATS
	for k in many:
		var i := base + k * FLOATS
		verts[k] = Vector3(raw[i], raw[i + 1], raw[i + 2])
		norms[k] = Vector3(raw[i + 3], raw[i + 4], raw[i + 5])
		uvs[k] = Vector2(raw[i + 6], raw[i + 7])
		uv2s[k] = Vector2(raw[i + 8], raw[i + 9])
		cols[k] = Color(raw[i + 10], raw[i + 11], raw[i + 12], raw[i + 13])
	return [verts, norms, uvs, uv2s, cols]


static func _measure_bounds(verts: PackedVector3Array) -> Dictionary:
	if verts.is_empty():
		return {"min": Vector3.ZERO, "max": Vector3.ZERO}
	var lo := verts[0]
	var hi := verts[0]
	for p in verts:
		lo = lo.min(p)
		hi = hi.max(p)
	return {"min": lo, "max": hi}

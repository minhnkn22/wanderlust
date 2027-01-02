extends Node3D
## Far countryside to the horizon: unloaded town-plan continuity (roads, water, land classes,
## surface tones, sky share, canyon shade, wetness), warped agricultural fields with crop rows,
## ditches, dykes and canals, data-driven far village silhouettes (flat, gable, hip, shed,
## parapet/stairhead roofs, night lights), natural tree lines/groves, and an eye-following
## horizon haze band — in 4 draw calls (plus optional 1 draw call each for 3D dykes and canals).
##
##   var country := preload("res://addons/anka_world/landscape/far_country.gd").new()
##   add_child(country)
##   country.setup(rig, config)    # returns stats: draw_calls, houses, trees, villages, build_ms
##   country.follow(camera.global_position)
##   country.sync_light(rig)       # or country.set_night(1.0 - rig.day)

const Paving := preload("../paving/paving.gd")
const Simple := preload("../display/simple.gd")
const HERE := "res://addons/anka_world/landscape/"
const FIELDS_SHADER := preload("fields.gdshader")
const VILLAGES_SHADER := preload("villages.gdshader")
const TREES_SHADER := preload("far_trees.gdshader")
const RIM_SHADER := preload("horizon_rim.gdshader")
const BAND_SHADER := preload("far_band.gdshader")

## Base elevation of the surrounding plain (metres). Used as fallback when height_fn is omitted
## and as the base of the horizon haze band.
var ground_y := 0.0
## Summary of the most recent setup().
var stats := {}
## When true, retains generated house and tree transforms on CPU for inspection/tests (default false: zero extra RAM).
var retain_poses := false
var house_poses: Array[Transform3D] = []
var tree_poses: Array[Transform3D] = []
var house_kinds: PackedInt32Array = PackedInt32Array()
var house_forms: PackedFloat32Array = PackedFloat32Array()
## Built child nodes and materials, exposed for binding or inspection.
var fields_node: MeshInstance3D = null
var villages_node: MultiMeshInstance3D = null
var trees_node: MultiMeshInstance3D = null
var rim_node: MeshInstance3D = null
var dykes_node: MeshInstance3D = null
var canals_node: MeshInstance3D = null
var fields_material: ShaderMaterial = null
var villages_material: ShaderMaterial = null
var trees_material: ShaderMaterial = null
var rim_material: ShaderMaterial = null
var dykes_material: ShaderMaterial = null
var canals_material: ShaderMaterial = null

static var _shader_cache := {}

var _height_fn: Callable = Callable()
var _excludes: Array[Rect2] = []
var _water_rects: Array[Rect2] = []
var _water_corridors: Array = []
var _dyke_corridors: Array = []
var _rig: Node3D = null
var _village_centres: Array = []
## Heights of the plane that is drawn over hills, row by row, and how wide and how finely cut it is.
var _plane := PackedFloat32Array()
var _plane_extent := 0.0
var _plane_cells := 0
var _follow_fields := false
var _fields_step := 1000.0
var _rim_radius := 19000.0
var _use_air := false
var _use_wet := false
var _use_detail := false
var _use_field := false
var _use_silhouettes := false
var _use_rich_trees := false
var _avoid_water := false
## Cached field ditch/canal parameters for exact CPU water avoidance matching fields.gdshader.
var _fld_block := Vector2(330.0, 250.0)
var _fld_warp := Vector2(700.0, 260.0)
var _fld_widths := Vector3(0.5, 6.0, 3.0)
var _fld_canal := Vector4(1800.0, 320.0, 0.0, 8.0)
var _town_frame := Vector4.ZERO
var _lies_img: Image = null
var _house_grid := {}
var _house_cell := 18.0


## Converts Rect2, Vector4, [x, z, w, d] Array, or Dictionary into the shared map frame
## Vector4(x, z, width, depth) used by paving/lies.gdshaderinc and paving/laid.gdshader.
static func map_frame(v: Variant) -> Vector4:
	if v is Rect2:
		return Vector4(v.position.x, v.position.y, v.size.x, v.size.y)
	if v is Vector4:
		return v
	if v is Array and v.size() >= 4:
		return Vector4(float(v[0]), float(v[1]), float(v[2]), float(v[3]))
	if v is Dictionary:
		if v.has("frame"):
			return map_frame(v.frame)
		if v.has("town"):
			return map_frame(v.town)
	return Vector4.ZERO


## Converts a map frame Vector4(x, z, width, depth) (or Rect2) into environment/still.gd's
## Vector4(cx, cz, 1.0 / side, ref_y) frame.
static func still_frame(v: Variant, ref_y := 0.0) -> Vector4:
	var f := map_frame(v)
	var side := maxf(f.z, f.w)
	if side <= 0.0:
		return Vector4.ZERO
	return Vector4(f.x + f.z * 0.5, f.y + f.w * 0.5, 1.0 / side, ref_y)


## Builds the far countryside under this node and binds all shaders to `rig` (optional).
## All new features are opt-in and off by default so existing calls keep identical rendering.
## `config` keys (all optional):
##   ground_y: float (default 0.0), extent: float (default 40000.0), subdivisions: int (default 40),
##   height_fn: Callable(x: float, z: float) -> float,
##   exclude: Array of Rect2 or [x, z, w, h] where villages and tree lines are omitted,
##   water_exclude: Array of Rect2 or [x, z, w, h] water bodies kept clear of houses and trees,
##   hole: Rect2 or [x, z, w, h] where fields are not drawn,
##   loaded_rect: Rect2 or [x, z, w, h] dynamic cutout under loaded town sections,
##   loaded_circle: [cx, cz, radius] dynamic radial cutout under loaded town sections,
##   graded_air: bool (default false), air: Dictionary (graded, scale, depth_fog, horizon_fade),
##   depth_safe: bool (default false; enables graded air, outer horizon melt, rim depth_draw_never, flat plane follow),
##   follow_fields: bool (default false; snaps flat fields plane to eye in grid steps),
##   wet: bool or float (enables wet shader response; float sets initial wetness),
##   still: environment/still.gd or field.gd (binds sky visibility to fields),
##   canyon: environment/canyon.gd (binds narrow-street shade & bounce to fields),
##   town: Dictionary (unified map frame: finish, frame, lies, land, drifts, rows, row_of, water, water_color, blend, still, canyon),
##   fields: Dictionary (block, warp, parcel, crops, shares, border_color, track_color, water_color, widths,
##                       detail, furrows, bank_color, arterial_canal, town_blend, water_cutout,
##                       town_rect, land, drifts, tones, drift, row_of, finish),
##   dykes: Dictionary (enabled, lines, width, crest, height, bank_color, crest_color, srgb_tones),
##   canals: Dictionary (enabled, lines, width, bank_width, bank_height, water_color, bank_color, srgb_tones),
##   villages: Dictionary (enabled, count, density, inner_radius, outer_radius, cluster_radius,
##                         storeys, storey_height, width, depth, wall_tones, roof_tones, roof_split,
##                         side_color, window_grid, seed, centres, records, kinds, lamp_tones,
##                         srgb_tones, avoid_water, min_spacing),
##   trees: Dictionary (enabled, along_fields, spacing, village_rim, height, radius, tones, seed,
##                      lines, points, varied, forms, clumps, avoid_water, srgb_tones),
##   rim: Dictionary (enabled, radius, graded).
func setup(rig: Node3D, config := {}) -> Dictionary:
	clear()
	var t0 := Time.get_ticks_usec()
	_rig = rig
	ground_y = float(config.get("ground_y", 0.0))
	_height_fn = config.get("height_fn", Callable()) if config.get("height_fn") is Callable else Callable()
	_excludes.clear()
	for rect_v in config.get("exclude", []):
		if rect_v is Rect2:
			_excludes.append(rect_v)
		elif rect_v is Array and rect_v.size() >= 4:
			_excludes.append(Rect2(float(rect_v[0]), float(rect_v[1]), float(rect_v[2]), float(rect_v[3])))
	_water_rects.clear()
	for w_v in config.get("water_exclude", []):
		if w_v is Rect2:
			_water_rects.append(w_v)
		elif w_v is Array and w_v.size() >= 4:
			_water_rects.append(Rect2(float(w_v[0]), float(w_v[1]), float(w_v[2]), float(w_v[3])))
	_water_corridors.clear()
	_dyke_corridors.clear()
	_house_grid.clear()
	_lies_img = null
	_town_frame = Vector4.ZERO

	var extent := maxf(float(config.get("extent", 40000.0)), 100.0)
	var subdivs := clampi(int(config.get("subdivisions", 40)), 2, 160)
	_fields_step = extent / float(subdivs)

	var fields_cfg: Dictionary = config.get("fields", {})
	var town_cfg: Dictionary = config.get("town", {})
	var village_cfg: Dictionary = config.get("villages", {})
	var tree_cfg: Dictionary = config.get("trees", {})
	var rim_cfg: Dictionary = config.get("rim", {})
	var air_cfg: Dictionary = config.get("air", {})
	var dykes_cfg: Dictionary = config.get("dykes", {})
	var canals_cfg: Dictionary = config.get("canals", {})

	var depth_safe := bool(config.get("depth_safe", false))
	_follow_fields = bool(config.get("follow_fields", depth_safe)) and not _height_fn.is_valid()
	_rim_radius = float(rim_cfg.get("radius", extent * 0.475))
	_use_air = depth_safe or bool(config.get("graded_air", false)) or bool(air_cfg.get("graded", false)) or bool(rim_cfg.get("graded", false)) or not air_cfg.is_empty()
	_use_wet = config.has("wet") and (typeof(config.wet) != TYPE_BOOL or bool(config.wet))
	_use_field = config.get("still") != null or config.get("canyon") != null \
		or town_cfg.get("still") != null or town_cfg.get("canyon") != null \
		or (town_cfg.get("finish") != null and town_cfg.finish.get("still") != null)
	_use_detail = depth_safe or bool(fields_cfg.get("detail", false)) \
		or fields_cfg.has("furrows") or fields_cfg.has("arterial_canal") \
		or fields_cfg.has("town_blend") or fields_cfg.has("water_cutout") \
		or town_cfg.has("blend") or town_cfg.has("water") \
		or config.has("loaded_rect") or config.has("loaded_circle")
	_use_silhouettes = village_cfg.has("kinds") and (village_cfg.kinds is Array) and not (village_cfg.kinds as Array).is_empty()
	_use_rich_trees = bool(tree_cfg.get("varied", false)) or tree_cfg.has("forms") or bool(tree_cfg.get("clumps", false))
	_avoid_water = bool(village_cfg.get("avoid_water", _use_silhouettes or _use_detail or not canals_cfg.is_empty() or not _water_rects.is_empty()))

	# Register canal and dyke corridors BEFORE building villages & trees so nothing spawns in water or on a dyke.
	_register_corridors(canals_cfg, dykes_cfg)

	var draws := 0
	_plane = PackedFloat32Array()

	# 1. Fields plane (1 draw call).
	if bool(fields_cfg.get("enabled", true)):
		_build_fields(extent, subdivs, fields_cfg, town_cfg, config)
		if config.has("hole"):
			fields_material.set_shader_parameter("anka_fld_hole", map_frame(config.hole))
		if config.has("loaded_rect"):
			set_loaded_rect(config.loaded_rect)
		if config.has("loaded_circle"):
			var lc: Array = config.loaded_circle
			if lc.size() >= 3:
				set_loaded_circle(Vector2(float(lc[0]), float(lc[1])), float(lc[2]))
		draws += 1

	# Optional 3D dykes embankment mesh (0 or 1 draw call).
	var dyke_count := 0
	if not dykes_cfg.is_empty() and bool(dykes_cfg.get("enabled", true)):
		dyke_count = _build_dykes(dykes_cfg)
		if dykes_node != null:
			draws += 1

	# Optional 3D major canals ribbon mesh (0 or 1 draw call).
	var canal_count := 0
	if not canals_cfg.is_empty() and bool(canals_cfg.get("enabled", true)):
		canal_count = _build_canals(canals_cfg)
		if canals_node != null:
			draws += 1

	# 2. Far villages MultiMesh (0 or 1 draw call).
	var house_count := 0
	if bool(village_cfg.get("enabled", true)):
		house_count = _build_villages(village_cfg)
		if villages_node != null:
			draws += 1

	# 3. Tree lines & village groves MultiMesh (0 or 1 draw call).
	var tree_count := 0
	if bool(tree_cfg.get("enabled", true)):
		tree_count = _build_trees(tree_cfg, fields_cfg)
		if trees_node != null:
			draws += 1

	# 4. Horizon haze rim (0 or 1 draw call).
	if bool(rim_cfg.get("enabled", true)):
		_build_rim(_rim_radius)
		draws += 1

	# Configure graded air / outer horizon melt / depth fog match.
	if _use_air:
		var scale := float(air_cfg.get("scale", 1.0))
		var fade_v: Variant = air_cfg.get("horizon_fade", Vector2(_rim_radius * 0.78, _rim_radius * 0.98) if depth_safe else Vector2.ZERO)
		var fade := _vec2(fade_v, Vector2.ZERO)
		for mat in materials():
			if mat == rim_material:
				continue
			mat.set_shader_parameter("anka_fc_air_scale", scale)
			mat.set_shader_parameter("anka_fc_horizon_fade", fade)
		if _rig != null and bool(air_cfg.get("depth_fog", true)):
			sync_light(_rig, false)

	# Bind environment sky field / canyon shade if provided.
	var still_obj: Variant = config.get("still", town_cfg.get("still"))
	if still_obj == null and town_cfg.get("finish") != null and town_cfg.finish.get("still") != null:
		still_obj = town_cfg.finish.still
	if still_obj != null:
		bind_field(still_obj)
	var canyon_obj: Variant = config.get("canyon", town_cfg.get("canyon"))
	if canyon_obj != null:
		bind_canyon(canyon_obj)

	if _use_wet and (config.wet is float or config.wet is int):
		set_wet(float(config.wet))

	stats = {
		"draw_calls": draws,
		"villages": _village_centres.size(),
		"houses": house_count,
		"trees": tree_count,
		"dykes": dyke_count,
		"canals": canal_count,
		"build_ms": (Time.get_ticks_usec() - t0) * 0.001,
	}
	return stats


## Keeps the horizon haze rim (and optionally the flat fields plane) centred on the camera.
func follow(eye: Vector3) -> void:
	if _follow_fields and fields_node != null and not _height_fn.is_valid():
		var sx := floorf(eye.x / _fields_step + 0.5) * _fields_step
		var sz := floorf(eye.z / _fields_step + 0.5) * _fields_step
		fields_node.position.x = sx
		fields_node.position.z = sz
	if rim_node == null:
		return
	var drop := 12.0 if _use_air else 0.0
	var base := ground_y - drop
	var top := maxf(eye.y, ground_y + 0.1)
	var above := maxf(top - base, 0.1)
	rim_node.position = Vector3(eye.x, base + above * 0.5, eye.z)
	rim_node.scale.y = above


## Sets night window glow on far villages (0 day, 1 night).
func set_night(level: float, glow := 1.4, lit_share := 0.42) -> void:
	if villages_material != null:
		villages_material.set_shader_parameter("anka_vlg_night", clampf(level, 0.0, 1.0))
		villages_material.set_shader_parameter("anka_vlg_glow", glow)
		villages_material.set_shader_parameter("anka_vlg_lit_share", clampf(lit_share, 0.0, 1.0))


## Syncs LightRig evening grading, depth air fog continuity and night window glow.
## Call after rig.update_light() / rig.update_sky().
func sync_light(rig: Node3D, update_night := true) -> void:
	if rig == null:
		return
	if rig.has_method("tell_air"):
		for mat in materials():
			rig.tell_air(mat)
	if _use_air and rig.get("environment") is Environment:
		var env: Environment = rig.environment
		var depth_fog := Vector4(70.0, 1600.0, 0.6, 0.0)
		var depth_col := Vector3.ZERO
		if env.fog_enabled and env.fog_mode == Environment.FOG_MODE_DEPTH:
			depth_fog = Vector4(env.fog_depth_begin, env.fog_depth_end, env.fog_depth_curve, env.fog_density)
			var fc := env.fog_light_color.srgb_to_linear()
			depth_col = Vector3(fc.r, fc.g, fc.b)
		var air_scale := 1.0
		var prof: Variant = rig.get("profile")
		if prof is Dictionary and float(prof.get("distance", 0.0)) > 0.0:
			air_scale = float(prof.distance)
		for mat in materials():
			if mat == rim_material:
				continue
			mat.set_shader_parameter("anka_fc_depth_fog", depth_fog)
			mat.set_shader_parameter("anka_fc_depth_col", depth_col)
			mat.set_shader_parameter("anka_fc_air_scale", air_scale)
	if update_night and rig.get("day") != null:
		set_night(1.0 - float(rig.day))


## Binds an environment/still.gd or environment/field.gd sky visibility field to the far fields.
func bind_field(field_obj: Variant) -> void:
	if fields_material != null and field_obj != null and field_obj.has_method("bind"):
		field_obj.bind(fields_material)


## Binds an environment/canyon.gd narrow-street shade & wall bounce controller to the far fields.
func bind_canyon(canyon_obj: Variant) -> void:
	if fields_material != null and canyon_obj != null and canyon_obj.has_method("bind"):
		canyon_obj.bind([fields_material])


## Updates rain wetness (0 dry .. 1 soaked) across all wet-enabled far country materials.
func set_wet(amount: float) -> void:
	var w := clampf(amount, 0.0, 1.0)
	for mat in materials():
		if mat != rim_material:
			mat.set_shader_parameter("wet", w)


## Registers wet-enabled far country materials with a weather/wet.gd controller.
func adopt_wet(wet_ctrl: Variant) -> void:
	if wet_ctrl == null or not wet_ctrl.has_method("adopt"):
		return
	for mat in materials():
		if mat != rim_material:
			wet_ctrl.adopt(mat)


## Updates the dynamic rectangular cutout where loaded town sections currently draw (requires detail/depth_safe).
func set_loaded_rect(rect_v: Variant) -> void:
	if fields_material != null:
		fields_material.set_shader_parameter("anka_fld_loaded", map_frame(rect_v))


## Updates the dynamic circular cutout where loaded town sections currently draw (requires detail/depth_safe).
func set_loaded_circle(center_xz: Vector2, radius: float) -> void:
	if fields_material != null:
		fields_material.set_shader_parameter("anka_fld_loaded_circle", Vector4(center_xz.x, center_xz.y, maxf(radius, 0.0), 0.0))


## Returns all live ShaderMaterials created by setup().
func materials() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for mat in [fields_material, villages_material, trees_material, rim_material, dykes_material, canals_material]:
		if mat != null:
			out.append(mat)
	return out


## Ground height at world XZ (calls height_fn when supplied, else ground_y).
func sample_height(x: float, z: float) -> float:
	if _height_fn.is_valid():
		return float(_height_fn.call(x, z))
	return ground_y


## Height of the ground that is drawn at world XZ. Over hills that is the plane with its cells of hundreds of metres, not
## the function between their corners, and a house that stood by the function would hang over it or lie under it.
func surface_height(x: float, z: float) -> float:
	var step := _plane_extent / maxf(_plane_cells, 1.0)
	var u := (x + _plane_extent * 0.5) / maxf(step, 0.001)
	var v := (z + _plane_extent * 0.5) / maxf(step, 0.001)
	if _plane.is_empty() or u < 0.0 or v < 0.0 or u > _plane_cells or v > _plane_cells:
		return sample_height(x, z)
	var i := mini(int(u), _plane_cells - 1)
	var j := mini(int(v), _plane_cells - 1)
	u -= i
	v -= j
	var n := _plane_cells + 1
	var b := _plane[j * n + i + 1]
	var c := _plane[(j + 1) * n + i]
	# The two triangles of a cell meet between its corners b and c.
	if u + v <= 1.0:
		var a := _plane[j * n + i]
		return a + (b - a) * u + (c - a) * v
	var d := _plane[(j + 1) * n + i + 1]
	return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)


# A house on a slope: its foot where the ground is lowest under it, its roof as high as on the flat.
func _house_pose(p: Vector2, size: Vector3, yaw: float, base_at_zero := false) -> Transform3D:
	var turn := Basis(Vector3.UP, yaw)
	var y := surface_height(p.x, p.y)
	var foot := y
	if not _plane.is_empty():
		for c: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
			var at := turn * Vector3(c.x * size.x, 0.0, c.y * size.z)
			foot = minf(foot, surface_height(p.x + at.x, p.y + at.z))
	var sink := 0.15 if base_at_zero else 0.0
	var tall := size.y + (y - foot) + sink
	var origin_y := (foot - sink) if base_at_zero else (foot + tall * 0.5)
	return Transform3D(turn.scaled_local(Vector3(size.x, tall, size.z)), Vector3(p.x, origin_y, p.y))


## True if world XZ lies inside any configured exclusion rectangle.
func is_excluded(p: Vector2) -> bool:
	for rect in _excludes:
		if rect.has_point(p):
			return true
	return false


## True if world XZ lies on water (explicit water rects, canal corridors, lies.bin ANKA_WATER,
## procedural field ditches or arterial canals) within `margin` metres.
func is_water(p: Vector2, margin := 0.0) -> bool:
	for rect in _water_rects:
		if rect.grow(margin).has_point(p):
			return true
	for seg: Array in _water_corridors:
		if _dist_to_segment(p, seg[0], seg[1]) <= float(seg[2]) + margin:
			return true
	if _lies_img != null and _town_frame.z > 0.0 and _town_frame.w > 0.0:
		var uv := Vector2((p.x - _town_frame.x) / _town_frame.z, (p.y - _town_frame.y) / _town_frame.w)
		if uv.x >= 0.0 and uv.x < 1.0 and uv.y >= 0.0 and uv.y < 1.0:
			var px := clampi(int(uv.x * _lies_img.get_width()), 0, _lies_img.get_width() - 1)
			var py := clampi(int(uv.y * _lies_img.get_height()), 0, _lies_img.get_height() - 1)
			if _lies_img.get_pixel(px, py).r8 == 9: # ANKA_WATER
				return true
			return false
	# Outside town_rect: match fields.gdshader's procedural ditches and arterial canals.
	if _fld_widths.z > 0.05:
		var blk_sz := Vector2(maxf(_fld_block.x, 20.0), maxf(_fld_block.y, 20.0))
		var warp_sc := maxf(_fld_warp.x, 10.0)
		var warp_off := Vector2(_anka_patch(p, warp_sc, 1), _anka_patch(p, warp_sc, 2)) * _fld_warp.y
		var q := (p + warp_off) / blk_sz
		var in_blk := Vector2(q.x - floorf(q.x), q.y - floorf(q.y)) * blk_sz
		var edge_x := minf(in_blk.x, blk_sz.x - in_blk.x)
		var edge_y := minf(in_blk.y, blk_sz.y - in_blk.y)
		if minf(edge_x, edge_y) <= _fld_widths.z + margin:
			return true
	if _fld_canal.z > 0.1 and _fld_canal.x > 50.0:
		var c_warp := Vector2(_anka_patch(p, _fld_canal.x * 0.8, 41) - 0.5, _anka_patch(p, _fld_canal.x * 0.8, 43) - 0.5) * _fld_canal.y
		var sp := _fld_canal.x
		var cx := fposmod(p.x + c_warp.x, sp)
		var cz := fposmod(p.y + c_warp.y, sp)
		if minf(minf(cx, sp - cx), minf(cz, sp - cz)) <= _fld_canal.z + _fld_canal.w * 0.5 + margin:
			return true
	return false


## True if world XZ lies on a configured 3D dyke corridor within `margin` metres.
func is_on_dyke(p: Vector2, margin := 0.0) -> bool:
	for seg: Array in _dyke_corridors:
		if _dist_to_segment(p, seg[0], seg[1]) <= float(seg[2]) + margin:
			return true
	return false


## Removes all generated meshes and clears references.
func clear() -> void:
	for node in [fields_node, villages_node, trees_node, rim_node, dykes_node, canals_node]:
		if is_instance_valid(node):
			if node.get_parent() == self:
				remove_child(node)
			node.queue_free()
	fields_node = null
	villages_node = null
	trees_node = null
	rim_node = null
	dykes_node = null
	canals_node = null
	fields_material = null
	villages_material = null
	trees_material = null
	rim_material = null
	dykes_material = null
	canals_material = null
	_village_centres.clear()
	house_poses.clear()
	tree_poses.clear()
	house_kinds = PackedInt32Array()
	house_forms = PackedFloat32Array()
	_house_grid.clear()
	_water_corridors.clear()
	_dyke_corridors.clear()
	stats = {}


func _bind(mat: ShaderMaterial) -> void:
	if _rig != null and _rig.has_method("bind"):
		_rig.bind(mat)


static func _variant_shader(filename: String, base: Shader, defines: PackedStringArray) -> Shader:
	if defines.is_empty():
		return base
	var key := filename + ":" + ",".join(defines)
	if _shader_cache.has(key):
		return _shader_cache[key]
	var header := "shader_type spatial;"
	for d in defines:
		header += "\n#define " + d
	var sh := Shader.new()
	sh.code = Simple.adapt(FileAccess.get_file_as_string(HERE + filename).replace("shader_type spatial;", header))
	_shader_cache[key] = sh
	return sh


func _register_corridors(canals_cfg: Dictionary, dykes_cfg: Dictionary) -> void:
	if not canals_cfg.is_empty() and bool(canals_cfg.get("enabled", true)):
		var half_w := float(canals_cfg.get("width", 26.0)) * 0.5 + float(canals_cfg.get("bank_width", 7.0)) * 0.5
		for line_v in canals_cfg.get("lines", []):
			var pts := _poly_points(line_v)
			for i in range(pts.size() - 1):
				_water_corridors.append([pts[i], pts[i + 1], half_w])
	if not dykes_cfg.is_empty() and bool(dykes_cfg.get("enabled", true)):
		var half_w := float(dykes_cfg.get("width", 22.0)) * 0.5
		for line_v in dykes_cfg.get("lines", []):
			var pts := _poly_points(line_v)
			for i in range(pts.size() - 1):
				_dyke_corridors.append([pts[i], pts[i + 1], half_w])


func _build_fields(extent: float, subdivs: int, cfg: Dictionary, town_cfg: Dictionary, _root_cfg: Dictionary) -> void:
	var defs := PackedStringArray()
	if _use_field:
		defs.append("ANKA_FC_FIELD")
	if _use_air:
		defs.append("ANKA_FC_AIR")
	if _use_wet:
		defs.append("ANKA_FC_WET")
	if _use_detail:
		defs.append("ANKA_FC_DETAIL")
	fields_material = ShaderMaterial.new()
	fields_material.shader = _variant_shader("fields.gdshader", FIELDS_SHADER, defs)
	_bind(fields_material)

	_fld_block = _vec2(cfg.get("block", Vector2(330.0, 250.0)), Vector2(330.0, 250.0))
	_fld_warp = _vec2(cfg.get("warp", Vector2(700.0, 260.0)), Vector2(700.0, 260.0))
	_fld_widths = _vec3(cfg.get("widths", Vector3(0.5, 6.0, 3.0)), Vector3(0.5, 6.0, 3.0))
	_fld_canal = _vec4(cfg.get("arterial_canal", Vector4(1800.0, 320.0, 0.0, 8.0)), Vector4(1800.0, 320.0, 0.0, 8.0))

	if cfg.has("block"):
		fields_material.set_shader_parameter("anka_fld_block", _fld_block)
	if cfg.has("warp"):
		fields_material.set_shader_parameter("anka_fld_warp", _fld_warp)
	if cfg.has("parcel"):
		fields_material.set_shader_parameter("anka_fld_parcel", _vec4(cfg.parcel, Vector4(11.0, 14.0, 62.0, 30.0)))
	var crops: Array = cfg.get("crops", [])
	if crops.size() >= 4:
		fields_material.set_shader_parameter("anka_fld_crop_a", _vec3_col(crops[0]))
		fields_material.set_shader_parameter("anka_fld_crop_b", _vec3_col(crops[1]))
		fields_material.set_shader_parameter("anka_fld_crop_c", _vec3_col(crops[2]))
		fields_material.set_shader_parameter("anka_fld_crop_d", _vec3_col(crops[3]))
	if cfg.has("shares"):
		fields_material.set_shader_parameter("anka_fld_shares", _vec3(cfg.shares, Vector3(0.16, 0.80, 0.89)))
	if cfg.has("border_color"):
		fields_material.set_shader_parameter("anka_fld_border_col", _vec3_col(cfg.border_color))
	if cfg.has("track_color"):
		fields_material.set_shader_parameter("anka_fld_track_col", _vec3_col(cfg.track_color))
	if cfg.has("water_color"):
		fields_material.set_shader_parameter("anka_fld_water_col", _vec3_col(cfg.water_color))
	if cfg.has("widths"):
		fields_material.set_shader_parameter("anka_fld_widths", _fld_widths)

	if _use_detail:
		if cfg.has("furrows"):
			fields_material.set_shader_parameter("anka_fld_furrows", clampf(float(cfg.furrows), 0.0, 1.0))
		if cfg.has("bank_color"):
			fields_material.set_shader_parameter("anka_fld_bank_col", _vec3_col(cfg.bank_color))
		if cfg.has("arterial_canal"):
			fields_material.set_shader_parameter("anka_fld_canal", _fld_canal)
		var blend_m := float(town_cfg.get("blend", cfg.get("town_blend", 0.0)))
		if blend_m > 0.0:
			fields_material.set_shader_parameter("anka_fld_town_blend", blend_m)
		var w_cut := 1.0
		if town_cfg.has("water"):
			w_cut = 0.0 if str(town_cfg.water) == "draw" else 1.0
		elif cfg.has("water_cutout"):
			w_cut = 1.0 if bool(cfg.water_cutout) else 0.0
		fields_material.set_shader_parameter("anka_fld_water_cutout", w_cut)
		if town_cfg.has("water_color"):
			fields_material.set_shader_parameter("anka_fld_water_col", _vec3_col(town_cfg.water_color))

	# Unified town-plan pass-through (accepts either `town` dict, `fields.finish`, or legacy `fields` keys).
	_apply_town_maps(cfg, town_cfg)

	var mesh: Mesh
	if _height_fn.is_valid():
		mesh = _build_displaced_plane(extent, subdivs)
	else:
		var plane := PlaneMesh.new()
		plane.size = Vector2(extent, extent)
		plane.subdivide_width = subdivs
		plane.subdivide_depth = subdivs
		mesh = plane

	fields_node = MeshInstance3D.new()
	fields_node.name = "far_fields"
	fields_node.mesh = mesh
	fields_node.material_override = fields_material
	fields_node.position.y = 0.0 if _height_fn.is_valid() else (ground_y - 0.04)
	fields_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fields_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(fields_node)


func _apply_town_maps(cfg: Dictionary, town_cfg: Dictionary) -> void:
	var finish_obj: Variant = town_cfg.get("finish", cfg.get("finish"))
	var frame := Vector4.ZERO
	if town_cfg.has("frame"):
		frame = map_frame(town_cfg.frame)
	elif cfg.has("town_rect"):
		frame = map_frame(cfg.town_rect)
	elif finish_obj != null and finish_obj.get("book") is Dictionary and (finish_obj.book as Dictionary).has("maps"):
		frame = map_frame(finish_obj.book.maps.get("town", Vector4.ZERO))

	if finish_obj != null and finish_obj.has_method("tell_lies"):
		finish_obj.tell_lies(fields_material)
	if town_cfg.has("lies") and town_cfg.lies != null:
		var lies_tex := _load_r8_texture(town_cfg.lies, true)
		if lies_tex != null:
			fields_material.set_shader_parameter("anka_lies_map", lies_tex)
			if frame.z > 0.0 and frame.w > 0.0:
				fields_material.set_shader_parameter("anka_lies_frame", frame)
	elif finish_obj != null and fields_material.get_shader_parameter("anka_lies_map") is Texture2D:
		var lt: Texture2D = fields_material.get_shader_parameter("anka_lies_map")
		if lt != null:
			_lies_img = lt.get_image()
			if _lies_img != null and _lies_img.get_format() != Image.FORMAT_R8:
				_lies_img = _lies_img.duplicate()
				_lies_img.convert(Image.FORMAT_R8)

	if frame.z > 0.0 and frame.w > 0.0:
		_town_frame = frame
		fields_material.set_shader_parameter("anka_fld_town", frame)
		if fields_material.get_shader_parameter("anka_lies_frame") == null:
			fields_material.set_shader_parameter("anka_lies_frame", frame)

	var land_v: Variant = town_cfg.get("land", cfg.get("land"))
	if land_v != null:
		var land_tex := _load_r8_texture(land_v, false)
		if land_tex != null:
			fields_material.set_shader_parameter("anka_fld_land", land_tex)

	var drifts_v: Variant = town_cfg.get("drifts", cfg.get("drifts"))
	if drifts_v == null and finish_obj != null and finish_obj.has_method("drifting"):
		var dr: Dictionary = finish_obj.drifting()
		if dr.has("drifts"):
			drifts_v = dr.drifts
	if drifts_v != null:
		var drifts_tex := _load_r8_texture(drifts_v, false)
		if drifts_tex != null:
			fields_material.set_shader_parameter("anka_fld_drifts", drifts_tex)

	# Surface tones and lawn drift: either extracted from `rows` / `finish.how.ground.rows` or passed directly.
	var rows: Dictionary = {}
	if town_cfg.get("rows") is Dictionary:
		rows = town_cfg.rows
	elif finish_obj != null and finish_obj.get("how") is Dictionary:
		rows = (finish_obj.how as Dictionary).get("ground", {}).get("rows", {})

	if cfg.has("tones"):
		fields_material.set_shader_parameter("anka_fld_tones", cfg.tones)
	elif not rows.is_empty():
		var tones := PackedVector3Array()
		for rname in rows:
			var row: Dictionary = rows[rname]
			tones.append((Paving.linear(row.low) + Paving.linear(row.high)) * 0.5)
		while tones.size() < 16:
			tones.append(Vector3.ONE * 0.2)
		fields_material.set_shader_parameter("anka_fld_tones", tones)

	if cfg.has("drift"):
		fields_material.set_shader_parameter("anka_fld_drift", cfg.drift)
	elif not rows.is_empty():
		var drift := PackedVector4Array()
		for rname in rows:
			drift.append(Paving.drift_of(rows[rname]))
		drift.resize(16)
		fields_material.set_shader_parameter("anka_fld_drift", drift)

	var row_of_v: Variant = town_cfg.get("row_of", cfg.get("row_of"))
	if row_of_v is PackedInt32Array:
		fields_material.set_shader_parameter("anka_fld_row_of", row_of_v)
	elif row_of_v is Array and not row_of_v.is_empty():
		var mapped := PackedInt32Array()
		var keys := Array(rows.keys())
		for item in row_of_v:
			if item is String:
				mapped.append(maxi(keys.find(item), 0))
			else:
				mapped.append(int(item))
		while mapped.size() < 11:
			mapped.append(0)
		fields_material.set_shader_parameter("anka_fld_row_of", mapped)
	elif not rows.is_empty():
		# Default mapping from Paving.LIES to row names if present in `rows`.
		var keys := Array(rows.keys())
		var fallback := maxi(keys.find("grass"), maxi(keys.find("lawn"), 0))
		var mapped := PackedInt32Array()
		for lname in Paving.LIES:
			var idx := keys.find(lname)
			if idx < 0 and lname == "":
				idx = fallback
			elif idx < 0 and lname == "ground":
				idx = maxi(keys.find("yard"), fallback)
			elif idx < 0 and lname == "wood":
				idx = maxi(keys.find("leaves"), fallback)
			elif idx < 0 and lname == "house":
				idx = maxi(keys.find("concrete"), fallback)
			elif idx < 0:
				idx = fallback
			mapped.append(idx)
		fields_material.set_shader_parameter("anka_fld_row_of", mapped)


func _load_r8_texture(v: Variant, keep_lies_img: bool) -> Texture2D:
	if v is Texture2D:
		if keep_lies_img:
			var im := (v as Texture2D).get_image()
			if im != null:
				_lies_img = im.duplicate()
				if _lies_img.get_format() != Image.FORMAT_R8:
					_lies_img.convert(Image.FORMAT_R8)
		return v
	var img: Image = null
	if v is Image:
		img = (v as Image).duplicate()
	elif v is String and FileAccess.file_exists(v):
		img = Image.new()
		var bytes := FileAccess.get_file_as_bytes(v)
		if img.load_webp_from_buffer(bytes) != OK and img.load_png_from_buffer(bytes) != OK:
			push_error("FarCountry: unreadable map " + v)
			return null
	if img == null:
		return null
	if img.get_format() != Image.FORMAT_R8:
		img.convert(Image.FORMAT_R8)
	if keep_lies_img:
		_lies_img = img
	return ImageTexture.create_from_image(img)


func _build_displaced_plane(extent: float, subdivs: int) -> ArrayMesh:
	var n := subdivs + 1
	var half := extent * 0.5
	var step := extent / float(subdivs)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var indices := PackedInt32Array()
	verts.resize(n * n)
	norms.resize(n * n)
	_plane.resize(n * n)
	_plane_extent = extent
	_plane_cells = subdivs
	for j in n:
		var z := -half + float(j) * step
		for i in n:
			var x := -half + float(i) * step
			_plane[j * n + i] = sample_height(x, z) - 0.04
			verts[j * n + i] = Vector3(x, _plane[j * n + i], z)
	var eps := maxf(step * 0.25, 1.0)
	for j in n:
		var z := -half + float(j) * step
		for i in n:
			var x := -half + float(i) * step
			var hx := (sample_height(x + eps, z) - sample_height(x - eps, z)) / (2.0 * eps)
			var hz := (sample_height(x, z + eps) - sample_height(x, z - eps)) / (2.0 * eps)
			norms[j * n + i] = Vector3(-hx, 1.0, -hz).normalized()
	indices.resize(subdivs * subdivs * 6)
	var w := 0
	for j in subdivs:
		for i in subdivs:
			var a := j * n + i
			var b := a + 1
			var c := a + n
			var d := c + 1
			indices[w] = a; indices[w + 1] = b; indices[w + 2] = c
			indices[w + 3] = b; indices[w + 4] = d; indices[w + 5] = c
			w += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_dykes(cfg: Dictionary) -> int:
	var lines: Array = cfg.get("lines", [])
	if lines.is_empty():
		return 0
	var srgb := bool(cfg.get("srgb_tones", false))
	var half_base := maxf(float(cfg.get("width", 22.0)) * 0.5, 2.0)
	var half_crest := clampf(float(cfg.get("crest", 7.0)) * 0.5, 0.8, half_base - 0.5)
	var height := maxf(float(cfg.get("height", 3.6)), 0.3)
	var bank_col := _linear_color(cfg.get("bank_color", Color(0.055, 0.088, 0.032)), srgb)
	var crest_col := _linear_color(cfg.get("crest_color", Color(0.145, 0.135, 0.115)), srgb)
	bank_col.a = 0.0
	crest_col.a = 0.0

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()
	var built := 0

	# 4-station trapezoidal cross-section: left toe -> left crest -> right crest -> right toe.
	var offsets := PackedFloat32Array([-half_base, -half_crest, half_crest, half_base])
	var rises := PackedFloat32Array([-0.25, height, height, -0.25])
	var slope_l := Vector2(-height, half_base - half_crest).normalized()
	var slope_r := Vector2(height, half_base - half_crest).normalized()

	for line_v in lines:
		var pts := _sample_polyline(_poly_points(line_v), 80.0)
		if pts.size() < 2:
			continue
		built += 1
		# Three strips per polyline: left slope, flat crest, right slope (clean sharp normals).
		var strip_defs := [
			[0, 1, bank_col, bank_col, Vector2(slope_l.x, slope_l.y)],
			[1, 2, crest_col, crest_col, Vector2(0.0, 1.0)],
			[2, 3, bank_col, bank_col, Vector2(slope_r.x, slope_r.y)],
		]
		for sd in strip_defs:
			var base_idx := verts.size()
			var i0: int = sd[0]
			var i1: int = sd[1]
			var c0: Color = sd[2]
			var c1: Color = sd[3]
			var sn: Vector2 = sd[4]
			for k in pts.size():
				var p: Vector2 = pts[k]
				var tang := _poly_tangent(pts, k)
				var right := Vector2(-tang.y, tang.x)
				var p0 := p + right * offsets[i0]
				var p1 := p + right * offsets[i1]
				var y0 := surface_height(p0.x, p0.y) + rises[i0]
				var y1 := surface_height(p1.x, p1.y) + rises[i1]
				var n3 := Vector3(right.x * sn.x, sn.y, right.y * sn.x).normalized()
				verts.append(Vector3(p0.x, y0, p0.y))
				verts.append(Vector3(p1.x, y1, p1.y))
				norms.append(n3)
				norms.append(n3)
				cols.append(c0)
				cols.append(c1)
				if k > 0:
					var q := base_idx + (k - 1) * 2
					indices.append_array([q, q + 2, q + 3, q, q + 3, q + 1])

	if verts.is_empty():
		return 0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	dykes_material = ShaderMaterial.new()
	dykes_material.shader = _variant_shader("far_band.gdshader", BAND_SHADER, PackedStringArray(["ANKA_FC_AIR"]) if Simple.needed() else PackedStringArray())
	_bind(dykes_material)

	dykes_node = MeshInstance3D.new()
	dykes_node.name = "far_dykes"
	dykes_node.mesh = mesh
	dykes_node.material_override = dykes_material
	dykes_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dykes_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(dykes_node)
	return built


func _build_canals(cfg: Dictionary) -> int:
	var lines: Array = cfg.get("lines", [])
	if lines.is_empty():
		return 0
	var srgb := bool(cfg.get("srgb_tones", false))
	var half_w := maxf(float(cfg.get("width", 26.0)) * 0.5, 2.0)
	var bank_w := maxf(float(cfg.get("bank_width", 7.0)), 1.0)
	var bank_h := maxf(float(cfg.get("bank_height", 0.55)), 0.15)
	var water_col := _linear_color(cfg.get("water_color", Color(0.025, 0.052, 0.064)), srgb)
	var bank_col := _linear_color(cfg.get("bank_color", Color(0.048, 0.072, 0.030)), srgb)
	water_col.a = 1.0
	bank_col.a = 0.0

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()
	var built := 0

	var offsets := PackedFloat32Array([-(half_w + bank_w), -half_w, half_w, half_w + bank_w])
	var rises := PackedFloat32Array([-0.20, bank_h, bank_h, -0.20])
	var w_lift := 0.12

	for line_v in lines:
		var pts := _sample_polyline(_poly_points(line_v), 80.0)
		if pts.size() < 2:
			continue
		built += 1
		# Left outer bank, water channel, right outer bank.
		var strips := [
			[0, 1, rises[0], rises[1], bank_col, Vector2(-0.35, 0.94)],
			[1, 2, w_lift, w_lift, water_col, Vector2(0.0, 1.0)],
			[2, 3, rises[2], rises[3], bank_col, Vector2(0.35, 0.94)],
		]
		for sd in strips:
			var base_idx := verts.size()
			var i0: int = sd[0]
			var i1: int = sd[1]
			var r0: float = sd[2]
			var r1: float = sd[3]
			var col: Color = sd[4]
			var sn: Vector2 = sd[5]
			for k in pts.size():
				var p: Vector2 = pts[k]
				var tang := _poly_tangent(pts, k)
				var right := Vector2(-tang.y, tang.x)
				var p0 := p + right * offsets[i0]
				var p1 := p + right * offsets[i1]
				var y0 := surface_height(p0.x, p0.y) + r0
				var y1 := surface_height(p1.x, p1.y) + r1
				var n3 := Vector3(right.x * sn.x, sn.y, right.y * sn.x).normalized()
				verts.append(Vector3(p0.x, y0, p0.y))
				verts.append(Vector3(p1.x, y1, p1.y))
				norms.append(n3)
				norms.append(n3)
				cols.append(col)
				cols.append(col)
				if k > 0:
					var q := base_idx + (k - 1) * 2
					indices.append_array([q, q + 2, q + 3, q, q + 3, q + 1])

	if verts.is_empty():
		return 0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	canals_material = ShaderMaterial.new()
	canals_material.shader = _variant_shader("far_band.gdshader", BAND_SHADER, PackedStringArray(["ANKA_FC_AIR"]) if Simple.needed() else PackedStringArray())
	_bind(canals_material)

	canals_node = MeshInstance3D.new()
	canals_node.name = "far_canals"
	canals_node.mesh = mesh
	canals_node.material_override = canals_material
	canals_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	canals_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(canals_node)
	return built


func _build_villages(cfg: Dictionary) -> int:
	if _use_silhouettes:
		return _build_villages_from_kinds(cfg)

	# Legacy path: bit-for-bit identical RNG, BoxMesh and colours for existing callers.
	var dice := RandomNumberGenerator.new()
	dice.seed = int(cfg.get("seed", 11))

	var srgb := bool(cfg.get("srgb_tones", false))
	var wall_tones: Array = cfg.get("wall_tones", [
		Color(0.74, 0.67, 0.49), Color(0.64, 0.61, 0.52), Color(0.77, 0.64, 0.36),
		Color(0.52, 0.58, 0.52), Color(0.67, 0.55, 0.46), Color(0.49, 0.46, 0.41), Color(0.81, 0.77, 0.70),
	])
	var poses: Array[Transform3D] = []
	var colors: Array[Color] = []

	# A. Explicit open-data building records.
	for rec: Dictionary in cfg.get("records", []):
		var p := _vec2(rec.get("at", Vector2.ZERO), Vector2.ZERO)
		if is_excluded(p):
			continue
		var sz := _vec3(rec.get("size", Vector3(6.0, 6.0, 12.0)), Vector3(6.0, 6.0, 12.0))
		if _avoid_water and (is_water(p, maxf(sz.x, sz.z) * 0.55) or is_on_dyke(p, maxf(sz.x, sz.z) * 0.5)):
			continue
		var yaw := float(rec.get("yaw", 0.0))
		var wall := _linear_color(rec.get("wall", wall_tones[dice.randi() % wall_tones.size()]), srgb)
		var roof_pick := float(rec.get("roof_pick", dice.randf()))
		poses.append(_house_pose(p, sz, yaw))
		colors.append(Color(wall.r, wall.g, wall.b, roof_pick))

	# B. Cluster centres (explicit open-data centres and/or golden-angle rule clusters).
	var clusters := []
	for c_rec: Dictionary in cfg.get("centres", []):
		clusters.append({
			"at": _vec2(c_rec.get("at", Vector2.ZERO), Vector2.ZERO),
			"radius": float(c_rec.get("radius", 160.0)),
			"density": float(c_rec.get("density", cfg.get("density", 0.55))),
			"yaw": float(c_rec.get("yaw", dice.randf() * PI)),
		})
	var count := int(cfg.get("count", 0 if (not clusters.is_empty() or not cfg.get("records", []).is_empty()) else 36))
	var inner_r := float(cfg.get("inner_radius", 1900.0))
	var outer_r := float(cfg.get("outer_radius", 7100.0))
	var rad_range := _vec2(cfg.get("cluster_radius", Vector2(110.0, 260.0)), Vector2(110.0, 260.0))
	var density := float(cfg.get("density", 0.55))
	for i in count:
		var turn := float(i) * 2.39996
		var dist := lerpf(inner_r, outer_r, float(i) / maxf(float(count), 1.0))
		var at := Vector2(cos(turn), sin(turn) * 0.92) * dist + Vector2(dice.randf_range(-300.0, 300.0), dice.randf_range(-300.0, 300.0))
		clusters.append({
			"at": at,
			"radius": dice.randf_range(rad_range.x, rad_range.y),
			"density": density,
			"yaw": dice.randf() * PI,
		})

	var storey_range := _vec2(cfg.get("storeys", Vector2(1.0, 4.0)), Vector2(1.0, 4.0))
	var storey_h := float(cfg.get("storey_height", 3.2))
	var width_range := _vec2(cfg.get("width", Vector2(4.0, 7.0)), Vector2(4.0, 7.0))
	var depth_range := _vec2(cfg.get("depth", Vector2(9.0, 16.0)), Vector2(9.0, 16.0))

	for cl: Dictionary in clusters:
		var c_at: Vector2 = cl.at
		var c_rad: float = cl.radius
		var c_den: float = cl.density
		var c_yaw: float = cl.yaw
		var n_houses := maxi(int(c_rad * c_rad * PI / 260.0 * c_den), 0)
		var kept_in_cluster := 0
		for _k in n_houses:
			var p := Vector2(dice.randfn(0.0, 0.5), dice.randfn(0.0, 0.5)) * c_rad + c_at
			if is_excluded(p):
				continue
			var st := dice.randi_range(int(storey_range.x), int(storey_range.y))
			var tall := storey_h * float(st) + 1.0
			var w := dice.randf_range(width_range.x, width_range.y)
			var d := dice.randf_range(depth_range.x, depth_range.y)
			var yaw := c_yaw + (PI * 0.5 if dice.randf() < 0.5 else 0.0) + dice.randfn(0.0, 0.08)
			var wall := _linear_color(wall_tones[dice.randi() % wall_tones.size()], srgb)
			var roof_pick := dice.randf()
			if _avoid_water and (is_water(p, maxf(w, d) * 0.55) or is_on_dyke(p, maxf(w, d) * 0.5)):
				continue
			poses.append(_house_pose(p, Vector3(w, tall, d), yaw))
			colors.append(Color(wall.r, wall.g, wall.b, roof_pick))
			kept_in_cluster += 1
		if kept_in_cluster > 0:
			_village_centres.append({"at": c_at, "radius": c_rad, "houses": kept_in_cluster})

	if poses.is_empty():
		return 0

	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	many.mesh = box
	many.instance_count = poses.size()
	for i in poses.size():
		many.set_instance_transform(i, poses[i])
		many.set_instance_color(i, colors[i])
	if retain_poses:
		house_poses = poses

	var defs := PackedStringArray()
	if _use_air:
		defs.append("ANKA_FC_AIR")
	if _use_wet:
		defs.append("ANKA_FC_WET")
	villages_material = ShaderMaterial.new()
	villages_material.shader = _variant_shader("villages.gdshader", VILLAGES_SHADER, defs)
	_bind(villages_material)
	var roofs: Array = cfg.get("roof_tones", [])
	if roofs.size() >= 3:
		villages_material.set_shader_parameter("anka_vlg_roof_a", _vec3_col(roofs[0]))
		villages_material.set_shader_parameter("anka_vlg_roof_b", _vec3_col(roofs[1]))
		villages_material.set_shader_parameter("anka_vlg_roof_c", _vec3_col(roofs[2]))
	if cfg.has("roof_split"):
		villages_material.set_shader_parameter("anka_vlg_roof_split", _vec2(cfg.roof_split, Vector2(0.45, 0.72)))
	if cfg.has("side_color"):
		villages_material.set_shader_parameter("anka_vlg_side_col", _vec3_col(cfg.side_color))
	if cfg.has("window_grid"):
		villages_material.set_shader_parameter("anka_vlg_window_grid", _vec2(cfg.window_grid, Vector2(2.2, 3.2)))

	villages_node = MultiMeshInstance3D.new()
	villages_node.name = "far_villages"
	villages_node.multimesh = many
	villages_node.material_override = villages_material
	villages_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	villages_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(villages_node)
	return poses.size()


func _build_villages_from_kinds(cfg: Dictionary) -> int:
	var dice := RandomNumberGenerator.new()
	dice.seed = int(cfg.get("seed", 11))
	var srgb := bool(cfg.get("srgb_tones", false))
	var raw_kinds: Array = cfg.get("kinds", [])
	var n_kinds := mini(raw_kinds.size(), 16)
	if n_kinds == 0:
		return 0

	# Pack up to 16 data-driven house kinds and up to 16 roof palette tones.
	var roof_pal := PackedVector3Array()
	var add_roof_tone := func(v: Variant) -> int:
		var c := _linear_color(v, srgb)
		var v3 := Vector3(c.r, c.g, c.b)
		for idx in roof_pal.size():
			if roof_pal[idx].distance_squared_to(v3) < 1e-5:
				return idx
		if roof_pal.size() < 16:
			roof_pal.append(v3)
			return roof_pal.size() - 1
		return 0

	var kinds := []
	var kind_names := {}
	var kind_win := PackedVector4Array()
	var kind_side := PackedVector4Array()
	kind_win.resize(16)
	kind_side.resize(16)

	var default_walls: Array = cfg.get("wall_tones", [
		Color(0.60, 0.56, 0.45), Color(0.50, 0.47, 0.40), Color(0.68, 0.64, 0.55),
	])
	var default_roofs: Array = cfg.get("roof_tones", [
		Color(0.22, 0.09, 0.06), Color(0.14, 0.17, 0.22), Color(0.28, 0.26, 0.24),
	])

	for i in n_kinds:
		var kd: Dictionary = raw_kinds[i]
		var kname := str(kd.get("name", "kind_%d" % i))
		kind_names[kname] = i
		var w_tones: Array = kd.get("wall_tones", default_walls)
		var r_tones: Array = kd.get("roof_tones", default_roofs)
		var r_indices := PackedInt32Array()
		for rt in r_tones:
			r_indices.append(add_roof_tone.call(rt))
		if r_indices.is_empty():
			r_indices.append(add_roof_tone.call(Color(0.24, 0.12, 0.09)))
		var roof_forms: Array = kd.get("roof", ["gable"]) if kd.get("roof") is Array else [str(kd.get("roof", "gable"))]
		var wgrid := _vec2(kd.get("window_grid", Vector2(2.2, 3.2)), Vector2(2.2, 3.2))
		var wmode_str := str(kd.get("windows", "front"))
		var wmode := 0 if wmode_str == "none" else 2 if wmode_str == "long" else 3 if wmode_str == "all" else 1
		var lit_sh := clampf(float(kd.get("lit_share", 0.42)), 0.0, 1.0)
		kind_win[i] = Vector4(wgrid.x, wgrid.y, float(wmode), lit_sh)
		var scol := _linear_color(kd.get("side_color", cfg.get("side_color", Color(0.30, 0.27, 0.24))), srgb)
		var smix := clampf(float(kd.get("side_mix", 0.55 if wmode == 1 else 0.0)), 0.0, 1.0)
		kind_side[i] = Vector4(scol.r, scol.g, scol.b, smix)
		kinds.append({
			"idx": i,
			"name": kname,
			"share": maxf(float(kd.get("share", 1.0)), 0.001),
			"width": _vec2(kd.get("width", Vector2(5.0, 8.0)), Vector2(5.0, 8.0)),
			"depth": _vec2(kd.get("depth", Vector2(8.0, 14.0)), Vector2(8.0, 14.0)),
			"storeys": _vec2(kd.get("storeys", Vector2(1.0, 3.0)), Vector2(1.0, 3.0)),
			"storey_height": float(kd.get("storey_height", 3.1)),
			"roofs": roof_forms,
			"roof_rise": _vec2(kd.get("roof_rise", Vector2(1.6, 2.8)), Vector2(1.6, 2.8)),
			"hip_inset": clampf(float(kd.get("hip_inset", 0.28)), 0.05, 0.44),
			"wall_tones": w_tones,
			"roof_indices": r_indices,
		})
	while roof_pal.size() < 16:
		roof_pal.append(roof_pal[0] if not roof_pal.is_empty() else Vector3(0.24, 0.12, 0.09))

	var lamp_tones := PackedVector3Array()
	var raw_lamps: Array = cfg.get("lamp_tones", [
		Color(1.0, 0.74, 0.38), Color(1.0, 0.86, 0.62), Color(0.96, 0.62, 0.28), Color(0.84, 0.92, 1.0),
	])
	for i in 4:
		var lc := _linear_color(raw_lamps[i % raw_lamps.size()], false)
		lamp_tones.append(Vector3(lc.r, lc.g, lc.b))

	var min_space := maxf(float(cfg.get("min_spacing", 2.0)), 0.0)
	_house_cell = maxf(min_space * 4.0, 16.0)

	var poses: Array[Transform3D] = []
	var colors: Array[Color] = []
	var customs: Array[Color] = []
	var k_out := PackedInt32Array()
	var f_out := PackedFloat32Array()

	var place_house := func(p: Vector2, kd: Dictionary, yaw: float, storeys_override: int = -1, check_space := true) -> bool:
		var w := dice.randf_range(kd.width.x, kd.width.y)
		var d := dice.randf_range(kd.depth.x, kd.depth.y)
		var rad := maxf(w, d) * 0.55
		if is_excluded(p):
			return false
		if _avoid_water and (is_water(p, rad + 2.0) or is_on_dyke(p, rad + 1.5)):
			return false
		if check_space and min_space > 0.0 and not _house_space_free(p, rad + min_space * 0.5):
			return false
		var st := storeys_override if storeys_override > 0 else dice.randi_range(int(kd.storeys.x), int(kd.storeys.y))
		var tall := float(kd.storey_height) * float(st) + 0.6
		var rform_name: String = kd.roofs[dice.randi() % kd.roofs.size()]
		var rise_m := dice.randf_range(kd.roof_rise.x, kd.roof_rise.y)
		var rise_frac := 0.0
		var form_code := 0.0
		match rform_name:
			"flat":
				rise_frac = 0.0
				form_code = 0.0
			"gable":
				rise_frac = rise_m / maxf(tall, 1.0)
				form_code = 0.0
			"hip":
				rise_frac = rise_m / maxf(tall, 1.0)
				form_code = float(kd.hip_inset)
			"shed":
				rise_frac = rise_m / maxf(tall, 1.0)
				form_code = 1.2
			"parapet", "terrace", "stairhead":
				rise_frac = clampf(rise_m, 0.8, 3.0) / maxf(tall, 1.0)
				form_code = 2.0 + dice.randf_range(0.15, 0.85)
			_:
				rise_frac = rise_m / maxf(tall, 1.0)
				form_code = 0.0
		var wall := _linear_color(kd.wall_tones[dice.randi() % kd.wall_tones.size()], srgb)
		var r_idx: int = kd.roof_indices[dice.randi() % kd.roof_indices.size()]
		var seed_v := dice.randf()
		poses.append(_house_pose(p, Vector3(w, tall, d), yaw, true))
		colors.append(Color(wall.r, wall.g, wall.b, float(r_idx) / 15.0))
		customs.append(Color(rise_frac, form_code, float(kd.idx), seed_v))
		_house_space_mark(p, rad)
		if retain_poses:
			k_out.append(int(kd.idx))
			f_out.append(form_code)
		return true

	# A. Explicit building records.
	for rec: Dictionary in cfg.get("records", []):
		var p := _vec2(rec.get("at", Vector2.ZERO), Vector2.ZERO)
		var k_ref: Variant = rec.get("kind", 0)
		var k_i := int(kind_names.get(str(k_ref), 0)) if k_ref is String else clampi(int(k_ref), 0, n_kinds - 1)
		var kd: Dictionary = kinds[k_i]
		var yaw := float(rec.get("yaw", 0.0))
		place_house.call(p, kd, yaw, int(rec.get("storeys", -1)), false)

	# B. Settlement centres (explicit centres and/or seeded rule clusters).
	var clusters := []
	for c_rec: Dictionary in cfg.get("centres", []):
		clusters.append({
			"at": _vec2(c_rec.get("at", Vector2.ZERO), Vector2.ZERO),
			"radius": float(c_rec.get("radius", 160.0)),
			"length": float(c_rec.get("length", float(c_rec.get("radius", 160.0)) * 2.5)),
			"density": float(c_rec.get("density", cfg.get("density", 0.55))),
			"yaw": float(c_rec.get("yaw", dice.randf() * PI)),
			"layout": str(c_rec.get("layout", "cluster")),
			"kinds": c_rec.get("kinds", []),
			"core_boost": float(c_rec.get("core_boost", 0.0)),
		})
	var count := int(cfg.get("count", 0 if (not clusters.is_empty() or not cfg.get("records", []).is_empty()) else 36))
	var inner_r := float(cfg.get("inner_radius", 1900.0))
	var outer_r := float(cfg.get("outer_radius", 7100.0))
	var rad_range := _vec2(cfg.get("cluster_radius", Vector2(110.0, 260.0)), Vector2(110.0, 260.0))
	var density := float(cfg.get("density", 0.55))
	var default_layout := str(cfg.get("layout", "cluster"))
	for i in count:
		var turn := float(i) * 2.39996
		var dist := lerpf(inner_r, outer_r, float(i) / maxf(float(count), 1.0))
		var at := Vector2(cos(turn), sin(turn) * 0.92) * dist + Vector2(dice.randf_range(-300.0, 300.0), dice.randf_range(-300.0, 300.0))
		var r := dice.randf_range(rad_range.x, rad_range.y)
		clusters.append({
			"at": at,
			"radius": r,
			"length": r * dice.randf_range(2.2, 3.6),
			"density": density * dice.randf_range(0.75, 1.25),
			"yaw": dice.randf() * PI,
			"layout": default_layout,
			"kinds": [],
			"core_boost": float(cfg.get("core_boost", 0.0)),
		})

	for cl: Dictionary in clusters:
		var c_at: Vector2 = cl.at
		var c_rad: float = cl.radius
		var c_den: float = cl.density
		var c_yaw: float = cl.yaw
		var c_layout: String = cl.layout
		var pool := _resolve_kind_pool(kinds, kind_names, cl.kinds)
		var kept := 0
		var dir_along := Vector2(cos(c_yaw), sin(c_yaw))
		var dir_perp := Vector2(-dir_along.y, dir_along.x)

		if c_layout == "scattered":
			# Scattered upland farmsteads: 1 main house + 1..2 smaller outbuildings grouped in each yard.
			var n_farms := maxi(int(c_rad * c_rad * PI / 14000.0 * c_den), 2)
			for _f in n_farms:
				var f_at := c_at + Vector2(dice.randfn(0.0, 0.55), dice.randfn(0.0, 0.55)) * c_rad
				var f_yaw := dice.randf() * PI
				var main_kd := _pick_weighted_kind(pool, dice)
				if place_house.call(f_at, main_kd, f_yaw):
					kept += 1
					var n_out := dice.randi_range(1, 2)
					for _o in n_out:
						var o_ang := f_yaw + (PI * 0.5 if dice.randf() < 0.6 else 0.0)
						var o_off := Vector2(cos(f_yaw), sin(f_yaw)) * dice.randf_range(-24.0, 24.0) + Vector2(-sin(f_yaw), cos(f_yaw)) * dice.randf_range(12.0, 26.0) * (1.0 if dice.randf() < 0.5 else -1.0)
						var out_kd := _pick_weighted_kind(pool, dice)
						if place_house.call(f_at + o_off, out_kd, o_ang):
							kept += 1
		elif c_layout == "ribbon":
			# Ribbon settlement strung along a rural road or canal bank.
			var c_len: float = cl.length
			var n_houses := maxi(int(c_len * c_rad * 0.45 / 260.0 * c_den), 4)
			for _k in n_houses:
				var along_t := dice.randf_range(-0.5, 0.5) * c_len
				var side_s := (1.0 if dice.randf() < 0.5 else -1.0) * dice.randf_range(10.0, maxf(c_rad * 0.45, 18.0))
				var p := c_at + dir_along * along_t + dir_perp * side_s
				var kd := _pick_weighted_kind(pool, dice)
				var yaw := c_yaw + (PI * 0.5 if dice.randf() < 0.8 else 0.0) + dice.randfn(0.0, 0.06)
				if place_house.call(p, kd, yaw):
					kept += 1
		else:
			# Organic cluster: slightly elongated per seed, denser & taller toward centre.
			var stretch := dice.randf_range(0.75, 1.35)
			var n_houses := maxi(int(c_rad * c_rad * PI / 260.0 * c_den), 0)
			for _k in n_houses:
				var rx := dice.randfn(0.0, 0.48) * c_rad * stretch
				var rz := dice.randfn(0.0, 0.48) * c_rad / stretch
				var p := c_at + dir_along * rx + dir_perp * rz
				var kd := _pick_weighted_kind(pool, dice)
				var norm_d := p.distance_to(c_at) / maxf(c_rad, 1.0)
				var boost := int(roundf(float(cl.core_boost) * maxf(1.0 - norm_d, 0.0)))
				var st_override := -1
				if boost > 0:
					st_override = dice.randi_range(int(kd.storeys.x), int(kd.storeys.y)) + boost
				var yaw := c_yaw + (PI * 0.5 if dice.randf() < 0.5 else 0.0) + dice.randfn(0.0, 0.09)
				if place_house.call(p, kd, yaw, st_override):
					kept += 1
		if kept > 0:
			_village_centres.append({"at": c_at, "radius": c_rad, "length": float(cl.length), "yaw": c_yaw, "layout": c_layout, "houses": kept})

	if poses.is_empty():
		return 0

	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = _house_mesh()
	many.instance_count = poses.size()
	for i in poses.size():
		many.set_instance_transform(i, poses[i])
		many.set_instance_color(i, colors[i])
		many.set_instance_custom_data(i, customs[i])
	if retain_poses:
		house_poses = poses
		house_kinds = k_out
		house_forms = f_out

	var defs := PackedStringArray(["ANKA_FC_SILHOUETTES"])
	if _use_air:
		defs.append("ANKA_FC_AIR")
	if _use_wet:
		defs.append("ANKA_FC_WET")
	villages_material = ShaderMaterial.new()
	villages_material.shader = _variant_shader("villages.gdshader", VILLAGES_SHADER, defs)
	_bind(villages_material)
	villages_material.set_shader_parameter("anka_vlg_roof_pal", roof_pal)
	villages_material.set_shader_parameter("anka_vlg_kind_win", kind_win)
	villages_material.set_shader_parameter("anka_vlg_kind_side", kind_side)
	villages_material.set_shader_parameter("anka_vlg_lamps", lamp_tones)

	villages_node = MultiMeshInstance3D.new()
	villages_node.name = "far_villages"
	villages_node.multimesh = many
	villages_node.material_override = villages_material
	villages_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	villages_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(villages_node)
	return poses.size()


func _house_space_free(p: Vector2, min_r: float) -> bool:
	var cx := floori(p.x / _house_cell)
	var cz := floori(p.y / _house_cell)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var bucket: Variant = _house_grid.get(Vector2i(cx + dx, cz + dz))
			if bucket == null:
				continue
			for item: Vector3 in bucket:
				var d2 := (p.x - item.x) * (p.x - item.x) + (p.y - item.y) * (p.y - item.y)
				var lim := min_r + item.z
				if d2 < lim * lim:
					return false
	return true


func _house_space_mark(p: Vector2, rad: float) -> void:
	var key := Vector2i(floori(p.x / _house_cell), floori(p.y / _house_cell))
	if not _house_grid.has(key):
		_house_grid[key] = []
	(_house_grid[key] as Array).append(Vector3(p.x, p.y, rad))


static func _resolve_kind_pool(kinds: Array, kind_names: Dictionary, subset: Array) -> Array:
	if subset.is_empty():
		return kinds
	var out := []
	for item in subset:
		var idx := int(kind_names.get(str(item), -1)) if item is String else int(item)
		if idx >= 0 and idx < kinds.size():
			out.append(kinds[idx])
	return out if not out.is_empty() else kinds


static func _pick_weighted_kind(pool: Array, dice: RandomNumberGenerator) -> Dictionary:
	var total := 0.0
	for kd: Dictionary in pool:
		total += float(kd.share)
	var pick := dice.randf() * total
	var acc := 0.0
	for kd: Dictionary in pool:
		acc += float(kd.share)
		if pick <= acc:
			return kd
	return pool[-1]


func _build_trees(cfg: Dictionary, fields_cfg: Dictionary) -> int:
	var dice := RandomNumberGenerator.new()
	dice.seed = int(cfg.get("seed", 29))
	var srgb := bool(cfg.get("srgb_tones", false))
	var tones: Array = cfg.get("tones", [
		Color(0.045, 0.090, 0.028), Color(0.058, 0.105, 0.032),
		Color(0.038, 0.072, 0.024), Color(0.075, 0.100, 0.035),
	])
	var h_range := _vec2(cfg.get("height", Vector2(7.0, 14.0)), Vector2(7.0, 14.0))
	var r_range := _vec2(cfg.get("radius", Vector2(3.5, 6.5)), Vector2(3.5, 6.5))
	var spacing := maxf(float(cfg.get("spacing", 18.0)), 4.0)
	var avoid_w := bool(cfg.get("avoid_water", _avoid_water))
	var forms: Array = cfg.get("forms", [0.0, 0.0, 1.0, 2.0])

	var poses: Array[Transform3D] = []
	var colors: Array[Color] = []
	var customs: Array[Color] = []

	var pick_form := func() -> float:
		var fv: Variant = forms[dice.randi() % forms.size()]
		if fv is String:
			match fv:
				"conifer", "upright", "poplar", "cypress": return 1.0
				"shrub", "bush", "hedgerow", "bamboo": return 2.0
				_: return 0.0
		return float(fv)

	var add_tree := func(p: Vector2, th: float, tr: float, tone_v: Variant, form_val: float = -1.0) -> void:
		if avoid_w and is_water(p, tr * 0.55):
			return
		var tone := _linear_color(tone_v, srgb)
		poses.append(_tree_pose(p, th, tr, dice.randf() * TAU))
		colors.append(tone)
		if _use_rich_trees:
			var f_code: float = form_val if form_val >= 0.0 else float(pick_form.call())
			customs.append(Color(f_code, dice.randf_range(-1.0, 1.0), dice.randf_range(0.4, 1.0), dice.randf()))

	# A. Explicit open-data tree points.
	for pt: Dictionary in cfg.get("points", []):
		var p := _vec2(pt.get("at", Vector2.ZERO), Vector2.ZERO)
		if is_excluded(p):
			continue
		var th := float(pt.get("height", dice.randf_range(h_range.x, h_range.y)))
		var tr := float(pt.get("radius", dice.randf_range(r_range.x, r_range.y)))
		var tone_v: Variant = pt.get("tone", tones[dice.randi() % tones.size()])
		var f_v := float(pt.get("form", -1.0)) if pt.has("form") else -1.0
		add_tree.call(p, th, tr, tone_v, f_v)

	# B. Explicit open-data tree-line polylines (windbreaks, hedgerows, canal banks).
	for line: Array in cfg.get("lines", []):
		for seg_i in range(line.size() - 1):
			var a := _vec2(line[seg_i], Vector2.ZERO)
			var b := _vec2(line[seg_i + 1], Vector2.ZERO)
			var dist := a.distance_to(b)
			var steps := maxi(int(dist / spacing), 1)
			for s in range(steps + 1):
				var base_p := a.lerp(b, float(s) / float(steps))
				if _use_rich_trees:
					# Organic copses and natural clearings instead of uniform soldier rows.
					var clump_n := _anka_patch(base_p, 110.0, 71)
					if clump_n < 0.34 or dice.randf() < 0.16:
						continue
				var jit := 3.6 if _use_rich_trees else 1.5
				var p := base_p + Vector2(dice.randf_range(-jit, jit), dice.randf_range(-jit, jit))
				if is_excluded(p):
					continue
				var th := dice.randf_range(h_range.x, h_range.y) * (dice.randf_range(0.75, 1.25) if _use_rich_trees else 1.0)
				var tr := dice.randf_range(r_range.x, r_range.y) * (dice.randf_range(0.80, 1.25) if _use_rich_trees else 1.0)
				add_tree.call(p, th, tr, tones[dice.randi() % tones.size()])
				if _use_rich_trees and dice.randf() < 0.58:
					var p2 := p + Vector2(dice.randf_range(-tr * 1.25, tr * 1.25), dice.randf_range(-tr * 1.25, tr * 1.25))
					if not is_excluded(p2):
						add_tree.call(p2, th * dice.randf_range(0.45, 0.78), tr * dice.randf_range(0.65, 1.05), tones[dice.randi() % tones.size()], 2.0)

	# C. Groves ringing and weaving around village edges.
	if bool(cfg.get("village_rim", true)):
		for cl: Dictionary in _village_centres:
			var c_at: Vector2 = cl.at
			var c_rad: float = cl.radius
			if _use_rich_trees:
				var cl_layout: String = str(cl.get("layout", "cluster"))
				var n_groves := clampi(int(TAU * c_rad / maxf(spacing * 1.7, 14.0)), 6, 42)
				for k in n_groves:
					if dice.randf() < 0.18:
						continue
					var g_center: Vector2
					if cl_layout == "ribbon":
						var c_yaw := float(cl.get("yaw", 0.0))
						var along := Vector2(cos(c_yaw), sin(c_yaw))
						var perp := Vector2(-along.y, along.x)
						var c_len := float(cl.get("length", c_rad * 2.5))
						var side_s := (1.0 if (k % 2 == 0) else -1.0) * dice.randf_range(c_rad * 0.35, c_rad * 0.72)
						g_center = c_at + along * dice.randf_range(-0.55, 0.55) * c_len + perp * side_s
					else:
						var ang := TAU * float(k) / float(n_groves) + dice.randf_range(-0.18, 0.18)
						var rr := c_rad * dice.randf_range(0.55, 1.18)
						g_center = c_at + Vector2(cos(ang), sin(ang)) * rr
					var clump_sz := dice.randi_range(2, 4)
					for _m in clump_sz:
						var p := g_center + Vector2(dice.randfn(0.0, 6.5), dice.randfn(0.0, 6.5))
						if is_excluded(p) or (_use_silhouettes and not _house_space_free(p, 3.5)):
							continue
						var th := dice.randf_range(h_range.x, h_range.y) * dice.randf_range(0.75, 1.2)
						var tr := dice.randf_range(r_range.x, r_range.y) * dice.randf_range(0.8, 1.25)
						add_tree.call(p, th, tr, tones[dice.randi() % tones.size()])
			else:
				var n_rim := clampi(int(TAU * c_rad / maxf(spacing * 1.4, 10.0)), 6, 64)
				for k in n_rim:
					if dice.randf() < 0.25:
						continue
					var ang := TAU * float(k) / float(n_rim) + dice.randf_range(-0.08, 0.08)
					var rr := c_rad * dice.randf_range(0.72, 1.12)
					var p := c_at + Vector2(cos(ang), sin(ang)) * rr
					if is_excluded(p):
						continue
					var th := dice.randf_range(h_range.x, h_range.y)
					var tr := dice.randf_range(r_range.x, r_range.y)
					add_tree.call(p, th, tr, tones[dice.randi() % tones.size()])

	# D. Rule-based hedgerow / ditchside tree lines spaced across field blocks.
	var line_count := int(cfg.get("along_fields", 28))
	var blk := _vec2(fields_cfg.get("block", Vector2(330.0, 250.0)), Vector2(330.0, 250.0))
	var inner_r := float(cfg.get("inner_radius", 1700.0))
	var outer_r := float(cfg.get("outer_radius", 6500.0))
	for i in line_count:
		var ang := float(i) * 2.39996 + 0.7
		var dist := lerpf(inner_r, outer_r, float(i) / maxf(float(line_count), 1.0))
		var start := Vector2(cos(ang), sin(ang)) * dist
		var dir := Vector2(1.0, 0.0) if (i % 2 == 0) else Vector2(0.0, 1.0)
		if _use_rich_trees:
			dir = dir.rotated(dice.randf_range(-0.22, 0.22))
		var run_len := (blk.x if (i % 2 == 0) else blk.y) * dice.randf_range(0.6, 1.1)
		var n_row := maxi(int(run_len / spacing), 2)
		var gap_start := dice.randi_range(0, maxi(n_row - 1, 0)) if _use_rich_trees else -99
		var gap_len := dice.randi_range(1, 3) if _use_rich_trees else 0
		for s in n_row:
			if dice.randf() < 0.15:
				continue
			if _use_rich_trees and s >= gap_start and s < gap_start + gap_len:
				continue
			var jit := 3.2 if _use_rich_trees else 1.8
			var p := start + dir * (float(s) * spacing) + Vector2(dice.randf_range(-jit, jit), dice.randf_range(-jit, jit))
			if is_excluded(p):
				continue
			var th := dice.randf_range(h_range.x, h_range.y)
			var tr := dice.randf_range(r_range.x, r_range.y)
			add_tree.call(p, th, tr, tones[dice.randi() % tones.size()])
			if _use_rich_trees and dice.randf() < 0.48:
				var p2 := p + Vector2(dice.randf_range(-tr, tr), dice.randf_range(-tr, tr))
				if not is_excluded(p2):
					add_tree.call(p2, th * dice.randf_range(0.5, 0.8), tr * dice.randf_range(0.65, 0.95), tones[dice.randi() % tones.size()], 2.0)

	if poses.is_empty():
		return 0

	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	if _use_rich_trees:
		many.use_custom_data = true
		many.mesh = _rich_crown_mesh()
	else:
		many.mesh = _crown_mesh()
	many.instance_count = poses.size()
	for i in poses.size():
		many.set_instance_transform(i, poses[i])
		many.set_instance_color(i, colors[i])
		if _use_rich_trees:
			many.set_instance_custom_data(i, customs[i])
	if retain_poses:
		tree_poses = poses

	var defs := PackedStringArray()
	if _use_rich_trees:
		defs.append("ANKA_FC_TREES_RICH")
	if _use_air:
		defs.append("ANKA_FC_AIR")
	if _use_wet:
		defs.append("ANKA_FC_WET")
	trees_material = ShaderMaterial.new()
	trees_material.shader = _variant_shader("far_trees.gdshader", TREES_SHADER, defs)
	_bind(trees_material)

	trees_node = MultiMeshInstance3D.new()
	trees_node.name = "far_trees"
	trees_node.multimesh = many
	trees_node.material_override = trees_material
	trees_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trees_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(trees_node)
	return poses.size()


func _tree_pose(p: Vector2, height: float, radius: float, yaw: float) -> Transform3D:
	var y := surface_height(p.x, p.y)
	return Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(radius, height, radius)), Vector3(p.x, y, p.y))


# Unified 24-triangle deformable house mesh for ANKA_FC_SILHOUETTES (flat, gable, hip, shed, parapet/stairhead).
# Base sits at y = 0..1, x in [-0.5, 0.5], z in [-0.5, 0.5]. UV2.x = part (0 wall, 1 roof slope, 2 end gable/hip, 3 stairhead),
# UV2.y = lift role (0 fixed, 1 ridge/apex/top, 2 shed high eave on +X). All triangles wind outward CW.
static func _house_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var indices := PackedInt32Array()

	var add_quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, u_tag: float, p_id: float, r_a: float, r_b: float, r_c: float, r_d: float) -> void:
		var base := verts.size()
		verts.append_array([a, b, c, d])
		norms.append_array([n, n, n, n])
		uvs.append_array([Vector2(u_tag, 0.0), Vector2(u_tag, 1.0), Vector2(u_tag, 1.0), Vector2(u_tag, 0.0)])
		uv2s.append_array([Vector2(p_id, r_a), Vector2(p_id, r_b), Vector2(p_id, r_c), Vector2(p_id, r_d)])
		indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

	var add_tri := func(a: Vector3, b: Vector3, c: Vector3, n: Vector3, u_tag: float, p_id: float, r_a: float, r_b: float, r_c: float) -> void:
		var base := verts.size()
		verts.append_array([a, b, c])
		norms.append_array([n, n, n])
		uvs.append_array([Vector2(u_tag, 0.0), Vector2(u_tag, 1.0), Vector2(u_tag, 0.0)])
		uv2s.append_array([Vector2(p_id, r_a), Vector2(p_id, r_b), Vector2(p_id, r_c)])
		indices.append_array([base, base + 1, base + 2])

	# Part 0: 4 vertical main walls (y = 0..1; role 2 at x = +0.5, y = 1.0 for shed roofs).
	add_quad.call(Vector3(-0.5, 0.0, 0.5), Vector3(-0.5, 1.0, 0.5), Vector3(0.5, 1.0, 0.5), Vector3(0.5, 0.0, 0.5), Vector3(0.0, 0.0, 1.0), 0.0, 0.0, 0.0, 0.0, 2.0, 0.0)
	add_quad.call(Vector3(0.5, 0.0, -0.5), Vector3(0.5, 1.0, -0.5), Vector3(-0.5, 1.0, -0.5), Vector3(-0.5, 0.0, -0.5), Vector3(0.0, 0.0, -1.0), 0.0, 0.0, 0.0, 2.0, 0.0, 0.0)
	add_quad.call(Vector3(0.5, 0.0, 0.5), Vector3(0.5, 1.0, 0.5), Vector3(0.5, 1.0, -0.5), Vector3(0.5, 0.0, -0.5), Vector3(1.0, 0.0, 0.0), 0.0, 0.0, 0.0, 2.0, 2.0, 0.0)
	add_quad.call(Vector3(-0.5, 0.0, -0.5), Vector3(-0.5, 1.0, -0.5), Vector3(-0.5, 1.0, 0.5), Vector3(-0.5, 0.0, 0.5), Vector3(-1.0, 0.0, 0.0), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)

	# Part 1: 2 main roof slopes (-X side UV.x = 0.0, +X side UV.x = 1.0).
	add_quad.call(Vector3(-0.5, 1.0, -0.5), Vector3(0.0, 1.0, -0.5), Vector3(0.0, 1.0, 0.5), Vector3(-0.5, 1.0, 0.5), Vector3.UP, 0.0, 1.0, 0.0, 1.0, 1.0, 0.0)
	add_quad.call(Vector3(0.5, 1.0, 0.5), Vector3(0.0, 1.0, 0.5), Vector3(0.0, 1.0, -0.5), Vector3(0.5, 1.0, -0.5), Vector3.UP, 1.0, 1.0, 2.0, 1.0, 1.0, 2.0)

	# Part 2: 2 end gable / hip triangles (+Z UV.x = 1.0, -Z UV.x = 0.0).
	add_tri.call(Vector3(-0.5, 1.0, 0.5), Vector3(0.0, 1.0, 0.5), Vector3(0.5, 1.0, 0.5), Vector3(0.0, 0.0, 1.0), 1.0, 2.0, 0.0, 1.0, 0.0)
	add_tri.call(Vector3(0.5, 1.0, -0.5), Vector3(0.0, 1.0, -0.5), Vector3(-0.5, 1.0, -0.5), Vector3(0.0, 0.0, -1.0), 0.0, 2.0, 0.0, 1.0, 0.0)

	# Part 3: rooftop stairhead / parapet penthouse (5 faces, unit y in 0..1 shifted onto y=1 in shader).
	add_quad.call(Vector3(-0.5, 0.0, 0.5), Vector3(-0.5, 1.0, 0.5), Vector3(0.5, 1.0, 0.5), Vector3(0.5, 0.0, 0.5), Vector3(0.0, 0.0, 1.0), 0.0, 3.0, 0.0, 1.0, 1.0, 0.0)
	add_quad.call(Vector3(0.5, 0.0, -0.5), Vector3(0.5, 1.0, -0.5), Vector3(-0.5, 1.0, -0.5), Vector3(-0.5, 0.0, -0.5), Vector3(0.0, 0.0, -1.0), 0.0, 3.0, 0.0, 1.0, 1.0, 0.0)
	add_quad.call(Vector3(0.5, 0.0, 0.5), Vector3(0.5, 1.0, 0.5), Vector3(0.5, 1.0, -0.5), Vector3(0.5, 0.0, -0.5), Vector3(1.0, 0.0, 0.0), 0.0, 3.0, 0.0, 1.0, 1.0, 0.0)
	add_quad.call(Vector3(-0.5, 0.0, -0.5), Vector3(-0.5, 1.0, -0.5), Vector3(-0.5, 1.0, 0.5), Vector3(-0.5, 0.0, 0.5), Vector3(-1.0, 0.0, 0.0), 0.0, 3.0, 0.0, 1.0, 1.0, 0.0)
	add_quad.call(Vector3(-0.5, 1.0, 0.5), Vector3(-0.5, 1.0, -0.5), Vector3(0.5, 1.0, -0.5), Vector3(0.5, 1.0, 0.5), Vector3.UP, 0.0, 3.0, 1.0, 1.0, 1.0, 1.0)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# A round crown that comes down to the ground, as a row of trees looks from half a kilometre: 30 triangles, one metre
# in radius and one high. The shader pulls every tree into a shape of its own.
static func _crown_mesh() -> ArrayMesh:
	var sides := 6
	var rings := [Vector2(0.55, 0.0), Vector2(1.0, 0.36), Vector2(0.76, 0.76)]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var indices := PackedInt32Array()
	for r in rings.size():
		for i in sides:
			# Every second ring is turned by half a side, so no edge runs from foot to top.
			var turn := TAU * (i + 0.5 * (r % 2)) / sides
			var ring: Vector2 = rings[r]
			verts.append(Vector3(cos(turn) * ring.x, ring.y, sin(turn) * ring.x))
			norms.append(Vector3(cos(turn) * ring.x, (ring.y - 0.3) * 1.3, sin(turn) * ring.x).normalized())
	verts.append(Vector3(0.0, 1.0, 0.0))
	norms.append(Vector3.UP)
	for r in rings.size() - 1:
		for i in sides:
			var a := r * sides + i
			var b := r * sides + (i + 1) % sides
			var c := a + sides
			var d := b + sides
			if r % 2 == 0: indices.append_array([a, b, c, b, d, c])
			else: indices.append_array([a, b, d, a, d, c])
	var last := (rings.size() - 1) * sides
	for i in sides: indices.append_array([last + i, last + (i + 1) % sides, rings.size() * sides])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Richer 42-triangle organic crown mesh with a 6 cm root skirt below y = 0 so trees never float on slopes.
static func _rich_crown_mesh() -> ArrayMesh:
	var sides := 7
	var rings := [Vector2(0.58, -0.06), Vector2(0.92, 0.24), Vector2(1.02, 0.54), Vector2(0.68, 0.84)]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var indices := PackedInt32Array()
	for r in rings.size():
		for i in sides:
			var turn := TAU * (i + 0.5 * (r % 2)) / sides
			var ring: Vector2 = rings[r]
			var bump := 1.0 + 0.10 * sin(turn * 3.0 + float(r) * 1.4)
			verts.append(Vector3(cos(turn) * ring.x * bump, ring.y, sin(turn) * ring.x * bump))
			norms.append(Vector3(cos(turn) * ring.x, (ring.y - 0.35) * 1.35, sin(turn) * ring.x).normalized())
	verts.append(Vector3(0.0, 1.0, 0.0))
	norms.append(Vector3.UP)
	for r in rings.size() - 1:
		for i in sides:
			var a := r * sides + i
			var b := r * sides + (i + 1) % sides
			var c := a + sides
			var d := b + sides
			if r % 2 == 0: indices.append_array([a, b, c, b, d, c])
			else: indices.append_array([a, b, d, a, d, c])
	var last := (rings.size() - 1) * sides
	for i in sides: indices.append_array([last + i, last + (i + 1) % sides, rings.size() * sides])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_rim(radius: float) -> void:
	var ring := CylinderMesh.new()
	ring.top_radius = radius
	ring.bottom_radius = radius
	ring.height = 1.0
	ring.radial_segments = 48
	ring.rings = 1
	ring.cap_top = false
	ring.cap_bottom = false
	var defs := PackedStringArray()
	if _use_air:
		defs.append("ANKA_FC_AIR")
	rim_material = ShaderMaterial.new()
	rim_material.shader = _variant_shader("horizon_rim.gdshader", RIM_SHADER, defs)
	_bind(rim_material)
	rim_node = MeshInstance3D.new()
	rim_node.name = "horizon_rim"
	rim_node.mesh = ring
	rim_node.material_override = rim_material
	rim_node.position.y = ground_y + 0.5
	rim_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(rim_node)


# Exact CPU match of vegetation/vegetation.gdshaderinc anka_hash/anka_cell_hash/anka_patch for water checks.
static func _u32_hash(x: int) -> int:
	x = (x & 0xffffffff)
	x = (x ^ (x >> 16)) & 0xffffffff
	x = (x * 0x7feb352d) & 0xffffffff
	x = (x ^ (x >> 15)) & 0xffffffff
	x = (x * 0x846ca68b) & 0xffffffff
	x = (x ^ (x >> 16)) & 0xffffffff
	return x


static func _anka_cell_x(cx: int, cy: int, salt: int) -> float:
	var a := _u32_hash(((cx & 0xffffffff) * 0x9e3779b9 + _u32_hash((cy & 0xffffffff) + ((salt & 0xffffffff) * 0x85ebca6b))) & 0xffffffff)
	return float(a >> 8) / 16777216.0


static func _anka_patch(at: Vector2, scale: float, salt: int) -> float:
	var p := at / scale
	var ix := floori(p.x)
	var iy := floori(p.y)
	var fx := p.x - float(ix)
	var fy := p.y - float(iy)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := _anka_cell_x(ix, iy, salt)
	var b := _anka_cell_x(ix + 1, iy, salt)
	var c := _anka_cell_x(ix, iy + 1, salt)
	var d := _anka_cell_x(ix + 1, iy + 1, salt)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-6:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _poly_points(line_v: Variant) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if line_v is Array:
		for item in line_v:
			out.append(_vec2(item, Vector2.ZERO))
	return out


static func _sample_polyline(pts: Array[Vector2], max_step: float) -> Array[Vector2]:
	if pts.size() < 2:
		return pts
	var out: Array[Vector2] = [pts[0]]
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var d := a.distance_to(b)
		var segs := maxi(ceili(d / max_step), 1)
		for s in range(1, segs + 1):
			out.append(a.lerp(b, float(s) / float(segs)))
	return out


static func _poly_tangent(pts: Array[Vector2], k: int) -> Vector2:
	var a := pts[maxi(k - 1, 0)]
	var b := pts[mini(k + 1, pts.size() - 1)]
	var d := b - a
	return d.normalized() if d.length_squared() > 1e-6 else Vector2.RIGHT


static func _vec2(v: Variant, fallback: Vector2) -> Vector2:
	if v is Vector2: return v
	if v is Array and v.size() >= 2: return Vector2(float(v[0]), float(v[1]))
	return fallback


static func _vec3(v: Variant, fallback: Vector3) -> Vector3:
	if v is Vector3: return v
	if v is Array and v.size() >= 3: return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return fallback


static func _vec4(v: Variant, fallback: Vector4) -> Vector4:
	if v is Vector4: return v
	if v is Array and v.size() >= 4: return Vector4(float(v[0]), float(v[1]), float(v[2]), float(v[3]))
	return fallback


static func _color(v: Variant) -> Color:
	if v is Color: return v
	if v is String: return Color(v)
	if v is Array and v.size() >= 3: return Color(float(v[0]), float(v[1]), float(v[2]))
	return Color.WHITE


static func _linear_color(v: Variant, srgb: bool) -> Color:
	if v is String:
		return Color(v).srgb_to_linear()
	var c := _color(v)
	return c.srgb_to_linear() if srgb else c


static func _vec3_col(v: Variant) -> Vector3:
	var c := _color(v)
	return Vector3(c.r, c.g, c.b)

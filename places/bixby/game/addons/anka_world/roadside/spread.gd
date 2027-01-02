extends RefCounted
## One thing in many places, in squares of the town, so that what is far or behind costs nothing.
##
##   Spread.lay(self, Kit.bin(), poses, ware, 120.0)

const LARGEST := 200.0


## `seen`: metres to which it is drawn. `custom`: INSTANCE_CUSTOM of each, if wanted. Returns how many nodes it took.
## If cast_to is shorter, the near shadows use the same transforms and material, without a second visible copy.
## `from_dist` sets visibility_range_begin for a far LOD copy; pass the same `block_side` for both near and far so handoff is seamless.
## If `slot_map` is an Array pre-sized to `poses.size()`, each entry is set to [MultiMesh, slot_index].
static func lay(parent: Node3D, mesh: Mesh, poses: Array[Transform3D], look: Material, seen: float, shade := true, custom := PackedColorArray(), title := "", cast_to := INF, from_dist := 0.0, block_side := 0.0, slot_map := [], shadow_mesh: Mesh = null, shadow_block := 0.0) -> int:
	if not is_finite(seen) or seen <= 0.0 or not is_finite(from_dist) or from_dist >= seen: return 0
	if not custom.is_empty() and custom.size() != poses.size(): return 0
	from_dist = maxf(from_dist, 0.0)
	shade = shade and cast_to > from_dist
	if not is_finite(shadow_block): shadow_block = 0.0
	var split_cells := shade and (shadow_mesh != null or shadow_block > 0.0)
	var split := shade and (cast_to < seen or split_cells)
	var blocks := {}
	var side := block_side if block_side > 0.0 and is_finite(block_side) else clampf(seen * 0.6, 48.0, LARGEST)
	for i in poses.size():
		var key := Vector2i(floori(poses[i].origin.x / side), floori(poses[i].origin.z / side))
		if not blocks.has(key): blocks[key] = []
		blocks[key].append(i)
	var track := slot_map.size() == poses.size()
	for key in blocks:
		var rows: Array = blocks[key]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = not custom.is_empty()
		many.mesh = mesh
		many.instance_count = rows.size()
		for k in rows.size():
			var orig: int = rows[k]
			many.set_instance_transform(k, poses[orig])
			if custom.size(): many.set_instance_custom_data(k, custom[orig])
			if track: slot_map[orig] = [many, k]
		var node := MultiMeshInstance3D.new()
		if title: node.name = title
		node.multimesh = many
		node.material_override = look
		# Distance is measured to the middle of the square.
		if from_dist > 0.0: node.visibility_range_begin = from_dist + side * 0.7
		node.visibility_range_end = seen + side * 0.7
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade and not split else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
		if split and not split_cells:
			var throws := MultiMeshInstance3D.new()
			if title: throws.name = title + " shade"
			throws.multimesh = many
			throws.material_override = look
			throws.visibility_range_begin = node.visibility_range_begin
			throws.visibility_range_end = cast_to + side * 0.7
			throws.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			parent.add_child(throws)
	var extra := 0
	if split_cells:
		var sh_end := minf(cast_to, seen)
		var sh_side := shadow_block if shadow_block > 0.0 else clampf(sh_end * 0.8, 32.0, 64.0)
		var sh_blocks := {}
		for i in poses.size():
			var key := Vector2i(floori(poses[i].origin.x / sh_side), floori(poses[i].origin.z / sh_side))
			if not sh_blocks.has(key): sh_blocks[key] = []
			sh_blocks[key].append(i)
		var use_custom := shadow_mesh == null and not custom.is_empty()
		for key in sh_blocks:
			var rows: Array = sh_blocks[key]
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.use_custom_data = use_custom
			many.mesh = shadow_mesh if shadow_mesh else mesh
			many.instance_count = rows.size()
			for k in rows.size():
				many.set_instance_transform(k, poses[rows[k]])
				if use_custom: many.set_instance_custom_data(k, custom[rows[k]])
			var throws := MultiMeshInstance3D.new()
			if title: throws.name = title + " shade"
			throws.multimesh = many
			throws.material_override = look
			if from_dist > 0.0: throws.visibility_range_begin = from_dist + sh_side * 0.7
			throws.visibility_range_end = sh_end + sh_side * 0.7
			throws.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			parent.add_child(throws)
		extra = sh_blocks.size()
	return blocks.size() * (2 if split and not split_cells else 1) + extra

extends RefCounted
## Shows things once, too small to see, behind a curtain, so that their shaders are made and their meshes are on the graphics card before anybody meets the first of them. In a browser the first
## parked car of a street took three seconds, and the first signal most of one.
##
##   Rehearsal.of(things, camera.global_position)          # one of each kind of what is drawn below a node, wherever it stands. Nobody needs to wait for it
##   Rehearsal.of(car, eye, true)                          # all of it: every mesh of a car goes to the card
##   Rehearsal.materials(parent, [mat_a, shader_b], eye, {"spot_light": true})  # isolated-layer warm-up without compiling light variants on the world

const FRAMES := 3
## Isolated visual layer mask so temporary warm-up lights illuminate only temporary warm-up meshes
## and never trigger SPOT_LIGHT / OMNI_LIGHT shader variants on surrounding world geometry.
const WARM_LAYER := 1 << 18


static func _add_warm_lights(stage: Node3D, at: Vector3, options: Dictionary, mask: int) -> void:
	if bool(options.get("spot_light", false)):
		var spot := SpotLight3D.new()
		spot.spot_range = float(options.get("spot_range", 4.0))
		spot.spot_angle = float(options.get("spot_angle", 45.0))
		spot.light_energy = float(options.get("spot_energy", 1.5))
		spot.light_cull_mask = mask
		spot.shadow_enabled = bool(options.get("spot_shadow", false))
		stage.add_child(spot)
		spot.position = at + Vector3.UP * 1.5
		# Aim straight down via Euler rotation to avoid colinear look_at warnings.
		spot.rotation.x = -PI * 0.5
	if bool(options.get("omni_light", false)):
		var omni := OmniLight3D.new()
		omni.omni_range = float(options.get("omni_range", 4.0))
		omni.light_energy = float(options.get("omni_energy", 1.5))
		omni.light_cull_mask = mask
		# Off by default: phones keep positional omni shadows off while warming the unshadowed omni pass.
		omni.shadow_enabled = bool(options.get("omni_shadow", false))
		stage.add_child(omni)
		omni.position = at + Vector3.UP * 1.2


static func _wait_frames(tree: SceneTree, options: Dictionary) -> void:
	if bool(options.get("use_post_draw", false)) and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		return
	var count := maxi(1, int(options.get("frames", FRAMES)))
	# Not `frame_post_draw` by default: without a screen that never comes.
	for i in count: await tree.process_frame


## `root` stays as it is. Copies stand at `eye`, a place in the world, for some frames.
## Optional `options` (all off by default so old callers stay unchanged):
##   frames (int), cast_shadow (int), light_layer (int), spot_light (bool), spot_shadow (bool),
##   omni_light (bool), omni_shadow (bool), use_post_draw (bool).
static func of(root: Node3D, eye: Vector3, all := false, options := {}) -> void:
	if not root.is_inside_tree(): return
	var tree := root.get_tree()
	var stage := Node3D.new()
	# Beside it and not at the root, which takes no children while a scene is getting ready.
	stage.top_level = true
	root.get_parent().add_child(stage)
	assert(stage.is_inside_tree(), "Nobody can rehearse while their parent is getting ready")
	stage.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 1e-4), eye)
	var has_lights := bool(options.get("spot_light", false)) or bool(options.get("omni_light", false))
	var layer_mask := int(options.get("light_layer", WARM_LAYER if has_lights else 0))
	var override_shadow: bool = options.has("cast_shadow")
	var shadow_mode := int(options.get("cast_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_ON))
	var had := {}
	for node: Node in ([root] as Array) + root.find_children("*", "GeometryInstance3D", true, false):
		if not (node is MeshInstance3D or node is MultiMeshInstance3D): continue
		var many: MultiMesh = node.multimesh if node is MultiMeshInstance3D else null
		var mesh: Mesh = many.mesh if many else node.mesh
		if mesh == null: continue
		var kind := kind_of(node, mesh)
		if had.has(kind) and not all: continue
		had[kind] = true
		var copy := node.duplicate(0) as GeometryInstance3D
		for child in copy.get_children(): child.free()
		copy.transform = Transform3D.IDENTITY
		copy.visible = true
		copy.visibility_range_begin = 0.0
		copy.visibility_range_end = 0.0
		copy.custom_aabb = AABB(-Vector3.ONE * 5e6, Vector3.ONE * 1e7)
		if layer_mask != 0: copy.layers |= layer_mask
		if override_shadow: copy.cast_shadow = shadow_mode as GeometryInstance3D.ShadowCastingSetting
		if many:
			# There may be none of it yet.
			copy.multimesh = MultiMesh.new()
			copy.multimesh.transform_format = many.transform_format
			copy.multimesh.use_colors = many.use_colors
			copy.multimesh.use_custom_data = many.use_custom_data
			copy.multimesh.mesh = mesh
			copy.multimesh.instance_count = 1
			copy.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
		stage.add_child(copy)
	if has_lights:
		_add_warm_lights(stage, Vector3.ZERO, options, layer_mask)
	await _wait_frames(tree, options)
	if is_instance_valid(stage): stage.queue_free()


## Build a temporary warm-up stage holding one small quad per Material/Shader entry and optional isolated warm-up lights.
## Each entry in `items` may be a Material, a Shader (wrapped in ShaderMaterial), or a Dictionary
## `{"shader": Shader, "params": {name: value}}` / `{"material": Material}`.
static func build_stage(items: Array, eye: Vector3, options := {}) -> Node3D:
	var stage := Node3D.new()
	stage.top_level = true
	var basis: Basis = options.get("basis", Basis.IDENTITY)
	var dist := float(options.get("distance", 3.5))
	var ahead := eye - basis.z * dist
	stage.transform = Transform3D(Basis.IDENTITY, ahead)
	var quad := QuadMesh.new()
	quad.size = options.get("quad_size", Vector2(0.4, 0.4))
	var layer_mask := int(options.get("light_layer", WARM_LAYER))
	var shadow_mode := int(options.get("cast_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	var count := items.size()
	var step := float(options.get("spacing", 0.28))
	for i in count:
		var entry: Variant = items[i]
		var mat: Material = null
		if entry is Material:
			mat = entry
		elif entry is Shader:
			var sm := ShaderMaterial.new()
			sm.shader = entry
			mat = sm
		elif entry is Dictionary:
			if entry.get("material") is Material:
				mat = entry.material
			elif entry.get("shader") is Shader:
				var sm := ShaderMaterial.new()
				sm.shader = entry.shader
				var params: Variant = entry.get("params")
				if params is Dictionary:
					for k in params: sm.set_shader_parameter(k, params[k])
				mat = sm
		if mat == null: continue
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		if layer_mask != 0: mi.layers |= layer_mask
		mi.cast_shadow = shadow_mode as GeometryInstance3D.ShadowCastingSetting
		mi.position = basis.x * ((float(i) - float(count) * 0.5) * step)
		stage.add_child(mi)
	var has_lights := bool(options.get("spot_light", false)) or bool(options.get("omni_light", false))
	if has_lights:
		_add_warm_lights(stage, Vector3.ZERO, options, layer_mask if layer_mask != 0 else WARM_LAYER)
	return stage


## Warm a list of Materials or Shaders in front of `eye` on an isolated light layer (WARM_LAYER by default),
## then free every temporary node. Safe in headless tests and windowed builds.
static func materials(parent: Node3D, items: Array, eye: Vector3, options := {}) -> void:
	if not parent.is_inside_tree() or items.is_empty(): return
	var tree := parent.get_tree()
	var stage := build_stage(items, eye, options)
	parent.add_child(stage)
	await _wait_frames(tree, options)
	if is_instance_valid(stage): stage.queue_free()


## What shaders and their variants differ by: material, what a corner carries, one or many, and how it throws a shadow.
static func kind_of(node: GeometryInstance3D, mesh: Mesh) -> Array:
	var out := [node is MultiMeshInstance3D, node.cast_shadow, node.material_override]
	for i in mesh.get_surface_count():
		var own: Material = node.get_surface_override_material(i) if node is MeshInstance3D else null
		out.append([own if own else mesh.surface_get_material(i), mesh.surface_get_format(i) if mesh is ArrayMesh else 0])
	return out

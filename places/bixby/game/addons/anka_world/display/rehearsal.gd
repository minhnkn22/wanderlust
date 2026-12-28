extends RefCounted
## Shows things once, too small to see, behind a curtain, so that their shaders are made and their meshes are on the graphics card before anybody meets the first of them. In a browser the first
## parked car of a street took three seconds, and the first signal most of one.
##
##   Rehearsal.of(things, camera.global_position)          # one of each kind of what is drawn below a node, wherever it stands. Nobody needs to wait for it
##   Rehearsal.of(car, eye, true)                          # all of it: every mesh of a car goes to the card

const FRAMES := 3


## `root` stays as it is. Copies stand at `eye`, a place in the world, for some frames.
static func of(root: Node3D, eye: Vector3, all := false) -> void:
	if not root.is_inside_tree(): return
	var tree := root.get_tree()
	var stage := Node3D.new()
	# Beside it and not at the root, which takes no children while a scene is getting ready.
	stage.top_level = true
	root.get_parent().add_child(stage)
	assert(stage.is_inside_tree(), "Nobody can rehearse while their parent is getting ready")
	stage.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 1e-4), eye)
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
	# Not `frame_post_draw`: without a screen that never comes.
	for i in FRAMES: await tree.process_frame
	if is_instance_valid(stage): stage.queue_free()


## What shaders and their variants differ by: material, what a corner carries, one or many, and how it throws a shadow.
static func kind_of(node: GeometryInstance3D, mesh: Mesh) -> Array:
	var out := [node is MultiMeshInstance3D, node.cast_shadow, node.material_override]
	for i in mesh.get_surface_count():
		var own: Material = node.get_surface_override_material(i) if node is MeshInstance3D else null
		out.append([own if own else mesh.surface_get_material(i), mesh.surface_get_format(i) if mesh is ArrayMesh else 0])
	return out

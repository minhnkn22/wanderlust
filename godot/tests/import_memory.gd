extends SceneTree

# Run one model per process so the allocator peak belongs to this import.
func _initialize():
	var id := OS.get_cmdline_user_args()[0]
	var scenery = preload("res://scenery.gd").new()
	scenery.setup()
	var before := OS.get_static_memory_usage()
	var model = scenery.model(id)
	var peak := OS.get_static_memory_peak_usage()
	var retained := OS.get_static_memory_usage()
	var nodes = model.find_children("*", "MeshInstance3D", true, false)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for node in nodes:
		digest.update(var_to_bytes([model.get_path_to(node), node.transform, node.visible]))
		for i in node.mesh.get_surface_count():
			var finish = node.get_surface_override_material(i)
			assert(finish != null)
			digest.update(var_to_bytes([node.mesh.surface_get_material(i).resource_name,
				finish.get_class(), node.mesh.surface_get_arrays(i)]))
	print(id, " before=", before, " peak=", peak, " retained=", retained,
		" meshes=", nodes.size(), " sha256=", digest.finish().hex_encode())
	model.free()
	scenery.free()
	quit()

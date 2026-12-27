extends RefCounted
## Loads a plain block venue shell scene and derives floors, collision blocks, door blocks, and named anchors from it.
## Visual replacement: swap the shell .tscn (keeping Floors, Solids, Anchors nodes) without touching story scripts.

var venue_id := ""
var root: Node3D
## Where the place stands in the scene, and how it is turned.
var frame := Transform3D.IDENTITY
var anchors := {}
var floors := []
var blocks := {}
var doors := {}
var _door_nodes := {}


func mount(parent: Node3D, id: String, shell_path: String, at: Vector3, yaw := 0.0) -> bool:
	unmount()
	venue_id = id
	frame = Transform3D(Basis(Vector3.UP, yaw), at)
	if not ResourceLoader.exists(shell_path):
		push_error("Missing shell scene: " + shell_path)
		return false
	var packed: PackedScene = load(shell_path)
	if packed == null:
		push_error("Could not load shell scene: " + shell_path)
		return false
	root = packed.instantiate()
	root.transform = frame
	parent.add_child(root)
	_extract()
	return true


func unmount() -> void:
	if is_instance_valid(root):
		root.queue_free()
	root = null
	anchors.clear()
	floors.clear()
	blocks.clear()
	doors.clear()
	_door_nodes.clear()


func _extract() -> void:
	var anchor_group := root.get_node_or_null("Anchors")
	if anchor_group:
		for child in anchor_group.get_children():
			if child is Node3D:
				anchors[String(child.name)] = frame * child.position

	var floor_group := root.get_node_or_null("Floors")
	if floor_group:
		for child in floor_group.get_children():
			if child is MeshInstance3D and child.mesh:
				var box: AABB = child.mesh.get_aabb()
				var middle: Vector3 = frame * (child.position + box.get_center())
				var pos := middle - box.size * 0.5
				floors.append({
					"id": "%s:%s" % [venue_id, String(child.name)],
					"min_x": pos.x,
					"max_x": pos.x + box.size.x,
					"min_z": pos.z,
					"max_z": pos.z + box.size.z,
					"y": pos.y + box.size.y,
					"rotation": frame.basis.get_euler().y,
				})

	var solid_group := root.get_node_or_null("Solids")
	if solid_group:
		for child in solid_group.get_children():
			if child is MeshInstance3D and child.mesh:
				var box: AABB = child.mesh.get_aabb()
				var key := "%s:%s" % [venue_id, String(child.name)]
				var center: Vector3 = frame * (child.position + child.basis * box.get_center())
				var entry := {
					"at": center,
					"size": box.size,
					"rotation": child.rotation.y + frame.basis.get_euler().y,
					"kind": "door" if child.get_meta(&"door", false) else "wall",
				}
				blocks[key] = entry
				if child.get_meta(&"door", false):
					doors[key] = false
					_door_nodes[key] = child


func attach_to(ground) -> void:
	for f in floors:
		ground.floors.append(f)
	for key in blocks:
		if not doors.get(key, false):
			ground.blocks[key] = blocks[key]


func detach_from(ground) -> void:
	var prefix := venue_id + ":"
	ground.floors = ground.floors.filter(func(f): return not String(f.get("id", "")).begins_with(prefix))
	for key in blocks:
		ground.blocks.erase(key)


func toggle_door(ground) -> bool:
	var any_open := false
	for key in doors:
		var now_open: bool = not doors[key]
		doors[key] = now_open
		any_open = any_open or now_open
		var node: MeshInstance3D = _door_nodes.get(key)
		if is_instance_valid(node):
			node.visible = not now_open
		if now_open:
			ground.blocks.erase(key)
		else:
			ground.blocks[key] = blocks[key]
	return any_open


func set_doors_open(ground, is_open: bool) -> void:
	for key in doors:
		doors[key] = is_open
		var node: MeshInstance3D = _door_nodes.get(key)
		if is_instance_valid(node):
			node.visible = not is_open
		if is_open:
			ground.blocks.erase(key)
		else:
			ground.blocks[key] = blocks[key]


func has_door() -> bool:
	return not doors.is_empty()


func door_open() -> bool:
	for key in doors:
		if doors[key]:
			return true
	return false

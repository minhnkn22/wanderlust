extends RefCounted
## Loads a plain block venue shell scene and derives floors, collision blocks, door blocks, and named anchors from it.
## Visual replacement: swap the shell .tscn (keeping Floors, Solids, Anchors nodes) without touching story scripts.
##
## A place knows its floors, walls and anchors from the moment it is mounted, and is drawn only while somebody is within `reach`: `near(eye)`
## every frame sees to that. `outside` is a script for what stands round it in the same frame, with ground of its own in a hole of the town:
## `square()` (a Rect2 in the town's directions, counted from the place's zero), `height(x, z)` in the place's frame, `attach_to(ground)`,
## `detach_from(ground)`.

## A house with rooms over rooms gives its floors and solids `storey`, [low, high] in its own metres: each counts only for feet between
## the two. The engine's walking ground knows that from the copy that says STOREYS. With an older one only the ground storey is taken.
const Ground := preload("res://addons/anka_world/walking/ground.gd")

var venue_id := ""
var root: Node3D
## Where the place stands in the scene, and how it is turned.
var frame := Transform3D.IDENTITY
var anchors := {}
var turns := {}
var floors := []
var blocks := {}
## The walls over doors and whatever else hangs above a head: nobody runs into them, and the eye behind somebody stays out of them.
var overheads := {}
var doors := {}
var _door_nodes := {}
var _door_anchors := {}
## Metres from which on the place is drawn. It goes again a fifth farther out.
var reach := INF
var outside: Node3D
var _outside := ""
var _shell_path := ""
var _parent: Node3D
var _packed: PackedScene
var _ground
# 0: idle/away (no scene held), 1: root added waiting to mount outside, 2: drawn, 3: _packed loaded waiting to instantiate root.
var _stage := 0
signal came


func mount(parent: Node3D, id: String, shell_path: String, at: Vector3, yaw := 0.0, outside_path := "") -> bool:
	unmount()
	venue_id = id
	frame = Transform3D(Basis(Vector3.UP, yaw), at)
	if not ResourceLoader.exists(shell_path):
		push_error("Missing shell scene: " + shell_path)
		return false
	_packed = load(shell_path)
	if _packed == null:
		push_error("Could not load shell scene: " + shell_path)
		return false
	_shell_path = shell_path
	_parent = parent
	_outside = outside_path
	_ready_root()
	_extract()
	return true


func _ready_root() -> void:
	if _packed == null and not _shell_path.is_empty():
		_packed = load(_shell_path)
	if _packed == null:
		return
	root = _packed.instantiate()
	root.transform = frame
	for key in doors:
		var node := root.get_node_or_null("Solids/" + String(key).get_slice(":", 1))
		if node: _door_nodes[key] = node


func drawn() -> bool:
	return is_instance_valid(root) and root.is_inside_tree()


## Draws the place when somebody comes near, and lets it go when they are far. True when a node was just added.
## When `gently` is true, spreads loading the scene, adding `root`, and adding `outside` across separate frames.
func near(eye: Vector3, gently := false) -> bool:
	var away := Vector2(eye.x - frame.origin.x, eye.z - frame.origin.z).length()
	if away < reach:
		if not drawn():
			if _packed == null and not _shell_path.is_empty():
				_packed = load(_shell_path)
				if gently:
					_stage = 3
					return false
			if not is_instance_valid(root):
				_ready_root()
				if not is_instance_valid(root): return false
			_parent.add_child(root)
			for key in doors:
				var dn: Node3D = _door_nodes.get(key)
				if is_instance_valid(dn): dn.visible = not doors[key]
			if _outside.is_empty():
				_stage = 2
				came.emit()
				return true
			_stage = 1
			if gently: return true
		if _stage == 1:
			outside = load(_outside).new()
			outside.transform = frame
			_parent.add_child(outside)
			if _ground: _settle()
			_stage = 2
			came.emit()
			return true
		return false
	if drawn() and away > reach * 1.2:
		_leave()
		_stage = 0
	elif not drawn() and (is_instance_valid(root) or _packed != null):
		_leave()
		_stage = 0
	return false


func _leave() -> void:
	if is_instance_valid(root):
		# At once and whole: its plants grow on other threads and ask a ground that is given back next,
		# and what stands without a tree until the end of the frame asks for its place.
		root.free()
	root = null
	_door_nodes.clear()
	if is_instance_valid(outside):
		if _ground: _lift()
		outside.queue_free()
	outside = null
	_packed = null


# Its ground lies in a hole of the town.
func _settle() -> void:
	outside.attach_to(_ground)
	var back := frame.affine_inverse()
	var here := outside
	# Capturing the shell itself would keep its ground and packed scene alive after shutdown.
	var up := frame.origin.y
	var at: Rect2 = here.square()
	at.position += Vector2(frame.origin.x, frame.origin.z)
	_ground.places.append({"id": venue_id, "at": at, "height": func(x: float, z: float) -> float:
		var p := back * Vector3(x, 0, z)
		return here.height(p.x, p.z) + up})


func _lift() -> void:
	outside.detach_from(_ground)
	_ground.places = _ground.places.filter(func(one): return one.get("id", "") != venue_id)


func unmount() -> void:
	_leave()
	_shell_path = ""
	_ground = null
	_stage = 0
	anchors.clear()
	turns.clear()
	floors.clear()
	blocks.clear()
	overheads.clear()
	doors.clear()
	_door_nodes.clear()
	_door_anchors.clear()


func _extract() -> void:
	var anchor_group := root.get_node_or_null("Anchors")
	if anchor_group:
		for child in anchor_group.get_children():
			if child is Node3D:
				anchors[String(child.name)] = frame * child.position
				turns[String(child.name)] = (frame.basis * child.basis).get_euler().y

	var floor_group := root.get_node_or_null("Floors")
	if floor_group:
		for child in floor_group.get_children():
			if child is MeshInstance3D and child.mesh:
				var box: AABB = child.mesh.get_aabb()
				var middle: Vector3 = frame * (child.position + box.get_center())
				var pos := middle - box.size * 0.5
				var storey = child.get_meta(&"storey", [])
				if storey and not _storeys() and storey[0] > 1.5: continue
				floors.append({
					"id": "%s:%s" % [venue_id, String(child.name)],
					"min_x": pos.x,
					"max_x": pos.x + box.size.x,
					"min_z": pos.z,
					"max_z": pos.z + box.size.z,
					"y": pos.y + box.size.y,
					"rotation": frame.basis.get_euler().y,
				})
				if storey and _storeys():
					floors[-1]["low"] = frame.origin.y + storey[0]
					floors[-1]["high"] = frame.origin.y + storey[1]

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
				var storey = child.get_meta(&"storey", [])
				if storey and not _storeys() and storey[0] > 1.5: continue
				if storey and _storeys():
					entry["low"] = frame.origin.y + storey[0]
					entry["high"] = frame.origin.y + storey[1]
				blocks[key] = entry
				if child.get_meta(&"door", false):
					doors[key] = false
					_door_nodes[key] = child
					var aname := str(child.get_meta(&"anchor", ""))
					if aname != "" and anchors.has(aname):
						_door_anchors[key] = anchors[aname]
					elif doors.size() == 1 and anchors.has("door"):
						_door_anchors[key] = anchors["door"]
					else:
						_door_anchors[key] = center


	var over_group := root.get_node_or_null("Overheads")
	if over_group:
		for child in over_group.get_children():
			if child is MeshInstance3D and child.mesh:
				var box: AABB = child.mesh.get_aabb()
				overheads["%s:%s" % [venue_id, String(child.name)]] = {
					"at": frame * (child.position + child.basis * box.get_center()),
					"size": box.size,
					"rotation": child.rotation.y + frame.basis.get_euler().y,
				}


func _storeys() -> bool:
	var script: Script = Ground
	return script.get_script_constant_map().has("STOREYS")


func attach_to(ground) -> void:
	_ground = ground
	if outside: _settle()
	for f in floors:
		ground.floors.append(f)
	for key in blocks:
		if not doors.get(key, false):
			ground.blocks[key] = blocks[key]
	ground.overheads.merge(overheads, true)


func detach_from(ground) -> void:
	if outside: _lift()
	_ground = null
	var prefix := venue_id + ":"
	ground.floors = ground.floors.filter(func(f): return not String(f.get("id", "")).begins_with(prefix))
	for key in blocks:
		ground.blocks.erase(key)
	for key in overheads: ground.overheads.erase(key)


func toggle_door(ground, target_key := "") -> bool:
	var keys: Array = [target_key] if target_key != "" and doors.has(target_key) else doors.keys()
	var any_open := false
	for key in keys:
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


func set_doors_open(ground, is_open: bool, target_key := "") -> void:
	var keys: Array = [target_key] if target_key != "" and doors.has(target_key) else doors.keys()
	for key in keys:
		doors[key] = is_open
		var node: MeshInstance3D = _door_nodes.get(key)
		if is_instance_valid(node):
			node.visible = not is_open
		if is_open:
			ground.blocks.erase(key)
		else:
			ground.blocks[key] = blocks[key]


## Which way an anchor looks, about Y: a car in a bay stands with its front along -Z of it.
func turn(anchor: String) -> float:
	return turns.get(anchor, frame.basis.get_euler().y)


func has_door() -> bool:
	return not doors.is_empty()


func door_positions() -> Dictionary:
	return _door_anchors


func door_open(target_key := "") -> bool:
	if target_key != "":
		return bool(doors.get(target_key, false))
	var primary := venue_id + ":Door"
	if doors.has(primary):
		return bool(doors[primary])
	for key in doors:
		if doors[key]:
			return true
	return false

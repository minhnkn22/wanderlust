extends Node3D
## Weak night light that reaches only marked faces and never walls or streets.
## Off until a game switches `enabled = true` and marks its cast with `mark()`.
##
## Two modes share the same isolated render layer (`DEFAULT_LAYER := 1 << 21`):
##
## 1. Close portrait light (default, `wide = false`): one weak short-throw light
##    beside a single speaker face (`throw_range = 3.2 m`):
##      face_light.enabled = true
##      face_light.mark(speaker)
##      face_light.update(view.transform, speaker.eyes(), darkness, dt)
##
## 2. Wide street & crowd light (`wide = true` / `use_street()`): warm key + cool rim
##    reaching 60 m over skeletons and crowds, adjusting smoothly to nearby street lamps
##    (`unlit` in [0, 1], e.g. from `roadside/lamps.gd` `unlit_share()`):
##      face_light.use_street([crowd_node])
##      face_light.enabled = true
##      face_light.update_street(camera.global_transform, night, lamps.unlit_share(eye), dt, not in_scene)
##
## A scene lighting its own faces passes `active = false` (or sets `enabled = false`).

const DEFAULT_LAYER := 1 << 21

## Off by default until a game asks for it.
var enabled := false
## Light cull mask shared with marked face/person meshes.
var layer := DEFAULT_LAYER:
	set(value):
		layer = value
		if lamp: lamp.light_cull_mask = layer
		if rim: rim.light_cull_mask = layer
## Maximum light energy in full darkness (close mode).
var max_energy := 0.48
## Metres that the key (and rim) light can reach.
var throw_range := 3.2:
	set(value):
		throw_range = maxf(0.5, value)
		if lamp: lamp.omni_range = throw_range
		if rim: rim.omni_range = throw_range
## Omni distance attenuation (1.15 close mode; 0.55 wide street mode).
var attenuation := 1.15:
	set(value):
		attenuation = maxf(0.05, value)
		if lamp: lamp.omni_attenuation = attenuation
		if rim: rim.omni_attenuation = attenuation
## Darkness threshold where the light begins and reaches full strength.
var dark_start := 0.1
var dark_full := 0.7
## Fade speed in 1/s so the light eases on and off without popping.
var fade_rate := 4.0
## Placement offsets from the face toward camera back, right, and up (metres, close mode).
var offset_back := 1.15
var offset_side := 0.48
var offset_up := 0.28

## Wide camera-relative street/crowd mode (false = close single-face mode).
var wide := false
## Enable cool back-rim light beside the warm key light (off by default).
var rim_enabled := false
## Rim light energy relative to key energy.
var rim_ratio := 0.5
## Key light energy on a well-lit street (`unlit = 0`) vs a dark unlit street (`unlit = 1`) in wide mode.
var lit_energy := 0.3
var dark_energy := 0.5
## Camera-local offsets for the warm key and cool rim in wide mode (metres).
var key_offset := Vector3(1.6, 1.1, 0.3)
var rim_offset := Vector3(-7.0, 3.5, -12.0)
## Key and rim tints used by `use_street()`.
var key_color := Color("ffe9d6")
var rim_color := Color("b9cbe8")
## Maximum ancestor hops when auto-watching for `Skeleton3D` or registered crowd roots.
var watch_depth := 4

var lamp := OmniLight3D.new()
var rim := OmniLight3D.new()
var _energy := 0.0
var _watching := false
var _crowds: Array[WeakRef] = []


func _init(light_layer := DEFAULT_LAYER) -> void:
	layer = light_layer
	lamp.light_cull_mask = layer
	lamp.light_color = Color(1.0, 0.85, 0.72)
	lamp.omni_range = throw_range
	lamp.omni_attenuation = attenuation
	lamp.light_specular = 0.12
	lamp.light_indirect_energy = 0.0
	lamp.light_volumetric_fog_energy = 0.0
	lamp.shadow_enabled = false
	lamp.top_level = true
	lamp.light_energy = 0.0
	lamp.visible = false
	add_child(lamp)
	rim.light_cull_mask = layer
	rim.light_color = rim_color
	rim.omni_range = throw_range
	rim.omni_attenuation = attenuation
	rim.light_specular = 0.175
	rim.light_indirect_energy = 0.0
	rim.light_volumetric_fog_energy = 0.0
	rim.shadow_enabled = false
	rim.top_level = true
	rim.light_energy = 0.0
	rim.visible = false
	add_child(rim)


func _exit_tree() -> void:
	# A temporary exit disconnects the tree signal but keeps the request for re-entry.
	_disconnect_tree()


## Configure wide 60 m warm-key + cool-rim night street/crowd mode beside the present close light.
## Pass any crowd parent nodes (e.g. MultiMesh/walker crowd roots) in `crowds`.
func use_street(crowds: Array = [], auto_watch := true) -> void:
	wide = true
	rim_enabled = true
	throw_range = 60.0
	attenuation = 0.55
	lamp.light_color = key_color
	lamp.light_specular = 0.25
	rim.light_color = rim_color
	rim.light_specular = 0.175
	for node in crowds:
		if node is Node:
			add_crowd(node)
	if auto_watch:
		start_watching()


## Register a crowd parent node so its existing and newly added `GeometryInstance3D` meshes receive this light.
func add_crowd(node: Node) -> void:
	if node == null:
		return
	remove_crowd(node)
	_crowds.append(weakref(node))
	mark(node, true)


## Unregister a crowd parent node (optionally removing its light layer).
func remove_crowd(node: Node, unmark := false) -> void:
	if node == null:
		return
	_crowds = _crowds.filter(func(ref): var r = ref.get_ref(); return r != null and r != node)
	if unmark:
		mark(node, false)


## Automatically mark existing and newly spawned meshes under any `Skeleton3D` or registered crowd root.
func start_watching() -> void:
	if not is_inside_tree():
		_watching = true
		return
	var tree := get_tree()
	if tree != null and not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)
	_watching = true
	if tree != null and tree.root != null:
		for node in tree.root.find_children("*", "GeometryInstance3D", true, false):
			_on_node_added(node)


## Stop watching the scene tree for new people/crowd meshes.
func stop_watching() -> void:
	_watching = false
	_disconnect_tree()


func _disconnect_tree() -> void:
	if is_inside_tree():
		var tree := get_tree()
		if tree != null and tree.node_added.is_connected(_on_node_added):
			tree.node_added.disconnect(_on_node_added)


func _enter_tree() -> void:
	if _watching:
		start_watching()


func _is_crowd(node: Node) -> bool:
	for ref in _crowds:
		if ref.get_ref() == node:
			return true
	return false


func _on_node_added(node: Node) -> void:
	if not node is GeometryInstance3D:
		return
	var up := node.get_parent()
	for _i in watch_depth:
		if up == null:
			return
		if up is Skeleton3D or _is_crowd(up):
			(node as GeometryInstance3D).layers |= layer
			return
		up = up.get_parent()


## Adds or removes this light's layer on `node` and any `GeometryInstance3D` descendants.
func mark(node: Node, on := true) -> void:
	if node == null: return
	if node is GeometryInstance3D:
		if on: node.layers |= layer
		else: node.layers &= ~layer
	for child in node.get_children():
		mark(child, on)


## Updates wide 60 m warm-key + cool-rim placement and energy from `camera_xform`,
## `night` in [0, 1], `unlit` in [0, 1] (0 near street lamps, 1 in the dark),
## frame step `dt` (0 for immediate snap), and `active` (false when a scene lights its own faces).
func update_street(camera_xform: Transform3D, night: float, unlit := 1.0, dt := 0.0, active := true) -> void:
	var want := 0.0
	if enabled and active and night > 0.0:
		want = lerpf(lit_energy, dark_energy, clampf(unlit, 0.0, 1.0)) * clampf(night, 0.0, 1.0)
	if dt > 0.0:
		_energy = lerpf(_energy, want, 1.0 - exp(-fade_rate * dt))
		if absf(_energy - want) < 0.0005: _energy = want
	else:
		_energy = want
	if _energy <= 0.001:
		_energy = 0.0
		lamp.light_energy = 0.0
		rim.light_energy = 0.0
		if lamp.visible: lamp.visible = false
		if rim.visible: rim.visible = false
		return
	var key_pos := camera_xform * key_offset
	if is_inside_tree(): lamp.global_position = key_pos
	else: lamp.position = key_pos
	lamp.light_energy = _energy
	if not lamp.visible: lamp.visible = true
	if rim_enabled:
		var rim_pos := camera_xform * rim_offset
		if is_inside_tree(): rim.global_position = rim_pos
		else: rim.position = rim_pos
		rim.light_energy = _energy * rim_ratio
		if not rim.visible: rim.visible = true
	elif rim.visible:
		rim.light_energy = 0.0
		rim.visible = false


## Updates light placement and energy for `face` (world eye/face point) given
## `camera_xform`, `darkness` in [0, 1], frame step `dt`, `active` (set false
## while a staged scene supplies its own portrait rig), and optional `unlit` in [0, 1]
## (used when `wide = true`).
func update(camera_xform: Transform3D, face: Vector3, darkness: float, dt: float, active := true, unlit := 1.0) -> void:
	if wide:
		var night := smoothstep(dark_start, maxf(dark_start + 0.01, dark_full), clampf(darkness, 0.0, 1.0)) if darkness > dark_start * 0.5 else 0.0
		update_street(camera_xform, night, unlit, dt, active)
		return
	var want := 0.0
	if enabled and active and face.is_finite() and darkness > dark_start * 0.5:
		want = max_energy * smoothstep(dark_start, maxf(dark_start + 0.01, dark_full), clampf(darkness, 0.0, 1.0))
	if dt > 0.0:
		_energy = lerpf(_energy, want, 1.0 - exp(-fade_rate * dt))
		if absf(_energy - want) < 0.0005: _energy = want
	elif not enabled or not active:
		_energy = 0.0
	if _energy <= 0.001:
		_energy = 0.0
		lamp.light_energy = 0.0
		rim.light_energy = 0.0
		if lamp.visible: lamp.visible = false
		if rim.visible: rim.visible = false
		return
	var back := camera_xform.basis.z
	back.y = 0.0
	back = back.normalized() if back.length_squared() > 0.0025 else Vector3.BACK
	var right := back.cross(Vector3.UP)
	var pos := face + back * offset_back + right * offset_side + Vector3.UP * offset_up
	if is_inside_tree(): lamp.global_position = pos
	else: lamp.position = pos
	lamp.light_energy = _energy
	if not lamp.visible: lamp.visible = true
	if rim_enabled:
		var rpos := face - back * offset_back * 1.4 - right * offset_side * 1.5 + Vector3.UP * (offset_up + 0.4)
		if is_inside_tree(): rim.global_position = rpos
		else: rim.position = rpos
		rim.light_energy = _energy * rim_ratio
		if not rim.visible: rim.visible = true
	elif rim.visible:
		rim.light_energy = 0.0
		rim.visible = false


## Immediately switches the light off without waiting to fade.
func reset() -> void:
	_energy = 0.0
	lamp.light_energy = 0.0
	lamp.visible = false
	rim.light_energy = 0.0
	rim.visible = false

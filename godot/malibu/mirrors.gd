extends RefCounted
# src/mirrors.js applies this offset in radians after the lens's local yaw.
const DIP := 0.215
var views := []
var index := 0
var dip := 0.0
var in_cabin := false


func add(viewport: SubViewport, camera: Camera3D, lens: Dictionary, glass: ShaderMaterial = null):
	var angles := Vector3(deg_to_rad(lens.tilt), PI + deg_to_rad(lens.yaw), 0)
	var mount := Transform3D(Basis.from_euler(angles), preload("road.gd").vector(lens.center))
	# The glass toes inward independently of the rear camera's yaw.
	views.append({
		"glass": glass,
		"viewport": viewport, "camera": camera, "mount": mount, "side": lens.toe != 0,
		"across": Vector3.RIGHT.rotated(Vector3.UP, lens.toe) * (lens.span[0] * 0.5),
		"up": Vector3.UP * (lens.span[1] * 0.5), "dirty": true,
	})


# A pane with the picture's own coordinates on it, across as a mirror has it.
static func charted(mesh: Mesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var box := mesh.get_aabb()
	var uv := PackedVector2Array()
	for p in points: uv.append(Vector2((box.end.x - p.x) / box.size.x, (p.y - box.position.y) / box.size.y))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func intersects(view: Dictionary, car: Transform3D, planes: Array[Plane]) -> bool:
	var center: Vector3 = car * view.mount.origin
	var across: Vector3 = car.basis * view.across
	var up: Vector3 = car.basis * view.up
	# Camera planes face out. Reject only when all four corners lie outside
	# the same plane, even if the lens center has already left the frame.
	for plane in planes:
		var extent := absf(plane.normal.dot(across)) + absf(plane.normal.dot(up))
		if plane.distance_to(center) > extent:
			return false
	return true


func refresh(view: Dictionary, car: Transform3D, daylight: float):
	var mount: Transform3D = view.mount
	if view.side:
		mount = mount.rotated_local(Vector3.RIGHT, -dip)
	view.camera.global_transform = car * mount
	# Keep the correction paired with the light at the last lens refresh.
	if view.glass:
		view.glass.set_shader_parameter("night", 1.0 - daylight)
	view.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.dirty = false


func update(game, visible: bool, dt: float, cut: bool, capture: bool, daylight := 1.0):
	var reset := cut or not in_cabin
	if visible != in_cabin:
		# From the street a mirror shows the street, like the rest of the car.
		for view in views:
			if view.has("pane"): view.pane.material_override = view.glass if visible else view.plain
	in_cabin = visible
	if not visible or views.is_empty():
		return
	var target := DIP if game.gear == "R" and game.mirror_dip else 0.0
	dip = target if reset else lerpf(dip, target, 1.0 - exp(-8.0 * dt))
	var car: Transform3D = game.car.global_transform
	if capture or reset:
		for view in views:
			refresh(view, car, daylight)
	else:
		# Preserve the stagger. A returning pane can take this frame's slot,
		# including a slot that would otherwise be skipped.
		var planes: Array[Plane] = game.camera.get_frustum()
		var selected := -1
		for offset in views.size():
			var i := (index + offset) % views.size()
			var view = views[i]
			if not intersects(view, car, planes):
				view.dirty = true
			elif view.dirty and (selected < 0 or not views[selected].dirty):
				selected = i
			elif offset == 0:
				selected = i
		if selected >= 0:
			refresh(views[selected], car, daylight)
	index = (index + 1) % views.size()

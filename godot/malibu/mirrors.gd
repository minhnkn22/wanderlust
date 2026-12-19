extends RefCounted
# src/mirrors.js applies this offset in radians after the lens's local yaw.
const DIP := 0.215
var views := []
var index := 0
var dip := 0.0
var in_cabin := false


func add(viewport: SubViewport, camera: Camera3D, lens: Dictionary):
	var angles := Vector3(deg_to_rad(lens.tilt), PI + deg_to_rad(lens.yaw), 0)
	var mount := Transform3D(Basis.from_euler(angles), preload("road.gd").vector(lens.center))
	# The two door glasses toe inward. The center glass is straight.
	views.append({"viewport": viewport, "camera": camera, "mount": mount, "side": lens.toe != 0})


func update(game, visible: bool, dt: float, cut: bool, capture: bool):
	var reset := cut or not in_cabin
	in_cabin = visible
	if not visible or views.is_empty():
		return
	var target := DIP if game.gear == "R" and game.mirror_dip else 0.0
	dip = target if reset else lerpf(dip, target, 1.0 - exp(-8.0 * dt))
	# Clear stale views on cuts. During play keep one scheduled slot per frame,
	# including while the mirrors move. Fixed captures request every lens.
	for i in views.size():
		var view = views[i]
		var mount: Transform3D = view.mount
		if not capture and not reset:
			if i != index or not game.camera.is_position_in_frustum(game.car.to_global(mount.origin)):
				continue
		if view.side:
			mount = mount.rotated_local(Vector3.RIGHT, -dip)
		view.camera.global_transform = game.car.global_transform * mount
		view.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	index = (index + 1) % views.size()

extends TextureRect
# A nested viewport renders before the dashboard samples it. Only the first
# in-seat reverse selection allocates this target. Keep the cockpit on layer 2.
const INTERVAL := 0.055
var feed := SubViewport.new()
var lens := Camera3D.new()
var mount: Transform3D
var wheelbase: float
var elapsed := 0.0


func setup(world: World3D, optics: Dictionary):
	position = Vector2(275, 70)
	size = Vector2(489, 326)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	feed.size = Vector2i(480, 320)
	feed.world_3d = world
	feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(feed)
	lens.cull_mask = 1 | (1 << 9)
	lens.fov = optics.fov
	lens.near = 0.12
	lens.far = 1100
	feed.add_child(lens)
	texture = feed.get_texture()
	var center := preload("road.gd").vector(optics.center)
	mount = Transform3D(Basis.from_euler(Vector3(optics.tilt, PI, 0)), center)
	wheelbase = optics.wheelbase
	var guide := ShaderMaterial.new()
	guide.shader = preload("parking.gdshader")
	guide.set_shader_parameter("optics", Vector4(
		tan(deg_to_rad(lens.fov) / 2), sin(-optics.tilt), cos(-optics.tilt), center.y
	))
	material = guide


func refresh(car: Transform3D, angle: float, hour: float, dt: float, cut: bool) -> bool:
	elapsed += dt
	if visible and not cut and elapsed < INTERVAL:
		return false
	visible = true
	elapsed = 0
	lens.global_transform = car * mount
	material.set_shader_parameter("curvature", tan(angle) / wheelbase)
	# Fade with the native traffic lights' solar elevation proxy (main.gd).
	material.set_shader_parameter("night", 1.0 - smoothstep(0.0, 0.22, sin((hour - 6.0) * PI / 12.0)))
	feed.render_target_update_mode = SubViewport.UPDATE_ONCE
	return true

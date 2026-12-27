extends TextureRect
## The picture of the camera over a car's number plate, for its screen: mirrored, a little brighter by night, and with lines at one, two and three metres
## and along the way that the wheels will take. Child of whatever draws the screen. Nothing is drawn or kept in memory before the first `setup`.
const INTERVAL := 0.055   # seconds between two pictures. A real one is no faster
var feed := SubViewport.new()
var lens := Camera3D.new()
var mount: Transform3D
var wheelbase := 2.8
var _since := 0.0


## `optics`: "center" of the lens in the car (metres, +Z is behind), "tilt" in radians (below 0 looks down), "fov" in degrees from top to bottom, "wheelbase".
## May have "way", half the breadth between the lines, and "behind", from the rear axle to the lens. `place` is where on the screen it goes, `layers` what it sees:
## leave out the cabin and whatever only mirrors show.
func setup(world: World3D, optics: Dictionary, place := Rect2(0, 0, 480, 320), layers := 1) -> void:
	position = place.position
	size = place.size
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	feed.size = Vector2i(roundi(320.0 * place.size.x / place.size.y), 320)
	feed.world_3d = world
	feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not feed.get_parent(): add_child(feed)
	lens.cull_mask = layers
	lens.fov = optics.fov
	lens.near = 0.12
	lens.far = 1100
	if not lens.get_parent(): feed.add_child(lens)
	texture = feed.get_texture()
	var at := Vector3(optics.center[0], optics.center[1], optics.center[2])
	mount = Transform3D(Basis.from_euler(Vector3(optics.tilt, PI, 0)), at)
	wheelbase = optics.wheelbase
	var guide := ShaderMaterial.new()
	guide.shader = preload("rear_camera.gdshader")
	guide.set_shader_parameter("optics", Vector4(tan(deg_to_rad(lens.fov) / 2), sin(-optics.tilt), cos(-optics.tilt), at.y))
	guide.set_shader_parameter("way", Vector3(optics.get("way", 0.99), optics.get("behind", 0.8), float(feed.size.x) / feed.size.y))
	material = guide


## Each frame in reverse; hide() it otherwise. `angle` is that of the front wheels, `night` 0 to 1. True when there is a new picture, which is when the screen has to be drawn again.
func refresh(car: Transform3D, angle: float, night: float, dt: float, cut := false) -> bool:
	_since += dt
	if visible and not cut and _since < INTERVAL: return false
	visible = true
	_since = 0.0
	lens.global_transform = car * mount
	material.set_shader_parameter("curvature", tan(angle) / wheelbase)
	material.set_shader_parameter("night", night)
	feed.render_target_update_mode = SubViewport.UPDATE_ONCE
	return true

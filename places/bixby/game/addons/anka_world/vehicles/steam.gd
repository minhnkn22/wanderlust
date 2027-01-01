extends CPUParticles3D
## An estimated, deliberately exaggerated vent of white vapour. One soft
## billboard per puff, rising in world space even when the car rolls.
const Cooling := preload("cooling.gd")


static func strength(loop: Cooling) -> float:
	if loop.failed == "blunt": return 1.0
	var hot := smoothstep(loop.normal + 13.0, loop.normal + 42.0, loop.temperature)
	return maxf(sqrt(loop.puncture) if loop.coolant > 0 else 0.0, hot)


func _init() -> void:
	emitting = false
	amount = 36
	lifetime = 1.6
	local_coords = false
	direction = Vector3.UP
	spread = 24
	gravity = Vector3.UP * 0.45
	initial_velocity_min = 0.65
	initial_velocity_max = 1.35
	scale_amount_min = 0.55
	scale_amount_max = 1.0
	scale_amount_curve = Curve.new()
	scale_amount_curve.add_point(Vector2(0, 0.18))
	scale_amount_curve.add_point(Vector2(1, 1))
	color_ramp = Gradient.new()
	color_ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var puff := GradientTexture2D.new()
	puff.width = 32
	puff.height = 32
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1, 0.5)
	puff.gradient = color_ramp
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = puff
	mesh = QuadMesh.new()
	mesh.material = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func vent(loop: Cooling, at: Transform3D) -> void:
	global_position = at * loop.source
	var flow := strength(loop)
	color = Color(1, 1, 1, 0.58 * flow)
	emitting = flow > 0

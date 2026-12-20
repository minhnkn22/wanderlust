extends Node3D

# The automatic low beam and instrument bounce from src/environment.js.
# Convert Three's Lambert intensity to the native renderer's energy scale.
const LOW_BEAM := 506.0 / PI
const RAIN_BOOST := 128.0 / PI
const DRIVER_MASK := 1 << 2
const INSTRUMENT_TINT := Color("ffd6bb")
var beam := SpotLight3D.new()
var bounce := OmniLight3D.new()
var driver_bounce := OmniLight3D.new()
var cabin_materials: Array[ShaderMaterial] = []
var sun: DirectionalLight3D


# src/illumination.js lampPattern, expressed in projector texture coordinates.
static func pattern() -> Image:
	var image := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for j in 256:
		var y := j / 128.0 - 1.0
		for i in 256:
			var x := i / 128.0 - 1.0
			var cut := smoothstep(-0.033, 0.052, y + 0.058 + 0.05 * x)
			var power := (0.045 + 0.955 * cut) * (0.47 + 0.53 * exp(-4*x*x - 7*y*y))
			var value := sqrt(power)
			image.set_pixel(i, j, Color(value, value, value))
	image.generate_mipmaps()
	return image


func _ready():
	add_child(beam)
	beam.position = Vector3(0, 0.87, -2.36)
	beam.rotation.x = atan2(0.21 - 0.87, 26.0 - 2.36)
	beam.spot_angle = rad_to_deg(0.59)
	beam.spot_range = 84.0
	beam.spot_attenuation = 1.24
	beam.spot_angle_attenuation = 2.0
	beam.light_color = Color("fff6e6")
	beam.light_projector = ImageTexture.create_from_image(pattern())
	beam.shadow_enabled = true
	beam.visible = false
	add_child(bounce)
	bounce.position = Vector3(0, 1.28, 0)
	bounce.light_specular = 0.3
	bounce.omni_range = 3.2
	bounce.omni_attenuation = 1.0
	bounce.visible = false
	# The browser's point light reaches the driver too. Keep its original
	# falloff separate from the stronger upholstery fill.
	add_child(driver_bounce)
	driver_bounce.position = bounce.position
	driver_bounce.light_cull_mask = DRIVER_MASK
	driver_bounce.light_color = INSTRUMENT_TINT
	driver_bounce.light_specular = bounce.light_specular
	driver_bounce.omni_range = bounce.omni_range
	driver_bounce.omni_attenuation = 1.6
	driver_bounce.visible = false


func update(driving: bool, cockpit: bool, daylight: float, rain: float, aperture := 0.0):
	if driving and cockpit and sun:
		var d := global_basis.inverse() * sun.global_basis.z
		var direct := clampf(sun.light_energy / 2.5, 0., 1.) if sun.visible else 0.
		var direction := Vector4(d.x, d.y, d.z, direct)
		for mat in cabin_materials:
			mat.set_shader_parameter("day", daylight)
			mat.set_shader_parameter("sun", direction)
			mat.set_shader_parameter("aperture", aperture)
	var night := 1.0 - daylight
	var power := LOW_BEAM * night + RAIN_BOOST * rain
	beam.visible = driving and power > 0.001
	bounce.visible = driving and (cockpit or night > 0.001)
	driver_bounce.visible = driving and cockpit and night > 0.0
	if driver_bounce.visible:
		driver_bounce.light_energy = 0.285 * night / PI
	if beam.visible: beam.light_energy = power
	if bounce.visible:
		# Keep the upholstery fill off the road and the driver's skin.
		bounce.light_cull_mask = 2 if cockpit else 1
		bounce.light_color = INSTRUMENT_TINT.lerp(Color("d2e2ff"), daylight)
		bounce.light_energy = lerpf(0.5, 0.12, daylight) if cockpit else 1.4 * night / PI


# Run after the exterior sill copy and blade binding. Moving parts have
# their own transforms and shader inputs, so keep their original materials.
func setup_cabin(cabin: Node3D, source: DirectionalLight3D, motion: Dictionary, blades: Array):
	sun = source
	var moving := {}
	for group in motion.values():
		for part in group: moving[part] = true
	for blade in blades: moving[blade.node] = true
	var cache := {}
	var shader := load("res://interior.gdshader") as Shader
	for part in cabin.find_children("*", "MeshInstance3D", true, false):
		if moving.has(part) or part.material_override: continue
		for i in part.mesh.get_surface_count():
			var mat := part.get_active_material(i) as StandardMaterial3D
			if not mat or mat.transparency or mat.emission_enabled: continue
			if mat.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL: continue
			if not cache.has(mat):
				var trim := ShaderMaterial.new()
				trim.shader = shader
				trim.set_shader_parameter("tint", mat.albedo_color)
				trim.set_shader_parameter("base_map", mat.albedo_texture)
				trim.set_shader_parameter("painted", mat.vertex_color_use_as_albedo)
				trim.set_shader_parameter("textured", mat.albedo_texture != null)
				trim.set_shader_parameter("metal", mat.metallic)
				trim.set_shader_parameter("rough", mat.roughness)
				trim.set_shader_parameter("rough_map", mat.roughness_texture)
				trim.set_shader_parameter("normal_map", mat.normal_texture)
				trim.set_shader_parameter("relief", mat.normal_scale if mat.normal_enabled else 0.)
				cache[mat] = trim
				cabin_materials.append(trim)
			part.set_surface_override_material(i, cache[mat])

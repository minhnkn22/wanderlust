extends Node3D

# The automatic low beam and instrument bounce from src/environment.js.
# Convert Three's Lambert intensity to the native renderer's energy scale.
const LOW_BEAM := 506.0 / PI
const RAIN_BOOST := 128.0 / PI
var beam := SpotLight3D.new()
var bounce := OmniLight3D.new()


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
	bounce.light_color = Color("ffaf62")
	bounce.omni_range = 19.0
	bounce.omni_attenuation = 1.6
	bounce.visible = false


func update(driving: bool, cockpit: bool, daylight: float, rain: float):
	var night := 1.0 - daylight
	var power := LOW_BEAM * night + RAIN_BOOST * rain
	beam.visible = driving and power > 0.001
	bounce.visible = driving and night > 0.001
	if beam.visible: beam.light_energy = power
	if bounce.visible: bounce.light_energy = (0.285 if cockpit else 1.4) * night / PI

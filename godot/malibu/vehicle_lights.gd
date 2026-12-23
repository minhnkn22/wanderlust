extends Node3D

# The automatic low beam and instrument bounce from src/environment.js.
# Convert Three's Lambert intensity to the native renderer's energy scale.
const LOW_BEAM := 506.0 / PI
const RAIN_BOOST := 32.0 / PI
const Surroundings := preload("res://addons/anka_world/vehicles/surroundings.gd")
const DRIVER_MASK := 1 << 2
const INSTRUMENT_TINT := Color("ffd6bb")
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
	beam.position = Vector3(0, 0.62, -2.42)
	beam.rotation.x = atan2(0.21 - 0.62, 26.0 - 2.42)
	beam.spot_angle = rad_to_deg(0.59)
	beam.spot_range = 84.0
	beam.spot_attenuation = 1.24
	beam.spot_angle_attenuation = 2.0
	beam.light_color = Color("f4f8ff")
	beam.light_projector = ImageTexture.create_from_image(pattern())
	beam.shadow_enabled = true
	beam.visible = false
	add_child(bounce)
	bounce.position = Vector3(0, 1.28, 0)
	bounce.light_specular = 0.3
	bounce.omni_range = 3.2
	bounce.omni_attenuation = 1.0
	bounce.visible = false
	setup_glows()


# The car's own light guides. The outer ends of the front bar and the outer
# rear lamps turn amber for an indicator, as they do on the road.
const AMBER := Color(1.0, 0.36, 0.02)
const WHITE := Color(0.96, 0.98, 1.0)
const RED := Color(1.0, 0.07, 0.03)
const LINE := Color(1.0, 0.42, 0.16)
# Where each lamp throws its glow on what is beside it, right side, metres.
const GLOWS := {"f": Vector3(0.86, 0.76, -2.2), "r": Vector3(0.86, 1.0, 2.2)}
var glows := {}
# What the last frame showed, for the tests.
var lit := {}


func setup_glows():
	for side in ["l", "r"]:
		for end in GLOWS:
			var glow := OmniLight3D.new()
			glow.light_color = AMBER
			glow.light_energy = 0.06
			# A point's mirror image on the paint is not the lamp's.
			glow.light_specular = 0.0
			glow.omni_range = 2.4
			glow.position = GLOWS[end] * Vector3(-1 if side == "l" else 1, 1, 1)
			glow.visible = false
			add_child(glow)
			glows[end + side] = glow


## `turn` is -1 left, 1 right, 2 both, 0 none, already timed by the caller.
func lamps(body, driving: bool, slowing: bool, turn: int):
	var night := beam.visible
	lit = {
		"drl": [2.2 if driving else 0.0, WHITE],
		"beam": [5.0 if night else 0.0, WHITE],
		"tail": [2.4 if slowing else (0.8 if driving else 0.0), RED],
	}
	for side in ["l", "r"]:
		var on := turn == 2 or turn == (-1 if side == "l" else 1)
		# The daytime lamp gives way to the indicator while it is signalling.
		lit["turn-f" + side] = [3.0, AMBER] if on else lit.drl
		lit["turn-r" + side] = [3.0, AMBER] if on else lit.tail
		for end in GLOWS: glows[end + side].visible = on
	# The line round the cabin, and the reading lamps' lenses.
	lit["in-strip"] = [lerpf(0.9, 0.9, float(night)) if driving else 0.0, LINE]
	for lamp in lit: body.light(lamp, lit[lamp][0], lit[lamp][1])


# What that line and the screen shed on the cabin. `picture` is how light the
# screen's page is, 1 for white.
func fittings(cabin, driving: bool, daylight: float, picture: float):
	var line := Vector3(LINE.r, LINE.g, LINE.b) * (lerpf(1.3, 0.25, daylight) if driving else 0.0)
	cabin.glow(line, Vector3(0.93, 0.97, 1.0) * picture)


func update(driving: bool, cockpit: bool, daylight: float, rain: float, lamps := 0):
	var night := 1.0 - daylight
	var power := LOW_BEAM * night + RAIN_BOOST * rain
	if lamps == 1: power = maxf(power, LOW_BEAM * 0.35)
	elif lamps == 2: power = 0.0
	beam.visible = driving and power > 0.001
	# The cabin lights itself, by its line and screen. This is what leaves it.
	bounce.visible = driving and not cockpit and night > 0.001
	if beam.visible: beam.light_energy = power
	if bounce.visible:
		bounce.light_cull_mask = 1 | Surroundings.LAYER
		bounce.light_color = INSTRUMENT_TINT.lerp(Color("d2e2ff"), daylight)
		bounce.light_energy = 1.4 * night / PI

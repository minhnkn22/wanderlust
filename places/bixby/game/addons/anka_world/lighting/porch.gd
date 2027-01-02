extends Node3D
## Light under architectural canopies, round roofs, tall shop windows, street-facing bounce and
## underwater basins. Nearly all lights are narrow unshadowed SpotLight3D instances with distance
## fade; a round roof uses one shadowed central fill light whose caster mask omits `ROOF`.
##
##   var porch := Porch.new()
##   add_child(porch)
##   porch.row(frame, length, Color("ffe0ad"), 1.0)
##   porch.window(frame, Vector2(width, height), Color("ffe6c4"), 12.0)
##   porch.lit(show_share, trading_share, dark_share)

const FADE := 75.0
## One light for so many metres of tall glass.
const PANE := 13.0
const BEHIND := 6.0
## A roof on this layer casts no shadow in its own central fill light while remaining visible to all cameras.
const ROOF := 1 << 12
## Share of a round roof's light coming from its central shadowed light; the rest comes from rim fill lights.
const MIDST := 0.75

## Set false on low-cost tiers before adding lights so no dynamic lights are created.
var on := true
var _lamps: Array[SpotLight3D] = []


## A round roof with a ring of lamps: `at` is the foot of its trunk. Its mesh belongs on layer `ROOF`.
func roof(at: Vector3, high: float, reach: float, lamps: int, tone: Color, strength: float) -> void:
	for i in 2:
		var a := PI * i + TAU * 0.5 / float(maxi(lamps, 1))
		_down(at + Vector3(cos(a) * reach * 0.7, high - 0.1, sin(a) * reach * 0.7), 56.0, 1.5, high * 1.7, tone, 16.8 * (1.0 - MIDST) * strength)
	var midst := _add(Transform3D(Basis(Vector3.RIGHT, -PI / 2), at + Vector3.UP * (high - 0.4)), 76.0, 0.5, high * 4.0, 0.1, tone, 2.0 * MIDST * strength, false, true)
	if midst:
		midst.shadow_enabled = true
		midst.light_specular = 0.0
		midst.shadow_caster_mask = 0xFFFFFFFF & ~ROOF
		midst.shadow_blur = 1.4
		midst.shadow_opacity = 1.0
		midst.distance_fade_shadow = 45.0
	_add(Transform3D(Basis(Vector3.RIGHT, PI / 2), at + Vector3.DOWN * 5.0), rad_to_deg(atan(reach * 1.3 / (high + 5.0))), 0.8, high * 2.0 + 5.0, 0.0, tone.lerp(Color("ffdfb8"), 0.5), 0.45 * strength)


## A row of downlights along a flat canopy (`at` is its middle, X along the canopy).
func row(at: Transform3D, long: float, tone: Color, strength: float) -> void:
	var many := maxi(roundi(long / 6.4), 1)
	for i in many:
		_down(at * Vector3(((i + 0.5) / many - 0.5) * long, 0.0, 0.0), 58.0, 1.3, maxf(at.origin.y * 2.4, 6.0), tone, 3.0 * strength)


## Tall shop windows (`at` is the middle of the glass, +Z faces out).
func window(at: Transform3D, size: Vector2, tone: Color, strength: float) -> void:
	var many := maxi(roundi(size.x / PANE), 1)
	for i in many:
		var x := ((i + 0.5) / many - 0.5) * size.x
		_add(at * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.3), Vector3(x, size.y * 0.25, -BEHIND)), 64.0, 0.8, 21.0, 1.0, tone, strength, true)


## Low-angle street bounce light facing from `at` toward `toward`.
func facing(at: Vector3, toward: Vector3, reach: float, tone: Color, strength: float) -> void:
	var dir := toward - at
	if dir.length_squared() < 1e-4: return
	var light := _add(Transform3D(Basis.looking_at(dir), at), 42.0, 1.0, reach, 0.3, tone, strength)
	if light:
		light.set_meta("facing", true)
		light.set_meta("night", true)


## Upward lamps just over an illuminated water basin.
func under(at: Vector3, reach: float, tone: Color, strength: float) -> void:
	var light := _add(Transform3D(Basis(Vector3.RIGHT, PI / 2), at), 80.0, 0.6, reach, 0.8, tone, strength)
	if light: light.set_meta("night", true)


func _down(at: Vector3, angle: float, soft: float, reach: float, tone: Color, strength: float) -> void:
	_add(Transform3D(Basis(Vector3.RIGHT, -PI / 2), at), angle, soft, reach, 0.8, tone, strength, false, true)


func _add(at: Transform3D, angle: float, soft: float, reach: float, falls: float, tone: Color, strength: float, shop := false, lamp := false) -> SpotLight3D:
	if not on: return null
	var light := SpotLight3D.new()
	light.transform = at
	light.spot_angle = angle
	light.spot_angle_attenuation = soft
	light.spot_range = reach
	light.spot_attenuation = falls
	light.light_color = tone
	light.light_specular = 0.5 if lamp else 0.0
	light.light_volumetric_fog_energy = 0.0
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = FADE
	light.distance_fade_length = 30.0
	light.set_meta("full", strength)
	light.set_meta("shop", shop)
	light.visible = false
	add_child(light)
	_lamps.append(light)
	return light


## Update light energies: `lamps` (canopy/show share), `trading` (open shops share), `dark` (0 by day, 1 at night).
func lit(lamps: float, trading: float, dark: float) -> void:
	for light in _lamps:
		light.light_energy = float(light.get_meta("full")) * dark * (1.0 if light.has_meta("night") else trading if light.get_meta("shop") else lamps)
		light.visible = light.light_energy > 0.01


## Count of created lights (for tests and cost budgets).
func light_count() -> int:
	return _lamps.size()

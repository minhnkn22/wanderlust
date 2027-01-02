extends RefCounted
## Point Lobos: a crushed-granite trail from the shoulder of Highway 1, under wind-shorn
## Monterey cypresses, to a cedar overlook towards Carmel Bay.
##
## Frame: +X along the road, +Y up, +Z away from the road towards the bay. The same numbers
## as data/story/attractions/point_lobos.json: whoever moves a deck there moves it here.
## The ground falls from the right (+X) to the left, so the platform lies at -0.55, just
## above its highest corner, and everything that stands goes down into the real ground.
##
## `Kit` and `Grove` know nothing of this place. santa_cruz_visual.gd builds with them too.
## Trees, paving, boulders and the figure are invented; only the ground is measured.

const Simple := preload("res://addons/anka_world/display/simple.gd")

const DECK := -0.55
const TRAIL_END := 18.0
## Salt wind off the bay: crowns lean inland, towards -Z.
const WIND := Vector3(0.22, 0.0, -0.975)

const CEDAR := Color("94785c")
const CEDAR_GREY := Color("a39a8b")
const GRANITE := Color("cdb691")
const GRANITE_PALE := Color("e9e2d2")
const GRANITE_DARK := Color("9a8b76")

## x, z, height, spread. The third but last is the great one that leans over Lee.
const CYPRESSES := [
	[-12.8, 7.6, 5.4, 3.3], [-6.4, 10.4, 6.9, 4.1], [5.4, 11.6, 6.6, 4.0], [12.4, 9.4, 5.7, 3.5],
	[-11.6, 17.0, 6.3, 4.0], [5.8, 27.7, 8.8, 5.4], [10.6, 20.2, 7.3, 4.5], [-10.0, 25.6, 7.0, 4.5],
]
## x, z, width, height, depth.
const ROCKS := [
	[-3.4, 3.4, 1.5, 0.8, 1.2], [2.7, 5.2, 1.2, 0.7, 1.4], [-4.5, 6.9, 2.0, 1.2, 1.5], [3.2, 8.4, 1.7, 1.0, 1.3],
	[-5.0, 13.4, 1.8, 1.1, 2.1], [2.7, 14.4, 1.9, 1.3, 1.6], [4.6, 15.6, 2.5, 1.7, 1.9], [-4.0, 16.3, 1.3, 0.7, 1.1],
	[-8.6, 19.4, 2.3, 1.4, 1.9], [8.3, 17.2, 1.9, 1.2, 2.2], [-9.2, 22.0, 1.6, 1.0, 1.4], [8.5, 23.6, 2.0, 1.2, 1.6],
	[-5.8, 28.3, 3.4, 1.7, 2.3], [-2.2, 28.9, 2.8, 1.1, 2.0], [1.4, 29.0, 3.1, 1.25, 2.2], [9.2, 27.6, 2.9, 1.9, 2.3],
	[-8.4, 30.2, 3.6, 2.3, 2.6], [3.6, 31.2, 3.8, 1.9, 2.6], [-0.9, 31.6, 3.0, 1.5, 2.2], [12.6, 25.0, 3.0, 2.0, 2.4],
	[-13.8, 21.4, 2.6, 1.7, 2.2], [14.6, 15.4, 2.4, 1.4, 2.0],
]


static func build(root: Node3D, _cfg: Dictionary, ground_y: Callable) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1889
	var wood := Kit.new()
	var stone := Kit.new()
	var path := Kit.new()
	var bark := Kit.new()
	var paint := Kit.new()
	var glow := Kit.new()
	var grove := Grove.new(bark, rng)

	_trail(path, wood, ground_y, rng)
	_platform(wood, ground_y, rng)
	for at in [[-3.8, 22.6], [5.3, 22.6]]: _bench(wood, Vector3(at[0], DECK, at[1]), ground_y, rng)
	_sign(root, wood, paint, glow, ground_y, rng)
	for at in [[1.75, 7.0], [-3.1, 12.6], [-6.4, 18.5]]: _bollard(wood, glow, at[0], at[1], _floor(at[0], at[1], ground_y), ground_y, rng)
	for row in ROCKS: stone.rock(Vector3(row[0], ground_y.call(row[0], row[1]), row[1]), Vector3(row[2], row[3], row[4]), rng, [GRANITE_DARK, GRANITE, GRANITE_PALE])
	for row in CYPRESSES: grove.tree(Vector3(row[0], ground_y.call(row[0], row[1]), row[1]), row[2], row[3], WIND)
	_undergrowth(grove, ground_y, rng)
	_naturalist(paint, Transform3D(Basis(Vector3.UP, PI + 0.55), Vector3(2.6, DECK, 23.0)))

	path.hang(root, "Trail", Kit.surface("granite", 1.0), false)
	wood.hang(root, "Cedar", Kit.surface("wood", 0.86))
	stone.hang(root, "Granite", Kit.surface("granite", 0.93))
	paint.hang(root, "Naturalist", Kit.surface("plain", 0.82))
	grove.hang(root)
	var lit := Kit.glow()
	glow.hang(root, "Lanterns", lit, false)
	return [lit]


# ---------- the way out ----------

static func trail_x(z: float) -> float:
	return -1.4 * sin(PI * clampf(z / TRAIL_END, 0.0, 1.0))


## As the decks in the JSON say it.
static func trail_y(z: float) -> float:
	if z < 0.5: return lerpf(0.06, 0.08, clampf((z + 1.8) / 2.3, 0.0, 1.0))
	return lerpf(0.08, DECK, clampf((z - 0.5) / (TRAIL_END - 0.5), 0.0, 1.0))


static func _floor(x: float, z: float, ground_y: Callable) -> float:
	return DECK if absf(x) <= 7.0 and z >= TRAIL_END and z <= 26.0 else float(ground_y.call(x, z))


static func _trail(path: Kit, wood: Kit, ground_y: Callable, rng: RandomNumberGenerator) -> void:
	var half := 1.35
	var rows := []
	var tints := []
	for i in 23:
		var z := lerpf(-1.8, TRAIL_END + 0.05, i / 22.0)
		var row := PackedVector3Array()
		var tint := PackedColorArray()
		for k in 7:
			var u := k / 3.0 - 1.0
			row.append(Vector3(trail_x(z) - u * half, trail_y(z), z))
			# Feet keep the middle pale; needles and damp gather along the timbers.
			tint.append(Color("8f7c60").lerp(Color("c9b593"), clampf(1.15 - absf(u) * 0.75 + rng.randf_range(-0.12, 0.12), 0.0, 1.0)))
		rows.append(row)
		tints.append(tint)
	path.grid(rows, tints, 0.7)
	# Timbers hold the granite in, and go down to the falling ground beside it.
	for side in [-1.0, 1.0]:
		var z := -1.6
		while z < TRAIL_END - 0.2:
			var to := minf(z + 1.55, TRAIL_END - 0.05)
			var a := Vector3(trail_x(z) + side * (half + 0.03), trail_y(z) + 0.045, z)
			var b := Vector3(trail_x(to) + side * (half + 0.03), trail_y(to) + 0.045, to)
			var deep := minf(float(ground_y.call(a.x, a.z)), float(ground_y.call(b.x, b.z))) - 0.35
			var tall := maxf(maxf(a.y, b.y) - deep, 0.3)
			var tone := CEDAR.lerp(CEDAR_GREY, rng.randf()).darkened(0.12)
			wood.beam(a - Vector3.UP * tall * 0.5, b - Vector3.UP * tall * 0.5, 0.15, tall, tone)
			_post(wood, a.x + side * 0.12, a.z + 0.1, a.y + 0.05, 0.075, ground_y, tone.darkened(0.15))
			z = to + 0.03


static func _post(wood: Kit, x: float, z: float, top: float, wide: float, ground_y: Callable, tone: Color) -> void:
	var foot := minf(top - 0.2, float(ground_y.call(x, z)) - 1.0)
	wood.box(Transform3D(Basis.IDENTITY, Vector3(x, (top + foot) * 0.5, z)), Vector3(wide, top - foot, wide), tone)


static func _platform(wood: Kit, ground_y: Callable, rng: RandomNumberGenerator) -> void:
	var z := TRAIL_END + 0.1
	while z < 25.95:
		# Two or three lengths to a row, with their joints out of step.
		var cuts := [-7.0, rng.randf_range(-3.4, -1.2), rng.randf_range(1.4, 3.8), 7.0]
		for i in 3:
			var long: float = cuts[i + 1] - cuts[i] - 0.012
			var tone := CEDAR.lerp(CEDAR_GREY, rng.randf_range(0.25, 1.0)).darkened(rng.randf_range(0.0, 0.16))
			wood.box(Transform3D(Basis.IDENTITY, Vector3((cuts[i] + cuts[i + 1]) * 0.5, DECK - 0.025, z)), Vector3(long, 0.05, 0.186), tone)
		z += 0.2
	var dark := CEDAR.darkened(0.35)
	for side in [-1.0, 1.0]:
		wood.box(Transform3D(Basis.IDENTITY, Vector3(side * 6.96, DECK - 0.17, 22.0)), Vector3(0.1, 0.26, 8.0), dark)
	for edge in [TRAIL_END + 0.03, 25.97]:
		wood.box(Transform3D(Basis.IDENTITY, Vector3(0.0, DECK - 0.17, edge)), Vector3(14.0, 0.26, 0.08), dark)
	for x in [-6.7, -3.4, 0.0, 3.4, 6.7]:
		for deep in [18.3, 22.0, 25.7]: _post(wood, x, deep, DECK - 0.05, 0.2, ground_y, dark)
	# A low rail on the two sides and towards the bay.
	var line := [Vector3(-6.88, DECK, 18.7), Vector3(-6.88, DECK, 25.84), Vector3(6.88, DECK, 25.84), Vector3(6.88, DECK, 18.7)]
	for i in 3:
		var a: Vector3 = line[i]
		var b: Vector3 = line[i + 1]
		var n := roundi(a.distance_to(b) / 1.9)
		for k in n + 1:
			if i < 2 and k == n: continue
			var p := a.lerp(b, float(k) / n)
			_post(wood, p.x, p.z, DECK + 1.0, 0.13, ground_y, CEDAR.lerp(CEDAR_GREY, rng.randf()))
		for h in [0.42, 0.74]: wood.beam(a + Vector3.UP * h, b + Vector3.UP * h, 0.055, 0.12, CEDAR.lerp(CEDAR_GREY, 0.55 + h * 0.3))
		wood.beam(a + Vector3.UP * 1.02, b + Vector3.UP * 1.02, 0.19, 0.055, CEDAR_GREY.lightened(0.06))


## A cedar bench whose sitter looks along +Z. Its seat is 0.45 above `at`.
static func _bench(wood: Kit, at: Vector3, ground_y: Callable, rng: RandomNumberGenerator) -> void:
	for x in [-0.72, 0.72]:
		wood.box(Transform3D(Basis.IDENTITY, at + Vector3(x, 0.2, 0.0)), Vector3(0.14, 0.4, 0.44), CEDAR.darkened(0.25))
		wood.beam(at + Vector3(x, 0.1, -0.2), at + Vector3(x, 0.92, -0.36), 0.09, 0.08, CEDAR.darkened(0.2))
		_post(wood, at.x + x, at.z, at.y - 0.03, 0.14, ground_y, CEDAR.darkened(0.3))
	for i in 3: wood.box(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.425, -0.165 + i * 0.165)), Vector3(1.8, 0.05, 0.15), CEDAR.lerp(CEDAR_GREY, rng.randf()))
	for h in [0.64, 0.82]: wood.beam(at + Vector3(-0.9, h, -0.245 - (h - 0.6) * 0.2), at + Vector3(0.9, h, -0.245 - (h - 0.6) * 0.2), 0.045, 0.14, CEDAR.lerp(CEDAR_GREY, rng.randf()))


## The board beside the head of the trail, turned a little to who comes up the coast.
static func _sign(root: Node3D, wood: Kit, paint: Kit, glow: Kit, ground_y: Callable, rng: RandomNumberGenerator) -> void:
	var x := 3.75
	var z := 0.9
	var g := float(ground_y.call(x, z))
	for side in [-1.0, 1.0]:
		_post(wood, x + side * 1.62, z, g + 2.18, 0.2, ground_y, CEDAR.darkened(0.18))
		wood.box(Transform3D(Basis.IDENTITY, Vector3(x + side * 1.62, g + 2.21, z)), Vector3(0.26, 0.06, 0.26), CEDAR.darkened(0.3))
	for i in 4: wood.box(Transform3D(Basis.IDENTITY, Vector3(x, g + 1.16 + i * 0.215, z)), Vector3(3.06, 0.205, 0.09), Color("5d4431").lightened(rng.randf_range(0.0, 0.07)))
	wood.box(Transform3D(Basis.IDENTITY, Vector3(x, g + 2.06, z)), Vector3(3.5, 0.09, 0.34), CEDAR.darkened(0.3))
	paint.box(Transform3D(Basis.IDENTITY, Vector3(x, g + 1.36, z - 0.05)), Vector3(2.7, 0.012, 0.01), Color("d8c48c"))
	Kit.words(root, "POINT LOBOS · CYPRESS GROVE TRAIL", Vector3(x, g + 1.6, z - 0.052), PI, 0.17, Color("f1e3b4"), 2.8)
	Kit.words(root, "Carmel Bay overlook   ·   Please stay on the trail", Vector3(x, g + 1.2, z - 0.052), PI, 0.1, Color("dccfa6"), 2.6)
	# A lantern hangs from an arm over the trail.
	wood.box(Transform3D(Basis.IDENTITY, Vector3(x - 1.86, g + 2.1, z)), Vector3(0.5, 0.07, 0.07), CEDAR.darkened(0.3))
	var lamp := Vector3(x - 2.0, g + 1.86, z)
	paint.box(Transform3D(Basis.IDENTITY, lamp + Vector3.UP * 0.15), Vector3(0.2, 0.04, 0.2), Color("2f2c29"))
	paint.box(Transform3D(Basis.IDENTITY, lamp - Vector3.UP * 0.13), Vector3(0.17, 0.03, 0.17), Color("2f2c29"))
	glow.box(Transform3D(Basis.IDENTITY, lamp), Vector3(0.12, 0.23, 0.12), Color(1.0, 0.72, 0.4, 0.12))


static func _bollard(wood: Kit, glow: Kit, x: float, z: float, y: float, ground_y: Callable, _rng: RandomNumberGenerator) -> void:
	_post(wood, x, z, y + 0.62, 0.16, ground_y, CEDAR.darkened(0.1))
	glow.box(Transform3D(Basis.IDENTITY, Vector3(x, y + 0.67, z)), Vector3(0.13, 0.1, 0.13), Color(1.0, 0.7, 0.38, 0.1))
	wood.box(Transform3D(Basis.IDENTITY, Vector3(x, y + 0.745, z)), Vector3(0.19, 0.05, 0.19), CEDAR.darkened(0.3))


## Bunch grass, sage and orange-tipped low brush, never where one walks.
static func _undergrowth(grove: Grove, ground_y: Callable, rng: RandomNumberGenerator) -> void:
	var tones := [Color("6f7a45"), Color("8b8a55"), Color("5b6b3c"), Color("a08a4e"), Color("7f8f6d")]
	for i in 190:
		var x := rng.randf_range(-15.5, 15.5)
		var z := rng.randf_range(0.6, 32.0)
		if absf(x - trail_x(z)) < 1.85 and z < TRAIL_END + 0.5: continue
		if absf(x) < 7.35 and z > TRAIL_END - 0.35 and z < 26.3: continue
		if z < 2.0 and x > 1.4 and x < 6.0: continue
		var size := rng.randf_range(0.28, 0.72)
		grove.tuft(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.6, 1.0), size)), Vector3(x, float(ground_y.call(x, z)) - 0.04, z)), tones[rng.randi() % tones.size()])


# ---------- Lee ----------

## About 1.74 m, looking along the figure's own +Z; feet at its zero.
static func _naturalist(k: Kit, at: Transform3D) -> void:
	var olive := Color("5f6a3e")
	var khaki := Color("9c8a66")
	var skin := Color("b98562")
	var boot := Color("4a3424")
	var hat := Color("b7a67c")
	for side in [-1.0, 1.0]:
		var fore: float = 0.05 * side
		k.loft(at * Transform3D(Basis.IDENTITY, Vector3(side * 0.105, 0.0, fore)), [[0.0, 0.0, 0.0, 0.0, 0.04], [0.0, 0.052, 0.135, 0.0, 0.04], [0.06, 0.052, 0.13, 0.0, 0.035], [0.1, 0.05, 0.075, 0.0, 0.0], [0.19, 0.046, 0.05, 0.0, 0.0], [0.2, 0.0, 0.0, 0.0, 0.0]], 10, boot)
		k.tube([at * Vector3(side * 0.105, 0.13, fore), at * Vector3(side * 0.1, 0.47, fore * 0.7 + 0.015), at * Vector3(side * 0.088, 0.9, 0.0)], [0.076, 0.073, 0.1], 10, khaki)
		k.box(at * Transform3D(Basis.IDENTITY, Vector3(side * 0.18, 0.68, 0.01)), Vector3(0.03, 0.16, 0.13), khaki.darkened(0.12))
	# Field jacket: hem, waist, chest, shoulders, collar.
	k.loft(at, [[0.79, 0.0, 0.0], [0.79, 0.178, 0.125], [0.92, 0.172, 0.122], [1.05, 0.165, 0.115], [1.22, 0.188, 0.128], [1.36, 0.196, 0.118], [1.43, 0.15, 0.095], [1.47, 0.075, 0.072], [1.53, 0.066, 0.068], [1.53, 0.0, 0.0]], 16, olive)
	k.box(at * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.13, 0.122)), Vector3(0.014, 0.6, 0.012), Color("c8b27a"))
	for side in [-1.0, 1.0]:
		k.box(at * Transform3D(Basis.IDENTITY, Vector3(side * 0.09, 1.24, 0.124)), Vector3(0.095, 0.1, 0.02), olive.darkened(0.14))
		k.box(at * Transform3D(Basis.IDENTITY, Vector3(side * 0.1, 0.93, 0.118)), Vector3(0.11, 0.12, 0.022), olive.darkened(0.14))
		# Straps of the pack, over the shoulder.
		k.tube([at * Vector3(side * 0.115, 1.06, 0.122), at * Vector3(side * 0.122, 1.3, 0.128), at * Vector3(side * 0.12, 1.43, 0.055), at * Vector3(side * 0.115, 1.42, -0.08)], [0.019, 0.019, 0.019, 0.019], 6, Color("3c3a35"))
		k.ball(at * Transform3D(Basis.IDENTITY, Vector3(side * 0.178, 1.382, 0.0)), Vector3(0.07, 0.062, 0.068), olive)
	# The right hand is on the stick, the left one on a strap.
	k.tube([at * Vector3(-0.185, 1.385, 0.0), at * Vector3(-0.262, 1.15, 0.05), at * Vector3(-0.285, 1.12, 0.275)], [0.064, 0.05, 0.039], 10, olive)
	k.ball(at * Transform3D(Basis.IDENTITY, Vector3(-0.288, 1.13, 0.315)), Vector3(0.042, 0.05, 0.044), skin)
	k.tube([at * Vector3(0.185, 1.385, 0.0), at * Vector3(0.268, 1.13, 0.0), at * Vector3(0.15, 1.2, 0.15)], [0.064, 0.05, 0.039], 10, olive)
	k.ball(at * Transform3D(Basis.IDENTITY, Vector3(0.125, 1.222, 0.168)), Vector3(0.045, 0.042, 0.038), skin)
	k.tube([at * Vector3(-0.3, 0.0, 0.34), at * Vector3(-0.286, 0.7, 0.318), at * Vector3(-0.292, 1.1, 0.322), at * Vector3(-0.282, 1.43, 0.312)], [0.014, 0.017, 0.018, 0.021], 7, Color("7a5230"))
	# Head, with grey hair below a field hat.
	k.ball(at * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.615, 0.008)), Vector3(0.076, 0.112, 0.092), skin)
	k.ball(at * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.598, 0.1)), Vector3(0.014, 0.02, 0.02), skin.darkened(0.05))
	k.ball(at * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.622, -0.02)), Vector3(0.084, 0.095, 0.086), Color("9a958c"))
	for side in [-1.0, 1.0]: k.ball(at * Transform3D(Basis.IDENTITY, Vector3(side * 0.031, 1.628, 0.088)), Vector3(0.009, 0.008, 0.008), Color("2a211c"))
	k.box(at * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.566, 0.088)), Vector3(0.036, 0.006, 0.012), skin.darkened(0.35))
	k.loft(at, [[1.672, 0.0, 0.0], [1.664, 0.178, 0.186], [1.676, 0.18, 0.188], [1.69, 0.092, 0.104], [1.745, 0.086, 0.098], [1.782, 0.066, 0.078], [1.788, 0.0, 0.0]], 18, hat)
	k.loft(at, [[1.69, 0.095, 0.107], [1.715, 0.092, 0.104]], 18, Color("5a4630"))
	# Daypack with a rolled jacket under its lid.
	var rust := Color("a3552f")
	k.loft(at * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.205)), [[0.98, 0.0, 0.0], [0.985, 0.12, 0.07], [1.05, 0.15, 0.095], [1.3, 0.14, 0.09], [1.42, 0.115, 0.07], [1.45, 0.0, 0.0]], 12, rust)
	k.box(at * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.13, -0.3)), Vector3(0.2, 0.17, 0.05), rust.darkened(0.2))
	k.tube([at * Vector3(-0.17, 1.475, -0.2), at * Vector3(0.17, 1.475, -0.2)], [0.055, 0.055], 10, Color("56707a"))


# ---------- shared by attractions ----------

## Collects corners for one mesh of one material. Colours are given as a screen shows them.
## Points of a face go round against the clock as seen from outside.
class Kit extends RefCounted:
	const SEEN := 550.0
	static var _surfaces := {}
	static var _pictures := {}

	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()

	func corner(p: Vector3, n: Vector3, c: Color, uv: Vector2) -> int:
		points.append(p)
		normals.append(n)
		var light := c.srgb_to_linear()
		light.a = c.a
		colours.append(light)
		uvs.append(uv)
		return points.size() - 1

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: Color, uv := Rect2(0, 0, 1, 1), low_tone := Color(-1, 0, 0)) -> void:
		var n := (c - a).cross(d - b).normalized()
		var low := tone if low_tone.r < 0.0 else low_tone
		var i := corner(a, n, low, uv.position)
		corner(b, n, low, uv.position + Vector2(uv.size.x, 0.0))
		corner(c, n, tone, uv.end)
		corner(d, n, tone, uv.position + Vector2(0.0, uv.size.y))
		index.append_array(PackedInt32Array([i, i + 2, i + 1, i, i + 3, i + 2]))

	## `grain`: pictures run along the longest side, as wood does; otherwise they are in metres.
	func box(at: Transform3D, size: Vector3, tone: Color, grain := true) -> void:
		var h := size * 0.5
		var along := size.max_axis_index()
		var shift := Vector2(fmod(absf(at.origin.x) * 0.37 + absf(at.origin.y) * 1.7, 1.0), fmod(absf(at.origin.z) * 1.31 + absf(at.origin.x) * 0.53, 1.0))
		for axis in 3:
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			for side in [1.0, -1.0]:
				var n := Vector3.ZERO
				n[axis] = side
				var du := Vector3.ZERO
				du[u] = h[u] * side
				var dv := Vector3.ZERO
				dv[v] = h[v]
				var mid := n * h[axis]
				var normal := (at.basis * n).normalized()
				var first := points.size()
				for s in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					var p: Vector3 = mid + du * s[0] + dv * s[1]
					var uv := Vector2(p[u], p[v])
					if grain: uv = Vector2(p[along] * 0.18, (p[v] if u == along else p[u]) * 1.9) if axis != along else uv * 2.0
					elif axis != 1: uv = Vector2(p[0] if axis == 2 else p[2], p[1])
					corner(at * p, normal, tone, uv + (shift if grain else Vector2.ZERO))
				index.append_array(PackedInt32Array([first, first + 2, first + 1, first, first + 3, first + 2]))

	## A straight timber between two points, `wide` across and `tall` upright.
	func beam(a: Vector3, b: Vector3, wide: float, tall: float, tone: Color) -> void:
		var z := (b - a).normalized()
		var x := (Vector3.UP if absf(z.y) < 0.98 else Vector3.FORWARD).cross(z).normalized()
		box(Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5), Vector3(wide, tall, a.distance_to(b)), tone)

	## Rows of points, smooth between them. Along a row and then up the rows turns against the clock from outside.
	func grid(rows: Array, tints: Array, uv_scale := 1.0, closed := false, around := 0.0) -> void:
		var first := points.size()
		var wide: int = rows[0].size()
		var tall := rows.size()
		var run := 0.0
		for r in tall:
			var row: PackedVector3Array = rows[r]
			var below: PackedVector3Array = rows[maxi(r - 1, 0)]
			var above: PackedVector3Array = rows[mini(r + 1, tall - 1)]
			if r > 0: run += row[0].distance_to(rows[r - 1][0])
			for k in wide:
				var before := (k - 1 if k > 0 else wide - 2) if closed else maxi(k - 1, 0)
				var after := (k + 1 if k < wide - 1 else 1) if closed else mini(k + 1, wide - 1)
				var across := row[after] - row[before]
				# Where a row shrinks to a point its neighbour tells the way round.
				if across.length_squared() < 1e-10: across = (above[after] - above[before]) + (below[after] - below[before])
				var n := across.cross(above[k] - below[k])
				if n.length_squared() < 1e-14: n = Vector3.UP if r > tall / 2 else Vector3.DOWN
				var tone: Color = tints[r][k] if tints[r] is PackedColorArray else tints[r]
				corner(row[k], n.normalized(), tone, Vector2(float(k) / (wide - 1) * around, run * uv_scale) if around > 0.0 else Vector2(row[k].x, row[k].z) * uv_scale)
		for r in tall - 1:
			for k in wide - 1:
				var a := first + r * wide + k
				index.append_array(PackedInt32Array([a, a + wide + 1, a + 1, a, a + wide, a + wide + 1]))

	## Upright and round: rings of [y, half width, half depth, x, z], the last three if they differ.
	func loft(at: Transform3D, rings: Array, sides: int, tone: Variant) -> void:
		var rows := []
		var tints := []
		for i in rings.size():
			var g: Array = rings[i]
			var deep: float = g[2] if g.size() > 2 else g[1]
			var mid := Vector3(g[3] if g.size() > 3 else 0.0, g[0], g[4] if g.size() > 4 else 0.0)
			var row := PackedVector3Array()
			for k in sides + 1:
				var turn := TAU * (k % sides) / sides
				row.append(at * (mid + Vector3(cos(turn) * g[1], 0.0, -sin(turn) * deep)))
			rows.append(row)
			tints.append(tone[i] if tone is Array else tone)
		grid(rows, tints, 1.0, true, 1.0)

	## The same with flat sides, for an octagon of brick. `bands` are [y, radius].
	func prism(mid: Vector3, bands: Array, sides: int, tone: Variant, metre := 1.0) -> void:
		for i in bands.size() - 1:
			var a: Array = bands[i]
			var b: Array = bands[i + 1]
			var wide: float = 2.0 * sin(PI / sides) * maxf(a[1], b[1])
			for k in sides:
				var t := TAU * (k + 0.5) / sides
				var u := TAU * (k + 1.5) / sides
				var from := Vector3(cos(t), 0.0, -sin(t))
				var to := Vector3(cos(u), 0.0, -sin(u))
				quad(mid + from * a[1] + Vector3.UP * a[0], mid + to * a[1] + Vector3.UP * a[0], mid + to * b[1] + Vector3.UP * b[0], mid + from * b[1] + Vector3.UP * b[0],
						tone[i] if tone is Array else tone, Rect2(0.0, a[0] * metre, wide * metre, (b[0] - a[0]) * metre))

	## A round stick through `line`. `furrow` roughens it and `twist` turns the furrows on their way.
	func tube(line: Array, radii: Array, sides: int, tone: Variant, furrow := 0.0, twist := 0.0) -> void:
		var rows := []
		var tints := []
		var across := Vector3.ZERO
		for i in line.size():
			var along: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
			if i == 0: across = along.cross(Vector3.RIGHT if absf(along.x) < 0.8 else Vector3.FORWARD)
			across = (across - along * across.dot(along)).normalized()
			var up := along.cross(across)
			var row := PackedVector3Array()
			var tint := PackedColorArray()
			var base: Color = tone[i] if tone is Array else tone
			for k in sides + 1:
				var turn := TAU * (k % sides) / sides + twist * i
				var ridge := 1.0 if k % 2 == 0 else -1.0
				row.append(line[i] + (across * cos(turn) + up * sin(turn)) * radii[i] * (1.0 + furrow * ridge))
				tint.append(base.lightened(0.1) if ridge > 0.0 else base.darkened(0.3)) if furrow > 0.0 else tint.append(base)
			rows.append(row)
			tints.append(tint)
		grid(rows, tints, 0.22, true, 2.0)

	func ball(at: Transform3D, half: Vector3, tone: Color, sides := 12, rings := 8) -> void:
		var rows := []
		for r in rings + 1:
			var lift := PI * (float(r) / rings - 0.5)
			rows.append([sin(lift) * half.y, cos(lift) * half.x, cos(lift) * half.z])
		loft(at, rows, sides, tone)

	## A weathered boulder in beds, on the ground at `at` and a metre down into it. `tones`: foot, middle, crown.
	func rock(at: Vector3, size: Vector3, rng: RandomNumberGenerator, tones: Array) -> void:
		var noise := FastNoiseLite.new()
		noise.seed = rng.randi() % 9999
		noise.frequency = 0.75
		var turned := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.16, 0.16))
		var sides := 11
		var lifts := [-0.9, -0.15, 0.12, 0.34, 0.4, 0.66, 0.74, 0.93, 0.95]
		var girth := [0.92, 1.0, 1.0, 0.95, 0.88, 0.82, 0.74, 0.46, 0.0]
		var rows := []
		for r in lifts.size():
			var row := PackedVector3Array()
			for k in sides:
				var t := TAU * (k + 0.35 * (r % 2)) / sides
				var d := Vector3(signf(cos(t)) * pow(absf(cos(t)), 0.8), 0.0, signf(sin(t)) * -pow(absf(sin(t)), 0.8))
				var bump := 1.0 + 0.42 * noise.get_noise_3d(d.x * 1.5, lifts[r] * 1.1, d.z * 1.5)
				var p := Vector3(d.x * size.x * 0.5 * girth[r] * bump, lifts[r] * size.y * (1.0 + (0.3 * noise.get_noise_2d(d.x * 2.0 + 9.0, d.z * 2.0) if girth[r] > 0.5 else 0.0)), d.z * size.z * 0.5 * girth[r] * bump)
				p = at + turned * p
				if r == 0: p.y = minf(p.y, at.y - 1.0)
				row.append(p)
			rows.append(row)
		for r in rows.size() - 1:
			for k in sides:
				var j := (k + 1) % sides
				var h: float = (lifts[r] + lifts[r + 1]) * 0.5
				var tone: Color = (tones[0] as Color).lerp(tones[1], clampf(h * 3.0, 0.0, 1.0)).lerp(tones[2], clampf(h * 1.5 - 0.55, 0.0, 1.0))
				# Beds that the sea has undercut, and orange lichen on a few faces.
				if r == 3 or r == 5: tone = tone.darkened(0.2)
				tone = tone.lightened(rng.randf() * 0.1).darkened(rng.randf() * 0.14)
				if h > 0.3 and rng.randf() < 0.07: tone = tone.lerp(Color("c07a35"), 0.5)
				quad(rows[r][k], rows[r][j], rows[r + 1][j], rows[r + 1][k], tone, Rect2(k * 0.31, r * 0.27, rows[r][k].distance_to(rows[r][j]), rows[r][k].distance_to(rows[r + 1][k])), tone.darkened(0.07))

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = index
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return out

	func hang(root: Node3D, called: String, how: Material, shadow := true) -> void:
		if points.is_empty(): return
		var body := MeshInstance3D.new()
		body.name = called
		body.mesh = mesh()
		_show(root, body, how, shadow)

	static func _show(root: Node3D, body: GeometryInstance3D, how: Material, shadow: bool) -> void:
		body.material_override = how
		body.visibility_range_end = SEEN
		if not shadow: body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(body)

	## One mesh many times, each with its own tone.
	static func scatter(root: Node3D, called: String, one: ArrayMesh, where: Array[Transform3D], tones: PackedColorArray, how: Material, shadow := true) -> void:
		if where.is_empty(): return
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = one
		many.instance_count = where.size()
		for i in where.size():
			many.set_instance_transform(i, where[i])
			many.set_instance_color(i, tones[i].srgb_to_linear())
		var body := MultiMeshInstance3D.new()
		body.name = called
		body.multimesh = many
		_show(root, body, how, shadow)

	## Painted words that look along +Z before `turn`, no wider than `room`.
	static func words(root: Node3D, text: String, at: Vector3, turn: float, size: float, ink: Color, room := 0.0, tilt := 0.0) -> void:
		var label := Label3D.new()
		label.text = text
		label.font_size = 64
		label.outline_size = 0
		label.pixel_size = size / 64.0
		if room > 0.0:
			var wide := ThemeDB.fallback_font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 64).x
			label.pixel_size = minf(label.pixel_size, room / maxf(wide, 1.0))
		label.modulate = ink
		label.shaded = true
		label.double_sided = false
		label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		label.transform = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, tilt), at)
		label.visibility_range_end = 90.0
		root.add_child(label)

	## "plain", "leaf", "wood", "granite", "bark", "brick", "flags", "needles" or "pane": made once, here, from no file.
	static func surface(kind: String, rough := 0.9) -> Material:
		if _surfaces.has(kind): return _surfaces[kind]
		var m := StandardMaterial3D.new()
		m.resource_name = "attraction_" + kind
		m.vertex_color_use_as_albedo = true
		m.roughness = rough
		m.metallic_specular = 0.3
		if kind not in ["plain", "leaf", "pane"]: m.albedo_texture = picture({"wood": "grain", "bark": "grain", "granite": "grit"}.get(kind, kind))
		# Pictures of masonry are so many metres across.
		if kind == "brick": m.uv1_scale = Vector3(1.0 / 0.86, 1.0 / 0.9, 1.0)
		if kind == "flags":
			m.uv1_scale = Vector3(1.0 / 2.4, 1.0 / 2.4, 1.0)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if kind in ["needles", "leaf"]:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			# Cards that the low sun strikes edge-on would glint white.
			m.metallic_specular = 0.05
		if kind == "needles":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.4
		if kind == "pane":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic_specular = 0.6
		_surfaces[kind] = Simple.tinted(m)
		return _surfaces[kind]

	## Lamps: the alpha of a corner says how much of them one sees by day.
	static func glow() -> ShaderMaterial:
		if not _surfaces.has("glow"):
			var shader := Shader.new()
			shader.code = Simple.adapt("shader_type spatial;\nuniform float night = 0.0;\nvoid fragment() {\n\tALBEDO = COLOR.rgb * 0.7;\n\tROUGHNESS = 0.25;\n\tEMISSION = COLOR.rgb * mix(COLOR.a, 3.2, night);\n}\n")
			_surfaces.glow = shader
		var m := ShaderMaterial.new()
		m.shader = _surfaces.glow
		return m

	static func picture(kind: String) -> ImageTexture:
		if _pictures.has(kind): return _pictures[kind]
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var i: Image
		match kind:
			"brick":
				# Twelve courses to 0.9 m, four bricks to 0.86 m.
				i = Image.create(256, 256, false, Image.FORMAT_RGBA8)
				i.fill(Color(0.93, 0.88, 0.8))
				for row in 12:
					var y := roundi(row * 256 / 12.0)
					var tall := roundi((row + 1) * 256 / 12.0) - y - 3
					for k in 4:
						var tone := Color(0.78, 0.66, 0.62).lerp(Color(1.0, 0.94, 0.9), rng.randf()) * Color(0.72, 0.62, 0.6).lerp(Color.WHITE, rng.randf_range(0.5, 1.0))
						tone.a = 1.0
						var x := k * 64 + (32 if row % 2 else 0)
						i.fill_rect(Rect2i(x, y, 61, tall), tone)
						if x + 61 > 256: i.fill_rect(Rect2i(0, y, x + 61 - 256, tall), tone)
			"flags":
				# Flagstones laid in courses of unequal height, 2.4 m across.
				i = Image.create(256, 256, false, Image.FORMAT_RGBA8)
				i.fill(Color(0.52, 0.5, 0.47))
				var y := 0
				for tall in [58, 42, 66, 38, 52]:
					var x := rng.randi_range(0, 40)
					var end := x + 256
					while x < end:
						var wide := mini(rng.randi_range(48, 104), end - x)
						if end - x - wide < 34: wide = end - x
						var tone := Color(0.86, 0.83, 0.78).lerp(Color(1.0, 0.98, 0.93), rng.randf()).darkened(rng.randf() * 0.16)
						i.fill_rect(Rect2i(x, y, wide - 3, tall - 3), tone)
						if x + wide - 3 > 256: i.fill_rect(Rect2i(maxi(x - 256, 0), y, wide - 3 - maxi(256 - x, 0), tall - 3), tone)
						x += wide
					y += tall
			"needles":
				# A spray of scale leaves, rising from the middle of the lower edge. Row 0 is its top.
				i = Image.create(128, 128, false, Image.FORMAT_RGBA8)
				i.fill(Color(0.8, 0.86, 0.72, 0.0))
				for stem in 17:
					var lean := lerpf(-1.15, 1.15, stem / 16.0) + rng.randf_range(-0.07, 0.07)
					var reach := rng.randf_range(78.0, 112.0) * (1.0 - 0.16 * absf(lean))
					for s in 26:
						var t := s / 25.0
						var p := Vector2(64, 125) + Vector2(sin(lean * (0.5 + 0.55 * t)), -cos(lean * (0.5 + 0.55 * t))) * reach * t
						var tone := Color(0.66, 0.72, 0.58).lerp(Color(1.0, 1.0, 0.86), t * 0.75 + rng.randf() * 0.25)
						var fat := roundi(lerpf(4.0, 8.0, sin(PI * minf(t * 1.15, 1.0))) + rng.randf() * 3.0)
						i.fill_rect(Rect2i(Vector2i(p) - Vector2i(fat / 2 + rng.randi_range(-2, 2), fat / 2), Vector2i(fat, fat)), tone)
			_:
				# "grain" has the long streaks of wood in it, "grit" the crystals of granite.
				var fine := kind == "grit"
				var noise := FastNoiseLite.new()
				noise.seed = 11
				noise.frequency = 0.16 if fine else 0.035
				noise.fractal_octaves = 3 if fine else 5
				noise.fractal_gain = 0.6
				i = noise.get_seamless_image(128, 128)
				i.convert(Image.FORMAT_RGBA8)
				i.adjust_bcs(1.72, 0.3 if fine else 0.44, 1.0)
		i.generate_mipmaps()
		_pictures[kind] = ImageTexture.create_from_image(i)
		return _pictures[kind]


## Trees that the wind has shaped. Wood goes into the given Kit; foliage is two small meshes, many times.
class Grove extends RefCounted:
	var bark: Kit
	var rng: RandomNumberGenerator
	var greens := [Color("33533a"), Color("3d6041"), Color("486a47")]
	var _pads: Array[Transform3D] = []
	var _pad_tones := PackedColorArray()
	var _tufts: Array[Transform3D] = []
	var _tuft_tones := PackedColorArray()

	func _init(wood: Kit, dice: RandomNumberGenerator) -> void:
		bark = wood
		rng = dice

	func tuft(at: Transform3D, tone: Color) -> void:
		_tufts.append(at)
		_tuft_tones.append(tone)

	## A cypress of the headland with its foot on `at`: twisted bole, arms that sweep level, and a
	## flat crown in layers that trails away along `wind`.
	func tree(at: Vector3, tall: float, spread: float, wind: Vector3) -> void:
		var silver := Color("a79f92")
		var across := wind.cross(Vector3.UP).normalized()
		var phase := rng.randf() * TAU
		var stout := tall * 0.042 + 0.09
		var bole: Array = [at - Vector3.UP * 1.0, at + Vector3.UP * 0.02]
		var girth: Array = [stout * 1.75, stout * 1.55]
		for i in range(1, 9):
			var t := i / 8.0
			bole.append(at + Vector3.UP * tall * 0.66 * t + wind * (spread * 0.38 * pow(t, 1.5) + sin(t * 5.2 + phase) * 0.16 * t) + across * (sin(t * 4.4 + phase) - sin(phase)) * 0.3)
			girth.append(stout * lerpf(1.18, 0.5, pow(t, 0.8)))
		bark.tube(bole, girth, 12, silver, 0.1, 0.16)
		# Roots that grip the rock.
		for k in 5:
			var a := phase + TAU * k / 5.0
			var out := Vector3(cos(a), 0.0, sin(a))
			bark.tube([at + Vector3.UP * stout * 1.3 + out * stout * 0.7, at + Vector3.UP * 0.05 + out * stout * 2.0, at - Vector3.UP * 1.0 + out * stout * 3.2], [stout * 0.42, stout * 0.34, stout * 0.16], 6, silver.darkened(0.12), 0.08)
		var arms := 9
		for k in arms:
			var a := phase + TAU * (k + rng.randf_range(-0.25, 0.25)) / arms
			var out := Vector3(cos(a), 0.0, sin(a))
			var lee := out.dot(wind)
			out = (out + wind * 0.45).normalized()
			var t := lerpf(0.5, 1.0, float((k * 4) % arms) / (arms - 1))
			var from := _along(bole, 1.0 + t * 8.0)
			var reach := spread * (0.72 + 0.3 * lee) * rng.randf_range(0.82, 1.08)
			var top := tall * (0.84 + 0.1 * lee) * lerpf(0.8, 1.0, t) + rng.randf_range(-0.1, 0.1) * tall * 0.4
			var end := Vector3(from.x, at.y + minf(top, tall * 0.95), from.z) + out * reach
			var knee := from.lerp(end, 0.42) + Vector3.UP * (end.y - from.y) * 0.3 + across * rng.randf_range(-0.3, 0.3)
			var line: Array = []
			var thick: Array = []
			var tones: Array = []
			for i in 7:
				var s := i / 6.0
				var p := from.lerp(knee, s).lerp(knee.lerp(end, s), s)
				line.append(p + Vector3.UP * sin(s * 9.0 + k) * 0.06)
				thick.append(lerpf(stout * 0.46, 0.035, pow(s, 0.75)))
				# Lace lichen and the orange alga that colours the weather side of old limbs.
				tones.append(silver.lerp(Color("b8794a"), 0.45 * clampf(s * 1.6 - 0.3, 0.0, 1.0) * (0.4 + 0.6 * float(k % 2))))
			bark.tube(line, thick, 7, tones, 0.07, 0.2)
			_pad(end + Vector3.UP * 0.1, spread * rng.randf_range(0.27, 0.34), wind)
			_pad(line[4] + across * rng.randf_range(-0.7, 0.7) + Vector3.UP * rng.randf_range(0.22, 0.42), spread * rng.randf_range(0.2, 0.27), wind)
			if k % 2 == 0: _beard(line[3], line[5])
		# The crown itself, shorn flat.
		var head: Vector3 = bole[-1]
		for k in 5:
			var a := phase + TAU * k / 5.0
			_pad(Vector3(head.x, at.y + tall * rng.randf_range(0.87, 0.95), head.z) + Vector3(cos(a), 0.0, sin(a)) * spread * 0.3 + wind * spread * 0.16, spread * rng.randf_range(0.28, 0.35), wind)

	static func _along(line: Array, where: float) -> Vector3:
		var i := clampi(floori(where), 0, line.size() - 2)
		return (line[i] as Vector3).lerp(line[i + 1], clampf(where - i, 0.0, 1.0))

	func _pad(at: Vector3, half: float, wind: Vector3) -> void:
		var way := atan2(-wind.z, wind.x) + rng.randf_range(-0.35, 0.35)
		var turned := Basis(Vector3.UP, way) * Basis(Vector3.BACK, rng.randf_range(0.0, 0.14)) * Basis(Vector3.RIGHT, rng.randf_range(-0.1, 0.1))
		var size := Vector3(half * rng.randf_range(1.1, 1.35), half * rng.randf_range(0.3, 0.4), half * rng.randf_range(0.85, 1.05))
		var at_pad := Transform3D(turned * Basis.from_scale(size), at)
		var tone: Color = greens[rng.randi() % greens.size()]
		_pads.append(at_pad)
		_pad_tones.append(tone)
		for k in 15:
			var a := TAU * (k + rng.randf_range(-0.3, 0.3)) / 10.0
			var lift := rng.randf_range(-0.12, 0.3) if k < 10 else rng.randf_range(0.55, 1.1)
			var d := Vector3(cos(a) * cos(lift), sin(lift), sin(a) * cos(lift))
			var out := (turned * Vector3(d.x, d.y * 1.4 + 0.25, d.z)).normalized()
			var long := half * rng.randf_range(0.42, 0.68)
			tuft(Transform3D(_pointing(out, rng.randf() * TAU).scaled_local(Vector3(long * 1.1, long, long * 1.1)), at_pad * (d * 0.84)), tone.lightened(rng.randf_range(0.04, 0.2)))

	## Strands of lichen that hang from a limb.
	func _beard(a: Vector3, b: Vector3) -> void:
		for i in 5:
			var long := rng.randf_range(0.3, 0.62)
			tuft(Transform3D(_pointing(Vector3.DOWN, rng.randf() * TAU).scaled_local(Vector3(long * 0.5, long, long * 0.5)), a.lerp(b, i / 4.0)), Color("b9a06c").lerp(Color("a7a983"), rng.randf()))

	static func _pointing(up: Vector3, roll: float) -> Basis:
		var x := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.FORWARD).normalized()
		return Basis(x, up, x.cross(up)) * Basis(Vector3.UP, roll)

	func hang(root: Node3D) -> void:
		bark.hang(root, "Trunks", Kit.surface("bark", 0.95))
		Kit.scatter(root, "Canopy", _cushion(), _pads, _pad_tones, Kit.surface("plain", 0.82))
		Kit.scatter(root, "Needles", _spray(), _tufts, _tuft_tones, Kit.surface("needles", 0.9), false)

	## A lumpy cushion of radius 1, dark below.
	static func _cushion() -> ArrayMesh:
		var noise := FastNoiseLite.new()
		noise.seed = 5
		noise.frequency = 1.0
		var k := Kit.new()
		var rows := []
		var tints := []
		var sides := 14
		for r in 8:
			var lift := PI * (r / 7.0 - 0.5)
			var row := PackedVector3Array()
			var tint := PackedColorArray()
			for s in sides + 1:
				var a := TAU * (s % sides) / sides
				var d := Vector3(cos(a) * cos(lift), sin(lift), -sin(a) * cos(lift))
				var bump := 1.0 + 0.36 * noise.get_noise_3d(d.x * 1.9, d.y * 1.4, d.z * 1.9)
				var p := d * bump
				# Flat above and hollow below.
				p.y = p.y * 0.85 if p.y > 0.0 else p.y * 0.5
				row.append(p)
				var bright := lerpf(0.42, 1.0, smoothstep(-0.5, 0.7, p.y)) * (1.0 + (bump - 1.0) * 1.4)
				tint.append(Color(bright, bright, bright * 0.94))
			rows.append(row)
			tints.append(tint)
		k.grid(rows, tints, 1.0, true, 1.0)
		return k.mesh()

	## Two crossed sprays, one metre high, lit as if they were one cushion.
	static func _spray() -> ArrayMesh:
		var k := Kit.new()
		for turn in [0.0, PI * 0.5]:
			var x := Vector3(cos(turn), 0.0, sin(turn)) * 0.5
			var first := k.points.size()
			k.corner(-x - Vector3.UP * 0.05, (Vector3.UP - x).normalized(), Color(0.72, 0.72, 0.7), Vector2(0, 1))
			k.corner(x - Vector3.UP * 0.05, (Vector3.UP + x).normalized(), Color(0.72, 0.72, 0.7), Vector2(1, 1))
			k.corner(x + Vector3.UP * 0.95, (Vector3.UP + x).normalized(), Color.WHITE, Vector2(1, 0))
			k.corner(-x + Vector3.UP * 0.95, (Vector3.UP - x).normalized(), Color.WHITE, Vector2(0, 0))
			k.index.append_array(PackedInt32Array([first, first + 2, first + 1, first, first + 3, first + 2]))
		return k.mesh()

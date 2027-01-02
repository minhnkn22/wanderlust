extends RefCounted
## Ragged Point: the lodge on the headland, the gate to Big Sur, and the bluff trail out to the overlook.
##
##   attraction.gd calls `build(root, cfg, ground_y)`. Where things stand is said once, in
##   data/story/attractions/ragged_point.json, which also says what one runs into. This file only says how they look.
##
## The survey's headland rises to 1.2 m above this frame's zero just behind the shoulder and falls gently from there, so the lodge stands on a
## stone plinth with its floor at 1.3 m. The building, the gate and the trees are invented; nothing here was measured from the real inn.

const Shared := preload("res://story/places/attractions/piedras_blancas_visual.gd")
const Kit := Shared.Kit
const Land := Shared.Land

const DECK := 1.3 # the lodge's floor and verandas
const LOOK := 0.5 # the overlook's planks
# The lodge's walls, x and z, and its roof: eaves, ridge, and how steep.
const WEST := -12.6
const EAST := -3.6
const NORTH := 5.2
const SOUTH := 12.2
const EAVES := 3.72
const RIDGE_Z := 9.2
const RUN := 5.9
const PITCH := 0.44
const ROOF_WEST := -12.95
const ROOF_EAST := -0.35

const REDWOOD := Color("8f4f34")
const BEAM := Color("5d3b29")
const PLANK := Color("94826d")
const SILVER := Color("a39b8f")
const CEDAR := Color("8d7861")
const SHAKE := Color("7d6a57")
const MORTAR := Color("5e5850")
const GRAVEL := Color("a08f74")
const PINE := Color("b08a60") # the boards one looks up at
const STONES: Array[Color] = [Color("8a8378"), Color("6f6b66"), Color("9c8f7c"), Color("7a6a5a"), Color("a59c8e"), Color("5f6265"), Color("86705c")]

var _wood := Kit.new(31)
var _stone := Kit.new(32)
var _ground := Kit.new(33)
var _leaf := Kit.new(34)
var _paint := Kit.new(35)
var _metal := Kit.new(36)
var _glow := Kit.new(37)
var _text := Kit.new(38)
var _land: Land
var _rng := RandomNumberGenerator.new()


static func build(root: Node3D, cfg: Dictionary, ground_y: Callable) -> Array:
	return new()._build(root, cfg, ground_y)


func _build(root: Node3D, cfg: Dictionary, ground_y: Callable) -> Array:
	_rng.seed = 114
	_land = Land.new(Rect2(-18.0, -5.0, 36.0, 40.0), ground_y, Vector2(2.0, 0.5))
	_entry(cfg.decks)
	_plinth()
	_decks()
	_walls()
	_roof()
	_portico()
	_veranda(cfg)
	_chimney(Vector3(-13.25, 0, 9.2))
	_lawn()
	_trail(cfg.trail)
	_arch(Vector3(cfg.arch.at[0], 0, cfg.arch.at[1]), cfg.arch.half)
	_overlook(cfg)
	for t: Dictionary in cfg.get("trees", []): _cypress(t)
	for h: Array in cfg.get("hedges", []): _hedge(h)
	for b: Array in cfg.get("bollards", []): _bollard(b[0], b[1])
	_cairn(cfg.cairn[0], cfg.cairn[1])
	_flowers()

	_wood.show(root, "Timber", Kit.wood(0.86))
	_stone.show(root, "Stone", Kit.matt(0.93))
	_ground.show(root, "Trail", Kit.matt(0.98), false)
	_leaf.show(root, "Foliage", Kit.leaves())
	_paint.show(root, "Painted", Kit.matt(0.75))
	_metal.show(root, "Iron", Kit.metal(0.5))
	_text.show(root, "Lettering", Kit.matt(0.7), false)
	var lit := Kit.glow()
	_glow.show(root, "Windows", lit, false)
	return [lit]


static func _roof_y(z: float) -> float: return EAVES + (RUN - absf(z - RIDGE_Z)) * PITCH


func _post(x: float, z: float, low: float, high: float, wide: float, ink := BEAM) -> void:
	_wood.box(Transform3D(Basis.IDENTITY, Vector3(x, (low + high) * 0.5, z)), Vector3(wide, high - low, wide), ink)


# -- Up from the highway --

func _entry(decks: Array) -> void:
	for k in 2:
		var d: Dictionary = decks[k]
		var long: float = d.z1 - d.z0
		var tilt := -atan2(d.y1 - d.y, long)
		var n := roundi(long / 0.19)
		for i in n:
			var t := (i + 0.5) / n
			_wood.box(Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(0, lerpf(d.y, d.y1, t) - 0.024, d.z0 + long * t)), Vector3(6.0, 0.045, long / n / cos(tilt) - 0.01), PLANK, 0.13)
			if i % 3 == 1: # cleats, for wet shoes
				_wood.box(Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(0, lerpf(d.y, d.y1, t) + 0.008, d.z0 + long * t)), Vector3(5.5, 0.018, 0.035), BEAM)
		for x: float in [-3.0, 3.0]:
			# The sides close down to the bank.
			for i in 4:
				var a := i / 4.0
				var b := (i + 1) / 4.0
				var p := Vector3(x, lerpf(d.y, d.y1, a) + 0.05, d.z0 + long * a)
				var q := Vector3(x, lerpf(d.y, d.y1, b) + 0.05, d.z0 + long * b)
				var deep := minf(_land.at(x, p.z), _land.at(x, q.z)) - 0.25
				_wood.quad(p, q, Vector3(x, deep, q.z), Vector3(x, deep, p.z), CEDAR, Vector3(signf(x), 0, 0), long / 4, 0.3)
				_wood.beam(p, q, 0.11, 0.1, CEDAR)
	# Handrails of peeled poles.
	for x: float in [-3.08, 3.08]:
		var tops: Array[Vector3] = []
		for z: float in [-2.8, -1.15, 0.5, 2.1]:
			var y := lerpf(-1.08, 0.22, (z + 3.0) / 3.2) if z < 0.2 else lerpf(0.22, 0.68, (z - 0.2) / 2.0)
			if x < 0.0 and z > 0.3: continue # here one turns to the lodge
			_post(x, z, _land.at(x, z) - 0.45, y + 1.02, 0.13, CEDAR)
			tops.append(Vector3(x, y + 0.98, z))
		for i in tops.size() - 1:
			for low: float in [0.0, 0.46]:
				_wood.tube([tops[i] - Vector3.UP * low, tops[i + 1] - Vector3.UP * low], [0.045, 0.045], 7, CEDAR.lightened(0.1))
	# A finger post where the two ways part.
	var at := Vector3(3.75, _land.at(3.75, -0.5), -0.5)
	_post(at.x, at.z, at.y - 0.4, at.y + 2.25, 0.15, CEDAR)
	_finger(at + Vector3(0, 1.98, 0), 0.42, "BLUFF TRAIL", 1.0)
	_finger(at + Vector3(0, 1.66, 0), 0.0, "RAGGED POINT INN", -1.0)


## An arm of a sign, read by whoever comes up from the road.
func _finger(at: Vector3, turn: float, words: String, side: float) -> void:
	var on := Transform3D(Basis(Vector3.UP, PI + turn), at)
	var long := 1.25
	# Seen from the road, left is +X.
	var mid := Vector3(-side * 0.3, 0, 0.1)
	_wood.box(on * Transform3D(Basis.IDENTITY, mid), Vector3(long, 0.23, 0.05), REDWOOD)
	var tip := mid + Vector3(-side * long * 0.5, 0, 0)
	for z: float in [-0.025, 0.025]:
		_wood.tri(on * (tip + Vector3(0, 0.115, z)), on * (tip + Vector3(0, -0.115, z)), on * (tip + Vector3(-side * 0.14, 0, z)), REDWOOD, on.basis.z * signf(z))
	_text.write(Shared.TITLE, words, 0.098, on * (mid + Vector3(0, 0, 0.029)), on.basis, Color("f2dfb4"))


# -- River stone --

## A face of rounded stones in mortar. `corner`: its lower left as one looks at it, `along` and `up` its two edges. The mortar follows the ground.
func _rubble(corner: Vector3, along: Vector3, up: Vector3, size := 0.3) -> void:
	var out := along.cross(up).normalized()
	_stone.quad(corner, corner + along, corner + along + up, corner + up, MORTAR, out)
	var wide := along.length()
	var tall := up.length()
	var x_ := along / wide
	var y_ := up / tall
	var y := 0.0
	while y < tall - 0.05:
		var h := minf(size * _rng.randf_range(0.62, 0.95), tall - y)
		if tall - y - h < 0.1: h = tall - y
		var x := 0.0
		while x < wide - 0.03:
			var w := minf(size * _rng.randf_range(0.8, 1.6), wide - x)
			if wide - x - w < 0.12: w = wide - x
			_pebble(corner + x_ * (x + w * 0.5) + y_ * (y + h * 0.5), x_, y_, out, w * 0.49, h * 0.48, _rng.randf_range(0.05, 0.1))
			x += w
		y += h


func _pebble(at: Vector3, x_: Vector3, y_: Vector3, out: Vector3, a: float, b: float, deep: float) -> void:
	var ink := _stone.tint(STONES[_rng.randi() % STONES.size()], 0.1)
	var first := _stone.points.size()
	var turn := _rng.randf() * 0.5
	_stone._corner(at + out * deep, out, ink)
	for ring: Array in [[0.72, 0.8], [1.0, 0.0]]:
		for k in 8:
			var t := TAU * k / 8.0 + turn
			# Squarish, as stones are that were picked to lie in courses.
			var c := signf(cos(t)) * pow(absf(cos(t)), 0.7)
			var s := signf(sin(t)) * pow(absf(sin(t)), 0.7)
			var far: float = ring[0]
			_stone._corner(at + x_ * c * a * far + y_ * s * b * far + out * deep * ring[1], (out * (1.1 if far < 1.0 else 0.35) + x_ * c + y_ * s).normalized(), ink.darkened(0.0 if far < 1.0 else 0.3))
	for k in 8:
		var j := (k + 1) % 8
		_stone.index.append_array([first, first + 1 + j, first + 1 + k])
		_stone.index.append_array([first + 1 + k, first + 1 + j, first + 9 + k, first + 1 + j, first + 9 + j, first + 9 + k])


## The plinth under one edge of the deck, from the planks into the ground. `a` to `b` is left to right as one looks at it.
func _foot(a: Vector2, b: Vector2) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 2.6))
	for i in n:
		var p := a.lerp(b, float(i) / n)
		var q := a.lerp(b, float(i + 1) / n)
		var low := minf(_land.at(p.x, p.y), _land.at(q.x, q.y)) - 0.22
		_rubble(Vector3(p.x, low, p.y), Vector3(q.x - p.x, 0, q.y - p.y), Vector3(0, DECK - 0.06 - low, 0))
	_wood.beam(Vector3(a.x, DECK - 0.07, a.y), Vector3(b.x, DECK - 0.07, b.y), 0.1, 0.15, BEAM)


func _plinth() -> void:
	_foot(Vector2(-13, 14.5), Vector2(-1, 14.5)) # toward the sea
	_foot(Vector2(-1, 14.5), Vector2(-1, 4)) # toward the trail
	_foot(Vector2(-1, 4), Vector2(-2.6, 4))
	_foot(Vector2(-2.6, 4), Vector2(-2.6, 2.9))
	_foot(Vector2(-2.6, 2.9), Vector2(-6.4, 2.9))
	_foot(Vector2(-6.4, 2.9), Vector2(-6.4, 4))
	_foot(Vector2(-6.4, 4), Vector2(-13, 4))
	_foot(Vector2(-13, 4), Vector2(-13, 14.5))
	# Seven steps to the reception, as wide as the collision's slope and as steep.
	for i in 7:
		var z := 1.0 + 1.9 * i / 7.0
		var y := lerpf(0.28, DECK, (i + 1) / 7.0)
		_wood.box(Transform3D(Basis.IDENTITY, Vector3(-4.5, y - 0.03, z + 0.14)), Vector3(3.0, 0.06, 0.31), PLANK, 0.1)
		_stone.box(Transform3D(Basis.IDENTITY, Vector3(-4.5, y - 0.28, z + 0.17)), Vector3(2.9, 0.45, 0.27), MORTAR.lightened(0.14))
	for x: float in [-6.15, -2.85]: # cheeks of the stair
		for i in 3:
			var z := 1.0 + i * 0.64
			var low := _land.at(x, z) - 0.25
			var top := lerpf(0.62, DECK + 0.06, i / 2.0)
			_rubble(Vector3(x + 0.18, low, z), Vector3(-0.36, 0, 0), Vector3(0, top - low, 0), 0.22)
			for s: float in [-1.0, 1.0]:
				_rubble(Vector3(x + s * 0.18, low, z if s < 0.0 else z + 0.64), Vector3(0, 0, 0.64 * -s), Vector3(0, top - low, 0), 0.24)
			_stone.box(Transform3D(Basis.IDENTITY, Vector3(x, top + 0.03, z + 0.32)), Vector3(0.46, 0.07, 0.68), Color("a79d8d"))
	# Three steps down from the cabin door to the grass.
	for i in 3:
		var y := DECK - (i + 1) * 0.11
		var x := -0.8 + i * 0.4
		_stone.box(Transform3D(Basis.IDENTITY, Vector3(x, (y + 0.55) * 0.5, 11.0)), Vector3(0.42, y - 0.55, 2.4), Color("9a9082"))


func _decks() -> void:
	var z := 4.0
	while z < 14.45: # north strip, east veranda, and the long side to the sea
		var from := -13.0 if z < NORTH or z > SOUTH - 0.1 else EAST - 0.05
		var x := from
		var cut := 2.4 + 1.1 * (int(z * 7.0) % 3)
		while x < -1.05:
			var end := minf(x + cut, -1.0)
			if -1.0 - end < 0.8: end = -1.0
			_wood.box(Transform3D(Basis.IDENTITY, Vector3((x + end) * 0.5, DECK - 0.022, z + 0.0905)), Vector3(end - x - 0.008, 0.044, 0.17), PLANK, 0.12)
			x = end
			cut = 3.4
		z += 0.181
	for i in 6: _wood.box(Transform3D(Basis.IDENTITY, Vector3(-4.5, DECK - 0.022, 2.99 + i * 0.183)), Vector3(3.8, 0.044, 0.172), PLANK, 0.12)


# -- The lodge --

## A wall's own frame: x to the right as one looks at it from outside, y up, z outward.
static func _face(out: Vector3, at: Vector3) -> Transform3D: return Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), at)


func _walls() -> void:
	var low := DECK
	# Openings: left, bottom, width, height, panes across, panes up. Left is counted from the wall's middle.
	var mid_x := (WEST + EAST) * 0.5
	var mid_z := (NORTH + SOUTH) * 0.5
	var wide := EAST - WEST
	var deep := SOUTH - NORTH
	_wall(_face(Vector3(0, 0, -1), Vector3(mid_x, low, NORTH)), wide, _roof_y(NORTH) - low, false,
		[[-4.07, 0.0, 1.0, 2.15, 0, 0], [-2.75, 1.0, 1.35, 1.15, 2, 1], [0.0, 0.85, 1.9, 1.5, 3, 2], [2.35, 0.85, 1.5, 1.5, 2, 2]])
	_wall(_face(Vector3(0, 0, 1), Vector3(mid_x, low, SOUTH)), wide, _roof_y(SOUTH) - low, false,
		[[-4.1, 0.5, 2.45, 2.6, 3, 2], [-1.25, 0.04, 2.5, 3.05, 4, 3], [1.65, 0.5, 2.45, 2.6, 3, 2]])
	_wall(_face(Vector3(1, 0, 0), Vector3(EAST, low, mid_z)), deep, 9.0, true,
		[[-3.3, 0.0, 1.0, 2.15, 0, 0], [-1.85, 0.6, 1.9, 1.95, 3, 2], [0.6, 0.6, 2.3, 1.95, 3, 2], [-1.55, 3.05, 1.0, 0.85, 1, 1], [-0.4, 3.05, 1.0, 1.15, 1, 1]])
	_wall(_face(Vector3(-1, 0, 0), Vector3(WEST, low, mid_z)), deep, 9.0, true, [[2.0, 1.0, 1.1, 1.3, 2, 2]])
	for x: float in [WEST, EAST]:
		for z: float in [NORTH, SOUTH]: _post(x, z, DECK - 0.1, _roof_y(z) - 0.02, 0.17)
	_reception()
	_cabin_door()


## Lapped boards, cut round the openings and under the slope of the roof.
func _wall(on: Transform3D, wide: float, tall: float, gable: bool, holes: Array) -> void:
	const ROW := 0.2
	var half := wide * 0.5
	var y := 0.0
	while y < tall:
		var from := -half
		var to := half
		if gable: # how far the roof lets this row go; the ridge is not in the middle of the wall
			var room := RUN - (on.origin.y + y + ROW - EAVES) / PITCH
			if room <= 0.05: break
			var ridge := (on.affine_inverse() * Vector3(on.origin.x, on.origin.y, RIDGE_Z)).x
			from = maxf(from, ridge - room)
			to = minf(to, ridge + room)
		var spans: Array[Vector2] = [Vector2(from, to)]
		for h: Array in holes:
			if h[1] >= y + ROW - 0.02 or h[1] + h[3] <= y + 0.02: continue
			var rest: Array[Vector2] = []
			for s in spans:
				if h[0] > s.x: rest.append(Vector2(s.x, minf(s.y, h[0])))
				if h[0] + h[2] < s.y: rest.append(Vector2(maxf(s.x, h[0] + h[2]), s.y))
			spans = rest
		for s in spans:
			var x := s.x
			while x < s.y - 0.01:
				var end := minf(x + _rng.randf_range(1.6, 3.2), s.y)
				var ink := _wood.tint(REDWOOD, 0.13)
				var top := minf(y + ROW, tall)
				_wood.quad(on * Vector3(x, y, 0.035), on * Vector3(end, y, 0.035), on * Vector3(end, top + 0.02, 0.008), on * Vector3(x, top + 0.02, 0.008), ink, on.basis.z, end - x, ROW)
				_wood.quad(on * Vector3(x, y, 0.0), on * Vector3(end, y, 0.0), on * Vector3(end, y, 0.035), on * Vector3(x, y, 0.035), ink.darkened(0.5), Vector3.DOWN, end - x, 0.03)
				x = end
		y += ROW
	for h: Array in holes:
		if h[4] > 0: _window(on, h)


func _window(on: Transform3D, h: Array) -> void:
	var w: float = h[2]
	var t: float = h[3]
	var mid := on * Transform3D(Basis.IDENTITY, Vector3(h[0] + w * 0.5, h[1] + t * 0.5, 0))
	# The room behind, painted in the glass: dim floor, lamplit wall, curtains drawn to the sides.
	var bands := [[-0.5, -0.2, Color("b87a44"), Color("eda35a")], [-0.2, 0.15, Color("eda35a"), Color("ffcb82")], [0.15, 0.5, Color("ffcb82"), Color("e0a05c")]]
	for b: Array in bands:
		_glow.quad(mid * Vector3(-w * 0.5, t * b[0], -0.03), mid * Vector3(w * 0.5, t * b[0], -0.03), mid * Vector3(w * 0.5, t * b[1], -0.03), mid * Vector3(-w * 0.5, t * b[1], -0.03), b[2], mid.basis.z)
		for k: int in [-1, -2]: _glow.colours[_glow.colours.size() + k] = b[3] # the upper edge
	if w > 1.2:
		for s: float in [-1.0, 1.0]:
			for k in 4:
				var x := s * (w * 0.5 - 0.05 - k * 0.07)
				_glow.quad(mid * Vector3(x - 0.035, -t * 0.5, -0.022), mid * Vector3(x + 0.035, -t * 0.5, -0.022), mid * Vector3(x + 0.03, t * 0.5, -0.022), mid * Vector3(x - 0.03, t * 0.5, -0.022), Color("cf9460") if k % 2 else Color("b57d4e"), mid.basis.z)
		# A lamp on a table.
		var x := w * (0.2 if int(absf(h[0]) * 10.0) % 2 else -0.18)
		_glow.quad(mid * Vector3(x - 0.15, -t * 0.12, -0.018), mid * Vector3(x + 0.15, -t * 0.12, -0.018), mid * Vector3(x + 0.09, t * 0.03, -0.018), mid * Vector3(x - 0.09, t * 0.03, -0.018), Color("fff0c8"), mid.basis.z)
		_glow.quad(mid * Vector3(x - 0.02, -t * 0.3, -0.018), mid * Vector3(x + 0.02, -t * 0.3, -0.018), mid * Vector3(x + 0.02, -t * 0.12, -0.018), mid * Vector3(x - 0.02, -t * 0.12, -0.018), Color("7a3d1c"), mid.basis.z)
	for s: float in [-1.0, 1.0]:
		_wood.box(mid * Transform3D(Basis.IDENTITY, Vector3(s * (w * 0.5 + 0.035), 0, 0.02)), Vector3(0.11, t + 0.16, 0.1), BEAM)
		_wood.box(mid * Transform3D(Basis.IDENTITY, Vector3(0, s * (t * 0.5 + 0.035), 0.02)), Vector3(w + 0.06, 0.11, 0.1), BEAM)
	_wood.box(mid * Transform3D(Basis.IDENTITY, Vector3(0, -t * 0.5 - 0.1, 0.07)), Vector3(w + 0.26, 0.05, 0.15), BEAM.lightened(0.1))
	for k in range(1, h[4]): _wood.box(mid * Transform3D(Basis.IDENTITY, Vector3(-w * 0.5 + w * k / h[4], 0, 0.0)), Vector3(0.05, t, 0.05), BEAM)
	for k in range(1, h[5]): _wood.box(mid * Transform3D(Basis.IDENTITY, Vector3(0, -t * 0.5 + t * (0.72 if h[5] == 2 else float(k) / h[5]), 0.0)), Vector3(w, 0.045, 0.05), BEAM)


func _door(on: Transform3D, ink: Color, dutch: bool) -> void:
	for s: float in [-1.0, 1.0]: _wood.box(on * Transform3D(Basis.IDENTITY, Vector3(s * 0.52, 1.1, 0.02)), Vector3(0.12, 2.24, 0.12), BEAM)
	_wood.box(on * Transform3D(Basis.IDENTITY, Vector3(0, 2.2, 0.02)), Vector3(1.24, 0.14, 0.13), BEAM)
	for k in 5: _wood.box(on * Transform3D(Basis.IDENTITY, Vector3(-0.37 + k * 0.185, 1.07, -0.03)), Vector3(0.18, 2.14, 0.05), ink, 0.1)
	for y: float in [0.3, 1.02, 1.95]: _wood.box(on * Transform3D(Basis.IDENTITY, Vector3(0, y, 0.005)), Vector3(0.9, 0.13, 0.03), ink.darkened(0.12))
	if dutch: _wood.box(on * Transform3D(Basis.IDENTITY, Vector3(0, 1.1, 0.06)), Vector3(0.98, 0.04, 0.2), PLANK)
	for s: float in [-1.0, 1.0]:
		_glow.quad(on * Vector3(s * 0.2 - 0.16, 1.24, 0.004), on * Vector3(s * 0.2 + 0.16, 1.24, 0.004), on * Vector3(s * 0.2 + 0.16, 1.84, 0.004), on * Vector3(s * 0.2 - 0.16, 1.84, 0.004), Color("ffbe6c"), on.basis.z)
		_wood.box(on * Transform3D(Basis.IDENTITY, Vector3(s * 0.2, 1.54, 0.01)), Vector3(0.33, 0.03, 0.02), ink)
	_metal.ball(on * Transform3D(Basis.from_scale(Vector3(0.032, 0.032, 0.032)), Vector3(0.38, 0.98, 0.05)), 9, 6, Color("c59a4c"))
	_metal.box(on * Transform3D(Basis.IDENTITY, Vector3(0.38, 0.98, 0.022)), Vector3(0.06, 0.2, 0.012), Color("8c6b34"))
	_paint.box(on * Transform3D(Basis.IDENTITY, Vector3(0, 0.012, 0.52)), Vector3(0.95, 0.022, 0.55), Color("6a5136"))


func _reception() -> void:
	# The door stands at x -4.5, before the desk; the hole in the wall is its own.
	var on := _face(Vector3(0, 0, -1), Vector3(-4.53, DECK, NORTH))
	_door(on, Color("2f5a52"), true)
	_plaque(on * Transform3D(Basis.IDENTITY, Vector3(0, 2.5, 0.06)), Vector2(1.5, 0.3), "RECEPTION", 0.14)
	# A shelf under the office window: bell, guest book, a jar of matches.
	var shelf := _face(Vector3(0, 0, -1), Vector3(-6.03, DECK + 0.96, NORTH))
	_wood.box(shelf * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.2)), Vector3(1.6, 0.06, 0.38), PLANK.lightened(0.05))
	for x: float in [-0.65, 0.65]: _wood.beam(shelf * Vector3(x, -0.42, 0.03), shelf * Vector3(x, -0.03, 0.33), 0.06, 0.07, BEAM)
	_metal.lathe(shelf * Transform3D(Basis.IDENTITY, Vector3(0.45, 0.03, 0.22)), [Vector2(0.055, 0.0), Vector2(0.055, 0.012), Vector2(0.05, 0.03), Vector2(0.03, 0.052), Vector2(0.008, 0.06), Vector2(0.008, 0.075)], 12, Color("d0a24c"))
	_paint.box(shelf * Transform3D(Basis(Vector3.UP, 0.2), Vector3(-0.15, 0.045, 0.2)), Vector3(0.34, 0.03, 0.24), Color("f0e8d4"), 0.0)
	_paint.box(shelf * Transform3D(Basis(Vector3.UP, 0.2), Vector3(-0.15, 0.033, 0.2)), Vector3(0.37, 0.02, 0.27), Color("6d2f26"), 0.0)
	# The keys, each on its hook.
	var rack := _face(Vector3(0, 0, -1), Vector3(-3.42, DECK + 1.55, NORTH - 0.06))
	rack.origin.x = -3.78
	_wood.box(rack, Vector3(0.24, 0.62, 0.04), BEAM.lightened(0.15))
	for k in 8:
		var p := Vector3(-0.055 + 0.11 * (k % 2), 0.22 - 0.14 * (k / 2), 0.03)
		_metal.box(rack * Transform3D(Basis.IDENTITY, p), Vector3(0.018, 0.07, 0.008), Color("c8a050"))
		_paint.box(rack * Transform3D(Basis.IDENTITY, p + Vector3(0, -0.045, 0.004)), Vector3(0.035, 0.045, 0.008), Color("9c3d2c"))


func _cabin_door() -> void:
	var on := _face(Vector3(1, 0, 0), Vector3(EAST, DECK, 11.5))
	_door(on, Color("7c2f26"), false)
	_plaque(on * Transform3D(Basis.IDENTITY, Vector3(0, 2.5, 0.06)), Vector2(1.0, 0.27), "CABIN 1", 0.12)
	_lantern(on * Vector3(0.0, 2.0, 0.24) + Vector3(0, 0, -0.82), true)
	# Boots left out to dry and a lavender pot.
	_pot(Vector3(-3.3, DECK, 10.55), 0.17)


func _plaque(on: Transform3D, size: Vector2, words: String, high: float) -> void:
	_wood.box(on, Vector3(size.x, size.y, 0.05), BEAM.darkened(0.15))
	_paint.box(on * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.024)), Vector3(size.x - 0.07, size.y - 0.07, 0.008), Color("23463f"), 0.0)
	_text.write(Shared.TITLE, words, high, on * Vector3(0, 0, 0.031), on.basis, Color("f2dfb4"))


func _lantern(at: Vector3, bracket := false) -> void:
	var iron := Color("33302c")
	_metal.lathe(Transform3D(Basis.IDENTITY, at), [Vector2(0.12, 0.13), Vector2(0.11, 0.15), Vector2(0.05, 0.22), Vector2(0.015, 0.26)], 8, iron)
	_metal.lathe(Transform3D(Basis.IDENTITY, at), [Vector2(0.03, -0.17), Vector2(0.085, -0.15), Vector2(0.085, -0.125)], 8, iron)
	_glow.lathe(Transform3D(Basis.IDENTITY, at), [Vector2(0.066, -0.125), Vector2(0.082, 0.0), Vector2(0.074, 0.13)], 8, Color("ffcf8a"))
	for k in 4:
		var d := Vector3(cos(TAU * k / 4.0), 0, sin(TAU * k / 4.0)) * 0.088
		_metal.beam(at + d + Vector3.UP * -0.13, at + d + Vector3.UP * 0.14, 0.012, 0.012, iron)
	if bracket: _metal.beam(at + Vector3(0, 0.27, 0), at + Vector3(-0.24, 0.27, 0), 0.02, 0.03, iron)
	else: _metal.beam(at + Vector3(0, 0.25, 0), at + Vector3(0, 0.62, 0), 0.012, 0.012, iron)


# -- The roof --

## Hand-split shakes on one slope. `corner`: left end of the eave as one looks at the slope. `keep` says whether one is laid at a point.
func _shakes(corner: Vector3, along: Vector3, up: Vector3, keep := Callable()) -> void:
	var out := along.cross(up).normalized()
	var wide := along.length()
	var x_ := along / wide
	var rows := maxi(3, roundi(up.length() / 0.3))
	for r in rows:
		var x := 0.0
		while x < wide - 0.02:
			var w := minf(_rng.randf_range(0.2, 0.42), wide - x)
			var foot := corner + x_ * x + up * ((r - 0.16 * _rng.randf()) / rows) + out * 0.045
			if keep.is_valid() and not keep.call(foot + x_ * w * 0.5 + up * (0.5 / rows)):
				x += w
				continue
			var head := corner + x_ * x + up * minf((r + 1.15) / rows, 1.0) + out * (0.006 if r < rows - 1 else 0.03)
			var ink := _wood.tint(SHAKE.lerp(SILVER, _rng.randf_range(0.0, 0.5)), 0.16)
			var span := x_ * (w - 0.01)
			_wood.quad(foot, foot + span, head + span, head, ink, out, 0.32, w, true)
			_wood.quad(foot - out * 0.045, foot + span - out * 0.045, foot + span, foot, ink.darkened(0.45), -up.normalized(), w, 0.03)
			x += w


func _slope(corner: Vector3, along: Vector3, up: Vector3, lining := PINE) -> void:
	var out := along.cross(up).normalized()
	for s: float in [1.0, -1.0]: # sheathing: seen from below, and no sun comes through from above
		var by := out * (-0.01 if s > 0.0 else -0.05)
		_wood.quad(corner + by, corner + along + by, corner + along + up + by, corner + up + by, lining, out * s, along.length(), up.length())


func _roof() -> void:
	var wide := ROOF_EAST - ROOF_WEST
	var high := RUN * PITCH
	var slopes := [
		[Vector3(ROOF_EAST, EAVES, RIDGE_Z - RUN), Vector3(-wide, 0, 0), Vector3(0, high, RUN)],
		[Vector3(ROOF_WEST, EAVES, RIDGE_Z + RUN), Vector3(wide, 0, 0), Vector3(0, high, -RUN)]]
	for s: Array in slopes:
		_slope(s[0], s[1], s[2])
		_shakes(s[0], s[1], s[2])
		var out: float = -signf(s[2].z)
		var z: float = s[0].z
		_wood.beam(Vector3(ROOF_WEST, EAVES - 0.06, z + out * 0.02), Vector3(ROOF_EAST, EAVES - 0.06, z + out * 0.02), 0.05, 0.2, BEAM)
		var x := ROOF_WEST + 0.45 # rafter tails
		while x < ROOF_EAST:
			_wood.beam(Vector3(x, EAVES - 0.13, z - out * 0.02), Vector3(x, EAVES - 0.13 + 2.0 * PITCH, z - out * 2.0), 0.08, 0.14, BEAM)
			x += 0.92
		for edge: float in [ROOF_WEST, ROOF_EAST]:
			_wood.beam(Vector3(edge, EAVES - 0.05, z), Vector3(edge, EAVES + high - 0.05, RIDGE_Z), 0.07, 0.26, BEAM)
	_wood.beam(Vector3(ROOF_WEST - 0.03, EAVES + high + 0.05, RIDGE_Z), Vector3(ROOF_EAST + 0.03, EAVES + high + 0.05, RIDGE_Z), 0.3, 0.07, SHAKE.darkened(0.2))
	# The open truss that looks down the trail.
	var x := -0.95
	var tie := 4.34
	_wood.beam(Vector3(x, tie, RIDGE_Z - 4.35), Vector3(x, tie, RIDGE_Z + 4.35), 0.2, 0.26, BEAM)
	_post(x, RIDGE_Z, tie, EAVES + high - 0.1, 0.2)
	for s: float in [-1.0, 1.0]:
		_wood.beam(Vector3(x, tie + 0.1, RIDGE_Z + s * 0.15), Vector3(x, _roof_y(RIDGE_Z + s * 2.3) - 0.15, RIDGE_Z + s * 2.3), 0.15, 0.17, BEAM)
		_wood.beam(Vector3(x, EAVES + 0.05, RIDGE_Z + s * (RUN - 0.4)), Vector3(x, EAVES + high - 0.17, RIDGE_Z), 0.18, 0.2, BEAM)
	# A ring of spokes in its middle: the sun going down.
	for k in 7:
		var a := PI * k / 6.0
		_wood.beam(Vector3(x + 0.03, tie + 0.13, RIDGE_Z), Vector3(x + 0.03, tie + 0.13 + sin(a) * 0.62, RIDGE_Z + cos(a) * 0.95), 0.06, 0.06, Color("b5713d"))


func _portico() -> void:
	const X := -4.5
	const HALF := 2.3
	const LOW := 3.86
	const RISE := 1.15
	const FRONT := 2.25
	const BACK := 6.3
	var above := func(p: Vector3) -> bool: return p.y > _roof_y(p.z) - 0.04 or p.z < RIDGE_Z - RUN
	for s: float in [-1.0, 1.0]:
		var corner := Vector3(X + s * HALF, LOW, FRONT if s < 0.0 else BACK)
		var along := Vector3(0, 0, (BACK - FRONT) * -s)
		var up := Vector3(-s * HALF, RISE, 0)
		_shakes(corner, along, up, above)
		# The lining ends where it meets the great roof, along the valley.
		var out := Vector3(s * RISE, HALF, 0).normalized()
		var meet_low := RIDGE_Z - RUN + (LOW - EAVES) / PITCH
		var meet_high := RIDGE_Z - RUN + (LOW + RISE - EAVES) / PITCH
		for n: float in [1.0, -1.0]:
			_wood.quad(Vector3(X + s * HALF, LOW - 0.02, FRONT), Vector3(X, LOW + RISE - 0.02, FRONT), Vector3(X, LOW + RISE - 0.02, meet_high), Vector3(X + s * HALF, LOW - 0.02, meet_low), PINE, out * n, 2.6, 3.0)
		_wood.beam(Vector3(X + s * (HALF + 0.04), LOW - 0.05, FRONT), Vector3(X, LOW + RISE - 0.02, FRONT), 0.08, 0.24, BEAM)
		# Its columns, peeled trunks on stone.
		var px := X + s * 1.72
		_pier(Vector3(px, DECK, 3.12), 0.24, 0.62)
		_wood.tube([Vector3(px, DECK + 0.6, 3.12), Vector3(px, LOW + 0.02, 3.12)], [0.135, 0.115], 11, CEDAR.lerp(REDWOOD, 0.35))
		_wood.beam(Vector3(px, LOW + 0.1, FRONT + 0.1), Vector3(px, LOW + 0.1, 5.2), 0.18, 0.22, BEAM)
		_wood.beam(Vector3(px, LOW - 0.72, 3.12), Vector3(px - s * 0.7, LOW + 0.05, 3.12), 0.1, 0.13, BEAM)
	_wood.beam(Vector3(X - 2.0, LOW + 0.13, 3.12), Vector3(X + 2.0, LOW + 0.13, 3.12), 0.2, 0.26, BEAM)
	_post(X, 3.12, LOW + 0.2, LOW + RISE - 0.05, 0.16)
	_wood.beam(Vector3(X, LOW + RISE + 0.05, FRONT - 0.02), Vector3(X, LOW + RISE + 0.05, BACK), 0.24, 0.06, SHAKE.darkened(0.2))
	# The name of the house, over the stair and toward the highway.
	var sign := _face(Vector3(0, 0, -1), Vector3(X, LOW + 0.28, FRONT + 0.06))
	_wood.box(sign, Vector3(2.5, 0.5, 0.07), BEAM.darkened(0.2))
	_paint.box(sign * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.034)), Vector3(2.4, 0.4, 0.01), Color("23463f"), 0.0)
	_text.write(Shared.TITLE, "RAGGED POINT INN", 0.19, sign * Vector3(0, 0.055, 0.042), sign.basis, Color("f5e2b6"))
	_text.write(Shared.WORDS, "Gateway to Big Sur", 0.088, sign * Vector3(0, -0.125, 0.042), sign.basis, Color("e0b272"))
	for s: float in [-1.0, 1.0]: _metal.beam(sign * Vector3(s * 1.05, 0.24, 0), sign * Vector3(s * 1.05, 0.34, 0.0), 0.02, 0.02, Color("33302c"))
	_lantern(Vector3(X, 3.28, 2.72))


func _pier(at: Vector3, half: float, tall: float) -> void:
	for out: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]:
		var on := _face(out, at + out * half)
		_rubble(on * Vector3(-half, 0, 0), on.basis.x * half * 2.0, Vector3(0, tall, 0), 0.2)
	_stone.box(Transform3D(Basis.IDENTITY, at + Vector3(0, tall + 0.02, 0)), Vector3(half * 2 + 0.12, 0.06, half * 2 + 0.12), Color("a79d8d"))


func _veranda(cfg: Dictionary) -> void:
	var posts := [[-12.75, 14.25], [-9.85, 14.25], [-6.95, 14.25], [-4.05, 14.25], [-0.95, 14.25], [-0.95, 12.35], [-0.95, 9.6], [-0.95, 6.9], [-0.95, 4.2], [-12.75, 4.2], [-9.3, 4.2]]
	for p: Array in posts:
		var on_gable: bool = p[0] > -1.0
		var top := 4.24 if on_gable and absf(p[1] - RIDGE_Z) < 4.4 else _roof_y(p[1]) - 0.12
		_pier(Vector3(p[0], DECK, p[1]), 0.19, 0.42)
		_wood.tube([Vector3(p[0], DECK + 0.42, p[1]), Vector3(p[0], top, p[1])], [0.11, 0.095], 9, CEDAR.lerp(REDWOOD, 0.35))
		for s: float in [-1.0, 1.0]:
			var way := Vector3(0, 0, s) if on_gable else Vector3(s, 0, 0)
			if (on_gable and (p[1] + s > 14.5 or p[1] + s < 4.0)) or (not on_gable and p[0] + s < -13.0): continue
			_wood.beam(Vector3(p[0], top - 0.62, p[1]), Vector3(p[0], top - 0.06, p[1]) + way * 0.55, 0.08, 0.1, BEAM)
	for z: float in [14.25, 4.2]:
		_wood.beam(Vector3(-12.95, _roof_y(z) - 0.1, z), Vector3(-0.5 if z > 10.0 else -7.0, _roof_y(z) - 0.1, z), 0.16, 0.2, BEAM)
	_wood.beam(Vector3(-2.0, _roof_y(4.2) - 0.1, 4.2), Vector3(-0.5, _roof_y(4.2) - 0.1, 4.2), 0.16, 0.2, BEAM)
	for r: Array in cfg.rails: _rail(Vector2(r[0], r[1]), Vector2(r[2], r[3]))
	_lantern(Vector3(-7.9, 3.3, 13.4))
	for c: Array in cfg.chairs: _chair(Vector3(c[0], DECK, c[1]), 0.14 if c[0] < -8.8 else -0.14)
	var table := Vector3(-8.85, DECK, 13.5) # a stump, two mugs and the book nobody finished
	_wood.tube([table, table + Vector3(0, 0.44, 0)], [0.2, 0.19], 13, CEDAR)
	for x: float in [-0.08, 0.09]: _paint.lathe(Transform3D(Basis.IDENTITY, table + Vector3(x, 0.44, 0.06)), [Vector2(0.036, 0.0), Vector2(0.04, 0.09), Vector2(0.034, 0.09), Vector2(0.03, 0.02)], 10, Color("dcd2bd") if x < 0.0 else Color("3d6b74"))
	_paint.box(Transform3D(Basis(Vector3.UP, 0.4), table + Vector3(0.02, 0.455, -0.08)), Vector3(0.15, 0.025, 0.2), Color("8c3b2d"))
	for p: Array in [[-12.3, 13.9], [-1.5, 13.9], [-1.5, 4.55], [-2.95, 4.6], [-6.95, 4.65]]: _pot(Vector3(p[0], DECK, p[1]), 0.2)


## Peeled poles between square posts, a wire-thin cross of saplings in each bay.
func _rail(a: Vector2, b: Vector2) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 1.9))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		_post(p.x, p.y, DECK - 0.03, DECK + 1.04, 0.1, CEDAR)
	for i in n:
		var p := a.lerp(b, float(i) / n)
		var q := a.lerp(b, float(i + 1) / n)
		var p3 := Vector3(p.x, DECK, p.y)
		var q3 := Vector3(q.x, DECK, q.y)
		for y: float in [0.16, 0.88]: _wood.tube([p3 + Vector3.UP * y, q3 + Vector3.UP * y], [0.036, 0.036], 7, CEDAR.lightened(0.08))
		_wood.beam(p3 + Vector3.UP * 1.03, q3 + Vector3.UP * 1.03, 0.15, 0.05, PLANK)
		if p.distance_to(q) > 1.0:
			_wood.tube([p3 + Vector3.UP * 0.2, q3 + Vector3.UP * 0.84], [0.022, 0.02], 6, CEDAR)
			_wood.tube([p3 + Vector3.UP * 0.84, q3 + Vector3.UP * 0.2], [0.02, 0.022], 6, CEDAR)


## The slatted kind with arms wide enough for a mug, turned to the water.
func _chair(at: Vector3, yaw: float) -> void:
	var on := Transform3D(Basis(Vector3.UP, yaw), at)
	var ink := Color("a9573a")
	for x: float in [-0.3, 0.3]:
		_wood.beam(on * Vector3(x, 0.02, -0.42), on * Vector3(x, 0.36, 0.34), 0.035, 0.11, ink)
		_wood.box(on * Transform3D(Basis.IDENTITY, Vector3(x * 1.1, 0.29, 0.33)), Vector3(0.04, 0.58, 0.1), ink)
		_wood.box(on * Transform3D(Basis.IDENTITY, Vector3(x * 1.17, 0.59, 0.02)), Vector3(0.14, 0.025, 0.78), ink)
	for k in 5: _wood.beam(on * Vector3(-0.3, 0.40 - k * 0.055, 0.32 - k * 0.125), on * Vector3(0.3, 0.40 - k * 0.055, 0.32 - k * 0.125), 0.11, 0.022, ink)
	for k in 5:
		var x := (k - 2) * 0.115
		_wood.beam(on * Vector3(x * 0.85, 0.16, -0.24), on * Vector3(x * 1.15, 0.99 - absf(k - 2) * 0.045, -0.56), 0.105, 0.02, ink)
	_wood.beam(on * Vector3(-0.3, 0.56, -0.41), on * Vector3(0.3, 0.56, -0.41), 0.03, 0.07, ink)


func _pot(at: Vector3, r: float) -> void:
	_paint.lathe(Transform3D(Basis.IDENTITY, at), [Vector2(r * 0.68, 0.0), Vector2(r * 0.95, r * 1.5), Vector2(r * 1.08, r * 1.5), Vector2(r * 1.08, r * 1.75), Vector2(r * 0.9, r * 1.75), Vector2(r * 0.88, r * 1.6)], 13, _paint.tint(Color("a8583a")))
	for k in 46:
		var a := _rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.1, 1.0) * r
		_stalk(at + Vector3(0, r * 1.55, 0) + out * 0.7, out * 0.9 + Vector3(0, _rng.randf_range(0.22, 0.42), 0), Color("7a8a62"), Color("7e62a8") if k % 3 else Color("9d83c4"))


func _chimney(at: Vector3) -> void:
	var low := minf(_land.at(at.x - 0.5, at.z - 1.0), _land.at(at.x - 0.5, at.z + 1.0)) - 0.3
	for part: Array in [[low, 4.3, 0.55, 0.95], [4.3, 7.15, 0.45, 0.62]]:
		for side: Array in [[Vector3.LEFT, part[2], part[3]], [Vector3.RIGHT, part[2], part[3]], [Vector3.BACK, part[3], part[2]], [Vector3.FORWARD, part[3], part[2]]]:
			if side[0] == Vector3.RIGHT and part[0] < 4.0: continue # against the house
			var on := _face(side[0], Vector3(at.x, part[0], at.z) + side[0] * side[1])
			_rubble(on * Vector3(-side[2], 0, 0), on.basis.x * side[2] * 2.0, Vector3(0, part[1] - part[0], 0), 0.34)
	_stone.box(Transform3D(Basis.IDENTITY, Vector3(at.x, 4.33, at.z)), Vector3(1.2, 0.1, 2.0), Color("a79d8d"))
	_stone.box(Transform3D(Basis.IDENTITY, Vector3(at.x, 7.2, at.z)), Vector3(1.12, 0.12, 1.46), Color("a79d8d"))
	for z: float in [-0.3, 0.3]: _paint.lathe(Transform3D(Basis.IDENTITY, Vector3(at.x, 7.24, at.z + z)), [Vector2(0.17, 0.0), Vector2(0.14, 0.34), Vector2(0.17, 0.36), Vector2(0.17, 0.42), Vector2(0.11, 0.42), Vector2(0.1, 0.2)], 12, Color("9a5238"))


# -- The trail and its gate --

## The inn's grass, mown by the wind: green about the house, straw toward the edge, and gone under the bluff's own ground at its rim.
func _lawn() -> void:
	const WIDE := 20
	const DEEP := 58
	var at := PackedVector3Array()
	var tone := PackedColorArray()
	for k in DEEP + 1:
		for j in WIDE + 1:
			var x := -16.5 + j * 1.65
			var z := 0.7 + k * 0.5
			var edge := minf(minf(x + 16.5, 16.5 - x), minf(z - 0.7, 29.7 - z)) + sin(x * 0.8 + z * 0.5) * 0.6
			at.append(Vector3(x, _land.at(x, z) + lerpf(-0.1, 0.035, smoothstep(0.0, 1.8, edge)), z))
			var dry := clampf(0.2 + 0.6 * smoothstep(13.0, 28.0, z) + 0.3 * sin(x * 0.7 + z * 0.3) * sin(z * 0.9 - x * 0.4) + _rng.randf_range(-0.1, 0.1), 0.0, 1.0)
			tone.append(Color("565c38").lerp(Color("80754e"), dry).lerp(Color("4a4230"), 1.0 - smoothstep(0.9, 2.4, edge)))
	_ground.sheet(at, tone, WIDE + 1)


func _trail(way: Array) -> void:
	var line := Kit.smooth(way.map(func(p): return Vector3(p[0], 0, p[1])), 34)
	const HALF := 1.15
	var cloth := PackedVector3Array()
	var tone := PackedColorArray()
	var rims := [[], []]
	for i in line.size():
		var ahead: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var left := Vector3.UP.cross(ahead)
		for k in 7: # rows run toward +Z and their points toward +X, as `sheet` wants them
			var s := (k / 3.0 - 1.0) * HALF
			var p: Vector3 = line[i] + left * s
			p.y = _land.at(p.x, p.z) + 0.065 + 0.02 * (1.0 - absf(s) / HALF)
			cloth.append(p)
			tone.append(_ground.tint(GRAVEL.darkened(0.14 if k == 2 or k == 4 else 0.0), 0.1))
		for e in 2:
			var p: Vector3 = line[i] + left * (HALF + 0.05) * (1.0 if e else -1.0)
			p.y = _land.at(p.x, p.z) + 0.05
			rims[e].append(p)
	_ground.sheet(cloth, tone, 7)
	for e in 2:
		for i in range(0, line.size() - 1, 2):
			_wood.beam(rims[e][i], rims[e][mini(i + 2, line.size() - 1)], 0.13, 0.17, CEDAR, 0.14)
	for i in 170: # loose stones
		var p: Vector3 = line[_rng.randi() % line.size()] + Vector3(_rng.randf_range(-1.0, 1.0), 0, _rng.randf_range(-0.3, 0.3))
		p.y = _land.at(p.x, p.z) + 0.085
		var r := _rng.randf_range(0.015, 0.045)
		_ground.ball(Transform3D(Basis(Vector3.UP, _rng.randf() * 3.0).scaled_local(Vector3(r, r * 0.6, r * 0.8)), p), 5, 3, _ground.tint(STONES[i % STONES.size()], 0.12))


func _arch(at: Vector3, half: float) -> void:
	var tall := 3.55
	var base := minf(_land.at(at.x - half, at.z), _land.at(at.x + half, at.z))
	for s: float in [-1.0, 1.0]:
		var x := at.x + s * half
		var g := _land.at(x, at.z)
		for out: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]:
			var on := _face(out, Vector3(x, g - 0.25, at.z) + out * 0.34)
			_rubble(on * Vector3(-0.34, 0, 0), on.basis.x * 0.68, Vector3(0, 0.95, 0), 0.24)
		_stone.box(Transform3D(Basis.IDENTITY, Vector3(x, g + 0.73, at.z)), Vector3(0.82, 0.08, 0.82), Color("a79d8d"))
		for z: float in [-0.17, 0.17]:
			_wood.tube([Vector3(x, g + 0.7, at.z + z), Vector3(x + s * 0.02, base + 2.2, at.z + z), Vector3(x, base + tall, at.z + z)], [0.165, 0.15, 0.14], 11, CEDAR.lerp(REDWOOD, 0.3), 0.02)
		for y: float in [1.15, 2.95]: # iron bands
			_metal.box(Transform3D(Basis.IDENTITY, Vector3(x, base + y, at.z)), Vector3(0.34, 0.07, 0.68), Color("3a3732"))
		_wood.beam(Vector3(x, base + 2.15, at.z), Vector3(x - s * 0.85, base + 2.98, at.z), 0.13, 0.16, BEAM)
	_wood.beam(Vector3(at.x - half - 0.55, base + 3.06, at.z), Vector3(at.x + half + 0.55, base + 3.06, at.z), 0.2, 0.24, BEAM)
	# The bow on top, bent from one post over to the other.
	var bow: Array[Vector3] = []
	for k in 13:
		var t := k / 12.0 * 2.0 - 1.0
		bow.append(Vector3(at.x + t * (half + 0.75), base + 3.72 + (1.0 - t * t) * 0.72, at.z))
	for z: float in [-0.17, 0.17]:
		for k in 12: _wood.beam(bow[k] + Vector3(0, 0, z), bow[k + 1] + Vector3(0, 0, z), 0.13, 0.24, REDWOOD, 0.06)
	for k: int in [3, 5, 7, 9]: _wood.beam(Vector3(bow[k].x, base + 3.15, at.z), bow[k], 0.1, 0.1, BEAM)
	for out: float in [-1.0, 1.0]:
		var board := _face(Vector3(0, 0, out), Vector3(at.x, base + 3.52, at.z + out * 0.2))
		_wood.box(board, Vector3(3.5, 0.56, 0.07), REDWOOD.darkened(0.25), 0.0)
		_text.write(Shared.TITLE, "BIG SUR GATEWAY", 0.265, board * Vector3(0, 0.05, 0.039), board.basis, Color("f5e2b6"))
		_text.write(Shared.WORDS, "Ragged Point · Bluff Trail" if out < 0.0 else "Ragged Point Inn · Highway 1", 0.095, board * Vector3(0, -0.18, 0.039), board.basis, Color("e0b272"))
	_lantern(Vector3(at.x, base + 2.42, at.z))


func _bollard(x: float, z: float) -> void:
	var g := _land.at(x, z)
	_post(x, z, g - 0.35, g + 0.52, 0.15, CEDAR)
	_glow.box(Transform3D(Basis.IDENTITY, Vector3(x, g + 0.575, z)), Vector3(0.12, 0.11, 0.12), Color("ffcf8a"), 0.0)
	_wood.box(Transform3D(Basis.IDENTITY, Vector3(x, g + 0.655, z)), Vector3(0.2, 0.05, 0.2), BEAM)


# -- The overlook --

func _overlook(cfg: Dictionary) -> void:
	var x := 0.5
	while x < 7.45: # boards run out to sea
		_wood.box(Transform3D(Basis.IDENTITY, Vector3(x + 0.0921, LOOK - 0.022 + _rng.randf_range(-0.002, 0.002), 23.0)), Vector3(0.175, 0.044, 6.0), SILVER, 0.13)
		x += 0.1842
	for i in 6: _wood.box(Transform3D(Basis(Vector3.RIGHT, -0.06), Vector3(4.0, lerpf(0.44, LOOK, (i + 0.5) / 6.0) - 0.022, 19.0 + (i + 0.5) / 6.0)), Vector3(2.4, 0.044, 0.158), SILVER, 0.12)
	for e: Array in [[0.5, 20.0, 7.5, 20.0], [7.5, 20.0, 7.5, 26.0], [7.5, 26.0, 0.5, 26.0], [0.5, 26.0, 0.5, 20.0]]:
		_wood.beam(Vector3(e[0], LOOK - 0.13, e[1]), Vector3(e[2], LOOK - 0.13, e[3]), 0.09, 0.22, CEDAR)
	# Great beams run on past the rail, and struts carry them from the slope.
	for bx: float in [0.9, 4.0, 7.1]:
		_wood.beam(Vector3(bx, LOOK - 0.2, 20.2), Vector3(bx, LOOK - 0.2, 27.1), 0.2, 0.26, BEAM)
		for z: float in [20.4, 23.0]: _post(bx, z, _land.at(bx, z) - 0.45, LOOK - 0.05, 0.22, CEDAR)
		_wood.beam(Vector3(bx, _land.at(bx, 25.2) - 0.35, 25.2), Vector3(bx, LOOK - 0.3, 26.7), 0.18, 0.2, BEAM)
		_post(bx, 25.3, _land.at(bx, 25.3) - 0.45, LOOK - 0.05, 0.22, CEDAR)
	for f: Array in cfg.fences: _split(Vector2(f[0], f[1]), Vector2(f[2], f[3]), LOOK)
	for f: Array in cfg.wings: _split(Vector2(f[0], f[1]), Vector2(f[2], f[3]), NAN)
	for b: Array in cfg.benches: _bench(Vector3(b[0], LOOK, b[1]))
	# What the point is named for: dark rock that breaks through before the slope falls away.
	for r: Array in [[-1.4, 27.2, 1.1, 1.0], [0.9, 28.6, 0.8, 0.5], [3.4, 29.4, 0.9, 0.5], [5.9, 28.7, 0.8, 0.5], [8.6, 27.4, 1.3, 1.1], [10.4, 28.2, 0.8, 0.6], [-4.0, 27.6, 1.2, 0.75], [-7.6, 27.3, 0.9, 0.6], [13.1, 27.2, 1.1, 0.9], [2.0, 30.6, 0.8, 0.5], [6.9, 30.4, 1.0, 0.6]]:
		for k in 3:
			var p := Vector3(r[0] + _rng.randf_range(-0.7, 0.7), 0, r[1] + _rng.randf_range(-0.5, 0.6))
			var s: float = r[2] * _rng.randf_range(0.45, 0.85)
			p.y = _land.at(p.x, p.z) + s * r[3] * 0.1
			var turn := Basis.from_euler(Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf() * TAU, _rng.randf_range(-0.35, 0.35))).scaled_local(Vector3(s, s * r[3], s * 0.75))
			_stone.ball(Transform3D(turn, p), 9, 6, _stone.tint(Color("6d665c") if k else Color("8b8168"), 0.1), Color("3b3833"), 0.24)


## Split cedar on posts that go down into whatever ground is there.
func _split(a: Vector2, b: Vector2, floor_y: float) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 2.1))
	var tops: Array[Vector3] = []
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		var g := _land.at(p.x, p.y)
		tops.append(Vector3(p.x, floor_y if is_finite(floor_y) else g, p.y))
		_wood.box(Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2)), Vector3(p.x, (g - 0.45 + tops[i].y + 1.14) * 0.5, p.y)), Vector3(0.15, tops[i].y + 1.14 - g + 0.45, 0.135), CEDAR.lightened(0.08), 0.14)
	for i in n:
		for y: float in [0.34, 0.68, 1.0]:
			_wood.beam(tops[i] + Vector3.UP * (y + _rng.randf_range(-0.03, 0.03)), tops[i + 1] + Vector3.UP * (y + _rng.randf_range(-0.03, 0.03)), 0.055, _rng.randf_range(0.085, 0.12), CEDAR.lerp(SILVER, _rng.randf_range(0.2, 0.9)), 0.1, _rng.randf_range(-0.3, 0.3))


## Half a log on two boulders, with a back: made for looking west.
func _bench(at: Vector3) -> void:
	for x: float in [-0.62, 0.62]:
		_stone.ball(Transform3D(Basis(Vector3.UP, x * 3.0).scaled_local(Vector3(0.2, 0.24, 0.24)), at + Vector3(x, 0.17, 0.0)), 9, 6, _stone.tint(STONES[0]), MORTAR, 0.14)
		_wood.beam(at + Vector3(x, 0.38, -0.2), at + Vector3(x, 0.95, -0.37), 0.1, 0.08, BEAM)
	for i in 3: _wood.box(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.425, -0.14 + i * 0.16)), Vector3(1.8, 0.07, 0.15), REDWOOD.lerp(SILVER, 0.35), 0.1)
	for i in 2: _wood.box(Transform3D(Basis(Vector3.RIGHT, -0.28), at + Vector3(0, 0.63 + i * 0.2, -0.235 - i * 0.06)), Vector3(1.8, 0.16, 0.04), REDWOOD.lerp(SILVER, 0.35), 0.1)


func _cairn(x: float, z: float) -> void:
	var y := _land.at(x, z) - 0.06
	for s: Array in [[0.42, 0.17], [0.35, 0.15], [0.29, 0.13], [0.23, 0.12], [0.17, 0.09], [0.115, 0.075], [0.065, 0.05]]:
		y += s[1]
		_stone.ball(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled_local(Vector3(s[0], s[1] * 1.06, s[0] * _rng.randf_range(0.8, 0.95))), Vector3(x + _rng.randf_range(-0.03, 0.03), y, z + _rng.randf_range(-0.03, 0.03))), 11, 7, _stone.tint(STONES[_rng.randi() % STONES.size()], 0.1), MORTAR, 0.07)
		y += s[1] * 0.86


# -- What grows --

func _stalk(foot: Vector3, rise: Vector3, green: Color, head: Color) -> void:
	var side := Vector3(-rise.z, 0, rise.x).normalized() * 0.008 if Vector2(rise.x, rise.z).length_squared() > 1e-6 else Vector3(0.008, 0, 0)
	var n := (Vector3.UP + rise * 0.6).normalized()
	_leaf.tri(foot - side, foot + side, foot + rise, _leaf.tint(green, 0.12), n)
	var top := foot + rise
	for k in 2:
		var a := _rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a)) * 0.022
		_leaf.tri(top - d - Vector3.UP * 0.045, top + d - Vector3.UP * 0.045, top + Vector3.UP * 0.05, _leaf.tint(head, 0.12), n)


func _poppy(foot: Vector3, high: float) -> void:
	_leaf.tri(foot - Vector3(0.006, 0, 0), foot + Vector3(0.006, 0, 0), foot + Vector3.UP * high, Color("6f8450"), Vector3.UP)
	var at := foot + Vector3.UP * high
	var ink := _leaf.tint(Color("f08a24"), 0.1)
	for k in 4:
		var a := TAU * k / 4.0 + foot.x * 9.0
		_leaf.tri(at, at + Vector3(cos(a - 0.75) * 0.045, 0.035, sin(a - 0.75) * 0.045), at + Vector3(cos(a + 0.75) * 0.045, 0.035, sin(a + 0.75) * 0.045), ink, Vector3.UP)


func _grass(at: Vector3, high: float, blades: int) -> void:
	for i in blades:
		var a := _rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * 0.013
		var foot := at + out * _rng.randf() * 0.1
		# All of it leans inland.
		_leaf.tri(foot - side, foot + side, foot + Vector3.UP * high * _rng.randf_range(0.6, 1.0) + out * high * 0.3 + Vector3(0, 0, -0.3 * high), _leaf.tint(Color("8c8a55").lerp(Color("c9b071"), _rng.randf()), 0.1), (Vector3.UP + out * 0.4).normalized())


func _flowers() -> void:
	# The bed along the front, edged with stones from the beach.
	for run: Array in [[-12.6, -6.9, 3.45], [-2.3, -1.2, 3.55]]:
		var x: float = run[0]
		while x < run[1]:
			var g := _land.at(x, run[2])
			var r := _rng.randf_range(0.09, 0.15)
			_stone.ball(Transform3D(Basis(Vector3.UP, x * 5.0).scaled_local(Vector3(r, r * 0.7, r)), Vector3(x, _land.at(x, run[2] - 0.5) + 0.03, run[2] - 0.5)), 7, 5, _stone.tint(STONES[int(absf(x) * 7.0) % STONES.size()], 0.1), MORTAR, 0.1)
			for k in 5:
				var p := Vector3(x + _rng.randf_range(-0.12, 0.12), 0, run[2] + _rng.randf_range(-0.34, 0.4))
				p.y = _land.at(p.x, p.z) - 0.02
				match k % 3:
					0: _stalk(p, Vector3(_rng.randf_range(-0.08, 0.08), _rng.randf_range(0.35, 0.6), _rng.randf_range(-0.08, 0.02)), Color("6c8454"), Color("5b62b5"))
					1: _poppy(p, _rng.randf_range(0.2, 0.36))
					2: _stalk(p, Vector3(_rng.randf_range(-0.1, 0.1), _rng.randf_range(0.25, 0.45), 0.02), Color("7b8c5c"), Color("d77a9c"))
			if int(x * 10.0) % 3 == 0: _grass(Vector3(x, g - 0.02, run[2] + 0.2), 0.35, 8)
			x += 0.17
	# Poppies and lupine beside the trail, dry grass over the rest of the headland.
	for i in 130:
		var z := _rng.randf_range(3.5, 24.5)
		var x := _rng.randf_range(-0.6, 10.5)
		if absf(x - _trail_x(z)) < 1.45 or (z > 19.2 and x > 0.2 and x < 7.8) or (x < 0.9 and z > 9.0 and z < 13.0): continue
		var p := Vector3(x, _land.at(x, z) - 0.01, z)
		if sin(x * 1.3) * sin(z * 0.8) > 0.1: _poppy(p, _rng.randf_range(0.12, 0.26))
		elif i % 3 == 0: _stalk(p, Vector3(0.02, _rng.randf_range(0.25, 0.45), -0.06), Color("71885a"), Color("5b62b5"))
	for i in 300:
		var x := _rng.randf_range(-16.5, 16.5)
		var z := _rng.randf_range(0.5, 33.0)
		if absf(x - _trail_x(z)) < 1.4 and z < 20.0: continue
		if (x > -14.0 and x < 0.4 and z > 0.6 and z < 15.0) or (z > 19.0 and z < 26.2 and x > 0.2 and x < 7.8) or (absf(x) < 3.4 and z < 2.4): continue
		_grass(Vector3(x, _land.at(x, z) - 0.03, z), _rng.randf_range(0.2, 0.46), 8)


static func _trail_x(z: float) -> float:
	return lerpf(0.0, 4.7, smoothstep(1.5, 9.5, z)) + 0.4 * smoothstep(9.5, 13.0, z) - 1.1 * smoothstep(13.5, 19.0, z)


func _hedge(h: Array) -> void:
	var a := Vector2(h[0], h[1])
	var b := Vector2(h[2], h[3])
	var long := a.distance_to(b)
	var n := ceili(long / 0.62)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		var g := _land.at(p.x, p.y)
		var tall: float = h[4] * _rng.randf_range(0.92, 1.06)
		_foliage(Vector3(p.x, g + tall * 0.5 - 0.1, p.y), Vector3(0.46, tall * 0.56, 0.46), 64, 0.13, Color("3f5a38"))


## A clump: a dark heart and sprays that stand out of it.
func _foliage(at: Vector3, size: Vector3, sprays: int, long: float, ink: Color, wind := Vector3.ZERO) -> void:
	_leaf.ball(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled_local(size * 0.76), at), 9, 5, ink.darkened(0.22), ink.darkened(0.42), 0.16)
	for i in sprays:
		var a := _rng.randf() * TAU
		var v := _rng.randf_range(-0.9, 1.0)
		var flat := sqrt(1.0 - v * v)
		var d := Vector3(cos(a) * flat, v, sin(a) * flat)
		var p := at + d * size * _rng.randf_range(0.78, 0.98)
		var out := (d * Vector3(1, 0.6 if v > 0.0 else 1.5, 1) + wind * 0.9 + Vector3(_rng.randf_range(-0.3, 0.3), 0.25 if v > 0.0 else 0.0, _rng.randf_range(-0.3, 0.3))).normalized()
		var side := out.cross(Vector3.UP)
		side = (Vector3.RIGHT if side.length_squared() < 1e-4 else side.normalized()) * long * 0.34
		var n := (d + Vector3.UP * 0.45).normalized()
		var tone := _leaf.tint(ink.lightened(0.16 * maxf(v, 0.0)).lerp(Color("7f8a4c"), 0.28 * _rng.randf() * maxf(v, 0.0)), 0.14)
		var tip := p + out * long * _rng.randf_range(0.7, 1.25)
		_leaf.tri(p - side, p + side, tip, tone, n)
		_leaf.tri(p - side * 0.5 + Vector3.UP * long * 0.28, p + side * 0.9 - Vector3.UP * long * 0.2, p.lerp(tip, 0.82) + side * 0.8, tone.darkened(0.08), n)


## Monterey cypress after a century of one wind: the trunk corkscrews inland and every pad of leaves is swept flat behind it.
func _cypress(t: Dictionary) -> void:
	_rng.seed = 1000 + int(t.seed)
	var high: float = t.high
	var lean: float = t.lean
	var wind := Vector3(_rng.randf_range(-0.3, 0.3), 0, -1.0).normalized()
	var across := wind.cross(Vector3.UP)
	var at := Vector3(t.at[0], _land.at(t.at[0], t.at[1]), t.at[1])
	var bark := Color("8a7c6c")
	var thick := 0.055 * high
	var knots: Array = []
	for k in 6:
		var u := k / 5.0
		knots.append(at + Vector3(0, -0.35 + u * high * 0.66, 0) + wind * (u * u * lean * high * 0.26) + across * sin(u * 5.2 + t.seed) * 0.09 * high * u)
	var trunk := Kit.smooth(knots, 15)
	var girth: Array = []
	for i in 15:
		var u := i / 14.0
		girth.append(thick * (lerpf(1.0, 0.42, u) + 0.75 * exp(-u * 11.0)))
	_wood.tube(trunk, girth, 11, bark, 0.11)
	for k in 6: # roots grip the edge
		var a: float = TAU * k / 6.0 + t.seed
		var d := Vector3(cos(a), 0, sin(a))
		var far := at + d * thick * _rng.randf_range(3.2, 4.6)
		far.y = _land.at(far.x, far.z) - 0.05
		_wood.tube([at + Vector3.UP * thick * 1.5, at + d * thick * 1.7 + Vector3.UP * thick * 0.45, far], [thick * 0.5, thick * 0.38, thick * 0.1], 7, bark.darkened(0.08), 0.08)
	var pads := 8
	for k in pads:
		var u := float(k) / (pads - 1)
		var from := int(lerpf(6.0, 14.0, minf(u * 1.3, 1.0)))
		var root: Vector3 = trunk[from]
		# Low and close on the side of the sea, higher and farther inland: the line the salt shears.
		var reach := lerpf(-0.16, 0.5, u) * high * lean
		var spread: float = sin(k * 2.4 + t.seed) * 0.26 * high
		var pad := Vector3(root.x, at.y + high * (lerpf(0.60, 0.95, u) + _rng.randf_range(-0.03, 0.03)), root.z) + wind * reach * 0.75 + across * spread
		var bend := root.lerp(pad, 0.5) + Vector3.DOWN * high * 0.045 + across * _rng.randf_range(-0.06, 0.06) * high
		_wood.tube(Kit.smooth([root, bend, pad], 7), [0.34, 0.3, 0.26, 0.22, 0.18, 0.13, 0.07].map(func(w): return w * thick * 1.25), 7, bark.lightened(0.06), 0.09)
		var size := Vector3(_rng.randf_range(0.15, 0.2), _rng.randf_range(0.045, 0.06), _rng.randf_range(0.2, 0.27)) * high
		_foliage(pad + Vector3.UP * size.y * 0.5, size, 125, 0.043 * high, Color("48623c"), wind)
		_foliage(pad + wind * size.z * 0.6 + across * _rng.randf_range(-0.5, 0.5) * size.x + Vector3.UP * size.y * 0.9, size * 0.66, 62, 0.040 * high, Color("526e43"), wind)
	for k in 2: # limbs the salt has killed, silver, still pointing at the water
		var root: Vector3 = trunk[5 + k * 3]
		var d := (-wind + Vector3.UP * (0.5 + 0.3 * k) + across * (0.6 - k)).normalized()
		_wood.tube([root, root + d * high * 0.1, root + d * high * 0.17 + Vector3.UP * 0.1, root + d * high * 0.22 + across * 0.1], [thick * 0.26, thick * 0.18, thick * 0.1, thick * 0.02], 6, SILVER.lightened(0.15), 0.06)

extends RefCounted
## Piedras Blancas: the boardwalk above the elephant seal rookery, its shelter, the colony and Docent Nora.
##
##   attraction.gd calls `build(root, cfg, ground_y)`. Where things stand (fences, benches, planters, seals) is said once, in
##   data/story/attractions/piedras_blancas.json, which also says what one runs into. This file only says how they look.
##
## Everything is melted by material: nine meshes, nine draws. The layout of the colony is invented; the beach below it is the survey's.
## `Kit` at the end is the small mesh builder that ragged_point_visual.gd uses as well.

const DECK := 0.25
const REACH := Rect2(-22.0, -4.0, 44.0, 42.0)

const SILVER := Color("a39b8f") # cypress planks after some winters
const CEDAR := Color("8d7861")
const DARK_CEDAR := Color("5f4a3a")
const SAND := Color("b5a07a")
const WET_SAND := Color("8c7a5d")
const DRIFT := Color("bdb3a4")
const TITLE := preload("res://addons/anka_world/interface/fonts/barlow/barlow-latin-700-normal.res")
const WORDS := preload("res://addons/anka_world/interface/fonts/barlow/barlow-latin-600-normal.res")

# Half-widths of a body from the tail to the lips, as shares of its length; and how high each pose carries its middle line.
const ALONG: Array[float] = [0.0, 0.04, 0.10, 0.18, 0.28, 0.40, 0.52, 0.62, 0.70, 0.77, 0.83, 0.88, 0.92, 0.96, 1.0]
const STOUT := {
	"bull": [0.016, 0.032, 0.056, 0.088, 0.122, 0.147, 0.155, 0.150, 0.135, 0.116, 0.098, 0.084, 0.073, 0.060, 0.036],
	"cow": [0.016, 0.034, 0.058, 0.094, 0.128, 0.148, 0.146, 0.126, 0.101, 0.079, 0.067, 0.064, 0.055, 0.041, 0.018],
	"pup": [0.020, 0.044, 0.074, 0.110, 0.145, 0.164, 0.158, 0.138, 0.114, 0.099, 0.099, 0.098, 0.083, 0.060, 0.026]}
const POSES := {
	"sleep": [[0.0, 0.04, 0.10, 0.18, 0.28, 0.40, 0.52, 0.62, 0.70, 0.77, 0.83, 0.88, 0.92, 0.96, 1.0],
		[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]],
	"watch": [[0.0, 0.04, 0.10, 0.18, 0.28, 0.40, 0.52, 0.612, 0.675, 0.720, 0.755, 0.795, 0.833, 0.872, 0.908],
		[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.006, 0.040, 0.105, 0.180, 0.240, 0.268, 0.268, 0.256, 0.240]],
	"roar": [[0.0, 0.04, 0.10, 0.18, 0.28, 0.39, 0.485, 0.552, 0.600, 0.634, 0.664, 0.702, 0.741, 0.780, 0.815],
		[0.0, 0.0, 0.0, 0.0, 0.0, 0.012, 0.062, 0.140, 0.225, 0.305, 0.368, 0.402, 0.412, 0.408, 0.396]]}

var _wood := Kit.new(11)
var _sand := Kit.new(12)
var _hide := Kit.new(13)
var _paint := Kit.new(14)
var _leaf := Kit.new(15)
var _gloss := Kit.new(16)
var _metal := Kit.new(17)
var _glow := Kit.new(18)
var _text := Kit.new(19)
var _land: Land
var _rng := RandomNumberGenerator.new()


static func build(root: Node3D, cfg: Dictionary, ground_y: Callable) -> Array:
	return new()._build(root, cfg, ground_y)


func _build(root: Node3D, cfg: Dictionary, ground_y: Callable) -> Array:
	_rng.seed = 20
	_land = Land.new(REACH, ground_y, Vector2(2.0, 1.0))
	_boardwalk(cfg)
	_shelter()
	for b: Array in cfg.get("benches", []): _bench(Vector3(b[0], DECK, b[1]))
	for p: Array in cfg.get("planters", []): _planter(p)
	for b: Array in cfg.get("bollards", []): _bollard(Vector3(b[0], DECK if b[1] > 2.0 else _ramp(b[1]), b[1]))
	_binocular(Vector3(7.6, DECK, 13.85))
	_reading_rail(Vector3(-9.6, DECK, 14.05))
	_beach()
	for s: Dictionary in cfg.get("seals", []): _seal(s)
	for one: Dictionary in cfg.get("npcs", []):
		if one.id == "nora": _nora(Vector3(one.at[0], one.at[1], one.at[2]))
	_gulls()

	_wood.show(root, "Timber", Kit.wood(0.9))
	_sand.show(root, "Beach", Kit.matt(0.97), false)
	_hide.show(root, "Seals", Kit.matt(0.58, 0.35))
	_paint.show(root, "Painted", Kit.matt(0.82))
	_leaf.show(root, "DuneGrass", Kit.leaves(), false)
	_gloss.show(root, "Wet", Kit.matt(0.07, 0.6), false)
	_metal.show(root, "Brass", Kit.metal(0.34))
	_text.show(root, "Lettering", Kit.matt(0.7), false)
	var lit := Kit.glow()
	_glow.show(root, "Lanterns", lit, false)
	return [lit]


# -- The boardwalk --

static func _ramp(z: float) -> float:
	return lerpf(0.04, DECK, clampf((z + 1.5) / 3.5, 0.0, 1.0))


func _boardwalk(cfg: Dictionary) -> void:
	# Planks along the shore, joints staggered, each of its own grey.
	var z := 2.0
	var row := 0
	while z < 12.48:
		var x := -13.0
		var long := 2.6 + 1.3 * (row % 3)
		while x < 12.95:
			var end := minf(x + long, 13.0)
			if 13.0 - end < 1.0: end = 13.0
			_wood.box(Transform3D(Basis.IDENTITY, Vector3((x + end) * 0.5, DECK - 0.022 + _rng.randf_range(-0.002, 0.002), z + 0.0875)), Vector3(end - x - 0.008, 0.044, 0.164), SILVER, 0.13)
			x = end
			long = 3.9
		z += 0.175
		row += 1
	# The bump-outs are laid the other way, so that the step into them is seen.
	for d: Dictionary in cfg.decks.slice(2):
		var x: float = d.x0
		while x < d.x1 - 0.05:
			_wood.box(Transform3D(Basis.IDENTITY, Vector3(x + 0.0909, DECK - 0.02, (d.z0 + d.z1) * 0.5)), Vector3(0.17, 0.044, d.z1 - d.z0), SILVER.lightened(0.07), 0.12)
			x += 0.1818
		_skirt(Vector2(d.x0, d.z0), Vector2(d.x0, d.z1))
		_skirt(Vector2(d.x1, d.z0), Vector2(d.x1, d.z1))
		_skirt(Vector2(d.x0, d.z1), Vector2(d.x1, d.z1))
	_skirt(Vector2(-13, 2), Vector2(-3, 2))
	_skirt(Vector2(3, 2), Vector2(13, 2))
	_skirt(Vector2(-13, 2), Vector2(-13, 12.5))
	_skirt(Vector2(13, 2), Vector2(13, 12.5))
	_skirt(Vector2(-13, 12.5), Vector2(13, 12.5))
	# The way up from the shoulder.
	z = -1.5
	while z < 1.98:
		var mid := z + 0.0875
		_wood.box(Transform3D(Basis(Vector3.RIGHT, -atan2(0.21, 3.5)), Vector3(0, _ramp(mid) - 0.022, mid)), Vector3(6.0, 0.044, 0.164), SILVER, 0.13)
		z += 0.175
	for x: float in [-3.0, 3.0]:
		_wood.beam(Vector3(x, _ramp(-1.5) + 0.03, -1.5), Vector3(x, DECK + 0.03, 2.0), 0.1, 0.14, CEDAR)
		for pz: float in [-1.3, 0.3]: _pile(x, pz, _ramp(pz) - 0.02)
	# A bull as long as they come, painted on the planks, to lie down beside. Feet have worn it.
	var flat := Transform3D(Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP), Vector3(7.6, DECK + 0.006, 5.9))
	_draw(_text, _profile("bull"), flat, 4.9, Color("c9c4b6"))
	_text.write(TITLE, "LIFE SIZE · 16 FEET", 0.24, flat * Vector3(0, -0.95, 0), flat.basis, Color("c9c4b6"))
	for f: Array in cfg.get("fences", []): _fence(Vector2(f[0], f[1]), Vector2(f[2], f[3]), true)
	for f: Array in cfg.get("wings", []): _fence(Vector2(f[0], f[1]), Vector2(f[2], f[3]), false)


func _pile(x: float, z: float, top: float) -> void:
	var foot := _land.at(x, z) - 0.4
	_wood.box(Transform3D(Basis.IDENTITY, Vector3(x, (top + foot) * 0.5, z)), Vector3(0.15, top - foot, 0.15), DARK_CEDAR.lightened(0.15))


## The rim of the deck and the piles that carry it into the sand.
func _skirt(a: Vector2, b: Vector2) -> void:
	_wood.beam(Vector3(a.x, DECK - 0.1, a.y), Vector3(b.x, DECK - 0.1, b.y), 0.07, 0.2, CEDAR)
	var n := maxi(1, roundi(a.distance_to(b) / 2.6))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		_pile(p.x, p.y, DECK - 0.03)


## Split cedar: no two rails alike, each let into its posts a little off the level.
func _fence(a: Vector2, b: Vector2, on_deck: bool) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 2.1))
	var tops: Array[Vector3] = []
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		var ground := _land.at(p.x, p.y)
		tops.append(Vector3(p.x, DECK if on_deck else ground, p.y))
		var foot := ground - 0.4
		var head := tops[i].y + 1.12 + _rng.randf_range(-0.02, 0.05)
		var lean := Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2))
		_wood.box(Transform3D(lean, Vector3(p.x, (foot + head) * 0.5, p.y)), Vector3(0.145, head - foot, 0.13), CEDAR.lightened(0.1), 0.14)
		# The weather splits the head of a post first: a small chamfered cap sheds the rain.
		_wood.box(Transform3D(lean, Vector3(p.x, head + 0.012, p.y)), Vector3(0.10, 0.03, 0.09), SILVER.lightened(0.12))
	var way := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
	for i in n:
		for high: float in [0.34, 0.68, 1.0]:
			var p := tops[i] + Vector3.UP * (high + _rng.randf_range(-0.03, 0.03)) - way * 0.06
			var q := tops[i + 1] + Vector3.UP * (high + _rng.randf_range(-0.03, 0.03)) + way * 0.06
			_wood.beam(p, q, 0.055, _rng.randf_range(0.085, 0.12), CEDAR.lerp(SILVER, _rng.randf_range(0.2, 0.9)), 0.1, _rng.randf_range(-0.3, 0.3))


func _bench(at: Vector3) -> void:
	for x: float in [-0.68, 0.68]:
		_wood.box(Transform3D(Basis.IDENTITY, at + Vector3(x, 0.2, 0.02)), Vector3(0.12, 0.4, 0.42), DARK_CEDAR.lightened(0.18))
		_wood.beam(at + Vector3(x, 0.30, -0.20), at + Vector3(x, 0.94, -0.36), 0.1, 0.075, DARK_CEDAR.lightened(0.18), 0.05)
		_wood.box(Transform3D(Basis.IDENTITY, at + Vector3(x * 1.24, 0.64, 0.0)), Vector3(0.1, 0.045, 0.52), SILVER)
		_wood.box(Transform3D(Basis.IDENTITY, at + Vector3(x * 1.24, 0.42, 0.2)), Vector3(0.07, 0.42, 0.07), SILVER)
	for i in 4:
		_wood.box(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.43, -0.17 + i * 0.125)), Vector3(1.8, 0.045, 0.112), SILVER.lightened(0.05), 0.1)
	for i in 3:
		var up := 0.56 + i * 0.145
		_wood.box(Transform3D(Basis(Vector3.RIGHT, -0.245), at + Vector3(0, up, -0.225 - (up - 0.36) * 0.25)), Vector3(1.8, 0.12, 0.035), SILVER.lightened(0.05), 0.1)
	_metal.box(Transform3D(Basis(Vector3.RIGHT, -0.245), at + Vector3(0, 0.85, -0.318)), Vector3(0.24, 0.055, 0.008), Color("c49a4a"))


func _planter(p: Array) -> void:
	var at := Vector3(p[0], DECK, p[1])
	var w: float = p[2]
	var d: float = p[3]
	for k in 3:
		var y := 0.07 + k * 0.145
		for s: float in [-1.0, 1.0]:
			_wood.box(Transform3D(Basis.IDENTITY, at + Vector3(0, y, s * d * 0.5)), Vector3(w + 0.06, 0.135, 0.055), CEDAR.lightened(0.08), 0.12)
			_wood.box(Transform3D(Basis.IDENTITY, at + Vector3(s * w * 0.5, y, 0)), Vector3(0.055, 0.135, d - 0.05), CEDAR.lightened(0.08), 0.12)
	_paint.box(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.36, 0)), Vector3(w - 0.05, 0.05, d - 0.05), Color("6b5840"))
	for i in 11:
		_grass(at + Vector3(_rng.randf_range(-0.42, 0.42) * w, 0.37, _rng.randf_range(-0.42, 0.42) * d), _rng.randf_range(0.3, 0.55), 11)
	_ice_plant(at + Vector3(-w * 0.28, 0.36, -d * 0.3), 0.32)
	_ice_plant(at + Vector3(w * 0.27, 0.36, d * 0.22), 0.3)


func _bollard(at: Vector3) -> void:
	var foot := minf(at.y, _land.at(at.x, at.z)) - 0.3
	_wood.box(Transform3D(Basis.IDENTITY, Vector3(at.x, (foot + at.y + 0.52) * 0.5, at.z)), Vector3(0.14, at.y + 0.52 - foot, 0.14), DARK_CEDAR.lightened(0.1))
	_glow.box(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.575, 0)), Vector3(0.11, 0.11, 0.11), Color("ffd49a"), 0.0)
	_wood.box(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.655, 0)), Vector3(0.18, 0.05, 0.18), DARK_CEDAR)


## Nobody needs a coin for it. It looks down at the two bulls.
func _binocular(at: Vector3) -> void:
	var brass := Color("c79a45")
	var iron := Color("48524e")
	_metal.lathe(Transform3D(Basis.IDENTITY, at), [Vector2(0.2, 0), Vector2(0.2, 0.03), Vector2(0.11, 0.07), Vector2(0.065, 0.16), Vector2(0.055, 0.86), Vector2(0.085, 0.92), Vector2(0.085, 0.99), Vector2(0.03, 1.02)], 14, iron)
	var head := Transform3D(Basis(Vector3.UP, -0.42) * Basis(Vector3.RIGHT, 0.2), at + Vector3(0, 1.2, 0))
	_metal.ball(head * Transform3D(Basis.from_scale(Vector3(0.17, 0.155, 0.2))), 14, 9, brass)
	for x: float in [-0.085, 0.085]:
		var barrel := head * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 0.03, -0.27))
		_metal.lathe(barrel, [Vector2(0.03, 0.0), Vector2(0.045, 0.0), Vector2(0.045, 0.06), Vector2(0.056, 0.1), Vector2(0.06, 0.48), Vector2(0.074, 0.51), Vector2(0.074, 0.58), Vector2(0.058, 0.58)], 14, brass)
		_gloss.ball(head * Transform3D(Basis.from_scale(Vector3(0.058, 0.058, 0.012)), Vector3(x, 0.03, 0.295)), 12, 5, Color("16262e"))
		_gloss.ball(head * Transform3D(Basis.from_scale(Vector3(0.03, 0.03, 0.01)), Vector3(x, 0.03, -0.272)), 10, 5, Color("101418"))
	for x: float in [-1.0, 1.0]: # the yoke and its handles
		_metal.beam(at + Vector3(x * 0.06, 0.98, 0), at + Vector3(x * 0.2, 1.2, 0), 0.03, 0.05, iron)
		_metal.beam(head * Vector3(x * 0.17, -0.03, -0.1), head * Vector3(x * 0.27, -0.09, -0.26), 0.026, 0.026, iron)
	_metal.box(Transform3D(Basis(Vector3.RIGHT, 0.5), at + Vector3(0, 0.9, -0.09)), Vector3(0.17, 0.09, 0.012), brass)


func _reading_rail(at: Vector3) -> void:
	for x: float in [-0.48, 0.48]:
		_wood.box(Transform3D(Basis.IDENTITY, at + Vector3(x, 0.4, 0.04)), Vector3(0.09, 0.84, 0.09), DARK_CEDAR.lightened(0.1))
	var face := Transform3D(Basis(Vector3.RIGHT, 0.95) * Basis(Vector3.UP, PI), at + Vector3(0, 0.86, 0))
	_wood.box(face * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.03)), Vector3(1.3, 0.56, 0.05), DARK_CEDAR)
	_paint.box(face, Vector3(1.2, 0.47, 0.014), Color("1f4b4d"), 0.0)
	var on := face * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.012))
	_text.write(TITLE, "LET THEM REST", 0.07, on * Vector3(0, 0.165, 0), on.basis, Color("f4e7c6"))
	_text.write(WORDS, "Quiet voices · stay behind the rail", 0.043, on * Vector3(0, 0.075, 0), on.basis, Color("cfe0d2"))
	_draw(_paint, _profile("bull"), on * Transform3D(Basis.IDENTITY, Vector3(-0.33, -0.145, 0)), 0.40, Color("d8b98c"))
	_draw(_paint, _profile("cow"), on * Transform3D(Basis.IDENTITY, Vector3(0.1, -0.163, 0)), 0.28, Color("e6d2a8"))
	_draw(_paint, _profile("cow"), on * Transform3D(Basis.IDENTITY, Vector3(0.38, -0.178, 0)), 0.14, Color("7b5c46"))


# -- The shelter and what is painted on its board --

func _shelter() -> void:
	var c := Vector3(-8.0, DECK, 7.0)
	var half := Vector2(1.5, 0.9) # of the posts
	var eave := Vector2(1.95, 1.45)
	var low := 2.32
	var high := 3.18
	for x: float in [-half.x, half.x]:
		for z: float in [-half.y, half.y]:
			var p := c + Vector3(x, 0, z)
			var foot := _land.at(p.x, p.z) - 0.4
			_wood.box(Transform3D(Basis.IDENTITY, Vector3(p.x, (foot + c.y + 2.45) * 0.5, p.z)), Vector3(0.16, c.y + 2.45 - foot, 0.16), CEDAR)
			_wood.beam(p + Vector3(0, 1.95, 0), p + Vector3(-signf(x) * 0.55, 2.42, 0), 0.08, 0.1, CEDAR)
		_wood.beam(c + Vector3(x, 2.46, -half.y - 0.35), c + Vector3(x, 2.46, half.y + 0.35), 0.12, 0.16, CEDAR)
		_wood.beam(c + Vector3(x, 2.5, 0), c + Vector3(x, high - 0.05, 0), 0.1, 0.1, CEDAR)
	for z: float in [-half.y, half.y]:
		_wood.beam(c + Vector3(-eave.x + 0.1, 2.48, z), c + Vector3(eave.x - 0.1, 2.48, z), 0.1, 0.16, CEDAR)
	# Shakes, from the eave up, each course over the one below.
	for s: float in [-1.0, 1.0]:
		var a := c + Vector3(0, low, s * eave.y)
		var up := Vector3(0, high - low, -s * eave.y)
		var n := Vector3(0, eave.y, s * (high - low)).normalized()
		_wood.quad(a + Vector3(-eave.x, -0.03, 0), a + Vector3(eave.x, -0.03, 0), a + up + Vector3(eave.x, -0.03, 0), a + up + Vector3(-eave.x, -0.03, 0), DARK_CEDAR, -n, eave.x * 2, 1.6)
		_wood.quad(a + Vector3(-eave.x, -0.02, 0), a + Vector3(eave.x, -0.02, 0), a + up + Vector3(eave.x, -0.02, 0), a + up + Vector3(-eave.x, -0.02, 0), DARK_CEDAR, n, eave.x * 2, 1.6) # no sun between the shakes
		for r in 9:
			var x := -eave.x - 0.06
			while x < eave.x + 0.02:
				var w := minf(_rng.randf_range(0.14, 0.27), eave.x + 0.06 - x)
				var foot := a + up * (r / 9.0 - 0.012 * _rng.randf()) + Vector3(x, 0, 0) + n * 0.035
				var head := a + up * ((r + 1.25) / 9.0) + Vector3(x, 0, 0) + n * 0.004
				if r == 8: head = a + up + Vector3(x, 0, 0) + n * 0.014
				var tone := _wood.tint(CEDAR.lerp(SILVER, 0.55), 0.2)
				_wood.quad(foot, foot + Vector3(w - 0.008, 0, 0), head + Vector3(w - 0.008, 0, 0), head, tone, n, 0.3, w, true)
				_wood.quad(foot - n * 0.035, foot + Vector3(w - 0.008, 0, 0) - n * 0.035, foot + Vector3(w - 0.008, 0, 0), foot, tone.darkened(0.35), Vector3(0, 0, s), w, 0.03)
				x += w
		for x: float in [-eave.x, eave.x]: _wood.beam(a + Vector3(x, 0, 0), a + up + Vector3(x, 0, 0), 0.05, 0.14, CEDAR)
	_wood.beam(c + Vector3(-eave.x - 0.08, high + 0.05, 0), c + Vector3(eave.x + 0.08, high + 0.05, 0), 0.2, 0.06, CEDAR.darkened(0.15))
	# The lantern hangs before the board.
	var lamp := c + Vector3(0, 2.18, -0.7)
	_metal.beam(lamp + Vector3(0, 0.12, 0), lamp + Vector3(0, 0.42, 0), 0.015, 0.015, Color("3c3a36"))
	_metal.lathe(Transform3D(Basis.IDENTITY, lamp), [Vector2(0.1, 0.06), Vector2(0.09, 0.1), Vector2(0.02, 0.15)], 8, Color("3c3a36"))
	_metal.lathe(Transform3D(Basis.IDENTITY, lamp), [Vector2(0.02, -0.13), Vector2(0.075, -0.12), Vector2(0.075, -0.1)], 8, Color("3c3a36"))
	_glow.lathe(Transform3D(Basis.IDENTITY, lamp), [Vector2(0.06, -0.1), Vector2(0.07, 0.0), Vector2(0.06, 0.07)], 10, Color("ffd9a0"))
	_board(c)


func _board(c: Vector3) -> void:
	var mid := c + Vector3(0, 1.36, 0)
	for x: float in [-1.33, 1.33]: _wood.box(Transform3D(Basis.IDENTITY, c + Vector3(x, 1.1, 0)), Vector3(0.1, 2.2, 0.12), DARK_CEDAR)
	_wood.box(Transform3D(Basis.IDENTITY, mid), Vector3(2.72, 1.46, 0.07), DARK_CEDAR)
	var sea := Color("1c464c")
	var cream := Color("f3e8cf")
	# What one reads on the way in, and what one reads coming back from the rail.
	for side: float in [PI, 0.0]:
		var at := Transform3D(Basis(Vector3.UP, side), mid)
		var on := at * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.05))
		_paint.box(at * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.039)), Vector3(2.58, 1.32, 0.01), cream, 0.0)
		_paint.box(at * Transform3D(Basis.IDENTITY, Vector3(0, 0.47, 0.043)), Vector3(2.58, 0.38, 0.01), sea, 0.0)
		if side > 0.0:
			_text.write(TITLE, "PIEDRAS BLANCAS", 0.15, on * Vector3(0, 0.535, 0), on.basis, cream)
			_text.write(TITLE, "· NORTHERN ELEPHANT SEAL ROOKERY ·", 0.078, on * Vector3(0, 0.365, 0), on.basis, Color("e9bd72"))
			_paint.box(on * Transform3D(Basis.IDENTITY, Vector3(0, -0.27, -0.004)), Vector3(2.44, 0.035, 0.006), Color("d8bf90"), 0.0)
			_draw(_paint, _profile("bull"), on * Transform3D(Basis.IDENTITY, Vector3(-0.58, -0.1, 0)), 1.16, Color("6d5140"))
			_draw(_paint, _profile("cow"), on * Transform3D(Basis.IDENTITY, Vector3(0.47, -0.155, 0)), 0.78, Color("a98a63"))
			_draw(_paint, _profile("cow"), on * Transform3D(Basis.IDENTITY, Vector3(1.06, -0.205, 0)), 0.30, Color("3c2c24"))
			_text.write(TITLE, "BULL", 0.07, on * Vector3(-0.58, -0.36, 0), on.basis, sea)
			_text.write(WORDS, "14–16 ft · up to 5,000 lb", 0.055, on * Vector3(-0.58, -0.45, 0), on.basis, sea)
			_text.write(TITLE, "COW", 0.07, on * Vector3(0.42, -0.36, 0), on.basis, sea)
			_text.write(TITLE, "9–12 ft", 0.055, on * Vector3(0.42, -0.45, 0), on.basis, sea)
			_text.write(TITLE, "PUP", 0.07, on * Vector3(1.05, -0.36, 0), on.basis, sea)
			_text.write(WORDS, "3–4 ft", 0.055, on * Vector3(1.05, -0.45, 0), on.basis, sea)
			_text.write(WORDS, "Please watch from behind the rail", 0.055, on * Vector3(0, -0.585, 0), on.basis, Color("9a5b37"))
		else:
			_text.write(TITLE, "A YEAR ON THE BEACH", 0.15, on * Vector3(0, 0.47, 0), on.basis, cream)
			var months := "JFMAMJJASOND"
			var rows := [["Births and breeding", [0, 1, 2, 11], "b4603c"], ["Cows and young moult", [3, 4], "d09a45"], ["Bulls moult", [5, 6, 7], "6d5140"], ["Young seals rest ashore", [8, 9, 10], "3f7f80"]]
			for m in 12: _text.write(TITLE, months[m], 0.07, on * Vector3(-0.16 + m * 0.12, 0.17, 0), on.basis, sea)
			for r in rows.size():
				var y := 0.04 - r * 0.15
				_text.write(WORDS, rows[r][0], 0.058, on * Vector3(-0.76, y, 0), on.basis, sea)
				for m in 12:
					var here: bool = m in rows[r][1]
					_paint.box(on * Transform3D(Basis.IDENTITY, Vector3(-0.16 + m * 0.12, y, -0.003)), Vector3(0.108, 0.1, 0.006), Color(rows[r][2]) if here else Color("e2d4b4"), 0.0)


## An outline from the side, the head to the right, one wide.
static func _profile(kind: String) -> PackedVector2Array:
	if kind == "bull":
		return PackedVector2Array([Vector2(-0.5, -0.1), Vector2(-0.47, -0.05), Vector2(-0.4, -0.04), Vector2(-0.28, 0.05), Vector2(-0.12, 0.1), Vector2(0.04, 0.12), Vector2(0.14, 0.17), Vector2(0.21, 0.26), Vector2(0.27, 0.34), Vector2(0.33, 0.38), Vector2(0.4, 0.375), Vector2(0.465, 0.35), Vector2(0.5, 0.29), Vector2(0.5, 0.215), Vector2(0.475, 0.175), Vector2(0.455, 0.2), Vector2(0.445, 0.25), Vector2(0.405, 0.265), Vector2(0.43, 0.215), Vector2(0.395, 0.2), Vector2(0.35, 0.215), Vector2(0.325, 0.13), Vector2(0.31, 0.03), Vector2(0.27, -0.04), Vector2(0.31, -0.115), Vector2(0.25, -0.13), Vector2(0.17, -0.09), Vector2(0.0, -0.125), Vector2(-0.25, -0.125), Vector2(-0.4, -0.105)])
	return PackedVector2Array([Vector2(-0.5, -0.1), Vector2(-0.47, -0.035), Vector2(-0.4, -0.03), Vector2(-0.26, 0.05), Vector2(-0.08, 0.1), Vector2(0.08, 0.09), Vector2(0.18, 0.1), Vector2(0.25, 0.17), Vector2(0.31, 0.225), Vector2(0.38, 0.23), Vector2(0.44, 0.19), Vector2(0.5, 0.17), Vector2(0.495, 0.14), Vector2(0.43, 0.125), Vector2(0.37, 0.1), Vector2(0.33, 0.02), Vector2(0.27, -0.06), Vector2(0.28, -0.12), Vector2(0.2, -0.125), Vector2(0.1, -0.11), Vector2(-0.2, -0.125), Vector2(-0.4, -0.1)])


static func _draw(kit: Kit, outline: PackedVector2Array, on: Transform3D, size: float, ink: Color) -> void:
	var order := Geometry2D.triangulate_polygon(outline)
	for k in range(0, order.size(), 3):
		var t: Array[Vector3] = []
		for j in 3: t.append(on * Vector3(outline[order[k + j]].x * size, outline[order[k + j]].y * size, 0.0))
		kit.tri(t[0], t[1], t[2], ink, on.basis.z)


# -- The beach --

## How far the sand stands above the survey's ground: a thin sheet with berms, which dives under at its ragged edge.
func _heaped(x: float, z: float) -> float:
	var edge := minf(minf(x + 20.0, 20.0 - x), minf((z - 12.7) * 1.6, 36.0 - z))
	edge += sin(x * 0.9 + z * 0.4) * 0.7 + sin(z * 1.3 - x * 0.3) * 0.5
	var on := smoothstep(0.0, 2.6, edge)
	var berm := 0.16 * exp(-pow((z - 24.3 - sin(x * 0.28) * 0.9) / 1.1, 2.0)) + 0.2 * exp(-pow((z - 32.4 + sin(x * 0.22 + 1.0) * 1.1) / 1.4, 2.0))
	var ripple := 0.018 * sin(x * 2.3 + sin(z * 1.1) * 1.4) * sin(z * 2.9 + x * 0.5)
	return lerpf(-0.12, 0.055 + berm + ripple, on)


func _sand_y(x: float, z: float) -> float: return _land.at(x, z) + _heaped(x, z)


func _beach() -> void:
	const STEP := 0.625
	const W := 64
	const D := 37
	var at := PackedVector3Array()
	var tone := PackedColorArray()
	for k in D + 1:
		for j in W + 1:
			var x := -20.0 + j * STEP
			var z := 12.7 + k * STEP
			at.append(Vector3(x, _sand_y(x, z), z))
			var grain := 0.5 + 0.28 * sin(x * 1.7 + z * 0.6) * sin(z * 1.9 - x * 0.35) + _rng.randf_range(-0.16, 0.16)
			var damp := smoothstep(25.0, 36.0, z + sin(x * 0.35) * 1.5)
			var rim := smoothstep(0.0, 0.06, _heaped(x, z)) # toward the edge the bluff's own earth shows through
			tone.append(Color("54452f").lerp(SAND.darkened(0.12).lerp(SAND.lightened(0.1), clampf(grain, 0, 1)).lerp(WET_SAND, damp * 0.6), rim))
	_sand.sheet(at, tone, W + 1)
	# Tracks: each bull hauled itself up from the water and left a furrow.
	for t: Array in [[[-4.5, 35.0], [-7.0, 30.6], [-7.6, 25.6], [-6.3, 21.4]], [[4.0, 35.2], [0.6, 30.5], [1.4, 26.9], [3.6, 23.0]], [[13.2, 35.0], [13.0, 31.0], [11.8, 29.8]]]:
		var line := Kit.smooth(t.map(func(q): return Vector3(q[0], 0, q[1])), 26)
		for i in line.size() - 1:
			var p: Vector3 = line[i]
			var q: Vector3 = line[i + 1]
			var out := (q - p).cross(Vector3.UP).normalized()
			for s: float in [-0.42, 0.34]:
				var bar := [p + out * s, p + out * (s + 0.09), q + out * (s + 0.09), q + out * s]
				for b in 4: bar[b].y = _sand_y(bar[b].x, bar[b].z) + 0.016
				_sand.quad(bar[0], bar[1], bar[2], bar[3], _sand.tint(SAND.darkened(0.16), 0.05), Vector3.UP, 1, 1)
	_driftwood()
	_tidepool(Vector2(-16.2, 23.5), 1.7)
	_tidepool(Vector2(16.3, 24.2), 1.4)
	_tidepool(Vector2(-.6, 32.2), 1.5)
	# Cobbles gather behind the berm, as the winter swell left them.
	for i in 150:
		var x := _rng.randf_range(-18.0, 18.0)
		var z := 31.6 - sin(x * 0.22 + 1.0) * 1.1 + _rng.randfn(0.0, 0.8)
		if z > 34.5: continue
		_cobble(x, z, _rng.randf_range(0.06, 0.2))
	for i in 60: _cobble(_rng.randf_range(-18.0, 18.0), _rng.randf_range(14.2, 16.0), _rng.randf_range(0.03, 0.08))
	for i in 54: # dune grass holds the edge of the bluff below the deck
		var side := -1.0 if i % 2 else 1.0
		var x := side * _rng.randf_range(13.4, 18.8)
		var z := _rng.randf_range(4.0, 17.5)
		_grass(Vector3(x, (_sand_y(x, z) if z > 13.5 else _land.at(x, z)) - 0.03, z), _rng.randf_range(0.35, 0.75), 13)
	for i in 26:
		var x := _rng.randf_range(-12.5, 12.5)
		if absf(x) < 3.6: continue
		_grass(Vector3(x, _land.at(x, 1.6) - 0.03, _rng.randf_range(1.1, 1.8)), _rng.randf_range(0.3, 0.55), 11)
	for p: Array in [[-15.0, 9.0], [-14.3, 6.0], [14.6, 7.6], [15.2, 10.4], [-16.4, 13.0], [16.6, 12.0], [-5.6, 0.9], [6.4, 0.9]]:
		_ice_plant(Vector3(p[0], _land.at(p[0], p[1]) - 0.02, p[1]), _rng.randf_range(0.5, 0.95))
	for p: Array in [[-7.0, 23.4], [6.6, 23.9], [13.3, 24.2], [-15.2, 30.4], [2.6, 30.6]]: _kelp(p[0], p[1])


func _cobble(x: float, z: float, r: float) -> void:
	var tone: Color = [Color("77726a"), Color("8f877a"), Color("5f5d5a"), Color("a39a8a"), Color("6c5f54")][_rng.randi() % 5]
	var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled_local(Vector3(r, r * _rng.randf_range(0.45, 0.7), r * _rng.randf_range(0.65, 1.0)))
	_paint.ball(Transform3D(turn, Vector3(x, _sand_y(x, z) + r * 0.12, z)), 7, 4, _paint.tint(tone, 0.1), tone.darkened(0.35))


## Salt-bleached trunks, root end thick, lying where a storm dropped them.
func _driftwood() -> void:
	for d: Array in [[-7.4, 25.2, 0.25, 3.6, 0.19], [7.3, 25.4, -0.18, 4.4, 0.24], [-15.2, 17.2, 1.15, 2.8, 0.15], [15.9, 29.6, 0.9, 3.4, 0.2], [-0.6, 24.7, 0.1, 1.9, 0.1], [12.4, 16.2, 2.9, 2.3, 0.11], [-8.0, 31.8, -0.3, 2.6, 0.13]]:
		var way := Vector3(cos(d[2]), 0, sin(d[2]))
		var path: Array = []
		var thick: Array = []
		for i in 9:
			var t := i / 8.0
			var p: Vector3 = Vector3(d[0], 0, d[1]) + way * (d[3] * (t - 0.5)) + way.cross(Vector3.UP) * sin(t * 4.0 + d[0]) * 0.1
			var r: float = d[4] * lerpf(1.0, 0.45, t) * (1.35 if i == 0 else 1.0) * _rng.randf_range(0.92, 1.08)
			p.y = _sand_y(p.x, p.z) + r * 0.55 + t * t * 0.1
			path.append(p)
			thick.append(r)
		_wood.tube(path, thick, 9, DRIFT, 0.1)
		for k in 4: # broken roots
			var out := (-way + Vector3(0, _rng.randf_range(-0.1, 1.0), 0) + way.cross(Vector3.UP) * _rng.randf_range(-1.1, 1.1)).normalized()
			_wood.tube([path[0], path[0] + out * d[4] * 1.6, path[0] + out * d[4] * 2.6 + Vector3.UP * 0.05], [d[4] * 0.5, d[4] * 0.3, d[4] * 0.06], 6, DRIFT.darkened(0.06))
		var stub: Vector3 = path[5]
		_wood.tube([stub, stub + Vector3(0.05, d[4] * 2.0, 0) + way * 0.16, stub + Vector3(0.1, d[4] * 3.3, 0) + way * 0.42], [d[4] * 0.36, d[4] * 0.24, d[4] * 0.08], 6, DRIFT)


func _tidepool(at: Vector2, r: float) -> void:
	var y := _sand_y(at.x, at.y)
	var ring := 20
	var lip := []
	for i in ring + 1:
		var a := TAU * i / ring
		var w := r * (0.72 + 0.1 * sin(a * 3.0 + at.x) + 0.06 * sin(a * 5.0))
		lip.append(Vector3(at.x + cos(a) * w, y + 0.03, at.y + sin(a) * w * 0.7))
	for i in ring: _gloss.tri(Vector3(at.x, y + 0.03, at.y), lip[i], lip[i + 1], Color("2b4a4a"), Vector3.UP)
	for i in 17:
		var a := TAU * i / 17.0 + _rng.randf_range(-0.1, 0.1)
		var s := _rng.randf_range(0.18, 0.42)
		var p := Vector3(at.x + cos(a) * r * 0.92, 0, at.y + sin(a) * r * 0.7)
		p.y = _sand_y(p.x, p.z) + s * 0.1
		var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled_local(Vector3(s, s * _rng.randf_range(0.5, 0.95), s * 0.8))
		_paint.ball(Transform3D(turn, p), 8, 5, _paint.tint(Color("4c4a45"), 0.14), Color("2c302a"), 0.2)
		if i % 4 == 0: # an anemone, or a star, just out of the water
			_gloss.ball(Transform3D(Basis.from_scale(Vector3(0.06, 0.03, 0.06)), p.lerp(Vector3(at.x, y, at.y), 0.28) + Vector3.UP * 0.03), 8, 4, Color("4f9a6b") if i % 8 else Color("c8643c"))


func _kelp(x: float, z: float) -> void:
	for k in 7:
		var a := _rng.randf() * TAU
		var p := Vector3(x, 0, z)
		for i in 5:
			var q := p + Vector3(cos(a), 0, sin(a)) * 0.24
			a += _rng.randf_range(-0.7, 0.7)
			var out := Vector3(-sin(a), 0, cos(a)) * 0.035
			p.y = _sand_y(p.x, p.z) + 0.03
			q.y = _sand_y(q.x, q.z) + 0.03 + _rng.randf() * 0.03
			_leaf.quad(p - out, p + out, q + out, q - out, _leaf.tint(Color("4a3a1c"), 0.2), Vector3.UP, 1, 1)
			p = q


func _grass(at: Vector3, high: float, blades: int) -> void:
	for i in blades:
		var a := _rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * 0.014
		var foot := at + out * _rng.randf() * 0.09
		var mid := foot + Vector3.UP * high * 0.62 + out * high * 0.16
		var tip := foot + Vector3.UP * high * _rng.randf_range(0.75, 1.0) + out * high * _rng.randf_range(0.35, 0.7) + Vector3(0, 0, -0.1 * high)
		var c := _leaf.tint(Color("8f8f58").lerp(Color("c2ab6e"), _rng.randf()), 0.1)
		var n := (Vector3.UP + out * 0.5).normalized()
		_leaf.quad(foot - side, foot + side, mid + side * 0.8, mid - side * 0.8, c.darkened(0.25), n, 1, 1)
		_leaf.tri(mid - side * 0.8, mid + side * 0.8, tip, c, n)


func _ice_plant(at: Vector3, r: float) -> void:
	_leaf.ball(Transform3D(Basis.from_scale(Vector3(r * 0.95, 0.05, r * 0.85)), at), 13, 5, Color("5f7a42"), Color("4c5a34"), 0.25)
	for i in int(190 * r) + 20:
		var a := _rng.randf() * TAU
		var d := sqrt(_rng.randf()) * r
		var p := at + Vector3(cos(a) * d, 0.055 * sqrt(1.0 - d * d / (r * r)) - 0.01, sin(a) * d)
		var out := Vector3(cos(a * 3.1), 1.2, sin(a * 3.1)).normalized()
		var side := out.cross(Vector3.UP).normalized() * 0.022
		_leaf.tri(p - side, p + side, p + out * _rng.randf_range(0.05, 0.1), _leaf.tint(Color("6f8a4c").lerp(Color("a5563c"), _rng.randf() * _rng.randf()), 0.12), (out + Vector3.UP).normalized())
		if i % 9 == 0: # its daisies
			var q := p + Vector3.UP * 0.085
			for k in 5:
				var b := TAU * k / 5.0 + a
				_leaf.tri(q, q + Vector3(cos(b - 0.5), 0.1, sin(b - 0.5)) * 0.045, q + Vector3(cos(b + 0.5), 0.1, sin(b + 0.5)) * 0.045, Color("d85a94"), Vector3.UP)
			_leaf.tri(q + Vector3(-0.012, 0.008, -0.01), q + Vector3(0.012, 0.008, -0.01), q + Vector3(0, 0.008, 0.014), Color("f2d56a"), Vector3.UP)


# -- The colony --

static func _pick(list: Array, t: float) -> float:
	var i := 0
	while i < ALONG.size() - 2 and ALONG[i + 1] < t: i += 1
	var u := clampf(inverse_lerp(ALONG[i], ALONG[i + 1], t), 0.0, 1.0)
	return cubic_interpolate(list[i], list[i + 1], list[maxi(i - 1, 0)], list[mini(i + 2, list.size() - 1)], u)


func _seal(s: Dictionary) -> void:
	var kind: String = s.kind
	var long: float = s.length
	var pose: Array = POSES[s.pose]
	var stout: Array = STOUT[kind]
	var roar: bool = s.pose == "roar"
	var turn := Basis(Vector3.UP, s.yaw)
	var at := Vector3(s.at[0], 0, s.at[1])
	var rings := 34 if kind == "bull" else (22 if kind == "cow" else 18)
	var sides := 18 if kind == "bull" else (15 if kind == "cow" else 13)
	var back: Color = {"bull": Color("6a5444"), "cow": Color("b0936a"), "pup": Color("46362c")}[kind]
	var belly: Color = {"bull": Color("a18168"), "cow": Color("dcc69a"), "pup": Color("6a5342")}[kind]
	back = _hide.tint(back, 0.13)
	var chance := _rng.randf() * 40.0
	# The middle line, on the sand that is really there.
	var spine: Array[Vector3] = []
	var wide: Array[float] = []
	for i in rings:
		var t := float(i) / (rings - 1)
		if kind != "bull" and t > 0.5: t = lerpf(0.5, 1.0, pow((t - 0.5) * 2.0, 0.92))
		var r := maxf(_pick(stout, t), 0.006) * long
		var bend: float = s.bend * long * (sin((t - 0.15) * PI * 1.25) if s.pose == "sleep" else sin(t * PI))
		var p := at + turn * Vector3(bend, 0, (_pick(pose[0], t) - 0.5) * long)
		p.y = _sand_y(p.x, p.z) + r * 0.8 + _pick(pose[1], t) * long
		spine.append(p)
		wide.append(r)
	var body: Array = []
	var paint: Array = []
	var frames: Array[Basis] = []
	for i in rings:
		var t := float(i) / (rings - 1)
		var ahead := (spine[mini(i + 1, rings - 1)] - spine[maxi(i - 1, 0)]).normalized()
		var right := Vector3.UP.cross(ahead).normalized()
		var up := ahead.cross(right)
		frames.append(Basis(right, up, ahead))
		var ring := PackedVector3Array()
		var coat := PackedColorArray()
		var fold := 1.0
		if kind == "bull": fold += 0.04 * sin(t * 95.0) * smoothstep(0.55, 0.64, t) * smoothstep(0.88, 0.8, t)
		else: fold += 0.014 * sin(t * 80.0) * smoothstep(0.5, 0.64, t) * smoothstep(0.84, 0.76, t)
		for k in sides:
			var a := TAU * k / sides
			var low := maxf(0.0, -sin(a))
			var p := spine[i] + right * cos(a) * wide[i] * fold * (1.04 + 0.14 * low) + up * sin(a) * wide[i] * fold * (0.9 if t < 0.8 else 0.97)
			var floor_y := spine[i].y - wide[i] * 0.8 - _pick(pose[1], t) * long - 0.05
			p.y = maxf(p.y, floor_y)
			ring.append(p)
			var n := sin(p.x * 7.0 + chance) * sin(p.z * 6.1 - chance) + 0.6 * sin(p.x * 17.0 + p.y * 13.0) * sin(p.z * 15.0 + chance)
			var c := back.lerp(belly, clampf(0.5 - sin(a) * 0.95 + n * 0.13, 0.0, 1.0) * (0.95 if kind != "pup" else 0.6))
			c = c.darkened(0.07 * clampf(n, 0, 1))
			if kind == "bull": # the shield: scarred, pink, where they meet
				c = c.lerp(Color("bd8870"), smoothstep(0.56, 0.68, t) * smoothstep(0.9, 0.82, t) * clampf(0.5 - sin(a) * 0.85 + n * 0.3, 0.0, 0.85))
			if sin(a) > 0.1 and kind != "pup": # sand, flipped over the back against the sun
				c = c.lerp(SAND, clampf(n * 0.9 - 0.35, 0.0, 0.5) * smoothstep(0.75, 0.55, t))
			coat.append(c)
		body.append(ring)
		paint.append(coat)
	_hide.loft(body, paint)
	_face(kind, long, roar, spine, frames, wide, back, belly)
	_flippers(kind, long, roar, spine, frames, wide, back)


func _face(kind: String, long: float, roar: bool, spine: Array[Vector3], frames: Array[Basis], wide: Array[float], back: Color, belly: Color) -> void:
	var n := spine.size()
	var h := int(n * (0.885 if kind == "bull" else 0.87)) # the ring with the eyes
	var f := frames[mini(h + 1, n - 1)]
	var head := Transform3D(f, spine[h])
	var r := wide[h]
	var eye: float = {"bull": 0.0125, "cow": 0.0145, "pup": 0.023}[kind] * long
	for x: float in [-1.0, 1.0]:
		var p := head * Vector3(x * r * (0.87 if kind == "bull" else 0.8), r * 0.46, r * 0.2)
		_hide.ball(Transform3D(f.scaled_local(Vector3(eye * 1.3, eye * 1.2, eye * 1.35)), p - f.x * x * eye * 0.8), 9, 6, back.darkened(0.3 if kind == "bull" else 0.16))
		_gloss.ball(Transform3D(f.scaled_local(Vector3.ONE * eye), p + f.x * x * eye * (0.35 if kind == "bull" else 0.05)), 10, 7, Color("0b0908"))
	var tip := spine[n - 1]
	if kind != "bull":
		var pad := 0.0175 * long * (1.5 if kind == "pup" else 1.0)
		for x: float in [-1.0, 1.0]: # whisker pads make the smile
			_hide.ball(Transform3D(f.scaled_local(Vector3(pad * 1.05, pad * 0.85, pad * 1.2)), tip + f * Vector3(x * pad * 0.75, -pad * 0.25, -pad * 0.9)), 9, 6, belly.lerp(back, 0.3))
		_gloss.ball(Transform3D(f.scaled_local(Vector3(pad * 0.85, pad * 0.55, pad * 0.55)), tip + f * Vector3(0, pad * 0.5, -pad * 0.1)), 9, 6, Color("1a1311"))
		return
	# The nose: inflated from the brow, arched, creased twice and hung before the mouth.
	var b := spine[int(n * 0.86)]
	var u := long * (1.0 if roar else 0.94)
	var path: Array = []
	for q: Vector3 in [Vector3(0, 0.016, -0.012), Vector3(0, 0.038, 0.034), Vector3(0, 0.045, 0.078), Vector3(0, 0.030, 0.118), Vector3(0, -0.004, 0.142), Vector3(0, -0.044, 0.146), Vector3(0, -0.074, 0.136)]:
		path.append(b + f * (q * u))
	path = Kit.smooth(path, 24)
	var thick: Array = []
	var coat: Array = []
	for i in path.size():
		var t := float(i) / (path.size() - 1)
		var fat := lerpf(0.046, 0.053, smoothstep(0.0, 0.45, t)) * lerpf(1.0, 0.7, smoothstep(0.6, 1.0, t))
		if i == path.size() - 1: fat *= 0.6
		for crease: float in [0.4, 0.68]: fat *= 1.0 - 0.13 * exp(-pow((t - crease) / 0.035, 2.0))
		thick.append(fat * u)
		coat.append(back.lerp(Color("8a6350"), 0.25 + 0.5 * t))
	_hide.tube(path, thick, 14, coat, 0.03)
	var end: Vector3 = path[-1]
	for x: float in [-1.0, 1.0]: _gloss.ball(Transform3D(f.scaled_local(Vector3(0.011, 0.007, 0.011) * u), end + f * Vector3(x * 0.014 * u, -0.006 * u, 0.008 * u)), 8, 5, Color("1b1210"))
	# The jaw: shut under the nose, or dropped for that drum roll.
	var drop := 0.062 if roar else 0.014
	var root := b + f * (Vector3(0, -0.040, 0.0) * u)
	_hide.tube([root, root + f * (Vector3(0, -0.018 - drop * 0.45, 0.046) * u), root + f * (Vector3(0, -0.014 - drop, 0.090) * u), root + f * (Vector3(0, -0.008 - drop * 1.05, 0.112) * u)], [0.050 * u, 0.042 * u, 0.030 * u, 0.012 * u], 11, back.lerp(Color("9c705c"), 0.5), 0.05)
	if roar:
		_gloss.ball(Transform3D((f * Basis(Vector3.RIGHT, 0.42)).scaled_local(Vector3(0.030, 0.024, 0.062) * u), b + f * (Vector3(0, -0.046, 0.046) * u)), 12, 7, Color("8c2f33"))
		for x: float in [-1.0, 1.0]:
			_gloss.tube([b + f * (Vector3(x * 0.017, -0.028 - drop, 0.083) * u), b + f * (Vector3(x * 0.017, -0.002 - drop, 0.088) * u)], [0.006 * u, 0.0015 * u], 6, Color("efe3c4"))


func _flippers(kind: String, long: float, roar: bool, spine: Array[Vector3], frames: Array[Basis], wide: Array[float], back: Color) -> void:
	var tone := back.darkened(0.1)
	var i := int(spine.size() * (0.60 if roar else 0.63))
	var size := long * (1.0 if kind != "pup" else 1.15)
	for x: float in [-1.0, 1.0]:
		var f := frames[i]
		var flat := Vector3(f.z.x, 0, f.z.z).normalized()
		var out := Vector3(f.x.x, 0, f.x.z).normalized() * x
		var root := spine[i] + f.x * x * wide[i] * 0.82 - Vector3.UP * wide[i] * (0.5 if roar else 0.34)
		var reach := (out * 0.55 + flat * (0.75 if roar else -0.85)).normalized()
		var tip := root + reach * size * 0.17
		tip.y = _sand_y(tip.x, tip.z) + 0.03
		var knee := root.lerp(tip, 0.45) + out * size * 0.022 + Vector3.UP * size * 0.01
		var blade := Kit.smooth([root - reach * size * 0.03, knee, root.lerp(tip, 0.8), tip], 9)
		_paddle(blade, [0.050, 0.051, 0.050, 0.049, 0.049, 0.048, 0.044, 0.034, 0.014].map(func(w): return w * size), 0.013 * size, tone)
		for k in (4 if kind == "bull" else 0): # nails
			var side := reach.cross(Vector3.UP).normalized()
			var q := tip + side * (k - 1.5) * 0.014 * size - reach * 0.010 * size
			_gloss.ball(Transform3D(Basis.from_scale(Vector3.ONE * 0.005 * size), q + Vector3.UP * 0.008 * size), 5, 4, Color("1d1714"))
	# The flukes lie together, fanned.
	var tail := spine[0]
	var away := -Vector3(frames[0].z.x, 0, frames[0].z.z).normalized()
	for x: float in [-1.0, 1.0]:
		var out := Vector3(frames[0].x.x, 0, frames[0].x.z).normalized() * x
		var path: Array = []
		for k in 4:
			var t := k / 3.0
			var p := tail - away * size * 0.03 + away * size * 0.135 * t + out * size * (0.008 + 0.046 * t * t)
			p.y = _sand_y(p.x, p.z) + lerpf(tail.y - _sand_y(tail.x, tail.z), 0.035 + 0.01 * size, t)
			path.append(p)
		_paddle(path, [0.017 * size, 0.026 * size, 0.040 * size, 0.046 * size], 0.009 * size, tone)
		var tip: Vector3 = path[3]
		for k in 3: # the lobes of its edge
			var p := tip + out * (k - 1) * 0.032 * size + away * (0.014 if k != 1 else 0.002) * size
			_hide.ball(Transform3D(Basis(Vector3.UP, atan2(away.x, away.z)).scaled_local(Vector3(0.017, 0.007, 0.024) * size), p), 6, 4, tone.darkened(0.08))


## A flat limb: wide across its way, thin upward.
func _paddle(path: Array, half: Array, thick: float, tone: Color) -> void:
	var rings: Array = []
	var paint: Array = []
	for i in path.size():
		var ahead: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var side := ahead.cross(Vector3.UP).normalized()
		var up := side.cross(ahead)
		var ring := PackedVector3Array()
		var coat := PackedColorArray()
		for k in 10:
			var a := TAU * k / 10.0
			ring.append(path[i] + side * cos(a) * half[i] + up * sin(a) * thick * (1.5 if i == 0 else 1.0))
			coat.append(tone.darkened(0.12 * (k % 2)))
		rings.append(ring)
		paint.append(coat)
	_hide.loft(rings, paint)


# -- Nora --

## She keeps an eye on the arrivals and points the other way, at the bulls.
func _nora(at: Vector3) -> void:
	var w := Transform3D(Basis(Vector3.UP, PI + 0.5), at)
	var khaki := Color("8b7a5c")
	var shell := Color("1f6a73")
	var skin := Color("c98f6c")
	var straw := Color("d9bf86")
	var hair := Color("7d7468")
	for x: float in [-1.0, 1.0]:
		_paint.tube([w * Vector3(x * 0.085, 0.92, 0), w * Vector3(x * 0.1, 0.52, 0.018), w * Vector3(x * 0.11, 0.1, -0.005)], [0.092, 0.07, 0.056], 12, khaki)
		_paint.ball(w * Transform3D(Basis(Vector3.UP, x * 0.14).scaled_local(Vector3(0.05, 0.05, 0.135)), Vector3(x * 0.115, 0.045, 0.045)), 12, 7, Color("5a4331"))
		_paint.ball(w * Transform3D(Basis(Vector3.UP, x * 0.14).scaled_local(Vector3(0.056, 0.018, 0.145)), Vector3(x * 0.115, 0.014, 0.045)), 12, 5, Color("2a2622"))
		_paint.tube([w * Vector3(x * 0.11, 0.06, -0.005), w * Vector3(x * 0.11, 0.16, -0.005)], [0.056, 0.06], 12, Color("5a4331"))
	# The windbreaker, full at the back where the wind gets in.
	var rings: Array = []
	var coat: Array = []
	for r: Array in [[0.80, 0.168, 0.125, 0.0], [0.815, 0.178, 0.135, 0.0], [0.90, 0.172, 0.13, -0.002], [1.0, 0.16, 0.122, -0.004], [1.14, 0.176, 0.128, -0.006], [1.235, 0.187, 0.124, -0.006], [1.245, 0.188, 0.124, -0.006], [1.29, 0.189, 0.117, -0.007], [1.30, 0.188, 0.115, -0.007], [1.345, 0.176, 0.1, -0.008], [1.395, 0.125, 0.08, -0.01], [1.425, 0.075, 0.07, -0.006], [1.475, 0.072, 0.07, 0.002]]:
		var ring := PackedVector3Array()
		var c := PackedColorArray()
		for k in 20:
			var a := TAU * k / 20.0
			var crease := 1.0 + 0.016 * sin(a * 6.0 + r[0] * 19.0)
			ring.append(w * Vector3(cos(a) * r[1] * crease, r[0], sin(a) * r[2] * crease + r[3]))
			c.append(Color("e0a53a") if r[0] > 1.24 and r[0] < 1.295 else (shell.lightened(0.06) if r[0] > 1.295 else shell.darkened(0.1 if r[0] < 0.82 else 0.0)))
		rings.append(ring)
		coat.append(c)
	_paint.loft(rings, coat)
	_metal.box(w * Transform3D(Basis.IDENTITY, Vector3(0, 1.08, 0.124)), Vector3(0.008, 0.48, 0.012), Color("cfc6ae"))
	_paint.ball(w * Transform3D(Basis.from_scale(Vector3(0.033, 0.033, 0.012)), Vector3(0.095, 1.215, 0.108)), 12, 5, Color("f1e3bf")) # the docents' patch
	_gloss.ball(w * Transform3D(Basis.from_scale(Vector3(0.018, 0.010, 0.008)), Vector3(0.095, 1.213, 0.119)), 8, 4, Color("3a2c25"))
	# Her left arm holds the notes, her right one shows where to look.
	var left := [Vector3(0.13, 1.335, -0.005), Vector3(0.235, 1.2, -0.02), Vector3(0.262, 1.09, 0.0), Vector3(0.235, 1.04, 0.09), Vector3(0.18, 1.035, 0.175)]
	var right := [Vector3(-0.13, 1.335, -0.005), Vector3(-0.28, 1.27, -0.06), Vector3(-0.37, 1.18, -0.13), Vector3(-0.49, 1.25, -0.22), Vector3(-0.58, 1.31, -0.3)]
	for arm: Array in [left, right]:
		_paint.tube(Kit.smooth(arm.map(func(p): return w * p), 11), [0.066, 0.064, 0.06, 0.057, 0.055, 0.053, 0.05, 0.047, 0.045, 0.044, 0.043], 11, shell.lightened(0.03))
		_paint.ball(w * Transform3D(Basis.from_scale(Vector3(0.068, 0.062, 0.07)), Vector3(signf(arm[0].x) * 0.16, 1.325, -0.006)), 12, 7, shell.lightened(0.05))
		var hand: Vector3 = arm[4]
		var way: Vector3 = (hand - arm[3]).normalized()
		_paint.ball(w * Transform3D(Basis.looking_at(way).scaled_local(Vector3(0.036, 0.02, 0.05)), hand + way * 0.035), 10, 6, skin)
	var point := (right[4] - right[3] as Vector3).normalized()
	for k in 4:
		var p: Vector3 = right[4] + point * 0.07 + Vector3.UP * (0.018 - k * 0.012)
		_paint.tube([w * p, w * (p + point * (0.07 if k < 3 else 0.055))], [0.0095, 0.006], 6, skin)
	_paint.tube([w * (right[4] + point * 0.03 + Vector3(0, 0.02, 0)), w * (right[4] + point * 0.06 + Vector3(0, 0.055, 0.005))], [0.011, 0.007], 6, skin)
	var notes := Transform3D(Basis(Vector3.RIGHT, -0.9) * Basis(Vector3.UP, 0.1), Vector3(0.05, 1.09, 0.2))
	_wood.box(w * notes, Vector3(0.22, 0.3, 0.008), Color("8a5f3a"))
	_paint.box(w * notes * Transform3D(Basis.IDENTITY, Vector3(0, -0.01, 0.006)), Vector3(0.195, 0.255, 0.004), Color("f2eee2"), 0.0)
	_metal.box(w * notes * Transform3D(Basis.IDENTITY, Vector3(0, 0.135, 0.01)), Vector3(0.08, 0.022, 0.01), Color("b8b8b4"))
	# Neck and head, chin to crown.
	_paint.tube([w * Vector3(0, 1.40, 0.0), w * Vector3(0, 1.54, 0.012)], [0.05, 0.046], 12, skin.darkened(0.06))
	rings = []
	coat = []
	for r: Array in [[1.490, 0.022, 0.026, 0.060], [1.498, 0.040, 0.046, 0.046], [1.515, 0.053, 0.064, 0.034], [1.540, 0.063, 0.078, 0.022], [1.570, 0.069, 0.086, 0.014], [1.605, 0.072, 0.090, 0.008], [1.640, 0.072, 0.091, 0.004], [1.680, 0.064, 0.082, 0.0], [1.712, 0.040, 0.052, -0.002], [1.720, 0.012, 0.016, -0.002]]:
		var ring := PackedVector3Array()
		var c := PackedColorArray()
		for k in 18:
			var a := TAU * k / 18.0
			ring.append(w * Vector3(cos(a) * r[1], r[0], sin(a) * r[2] + r[3]))
			c.append(skin.lerp(Color("c4745a"), 0.35 * exp(-pow((r[0] - 1.56) / 0.02, 2.0)) * exp(-pow((absf(cos(a)) - 0.62) / 0.2, 2.0)) * float(sin(a) > 0.0)))
		rings.append(ring)
		coat.append(c)
	_paint.loft(rings, coat)
	_paint.ball(w * Transform3D(Basis.from_scale(Vector3(0.0115, 0.017, 0.016)), Vector3(0, 1.566, 0.103)), 9, 6, skin.lightened(0.03))
	_paint.ball(w * Transform3D(Basis.from_scale(Vector3(0.007, 0.022, 0.009)), Vector3(0, 1.588, 0.096)), 8, 5, skin)
	_paint.ball(w * Transform3D(Basis.from_scale(Vector3(0.021, 0.0042, 0.007)), Vector3(0, 1.532, 0.0945)), 10, 5, Color("a4544a"))
	for x: float in [-1.0, 1.0]:
		_paint.ball(w * Transform3D(Basis(Vector3.BACK, x * 0.5).scaled_local(Vector3(0.007, 0.003, 0.004)), Vector3(x * 0.022, 1.535, 0.09)), 6, 4, Color("a4544a"))
		_paint.ball(w * Transform3D(Basis.from_scale(Vector3(0.0125, 0.0068, 0.006)), Vector3(x * 0.027, 1.597, 0.0865)), 9, 6, Color("f4efe6"))
		_gloss.ball(w * Transform3D(Basis.from_scale(Vector3(0.0062, 0.0062, 0.004)), Vector3(x * 0.027 - 0.001, 1.597, 0.0905)), 8, 5, Color("35261b"))
		_paint.ball(w * Transform3D(Basis(Vector3.BACK, -x * 0.12).scaled_local(Vector3(0.017, 0.0032, 0.005)), Vector3(x * 0.028, 1.614, 0.0865)), 8, 4, hair.darkened(0.2))
		_paint.ball(w * Transform3D(Basis.from_scale(Vector3(0.009, 0.02, 0.013)), Vector3(x * 0.073, 1.585, 0.002)), 7, 5, skin.darkened(0.04))
	_paint.ball(w * Transform3D(Basis.from_scale(Vector3(0.081, 0.092, 0.086)), Vector3(0, 1.622, -0.022)), 16, 9, hair, hair.darkened(0.12))
	_paint.ball(w * Transform3D(Basis.from_scale(Vector3(0.042, 0.04, 0.04)), Vector3(0, 1.565, -0.115)), 11, 7, hair.lightened(0.05), hair.darkened(0.15))
	# The hat, its brim dipped over her eyes.
	_paint.lathe(w * Transform3D(Basis(Vector3.RIGHT, 0.06).scaled_local(Vector3(1, 1, 1.07)), Vector3(0, 1.66, 0)), [Vector2(0.001, -0.004), Vector2(0.1, -0.004), Vector2(0.19, -0.024), Vector2(0.199, -0.019), Vector2(0.19, -0.013), Vector2(0.1, 0.01), Vector2(0.001, 0.012)], 26, straw)
	_paint.lathe(w * Transform3D(Basis.from_scale(Vector3(1, 1, 1.08)), Vector3(0, 1.66, 0)), [Vector2(0.093, 0.0), Vector2(0.092, 0.03)], 20, Color("7c3f2c"))
	_paint.lathe(w * Transform3D(Basis.from_scale(Vector3(1, 1, 1.08)), Vector3(0, 1.66, 0)), [Vector2(0.090, 0.03), Vector2(0.084, 0.075), Vector2(0.07, 0.096), Vector2(0.03, 0.101), Vector2(0.001, 0.099)], 20, straw)
	# Her own glasses, worn smooth, on a leather strap.
	for x: float in [-1.0, 1.0]:
		_metal.lathe(w * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(x * 0.034, 1.105, 0.155)), [Vector2(0.02, 0.0), Vector2(0.031, 0.0), Vector2(0.031, 0.05), Vector2(0.022, 0.07), Vector2(0.02, 0.11), Vector2(0.012, 0.115)], 12, Color("2c2f2e"))
		_paint.tube(Kit.smooth([w * Vector3(x * 0.045, 1.2, 0.165), w * Vector3(x * 0.07, 1.31, 0.118), w * Vector3(x * 0.08, 1.41, 0.045), w * Vector3(x * 0.05, 1.45, -0.055), w * Vector3(0, 1.455, -0.078)], 9), [0.007, 0.007, 0.007, 0.007, 0.007, 0.007, 0.007, 0.007, 0.007], 5, Color("4b3324"))
	_metal.box(w * Transform3D(Basis.IDENTITY, Vector3(0, 1.165, 0.165)), Vector3(0.05, 0.03, 0.025), Color("2c2f2e"))


func _gulls() -> void:
	var fence := DECK + 1.15
	for g: Array in [[-7.55, 12.45, fence, 0.6], [11.3, 12.4, fence, 2.6], [7.0, 25.33, NAN, 1.2], [-2.4, 24.3, NAN, -0.5], [-2.9, 24.9, NAN, 0.9], [13.2, 16.35, NAN, 2.2]]:
		var y: float = g[2] if is_finite(g[2]) else _sand_y(g[0], g[1]) + (0.34 if g[0] > 6.0 else 0.0)
		var w := Transform3D(Basis(Vector3.UP, g[3]), Vector3(g[0], y, g[1]))
		var white := Color("efece4")
		_paint.ball(w * Transform3D(Basis(Vector3.RIGHT, -0.22).scaled_local(Vector3(0.068, 0.07, 0.15)), Vector3(0, 0.17, 0)), 10, 7, white)
		_paint.tube([w * Vector3(0, 0.2, 0.09), w * Vector3(0, 0.27, 0.125), w * Vector3(0, 0.31, 0.14)], [0.045, 0.036, 0.036], 8, white)
		_paint.ball(w * Transform3D(Basis.from_scale(Vector3(0.038, 0.037, 0.046)), Vector3(0, 0.315, 0.147)), 9, 6, white)
		_paint.tube([w * Vector3(0, 0.308, 0.18), w * Vector3(0, 0.302, 0.235)], [0.012, 0.005], 6, Color("e0a22e"))
		for x: float in [-1.0, 1.0]:
			_paint.ball(w * Transform3D((Basis(Vector3.RIGHT, -0.1) * Basis(Vector3.UP, -x * 0.1)).scaled_local(Vector3(0.022, 0.055, 0.16)), Vector3(x * 0.058, 0.19, -0.04)), 9, 6, Color("8b9298"))
			_paint.tube([w * Vector3(x * 0.03, 0.19, -0.16), w * Vector3(x * 0.012, 0.185, -0.25)], [0.022, 0.006], 6, Color("26272a"))
			_paint.tube([w * Vector3(x * 0.026, 0.12, 0.01), w * Vector3(x * 0.026, 0.0, 0.012)], [0.007, 0.006], 5, Color("d79a78"))
			_gloss.ball(w * Transform3D(Basis.from_scale(Vector3.ONE * 0.007), Vector3(x * 0.032, 0.325, 0.16)), 6, 4, Color("15120f"))


# -- Tools --

## The survey's ground under the attraction, asked every `step` metres and then between. Its creases run beside the road, along X.
class Land extends RefCounted:
	var _area: Rect2
	var _step := Vector2.ONE
	var _wide := 0
	var _y := PackedFloat32Array()

	func _init(area: Rect2, ground_y: Callable, step := Vector2.ONE) -> void:
		_area = area
		_step = step
		_wide = int(area.size.x / step.x) + 1
		for z in int(area.size.y / step.y) + 1:
			for x in _wide:
				var y := float(ground_y.call(area.position.x + x * step.x, area.position.y + z * step.y))
				_y.append(y if is_finite(y) else 0.0)

	func at(x: float, z: float) -> float:
		var u := clampf(x - _area.position.x, 0.0, _area.size.x - 0.001) / _step.x
		var v := clampf(z - _area.position.y, 0.0, _area.size.y - 0.001) / _step.y
		var i := int(v) * _wide + int(u)
		u = fposmod(u, 1.0)
		v = fposmod(v, 1.0)
		return lerpf(lerpf(_y[i], _y[i + 1], u), lerpf(_y[i + _wide], _y[i + _wide + 1], u), v)


## One mesh of many shapes that wear one material. Colours are said as they look.
class Kit extends RefCounted:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	static var _grain: ImageTexture
	static var _balls := {}

	func _init(seed_value := 1) -> void: rng.seed = seed_value

	func tint(c: Color, by := 0.08) -> Color:
		var k := 1.0 + rng.randf_range(-by, by)
		return Color(minf(c.r * k, 1.0), minf(c.g * k, 1.0), minf(c.b * k, 1.0))

	func _corner(p: Vector3, n: Vector3, c: Color, t := Vector2.ZERO) -> void:
		points.append(p)
		normals.append(n)
		colours.append(c)
		uv.append(t)

	func tri(a: Vector3, b: Vector3, c: Vector3, ink: Color, out: Vector3) -> void:
		var k := points.size()
		for p: Vector3 in [a, b, c]: _corner(p, out, ink)
		index.append_array([k, k + 2, k + 1] if (b - a).cross(c - a).dot(out) > 0.0 else [k, k + 1, k + 2])

	## Round its rim. `out` says which side is seen; the grain runs from a to b, or from b to c if `turned`.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ink: Color, out: Vector3, u := 1.0, w := 1.0, turned := false) -> void:
		var n := (b - a).cross(d - a)
		if n.length_squared() < 1e-14: n = (c - b).cross(d - c)
		var k := points.size()
		var same := n.dot(out) > 0.0
		n = n.normalized() if same else -n.normalized()
		var o := Vector2(rng.randf(), rng.randf())
		u *= 0.7
		w *= 2.4
		_corner(a, n, ink, o)
		_corner(b, n, ink, o + (Vector2(0, w) if turned else Vector2(u, 0)))
		_corner(c, n, ink, o + Vector2(u, w))
		_corner(d, n, ink, o + (Vector2(u, 0) if turned else Vector2(0, w)))
		index.append_array([k, k + 2, k + 1, k, k + 3, k + 2] if same else [k, k + 1, k + 2, k, k + 2, k + 3])

	func box(at: Transform3D, size: Vector3, ink: Color, vary := 0.08) -> void:
		var shade := tint(ink, vary) if vary > 0.0 else ink
		var h := size * 0.5
		var long := size.max_axis_index()
		for k in 3:
			var p := (k + 1) % 3
			var q := (k + 2) % 3
			if q == long:
				q = p
				p = long
			var e := Vector3.ZERO
			var f := Vector3.ZERO
			var m := Vector3.ZERO
			e[p] = h[p]
			f[q] = h[q]
			m[k] = h[k]
			for s: float in [-1.0, 1.0]:
				quad(at * (m * s - e - f), at * (m * s + e - f), at * (m * s + e + f), at * (m * s - e + f), shade, at.basis[k] * s, size[p], size[q])

	func beam(a: Vector3, b: Vector3, wide: float, high: float, ink: Color, vary := 0.08, roll := 0.0) -> void:
		var way := (b - a).normalized()
		var side := Vector3.UP.cross(way)
		side = Vector3.RIGHT if side.length_squared() < 1e-6 else side.normalized()
		var at := Basis(side, way.cross(side), way)
		if roll != 0.0: at = at * Basis(Vector3.BACK, roll)
		box(Transform3D(at, (a + b) * 0.5), Vector3(wide, high, a.distance_to(b)), ink, vary)

	## A skin over rings of equally many points. `paint`: one PackedColorArray for each ring.
	func loft(rings: Array, paint: Array, cap_a := true, cap_b := true) -> void:
		var n := rings.size()
		var s: int = rings[0].size()
		var middle: Array[Vector3] = []
		for ring: PackedVector3Array in rings:
			var m := Vector3.ZERO
			for p in ring: m += p
			middle.append(m / s)
		var first := points.size()
		var outward := 0.0
		for r in n:
			for k in s + 1:
				var j := k % s
				var p: Vector3 = rings[r][j]
				var across: Vector3 = rings[r][(j + 1) % s] - rings[r][(j + s - 1) % s]
				var along: Vector3 = rings[mini(r + 1, n - 1)][j] - rings[maxi(r - 1, 0)][j]
				var norm := across.cross(along)
				if norm.length_squared() < 1e-16: norm = p - middle[r]
				outward += norm.normalized().dot((p - middle[r]).normalized())
				_corner(p, norm.normalized(), paint[r][j], Vector2(r * 0.25, k * 2.0 / s))
		var same := outward > 0.0
		if not same:
			for i in range(first, points.size()): normals[i] = -normals[i]
		for r in n - 1:
			for k in s:
				var a := first + r * (s + 1) + k
				var b := a + 1
				var c := a + s + 2
				var d := a + s + 1
				index.append_array([a, c, b, a, d, c] if same else [a, b, c, a, c, d])
		for end: Array in [[0, 1, cap_a], [n - 1, n - 2, cap_b]]:
			if not end[2]: continue
			var out: Vector3 = (middle[end[0]] - middle[end[1]]).normalized()
			for k in s: tri(middle[end[0]], rings[end[0]][k], rings[end[0]][(k + 1) % s], paint[end[0]][k], out)

	## Round and thick along a way. `ink`: a colour, or one for each point.
	func tube(path: Array, thick: Array, sides: int, ink: Variant, rough := 0.0) -> void:
		var rings: Array = []
		var paint: Array = []
		var side := Vector3.ZERO
		for i in path.size():
			var ahead: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			if side == Vector3.ZERO:
				side = ahead.cross(Vector3.UP)
				if side.length_squared() < 1e-4: side = Vector3.RIGHT
			side = (side - ahead * side.dot(ahead)).normalized()
			var up := side.cross(ahead)
			var ring := PackedVector3Array()
			var coat := PackedColorArray()
			for k in sides:
				var a := TAU * k / sides
				var r: float = thick[i] * (1.0 + (rng.randf_range(-rough, rough) if rough > 0.0 else 0.0))
				ring.append(path[i] + (side * cos(a) + up * sin(a)) * r)
				coat.append(tint(ink[i] if ink is Array else ink, 0.05 + rough))
			rings.append(ring)
			paint.append(coat)
		loft(rings, paint)

	## Turned about its own upright: (radius, height) from the foot up.
	func lathe(at: Transform3D, shape: Array, sides: int, ink: Color) -> void:
		var rings: Array = []
		var paint: Array = []
		var coat := PackedColorArray()
		coat.resize(sides)
		coat.fill(ink)
		for q: Vector2 in shape:
			var ring := PackedVector3Array()
			for k in sides: ring.append(at * Vector3(cos(TAU * k / sides) * q.x, q.y, sin(TAU * k / sides) * q.x))
			rings.append(ring)
			paint.append(coat)
		loft(rings, paint)

	## `at` scales it. `under`: the colour below. `rough` makes a stone of it.
	func ball(at: Transform3D, sides: int, rows: int, ink: Color, under: Variant = null, rough := 0.0) -> void:
		var first := points.size()
		var key := Vector2i(sides, rows)
		if not _balls.has(key): _balls[key] = _sphere(sides, rows)
		var unit: PackedVector3Array = _balls[key][0]
		if rough > 0.0:
			var bumps := PackedFloat32Array()
			for k in sides: bumps.append(rng.randf_range(-rough, rough))
			var lumpy := unit.duplicate()
			for i in unit.size():
				var p := unit[i]
				lumpy[i] = p * (1.0 + bumps[(i % (sides + 1) % sides + i / (sides + 1) * 3) % sides] * (1.0 - p.y * p.y))
			points.append_array(at * lumpy)
		else: points.append_array(at * unit)
		# The mesh keeps directions only, so these need not be one long.
		normals.append_array(Transform3D(at.basis.inverse().transposed(), Vector3.ZERO) * unit)
		uv.append_array(_balls[key][1])
		var coat := PackedColorArray()
		coat.resize(unit.size())
		coat.fill(ink)
		if under != null:
			for i in unit.size(): coat[i] = ink.lerp(under, clampf(0.5 - unit[i].y * 0.8, 0.0, 1.0))
		colours.append_array(coat)
		for i: int in _balls[key][2]: index.append(first + i)

	static func _sphere(sides: int, rows: int) -> Array:
		var unit := PackedVector3Array()
		var at := PackedVector2Array()
		var order := PackedInt32Array()
		for r in rows + 1:
			var v := PI * r / rows
			for k in sides + 1:
				var a := TAU * (k % sides) / sides
				unit.append(Vector3(sin(v) * cos(a), cos(v), sin(v) * sin(a)))
				at.append(Vector2(float(k) / sides, float(r) / rows))
		for r in rows:
			for k in sides:
				var a := r * (sides + 1) + k
				if r < rows - 1: order.append_array([a, a + sides + 1, a + sides + 2])
				if r > 0: order.append_array([a, a + sides + 2, a + 1])
		return [unit, at, order]

	## A cloth of ground: `wide` points in each row, rows toward +Z.
	func sheet(at: PackedVector3Array, paint: PackedColorArray, wide: int) -> void:
		var first := points.size()
		var deep := at.size() / wide
		for r in deep:
			for k in wide:
				var across := at[r * wide + mini(k + 1, wide - 1)] - at[r * wide + maxi(k - 1, 0)]
				var along := at[mini(r + 1, deep - 1) * wide + k] - at[maxi(r - 1, 0) * wide + k]
				_corner(at[r * wide + k], along.cross(across).normalized(), paint[r * wide + k], Vector2(k, r))
		for r in deep - 1:
			for k in wide - 1:
				var a := first + r * wide + k
				index.append_array([a, a + 1, a + wide + 1, a, a + wide + 1, a + wide])

	## Flat letters of this height, in the middle of `at`, read along `basis.x`.
	func write(font: Font, words: String, high: float, at: Vector3, basis: Basis, ink: Color) -> void:
		var made := TextMesh.new()
		made.font = font
		made.text = words
		made.font_size = 32
		made.pixel_size = high / 23.0 # a capital of these faces is some 0.7 of the size
		made.depth = 0.0
		made.curve_step = 3.0
		var arrays := made.get_mesh_arrays()
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null: return
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var first := points.size()
		for p in v: _corner(at + basis * Vector3(p.x, p.y, 0.0), basis.z, ink)
		if arrays[Mesh.ARRAY_INDEX] == null:
			for i in v.size(): index.append(first + i)
		else:
			for i: int in arrays[Mesh.ARRAY_INDEX]: index.append(first + i)

	## A rounder way through the same points.
	static func smooth(way: Array, count: int) -> Array:
		var out: Array = []
		for i in count:
			var t := float(i) / (count - 1) * (way.size() - 1)
			var k := mini(int(t), way.size() - 2)
			out.append((way[k] as Vector3).cubic_interpolate(way[k + 1], way[maxi(k - 1, 0)], way[mini(k + 2, way.size() - 1)], t - k))
		return out

	func show(root: Node3D, label: String, look: Material, shade := true) -> MeshInstance3D:
		if points.is_empty(): return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var node := MeshInstance3D.new()
		node.name = label
		node.mesh = mesh
		node.material_override = look
		node.visibility_range_end = 500.0
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
		return node

	# -- Materials --

	static func matt(rough: float, shine := 0.25) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = rough
		m.metallic_specular = shine
		return m

	static func metal(rough: float) -> StandardMaterial3D:
		var m := matt(rough, 0.5)
		m.metallic = 0.75
		return m

	static func leaves() -> StandardMaterial3D:
		var m := matt(0.85, 0.2)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m

	static func wood(rough: float) -> StandardMaterial3D:
		var m := matt(rough, 0.2)
		m.albedo_texture = _streaks()
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return m

	## Fine grain along u, drawn here so that no picture has to travel.
	static func _streaks() -> ImageTexture:
		if _grain: return _grain
		const W := 128
		const H := 128
		var r := RandomNumberGenerator.new()
		r.seed = 5
		var data := PackedByteArray()
		data.resize(W * H)
		for y in H:
			var tone := r.randf_range(0.84, 1.0)
			if r.randf() < 0.1: tone *= 0.82
			var wave := r.randf() * TAU
			for x in W:
				var k := tone + 0.07 * sin(TAU * x / W + wave) + 0.035 * sin(TAU * 5.0 * x / W + wave * 3.0) + r.randf_range(-0.03, 0.03)
				data[y * W + x] = clampi(int(k * 255.0), 0, 255)
		var picture := Image.create_from_data(W, H, false, Image.FORMAT_L8, data)
		picture.generate_mipmaps()
		_grain = ImageTexture.create_from_image(picture)
		return _grain

	## Panes and lanterns. By day they are glass, after dark the colour in their corners shines.
	static func glow() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = "shader_type spatial;
uniform float night = 0.0;
void fragment() {
	vec3 tone = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = tone * mix(0.32, 0.12, night);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	EMISSION = tone * mix(0.05, 1.1, night);
}"
		return m

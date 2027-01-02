extends RefCounted
## A cedar walk over the dunes at Pismo Beach and the eight-sided deck at its end, from the metres in pismo.json:
## `rim`, `fences`, `benches` and `bollards` are drawn from the same numbers that stop a walker in `solids`.
## Attraction frame: +X along the road, +Y up, +Z away from it; whoever stands on the road looking out has +X on their left.

const Kit := preload("res://story/places/attractions/santa_barbara_visual.gd").Kit
const DECK := -0.55
const CEDAR := Color("b5aa9a")
const DRIFT := Color("a39a8c")
const PILE := Color("6f6456")
const FENCE := Color("9c8a74")
const SAND := Color("cdb78e")
const GRASS := Color("93a05a")
const STEEL := Color("bfc5c8")
const TEAL := Color("5ba3a0")
const CREAM := Color("f0e6cc")
const CORAL := Color("e8795a")
const BULB := Color("ffb866")


static func build(root: Node3D, cfg: Dictionary, ground_y: Callable) -> Array:
	var kit := Kit.new(8302, ground_y)
	_walk(kit)
	_rail(kit, cfg.get("rim", []))
	_dunes(kit)
	for run: Array in cfg.get("fences", []): _fence(kit, run)
	for at: Array in cfg.get("benches", []): _bench(kit, Vector3(at[0], DECK, at[1]))
	for at: Array in cfg.get("bollards", []): _bollard(kit, at[0], at[1])
	_welcome(kit)
	_boards(kit)
	_shower(kit)
	_viewer(kit, Vector3(6.1, DECK, 24.9))
	var mats := kit.commit(root)
	Kit.letters(root, "Welcome", str(cfg.get("signs", {}).get("welcome", "")), Transform3D(Basis(Vector3.UP, PI), Vector3(5.0, 1.38, 0.845)), 2.6, CREAM, 0.02)
	return mats


## The top of the boards, as `decks` has it.
static func _high(z: float) -> float:
	if z < 3.0: return lerpf(0.14, 0.0, clampf((z + 1.5) / 4.5, 0.0, 1.0))
	return lerpf(0.0, DECK, clampf((z - 3.0) / 13.0, 0.0, 1.0))


## Half the width of the deck: an oblong without its four corners.
static func _half(z: float) -> float:
	return 8.5 - maxf(0.0, maxf(19.0 - z, z - 23.5))


static func _walk(kit: Kit) -> void:
	# The walk: boards across it on three stringers.
	var z := -1.5
	while z < 15.99:
		var to := minf(z + 0.2, 16.0)
		var tone := kit.vary(CEDAR, 0.08)
		var split := kit.rng.randf_range(-1.2, 1.2)
		kit.plank(z, to - 0.012, -3.22, split - 0.004, _high(z), _high(to), tone)
		kit.plank(z, to - 0.012, split + 0.004, 3.22, _high(z), _high(to), kit.vary(CEDAR, 0.1))
		z = to
	for x: float in [-3.05, 0.0, 3.05]:
		for run in [[-1.5, 3.0], [3.0, 16.0]]:
			kit.bar("timber", Vector3(x, _high(run[0]) - 0.16, run[0]), Vector3(x, _high(run[1]) - 0.16, run[1]), 0.1, 0.22, PILE)
	kit.quad("timber", Vector3(-3.1, _high(3.0) - 0.06, 3.0), Vector3(3.1, _high(3.0) - 0.06, 3.0), Vector3(3.1, DECK - 0.06, 16.0), Vector3(-3.1, DECK - 0.06, 16.0), Vector3.UP, Color("574b3e"))
	kit.quad("timber", Vector3(-3.1, 0.08, -1.48), Vector3(3.1, 0.08, -1.48), Vector3(3.1, -0.06, 3.0), Vector3(-3.1, -0.06, 3.0), Vector3.UP, Color("574b3e"))
	for i in 7:
		var at := 0.6 + i * 2.45
		for x: float in [-3.05, 3.05]: kit.post(Vector3(x, _high(at) - 0.05, at), 0.18, kit.vary(PILE, 0.12))
		if i: kit.bar("timber", Vector3(-3.2, _high(at) - 0.3, at), Vector3(3.2, _high(at) - 0.3, at), 0.1, 0.18, PILE)
	# A low kerb on both sides.
	for x: float in [-3.14, 3.14]:
		for run in [[0.6, 3.0], [3.0, 15.9]]: kit.bar("timber", Vector3(x, _high(run[0]) + 0.1, run[0]), Vector3(x, _high(run[1]) + 0.1, run[1]), 0.1, 0.1, DRIFT)
	# The overlook.
	z = 16.0
	while z < 26.49:
		var to := minf(z + 0.2, 26.5)
		var a := _half(z) + 0.08
		var b := _half(to) + 0.08
		var cuts := [-a, kit.rng.randf_range(-4.2, -2.2), kit.rng.randf_range(1.6, 3.8), a]
		for i in 3:
			kit.plank(z, to - 0.012, cuts[i] + 0.004, cuts[i + 1] - 0.004, DECK, DECK, kit.vary(CEDAR, 0.08), a - b if i == 0 else 0.0, b - a if i == 2 else 0.0)
		z = to
	var dark := Color("574b3e")
	for part in [[16.02, 19.0], [19.0, 23.5], [23.5, 26.48]]:
		var a := _half(part[0])
		var b := _half(part[1])
		kit.quad("timber", Vector3(-a, DECK - 0.06, part[0]), Vector3(a, DECK - 0.06, part[0]), Vector3(b, DECK - 0.06, part[1]), Vector3(-b, DECK - 0.06, part[1]), Vector3.UP, dark)
	for at: float in [18.0, 20.5, 23.0, 25.4]:
		var wide := _half(at) - 0.3
		kit.bar("timber", Vector3(-wide, DECK - 0.2, at), Vector3(wide, DECK - 0.2, at), 0.12, 0.24, PILE)
		for i in 4: kit.pile(Vector3(lerpf(-wide + 0.6, wide - 0.6, i / 3.0), DECK - 0.1, at), 0.13, kit.vary(PILE, 0.12))


static func _rail(kit: Kit, rim: Array) -> void:
	for i in rim.size() - 1:
		var a := Vector3(rim[i][0], DECK, rim[i][1])
		var b := Vector3(rim[i + 1][0], DECK, rim[i + 1][1])
		var long := a.distance_to(b)
		kit.bar("timber", a + Vector3.DOWN * 0.19, b + Vector3.DOWN * 0.19, 0.12, 0.28, PILE.lightened(0.05))
		kit.bar("timber", a + Vector3.UP * 0.965, b + Vector3.UP * 0.965, 0.19, 0.055, DRIFT.lightened(0.08))
		kit.bar("timber", a + Vector3.UP * 0.89, b + Vector3.UP * 0.89, 0.06, 0.1, DRIFT)
		var bays := maxi(1, ceili(long / 2.0))
		for j in bays + (1 if i == rim.size() - 2 else 0):
			var p := a.lerp(b, float(j) / bays)
			# One timber from the rail down into the sand.
			var low: float = kit.foot(p.x, p.z, DECK)
			kit.box("timber", Transform3D(Basis(Vector3.UP, atan2(a.z - b.z, b.x - a.x)), Vector3(p.x, (low + DECK + 0.94) * 0.5, p.z)), Vector3(0.13, DECK + 0.94 - low, 0.13), kit.vary(DRIFT, 0.08), 12)
		for k in 6:
			var y := 0.13 + k * 0.125
			kit.tube("metal", a + Vector3.UP * y, b + Vector3.UP * y, 0.006, 0.006, 4, STEEL)
		# Braces on the side of the sea, where the sand has fallen away.
		if a.z > 23.0 and b.z > 23.0:
			for j in bays:
				var p := a.lerp(b, float(j) / bays)
				var q := a.lerp(b, float(j + 1) / bays)
				kit.bar("timber", p + Vector3.DOWN * 0.3, Vector3(q.x, kit.ground(q.x, q.z) - 0.1, q.z), 0.05, 0.13, PILE)
				kit.bar("timber", q + Vector3.DOWN * 0.3, Vector3(p.x, kit.ground(p.x, p.z) - 0.1, p.z), 0.05, 0.13, PILE)


# -- Sand, grass and the fences that hold them --

## Blown sand on top of the ground beside the walk. It runs out below the grass at its edges.
static func _mound(x: float, z: float) -> float:
	var out := 0.0
	for m in [[5.4, 4.2, 1.5, 0.3], [6.6, 8.6, 1.9, 0.42], [5.3, 12.4, 1.5, 0.3], [-5.2, 6.4, 1.5, 0.32], [-6.7, 10.4, 1.9, 0.44], [-5.8, 14.0, 1.3, 0.24], [9.6, 14.0, 1.7, 0.34], [-9.8, 15.4, 1.8, 0.36], [-9.3, 5.0, 1.8, 0.26]]:
		var d: float = Vector2(x - m[0], z - m[1]).length_squared() / (m[2] * m[2])
		out += m[3] * exp(-d)
	return out


static func _dunes(kit: Kit) -> void:
	for side: float in [-1.0, 1.0]:
		var wide := 13
		var long := 24
		var rows := []
		for j in long + 1:
			var row := []
			for i in wide + 1:
				var x := side * (3.45 + i * 0.7)
				var z := 1.0 + j * 0.74
				# Under the deck the sand stays as it was surveyed.
				var edge := minf(minf(i, wide - i), minf(j, long - j))
				var keep := smoothstep(0.0, 2.5, edge)
				if z > 15.0: keep *= smoothstep(0.3, 1.8, absf(x) - _half(maxf(z, 16.0)))
				row.append(Vector3(x, kit.ground(x, z) - 0.07 + _mound(x, z) * keep, z))
			rows.append(row)
		for j in long:
			for i in wide:
				var a: Vector3 = rows[j][i]
				var b: Vector3 = rows[j][i + 1]
				var c: Vector3 = rows[j + 1][i + 1]
				var d: Vector3 = rows[j + 1][i]
				if _mound(a.x, a.z) < 0.03 and _mound(c.x, c.z) < 0.03: continue
				_sand(kit, [a, b, c, d])
		for i in 120:
			var x := side * kit.rng.randf_range(3.7, 11.6)
			var z := kit.rng.randf_range(1.8, 17.5)
			if z > 14.6 and absf(x) < _half(maxf(z, 16.0)) + 0.5: continue
			if z < 3.4 and absf(x) < 8.4: continue
			var rise := _mound(x, z)
			if rise < 0.07 and kit.rng.randf() < 0.55: continue
			kit.tuft(Vector3(x, kit.ground(x, z) - 0.09 + rise, z), 11, kit.rng.randf_range(0.42, 0.72), 0.26, GRASS if kit.rng.randf() < 0.75 else Color("b9a968"))
	# Grass on the sand before the deck, seen through the cables.
	for i in 34:
		var x := kit.rng.randf_range(-10.0, 10.0)
		var z := kit.rng.randf_range(27.1, 30.0)
		kit.tuft(Vector3(x, kit.ground(x, z) - 0.03, z), 11, kit.rng.randf_range(0.35, 0.6), 0.26, GRASS)


static func _sand(kit: Kit, pts: Array) -> void:
	var b := kit._of("sand")
	var first := b.v.size()
	for p: Vector3 in pts:
		var h := 0.25
		var n := Vector3(_mound(p.x - h, p.z) - _mound(p.x + h, p.z), 2.0 * h, _mound(p.x, p.z - h) - _mound(p.x, p.z + h)).normalized()
		b.v.append(p)
		b.n.append(n)
		b.c.append(SAND.darkened(0.1 - 0.1 * clampf(_mound(p.x, p.z) * 3.0, 0.0, 1.0)))
		b.uv.append(Vector2(p.x, p.z))
	# The far side is the near side in a mirror.
	var turn: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0])
	b.i.append_array([first, first + 1, first + 2, first, first + 2, first + 3] if turn.y < 0.0 else [first, first + 2, first + 1, first, first + 3, first + 2])


## Split slats on two wires, from post to post.
static func _fence(kit: Kit, run: Array) -> void:
	for i in run.size():
		var p := Vector3(run[i][0], 0, run[i][1])
		p.y = kit.ground(p.x, p.z) + _mound(p.x, p.z)
		kit.pile(p + Vector3.UP * 1.12, 0.045, kit.vary(PILE, 0.12))
		if i == run.size() - 1: break
		var q := Vector3(run[i + 1][0], 0, run[i + 1][1])
		q.y = kit.ground(q.x, q.z) + _mound(q.x, q.z)
		for y: float in [0.34, 0.86]:
			kit.tube("metal", p + Vector3.UP * y, q + Vector3.UP * y, 0.007, 0.007, 3, Color("7a7468"))
		var n := int(p.distance_to(q) / 0.115)
		var way := atan2(p.z - q.z, q.x - p.x)
		for k in range(1, n):
			if kit.rng.randf() < 0.045: continue
			var at := p.lerp(q, float(k) / n)
			var low: float = kit.ground(at.x, at.z) - 0.12
			var tall: float = at.y + kit.rng.randf_range(0.92, 1.1) - low
			if kit.rng.randf() < 0.05: tall *= 0.66
			var face := Basis(Vector3.UP, way) * Basis(Vector3.BACK, kit.rng.randf_range(-0.05, 0.05))
			kit.box("timber", Transform3D(face, Vector3(at.x, low + tall * 0.5, at.z)), Vector3(0.042, tall, 0.012), kit.vary(FENCE, 0.18), 8)


# -- What stands on it --

## Slats over two shaped frames: the knees a little higher than the hips, and a back to lean on. It looks out to sea.
static func _bench(kit: Kit, at: Vector3) -> void:
	var line := [Vector2(0.33, 0.37), Vector2(0.27, 0.425), Vector2(0.18, 0.44), Vector2(0.08, 0.432), Vector2(-0.02, 0.418), Vector2(-0.12, 0.41), Vector2(-0.215, 0.43),
			Vector2(-0.275, 0.5), Vector2(-0.305, 0.59), Vector2(-0.33, 0.685), Vector2(-0.36, 0.78), Vector2(-0.4, 0.87)]
	for i in line.size():
		var p: Vector2 = line[i]
		var before: Vector2 = line[maxi(i - 1, 0)]
		var after: Vector2 = line[mini(i + 1, line.size() - 1)]
		var d := (after - before).normalized()
		var z := Vector3(0, d.y, d.x)
		kit.box("timber", Transform3D(Basis(Vector3.RIGHT, z.cross(Vector3.RIGHT), z), at + Vector3(0, p.y, p.x)), Vector3(1.86, 0.032, 0.088), kit.vary(Color("b08a66"), 0.1))
	for x: float in [-0.68, 0.68]:
		for pair in [[0, 2], [2, 5], [5, 6], [6, 8], [8, 11]]:
			var p: Vector2 = line[pair[0]]
			var q: Vector2 = line[pair[1]]
			# Below the seat, and behind the back.
			var d := (q - p).normalized()
			var off := Vector2(d.y, -d.x) * (1.0 if d.x < 0.0 else -1.0)
			off = Vector2(-absf(off.x), -absf(off.y)) * 0.05
			p += off - d * 0.02
			q += off + d * 0.02
			kit.bar("timber", at + Vector3(x, p.y, p.x), at + Vector3(x, q.y, q.x), 0.07, 0.07, DRIFT.darkened(0.12))
		kit.bar("timber", at + Vector3(x, 0, 0.26), at + Vector3(x, 0.39, 0.2), 0.07, 0.1, DRIFT.darkened(0.12))
		kit.bar("timber", at + Vector3(x, 0, -0.34), at + Vector3(x, 0.42, -0.2), 0.07, 0.1, DRIFT.darkened(0.12))
		kit.bar("timber", at + Vector3(x, 0.06, -0.32), at + Vector3(x, 0.06, 0.25), 0.06, 0.07, DRIFT.darkened(0.12))


static func _bollard(kit: Kit, x: float, z: float) -> void:
	var y := _high(z)
	var low: float = kit.foot(x, z, y)
	kit.box("timber", Transform3D(Basis(), Vector3(x, (low + y + 0.62) * 0.5, z)), Vector3(0.15, y + 0.62 - low, 0.15), DRIFT)
	kit.box("glow", Transform3D(Basis(), Vector3(x, y + 0.67, z)), Vector3(0.11, 0.1, 0.11), BULB)
	for dx: float in [-0.06, 0.06]:
		for dz: float in [-0.06, 0.06]: kit.box("metal", Transform3D(Basis(), Vector3(x + dx, y + 0.67, z + dz)), Vector3(0.018, 0.1, 0.018), Color("3a3d3e"))
	kit.box("timber", Transform3D(Basis(), Vector3(x, y + 0.745, z)), Vector3(0.2, 0.05, 0.2), DRIFT.darkened(0.1))
	# The little panel that fills it by day.
	kit.box("glass", Transform3D(Basis(), Vector3(x, y + 0.775, z)), Vector3(0.14, 0.012, 0.14), Color("1d2a45"))


static func _welcome(kit: Kit) -> void:
	var at := Vector3(5.0, 0, 0.9)
	for x: float in [-1.55, 1.55]:
		kit.pile(Vector3(at.x + x, 1.95, at.z), 0.115, kit.vary(DRIFT, 0.06))
		for i in 4: kit.ring("timber", Vector3(at.x + x, 1.72 + i * 0.045, at.z), Vector3.UP, 0.125, 0.024, Color("c9b48a"), 10, 4)
		kit.ball("paint", Vector3(at.x + x, 2.02, at.z), 0.11, CREAM)
	# Three thick boards, the middle one bowed a little further out.
	for i in 3:
		kit.box("paint", Transform3D(Basis(), at + Vector3(0, 1.02 + i * 0.3, 0)), Vector3(3.0 + (0.12 if i == 1 else 0.0), 0.285, 0.07), Color("2f6f78").darkened(0.05 * (i % 2)))
	kit.bar("timber", at + Vector3(-1.5, 0.84, 0), at + Vector3(1.5, 0.84, 0), 0.11, 0.07, DRIFT)
	kit.bar("timber", at + Vector3(-1.5, 1.8, 0), at + Vector3(1.5, 1.8, 0), 0.11, 0.07, DRIFT)
	# The sun going down over a wave, on a round board above.
	var sun := at + Vector3(0, 1.84, -0.02)
	for i in 14:
		var a := PI * i / 14.0
		var b := PI * (i + 1) / 14.0
		kit.tri("paint", sun + Vector3(0, 0, -0.03), sun + Vector3(cos(a), sin(a), 0) * 0.42 + Vector3(0, 0, -0.03), sun + Vector3(cos(b), sin(b), 0) * 0.42 + Vector3(0, 0, -0.03), Vector3.FORWARD, CORAL)
		kit.tri("paint", sun + Vector3(0, 0, 0.03), sun + Vector3(cos(a), sin(a), 0) * 0.42 + Vector3(0, 0, 0.03), sun + Vector3(cos(b), sin(b), 0) * 0.42 + Vector3(0, 0, 0.03), Vector3.BACK, CORAL)
		var out := Vector3(cos((a + b) * 0.5), sin((a + b) * 0.5), 0)
		kit.quad("paint", sun + Vector3(cos(a) * 0.42, sin(a) * 0.42, -0.03), sun + Vector3(cos(b) * 0.42, sin(b) * 0.42, -0.03), sun + Vector3(cos(b) * 0.42, sin(b) * 0.42, 0.03), sun + Vector3(cos(a) * 0.42, sin(a) * 0.42, 0.03), out, CREAM)
	for i in 3: kit.box("paint", Transform3D(Basis(), sun + Vector3(0, 0.08 + i * 0.1, -0.035)), Vector3(0.78 - i * 0.09, 0.022, 0.012), CREAM)


## Three longboards on their tails in a rack.
static func _boards(kit: Kit) -> void:
	var at := Vector3(-5.3, 0, 1.9)
	for x: float in [-1.2, 1.2]:
		kit.post(Vector3(at.x + x, 1.5, at.z + 0.2), 0.13, DRIFT)
		kit.post(Vector3(at.x + x, 0.32, at.z - 0.28), 0.13, DRIFT)
		var y: float = kit.ground(at.x + x, at.z)
		kit.bar("timber", Vector3(at.x + x, y + 0.14, at.z - 0.34), Vector3(at.x + x, y + 0.14, at.z + 0.26), 0.1, 0.12, DRIFT)
	for row in [[1.38, 0.2], [0.72, 0.2], [0.2, -0.3]]:
		kit.bar("timber", at + Vector3(-1.32, row[0], row[1]), at + Vector3(1.32, row[0], row[1]), 0.08, 0.1, DRIFT)
	for k in 4: kit.tube("timber", at + Vector3(-1.13 + k * 0.753, 1.38, 0.18), at + Vector3(-1.13 + k * 0.753, 1.42, -0.2), 0.022, 0.022, 6, Color("c9b48a"))
	for k in 3:
		var x := -0.76 + k * 0.76
		var low: float = kit.ground(at.x + x, at.z - 0.16) + 0.03
		_board(kit, Transform3D(Basis(Vector3.RIGHT, 0.085), Vector3(at.x + x, low, at.z - 0.14)), [2.85, 2.95, 2.7][k], [TEAL, CREAM, CORAL][k], [CREAM, Color("b23b34"), Color("f6d9a8")][k], k)


## Standing on its tail, deck to -Z.
static func _board(kit: Kit, at: Transform3D, long: float, tone: Color, stripe: Color, kind: int) -> void:
	# Half its width on the way up: a squared tail, hips in the middle, a full round nose.
	var shape := [[0.0, 0.125], [0.02, 0.165], [0.1, 0.212], [0.25, 0.258], [0.45, 0.285], [0.62, 0.283], [0.78, 0.25], [0.88, 0.205], [0.94, 0.158], [0.975, 0.108], [0.992, 0.06], [1.0, 0.0]]
	var outline := func(t: float) -> float:
		for i in range(1, shape.size()):
			if t <= shape[i][0]: return lerpf(shape[i - 1][1], shape[i][1], (t - shape[i - 1][0]) / (shape[i][0] - shape[i - 1][0]))
		return 0.0
	var rocker := func(t: float) -> float: return 0.16 * pow(maxf(0.0, t - 0.55) / 0.45, 2.0)
	var cuts := [0.0, 0.02, 0.1, 0.2, 0.32, 0.45, 0.62, 0.72, 0.78, 0.83, 0.88, 0.94, 0.975, 0.992, 1.0]
	for i in cuts.size() - 1:
		var t0: float = cuts[i]
		var t1: float = cuts[i + 1]
		var w0: float = outline.call(t0)
		var w1: float = outline.call(t1)
		# Across the board: rail, crown, stringer, crown, rail.
		for side: float in [-1.0, 1.0]:
			for face: float in [-1.0, 1.0]:
				for cut in [[0.0, 0.62], [0.62, 1.0]]:
					var pts := []
					for c in [[cut[0], t0, w0], [cut[1], t0, w0], [cut[1], t1, w1], [cut[0], t1, w1]]:
						var thick: float = 0.036 * sqrt(maxf(0.0, 1.0 - c[0] * c[0])) * minf(1.0, c[2] * 7.0)
						pts.append(at * Vector3(side * c[0] * c[2], c[1] * long, face * thick - rocker.call(c[1])))
					var nn := at.basis * Vector3(side * (0.15 if cut[0] == 0.0 else 0.75), 0, face)
					var c := tone
					if t0 > 0.71 and t1 < 0.84: c = stripe
					elif kind == 0 and cut[0] > 0.0: c = tone.darkened(0.14)
					elif kind == 2 and t0 < 0.2: c = stripe
					kit.quad("gloss", pts[0], pts[1], pts[2], pts[3], nn, kit.vary(c, 0.015))
	var mark := func(x: float, wide: float, from: float, to: float, c: Color):
		for i in 10:
			var t0 := lerpf(from, to, i / 10.0)
			var t1 := lerpf(from, to, (i + 1) / 10.0)
			var p := func(dx: float, t: float) -> Vector3: return at * Vector3(x + dx, t * long, -0.0385 - rocker.call(t))
			kit.quad("gloss", p.call(-wide, t0), p.call(wide, t0), p.call(wide, t1), p.call(-wide, t1), at.basis * Vector3.FORWARD, c)
	mark.call(0.0, 0.006, 0.04, 0.95, Color("8a6444"))
	if kind == 1:
		mark.call(0.075, 0.028, 0.06, 0.71, stripe)
		mark.call(0.135, 0.01, 0.08, 0.71, Color("27486b"))


static func _shower(kit: Kit) -> void:
	var at := Vector3(-7.5, 0, 1.9)
	var y: float = kit.ground(at.x, at.z)
	for i in 6: kit.box("timber", Transform3D(Basis(), Vector3(at.x - 0.4 + i * 0.16, y + 0.1, at.z - 0.1)), Vector3(0.145, 0.05, 1.0), kit.vary(CEDAR, 0.1))
	for x: float in [-0.38, 0.38]: kit.post(Vector3(at.x + x, y + 0.08, at.z - 0.1), 0.1, PILE)
	kit.post(Vector3(at.x, 2.1, at.z + 0.32), 0.17, Color("a9825f"))
	kit.box("timber", Transform3D(Basis(), Vector3(at.x, 2.12, at.z + 0.32)), Vector3(0.23, 0.05, 0.23), DRIFT)
	kit.tube("metal", Vector3(at.x, 0.5, at.z + 0.22), Vector3(at.x, 1.95, at.z + 0.22), 0.016, 0.016, 6, STEEL)
	kit.tube("metal", Vector3(at.x, 1.95, at.z + 0.22), Vector3(at.x, 2.0, at.z - 0.1), 0.016, 0.016, 6, STEEL)
	kit.tube("metal", Vector3(at.x, 2.0, at.z - 0.1), Vector3(at.x, 1.93, at.z - 0.12), 0.03, 0.095, 10, STEEL)
	kit.ring("metal", Vector3(at.x, 1.0, at.z + 0.2), Vector3.FORWARD, 0.045, 0.011, Color("a3402c"), 10, 4)
	# A tap for sandy feet, and somebody's towel.
	kit.tube("metal", Vector3(at.x, 0.42, at.z + 0.24), Vector3(at.x, 0.4, at.z + 0.08), 0.014, 0.014, 6, STEEL)
	for i in 4: kit.quad("canvas", Vector3(at.x + 0.1, 1.55 - i * 0.2, at.z + 0.2), Vector3(at.x + 0.1, 1.55 - i * 0.2, at.z + 0.46), Vector3(at.x + 0.1, 1.35 - i * 0.2, at.z + 0.46), Vector3(at.x + 0.1, 1.35 - i * 0.2, at.z + 0.2), Vector3.RIGHT, CREAM if i % 2 else CORAL)


static func _viewer(kit: Kit, at: Vector3) -> void:
	kit.lathe("metal", at, [[0.19, 0.0], [0.19, 0.04], [0.06, 0.1], [0.05, 1.02], [0.09, 1.08]], 9, Color("46606a"))
	kit.box("metal", Transform3D(Basis(Vector3.RIGHT, 0.06), at + Vector3.UP * 1.24), Vector3(0.3, 0.26, 0.34), STEEL.darkened(0.15))
	for x: float in [-0.08, 0.08]: kit.tube("metal", at + Vector3(x, 1.28, -0.24), at + Vector3(x, 1.25, 0.3), 0.04, 0.065, 8, Color("2b2e31"))

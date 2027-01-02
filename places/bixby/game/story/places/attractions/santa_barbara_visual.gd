extends RefCounted
## Stearns Wharf promenade and its seaside café, built from the metres in santa_barbara.json.
## Attraction frame: +X along the road, +Y up, +Z away from it; whoever stands on the road looking out has +X on their left.
## `Kit` below merges everything of one material into one mesh. pismo_visual.gd builds with it too, so a third
## timber place should move it to a file of its own.

const DECK := 0.45
const WHITE := Color("f2efe6")
const NAVY := Color("1f3554")
const CREAM := Color("efe4cb")
const STUCCO := Color("eadcc0")
const PLANK := Color("b3a68f")
const CREOSOTE := Color("4a3c30")
const OILED := Color("8a6444")
const CLAY := Color("b4623f")
const IRON := Color("2b2e31")
const ROPE := Color("c2a878")
const BULB := Color("ffc477")


static func build(root: Node3D, cfg: Dictionary, ground_y: Callable) -> Array:
	var kit := Kit.new(3801, ground_y)
	_wharf(kit)
	_rails(kit)
	_gate(kit)
	_pavilion(kit)
	_tables(kit, cfg)
	_lanterns(kit)
	_details(kit)
	_green(kit)
	var mats := kit.commit(root)
	var words: Dictionary = cfg.get("signs", {})
	var gate := str(words.get("gate", ""))
	Kit.letters(root, "GateOut", gate, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 3.88, 2.0)), 7.1, WHITE)
	Kit.letters(root, "GateBack", gate, Transform3D(Basis(), Vector3(0, 3.88, 2.24)), 7.1, WHITE)
	Kit.letters(root, "Menu", str(words.get("menu", "")), Transform3D(Basis(Vector3.UP, PI), Vector3(-2.93, 1.98, 7.915)), 1.0, CREAM, 0.0)
	return mats


# -- The wharf itself --

static func _wharf(kit: Kit) -> void:
	# Something dark below the gaps between the planks.
	kit.box("timber", Transform3D(Basis(), Vector3(0, DECK - 0.07, 15)), Vector3(23.9, 0.03, 25.9), Color("54483a"))
	var z := 2.0
	var row := 0
	while z < 27.99:
		var joints: Array = [[-12.05, -4.2, 3.9, 12.05], [-12.05, -8.1, -0.3, 7.8, 12.05], [-12.05, -6.0, 1.8, 12.05]][row % 3]
		for i in joints.size() - 1:
			kit.plank(z, z + 0.24, joints[i], joints[i + 1] - 0.01, DECK, DECK, kit.vary(PLANK, 0.08))
		z += 0.25
		row += 1
	# The gangway from the edge of the asphalt.
	z = -0.6
	while z < 1.99:
		var to := minf(z + 0.25, 2.0)
		kit.plank(z, to - 0.01, -4.0, 4.0, _ramp(z), _ramp(to - 0.01), kit.vary(PLANK.darkened(0.06), 0.1))
		z = to
	for x: float in [-4.0, 4.0]:
		kit.bar("timber", Vector3(x, _ramp(-0.6) - 0.1, -0.6), Vector3(x, DECK - 0.1, 2.0), 0.12, 0.24, kit.vary(CREOSOTE, 0.1))
		for at: float in [0.1, 1.3]:
			kit.pile(Vector3(x, _ramp(at) - 0.04, at), 0.11, CREOSOTE)
	# The stringers round the edge and the piles below them.
	var ring := [[Vector2(-12, 2), Vector2(12, 2)], [Vector2(12, 2), Vector2(12, 28)], [Vector2(12, 28), Vector2(-12, 28)], [Vector2(-12, 28), Vector2(-12, 2)]]
	for side: Array in ring:
		var a: Vector2 = side[0]
		var b: Vector2 = side[1]
		kit.bar("timber", Vector3(a.x, DECK - 0.2, a.y), Vector3(b.x, DECK - 0.2, b.y), 0.16, 0.3, CREOSOTE.lightened(0.06))
		var bays := roundi(a.distance_to(b) / 3.6)
		for i in bays:
			var p := a.lerp(b, float(i) / bays)
			var q := a.lerp(b, float(i + 1) / bays)
			kit.pile(Vector3(p.x, DECK - 0.06, p.y), 0.19, kit.vary(CREOSOTE, 0.14))
			var low_p: float = kit.ground(p.x, p.y)
			var low_q: float = kit.ground(q.x, q.y)
			# Braces where there is some air below the deck to see them in.
			if DECK - maxf(low_p, low_q) < 0.38: continue
			var out := Vector2(b.y - a.y, a.x - b.x).normalized() * 0.2
			for turn in [[p, q, low_q], [q, p, low_p]]:
				var from: Vector2 = turn[0] + out
				var to_: Vector2 = turn[1] + out
				kit.bar("timber", Vector3(from.x, DECK - 0.3, from.y), Vector3(to_.x, turn[2] - 0.25, to_.y), 0.06, 0.16, kit.vary(CREOSOTE, 0.1))


static func _ramp(z: float) -> float:
	return DECK * clampf((z + 0.6) / 2.6, 0.0, 1.0) + 0.012


static func _rails(kit: Kit) -> void:
	for run in [[-12, 2, -4.5, 2], [4.5, 2, 12, 2], [12, 2, 12, 28], [12, 28, -12, 28], [-12, 28, -12, 2]]:
		var a := Vector3(run[0], DECK, run[1])
		var b := Vector3(run[2], DECK, run[3])
		var long := a.distance_to(b)
		var way := (b - a) / long
		kit.bar("paint", a + Vector3.UP * 1.06, b + Vector3.UP * 1.06, 0.17, 0.05, WHITE)
		kit.bar("paint", a + Vector3.UP * 0.99, b + Vector3.UP * 0.99, 0.08, 0.09, WHITE.darkened(0.05))
		kit.bar("paint", a + Vector3.UP * 0.16, b + Vector3.UP * 0.16, 0.07, 0.08, WHITE.darkened(0.08))
		var bays := ceili(long / 2.2)
		for i in bays + 1:
			var p := a + way * long * i / bays
			kit.box("paint", Transform3D(Basis(), p + Vector3.UP * 0.58), Vector3(0.13, 1.16, 0.13), WHITE, 8)
			kit.lathe("paint", p + Vector3.UP * 1.14, [[0.095, 0.0], [0.095, 0.03], [0.045, 0.05], [0.075, 0.1], [0.06, 0.15], [0.0, 0.175]], 7, WHITE)
		var n := int(long / 0.2)
		var face := Basis(Vector3.UP, atan2(-way.z, way.x))
		for i in range(1, n):
			kit.box("paint", Transform3D(face, a + way * long * i / n + Vector3.UP * 0.575), Vector3(0.042, 0.75, 0.042), WHITE.darkened(0.03), 12)


static func _gate(kit: Kit) -> void:
	for x: float in [-4.25, 4.25]:
		var foot: float = kit.foot(x, 2.12, DECK)
		kit.box("paint", Transform3D(Basis(), Vector3(x, (foot + 4.55) * 0.5, 2.12)), Vector3(0.3, 4.55 - foot, 0.3), WHITE)
		kit.box("paint", Transform3D(Basis(), Vector3(x, DECK + 0.3, 2.12)), Vector3(0.42, 0.6, 0.42), NAVY)
		kit.box("paint", Transform3D(Basis(), Vector3(x, 4.58, 2.12)), Vector3(0.46, 0.08, 0.46), NAVY)
		kit.lathe("paint", Vector3(x, 4.62, 2.12), [[0.1, 0.0], [0.17, 0.12], [0.17, 0.2], [0.1, 0.31], [0.0, 0.35]], 10, WHITE)
		# Knees below the board.
		kit.bar("paint", Vector3(x, 2.75, 2.12), Vector3(x - signf(x) * 0.75, 3.5, 2.12), 0.12, 0.12, WHITE)
	# A navy board between white mouldings, and the bow above it.
	kit.box("paint", Transform3D(Basis(), Vector3(0, 3.95, 2.12)), Vector3(8.2, 0.74, 0.14), NAVY)
	for y: float in [3.55, 4.35]:
		kit.box("paint", Transform3D(Basis(), Vector3(0, y, 2.12)), Vector3(8.2, 0.09, 0.24), WHITE)
	var bow := func(t: float) -> Vector3: return Vector3(lerpf(-4.1, 4.1, t), 4.42 + 0.92 * (1.0 - pow(2.0 * t - 1.0, 2.0)), 2.12)
	for i in 16:
		var a: Vector3 = bow.call(i / 16.0)
		var b: Vector3 = bow.call((i + 1) / 16.0)
		kit.bar("paint", a, b + (b - a) * 0.04, 0.2, 0.13, WHITE)
	for x: float in [-2.2, 2.2]:
		kit.tube("metal", Vector3(x, 3.5, 2.12), Vector3(x, 3.36, 2.12), 0.012, 0.012, 4, IRON)
		_lantern(kit, Vector3(x, 3.14, 2.12), 0.9)
	# Rays between the board and its bow.
	for i in range(-5, 6):
		var t := 0.5 + i * 0.083
		kit.bar("paint", Vector3(i * 0.42, 4.38, 2.12), bow.call(t), 0.055, 0.055, NAVY if i % 2 else WHITE)


# -- The café: x -9 to -2, z 8 to 16 --

static func _pavilion(kit: Kit) -> void:
	var top := DECK + 3.5
	var front := Transform3D(Basis(Vector3.UP, PI), Vector3(-5.5, 0, 8))
	# Its floor stands on piles of its own, hidden or not.
	for x: float in [-9.0, -5.5, -2.0]:
		for z: float in [8.0, 12.0, 16.0]: kit.pile(Vector3(x, DECK, z), 0.16, CREOSOTE)
	kit.arch_wall("masonry", front, Vector4(-3.5, DECK, 3.5, top), Vector4(0, 1.35, DECK + 1.02, DECK + 1.55), 0.32, STUCCO)
	for z: float in [10.0, 14.0]:
		_window(kit, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-2, 0, z)), top)
		_window(kit, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-9, 0, z)), top)
	_window(kit, Transform3D(Basis(), Vector3(-7.25, 0, 16)), top, 1.75)
	# A navy door at the back.
	var back := Transform3D(Basis(), Vector3(-3.75, 0, 16))
	kit.arch_wall("masonry", back, Vector4(-1.75, DECK, 1.75, top), Vector4(0, 0.52, DECK + 0.02, DECK + 1.75), 0.2, STUCCO)
	kit.box("paint", back * Transform3D(Basis(), Vector3(0, DECK + 1.15, -0.2)), Vector3(1.1, 2.3, 0.06), NAVY)
	# A dado of clay below the stucco, and white and blue tiles under the counter.
	for side in [[-5.5, 7.985, 7.06, 0.05], [-5.5, 16.015, 7.06, 0.05], [-1.985, 12.0, 0.05, 8.06], [-9.015, 12.0, 0.05, 8.06]]:
		if side[1] > 16.0:
			kit.box("masonry", Transform3D(Basis(), Vector3(-7.3, DECK + 0.16, side[1])), Vector3(3.4, 0.32, side[3]), CLAY.darkened(0.15))
		else:
			kit.box("masonry", Transform3D(Basis(), Vector3(side[0], DECK + 0.16, side[1])), Vector3(side[2], 0.32, side[3]), CLAY.darkened(0.15))
	for i in 15:
		for j in 3:
			var tone: Color = [WHITE, Color("2f6390"), Color("d9a441")][(i + j * 2) % 3] if (i + j) % 2 else NAVY.lightened(0.12)
			kit.box("paint", Transform3D(Basis(), Vector3(-6.9 + i * 0.2, DECK + 0.44 + j * 0.2, 7.99)), Vector3(0.188, 0.188, 0.03), tone)
	_bar(kit)
	# The counter, and what holds it.
	kit.box("timber", Transform3D(Basis(), Vector3(-5.5, DECK + 1.05, 7.86)), Vector3(3.2, 0.07, 0.62), OILED)
	kit.box("timber", Transform3D(Basis(), Vector3(-5.5, DECK + 0.985, 7.6)), Vector3(3.2, 0.06, 0.06), OILED.darkened(0.2))
	for x: float in [-6.85, -5.5, -4.15]:
		kit.bar("timber", Vector3(x, DECK + 0.62, 7.95), Vector3(x, DECK + 1.0, 7.64), 0.07, 0.07, OILED.darkened(0.15))
	# The awning: eleven stripes and their scalloped edge.
	for i in 11:
		var x0 := -7.25 + i * 3.5 / 11.0
		var x1 := x0 + 3.5 / 11.0
		var tone := NAVY if i % 2 == 0 else CREAM
		kit.quad("canvas", Vector3(x0, 3.62, 7.96), Vector3(x1, 3.62, 7.96), Vector3(x1, 3.02, 6.72), Vector3(x0, 3.02, 6.72), Vector3(0, 0.9, -0.43), tone)
		var mid := (x0 + x1) * 0.5
		kit.quad("canvas", Vector3(x0, 3.02, 6.72), Vector3(x1, 3.02, 6.72), Vector3(x1, 2.86, 6.71), Vector3(x0, 2.86, 6.71), Vector3.FORWARD, tone)
		kit.quad("canvas", Vector3(x0, 2.86, 6.71), Vector3(x1, 2.86, 6.71), Vector3(mid + 0.07, 2.77, 6.71), Vector3(mid - 0.07, 2.77, 6.71), Vector3.FORWARD, tone)
	for x: float in [-7.25, -3.75]:
		kit.tri("canvas", Vector3(x, 3.62, 7.96), Vector3(x, 3.02, 6.72), Vector3(x, 3.02, 7.96), Vector3(signf(x + 5.5), 0, 0), NAVY)
		kit.tube("metal", Vector3(x, 2.7, 7.97), Vector3(x, 3.03, 6.74), 0.018, 0.018, 5, IRON)
	# The blackboard beside it.
	kit.box("timber", Transform3D(Basis(), Vector3(-2.93, 1.98, 7.96)), Vector3(1.24, 1.62, 0.05), OILED)
	kit.box("timber", Transform3D(Basis(), Vector3(-2.93, 1.98, 7.935)), Vector3(1.12, 1.5, 0.03), Color("232a28"))
	# Lanterns on the wall to either side.
	for x: float in [-7.75, -3.82]:
		kit.bar("metal", Vector3(x, 2.72, 7.98), Vector3(x, 2.72, 7.8), 0.04, 0.04, IRON)
		_lantern(kit, Vector3(x, 2.38, 7.8), 0.8)
	_roof(kit, top)


static func _window(kit: Kit, at: Transform3D, top: float, half := 2.0) -> void:
	kit.arch_wall("masonry", at, Vector4(-half, DECK, half, top), Vector4(0, 0.58, DECK + 1.0, DECK + 1.95), 0.2, STUCCO)
	kit.box("glass", at * Transform3D(Basis(), Vector3(0, DECK + 1.8, -0.2)), Vector3(1.2, 1.64, 0.02), Color("33454d"))
	kit.box("paint", at * Transform3D(Basis(), Vector3(0, DECK + 1.75, -0.17)), Vector3(0.05, 1.6, 0.04), WHITE)
	for y: float in [1.45, 1.95]: kit.box("paint", at * Transform3D(Basis(), Vector3(0, DECK + y, -0.17)), Vector3(1.16, 0.045, 0.04), WHITE)
	kit.box("masonry", at * Transform3D(Basis(), Vector3(0, DECK + 0.97, 0.05)), Vector3(1.4, 0.07, 0.18), CLAY)
	for x: float in [-0.88, 0.88]:
		kit.box("paint", at * Transform3D(Basis(), Vector3(x, DECK + 1.5, 0.03)), Vector3(0.5, 1.02, 0.05), NAVY)
		for i in 7: kit.box("paint", at * Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(x, DECK + 1.09 + i * 0.137, 0.062)), Vector3(0.4, 0.085, 0.012), NAVY.lightened(0.1))


## What can be seen through the serving window: back wall, shelves, and the machine with its steam wands.
static func _bar(kit: Kit) -> void:
	kit.box("masonry", Transform3D(Basis(), Vector3(-5.5, DECK + 1.7, 10.45)), Vector3(4.6, 3.3, 0.1), Color("c9a877"))
	for x: float in [-7.75, -3.25]: kit.box("masonry", Transform3D(Basis(), Vector3(x, DECK + 1.7, 9.4)), Vector3(0.1, 3.3, 2.2), Color("b8946a"))
	kit.box("masonry", Transform3D(Basis(), Vector3(-5.5, DECK + 0.02, 9.4)), Vector3(4.6, 0.04, 2.3), Color("6a4a36"))
	kit.box("masonry", Transform3D(Basis(), Vector3(-5.5, DECK + 3.3, 9.4)), Vector3(4.6, 0.05, 2.3), Color("a88a66"))
	kit.box("timber", Transform3D(Basis(), Vector3(-5.5, DECK + 0.5, 9.95)), Vector3(4.3, 1.0, 0.7), OILED.darkened(0.25))
	for y: float in [1.72, 2.14]:
		kit.box("timber", Transform3D(Basis(), Vector3(-5.5, DECK + y, 10.28)), Vector3(3.4, 0.04, 0.26), OILED)
		for i in 15:
			var tone: Color = [WHITE, Color("7a4a2c"), Color("39624f"), Color("c98d3a"), NAVY][kit.rng.randi() % 5]
			var tall := kit.rng.randf_range(0.11, 0.27)
			kit.tube("paint", Vector3(-7.05 + i * 0.22, DECK + y + 0.02, 10.27), Vector3(-7.05 + i * 0.22, DECK + y + 0.02 + tall, 10.27), 0.05, 0.035, 6, tone)
	var steel := Color("b9bec0")
	kit.box("metal", Transform3D(Basis(), Vector3(-5.1, DECK + 1.26, 9.9)), Vector3(0.95, 0.34, 0.46), steel)
	kit.box("metal", Transform3D(Basis(), Vector3(-5.1, DECK + 1.06, 9.86)), Vector3(1.0, 0.07, 0.54), IRON)
	kit.box("metal", Transform3D(Basis(), Vector3(-5.1, DECK + 1.46, 9.9)), Vector3(1.0, 0.06, 0.5), Color("a3402c"))
	for x: float in [-5.35, -4.85]:
		kit.tube("metal", Vector3(x, DECK + 1.3, 9.6), Vector3(x, DECK + 1.18, 9.6), 0.045, 0.045, 7, steel)
		kit.bar("timber", Vector3(x, DECK + 1.2, 9.6), Vector3(x, DECK + 1.18, 9.42), 0.03, 0.03, IRON)
	kit.tube("metal", Vector3(-6.3, DECK + 1.02, 9.9), Vector3(-6.3, DECK + 1.4, 9.9), 0.1, 0.07, 8, IRON)
	kit.tube("glass", Vector3(-6.3, DECK + 1.4, 9.9), Vector3(-6.3, DECK + 1.62, 9.9), 0.06, 0.11, 8, Color("5b3d26"))
	for x: float in [-6.3, -5.5, -4.7]:
		kit.tube("metal", Vector3(x, DECK + 3.3, 8.9), Vector3(x, DECK + 2.42, 8.9), 0.008, 0.008, 4, IRON)
		kit.tube("metal", Vector3(x, DECK + 2.44, 8.9), Vector3(x, DECK + 2.3, 8.9), 0.03, 0.13, 8, IRON)
		kit.ball("glow", Vector3(x, DECK + 2.27, 8.9), 0.06, BULB)


## A low hipped roof of barrel tiles on the tails of its rafters.
static func _roof(kit: Kit, top: float) -> void:
	var mid := Vector3(-5.5, 0, 12)
	var wide := 4.05
	var long := 4.55
	var eave := top - 0.06
	var rise := 1.72
	var ridge := long - wide
	# Each slope: its outward way, its way along the eave, half the eave, and how far from the middle the eave lies.
	for slope in [[Vector3.LEFT, Vector3.BACK, long, wide], [Vector3.RIGHT, Vector3.FORWARD, long, wide], [Vector3.FORWARD, Vector3.LEFT, wide, long], [Vector3.BACK, Vector3.RIGHT, wide, long]]:
		var out: Vector3 = slope[0]
		var along: Vector3 = slope[1]
		var half: float = slope[2]
		var edge: float = slope[3]
		var up := (Vector3.UP * wide + out * rise).normalized()
		var at := func(s: float, t: float) -> Vector3: return mid + along * s + out * (edge - t * wide) + Vector3.UP * (eave + t * rise)
		var peak := half - wide
		kit.quad("masonry", at.call(-half, 0.0), at.call(half, 0.0), at.call(peak, 1.0), at.call(-peak, 1.0), up, CLAY.darkened(0.42))
		kit.quad("timber", at.call(-half, 0.0) - Vector3.UP * 0.05, at.call(half, 0.0) - Vector3.UP * 0.05, at.call(peak, 1.0) - Vector3.UP * 0.05, at.call(-peak, 1.0) - Vector3.UP * 0.05, -up, OILED.darkened(0.3))
		var count := int(half * 2.0 / 0.27)
		for i in count:
			var s := (i + 0.5) / count * half * 2.0 - half
			var reach := clampf((half - absf(s)) / wide, 0.0, 1.0)
			var rows := maxi(1, roundi(reach * 8.0))
			for j in rows:
				var t0 := reach * j / rows - (0.012 if j == 0 else 0.008)
				var t1 := reach * (j + 1) / rows
				_tile(kit, at.call(s, t0) + up * 0.03, at.call(s, t1) + up * 0.005, along, up, kit.vary(CLAY, 0.2))
		var tails := int(half * 2.0 / 0.62)
		for i in tails + 1:
			var s := lerpf(-half + 0.2, half - 0.2, float(i) / tails)
			kit.bar("timber", at.call(s, 0.015) - up * 0.11, at.call(s, 0.15) - up * 0.11, 0.09, 0.11, OILED.darkened(0.2))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var corner := mid + Vector3(x * wide, eave, z * long)
			var peak := mid + Vector3(0, eave + rise, z * ridge)
			for i in 9: kit.tube("masonry", corner.lerp(peak, i / 9.0) + Vector3.UP * 0.05, corner.lerp(peak, (i + 1) / 9.0) + Vector3.UP * 0.03, 0.11, 0.09, 6, kit.vary(CLAY, 0.14))
	kit.tube("masonry", mid + Vector3(0, eave + rise + 0.05, -ridge), mid + Vector3(0, eave + rise + 0.05, ridge), 0.12, 0.12, 6, CLAY)
	# A chimney pot in the manner of the town.
	var stack := mid + Vector3(-1.5, eave + 1.3, 1.6)
	kit.box("masonry", Transform3D(Basis(), stack), Vector3(0.62, 1.5, 0.62), STUCCO)
	kit.box("masonry", Transform3D(Basis(), stack + Vector3.UP * 0.78), Vector3(0.78, 0.08, 0.78), CLAY)
	for x: float in [-0.24, 0.24]:
		for z: float in [-0.24, 0.24]: kit.box("masonry", Transform3D(Basis(), stack + Vector3(x, 0.94, z)), Vector3(0.13, 0.26, 0.13), STUCCO)
	kit.lathe("masonry", stack + Vector3.UP * 1.07, [[0.5, 0.0], [0.44, 0.05], [0.0, 0.26]], 4, CLAY)


# Half a barrel of clay with its mouth open to the eave.
static func _tile(kit: Kit, a: Vector3, b: Vector3, along: Vector3, up: Vector3, tone: Color) -> void:
	var last := 0.0
	for k in range(1, 5):
		var next := PI * k / 4.0
		var p := along * cos(last) * 0.115 + up * sin(last) * 0.085
		var q := along * cos(next) * 0.115 + up * sin(next) * 0.085
		var n := (along * cos((last + next) * 0.5) + up * sin((last + next) * 0.5)).normalized()
		kit.quad("masonry", a + p, a + q, b + q * 0.9, b + p * 0.9, n, tone if k in [2, 3] else tone.darkened(0.12))
		last = next


# -- On the deck --

static func _tables(kit: Kit, cfg: Dictionary) -> void:
	for spot: Array in cfg.get("tables", []):
		var at := Vector3(spot[0], DECK, spot[1])
		for i in 5:
			kit.box("timber", Transform3D(Basis(), at + Vector3(0, 0.74, -0.34 + i * 0.17)), Vector3(2.0, 0.045, 0.158), kit.vary(PLANK.lerp(OILED, 0.4), 0.1))
		for z: float in [-0.78, 0.78]:
			for i in 2: kit.box("timber", Transform3D(Basis(), at + Vector3(0, 0.428, z - 0.085 + i * 0.17)), Vector3(2.0, 0.045, 0.158), kit.vary(PLANK.lerp(OILED, 0.3), 0.1))
		for x: float in [-0.72, 0.72]:
			for side: float in [-1.0, 1.0]:
				kit.bar("timber", at + Vector3(x, 0.0, side * 0.7), at + Vector3(x, 0.72, side * 0.24), 0.05, 0.1, OILED)
			kit.bar("timber", at + Vector3(x + 0.05, 0.37, -0.86), at + Vector3(x + 0.05, 0.37, 0.86), 0.05, 0.09, OILED)
			kit.bar("timber", at + Vector3(x + 0.05, 0.69, -0.4), at + Vector3(x + 0.05, 0.69, 0.4), 0.05, 0.07, OILED)
		# The umbrella through its middle, in eight panels.
		kit.tube("paint", at, at + Vector3.UP * 2.82, 0.026, 0.026, 7, WHITE)
		kit.tube("metal", at, at + Vector3.UP * 0.12, 0.24, 0.2, 10, IRON)
		kit.ball("paint", at + Vector3.UP * 2.85, 0.05, NAVY)
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			var b := TAU * (i + 1.5) / 8.0
			var p := Vector3(cos(a), 0, sin(a))
			var q := Vector3(cos(b), 0, sin(b))
			var n := ((p + q) * 0.28 + Vector3.UP).normalized()
			var tone := NAVY if i % 2 else CREAM
			var apex := at + Vector3.UP * 2.8
			kit.tri("canvas", apex, at + p * 0.85 + Vector3.UP * 2.56, at + q * 0.85 + Vector3.UP * 2.56, n, tone)
			kit.quad("canvas", at + p * 0.85 + Vector3.UP * 2.56, at + q * 0.85 + Vector3.UP * 2.56, at + q * 1.55 + Vector3.UP * 2.26, at + p * 1.55 + Vector3.UP * 2.26, n, tone)
			kit.quad("canvas", at + p * 1.55 + Vector3.UP * 2.26, at + q * 1.55 + Vector3.UP * 2.26, at + q * 1.56 + Vector3.UP * 2.1, at + p * 1.56 + Vector3.UP * 2.1, (p + q).normalized(), tone.darkened(0.06))
			kit.tube("timber", at + Vector3.UP * 2.2, at + p * 1.5 + Vector3.UP * 2.25, 0.01, 0.01, 4, OILED)
		# Napkins, sauce, and a small lantern.
		kit.box("metal", Transform3D(Basis(Vector3.UP, 0.3), at + Vector3(-0.3, 0.82, 0.05)), Vector3(0.11, 0.12, 0.09), Color("b9bec0"))
		for i in 2: kit.tube("paint", at + Vector3(-0.5 - i * 0.08, 0.76, 0.08), at + Vector3(-0.5 - i * 0.08, 0.93, 0.08), 0.028, 0.014, 6, [Color("a63a26"), Color("d8a53c")][i])
		kit.ball("glow", at + Vector3(0.25, 0.81, 0.16), 0.04, BULB)


static func _lantern(kit: Kit, at: Vector3, size := 1.0) -> void:
	kit.lathe("glow", at - Vector3.UP * 0.13 * size, [[0.07 * size, 0.0], [0.115 * size, 0.26 * size]], 6, BULB)
	kit.lathe("metal", at + Vector3.UP * 0.13 * size, [[0.15 * size, 0.0], [0.15 * size, 0.02 * size], [0.05 * size, 0.12 * size], [0.02 * size, 0.2 * size], [0.0, 0.21 * size]], 6, IRON)
	kit.lathe("metal", at - Vector3.UP * 0.18 * size, [[0.0, 0.0], [0.09 * size, 0.02 * size], [0.09 * size, 0.05 * size]], 6, IRON)
	for i in 6:
		var way := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0))
		kit.tube("metal", at + way * 0.075 * size - Vector3.UP * 0.13 * size, at + way * 0.122 * size + Vector3.UP * 0.13 * size, 0.008 * size, 0.008 * size, 3, IRON)


static func _lanterns(kit: Kit) -> void:
	for row in [[11.6, 9.0, -1], [11.6, 27.6, -1], [-11.6, 27.6, 1], [-11.6, 6.5, 1]]:
		var at := Vector3(row[0], DECK, row[1])
		kit.lathe("paint", at, [[0.17, 0.0], [0.17, 0.3], [0.1, 0.42], [0.075, 0.6], [0.06, 3.5], [0.1, 3.52], [0.1, 3.58], [0.0, 3.66]], 8, WHITE)
		kit.bar("metal", at + Vector3.UP * 3.38, at + Vector3(row[2] * 0.6, 3.38, 0), 0.045, 0.045, IRON)
		kit.bar("metal", at + Vector3.UP * 3.0, at + Vector3(row[2] * 0.42, 3.36, 0), 0.03, 0.03, IRON)
		_lantern(kit, at + Vector3(row[2] * 0.55, 3.02, 0))
	# Bulbs on a wire from the eaves to the lantern posts.
	for wire in [[Vector3(-1.5, 3.8, 9.0), Vector3(11.55, 3.85, 9.0)], [Vector3(-1.5, 3.8, 16.0), Vector3(11.55, 3.85, 27.5)], [Vector3(-9.3, 3.8, 16.5), Vector3(-11.55, 3.85, 27.5)], [Vector3(-11.55, 3.85, 27.6), Vector3(11.55, 3.85, 27.6)]]:
		var a: Vector3 = wire[0]
		var b: Vector3 = wire[1]
		var n := int(a.distance_to(b) / 0.9)
		var last := a
		for i in range(1, n + 1):
			var t := float(i) / n
			var p := a.lerp(b, t) - Vector3.UP * 0.65 * 4.0 * t * (1.0 - t)
			kit.tube("metal", last, p, 0.007, 0.007, 3, IRON)
			if i < n: kit.ball("glow", p - Vector3.UP * 0.06, 0.042, BULB)
			last = p


static func _details(kit: Kit) -> void:
	# Bollards: pile heads through the deck with manila round them.
	for row in [[-5.1, 2.75], [4.85, 5.3], [-7.0, 27.1], [0.0, 27.1], [7.0, 27.1]]:
		var at := Vector3(row[0], DECK, row[1])
		kit.pile(at + Vector3.UP * 0.82, 0.17, CREOSOTE.lightened(0.14))
		kit.lathe("metal", at + Vector3.UP * 0.8, [[0.19, 0.0], [0.19, 0.05], [0.0, 0.1]], 9, IRON)
		for i in 5: kit.ring("timber", at + Vector3.UP * (0.36 + i * 0.05), Vector3.UP, 0.19, 0.027, ROPE, 10, 4)
		for i in 3: kit.ring("timber", at + Vector3(0.42, 0.03 + i * 0.05, -0.1), Vector3.UP, 0.25 - i * 0.03, 0.027, ROPE, 12, 4)
	# Cleats along the far edge.
	for x: float in [-10.0, -3.5, 3.5, 10.0]:
		var at := Vector3(x, DECK, 27.45)
		kit.box("metal", Transform3D(Basis(), at + Vector3.UP * 0.02), Vector3(0.34, 0.04, 0.14), IRON)
		for dx: float in [-0.07, 0.07]: kit.tube("metal", at + Vector3(dx, 0.03, 0), at + Vector3(dx, 0.13, 0), 0.03, 0.025, 6, IRON)
		kit.tube("metal", at + Vector3(-0.27, 0.17, 0), at + Vector3(0, 0.135, 0), 0.018, 0.035, 6, IRON)
		kit.tube("metal", at + Vector3(0, 0.135, 0), at + Vector3(0.27, 0.17, 0), 0.035, 0.018, 6, IRON)
	# Life rings on the rail.
	for row in [[Vector3(11.9, DECK + 0.62, 19.0), Vector3.LEFT], [Vector3(-3.0, DECK + 0.62, 27.9), Vector3.FORWARD]]:
		kit.ring("paint", row[0], row[1], 0.27, 0.06, Color("d9562f"), 16, 6, WHITE)
	# A harbour glass on its stand, for looking along the coast.
	var eye := Vector3(1.9, DECK, 27.2)
	kit.lathe("metal", eye, [[0.2, 0.0], [0.2, 0.04], [0.06, 0.1], [0.05, 1.1], [0.09, 1.16]], 9, NAVY)
	kit.box("metal", Transform3D(Basis(Vector3.RIGHT, 0.06), eye + Vector3.UP * 1.32), Vector3(0.3, 0.26, 0.34), Color("8f979a"))
	for dx: float in [-0.08, 0.08]: kit.tube("metal", eye + Vector3(dx, 1.36, -0.24), eye + Vector3(dx, 1.33, 0.3), 0.04, 0.065, 8, IRON)


static func _green(kit: Kit) -> void:
	# Two boxes round the sumacs that the survey has on this shore: they keep their place in the deck.
	for row in [[6.7, 3.35, 3.8, 2.3], [-10.1, 17.8, 3.0, 2.8]]:
		var at := Vector3(row[0], DECK, row[1])
		kit.box("masonry", Transform3D(Basis(), at + Vector3.UP * 0.4), Vector3(row[2] - 0.12, 0.05, row[3] - 0.12), Color("4b3a2a"))
		for side: float in [-1.0, 1.0]:
			for j in 3:
				var tone := kit.vary(PLANK.darkened(0.1), 0.1)
				kit.box("timber", Transform3D(Basis(), at + Vector3(0, 0.09 + j * 0.17, side * row[3] * 0.5)), Vector3(row[2], 0.16, 0.06), tone)
				kit.box("timber", Transform3D(Basis(), at + Vector3(side * row[2] * 0.5, 0.09 + j * 0.17, 0)), Vector3(0.06, 0.16, row[3]), tone)
			kit.box("timber", Transform3D(Basis(), at + Vector3(0, 0.53, side * row[3] * 0.5)), Vector3(row[2] + 0.16, 0.05, 0.16), PLANK)
			kit.box("timber", Transform3D(Basis(), at + Vector3(side * row[2] * 0.5, 0.53, 0)), Vector3(0.16, 0.05, row[3] + 0.16), PLANK)
		for i in 16:
			var p := at + Vector3(kit.rng.randf_range(-0.45, 0.45) * row[2], 0.42, kit.rng.randf_range(-0.43, 0.43) * row[3])
			kit.tuft(p, 7, 0.38, 0.15, Color("6f8a5c") if i % 3 else Color("8c78a8"))
	# Clay pots at the café, with agaves and rosemary.
	for row in [[-8.35, 7.45, 1.0, true], [-1.45, 8.3, 1.0, true], [-1.45, 12.0, 0.8, false], [-1.45, 15.7, 1.0, true], [-4.75, 2.95, 0.75, false], [5.05, 7.0, 0.8, true]]:
		var at := Vector3(row[0], DECK, row[1])
		var size: float = row[2]
		kit.lathe("masonry", at, [[0.19 * size, 0.0], [0.31 * size, 0.42 * size], [0.36 * size, 0.43 * size], [0.36 * size, 0.53 * size], [0.29 * size, 0.53 * size], [0.27 * size, 0.46 * size], [0.0, 0.46 * size]], 12, CLAY)
		if row[3]: kit.agave(at + Vector3.UP * 0.46 * size, 0.55 * size, Color("7f9c8a"))
		else:
			for i in 5: kit.tuft(at + Vector3(kit.rng.randf_range(-0.14, 0.14), 0.44 * size, kit.rng.randf_range(-0.14, 0.14)), 9, 0.5 * size, 0.16, Color("5f7d52"))
	# Bougainvillea up two corners and along the eaves.
	for row in [[Vector3(-8.95, DECK, 7.85), Vector3(1.5, 0, 0)], [Vector3(-1.88, DECK, 16.0), Vector3(0, 0, -1.6)]]:
		var foot: Vector3 = row[0]
		var along: Vector3 = row[1]
		var out := Vector3.FORWARD if along.x > 0.0 else Vector3.RIGHT
		kit.tube("timber", foot, foot + Vector3.UP * 3.1, 0.045, 0.02, 5, OILED.darkened(0.3))
		for i in 230:
			var high := pow(kit.rng.randf(), 0.6)
			var spread := kit.rng.randf() * smoothstep(0.35, 1.0, high)
			var p := foot + Vector3.UP * (0.3 + high * 3.0) + along * spread + out * kit.rng.randf_range(0.0, 0.26) + along.normalized() * kit.rng.randf_range(-0.16, 0.16)
			kit.leaf(p, kit.rng.randf_range(0.07, 0.14), out, kit.vary(Color("b5316f") if kit.rng.randf() < 0.62 else Color("4f7441"), 0.25))


## Merges shapes by what they are made of: one mesh for each material, in the metres of an attraction.
class Kit extends RefCounted:
	const SEEN := 500.0
	const GLOW := "shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform float night = 0.0;
void fragment() {
	vec3 tone = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(tone, vec3(0.8), 0.35);
	ROUGHNESS = 0.3;
	EMISSION = tone * (0.1 + 3.2 * night);
}"
	static var _grain: ImageTexture
	static var _glow: Shader
	var rng := RandomNumberGenerator.new()
	var _low: Callable
	var _batches := {}


	class Batch extends RefCounted:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var uv := PackedVector2Array()
		var i := PackedInt32Array()


	func _init(seed_: int, ground_y: Callable) -> void:
		rng.seed = seed_
		_low = ground_y


	func ground(x: float, z: float) -> float: return float(_low.call(x, z))


	## Where a post at x, z has to begin so that it stands in the earth.
	func foot(x: float, z: float, base: float) -> float: return minf(base, ground(x, z) - 1.2)


	func vary(tone: Color, by: float) -> Color:
		var k := 1.0 + rng.randf_range(-by, by)
		return Color(tone.r * k, tone.g * k, tone.b * k * (1.0 + rng.randf_range(-0.03, 0.03)))


	func _of(name: String) -> Batch:
		if not _batches.has(name): _batches[name] = Batch.new()
		return _batches[name]


	## `skip` leaves out faces that nobody sees, by bits: 1 and 2 the ends along X, 4 and 8 top and bottom, 16 and 32 those along Z.
	func box(name: String, at: Transform3D, size: Vector3, tone: Color, skip := 0) -> void:
		var b := _of(name)
		var x := at.basis.x * size.x * 0.5
		var y := at.basis.y * size.y * 0.5
		var z := at.basis.z * size.z * 0.5
		var low := tone.darkened(0.1)
		var drift := Vector2(rng.randf(), rng.randf())
		if not skip & 1: _face(b, at.origin + x, at.basis.x, y, z, tone, low, drift, size.y, size.z)
		if not skip & 2: _face(b, at.origin - x, -at.basis.x, y, -z, tone, low, drift, size.y, size.z)
		if not skip & 4: _face(b, at.origin + y, at.basis.y, z, x, tone, tone, drift, size.z, size.x)
		if not skip & 8: _face(b, at.origin - y, -at.basis.y, z, -x, low, low, drift, size.z, size.x)
		if not skip & 16: _face(b, at.origin + z, at.basis.z, y, -x, tone, low, drift, size.y, size.x)
		if not skip & 32: _face(b, at.origin - z, -at.basis.z, y, x, tone, low, drift, size.y, size.x)


	# One side of a box: u cross w looks outward, `low` is the tone at the end of -u. The grain runs along the longer way.
	func _face(b: Batch, mid: Vector3, n: Vector3, u: Vector3, w: Vector3, tone: Color, low: Color, drift: Vector2, long: float, wide: float) -> void:
		var first := b.v.size()
		b.v.append_array([mid - u - w, mid + u - w, mid + u + w, mid - u + w])
		b.n.append_array([n, n, n, n])
		b.c.append_array([low, tone, tone, low])
		if long > wide:
			long *= 0.62
			wide *= 4.0
			b.uv.append_array([drift, drift + Vector2(0, long), drift + Vector2(wide, long), drift + Vector2(wide, 0)])
		else:
			long *= 4.0
			wide *= 0.62
			b.uv.append_array([drift, drift + Vector2(long, 0), drift + Vector2(long, wide), drift + Vector2(0, wide)])
		b.i.append_array([first, first + 2, first + 1, first, first + 3, first + 2])


	## A beam from a to b: `wide` across, `high` upright.
	func bar(name: String, a: Vector3, b: Vector3, wide: float, high: float, tone: Color) -> void:
		var way := b - a
		var long := way.length()
		if long < 0.001: return
		var x := way / long
		var z := x.cross(Vector3.UP)
		z = Vector3.BACK if z.length_squared() < 1e-6 else z.normalized()
		box(name, Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5), Vector3(long, high, wide), tone)


	## Points in any order round the edge; `n` says which side is the front.
	func quad(name: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, tone: Color) -> void:
		var out := _of(name)
		var first := out.v.size()
		n = n.normalized()
		var long := a.distance_to(b)
		var high := b.distance_to(c)
		out.v.append_array([a, b, c, d])
		out.n.append_array([n, n, n, n])
		out.c.append_array([tone, tone, tone, tone])
		out.uv.append_array([Vector2(0, 0), Vector2(0, long * 0.6), Vector2(high * 2.0, long * 0.6), Vector2(high * 2.0, 0)])
		var turn := (b - a).cross(c - a)
		if turn.length_squared() < 1e-10: turn = (c - a).cross(d - a)
		if turn.dot(n) > 0.0: out.i.append_array([first, first + 2, first + 1, first, first + 3, first + 2])
		else: out.i.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


	func tri(name: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3, tone: Color) -> void:
		var out := _of(name)
		var first := out.v.size()
		n = n.normalized()
		out.v.append_array([a, b, c])
		out.n.append_array([n, n, n])
		out.c.append_array([tone, tone, tone])
		out.uv.append_array([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)])
		out.i.append_array([first, first + 2, first + 1] if (b - a).cross(c - a).dot(n) > 0.0 else [first, first + 1, first + 2])


	## One board of a deck across the way, its ends cut as the deck is: top and both long edges.
	func plank(z0: float, z1: float, x0: float, x1: float, y0: float, y1: float, tone: Color, left := 0.0, right := 0.0) -> void:
		var b := _of("timber")
		var far := tone.lightened(rng.randf_range(-0.05, 0.05))
		var pts := [Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1 + right, y1, z1), Vector3(x0 + left, y1, z1)]
		var down := Vector3.DOWN * 0.045
		var first := b.v.size()
		var shift := rng.randf()
		b.v.append_array(pts)
		b.v.append_array([pts[0], pts[1], pts[1] + down, pts[0] + down, pts[3], pts[2], pts[2] + down, pts[3] + down])
		var n := Vector3(0, z1 - z0, y0 - y1).normalized()
		for i in 12: b.n.append(n if i < 4 else Vector3.FORWARD if i < 8 else Vector3.BACK)
		for i in 12:
			var edge := tone if i in [0, 3] else far
			b.c.append(edge if i < 4 else edge.darkened(0.5))
			var p := b.v[first + i]
			b.uv.append(Vector2(shift + (p.z - z0) * 2.4, shift * 7.0 + p.x * 0.4))
		b.i.append_array([first, first + 1, first + 2, first, first + 2, first + 3,
				first + 4, first + 6, first + 5, first + 4, first + 7, first + 6,
				first + 8, first + 9, first + 10, first + 8, first + 10, first + 11])


	## A round piece from a to b with its ends closed.
	func tube(name: String, a: Vector3, b: Vector3, r0: float, r1: float, sides: int, tone: Color) -> void:
		var up := (b - a).normalized()
		var x := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
		_turn(name, Transform3D(Basis(x, up, x.cross(up)), a), [[0.0, 0.0], [r0, 0.0], [r1, a.distance_to(b)], [0.0, a.distance_to(b)]], sides, tone)


	## Turned on a lathe: rows of radius and height, from below.
	func lathe(name: String, at: Vector3, profile: Array, sides: int, tone: Color) -> void:
		_turn(name, Transform3D(Basis(), at), profile, sides, tone)


	func _turn(name: String, at: Transform3D, profile: Array, sides: int, tone: Color) -> void:
		var b := _of(name)
		for k in profile.size() - 1:
			var r0: float = profile[k][0]
			var r1: float = profile[k + 1][0]
			var y0: float = profile[k][1]
			var y1: float = profile[k + 1][1]
			var slope := Vector2(y1 - y0, r0 - r1)
			if slope.length_squared() < 1e-12: continue
			slope = slope.normalized()
			var first := b.v.size()
			for i in sides + 1:
				var way := Vector3(cos(TAU * i / sides), 0, -sin(TAU * i / sides))
				var n := (at.basis * (way * slope.x + Vector3.UP * slope.y)).normalized()
				b.v.append_array([at * (way * r0 + Vector3.UP * y0), at * (way * r1 + Vector3.UP * y1)])
				b.n.append_array([n, n])
				b.c.append_array([tone.darkened(0.08), tone])
				b.uv.append_array([Vector2(float(i) / sides, y0 * 0.6), Vector2(float(i) / sides, y1 * 0.6)])
			for i in sides:
				var q := first + i * 2
				if r0 > 0.0: b.i.append_array([q, q + 3, q + 2])
				if r1 > 0.0: b.i.append_array([q, q + 1, q + 3])
				elif r0 > 0.0: b.i.append_array([q, q + 1, q + 2])


	## A pile from `top` down into the ground below it.
	func pile(top: Vector3, radius: float, tone: Color, name := "timber") -> void:
		var low := foot(top.x, top.z, top.y)
		tube(name, Vector3(top.x, low, top.z), top, radius * 1.06, radius, 9, tone)


	## The same of sawn timber.
	func post(top: Vector3, wide: float, tone: Color, name := "timber") -> void:
		var low := foot(top.x, top.z, top.y)
		box(name, Transform3D(Basis(), Vector3(top.x, (low + top.y) * 0.5, top.z)), Vector3(wide, top.y - low, wide), tone, 8)


	func ball(name: String, at: Vector3, radius: float, tone: Color) -> void:
		lathe(name, at, [[0.0, -radius], [radius * 0.8, -radius * 0.55], [radius, 0.1 * radius], [radius * 0.7, radius * 0.7], [0.0, radius]], 6, tone)


	func ring(name: String, at: Vector3, axis: Vector3, radius: float, thick: float, tone: Color, sides := 14, round_ := 5, other := Color.TRANSPARENT) -> void:
		var x := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
		var z := x.cross(axis)
		var b := _of(name)
		var first := b.v.size()
		for i in sides + 1:
			var way := x * cos(TAU * i / sides) + z * sin(TAU * i / sides)
			var c := other if other.a > 0.0 and posmod(i, sides) * 4 % sides < 4 else tone
			for j in round_ + 1:
				var n := way * cos(TAU * j / round_) + axis * sin(TAU * j / round_)
				b.v.append(at + way * radius + n * thick)
				b.n.append(n)
				b.c.append(c)
				b.uv.append(Vector2(float(j) / round_, i * 0.2))
		for i in sides:
			for j in round_:
				var q := first + i * (round_ + 1) + j
				b.i.append_array([q, q + round_ + 1, q + round_ + 2, q, q + round_ + 2, q + 1])


	## A wall in the XY plane of `at`, its face to +Z, with one arched opening. wall: x0, y0, x1, y1. hole: middle, half its width, sill, springing.
	func arch_wall(name: String, at: Transform3D, wall: Vector4, hole: Vector4, deep: float, tone: Color) -> void:
		var n := at.basis * Vector3.BACK
		var low := tone.darkened(0.07)
		var face := func(x0: float, y0: float, x1: float, y1: float, c: Color):
			quad(name, at * Vector3(x0, y0, 0), at * Vector3(x1, y0, 0), at * Vector3(x1, y1, 0), at * Vector3(x0, y1, 0), n, c)
		var l := hole.x - hole.y
		var r := hole.x + hole.y
		face.call(wall.x, wall.y, wall.z, hole.z, low)
		face.call(wall.x, hole.z, l, wall.w, tone)
		face.call(r, hole.z, wall.z, wall.w, tone)
		var rim := [Vector2(l, hole.z)]
		for i in 13: rim.append(Vector2(hole.x - cos(PI * i / 12.0) * hole.y, hole.w + sin(PI * i / 12.0) * hole.y))
		rim.append(Vector2(r, hole.z))
		var back := at.basis * Vector3.FORWARD * deep
		for i in rim.size() - 1:
			var p: Vector2 = rim[i]
			var q: Vector2 = rim[i + 1]
			var a := at * Vector3(p.x, p.y, 0)
			var b := at * Vector3(q.x, q.y, 0)
			if q.x - p.x > 1e-4: quad(name, a, b, at * Vector3(q.x, wall.w, 0), at * Vector3(p.x, wall.w, 0), n, tone)
			quad(name, a, b, b + back, a + back, at.basis * Vector3(q.y - p.y, p.x - q.x, 0), tone.darkened(0.12))
		quad(name, at * Vector3(l, hole.z, 0), at * Vector3(r, hole.z, 0), at * Vector3(r, hole.z, 0) + back, at * Vector3(l, hole.z, 0) + back, Vector3.UP, tone)


	## Blades of grass from one root, lit as the ground is.
	func tuft(at: Vector3, blades: int, tall: float, lean: float, tone: Color) -> void:
		var b := _of("green")
		for i in blades:
			var turn := rng.randf() * TAU
			var out := Vector3(cos(turn), 0, sin(turn))
			var side := Vector3(-out.z, 0, out.x) * tall * 0.022
			var h := tall * rng.randf_range(0.65, 1.15)
			var bend := lean * rng.randf_range(0.5, 1.6)
			var mid := at + out * bend * 0.35 + Vector3.UP * h * 0.6
			var tip := at + out * bend * 1.25 + Vector3.UP * h
			var c := vary(tone, 0.18)
			var first := b.v.size()
			var n := (Vector3.UP + out * 0.35).normalized()
			b.v.append_array([at - side, at + side, mid - side * 0.8, mid + side * 0.8, tip])
			b.n.append_array([n, n, n, n, n])
			b.c.append_array([c.darkened(0.45), c.darkened(0.45), c, c, c.lightened(0.18)])
			b.uv.append_array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			b.i.append_array([first, first + 1, first + 3, first, first + 3, first + 2, first + 2, first + 3, first + 4])


	func agave(at: Vector3, size: float, tone: Color) -> void:
		for i in 22:
			var turn := i * 2.399963
			var open_ := 0.25 + 0.75 * i / 21.0
			var out := Vector3(cos(turn), 0, sin(turn))
			var side := Vector3(-out.z, 0, out.x) * size * 0.085
			var mid := at + out * size * open_ * 0.55 + Vector3.UP * size * (1.0 - open_ * 0.55) * 0.75
			var tip := at + out * size * open_ + Vector3.UP * size * (1.35 - open_)
			var c := vary(tone, 0.12)
			var n := (Vector3.UP + out * 0.3).normalized()
			quad("green", at - side * 0.6, at + side * 0.6, mid + side, mid - side, n, c.darkened(0.15))
			tri("green", mid - side, mid + side, tip, n, c)


	func leaf(at: Vector3, size: float, out: Vector3, tone: Color) -> void:
		var n := (out + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1), rng.randf_range(-1, 1)) * 0.8).normalized()
		var x := n.cross(Vector3.UP).normalized() * size
		var y := x.cross(n)
		quad("green", at - x * 0.6, at - y, at + x * 0.6, at + y, n, tone)


	## Hangs one mesh for each material on `root` and returns what wants to know when it is night.
	func commit(root: Node3D) -> Array:
		var told := []
		for name: String in _batches:
			var b: Batch = _batches[name]
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = b.v
			arrays[Mesh.ARRAY_NORMAL] = b.n
			arrays[Mesh.ARRAY_COLOR] = b.c
			arrays[Mesh.ARRAY_TEX_UV] = b.uv
			if name == "green":
				# Leaves take the light of the sky from either side, so each is drawn from both with one normal.
				var behind := b.i.duplicate()
				behind.reverse()
				b.i.append_array(behind)
			arrays[Mesh.ARRAY_INDEX] = b.i
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var body := MeshInstance3D.new()
			body.name = name.capitalize()
			body.mesh = mesh
			body.material_override = _look(name)
			body.visibility_range_end = SEEN
			if name in ["glow", "green", "glass"]: body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(body)
			if body.material_override is ShaderMaterial: told.append(body.material_override)
		_batches.clear()
		return told


	static func _look(name: String) -> Material:
		if name == "glow":
			if _glow == null:
				_glow = Shader.new()
				_glow.code = GLOW
			var lit := ShaderMaterial.new()
			lit.shader = _glow
			return lit
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = {"timber": 0.88, "paint": 0.5, "masonry": 0.93, "metal": 0.42, "glass": 0.12, "gloss": 0.22, "canvas": 0.85, "green": 0.8, "sand": 1.0}.get(name, 0.8)
		m.metallic_specular = {"timber": 0.25, "masonry": 0.2, "canvas": 0.15, "green": 0.2, "sand": 0.1}.get(name, 0.5)
		if name == "metal": m.metallic = 0.35
		if name == "timber": m.albedo_texture = grain()
		if name == "canvas": m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m


	## Grain for sawn wood: streaks along V, drawn once. It closes at both edges.
	static func grain() -> ImageTexture:
		if _grain: return _grain
		var wide := 64
		var high := 128
		var dice := RandomNumberGenerator.new()
		dice.seed = 11
		var streaks := PackedFloat32Array()
		for i in wide: streaks.append(dice.randf())
		var raw := PackedByteArray()
		raw.resize(wide * high * 3)
		for y in high:
			var sway := 0.9 * sin(TAU * y / high) + 0.35 * sin(TAU * 3.0 * y / high + 1.0)
			for x in wide:
				var at := x + sway + wide
				var k := int(at)
				var s := lerpf(streaks[k % wide], streaks[(k + 1) % wide], at - k)
				var tone := clampi(int(255.0 * (0.74 + 0.26 * sqrt(s) - 0.05 * dice.randf())), 0, 255)
				var i := (y * wide + x) * 3
				raw[i] = tone
				raw[i + 1] = tone
				raw[i + 2] = tone
		var image := Image.create_from_data(wide, high, false, Image.FORMAT_RGB8, raw)
		image.generate_mipmaps()
		_grain = ImageTexture.create_from_image(image)
		return _grain


	## Raised letters `wide` metres long in all, whose face looks along +Z of `at`.
	static func letters(root: Node3D, name: String, text: String, at: Transform3D, wide: float, tone: Color, deep := 0.025) -> MeshInstance3D:
		if text == "": return null
		var mesh := TextMesh.new()
		mesh.text = text
		mesh.font_size = 48
		mesh.pixel_size = 0.01
		mesh.curve_step = 4.0 if deep > 0.0 else 9.0
		var bounds := mesh.get_aabb()
		if bounds.size.x < 0.001: return null
		mesh.pixel_size *= wide / bounds.size.x
		mesh.depth = deep
		var m := StandardMaterial3D.new()
		m.albedo_color = tone
		m.roughness = 0.6
		mesh.material = m
		var body := MeshInstance3D.new()
		body.name = name
		body.mesh = mesh
		body.transform = at
		body.visibility_range_end = SEEN
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(body)
		return body

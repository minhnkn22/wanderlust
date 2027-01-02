extends RefCounted
## West Cliff Drive above Steamer Lane: the brick Mark Abbott Memorial Lighthouse on a flagstone
## promenade, with benches, a sea rail, surf heritage and wind-bent trees.
##
## Frame: +X along the road, +Y up, +Z away from the road towards Monterey Bay. The same numbers
## as data/story/attractions/santa_cruz.json: whoever moves a deck there moves it here.
## The pavement of the highway reaches z = 1.2 here and the bluff behind it crowns at 1.24, so the
## ramp begins behind the one and the terrace lies above the other, at 1.35.
##
## The lighthouse is drawn from what it is known for, not from a survey. Trees, walls and the
## lie of the promenade are invented; only the ground is measured.

const Lobos := preload("res://story/places/attractions/point_lobos_visual.gd")
const Kit := Lobos.Kit
const Grove := Lobos.Grove

const DECK := 1.35
const FRONT := 7.5
const RAMP_FROM := 1.35
const RAMP_FOOT := 0.09
const RAMP_HALF := 4.0
const HALF := 13.0
const TOWER := Vector3(-5.5, DECK, 14.0)
const WIND := Vector3(-0.2, 0.0, -0.98)

const BRICK := Color("a9604b")
const WHITE := Color("e2ddd0")
const IRON := Color("23262a")
const STONE := Color("a0937f")
const COPING := Color("b5ab9a")
const TIMBER := Color("8f8170")


static func build(root: Node3D, _cfg: Dictionary, ground_y: Callable) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1967
	var brick := Kit.new()
	var flags := Kit.new()
	var paint := Kit.new()
	var wood := Kit.new()
	var glow := Kit.new()
	var pane := Kit.new()
	var bark := Kit.new()
	var leaf := Kit.new()
	var grove := Grove.new(bark, rng)
	grove.greens = [Color("47643d"), Color("506d42"), Color("3f5c3a")]

	_promenade(flags, ground_y)
	_sea_wall(flags, ground_y)
	_rail(paint, wood, ground_y, rng)
	_house(root, brick, paint, ground_y)
	_tower(brick, paint, glow, pane)
	for at in [[-7.0, 19.6], [0.0, 20.9], [6.6, 20.1]]: _alcove(flags, wood, Vector3(at[0], DECK, at[1]), rng)
	_heritage(root, flags, paint, wood)
	for at in [[-4.75, 8.5], [4.75, 8.5], [-10.6, 20.0], [10.4, 19.9]]: _lamp(paint, glow, at[0], at[1], ground_y)
	_viewer(paint, Vector3(3.4, DECK, 22.97))
	for at in [[11.0, 11.4, 7.4], [-11.2, 11.0, 6.5]]:
		_planter(flags, leaf, at[0], at[1], ground_y, rng)
		_palm(bark, leaf, Vector3(at[0], float(ground_y.call(at[0], at[1])), at[1]), at[2], rng)
	for at in [[-11.3, 16.6, 5.9, 3.0], [11.2, 16.6, 5.3, 2.7]]:
		_planter(flags, leaf, at[0], at[1], ground_y, rng)
		grove.tree(Vector3(at[0], float(ground_y.call(at[0], at[1])), at[1]), at[2], at[3], WIND)

	flags.hang(root, "Promenade", Kit.surface("flags", 0.92))
	brick.hang(root, "Brickwork", Kit.surface("brick", 0.9))
	paint.hang(root, "Trim", Kit.surface("plain", 0.82))
	wood.hang(root, "Timber", Kit.surface("wood", 0.86))
	leaf.hang(root, "Palms", Kit.surface("leaf", 0.8))
	grove.hang(root)
	var lit := Kit.glow()
	glow.hang(root, "Lamps", lit, false)
	pane.hang(root, "LanternGlass", Kit.surface("pane", 0.08), false)
	return [lit]


# ---------- the walk ----------

## Where the terrace ends over the bluff.
static func edge(x: float) -> float: return 23.9 - 2.9 * pow(x / HALF, 2.0)


static func _promenade(flags: Kit, ground_y: Callable) -> void:
	var rows := []
	var tints := []
	var columns := 26
	for i in 11:
		var row := PackedVector3Array()
		var tint := PackedColorArray()
		for k in columns + 1:
			var x := HALF - 2.0 * HALF * k / columns
			var z := lerpf(FRONT, edge(x), i / 10.0)
			row.append(Vector3(x, DECK, z))
			# Two pale concrete bands run with the curve.
			tint.append(COPING.lightened(0.08) if i == 10 or i == 0 else STONE)
		rows.append(row)
		tints.append(tint)
	flags.grid(rows, tints)
	for k in columns:
		var a := HALF - 2.0 * HALF * k / columns
		var b := HALF - 2.0 * HALF * (k + 1) / columns
		var foot := minf(float(ground_y.call(a, edge(a))), float(ground_y.call(b, edge(b)))) - 1.0
		flags.quad(Vector3(b, foot, edge(b)), Vector3(a, foot, edge(a)), Vector3(a, DECK, edge(a)), Vector3(b, DECK, edge(b)), STONE.darkened(0.12), Rect2(b, foot, a - b, DECK - foot))
	# The way up from the shoulder.
	rows = []
	for i in 7:
		var z := lerpf(RAMP_FROM, FRONT, i / 6.0)
		var row := PackedVector3Array()
		for k in 5: row.append(Vector3(RAMP_HALF - RAMP_HALF * k * 0.5, lerpf(RAMP_FOOT, DECK, i / 6.0), z))
		rows.append(row)
	flags.grid(rows, [COPING, COPING, STONE, STONE, STONE, STONE, COPING])
	# Its foot and its flanks reach into the ground.
	flags.quad(Vector3(RAMP_HALF, -1.0, RAMP_FROM), Vector3(-RAMP_HALF, -1.0, RAMP_FROM), Vector3(-RAMP_HALF, RAMP_FOOT, RAMP_FROM), Vector3(RAMP_HALF, RAMP_FOOT, RAMP_FROM), COPING, Rect2(0, 0, 8, 1))
	for side in [-1.0, 1.0]:
		var x: float = side * (RAMP_HALF + 0.14)
		flags.beam(Vector3(x, RAMP_FOOT - 0.42, RAMP_FROM), Vector3(x, DECK - 0.42, FRONT), 0.28, 1.15, COPING)


## Flagstone, waist-low, towards the road and at both ends; the ground says how deep.
static func _sea_wall(flags: Kit, ground_y: Callable) -> void:
	for side in [-1.0, 1.0]:
		for i in 3:
			var wide := (HALF - RAMP_HALF) / 3.0
			_wall(flags, Vector3(side * (RAMP_HALF + wide * (i + 0.5)), 0.0, FRONT), wide, false, ground_y)
		var far := edge(HALF)
		for i in 4:
			var deep := (far - FRONT) / 4.0
			_wall(flags, Vector3(side * HALF, 0.0, FRONT + deep * (i + 0.5)), deep, true, ground_y)
		# Piers at the head of the ramp and at the corners.
		for at in [Vector2(RAMP_HALF + 0.14, FRONT), Vector2(HALF, FRONT), Vector2(HALF, far)]:
			var x: float = at.x * side
			var foot := minf(float(ground_y.call(x, at.y)), DECK) - 1.0
			flags.box(Transform3D(Basis.IDENTITY, Vector3(x, (foot + DECK + 0.72) * 0.5, at.y)), Vector3(0.6, DECK + 0.72 - foot, 0.6), STONE, false)
			flags.box(Transform3D(Basis.IDENTITY, Vector3(x, DECK + 0.77, at.y)), Vector3(0.72, 0.1, 0.72), COPING, false)


static func _wall(flags: Kit, mid: Vector3, long: float, along_z: bool, ground_y: Callable) -> void:
	var half := Vector3(0.0, 0.0, long * 0.5) if along_z else Vector3(long * 0.5, 0.0, 0.0)
	var foot := minf(minf(float(ground_y.call(mid.x - half.x, mid.z - half.z)), float(ground_y.call(mid.x + half.x, mid.z + half.z))), float(ground_y.call(mid.x, mid.z))) - 1.0
	var top := DECK + 0.45
	var size := Vector3(0.36, top - foot, long) if along_z else Vector3(long, top - foot, 0.36)
	flags.box(Transform3D(Basis.IDENTITY, Vector3(mid.x, (top + foot) * 0.5, mid.z)), size, STONE.darkened(0.06), false)
	flags.box(Transform3D(Basis.IDENTITY, Vector3(mid.x, top + 0.04, mid.z)), Vector3(size.x + (0.1 if along_z else 0.0), 0.08, size.z + (0.0 if along_z else 0.1)), COPING, false)


## Timber posts and a broad timber cap, with two pipes through them, along the curve.
static func _rail(paint: Kit, wood: Kit, ground_y: Callable, rng: RandomNumberGenerator) -> void:
	var line: Array = []
	for i in 15:
		var x := lerpf(-HALF + 0.3, HALF - 0.3, i / 14.0)
		line.append(Vector3(x, DECK, edge(x) - 0.35))
	for h in [0.4, 0.74]:
		var pipe: Array = line.map(func(p): return p + Vector3.UP * h)
		var thick: Array = pipe.map(func(_p): return 0.032)
		paint.tube(pipe, thick, 8, Color("8d9496"))
	for i in line.size():
		var p: Vector3 = line[i]
		var foot := float(ground_y.call(p.x, p.z)) - 1.0
		wood.box(Transform3D(Basis.IDENTITY, Vector3(p.x, (foot + DECK + 1.04) * 0.5, p.z)), Vector3(0.15, DECK + 1.04 - foot, 0.15), TIMBER.darkened(rng.randf_range(0.05, 0.25)))
		if i: wood.beam(line[i - 1] + Vector3.UP * 1.07, p + Vector3.UP * 1.07, 0.2, 0.07, TIMBER.lightened(rng.randf_range(0.0, 0.14)))


# ---------- the lighthouse ----------

## The museum: a square brick house with white corners under a low roof. Its door looks at the road.
static func _house(root: Node3D, brick: Kit, paint: Kit, ground_y: Callable) -> void:
	var half := 2.7
	var top := DECK + 3.3
	var foot := DECK - 0.1
	for x in [-half, half]:
		for z in [-half, half]: foot = minf(foot, float(ground_y.call(TOWER.x + x, TOWER.z + z)) - 1.0)
	brick.box(Transform3D(Basis.IDENTITY, Vector3(TOWER.x, (top + foot) * 0.5, TOWER.z)), Vector3(half * 2.0, top - foot, half * 2.0), BRICK, false)
	paint.box(Transform3D(Basis.IDENTITY, TOWER + Vector3.UP * 0.16), Vector3(half * 2.0 + 0.16, 0.32, half * 2.0 + 0.16), COPING)
	# White quoins, by turns long and short.
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			for i in 9:
				var long := 0.5 if i % 2 else 0.32
				paint.box(Transform3D(Basis.IDENTITY, TOWER + Vector3(x * (half - long * 0.5 + 0.035), 0.48 + i * 0.31, z * (half - (0.82 - long) * 0.5 + 0.035))), Vector3(long, 0.28, 0.82 - long), WHITE)
	for step in [[3.16, 0.12, 0.16], [3.3, 0.16, 0.34], [3.43, 0.1, 0.52]]:
		paint.box(Transform3D(Basis.IDENTITY, TOWER + Vector3.UP * step[0]), Vector3(half * 2.0 + step[2], step[1], half * 2.0 + step[2]), WHITE)
	# Hipped roof in courses of shingle, up to the tower.
	for i in 6:
		var wide := lerpf(half + 0.3, 1.6, i / 6.0)
		var next := lerpf(half + 0.3, 1.6, (i + 1) / 6.0) - 0.02
		var low := DECK + 3.48 + i * 0.16
		var tone := Color("5c4a42").lerp(Color("77604f"), 0.5 * (i % 2) + i * 0.06)
		for k in 4:
			var t := Basis(Vector3.UP, k * PI * 0.5)
			var mid := Vector3(TOWER.x, 0.0, TOWER.z)
			paint.quad(mid + t * Vector3(-wide, low, wide), mid + t * Vector3(wide, low, wide), mid + t * Vector3(next, low + 0.13, next), mid + t * Vector3(-next, low + 0.13, next), tone)
			paint.quad(mid + t * Vector3(-next, low + 0.13, next), mid + t * Vector3(next, low + 0.13, next), mid + t * Vector3(next, low + 0.16, next), mid + t * Vector3(-next, low + 0.16, next), tone.darkened(0.3))
	# The door, and tall windows on the other walls.
	var face := Transform3D(Basis(Vector3.UP, PI), TOWER + Vector3(0.0, 0.0, -half))
	_arch(paint, face, Vector2(0.0, 0.02), 0.82, 1.98, 0.09, WHITE)
	_arch(paint, face, Vector2(0.0, 0.02), 0.62, 1.94, 0.13, Color("25566a"))
	_arch(paint, face, Vector2(0.0, 2.04), 0.5, 0.0, 0.15, Color("33424a"))
	for x in [-0.3, 0.3]:
		for y in [0.55, 1.35]: paint.box(face * Transform3D(Basis.IDENTITY, Vector3(x, y + 0.02, 0.14)), Vector3(0.44, 0.62, 0.03), Color("2f6a80"))
	paint.box(face * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.145)), Vector3(0.025, 1.98, 0.02), Color("16303b"))
	paint.ball(face * Transform3D(Basis.IDENTITY, Vector3(0.09, 1.02, 0.18)), Vector3.ONE * 0.035, Color("c89b4a"))
	paint.box(face * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.42)), Vector3(2.0, 0.1, 0.85), COPING)
	for side in [-1.0, 1.0]:
		paint.box(face * Transform3D(Basis.IDENTITY, Vector3(side * 1.55, 1.5, 0.03)), Vector3(0.72, 0.9, 0.06), Color("3a2a1c"))
		paint.box(face * Transform3D(Basis.IDENTITY, Vector3(side * 1.55, 1.5, 0.05)), Vector3(0.62, 0.8, 0.06), Color("7d5a33"))
	Kit.words(root, "MARK ABBOTT\nMEMORIAL\nLIGHTHOUSE\n1967", face * Vector3(-1.55, 1.5, 0.085), PI, 0.13, Color("f0d9a0"), 0.52)
	Kit.words(root, "SANTA CRUZ\nSURFING\nMUSEUM", face * Vector3(1.55, 1.5, 0.085), PI, 0.14, Color("f0d9a0"), 0.52)
	for turn in [0.0, PI * 0.5, -PI * 0.5]:
		var wall := Transform3D(Basis(Vector3.UP, turn), TOWER) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, half))
		for x in [-1.15, 1.15]: _window(paint, wall, Vector2(x, 0.95), 0.36, 1.05)


static func _window(paint: Kit, wall: Transform3D, at: Vector2, half: float, tall: float) -> void:
	_arch(paint, wall, at, half + 0.13, tall, 0.07, WHITE)
	_arch(paint, wall, at + Vector2(0.0, 0.05), half, tall - 0.05, 0.09, Color("2c3d47"))
	paint.box(wall * Transform3D(Basis.IDENTITY, Vector3(at.x, at.y + (tall + half) * 0.5, 0.1)), Vector3(0.035, tall + half, 0.03), WHITE)
	paint.box(wall * Transform3D(Basis.IDENTITY, Vector3(at.x, at.y + tall * 0.55, 0.1)), Vector3(half * 2.0, 0.035, 0.03), WHITE)
	paint.box(wall * Transform3D(Basis.IDENTITY, Vector3(at.x, at.y - 0.04, 0.09)), Vector3(half * 2.0 + 0.36, 0.09, 0.2), COPING)


## A flat piece with a round head that stands `proud` of the wall behind it. `at` is the middle of its foot.
static func _arch(kit: Kit, wall: Transform3D, at: Vector2, half: float, tall: float, proud: float, tone: Color) -> void:
	var rim: Array[Vector2] = [Vector2(at.x + half, at.y)]
	for i in 13: rim.append(Vector2(at.x, at.y + tall) + Vector2(cos(PI * i / 12.0), sin(PI * i / 12.0)) * half)
	rim.append(Vector2(at.x - half, at.y))
	var mid := wall * Vector3(at.x, at.y + tall * 0.5, proud)
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		var p := wall * Vector3(a.x, a.y, proud)
		var q := wall * Vector3(b.x, b.y, proud)
		if a.distance_to(b) < 0.001: continue
		var n := (wall.basis * Vector3.BACK).normalized()
		var first := kit.corner(mid, n, tone, Vector2.ZERO)
		kit.corner(p, n, tone, Vector2.ZERO)
		kit.corner(q, n, tone, Vector2.ZERO)
		kit.index.append_array(PackedInt32Array([first, first + 2, first + 1]))
		kit.quad(wall * Vector3(a.x, a.y, 0.0), wall * Vector3(b.x, b.y, 0.0), q, p, tone.darkened(0.1))


## Eight sides of brick with white courses, the iron gallery, the lantern and its copper roof.
static func _tower(brick: Kit, paint: Kit, glow: Kit, pane: Kit) -> void:
	var wide := func(h: float) -> float: return lerpf(1.62, 1.16, clampf((h - 4.2) / 4.4, 0.0, 1.0))
	var bands := [4.2, 5.35, 5.6, 6.95, 7.2, 8.45]
	for i in bands.size() - 1:
		var white := i % 2 == 1
		var out := 0.05 if white else 0.0
		(paint if white else brick).prism(TOWER, [[bands[i], wide.call(bands[i]) + out], [bands[i + 1], wide.call(bands[i + 1]) + out]], 8, WHITE if white else BRICK)
		if white:
			paint.prism(TOWER, [[bands[i + 1], wide.call(bands[i + 1]) + out], [bands[i + 1] + 0.001, wide.call(bands[i + 1])]], 8, WHITE)
			paint.prism(TOWER, [[bands[i] - 0.001, wide.call(bands[i])], [bands[i], wide.call(bands[i]) + out]], 8, WHITE.darkened(0.2))
	paint.prism(TOWER, [[4.15, 1.8], [4.42, 1.8], [4.5, 1.64]], 8, WHITE)
	# White ribs up the corners of the brick.
	for k in 8:
		var t := TAU * (k + 0.5) / 8.0
		var d := Vector3(cos(t), 0.0, -sin(t))
		paint.beam(TOWER + d * 1.6 + Vector3.UP * 4.3, TOWER + d * 1.15 + Vector3.UP * 8.5, 0.13, 0.13, WHITE)
	for turn in [0.0, PI * 0.5, PI, -PI * 0.5]:
		for row in [[5.72, 0.6], [7.32, 0.5]]:
			var lean := atan((1.62 - 1.16) / 4.4 * cos(PI / 8.0))
			var mid: float = row[0] + 0.3
			var wall := Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -lean), TOWER + Basis(Vector3.UP, turn) * Vector3(0.0, mid, wide.call(mid) * cos(PI / 8.0)))
			_arch(paint, wall, Vector2(0.0, -0.3), 0.25, row[1], 0.06, WHITE)
			_arch(paint, wall, Vector2(0.0, -0.24), 0.16, row[1] - 0.06, 0.08, Color("2c3d47"))
	# Corbels spread to the gallery floor.
	paint.prism(TOWER, [[8.4, 1.2], [8.55, 1.34], [8.62, 1.34], [8.74, 1.56], [8.8, 1.56], [8.92, 1.84], [8.92, 2.02], [9.02, 2.02], [9.02, 0.9]], 8, [WHITE, WHITE, WHITE.darkened(0.08), WHITE, WHITE.darkened(0.08), IRON, IRON, Color("54585a")])
	var ring := func(h: float, r: float, thick: float) -> void:
		var line: Array = []
		var girth: Array = []
		for k in 9:
			var t := TAU * (k % 8 + 0.5) / 8.0
			line.append(TOWER + Vector3(cos(t) * r, h, -sin(t) * r))
			girth.append(thick)
		for k in 8: paint.beam(line[k], line[k + 1], thick * 2.0, thick * 2.0, IRON)
	for row in [[9.2, 0.014], [9.5, 0.014], [9.98, 0.028]]: ring.call(row[0], 1.92, row[1])
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		var b := TAU * (k + 1.5) / 8.0
		var p := TOWER + Vector3(cos(a) * 1.92, 9.02, -sin(a) * 1.92)
		var q := TOWER + Vector3(cos(b) * 1.92, 9.02, -sin(b) * 1.92)
		paint.box(Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.5), Vector3(0.055, 1.0, 0.055), IRON)
		paint.ball(Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.04), Vector3.ONE * 0.05, IRON, 6, 4)
		for i in range(1, 7): paint.box(Transform3D(Basis.IDENTITY, p.lerp(q, i / 7.0) + Vector3.UP * 0.48), Vector3(0.02, 0.94, 0.02), IRON)
	# Lantern: a white parapet, glass between slim bars, and the lens that is the light in the JSON.
	paint.prism(TOWER, [[9.0, 1.04], [9.34, 1.04], [9.34, 1.1], [9.4, 1.1], [9.4, 0.6]], 8, WHITE)
	pane.prism(TOWER, [[9.4, 0.98], [10.42, 0.98]], 8, Color(0.72, 0.86, 0.9, 0.2))
	for k in 8:
		var t := TAU * (k + 0.5) / 8.0
		paint.box(Transform3D(Basis(Vector3.UP, t), TOWER + Vector3(cos(t) * 0.99, 9.91, -sin(t) * 0.99)), Vector3(0.06, 1.04, 0.06), WHITE)
	glow.loft(Transform3D(Basis.IDENTITY, TOWER), [[9.42, 0.0], [9.42, 0.16], [9.5, 0.28], [9.62, 0.25], [9.68, 0.36], [9.85, 0.42], [10.0, 0.36], [10.06, 0.25], [10.18, 0.28], [10.26, 0.16], [10.26, 0.0]], 16, Color(1.0, 0.78, 0.42, 0.85))
	paint.prism(TOWER, [[10.4, 1.02], [10.42, 1.16], [10.52, 1.2], [10.56, 1.08]], 8, WHITE)
	# Copper, brown where the rain runs and green where it stays.
	var copper := Color("86523a")
	var green := Color("5f8273")
	paint.loft(Transform3D(Basis.IDENTITY, TOWER), [[10.5, 1.26], [10.56, 1.24], [10.7, 1.12], [10.92, 0.92], [11.12, 0.66], [11.27, 0.36], [11.36, 0.17], [11.5, 0.13], [11.52, 0.0]], 16,
			[green, green, copper.lerp(green, 0.55), copper, copper, copper.lerp(green, 0.25), green, green, green])
	for k in 8:
		var t := TAU * (k + 0.5) / 8.0
		var d := Vector3(cos(t), 0.0, -sin(t))
		paint.tube([TOWER + d * 1.25 + Vector3.UP * 10.57, TOWER + d * 0.94 + Vector3.UP * 10.93, TOWER + d * 0.67 + Vector3.UP * 11.13, TOWER + d * 0.16 + Vector3.UP * 11.37], [0.025, 0.025, 0.025, 0.02], 5, copper.darkened(0.25))
	paint.ball(Transform3D(Basis.IDENTITY, TOWER + Vector3.UP * 11.62), Vector3.ONE * 0.14, Color("c89b4a"))
	paint.box(Transform3D(Basis.IDENTITY, TOWER + Vector3.UP * 12.05), Vector3(0.03, 0.8, 0.03), IRON)
	paint.box(Transform3D(Basis(Vector3.UP, 0.5), TOWER + Vector3.UP * 12.15), Vector3(0.72, 0.03, 0.02), IRON)
	paint.box(Transform3D(Basis(Vector3.UP, 0.5), TOWER + Basis(Vector3.UP, 0.5) * Vector3(-0.28, 12.15, 0.0)), Vector3(0.2, 0.2, 0.015), IRON)


# ---------- along the walk ----------

## A bench in the arm of a low curved wall. The sitter looks along +Z, 0.45 above `at`.
static func _alcove(flags: Kit, wood: Kit, at: Vector3, rng: RandomNumberGenerator) -> void:
	var line: Array = []
	for i in 7:
		var t := lerpf(-1.0, 1.0, i / 6.0)
		line.append(at + Vector3(t * 1.42, 0.0, -0.52 + 0.62 * pow(absf(t), 2.4)))
	for i in 6:
		var a: Vector3 = line[i]
		var b: Vector3 = line[i + 1]
		var way := Basis(Vector3.UP, atan2(-(b.z - a.z), b.x - a.x))
		flags.box(Transform3D(way, (a + b) * 0.5 + Vector3.UP * 0.37), Vector3(a.distance_to(b) + 0.09, 0.8, 0.26), STONE.darkened(0.05 * (i % 2)), false)
		flags.box(Transform3D(way, (a + b) * 0.5 + Vector3.UP * 0.8), Vector3(a.distance_to(b) + 0.13, 0.07, 0.34), COPING, false)
	for x in [-0.72, 0.72]: flags.box(Transform3D(Basis.IDENTITY, at + Vector3(x, 0.18, 0.0)), Vector3(0.24, 0.42, 0.42), COPING.darkened(0.08), false)
	for i in 4: wood.box(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.42, -0.21 + i * 0.14)), Vector3(1.9, 0.06, 0.125), TIMBER.lightened(rng.randf_range(0.0, 0.15)))
	for h in [0.6, 0.76]: wood.box(Transform3D(Basis(Vector3.RIGHT, -0.14), at + Vector3(0.0, h, -0.33 - (h - 0.6) * 0.14)), Vector3(1.7, 0.12, 0.04), TIMBER.lightened(rng.randf_range(0.0, 0.15)))


## The plaque stands by the ramp, where the road can read it, and three old longboards beside it.
static func _heritage(root: Node3D, flags: Kit, paint: Kit, wood: Kit) -> void:
	var at := Vector3(7.1, DECK, 8.5)
	flags.box(Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.63), Vector3(3.0, 1.36, 0.42), STONE, false)
	flags.box(Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.36), Vector3(3.16, 0.1, 0.56), COPING, false)
	paint.box(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.9, -0.215)), Vector3(2.76, 0.66, 0.04), Color("b08a4e"))
	paint.box(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.9, -0.225)), Vector3(2.68, 0.58, 0.04), Color("3b3226"))
	Kit.words(root, "WEST CLIFF DRIVE · STEAMER LANE", at + Vector3(0.0, 1.0, -0.249), PI, 0.2, Color("f2dda6"), 2.5)
	Kit.words(root, "Santa Cruz surfing since 1885", at + Vector3(0.0, 0.76, -0.249), PI, 0.11, Color("d9c69a"), 2.2)
	var boards := [[Color("d9a35c"), Color("7a3f22"), 1.5], [Color("efe3c4"), Color("b8402f"), 1.38], [Color("5fa7a8"), Color("f1ead6"), 1.44]]
	for i in 3:
		var tall: float = boards[i][2]
		var stand := Transform3D(Basis(Vector3.RIGHT, 0.1), at + Vector3(2.35 + i * 0.74, tall + 0.06, 0.1))
		paint.loft(stand, [[-tall, 0.0, 0.0], [-tall * 0.98, 0.1, 0.014], [-tall * 0.85, 0.2, 0.03], [-tall * 0.45, 0.275, 0.042], [0.0, 0.29, 0.045], [tall * 0.45, 0.27, 0.04], [tall * 0.8, 0.175, 0.03], [tall * 0.95, 0.075, 0.016], [tall, 0.0, 0.0]], 14, boards[i][0])
		for z in [-0.046, 0.046]: paint.box(stand * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z)), Vector3(0.05, tall * 1.1, 0.006), boards[i][1])
	for h in [0.42, 1.25]: wood.box(Transform3D(Basis.IDENTITY, at + Vector3(3.09, h, 0.42 if h < 1.0 else 0.48)), Vector3(2.5, 0.1, 0.08), TIMBER)
	for x in [1.9, 4.28]: wood.box(Transform3D(Basis.IDENTITY, at + Vector3(x, 0.68, 0.5)), Vector3(0.12, 1.4, 0.12), TIMBER.darkened(0.15))


static func _lamp(paint: Kit, glow: Kit, x: float, z: float, ground_y: Callable) -> void:
	var foot := float(ground_y.call(x, z)) - 1.0
	paint.box(Transform3D(Basis.IDENTITY, Vector3(x, (foot + DECK + 0.1) * 0.5, z)), Vector3(0.3, DECK + 0.1 - foot, 0.3), COPING)
	var at := Transform3D(Basis.IDENTITY, Vector3(x, DECK, z))
	paint.loft(at, [[0.1, 0.11], [0.2, 0.075], [0.86, 0.06], [0.9, 0.11], [0.92, 0.0]], 10, IRON)
	glow.loft(at, [[0.92, 0.07], [1.0, 0.1], [1.1, 0.1], [1.16, 0.07]], 10, Color(1.0, 0.74, 0.42, 0.12))
	paint.loft(at, [[1.15, 0.0], [1.15, 0.16], [1.2, 0.13], [1.27, 0.04], [1.32, 0.0]], 10, IRON)


## One of those telescopes that eat quarters, pointed at the break.
static func _viewer(paint: Kit, at: Vector3) -> void:
	var blue := Color("4d7180")
	paint.loft(Transform3D(Basis.IDENTITY, at), [[0.0, 0.2], [0.05, 0.19], [0.08, 0.06], [0.98, 0.05], [1.02, 0.1], [1.05, 0.0]], 12, blue.darkened(0.2))
	paint.tube([at + Vector3(0.0, 1.17, -0.24), at + Vector3(0.0, 1.17, -0.18), at + Vector3(0.0, 1.17, 0.14), at + Vector3(0.0, 1.17, 0.22)], [0.07, 0.15, 0.17, 0.12], 12, blue)
	for x in [-0.065, 0.065]:
		paint.tube([at + Vector3(x, 1.18, 0.18), at + Vector3(x, 1.18, 0.31)], [0.05, 0.055], 10, Color("c6ccca"))
		paint.ball(Transform3D(Basis.IDENTITY, at + Vector3(x, 1.18, 0.3)), Vector3(0.048, 0.048, 0.02), Color("1b2428"), 8, 4)


static func _planter(flags: Kit, leaf: Kit, x: float, z: float, ground_y: Callable, rng: RandomNumberGenerator) -> void:
	var foot := minf(float(ground_y.call(x, z)), DECK) - 1.0
	flags.prism(Vector3(x, 0.0, z), [[foot, 0.98], [DECK + 0.4, 0.98]], 10, STONE)
	flags.prism(Vector3(x, 0.0, z), [[DECK + 0.4, 0.98], [DECK + 0.4, 1.06], [DECK + 0.48, 1.06], [DECK + 0.48, 0.78], [DECK + 0.36, 0.78]], 10, COPING)
	flags.prism(Vector3(x, 0.0, z), [[DECK + 0.38, 0.8], [DECK + 0.42, 0.0]], 10, Color("54452f"))
	# Ice plant and a few poppies.
	for i in 34:
		var a := rng.randf() * TAU
		var p := Vector3(x, DECK + 0.42, z) + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.38, 0.84)
		_blade(leaf, p, Vector3(cos(a), rng.randf_range(0.5, 1.4), sin(a)).normalized(), rng.randf_range(0.14, 0.3), 0.07, Color("7f9455").lerp(Color("5f7a45"), rng.randf()))
		if i % 4 == 0: leaf.ball(Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.16), Vector3(0.045, 0.025, 0.045), Color("e0782c") if i % 8 else Color("c9568f"), 6, 4)


static func _blade(leaf: Kit, at: Vector3, way: Vector3, long: float, wide: float, tone: Color) -> void:
	var side := way.cross(Vector3.UP)
	side = (side if side.length_squared() > 0.001 else Vector3.RIGHT).normalized() * wide * 0.5
	var first := leaf.corner(at - side, Vector3.UP, tone.darkened(0.35), Vector2.ZERO)
	leaf.corner(at + side, Vector3.UP, tone.darkened(0.35), Vector2.ZERO)
	leaf.corner(at + way * long, Vector3.UP, tone, Vector2.ZERO)
	leaf.index.append_array(PackedInt32Array([first, first + 2, first + 1]))


## A palm that leans with the wind. `at` is the ground it grows from.
static func _palm(bark: Kit, leaf: Kit, at: Vector3, tall: float, rng: RandomNumberGenerator) -> void:
	var line: Array = []
	var girth: Array = []
	var tones: Array = []
	for i in 15:
		var t := i / 14.0
		line.append(at + Vector3.UP * lerpf(-1.0, tall, t) + WIND * 1.35 * t * t)
		girth.append(lerpf(0.25, 0.145, sqrt(t)) * (1.0 + 0.06 * (i % 2)))
		tones.append(Color("8a7862").lerp(Color("6f5f4c"), 0.6 * (i % 2)))
	girth[-1] = 0.2
	bark.tube(line, girth, 10, tones, 0.05)
	var head: Vector3 = line[-1]
	for i in 34:
		var dead := i >= 26
		var a := i * 2.39996 + rng.randf_range(-0.15, 0.15)
		var out := Vector3(cos(a), 0.0, sin(a))
		# The wind lays the fronds over to the lee.
		out = (out + WIND * 0.35).normalized()
		var lift := rng.randf_range(-1.3, -0.95) if dead else lerpf(1.15, -0.45, i / 25.0)
		var long := rng.randf_range(1.0, 1.4) if dead else rng.randf_range(1.9, 2.5)
		var tone := Color("9a7d50") if dead else Color("4e7038").lerp(Color("7c8f46"), rng.randf())
		_frond(leaf, head, out, lift, long, tone)


static func _frond(leaf: Kit, from: Vector3, out: Vector3, lift: float, long: float, tone: Color) -> void:
	var across := out.cross(Vector3.UP)
	var steps := 9
	var p := from
	for i in steps:
		var t := float(i) / steps
		var tilt := lift - 1.5 * t * t
		var way := out * cos(tilt) + Vector3.UP * sin(tilt)
		var next := p + way * long / steps
		var up := across.cross(way).normalized()
		var wide := long * 0.27 * sin(PI * clampf(t * 0.86 + 0.14, 0.0, 1.0))
		for side in [-1.0, 1.0]:
			for half in 2:
				var root := p.lerp(next, half * 0.5)
				var tip: Vector3 = root + (across * side + way * 0.75 - up * 0.3).normalized() * wide
				var n: Vector3 = (up + across * side * 0.35).normalized()
				var first := leaf.corner(root, n, tone.darkened(0.3), Vector2.ZERO)
				leaf.corner(root + way * long * 0.045, n, tone.darkened(0.22), Vector2.ZERO)
				leaf.corner(tip, n, tone, Vector2.ZERO)
				leaf.index.append_array(PackedInt32Array([first, first + 2, first + 1]))
		p = next

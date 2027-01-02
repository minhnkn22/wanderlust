extends RefCounted
## Gorda's general store on the inland shelf beside Highway 1: redwood boards, a tin roof, a porch with a counter window, a deck with two picnic
## tables, and the turnoff sign for King City. x runs north along the highway, y up from the shoulder, z inland.
##
## Drawn with the pier's material and its `Kit` (malibu_pier_visual.gd). attractions/gorda.json has the floors, walls and words that belong to this.
## The same store stands on two grounds: the detailed stretch, nearly flat, and the survey profile, where the hill rises into its back wall.

const Boards := preload("res://story/places/attractions/malibu_pier_visual.gd")
const Kit := Boards.Kit

const PAINT := 0
const GLASS := 2
const LAMP := 3
const REDWOOD := ["7c4b36", "6f4230", "84523b", "754a38", "8a5a43"]
const OLD := ["6d5848", "63503f", "75604e", "695545"]
const BEAM := "5f3d2c"
const TRIM := "e6dcc2"
const GREEN := "2f5d45"
const TIN := "6f7772"
const BULB := "ffe3b0"
const DARK := "2d2824"
## The shader keeps its own lamplight, siding and tides for heights from the sea to 5.2 m over the pier's planks. This stands above all that.
const LIFT := 10.0

const DECK_Y := 0.35
const PORCH_Y := 0.70
const RAMP_Y := 0.17 # the foot of the ramp: clears roadside grass tufts while remaining well within walker step height
const WAY0 := -2.2 # both sides of the ramp and the step
const WAY1 := 1.0
# The store: x and z of its walls, the eaves and the ridge.
const X0 := -5.2
const X1 := 3.0
const Z0 := 6.4
const Z1 := 13.4
const EAVE := 3.85
const RIDGE := 5.75
const MID := (X0 + X1) * 0.5


static func build(root: Node3D, cfg: Dictionary, ground_y: Callable) -> Array:
	var look := Boards.material()
	var words: Dictionary = cfg.get("signs", {})
	# Under a floor the ground may be told as that floor. What lies before its edge is lower, so the deeper of both is taken.
	var foot := func(x: float, z: float) -> float:
		return minf(0.0, minf(float(ground_y.call(x, z)), minf(float(ground_y.call(x, -0.6)), float(ground_y.call(x, 0.9))))) - 0.8
	var store := Kit.new()
	_walls(store, foot)
	_roof(store)
	_porch(store, foot)
	store.letters(str(words.get("store", "GORDA · BIG SUR")), _facing(Vector3(MID, 4.36, Z0 - 0.143)), 3.9, 0.36, TRIM)
	store.stand(root, "Store", look, 600.0, true, LIFT)
	var deck := Kit.new()
	_deck(deck, foot)
	_turnoff(deck, ground_y, words)
	deck.stand(root, "Deck", look, 450.0, true, LIFT)
	var small := Kit.new()
	_wares(small, words)
	small.stand(root, "Wares", look, 110.0, false, LIFT)
	return [look]


# Letters for somebody who comes from the highway.
static func _facing(at: Vector3) -> Transform3D: return Transform3D(Basis(Vector3.UP, PI), at)


static func _eave_at(x: float) -> float: return lerpf(RIDGE, EAVE, absf(x - MID) / (X1 - MID))


# Boards upright with a batten over each joint, down into the ground.
static func _walls(kit: Kit, foot: Callable) -> void:
	for z: float in [Z0, Z1]:
		var out := Vector3(0, 0, -1 if z == Z0 else 1)
		var count := 24
		for i in count:
			var a := lerpf(X0, X1, i / float(count))
			var b := lerpf(X0, X1, (i + 1) / float(count))
			var low: float = foot.call(a, z)
			kit.quad(Vector3(a, low, z), Vector3(b, low, z), Vector3(b, _eave_at(b), z), Vector3(a, _eave_at(a), z), REDWOOD[(i * 7 + i / 4) % REDWOOD.size()], PAINT, out)
			if i and z == Z0: kit.quad(Vector3(a - 0.03, PORCH_Y, z + out.z * 0.02), Vector3(a + 0.03, PORCH_Y, z + out.z * 0.02), Vector3(a + 0.03, _eave_at(a), z + out.z * 0.02), Vector3(a - 0.03, _eave_at(a), z + out.z * 0.02), BEAM, PAINT, out)
	for x: float in [X0, X1]:
		var out := Vector3(-1 if x == X0 else 1, 0, 0)
		var count := 20
		for i in count:
			var a := lerpf(Z0, Z1, i / float(count))
			var b := lerpf(Z0, Z1, (i + 1) / float(count))
			var low: float = foot.call(x, a)
			kit.quad(Vector3(x, low, a), Vector3(x, low, b), Vector3(x, EAVE, b), Vector3(x, EAVE, a), REDWOOD[(i * 5 + i / 3) % REDWOOD.size()], PAINT, out)
			if i: kit.quad(Vector3(x + out.x * 0.02, low, a - 0.03), Vector3(x + out.x * 0.02, low, a + 0.03), Vector3(x + out.x * 0.02, EAVE, a + 0.03), Vector3(x + out.x * 0.02, EAVE, a - 0.03), BEAM, PAINT, out)
		for z: float in [Z0, Z1]: kit.box_between(Vector3(x - 0.08, float(foot.call(x, z)), z - 0.08), Vector3(x + 0.08, EAVE, z + 0.08), BEAM)
	# A window with a green frame on the side towards whoever comes from the south.
	_window(kit, Transform3D(Basis(Vector3.UP, PI * 1.5), Vector3(X0 - 0.01, 2.55, 9.4)), 1.5, 1.1, 3, 2)
	# The shop front: a door, the counter window and a window full of wares.
	_window(kit, _facing(Vector3(-0.65, 2.4, Z0 - 0.01)), 2.9, 1.2, 6, 2)
	_window(kit, _facing(Vector3(2.15, 2.4, Z0 - 0.01)), 1.15, 1.2, 3, 3)
	kit.box_between(Vector3(-3.95, PORCH_Y, Z0 - 0.06), Vector3(-2.75, 2.98, Z0), TRIM)
	kit.box_between(Vector3(-3.83, PORCH_Y, Z0 - 0.09), Vector3(-2.87, 2.87, Z0), GREEN)
	_window(kit, _facing(Vector3(-3.35, 2.24, Z0 - 0.09)), 0.62, 0.95, 2, 3)
	kit.box_between(Vector3(-3.68, 0.95, Z0 - 0.105), Vector3(-3.02, 1.5, Z0), "264c39")
	kit.pole(Vector3(-2.97, 1.68, Z0 - 0.09), Vector3(-2.97, 1.68, Z0 - 0.15), 0.035, 0.035, "b98d4a", 8)
	# The name on a plank over the porch, in a frame.
	kit.box_between(Vector3(MID - 2.2, 4.03, Z0 - 0.12), Vector3(MID + 2.2, 4.69, Z0), BEAM)
	kit.box_between(Vector3(MID - 2.12, 4.1, Z0 - 0.14), Vector3(MID + 2.12, 4.62, Z0), "4a2d20")
	for x: float in [-1.4, 1.4]:
		kit.beam(Vector3(MID + x, 4.98, Z0), Vector3(MID + x, 5.02, Z0 - 0.55), 0.03, 0.03, DARK)
		kit.pole(Vector3(MID + x, 5.02, Z0 - 0.55), Vector3(MID + x, 4.88, Z0 - 0.55), 0.05, 0.15, GREEN, 10)
		kit.pole(Vector3(MID + x, 4.9, Z0 - 0.55), Vector3(MID + x, 4.84, Z0 - 0.55), 0.05, 0.04, BULB, 8, LAMP)


# Panes, bars and frame, which look along +Z of `at`.
static func _window(kit: Kit, at: Transform3D, wide: float, high: float, columns: int, rows: int) -> void:
	var w := wide * 0.5
	var h := high * 0.5
	kit.quad(at * Vector3(-w, -h, 0.02), at * Vector3(w, -h, 0.02), at * Vector3(w, h, 0.02), at * Vector3(-w, h, 0.02), TRIM, GLASS, at.basis.z)
	for x: float in [-w, w]: kit.box(at * Vector3(x, 0, 0.025), Vector3(0.1, high + 0.1, 0.07), TRIM, PAINT, at.basis)
	for y: float in [-h, h]: kit.box(at * Vector3(0, y, 0.025), Vector3(wide + 0.1, 0.1, 0.07), TRIM, PAINT, at.basis)
	for i in range(1, columns): kit.box(at * Vector3(lerpf(-w, w, i / float(columns)), 0, 0.03), Vector3(0.035, high, 0.03), TRIM, PAINT, at.basis)
	for i in range(1, rows): kit.box(at * Vector3(0, lerpf(-h, h, i / float(rows)), 0.03), Vector3(wide, 0.035, 0.03), TRIM, PAINT, at.basis)


# Corrugated tin: folds run down the slope. `a` to `b` is the upper edge, `c` to `d` the lower one below it.
static func _tin(kit: Kit, a: Vector3, b: Vector3, d: Vector3, c: Vector3) -> void:
	var count := ceili(a.distance_to(b) / 0.16)
	var up := (b - a).cross(c - a).normalized()
	if up.y < 0.0: up = -up
	for i in count:
		var t := i / float(count)
		var s := (i + 1) / float(count)
		var p := up * (0.028 if i % 2 else 0.0)
		var q := up * (0.0 if i % 2 else 0.028)
		# A few sheets have begun to rust.
		var tone: String = TIN if (i / 5 * 13) % 7 else "7a5442"
		kit.sheet(a.lerp(b, t) + p, a.lerp(b, s) + q, c.lerp(d, s) + q, c.lerp(d, t) + p, tone)


static func _roof(kit: Kit) -> void:
	var z0 := Z0 - 0.45
	var z1 := Z1 + 0.3
	var out := 0.28
	var fall := (RIDGE - EAVE) / (X1 - MID)
	var top := Vector3(MID, RIDGE + 0.07, 0)
	for side: float in [-1.0, 1.0]:
		var low := Vector3(MID + side * (X1 - MID + out), EAVE - out * fall + 0.07, 0)
		_tin(kit, top + Vector3(0, 0, z0), top + Vector3(0, 0, z1), low + Vector3(0, 0, z1), low + Vector3(0, 0, z0))
		for z: float in [z0 + 0.03, z1 - 0.03]: kit.beam(top + Vector3(0, -0.13, z), low + Vector3(0, -0.13, z), 0.05, 0.2, TRIM)
		kit.beam(low + Vector3(0, -0.06, z0), low + Vector3(0, -0.06, z1), 0.05, 0.13, TRIM)
	kit.beam(top + Vector3(0, 0.03, z0), top + Vector3(0, 0.03, z1), 0.3, 0.05, "757c77")
	# A stove pipe.
	kit.pole(Vector3(1.4, 4.4, 10.6), Vector3(1.4, 6.3, 10.6), 0.11, 0.11, "4d4a46", 10)
	kit.pole(Vector3(1.4, 6.3, 10.6), Vector3(1.4, 6.48, 10.6), 0.2, 0.03, "4d4a46", 10)


const POSTS := [-5.05, -2.8, 1.2, 2.85]


static func _porch(kit: Kit, foot: Callable) -> void:
	# Its floor, whose boards run out from the wall.
	var x := X0
	var i := 0
	while x < X1 - 0.01:
		var b := minf(x + 0.205, X1)
		kit.quad(Vector3(x, PORCH_Y, 3.97), Vector3(b - 0.012, PORCH_Y, 3.97), Vector3(b - 0.012, PORCH_Y, Z0), Vector3(x, PORCH_Y, Z0), OLD[(i * 3) % OLD.size()], PAINT, Vector3.UP)
		x = b
		i += 1
	_shade(kit, Rect2(X0, 4.0, X1 - X0, Z0 - 4.0), PORCH_Y)
	_skirt(kit, Vector2(X0, 4.0), Vector2(X1, 4.0), PORCH_Y, foot, Vector3.FORWARD)
	_skirt(kit, Vector2(X0, 4.0), Vector2(X0, Z0), PORCH_Y, foot, Vector3.LEFT)
	_skirt(kit, Vector2(X1, 4.0), Vector2(X1, Z0), PORCH_Y, foot, Vector3.RIGHT)
	# The step between deck and porch.
	kit.box_between(Vector3(WAY0, DECK_Y, 3.68), Vector3(WAY1, 0.525, 4.0), OLD[2])
	# Posts, the beam over them, braces, and the lean-to of tin.
	for px: float in POSTS:
		kit.box_between(Vector3(px - 0.08, PORCH_Y, 4.06), Vector3(px + 0.08, 3.0, 4.22), BEAM)
		for side: float in [-1.0, 1.0]:
			if px + side * 0.5 < X0 or px + side * 0.5 > X1: continue
			kit.beam(Vector3(px, 2.45, 4.14), Vector3(px + side * 0.5, 2.96, 4.14), 0.08, 0.08, BEAM)
	kit.box_between(Vector3(X0 - 0.1, 2.96, 4.05), Vector3(X1 + 0.1, 3.18, 4.23), BEAM)
	_tin(kit, Vector3(X0 - 0.2, 3.72, Z0), Vector3(X1 + 0.2, 3.72, Z0), Vector3(X1 + 0.2, 3.14, 3.68), Vector3(X0 - 0.2, 3.14, 3.68))
	for k in 9:
		var rx := lerpf(X0 - 0.1, X1 + 0.1, k / 8.0)
		kit.beam(Vector3(rx, 3.64, Z0), Vector3(rx, 3.08, 3.74), 0.06, 0.1, BEAM)
	kit.box_between(Vector3(X0 - 0.2, 3.0, 3.66), Vector3(X1 + 0.2, 3.12, 3.7), TRIM)
	# Rails to both sides of the steps.
	for pair: Array in [[POSTS[0], POSTS[1]], [POSTS[2], POSTS[3]]]:
		for y: float in [0.85, 1.55]: kit.beam(Vector3(pair[0], y, 4.14), Vector3(pair[1], y, 4.14), 0.07, 0.07, BEAM)
		var count := roundi((pair[1] - pair[0]) / 0.22)
		for k in range(1, count):
			var bx := lerpf(pair[0], pair[1], k / float(count))
			kit.box_between(Vector3(bx - 0.018, 0.85, 4.122), Vector3(bx + 0.018, 1.55, 4.158), BEAM)
	# The counter under its window, and green and cream canvas over it.
	kit.box_between(Vector3(-2.2, 1.7, Z0 - 0.4), Vector3(0.9, 1.76, Z0), "a06f48")
	for bx: float in [-2.0, -0.65, 0.7]: kit.beam(Vector3(bx, 1.69, Z0 - 0.34), Vector3(bx, 1.35, Z0 - 0.03), 0.05, 0.05, BEAM)
	var stripes := 13
	for k in stripes:
		var a := lerpf(-2.3, 1.0, k / float(stripes))
		var b := lerpf(-2.3, 1.0, (k + 1) / float(stripes))
		var tone: String = "ede3c8" if k % 2 else "3a7053"
		kit.sheet(Vector3(a, 3.28, Z0 - 0.02), Vector3(b, 3.28, Z0 - 0.02), Vector3(b, 2.95, Z0 - 0.72), Vector3(a, 2.95, Z0 - 0.72), tone)
		kit.sheet(Vector3(a, 2.95, Z0 - 0.72), Vector3(b, 2.95, Z0 - 0.72), Vector3(b - 0.05, 2.8, Z0 - 0.72), Vector3(a + 0.05, 2.8, Z0 - 0.72), tone)
	# Lanterns beside the door and the window.
	for lx: float in [-4.2, -2.5, 1.3]:
		kit.box(Vector3(lx, 2.55, Z0 - 0.14), Vector3(0.13, 0.22, 0.13), BULB, LAMP)
		kit.box(Vector3(lx, 2.69, Z0 - 0.14), Vector3(0.2, 0.05, 0.2), DARK)
		kit.box(Vector3(lx, 2.42, Z0 - 0.14), Vector3(0.17, 0.03, 0.17), DARK)
		kit.beam(Vector3(lx, 2.72, Z0), Vector3(lx, 2.72, Z0 - 0.14), 0.03, 0.03, DARK)


# What one sees between the boards of a floor: shade, not the lit ground.
static func _shade(kit: Kit, area: Rect2, top: float) -> void:
	var a := area.position
	var b := area.end
	kit.quad(Vector3(a.x, top - 0.03, a.y), Vector3(b.x, top - 0.03, a.y), Vector3(b.x, top - 0.03, b.y), Vector3(a.x, top - 0.03, b.y), DARK, PAINT, Vector3.UP)


# Upright boards from a floor's edge into the ground.
static func _skirt(kit: Kit, from: Vector2, to: Vector2, top: float, foot: Callable, out: Vector3) -> void:
	var count := maxi(1, roundi(from.distance_to(to) / 0.45))
	for i in count:
		var a := from.lerp(to, i / float(count))
		var b := from.lerp(to, (i + 1) / float(count))
		var low := minf(foot.call(a.x, a.y), foot.call(b.x, b.y))
		kit.quad(Vector3(a.x, low, a.y), Vector3(b.x, low, b.y), Vector3(b.x, top - 0.1, b.y), Vector3(a.x, top - 0.1, a.y), ["5d4a3c", "665244", "544236"][i % 3], PAINT, out)
	var mid := (from + to) * 0.5
	kit.beam(Vector3(from.x, top - 0.06, from.y) + out * 0.015, Vector3(to.x, top - 0.06, to.y) + out * 0.015, 0.05, 0.115, BEAM)


const D0 := Vector2(-4.2, 1.2) # the deck: x and z of its corners. Beside the porch it reaches back to BACK.
const D1 := Vector2(9.0, 4.0)
const BACK := 4.6


static func _deck(kit: Kit, foot: Callable) -> void:
	var z := D0.y
	var i := 0
	while z < BACK - 0.01:
		var b := minf(z + 0.17, BACK)
		# Each row is laid of three boards whose joints do not meet.
		var cuts := [D0.x if z < D1.y - 0.02 else X1, 0.0 + 1.3 * (i % 3), 4.6 + 1.1 * ((i + 1) % 3), D1.x]
		for k in 3:
			if cuts[k + 1] - cuts[k] < 0.05: continue
			kit.quad(Vector3(cuts[k], DECK_Y, z), Vector3(cuts[k + 1] - 0.01, DECK_Y, z), Vector3(cuts[k + 1] - 0.01, DECK_Y, b - 0.012), Vector3(cuts[k], DECK_Y, b - 0.012), OLD[(i * 5 + k * 3) % OLD.size()], PAINT, Vector3.UP)
		z = b
		i += 1
	_shade(kit, Rect2(D0.x, D0.y, D1.x - D0.x, D1.y - D0.y), DECK_Y)
	_shade(kit, Rect2(X1, D1.y, D1.x - X1, BACK - D1.y), DECK_Y)
	_skirt(kit, D0, Vector2(D1.x, D0.y), DECK_Y, foot, Vector3.FORWARD)
	_skirt(kit, D0, Vector2(D0.x, D1.y), DECK_Y, foot, Vector3.LEFT)
	_skirt(kit, Vector2(D1.x, D0.y), Vector2(D1.x, BACK), DECK_Y, foot, Vector3.RIGHT)
	_skirt(kit, Vector2(X1, BACK), Vector2(D1.x, BACK), DECK_Y, foot, Vector3.BACK)
	# A ramp of planks from the shoulder, as wide as the steps.
	for k in 7:
		var a := lerpf(-0.3, 1.2, k / 7.0)
		var b := lerpf(-0.3, 1.2, (k + 1) / 7.0)
		var low := lerpf(RAMP_Y, DECK_Y, k / 7.0)
		var high := lerpf(RAMP_Y, DECK_Y, (k + 1) / 7.0)
		kit.quad(Vector3(WAY0, low, a), Vector3(WAY1, low, a), Vector3(WAY1, high, b - 0.012), Vector3(WAY0, high, b - 0.012), OLD[(k * 3 + 1) % OLD.size()], PAINT, Vector3.UP)
	for x: float in [WAY0, WAY1]:
		kit.quad(Vector3(x, -0.9, -0.3), Vector3(x, -0.9, 1.2), Vector3(x, DECK_Y - 0.01, 1.2), Vector3(x, RAMP_Y - 0.01, -0.3), BEAM, PAINT, Vector3(signf(x), 0, 0))
	kit.quad(Vector3(WAY0, -0.9, -0.3), Vector3(WAY1, -0.9, -0.3), Vector3(WAY1, RAMP_Y, -0.3), Vector3(WAY0, RAMP_Y, -0.3), BEAM, PAINT, Vector3.FORWARD)
	# A low rail before the tables. One looks over it, at the sea.
	var rail := [Vector3(2.9, DECK_Y, 1.28), Vector3(4.9, DECK_Y, 1.28), Vector3(6.9, DECK_Y, 1.28), Vector3(8.92, DECK_Y, 1.28), Vector3(8.92, DECK_Y, 2.95), Vector3(8.92, DECK_Y, 4.52)]
	for k in rail.size():
		kit.box_between(rail[k] - Vector3(0.06, 0.02, 0.06), rail[k] + Vector3(0.06, 0.74, 0.06), BEAM)
		if k: for y: float in [0.34, 0.68]: kit.beam(rail[k - 1] + Vector3.UP * y, rail[k] + Vector3.UP * y, 0.05, 0.11, REDWOOD[k % 5])
	# Two tables with a bench on both sides.
	for x: float in [4.6, 7.4]:
		var at := Vector3(x, DECK_Y, 2.35)
		for k in 5: kit.box(at + Vector3(0, 0.74, -0.32 + k * 0.16), Vector3(1.85, 0.045, 0.148), REDWOOD[k])
		for side: float in [-1.0, 1.0]:
			for k in 2: kit.box(at + Vector3(0, 0.43, side * (0.66 + k * 0.15)), Vector3(1.85, 0.045, 0.14), REDWOOD[k + 1])
			kit.beam(at + Vector3(side * 0.66, 0.43, -0.78), at + Vector3(side * 0.66, 0.43, 0.78), 0.06, 0.09, BEAM)
			for way: float in [-1.0, 1.0]: kit.beam(at + Vector3(side * 0.66, 0.0, way * 0.62), at + Vector3(side * 0.66, 0.72, way * 0.2), 0.07, 0.09, BEAM)
	# A pole at the far corner that holds the string of bulbs.
	kit.box_between(Vector3(8.85, DECK_Y, 4.45), Vector3(8.99, 3.5, 4.59), BEAM)
	kit.string(Vector3(8.92, 3.42, 4.52), Vector3(X1 + 0.15, 3.1, 3.7), 0.3, 9)
	# Half barrels of sage at both front corners.
	for at: Vector3 in [Vector3(-3.75, DECK_Y, 1.65), Vector3(2.3, DECK_Y, 1.65)]:
		kit.pole(at, at + Vector3.UP * 0.4, 0.24, 0.29, OLD[1], 12)
		for y: float in [0.1, 0.3]: kit.pole(at + Vector3.UP * y, at + Vector3.UP * (y + 0.04), 0.262 + y * 0.1, 0.264 + y * 0.1, DARK, 12)
		for k in 22:
			var turn := k * 2.399
			var lean := Vector3(cos(turn), 0, sin(turn)) * (0.1 + 0.012 * k)
			var side := Vector3(-sin(turn), 0, cos(turn)) * 0.035
			var base := at + Vector3.UP * 0.38 + lean * 0.5
			var tip := base + lean * 0.8 + Vector3.UP * (0.42 - 0.008 * k)
			kit.sheet(base - side, base + side, tip + side * 0.3, tip - side * 0.3, ["6f7f5c", "81906a", "5f704f"][k % 3])


## The turnoff, north of the store. It faces whoever drives north, and its arrow points inland, to their right.
static func _turnoff(kit: Kit, ground_y: Callable, words: Dictionary) -> void:
	var middle := Vector3(14.0, 0.0, 2.9)
	# Right for the reader is inland. Turned a little to the lane.
	var at := Transform3D(Basis(Vector3.UP, -PI * 0.5 - 0.16), middle)
	var base := float(ground_y.call(middle.x, middle.z))
	at.origin.y = base
	for side: float in [-1.0, 1.0]:
		var p := at * Vector3(side * 1.72, 0, 0)
		var low := minf(base, float(ground_y.call(p.x, p.z))) - 0.8
		kit.box(Vector3(p.x, (low + base + 3.75) * 0.5, p.z), Vector3(0.2, base + 3.75 - low, 0.2), BEAM, PAINT, at.basis)
		kit.pole(Vector3(p.x, low, p.z), Vector3(p.x, maxf(base, low + 0.8) + 0.32, p.z), 0.42, 0.26, "8a857c", 7)
		kit.beam(at * Vector3(side * 1.72, 3.05, 0), at * Vector3(side * 1.2, 3.58, 0), 0.1, 0.1, BEAM)
	kit.box(at * Vector3(0, 3.68, 0), Vector3(4.1, 0.2, 0.24), BEAM, PAINT, at.basis)
	kit.box(at * Vector3(0, 2.62, 0), Vector3(3.26, 1.5, 0.05), "f1f1ea", PAINT, at.basis)
	kit.box(at * Vector3(0, 2.62, 0.006), Vector3(3.16, 1.4, 0.05), "0b5d3b", PAINT, at.basis)
	kit.box(at * Vector3(0, 1.8, 0), Vector3(3.3, 0.14, 0.1), BEAM, PAINT, at.basis)
	var rows := str(words.get("turnoff", "KING CITY\nSUPERCHARGER")).split("\n")
	kit.letters(rows[0], at * Transform3D(Basis.IDENTITY, Vector3(-1.38, 2.94, 0.034)), 2.3, 0.36, "f4f4ee", -1)
	if rows.size() > 1: kit.letters(rows[1], at * Transform3D(Basis.IDENTITY, Vector3(-1.38, 2.3, 0.034)), 2.1, 0.3, "f4f4ee", -1)
	# The arrow: a shaft and a head.
	var to := at * Transform3D(Basis.IDENTITY, Vector3(1.12, 2.3, 0.034))
	kit.quad(to * Vector3(-0.27, -0.045, 0), to * Vector3(0.1, -0.045, 0), to * Vector3(0.1, 0.045, 0), to * Vector3(-0.27, 0.045, 0), "f4f4ee", PAINT, at.basis.z)
	kit.quad(to * Vector3(0.05, -0.17, 0), to * Vector3(0.3, 0, 0), to * Vector3(0.3, 0, 0), to * Vector3(0.05, 0.17, 0), "f4f4ee", PAINT, at.basis.z)
	for x: float in [-1.0, 1.0]:
		kit.beam(at * Vector3(x, 3.6, 0), at * Vector3(x, 3.66, 0.5), 0.03, 0.03, DARK, PAINT)
		kit.box(at * Vector3(x, 3.6, 0.5), Vector3(0.2, 0.06, 0.1), BULB, LAMP, at.basis)


# -- What is seen from close by --

static func _wares(kit: Kit, words: Dictionary) -> void:
	# Split logs in a rack at the south end of the porch.
	for x: float in [-5.1, -4.4]: kit.box_between(Vector3(x - 0.03, PORCH_Y, 5.94), Vector3(x + 0.03, 1.95, 6.34), BEAM)
	kit.box_between(Vector3(-5.1, 0.78, 5.94), Vector3(-4.4, 0.83, 6.34), BEAM)
	for row in 8:
		for k in 5:
			var at := Vector3(-5.01 + k * 0.128 + (0.05 if row % 2 else 0.0), 0.9 + row * 0.122, 6.33)
			kit.pole(at, at + Vector3(0, 0, -0.38 - 0.03 * ((k * 3 + row) % 3)), 0.06, 0.058, ["c09a6a", "b58a5c", "a87a50", "c9a87c"][(row * 3 + k) % 4], 6)
	kit.letters(str(words.get("wood", "FIREWOOD")), _facing(Vector3(-4.75, 2.06, 5.93)), 0.62, 0.1, TRIM)
	kit.box(Vector3(-4.75, 2.06, 5.96), Vector3(0.74, 0.18, 0.04), GREEN)
	# Spring water in five gallon jugs, on a stand under the far window.
	for y: float in [0.78, 1.24]: kit.box_between(Vector3(1.5, y - 0.05, 5.95), Vector3(2.8, y, 6.34), BEAM)
	for x: float in [1.52, 2.78]: kit.box_between(Vector3(x - 0.03, PORCH_Y, 5.96), Vector3(x + 0.03, 1.24, 6.33), BEAM)
	for row in 2:
		for k in 4:
			var at := Vector3(1.72 + k * 0.29, 0.78 + row * 0.46, 6.14)
			kit.pole(at, at + Vector3.UP * 0.25, 0.125, 0.125, "8fc0d8", 9)
			kit.pole(at + Vector3.UP * 0.25, at + Vector3.UP * 0.33, 0.125, 0.04, "a9d0e2", 9)
			kit.pole(at + Vector3.UP * 0.33, at + Vector3.UP * 0.37, 0.035, 0.035, "2c5f9a", 7)
	# On the counter: the urn, cups, jars of trail mix, a bell.
	var c := Vector3(0.0, 1.76, Z0 - 0.2)
	kit.pole(c + Vector3(-1.75, 0, 0), c + Vector3(-1.75, 0.38, 0), 0.12, 0.12, "b9bec0", 12)
	kit.pole(c + Vector3(-1.75, 0.38, 0), c + Vector3(-1.75, 0.46, 0), 0.12, 0.03, "9aa0a2", 12)
	kit.beam(c + Vector3(-1.75, 0.08, -0.11), c + Vector3(-1.75, 0.08, -0.17), 0.03, 0.03, DARK)
	for k in 3: kit.pole(c + Vector3(-1.48 + k * 0.1, 0, 0), c + Vector3(-1.48 + k * 0.1, 0.16 + 0.04 * k, 0), 0.032, 0.042, "efe9dc", 8)
	for k in 3:
		var at := c + Vector3(0.1 + k * 0.22, 0, 0.02)
		kit.pole(at, at + Vector3.UP * 0.2, 0.08, 0.08, ["a8743f", "6b3f2a", "c99a54"][k], 10)
		kit.pole(at + Vector3.UP * 0.2, at + Vector3.UP * 0.24, 0.085, 0.085, GREEN, 10)
	kit.pole(c + Vector3(-0.35, 0, -0.06), c + Vector3(-0.35, 0.05, -0.06), 0.055, 0.02, "b98d4a", 10)
	# Words: what hangs over the door and under the porch's eaves.
	kit.box(Vector3(-3.35, 1.25, Z0 - 0.12), Vector3(0.5, 0.2, 0.02), TRIM)
	kit.letters(str(words.get("door", "OPEN")), _facing(Vector3(-3.35, 1.25, Z0 - 0.135)), 0.4, 0.13, "a33a2a")
	kit.box_between(Vector3(-2.4, 2.66, 4.0), Vector3(0.8, 2.94, 4.04), "4a2d20")
	for x: float in [-2.1, 0.5]: kit.beam(Vector3(x, 2.94, 4.02), Vector3(x, 3.0, 4.02), 0.02, 0.02, DARK)
	kit.letters(str(words.get("porch", "SPRINGS GENERAL STORE")), _facing(Vector3(-0.8, 2.8, 3.995)), 2.9, 0.17, TRIM)

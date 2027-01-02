extends RefCounted
## What Malibu Pier gains beside the pier that malibu_landing.gd already draws: the boardwalk down to the sand, a cold brew kiosk with its patio,
## and three cedar benches that look out to sea. Metres of MalibuLanding.frame(): x across, y over the planks, z out to sea.
##
## All of it is one material, the pier's own shader: rain, tide marks on the piles, lamps and the lit boards at night come with it.
## `Kit` below builds such meshes. gorda_visual.gd uses it too, and so can any other place made of boards, poles and letters.
##
## attractions/malibu_pier.json has the floors, walls and words that belong to this. Move both together.

const PierShader := preload("res://story/places/pier.gdshader")
const Pictures := preload("res://addons/anka_world/pictures.gd")
const Face := preload("res://addons/anka_world/interface/fonts/barlow/barlow-latin-700-normal.res")
## For prices. TextMesh leaves out the 3 of the heavier face and the 2 of the lighter one.
const Figures := preload("res://addons/anka_world/interface/fonts/inter/inter-latin-wght-normal.res")
const PLANKS := "res://data/story/malibu_landing/planks.bin"

const PAINT := 0
const DECK := 1
const GLASS := 2
const LAMP := 3

const CEDAR := ["8a6a4c", "927253", "806248", "86694f", "967a5e"]
const WHITE := "ece8dc"
const NAVY := "245590"
const DARK := "3a3430"
const BULB := "fff0cf"


static func build(root: Node3D, cfg: Dictionary, ground_y: Callable) -> Array:
	var look := material(PLANKS)
	var words: Dictionary = cfg.get("signs", {})
	var sea := -7.3
	var part = root.get("_part")
	if part != null and part.get("scene") != null: sea = float(part.scene.sea_level) - root.position.y
	look.set_shader_parameter("sea", root.position.y + sea)
	var way := Kit.new()
	_way_down(way, ground_y, str(words.get("beach", "BEACH ACCESS · SURFRIDER")))
	way.stand(root, "BeachAccess", look, 600.0)
	var hut := Kit.new()
	_kiosk(hut, str(words.get("kiosk", "MALIBU COLD BREW")))
	_benches(hut, cfg.get("seats", []))
	hut.stand(root, "Kiosk", look, 450.0)
	var small := Kit.new()
	_counter(small)
	_menu(small, words.get("menu", []))
	_strings(small)
	small.stand(root, "KioskDetails", look, 110.0, false)
	return [look]


## The pier's shader. Without its scan of planks, which only the southern road carries, boards keep the plain tone they are painted in.
static func material(planks := "") -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PierShader
	mat.set_shader_parameter("puddles", 0.35)
	mat.set_shader_parameter("anka_air_share", 1.0)
	if planks != "" and FileAccess.file_exists(planks):
		mat.set_shader_parameter("planks", Pictures.load_texture(planks))
	else:
		mat.set_shader_parameter("planks", _grain())
		mat.set_shader_parameter("plank_gain", Vector3.ONE)
		mat.set_shader_parameter("plank_mean", Vector3.ONE)
	return mat


# Streaks along a board, for where there is no scan. The shader reads red for how light the paint lies.
static func _grain() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.05
	var picture := Image.create_empty(64, 64, true, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			# Round a ring in x, so that it has no seam where it repeats.
			var turn := x / 64.0 * TAU
			var v := noise.get_noise_3d(cos(turn) * 60.0, sin(turn) * 60.0, absf(y - 32.0) * 0.5)
			var tone := clampf(0.36 + 0.28 * v, 0.1, 0.7)
			picture.set_pixel(x, y, Color(tone, tone, tone))
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


# -- Down to the sand --

const LEFT := -20.45
const RIGHT := -16.15
const TOP := -1.0 # z where it begins to fall
const FOOT := 20.0
const FALL := -4.4


static func _level(z: float) -> float:
	return FALL * clampf((z - TOP) / (FOOT - TOP), 0.0, 1.0)


static func _way_down(kit: Kit, ground_y: Callable, sign_text: String) -> void:
	var middle := (LEFT + RIGHT) * 0.5
	var wide := RIGHT - LEFT
	# From the shoulder of the highway, which lies a hand lower.
	kit.quad(Vector3(LEFT, -0.13, -11.4), Vector3(RIGHT, -0.13, -11.4), Vector3(RIGHT, 0.0, -9.0), Vector3(LEFT, 0.0, -9.0), "8d8578", PAINT, Vector3.UP)
	for x: float in [LEFT, RIGHT]:
		kit.quad(Vector3(x, -0.9, -11.4), Vector3(x, -0.9, -9.0), Vector3(x, 0.0, -9.0), Vector3(x, -0.13, -11.4), "7d766a", PAINT, Vector3(signf(x - middle), 0, 0))
	# Planks across, whose tops are the floor underfoot.
	var z := -9.0
	var i := 0
	while z < FOOT - 0.01:
		var to := minf(z + 0.29, FOOT + 0.25)
		var shade: String = CEDAR[(i * 7 + i / 3) % CEDAR.size()]
		var a := _level(z)
		var b := _level(to)
		kit.quad(Vector3(LEFT, a, z), Vector3(RIGHT, a, z), Vector3(RIGHT, b, to - 0.02), Vector3(LEFT, b, to - 0.02), shade, PAINT, Vector3(0, 1, 0.2).normalized() if z >= TOP else Vector3.UP)
		kit.quad(Vector3(LEFT, b - 0.06, to - 0.02), Vector3(RIGHT, b - 0.06, to - 0.02), Vector3(RIGHT, b, to - 0.02), Vector3(LEFT, b, to - 0.02), DARK, PAINT, Vector3.BACK)
		# A cleat every other pace for wet feet.
		if z > TOP and i % 4 == 0: kit.box(Vector3(middle, a + 0.005, z + 0.06), Vector3(wide - 1.1, 0.03, 0.05), "77604a")
		z += 0.29
		i += 1
	# What one sees between them: shade, not sunlit sand.
	kit.quad(Vector3(LEFT, -0.05, -9.0), Vector3(RIGHT, -0.05, -9.0), Vector3(RIGHT, -0.05, TOP), Vector3(LEFT, -0.05, TOP), DARK, PAINT, Vector3.UP)
	kit.quad(Vector3(LEFT, -0.05, TOP), Vector3(RIGHT, -0.05, TOP), Vector3(RIGHT, FALL - 0.05, FOOT), Vector3(LEFT, FALL - 0.05, FOOT), DARK, PAINT, Vector3.UP)
	# Beams below its edges, and the posts that carry it and its rails.
	var stops := [-9.0, -5.0, -1.0, 2.5, 6.0, 9.5, 13.0, 16.5, 19.9]
	for x: float in [LEFT, RIGHT]:
		for k in stops.size() - 1:
			var p := Vector3(x, _level(stops[k]) - 0.17, stops[k])
			var q := Vector3(x, _level(stops[k + 1]) - 0.17, stops[k + 1])
			kit.beam(p, q, 0.1, 0.24, "8a7159")
			if k < stops.size() - 1 and not (x == RIGHT and stops[k] < -6.0):
				kit.beam(p + Vector3.UP * 1.17, q + Vector3.UP * 1.17, 0.14, 0.05, "9d8362")
				for up: float in [0.5, 0.82]: kit.beam(p + Vector3.UP * up, q + Vector3.UP * up, 0.035, 0.09, "917655")
		for s: float in stops:
			var deep := minf(_level(s), float(ground_y.call(x, s))) - 0.8
			# The gate stands on its own two posts. Beside the forecourt the way in stays open.
			if s < -8.0: continue
			kit.box_between(Vector3(x - 0.07, deep, s - 0.07), Vector3(x + 0.07, _level(s) + 1.0, s + 0.07), "7c6249")
			if x == LEFT or s > 5.0:
				kit.box(Vector3(x, _level(s) + 1.06, s), Vector3(0.12, 0.09, 0.12), BULB, LAMP)
				kit.box(Vector3(x, _level(s) + 1.12, s), Vector3(0.18, 0.03, 0.18), DARK)
	# Sills from post to post, and one brace wherever it stands high.
	for s: float in stops.slice(1):
		kit.beam(Vector3(LEFT, _level(s) - 0.36, s), Vector3(RIGHT, _level(s) - 0.36, s), 0.1, 0.16, "7b6550")
		var low := maxf(float(ground_y.call(middle, s)), _level(s) - 2.0)
		if _level(s) - low > 0.6: kit.beam(Vector3(LEFT, _level(s) - 0.4, s), Vector3(RIGHT, low + 0.1, s), 0.06, 0.12, "7b6550")
	# The gate, read from the highway, and its way back in smaller letters.
	for x: float in [LEFT, RIGHT]:
		var deep := minf(0.0, float(ground_y.call(x, -9.0))) - 0.8
		kit.box_between(Vector3(x - 0.13, deep, -9.13), Vector3(x + 0.13, 3.25, -8.87), "8a6c52")
		kit.beam(Vector3(x, 2.5, -9.0), Vector3(x + signf(middle - x) * 0.36, 2.96, -9.0), 0.1, 0.1, "8a6c52")
		kit.box(Vector3(x, 2.2, -9.24), Vector3(0.16, 0.26, 0.16), BULB, LAMP)
		kit.box(Vector3(x, 2.36, -9.24), Vector3(0.24, 0.06, 0.24), DARK)
	kit.box(Vector3(middle, 3.3, -9.0), Vector3(wide + 0.9, 0.2, 0.24), "8a6c52")
	kit.box(Vector3(middle, 2.86, -9.0), Vector3(3.5, 0.56, 0.09), NAVY)
	kit.box(Vector3(middle, 2.86, -9.0), Vector3(3.6, 0.66, 0.06), WHITE)
	for x: float in [-1.5, 1.5]: kit.beam(Vector3(middle + x, 3.1, -9.0), Vector3(middle + x, 3.24, -9.0), 0.03, 0.03, DARK)
	kit.letters(sign_text, Transform3D(Basis(Vector3.UP, PI), Vector3(middle, 2.86, -9.052)), 3.2, 0.3, WHITE)
	kit.letters("HIGHWAY 1", Transform3D(Basis.IDENTITY, Vector3(middle, 2.86, -8.948)), 1.7, 0.26, WHITE)


# -- The kiosk --

const HUT := Rect2(11.5, -4.5, 3.8, 2.6) # x and z
const HIGH := 2.62
const SILL := 1.08
const HEAD := 2.18


static func _kiosk(kit: Kit, name: String) -> void:
	var x0 := HUT.position.x
	var x1 := HUT.end.x
	var z0 := HUT.position.y
	var z1 := HUT.end.y
	var mid := HUT.get_center()
	var open0 := x0 + 0.42
	var open1 := x1 - 0.42
	# Walls of whitewashed cedar. The front is a counter with a window over it, open to a lit room.
	kit.box_between(Vector3(x0, 0, z1 - 0.1), Vector3(x1, HIGH, z1), WHITE)
	for x: float in [x0, x1 - 0.1]: kit.box_between(Vector3(x, 0, z0), Vector3(x + 0.1, HIGH, z1 - 0.1), WHITE)
	kit.box_between(Vector3(x0 + 0.1, 0, z0), Vector3(x1 - 0.1, SILL - 0.05, z0 + 0.1), WHITE)
	kit.box_between(Vector3(x0 + 0.1, HEAD, z0), Vector3(x1 - 0.1, HIGH, z0 + 0.1), WHITE)
	for x: Array in [[x0 + 0.1, open0], [open1, x1 - 0.1]]: kit.box_between(Vector3(x[0], SILL - 0.05, z0), Vector3(x[1], HEAD, z0 + 0.1), WHITE)
	# Cedar boards below the counter, corner boards and a dark foot.
	var x := x0 + 0.12
	var i := 0
	while x < x1 - 0.2:
		kit.box_between(Vector3(x, 0.14, z0 - 0.025), Vector3(x + 0.19, SILL - 0.06, z0), CEDAR[(i * 3) % CEDAR.size()])
		x += 0.2
		i += 1
	for cx: float in [x0, x1]:
		for cz: float in [z0, z1]: kit.box(Vector3(cx, HIGH * 0.5, cz), Vector3(0.14, HIGH, 0.14), NAVY)
	kit.box(Vector3(mid.x, 0.07, mid.y), Vector3(HUT.size.x + 0.06, 0.14, HUT.size.y + 0.06), DARK)
	# The room: floor to ceiling in warm boards, two shelves, a lit strip.
	kit.quad(Vector3(x0 + 0.1, SILL - 0.4, z1 - 0.11), Vector3(x1 - 0.1, SILL - 0.4, z1 - 0.11), Vector3(x1 - 0.1, HIGH, z1 - 0.11), Vector3(x0 + 0.1, HIGH, z1 - 0.11), "a67c52", PAINT, Vector3.FORWARD)
	kit.quad(Vector3(x0 + 0.1, SILL - 0.4, z0 + 0.1), Vector3(x1 - 0.1, SILL - 0.4, z0 + 0.1), Vector3(x1 - 0.1, SILL - 0.4, z1 - 0.1), Vector3(x0 + 0.1, SILL - 0.4, z1 - 0.1), "4a3a2c", PAINT, Vector3.UP)
	for y: float in [1.42, 1.85]: kit.box(Vector3(mid.x, y, z1 - 0.24), Vector3(HUT.size.x - 0.4, 0.04, 0.26), "7b5a3c")
	kit.box(Vector3(mid.x, HEAD + 0.1, z0 + 0.9), Vector3(2.2, 0.05, 0.09), BULB, LAMP)
	# The counter itself, oak and a hand deep on the guests' side.
	kit.box_between(Vector3(open0 - 0.15, SILL - 0.05, z0 - 0.36), Vector3(open1 + 0.15, SILL, z0 + 0.42), "b98d5c")
	for bx: float in [open0 + 0.1, mid.x, open1 - 0.1]: kit.beam(Vector3(bx, SILL - 0.06, z0 - 0.3), Vector3(bx, SILL - 0.36, z0 - 0.02), 0.05, 0.05, DARK)
	# A low roof that falls to the back, white rafters' ends, and the name along its front.
	kit.box(Vector3(mid.x, HIGH + 0.1, mid.y), Vector3(HUT.size.x + 0.5, 0.14, HUT.size.y + 0.5), "5f6b70", PAINT, Basis(Vector3.RIGHT, 0.045))
	kit.box(Vector3(mid.x, HIGH + 0.42, z0 - 0.14), Vector3(3.9, 0.62, 0.1), WHITE)
	kit.box(Vector3(mid.x, HIGH + 0.42, z0 - 0.16), Vector3(3.74, 0.48, 0.1), NAVY)
	kit.letters(name, Transform3D(Basis(Vector3.UP, PI), Vector3(mid.x, HIGH + 0.42, z0 - 0.213)), 3.4, 0.27, WHITE)
	for lx: float in [-1.5, 0.0, 1.5]:
		kit.beam(Vector3(mid.x + lx, HIGH + 0.74, z0 - 0.14), Vector3(mid.x + lx, HIGH + 0.86, z0 - 0.5), 0.03, 0.03, DARK)
		kit.box(Vector3(mid.x + lx, HIGH + 0.83, z0 - 0.5), Vector3(0.14, 0.06, 0.1), BULB, LAMP)
	# Striped canvas over whoever waits, with a scalloped edge.
	var stripes := 15
	for k in stripes:
		var a := lerpf(x0 - 0.1, x1 + 0.1, k / float(stripes))
		var b := lerpf(x0 - 0.1, x1 + 0.1, (k + 1) / float(stripes))
		var tone: String = WHITE if k % 2 else "2f6f9f"
		var back := Vector3(0, HEAD + 0.34, z0 - 0.02)
		var front := Vector3(0, HEAD + 0.02, z0 - 1.15)
		kit.sheet(Vector3(a, back.y, back.z), Vector3(b, back.y, back.z), Vector3(b, front.y, front.z), Vector3(a, front.y, front.z), tone)
		kit.sheet(Vector3(a, front.y, front.z), Vector3(b, front.y, front.z), Vector3(b - (b - a) * 0.22, front.y - 0.2, front.z), Vector3(a + (b - a) * 0.22, front.y - 0.2, front.z), tone)
	for ax: float in [x0 - 0.08, x1 + 0.08]: kit.beam(Vector3(ax, HEAD - 0.3, z0), Vector3(ax, HEAD + 0.03, z0 - 1.13), 0.025, 0.025, DARK)
	# Three boards to hire against its west wall, tails on the planks.
	_surfboard(kit, Vector3(x0 - 0.42, 0.0, -4.0), 2.35, "d9b25e", "b23a2e")
	_surfboard(kit, Vector3(x0 - 0.42, 0.0, -3.3), 2.15, "3f8f9f", WHITE)
	_surfboard(kit, Vector3(x0 - 0.42, 0.0, -2.6), 2.5, "d9d3c2", NAVY)
	kit.box(Vector3(x0 - 0.1, 1.55, -3.3), Vector3(0.1, 0.07, 2.1), "8a6c52")
	# Two café tables of cedar on the patio.
	for at: Vector3 in [Vector3(9.9, 0, -2.5), Vector3(9.5, 0, -0.6)]:
		kit.pole(at, at + Vector3.UP * 0.98, 0.05, 0.05, DARK, 6)
		kit.pole(at, at + Vector3.UP * 0.04, 0.24, 0.22, DARK, 10)
		kit.pole(at + Vector3.UP * 0.98, at + Vector3.UP * 1.03, 0.34, 0.34, CEDAR[1], 14)


# Leaning on the wall behind it, its deck to the west. The stripe is its stringer.
static func _surfboard(kit: Kit, foot: Vector3, long: float, tone: String, stripe: String) -> void:
	var lean := Basis(Vector3.BACK, -0.17)
	var rim := []
	for k in 17:
		var t := k / 16.0
		rim.append([t * long, 0.27 * pow(sin(PI * pow(clampf(t * 0.94 + 0.05, 0.0, 1.0), 0.86)), 0.62)])
	var at := func(h: float, w: float, d: float) -> Vector3: return foot + lean * Vector3(d + 0.07 * pow(h / long, 3.0), h, w)
	for k in 16:
		var a: Array = rim[k]
		var b: Array = rim[k + 1]
		for side: float in [-0.03, 0.03]:
			kit.quad(at.call(a[0], -a[1], side), at.call(a[0], a[1], side), at.call(b[0], b[1], side), at.call(b[0], -b[1], side), tone, PAINT, lean * Vector3(signf(side), 0, 0))
		kit.quad(at.call(a[0], -0.02, -0.034), at.call(a[0], 0.02, -0.034), at.call(b[0], 0.02, -0.034), at.call(b[0], -0.02, -0.034), stripe, PAINT, lean * Vector3.LEFT)
		for w: float in [-1.0, 1.0]:
			kit.quad(at.call(a[0], a[1] * w, -0.03), at.call(a[0], a[1] * w, 0.03), at.call(b[0], b[1] * w, 0.03), at.call(b[0], b[1] * w, -0.03), stripe, PAINT, Vector3(0, 0, w))


static func _benches(kit: Kit, seats: Array) -> void:
	for row: Dictionary in seats:
		var at := Transform3D(Basis(Vector3.UP, float(row.get("yaw", 0.0))), Vector3(row.at[0], 0.0, row.at[2]))
		# The sitter looks along -z here. The back leans behind them.
		for x: float in [-0.78, 0.78]:
			kit.box(at * Vector3(x, 0.2, 0.0), Vector3(0.09, 0.4, 0.44), "8a6c52", PAINT, at.basis)
			kit.beam(at * Vector3(x, 0.4, 0.2), at * Vector3(x, 0.92, 0.34), 0.09, 0.07, "8a6c52")
			kit.beam(at * Vector3(x, 0.63, -0.2), at * Vector3(x, 0.66, 0.27), 0.08, 0.05, "8a6c52")
			kit.beam(at * Vector3(x, 0.4, -0.18), at * Vector3(x, 0.63, -0.18), 0.07, 0.07, "8a6c52")
		for k in 3: kit.box(at * Vector3(0, 0.425, -0.17 + k * 0.165), Vector3(1.8, 0.045, 0.145), CEDAR[k], PAINT, at.basis)
		for k in 3: kit.box(at * Vector3(0, 0.57 + k * 0.145, 0.235 + k * 0.039), Vector3(1.8, 0.12, 0.035), CEDAR[k + 1], PAINT, at.basis * Basis(Vector3.RIGHT, 0.26))


# -- What is seen from close by --

static func _counter(kit: Kit) -> void:
	var z := HUT.position.y + 0.2
	# The espresso machine: a steel body on feet, two groups, cups on top.
	var m := Vector3(12.75, SILL, z + 0.02)
	kit.box(m + Vector3(0, 0.25, 0.05), Vector3(0.72, 0.34, 0.36), "b9bec0")
	kit.box(m + Vector3(0, 0.44, 0.0), Vector3(0.78, 0.05, 0.46), "8d9496")
	kit.box(m + Vector3(0, 0.04, 0.0), Vector3(0.74, 0.05, 0.46), "4c5052")
	kit.box(m + Vector3(0, 0.29, -0.135), Vector3(0.6, 0.12, 0.02), NAVY)
	for x: float in [-0.18, 0.18]:
		kit.pole(m + Vector3(x, 0.2, 0.14), m + Vector3(x, 0.13, 0.14), 0.04, 0.04, "5b5f61", 8)
		kit.beam(m + Vector3(x, 0.14, 0.14), m + Vector3(x, 0.12, 0.32), 0.03, 0.03, DARK)
	for k in 5: kit.pole(m + Vector3(-0.28 + k * 0.14, 0.465, 0.0), m + Vector3(-0.28 + k * 0.14, 0.53, 0.0), 0.033, 0.042, WHITE, 8)
	# Three cold brew taps on a copper column.
	var t := Vector3(14.1, SILL, z)
	for x: float in [-0.2, 0.2]: kit.pole(t + Vector3(x, 0, 0), t + Vector3(x, 0.34, 0), 0.03, 0.03, "b2703f", 8)
	kit.box(t + Vector3(0, 0.36, 0), Vector3(0.62, 0.08, 0.08), "b2703f")
	for k in 3:
		var x := -0.2 + k * 0.2
		kit.beam(t + Vector3(x, 0.35, -0.04), t + Vector3(x, 0.28, -0.1), 0.025, 0.025, "c9ced0")
		kit.pole(t + Vector3(x, 0.38, -0.05), t + Vector3(x, 0.55, -0.05), 0.014, 0.022, [NAVY, WHITE, "c4473a"][k], 8)
	# Cups in stacks, a jar of beans, a tip jar, a surf toast under glass.
	for k in 3: kit.pole(Vector3(13.35 + k * 0.1, SILL, z + 0.12), Vector3(13.35 + k * 0.1, SILL + 0.2 + 0.05 * k, z + 0.12), 0.032, 0.042, WHITE, 8)
	kit.pole(Vector3(14.62, SILL, z), Vector3(14.62, SILL + 0.22, z), 0.07, 0.07, "5a3a24", 10)
	kit.pole(Vector3(14.62, SILL + 0.22, z), Vector3(14.62, SILL + 0.25, z), 0.075, 0.075, "b98d5c", 10)
	kit.pole(Vector3(12.15, SILL, z - 0.2), Vector3(12.15, SILL + 0.12, z - 0.2), 0.045, 0.05, "9cc4d6", 8)
	# The shelves behind: bags of beans and cups.
	for k in 13:
		var x := 11.95 + k * 0.24
		kit.box(Vector3(x, 1.56, -2.14), Vector3(0.13, 0.22 + 0.03 * (k % 3), 0.1), ["3f5d52", "c4a06a", "7a3f2e", "2f6f9f"][k % 4])
		if k % 2 == 0: kit.pole(Vector3(x, 1.87, -2.14), Vector3(x, 2.05, -2.14), 0.045, 0.055, WHITE, 8)


# A sandwich board by the queue, read from the highway side.
static func _menu(kit: Kit, rows: Array) -> void:
	var at := Transform3D(Basis(Vector3.UP, PI - 0.28), Vector3(10.35, 0, -5.55))
	for way: float in [1.0, -1.0]:
		var tilt := at * Transform3D(Basis(Vector3.RIGHT, -0.16 * way), Vector3(0, 0.56, 0.11 * way))
		kit.box(tilt.origin, Vector3(0.74, 1.1, 0.03), "8a6c52", PAINT, tilt.basis)
		kit.box(tilt * Vector3(0, 0.02, 0.006 * way), Vector3(0.64, 0.96, 0.03), "23302c", PAINT, tilt.basis)
		if way < 0.0: continue
		var y := 0.4
		for row: Array in rows:
			var head: bool = row.size() < 2
			kit.letters(str(row[0]), tilt * Transform3D(Basis.IDENTITY, Vector3(0.0 if head else -0.28, y, 0.024)), 0.5 if head else 0.38, 0.085 if head else 0.052, "f2e6c4" if head else WHITE, 0 if head else -1)
			if not head: kit.letters(str(row[1]), tilt * Transform3D(Basis.IDENTITY, Vector3(0.28, y, 0.024)), 0.2, 0.052, "e8b96a", 1, Figures)
			y -= 0.2 if head else 0.14


# Bulbs from the roof to two posts at the edge of the patio.
static func _strings(kit: Kit) -> void:
	var ends := [Vector3(8.86, 2.95, -6.6), Vector3(8.86, 2.95, -0.1)]
	for e: Vector3 in ends:
		kit.pole(Vector3(e.x, 0, e.z), e + Vector3.UP * 0.1, 0.06, 0.05, "8a6c52", 7)
	kit.string(ends[0], ends[1], 0.35, 9)
	kit.string(ends[0], Vector3(HUT.position.x, HIGH + 0.2, HUT.position.y), 0.3, 6)
	kit.string(ends[1], Vector3(HUT.position.x, HIGH + 0.2, HUT.end.y), 0.3, 6)


## Boards, poles and letters in one mesh for pier.gdshader: colour and kind in CUSTOM0, the normal in CUSTOM1, as bake.mjs has them for the pier.
## In floats, not in bytes: Godot 4.7.2's Compatibility renderer, which the browser uses, reads only the first of four custom bytes.
class Kit extends RefCounted:
	const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	const SIDES := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	static var _tones := {}
	static var _words := {}
	var points := PackedVector3Array()
	var paints := PackedColorArray()
	var normals := PackedColorArray()
	var index := PackedInt32Array()

	## One flat face. Corners go round it either way; `out` says which side is seen.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, hex: String, kind := 0, out := Vector3.ZERO) -> void:
		var cross := (b - a).cross(c - a)
		if cross.length_squared() < 1e-12: cross = (c - a).cross(d - a)
		if out == Vector3.ZERO: out = cross.normalized()
		var first := points.size()
		points.append_array(PackedVector3Array([a, b, c, d]))
		var tone := _tone(hex, kind)
		var n := _packed(out)
		paints.append_array(PackedColorArray([tone, tone, tone, tone]))
		normals.append_array(PackedColorArray([n, n, n, n]))
		if cross.dot(out) > 0.0: index.append_array(PackedInt32Array([first, first + 2, first + 1, first, first + 3, first + 2]))
		else: index.append_array(PackedInt32Array([first, first + 1, first + 2, first, first + 2, first + 3]))

	## Cloth, sheet metal and the like, seen from both sides. The shader turns the normal by itself.
	func sheet(a: Vector3, b: Vector3, c: Vector3, d: Vector3, hex: String, kind := 0) -> void:
		var n := (b - a).cross(c - a).normalized()
		quad(a, b, c, d, hex, kind, n if n.y >= 0.0 else -n)

	func box(middle: Vector3, size: Vector3, hex: String, kind := 0, turn := Basis.IDENTITY) -> void:
		var half := size * 0.5
		for out: Vector3 in SIDES:
			var u := Vector3(out.y, out.z, out.x).abs()
			var v := Vector3(out.z, out.x, out.y).abs()
			var m := middle + turn * (out * half)
			var p := turn * (u * half)
			var q := turn * (v * half)
			quad(m - p - q, m + p - q, m + p + q, m - p + q, hex, kind, turn * out)

	func box_between(low: Vector3, high: Vector3, hex: String, kind := 0) -> void:
		box((low + high) * 0.5, high - low, hex, kind)

	## A squared timber from one point to another.
	func beam(a: Vector3, b: Vector3, wide: float, high: float, hex: String, kind := 0) -> void:
		var along := b - a
		if along.length() < 1e-4: return
		var up := Vector3.UP if absf(along.normalized().y) < 0.98 else Vector3.BACK
		box((a + b) * 0.5, Vector3(wide, high, along.length()), hex, kind, Basis.looking_at(along, up))

	## Round, from one point to another, with a lid at `b`.
	func pole(a: Vector3, b: Vector3, r: float, s: float, hex: String, sides := 8, kind := 0) -> void:
		var along := (b - a).normalized()
		var x := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		var z := x.cross(along)
		for i in sides:
			var p := x * cos(TAU * i / sides) + z * sin(TAU * i / sides)
			var q := x * cos(TAU * (i + 1) / sides) + z * sin(TAU * (i + 1) / sides)
			quad(a + p * r, a + q * r, b + q * s, b + p * s, hex, kind, (p + q).normalized())
			if i % 2 == 0 and s > 0.0:
				var o := x * cos(TAU * (i + 2) / sides) + z * sin(TAU * (i + 2) / sides)
				quad(b, b + p * s, b + q * s, b + o * s, hex, kind, along)

	## A wire that sags between two hooks, with so many bulbs.
	func string(a: Vector3, b: Vector3, sag: float, bulbs: int) -> void:
		var last := a
		for i in range(1, bulbs + 2):
			var t := i / float(bulbs + 1)
			var p := a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
			beam(last, p, 0.012, 0.012, "2a2724")
			if i <= bulbs:
				pole(p, p - Vector3.UP * 0.05, 0.018, 0.018, "2a2724", 4)
				pole(p - Vector3.UP * 0.05, p - Vector3.UP * 0.15, 0.03, 0.02, "fff0cf", 6, 3)
			last = p

	## Flat letters that look along +Z of `at`, as large as `wide` and `high` let them be. `side`: -1 they begin there, 0 it is their middle, 1 they end there.
	func letters(text: String, at: Transform3D, wide: float, high: float, hex: String, side := 0, face: Font = Face) -> void:
		if text == "": return
		if not _words.has(text):
			var mesh := TextMesh.new()
			mesh.font = face
			mesh.font_size = 48
			mesh.pixel_size = 0.01
			mesh.curve_step = 5.0
			mesh.depth = 0.0
			mesh.text = text
			_words[text] = [mesh.surface_get_arrays(0), mesh.get_aabb()] if mesh.get_surface_count() > 0 else []
		if _words[text].is_empty(): return
		var arrays: Array = _words[text][0]
		var box_: AABB = _words[text][1]
		var size := minf(wide / box_.size.x, high / box_.size.y)
		var from := box_.get_center() + Vector3(box_.size.x * 0.5 * side, 0, 0)
		var first := points.size()
		var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		points.append_array(at * Transform3D(Basis.from_scale(Vector3(size, size, 0.0)), -from * Vector3(size, size, 0.0)) * corners)
		var fill := PackedColorArray()
		fill.resize(corners.size())
		fill.fill(_tone(hex, 0))
		paints.append_array(fill)
		fill.fill(_packed(at.basis.z.normalized()))
		normals.append_array(fill)
		for i in order.size(): order[i] += first
		index.append_array(order)

	## Hangs what has been built on `root` as one draw. `lift` raises the points against their node: heights between 0 and 5.2 m get the pier's own siding and lamplight.
	func stand(root: Node3D, name: String, look: Material, seen: float, shadow := true, lift := 0.0) -> MeshInstance3D:
		if points.is_empty(): return null
		if lift != 0.0:
			for i in points.size(): points[i].y += lift
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_CUSTOM0] = paints.to_byte_array().to_float32_array()
		arrays[Mesh.ARRAY_CUSTOM1] = normals.to_byte_array().to_float32_array()
		# Less than nothing tells the shader that a board has no scan of its own.
		var uv := PackedVector2Array()
		uv.resize(points.size())
		uv.fill(Vector2(-1, 0))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, FORMAT)
		var body := MeshInstance3D.new()
		body.name = name
		body.mesh = mesh
		body.material_override = look
		body.position.y = -lift
		body.visibility_range_end = seen
		if not shadow: body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(body)
		return body

	static func _tone(hex: String, kind: int) -> Color:
		var key := hex + str(kind)
		if not _tones.has(key):
			var c := Color(hex).srgb_to_linear()
			_tones[key] = Color(sqrt(c.r), sqrt(c.g), sqrt(c.b), (kind * 32 + 16) / 255.0)
		return _tones[key]

	static func _packed(n: Vector3) -> Color: return Color(n.x, n.y, n.z, 0.0)

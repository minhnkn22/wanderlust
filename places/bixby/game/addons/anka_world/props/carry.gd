extends RefCounted
## Things small enough to hold, from published packaging sizes. Metres, with
## the origin where the hand closes and +Y towards the mouth of the pack.
const Simple := preload("res://addons/anka_world/display/simple.gd")
const Shapes := preload("res://addons/anka_world/props/shapes.gd")


## Turned shapes run along z, held things along y.
static func _up() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)


static func _plain(rough: float, alpha := 1.0) -> Material:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = rough
	if alpha < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = alpha
	return Simple.tinted(mat)


## A half-litre PET water bottle, 65 mm across and 205 mm to the mouth. The
## neck finish is the common PCO 1881 thread, 26 mm across. `fill` is 0 to 1.
static func bottle(fill := 1.0, band := Color("1f5f8f")) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var foot := -0.095
	var wall := func(y: float) -> float:
		if y < 0.012: return lerpf(0.024, 0.0315, smoothstep(0.0, 0.012, y))
		if y < 0.135:
			# Six grip rings above and below the label.
			var ring := 0.0 if y > 0.05 and y < 0.1 else 0.0011 * (0.5 - 0.5 * cos(TAU * y / 0.0125))
			return 0.0325 - ring
		return lerpf(0.0325, 0.0122, smoothstep(0.135, 0.187, y))
	var water := Shapes.new()
	var level := 0.006 + 0.165 * clampf(fill, 0.0, 1.0)
	if fill > 0.0:
		var inside := PackedVector2Array([Vector2(0.0, foot + 0.003)])
		for i in 23:
			var y := lerpf(0.003, level, i / 22.0)
			inside.append(Vector2(wall.call(y) - 0.0012, foot + y))
		inside.append(Vector2(0.0, foot + level))
		water.turned(_up(), inside, 28, Color("5f7a82"))
		water.add_to(mesh, _plain(0.03, 0.2))
	var shell := Shapes.new()
	var profile := PackedVector2Array([Vector2(0.0, foot)])
	for i in 65:
		var y := 0.187 * i / 64.0
		profile.append(Vector2(wall.call(y), foot + y))
	for at in [[0.0130, 0.189], [0.0165, 0.190], [0.0165, 0.192], [0.0126, 0.193], [0.0126, 0.205]]:
		profile.append(Vector2(at[0], foot + at[1]))
	shell.turned(_up(), profile, 32, Color("8ea4ab"))
	shell.add_to(mesh, _plain(0.07, 0.16))
	var sleeve := Shapes.new()
	sleeve.turned(_up(), PackedVector2Array([Vector2(0.0327, foot + 0.05), Vector2(0.0329, foot + 0.051), Vector2(0.0329, foot + 0.099), Vector2(0.0327, foot + 0.1)]), 32, band)
	sleeve.turned(_up(), PackedVector2Array([Vector2(0.0331, foot + 0.057), Vector2(0.0331, foot + 0.0595)]), 32, Color("f2f5f4"))
	sleeve.turned(_up(), PackedVector2Array([Vector2(0.0331, foot + 0.0905), Vector2(0.0331, foot + 0.093)]), 32, Color("f2f5f4"))
	sleeve.add_to(mesh, _plain(0.38))
	return mesh


## A single-serve pillow pack of crisps, about 28 g: a film tube crimped at
## the foot and torn open at the top.
static func pouch(film := Color("d9a441"), stripe := Color("f4ead6")) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var pack := Shapes.new()
	var rows := []
	var tints := []
	var sides := 40
	for j in 27:
		var v := j / 26.0
		var y := lerpf(-0.085, 0.075, v)
		# Flat at the crimp, full in the middle, an oval mouth at the top.
		var full := pow(sin(PI * minf(1.0, 0.03 + v * 0.80)), 0.55)
		var thick := lerpf(0.0015, 0.030, full)
		var wide := lerpf(0.049, 0.041, full)
		var ring := PackedVector3Array()
		var tint := PackedColorArray()
		for i in sides + 1:
			var a := TAU * i / sides
			# The film puckers near both ends, where it is gathered.
			var pucker := 0.0016 * sin(a * 13.0 + j * 0.35) * (1.0 - full * 0.75)
			ring.append(Vector3(cos(a) * (wide + pucker), y, sin(a) * (thick + pucker)))
			tint.append(stripe if v > 0.38 and v < 0.62 else film)
		rows.append(ring)
		tints.append(tint)
	pack.skin(rows, film, true, tints, -1.0)
	var mat := _plain(0.3)
	mat.metallic = 0.25
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pack.add_to(mesh, mat)
	# Curled crisps, heaped to just under the torn edge.
	var heap := Shapes.new()
	var roll := RandomNumberGenerator.new()
	roll.seed = 28
	for i in 26:
		var a := i * 2.39996
		var r := sqrt(i / 26.0)
		var tilt := Basis.from_euler(Vector3(roll.randf_range(-0.8, 0.8), roll.randf() * TAU, roll.randf_range(-0.8, 0.8)))
		var at := Transform3D(tilt, Vector3(cos(a) * r * 0.026, 0.046 + roll.randf_range(-0.012, 0.006), sin(a) * r * 0.017))
		var rings := []
		for j in 4:
			var ring := PackedVector3Array()
			for k in 13:
				var t := TAU * k / 12
				var x := cos(t) * 0.0155 * j / 3.0
				var z := sin(t) * 0.0125 * j / 3.0
				ring.append(at * Vector3(x, 14.0 * (x * x - z * z), z))
			rings.append(ring)
		heap.skin(rings, Color("e0ac4c").lerp(Color("c98a34"), roll.randf()), true)
	var crisp := _plain(0.62)
	crisp.cull_mode = BaseMaterial3D.CULL_DISABLED
	heap.add_to(mesh, crisp)
	return mesh


## Paper takeaway cup, 90 mm mouth, at the right-hand grip used by gestures/serving.gd.
## +Z faces the drinker. Package sizes and colours from the studio's refreshments recipe.
static func cup(sleeve := Color("065640")) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var shape := Shapes.new()
	var up := _up()
	shape.turned(up, PackedVector2Array([
		Vector2(0, -0.0735), Vector2(0.030, -0.0735), Vector2(0.0305, -0.076),
		Vector2(0.032, -0.076), Vector2(0.032, -0.0735), Vector2(0.045, 0.0735),
		Vector2(0.044, 0.075), Vector2(0, 0.075)]), 36, Color("ede6db"))
	shape.turned(up, PackedVector2Array([
		Vector2(0.035, -0.0345), Vector2(0.037, -0.0345), Vector2(0.0425, 0.0265),
		Vector2(0.040, 0.0265)]), 36, sleeve)
	# A rolled rim, recessed lid, and a dark oval sip slot on the raised near side.
	shape.turned(up, PackedVector2Array([
		Vector2(0.043, 0.071), Vector2(0.047, 0.071), Vector2(0.048, 0.072),
		Vector2(0.048, 0.079), Vector2(0.047, 0.080), Vector2(0.046, 0.080),
		Vector2(0.044, 0.089), Vector2(0.042, 0.091), Vector2(0.025, 0.091),
		Vector2(0.023, 0.085), Vector2(0.021, 0.084), Vector2(0, 0.084)]), 36, Color("28262a"))
	var slot := Transform3D(Basis.from_scale(Vector3(1.4, 1, 0.7)) * up.basis, Vector3(0, 0.0912, 0.0285))
	shape.turned(slot, PackedVector2Array([Vector2(0.005, 0), Vector2(0.0045, 0.0004), Vector2(0, 0.0004)]), 16, Color("0e0c09"))
	# The seam and two short paper-coloured bands round the sleeve.
	for height in [-0.030, 0.022]:
		var r := lerpf(0.037, 0.0425, (height + 0.0345) / 0.061) + 0.0003
		shape.turned(up, PackedVector2Array([Vector2(r, height), Vector2(r + 0.0001, height + 0.001)]), 36, Color("eee3bf"))
	shape.bar(Transform3D(Basis(Vector3.RIGHT, -0.09), Vector3(0, -0.004, -0.0399)), Vector3(0.002, 0.058, 0.001), sleeve.lightened(0.1), 0.0002)
	shape.add_to(mesh, _plain(0.55))
	return mesh


## Soft roll at the palm. The player turns the untouched slope towards the mouth after each bite.
## The section eaten away is behind the grip and the forward edge stays on the measured bite mark.
static func sandwich(fraction := 1.0, crust := Color("d38b42"), filling := Color("873921")) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var shape := Shapes.new()
	# Height, radius, tint and ripple. The cheese melts over the filling and the egg curls at its edges.
	for layer in [
		[[-0.046, 0], [-0.046, 0.052], [-0.044, 0.058], [-0.038, 0.061], [-0.023, 0.061], [-0.022, 0]],
		[[-0.022, 0], [-0.022, 0.063], [-0.012, 0.064], [-0.010, 0.061], [-0.010, 0]],
		[[-0.011, 0], [-0.011, 0.064], [-0.006, 0.066], [-0.005, 0.062], [-0.005, 0]],
		[[-0.006, 0], [-0.005, 0.062], [0.001, 0.065], [0.010, 0.063], [0.012, 0.058], [0.012, 0]],
		[[0.009, 0], [0.010, 0.060], [0.017, 0.064], [0.020, 0.057], [0.020, 0]],
		[[0.018, 0], [0.018, 0.059], [0.022, 0.062], [0.024, 0.062], [0.024, 0]],
		[[0.023, 0], [0.023, 0.060], [0.026, 0.062], [0.038, 0.057], [0.050, 0.042], [0.057, 0.024], [0.060, 0.007], [0.060, 0]]]:
		var y: float = layer[0][0]
		var colour: Color = crust
		var ripple := 0.00065
		if y < -0.04: colour = crust.darkened(0.11)
		elif y < -0.018:
			colour = filling.darkened(0.28)
			ripple = 0.0017
		elif y < -0.008:
			colour = Color("ffaf1d")
			ripple = 0.0019
		elif y < 0.0:
			colour = Color("fae6bc")
			ripple = 0.0014
		elif y < 0.014:
			colour = filling
			ripple = 0.002
		elif y < 0.021: colour = Color("ce6033")
		_food_layer(shape, layer, colour, ripple, fraction)
	var seed := PackedVector2Array([Vector2(0, -0.001), Vector2(0.0014, 0), Vector2(0.0012, 0.0006), Vector2(0, 0.001)])
	for i in 22:
		var angle := i * 2.4
		var r := 0.043 * sqrt(i / 22.0)
		var at := Vector3(cos(angle) * r, 0.024 + 0.036 * sqrt(1.0 - (r / 0.062) ** 2), sin(angle) * r)
		if at.z < _bite(at.x, fraction): continue
		var axis := Basis(Vector3.UP, angle) * Basis.from_scale(Vector3(1.0, 1.0, 1.75)) * _up().basis
		shape.turned(Transform3D(axis, at), seed, 6, Color("ffdeaa"))
	shape.add_to(mesh, _plain(0.78))
	return mesh


static func _bite(x: float, fraction: float) -> float:
	var taken := 1.0 - clampf(fraction, 0.0, 1.0)
	return -0.073 + taken * (0.100 + 0.008 * cos(168 * x) - 4.8 * x * x)


static func _food_layer(shape: Shapes, profile: Array, tint: Color, ripple: float, fraction: float) -> void:
	var rows := []
	var colours := []
	for point in profile:
		var row := PackedVector3Array()
		var tones := PackedColorArray()
		var radius: float = point[1]
		for i in 37:
			var a := i * TAU / 36
			var wave := sin(5 * a) + 0.6 * sin(11 * a)
			var p := Vector3(radius * cos(a), point[0] + ripple * wave * radius * 15.0, -radius * sin(a))
			var edge := _bite(p.x, fraction)
			var inside := p.z < edge
			if inside: p.z = edge
			row.append(p)
			tones.append(tint.lightened(0.16) if inside else tint.darkened(0.045 * (1.0 + sin(9 * a))))
		rows.append(row)
		colours.append(tones)
	shape.skin(rows, tint, true, colours)

extends RefCounted
## King City's Supercharger plaza and the Salinas Valley Diner beside it: what data/story/attractions/king_city.json places, drawn.
## Canopy, diner, patio, oaks, the sign to Highway 1 and the valley round the town. places/attraction.gd calls build() and adds the
## charging posts, walls, seats and lamps itself, from the same file: `layout` there says where tables, oaks, planters and columns stand.
##
## Everything of one material is one mesh, eight in all. No picture is loaded: those of the panels and the leaves are painted here.
## All of it is invented. The mountains keep the valley's real order: Santa Lucias high in the west, the Gabilans lower in the east.

const Looks := preload("res://story/places/king_city_looks.gd")

const CREAM := Color("ecd9b4")
const PALE := Color("f5ecd8")
const WHITE := Color("eeeeea")
const TURQUOISE := Color("3fa49b")
const CORAL := Color("e0705a")
const CHARCOAL := Color("33363a")
const STEEL := Color("c9ccce")
const CONCRETE := Color("bdb4a3")
const ASPHALT := Color("5f5c57")
const RED := Color("e31d2b")
const WARM := Color("ffd49a")
const PAINTED := Color("e8e5da")
const EV_GREEN := Color("2f9455")
const SIGN_GREEN := Color("0b6b4b")
const SOIL := Color("7b6346")

# The diner's outer walls.
const WEST := 14.4
const EAST := 24.4
const NORTH := 55.4
const SOUTH := 74.4
const PANE_LOW := 0.95
const PANE_HIGH := 2.95
# The canopy: its outline and its underside.
const ROOF_X := [5.9, 14.6]
const ROOF_Z := [20.8, 46.8]
const ROOF_Y := 4.25
# Half the town's ground, and where the hills begin and stand highest.
const HALF := Vector2(56.0, 119.95)
const FOOT := 138.0
const CREST := 190.0

# What shines: its colour in COLOR, and how strongly by day and by night in UV.
const GLOW := "shader_type spatial;
uniform float night = 0.0;
void fragment() {
	vec3 tone = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = tone;
	ROUGHNESS = 0.6;
	EMISSION = tone * mix(UV.x, UV.y, clamp(night, 0.0, 1.0));
}
"
const DULL := Vector2.ZERO
const LETTERS := Vector2(0.45, 1.1)
const NEON := Vector2(0.7, 1.3)
const INSIDE := Vector2(0.28, 0.85)


## One mesh to be: corners with their normals, colours and a second pair of numbers, added shape by shape.
class Bag extends RefCounted:
	var at := PackedVector3Array()
	var normal := PackedVector3Array()
	var tone := PackedColorArray()
	var uv := PackedVector2Array()

	func corner(p: Vector3, n: Vector3, c: Color, u: Vector2) -> void:
		at.append(p)
		normal.append(n)
		tone.append(c)
		uv.append(u)

	## Seen from the side that `n` points to, whichever way round its corners come.
	func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, u := Vector2.ZERO) -> void:
		if (c - a).cross(b - a).dot(n) < 0.0:
			var t := b
			b = c
			c = t
		corner(a, n, col, u)
		corner(b, n, col, u)
		corner(c, n, col, u)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, u := Vector2.ZERO) -> void:
		tri(a, b, c, n, col, u)
		tri(a, c, d, n, col, u)

	func flat(x0: float, z0: float, x1: float, z1: float, y: float, col: Color, u := Vector2.ZERO) -> void:
		quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.UP, col, u)

	## Six faces between four corners below and the four above them.
	func hull(low: Array, high: Array, col: Color, u := Vector2.ZERO) -> void:
		var middle := Vector3.ZERO
		for p: Vector3 in low + high: middle += p / 8.0
		_face(low[0], low[1], low[2], low[3], middle, col, u)
		_face(high[0], high[1], high[2], high[3], middle, col, u)
		for i in 4: _face(low[i], low[(i + 1) % 4], high[(i + 1) % 4], high[i], middle, col, u)

	func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, middle: Vector3, col: Color, u: Vector2) -> void:
		var n := (c - a).cross(d - b).normalized()
		if n == Vector3.ZERO: return
		if n.dot((a + c) * 0.5 - middle) < 0.0: n = -n
		quad(a, b, c, d, n, col, u)

	## From one corner to the opposite one.
	func block(a: Vector3, b: Vector3, col: Color, u := Vector2.ZERO) -> void:
		hull([a, Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z)],
			[Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), b, Vector3(a.x, b.y, b.z)], col, u)

	## The same round its middle, turned.
	func box(frame: Transform3D, size: Vector3, col: Color, u := Vector2.ZERO) -> void:
		var h := size * 0.5
		var low := []
		var high := []
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			low.append(frame * Vector3(h.x * k.x, -h.y, h.z * k.y))
			high.append(frame * Vector3(h.x * k.x, h.y, h.z * k.y))
		hull(low, high, col, u)

	## A round bar, a cone or a disc, from one middle to the other.
	func bar(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, col: Color, u := Vector2.ZERO) -> void:
		var along := (b - a).normalized()
		var x := along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.BACK).normalized()
		var y := along.cross(x)
		for i in sides:
			var p := x * cos(i * TAU / sides) + y * sin(i * TAU / sides)
			var q := x * cos((i + 1) * TAU / sides) + y * sin((i + 1) * TAU / sides)
			var lean := along * (r0 - r1) / maxf(a.distance_to(b), 0.001)
			var np := (p + lean).normalized()
			var nq := (q + lean).normalized()
			_smooth([a + p * r0, a + q * r0, b + q * r1, b + p * r1], [np, nq, nq, np], col, u)
			if r0 > 0.0: tri(a, a + p * r0, a + q * r0, -along, col, u)
			if r1 > 0.0: tri(b, b + p * r1, b + q * r1, along, col, u)

	func _smooth(p: Array, n: Array, col: Color, u: Vector2) -> void:
		for t: Array in [[0, 1, 2], [0, 2, 3]]:
			if (p[t[2]] - p[t[0]]).cross(p[t[1]] - p[t[0]]).dot(n[t[0]] + n[t[1]] + n[t[2]]) < 0.0: t = [t[0], t[2], t[1]]
			for i: int in t: corner(p[i], n[i], col, u)

	func bulb(p: Vector3, r: float, col: Color, u: Vector2) -> void:
		for s: float in [-1.0, 1.0]:
			for i in 4:
				var a := Vector3(cos(i * PI * 0.5), 0, sin(i * PI * 0.5))
				var b := Vector3(cos((i + 1) * PI * 0.5), 0, sin((i + 1) * PI * 0.5))
				tri(p + a * r, p + b * r, p + Vector3.UP * s * r, (a + b + Vector3.UP * s).normalized(), col, u)

	## An outline on the plane of x and y of that frame.
	func outline(points: PackedVector2Array, frame: Transform3D, col: Color, u := Vector2.ZERO) -> void:
		var order := Geometry2D.triangulate_polygon(points)
		var p := points
		for i in range(0, order.size(), 3):
			tri(frame * Vector3(p[order[i]].x, p[order[i]].y, 0), frame * Vector3(p[order[i + 1]].x, p[order[i + 1]].y, 0),
				frame * Vector3(p[order[i + 2]].x, p[order[i + 2]].y, 0), frame.basis.z.normalized(), col, u)

	## A word with capitals so many metres high round the middle of that frame, no wider than `widest`. Three times side by side makes it
	## bold: with a font made heavier TextMesh loses every A, N and V.
	func word(text: String, high: float, frame: Transform3D, col: Color, u := Vector2.ZERO, widest := INF) -> void:
		var mesh := TextMesh.new()
		mesh.text = text
		mesh.font_size = 48
		mesh.pixel_size = high / (48.0 * 0.714)
		mesh.depth = 0.0
		mesh.curve_step = 3.0
		var box := mesh.get_aabb()
		if box.size.x < 0.001: return
		var fit := minf(1.0, widest / box.size.x)
		var arrays := mesh.get_mesh_arrays()
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array: order = arrays[Mesh.ARRAY_INDEX]
		if order.is_empty(): order = PackedInt32Array(range(points.size()))
		var middle := box.get_center()
		for copy: float in [-1.0, 0.0, 1.0]:
			var off := Vector3(copy * high * 0.028, 0, 0) - middle
			for i in range(0, order.size() - 2, 3):
				tri(frame * ((points[order[i]] + off) * fit), frame * ((points[order[i + 1]] + off) * fit),
					frame * ((points[order[i + 2]] + off) * fit), frame.basis.z.normalized(), col, u)

	func hang(root: Node3D, name: String, mat: Material, shadow := true) -> void:
		if at.is_empty(): return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = at
		arrays[Mesh.ARRAY_NORMAL] = normal
		arrays[Mesh.ARRAY_COLOR] = tone
		arrays[Mesh.ARRAY_TEX_UV] = uv
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, mat)
		var node := MeshInstance3D.new()
		node.name = name
		node.mesh = mesh
		if not shadow: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)


static func build(root: Node3D, cfg: Dictionary, _ground_y: Callable) -> Array:
	var plan: Dictionary = cfg.layout
	var g := float(plan.ground)
	var paving := Bag.new()
	var paint := Bag.new()
	var steel := Bag.new()
	var glow := Bag.new()
	var glass := Bag.new()
	var panels := Bag.new()
	var leaves := Bag.new()
	var valley := Bag.new()

	_pave(paving, plan, cfg.chargers, g)
	_canopy(paint, steel, glow, panels, plan, g)
	_pylon(steel, glow, g)
	_diner(paint, steel, glow, glass, g)
	_diner_sign(paint, steel, glow)
	_patio(paint, steel, glow, plan, g)
	_cabinets(paint, steel, glow, g)
	_highway_sign(paint, steel, glow)
	for row: Array in plan.planters: _planter(paint, row, g)
	for row: Array in plan.oaks: _oak(paint, leaves, Vector3(row[0], g, row[1]), float(row[2]), int(row[3]))
	_valley(valley)

	var shining := ShaderMaterial.new()
	shining.shader = Shader.new()
	shining.shader.code = GLOW
	shining.set_shader_parameter("night", 0.0)
	# The paving has the grain of the street beside it, laid by place.
	var worn := _painted(0.92)
	var grain := Looks._grain(Color("e6e6e6"), 0.1, 0.035, 3, 128)
	grain.generate_mipmaps()
	worn.albedo_texture = ImageTexture.create_from_image(grain)
	worn.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for i in paving.at.size(): paving.uv[i] = Vector2(paving.at[i].x, paving.at[i].z) / 4.0
	paving.hang(root, "Paving", worn, false)
	paint.hang(root, "Paint", _painted(0.8))
	steel.hang(root, "Steel", _painted(0.34, 0.55))
	glow.hang(root, "Glow", shining, false)
	glass.hang(root, "Glass", _pane(), false)
	panels.hang(root, "Panels", _panel())
	leaves.hang(root, "Leaves", _leaf())
	var far: StandardMaterial3D = Looks.materials().ground.duplicate()
	far.vertex_color_use_as_albedo = true
	valley.hang(root, "Valley", far, false)
	return [shining]


static func _painted(rough: float, metal := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = rough
	mat.metallic = metal
	return mat


static func _pane() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.36, 0.5, 0.52, 0.2)
	mat.roughness = 0.06
	mat.metallic_specular = 0.7
	return mat


## Which way a frame looks: its z along `n`, its x to the right of whoever reads it.
static func _facing(at: Vector3, n: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP.cross(n).normalized(), Vector3.UP, n.normalized()), at)


static func _bolt(high: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in [Vector2(0.12, 0.5), Vector2(-0.3, -0.06), Vector2(-0.03, -0.06), Vector2(-0.12, -0.5), Vector2(0.3, 0.08), Vector2(0.03, 0.08)]: out.append(p * high)
	return out


# The ground: asphalt among concrete, with what is painted on it a finger's breadth higher.
static func _pave(bag: Bag, plan: Dictionary, chargers: Array, g: float) -> void:
	# It laps a little over the town's pavement, or the grass shows between them.
	bag.flat(6.22, 18.6, 27.4, 54.2, g, ASPHALT)
	bag.flat(6.22, 54.2, 26.0, 75.2, g, CONCRETE)
	# The edge of the paving against the grass.
	for side: Array in [[6.22, 18.6, 6.22, 75.2, Vector3.LEFT], [6.22, 75.2, 26.0, 75.2, Vector3.BACK], [27.4, 18.6, 27.4, 54.2, Vector3.RIGHT], [26.0, 54.2, 26.0, 75.2, Vector3.RIGHT], [6.22, 18.6, 27.4, 18.6, Vector3.FORWARD]]:
		bag.quad(Vector3(side[0], g, side[1]), Vector3(side[2], g, side[3]), Vector3(side[2], 0.0, side[3]), Vector3(side[0], 0.0, side[1]), side[4], CONCRETE)
	# The way in from the street, over the lowered kerb.
	bag.flat(4.65, 47.4, 6.3, 53.4, g, CONCRETE)
	bag.quad(Vector3(3.9, 0.008, 47.4), Vector3(4.65, g, 47.4), Vector3(4.65, g, 53.4), Vector3(3.9, 0.008, 53.4), Vector3(-0.19, 0.98, 0.0), CONCRETE)
	for z: float in [47.4, 53.4]:
		bag.tri(Vector3(3.9, 0.0, z), Vector3(4.65, 0.0, z), Vector3(4.65, g, z), Vector3.FORWARD if z < 50.0 else Vector3.BACK, CONCRETE)
		bag.quad(Vector3(4.65, 0.1, z), Vector3(6.3, 0.1, z), Vector3(6.3, g, z), Vector3(4.65, g, z), Vector3.FORWARD if z < 50.0 else Vector3.BACK, CONCRETE)
	var up := g + 0.015
	# A concrete strip under the posts, and a green kerb where the street itself is a place to charge.
	bag.flat(6.3, 20.6, 8.15, 47.0, up, CONCRETE)
	bag.flat(4.5, 32.2, 4.65, 41.8, 0.138, EV_GREEN)
	var x0 := 8.25
	var x1 := 13.9
	for i in chargers.size() + 1:
		var z: float = float(chargers[0].at[2]) + 1.6 - i * 3.2
		bag.flat(x0, z - 0.06, x1, z + 0.06, up, PAINTED)
	for row: Dictionary in chargers:
		var z := float(row.at[2])
		# Read from the aisle, looking west at the posts.
		var mark := Transform3D(Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP), Vector3(12.2, up, z))
		bag.flat(11.45, z - 0.75, 12.95, z + 0.75, up, EV_GREEN)
		mark.origin.y += 0.012
		bag.outline(_bolt(1.15), mark, PAINTED)
		# A stop for the wheels.
		var low := [Vector3(8.72, g, z - 0.9), Vector3(8.94, g, z - 0.9), Vector3(8.94, g, z + 0.9), Vector3(8.72, g, z + 0.9)]
		var high := [Vector3(8.76, g + 0.12, z - 0.87), Vector3(8.9, g + 0.12, z - 0.87), Vector3(8.9, g + 0.12, z + 0.87), Vector3(8.76, g + 0.12, z + 0.87)]
		bag.hull(low, high, Color("d6cfbf"))
	# From the stalls to the diner: a light walk with a ladder of stripes over the way in.
	bag.flat(13.9, 20.6, 15.5, 47.0, up, CONCRETE)
	bag.flat(8.25, 47.0, 15.5, 47.4, up, CONCRETE)
	for i in 8: bag.flat(10.3, 47.75 + i * 0.75, 13.3, 48.15 + i * 0.75, up, PAINTED)
	# Arrows in and out.
	for way: Array in [[7.6, 52.0, 1.0], [7.6, 48.9, -1.0]]:
		var to := float(way[2])
		bag.flat(way[0] - 0.8, way[1] - 0.07, way[0] + 0.8, way[1] + 0.07, up, PAINTED)
		bag.tri(Vector3(way[0] + to * 1.4, up, way[1]), Vector3(way[0] + to * 0.7, up, way[1] - 0.35), Vector3(way[0] + to * 0.7, up, way[1] + 0.35), Vector3.UP, PAINTED)
	# The patio's tiles, cream and turquoise.
	var tile := 0.6
	for i in 11:
		for k in 25:
			bag.flat(7.0 + i * tile, 58.9 + k * tile, 7.0 + (i + 1) * tile, 58.9 + (k + 1) * tile, up, PALE if (i + k) % 2 else Color("5f9d97"))
	# Joints in the concrete before the diner.
	for i in 4: bag.flat(6.3, 54.9 + i * 1.0, WEST, 54.92 + i * 1.0, up, Color("938a79"))
	# The street's own paint: the plan of this town has none.
	for i in 29: bag.flat(-0.06, -87.0 + i * 6.0, 0.06, -84.0 + i * 6.0, 0.012, Color("d3a53a"))


static func _canopy(paint: Bag, steel: Bag, glow: Bag, panels: Bag, plan: Dictionary, g: float) -> void:
	var x0: float = ROOF_X[0]
	var x1: float = ROOF_X[1]
	var z0: float = ROOF_Z[0]
	var z1: float = ROOF_Z[1]
	var y := ROOF_Y
	paint.block(Vector3(x0 + 0.1, y, z0 + 0.1), Vector3(x1 - 0.1, y + 0.2, z1 - 0.1), WHITE)
	# Ribs under it, and a line of light down the middle of each pair of bays.
	var count := 40
	for i in count:
		var z := lerpf(z0 + 0.4, z1 - 0.4, i / float(count - 1))
		paint.block(Vector3(x0 + 0.12, y - 0.07, z - 0.05), Vector3(x1 - 0.12, y, z + 0.05), Color("dcdcd6"))
	for row: float in [24.2, 30.6, 37.0, 43.4]:
		for off: float in [-1.55, 1.55]: glow.block(Vector3(8.6, y - 0.1, row + off - 0.06), Vector3(13.4, y - 0.071, row + off + 0.06), Color("fff3df"), Vector2(0.55, 3.0))
	# White round all four sides, with the red line in it.
	for side: Array in [[x0, z0, x1, z0, Vector3.FORWARD], [x0, z1, x1, z1, Vector3.BACK], [x0, z0, x0, z1, Vector3.LEFT], [x1, z0, x1, z1, Vector3.RIGHT]]:
		var n: Vector3 = side[4]
		var a := Vector3(side[0], y - 0.12, side[1])
		var b := Vector3(side[2], y + 0.42, side[3])
		var deep: Vector3 = n.abs() * 0.06
		paint.block(a - deep, b + deep, WHITE)
		var c := Vector3(side[0], y - 0.02, side[1]) + n * 0.063 - deep
		var d := Vector3(side[2], y + 0.07, side[3]) + n * 0.063 + deep
		glow.block(c, d, RED, Vector2(0.9, 1.3))
	glow.word("KING CITY SUPERCHARGER · 8 STALLS", 0.2, _facing(Vector3(x0 - 0.075, y + 0.24, 33.8), Vector3.LEFT), CHARCOAL)
	glow.word("SUPERCHARGER", 0.2, _facing(Vector3(10.25, y + 0.24, z1 + 0.075), Vector3.BACK), CHARCOAL)
	# A tapered stem between each pair of posts, a short arm to the street and a long one over the cars.
	var px := float(plan.posts_x)
	for z: float in plan.columns:
		steel.hull(_ring(px, z, 0.21, 0.21, g), _ring(px, z, 0.13, 0.17, 3.05), CHARCOAL)
		paint.block(Vector3(px - 0.3, g, z - 0.3), Vector3(px + 0.3, g + 0.06, z + 0.3), CONCRETE)
		for to: float in [x0 + 0.5, x1 - 1.1]:
			var s := signf(to - px)
			steel.hull([Vector3(px - s * 0.13, 2.75, z - 0.12), Vector3(px - s * 0.13, 2.75, z + 0.12), Vector3(px - s * 0.13, 3.25, z + 0.12), Vector3(px - s * 0.13, 3.25, z - 0.12)],
				[Vector3(to, y - 0.16, z - 0.07), Vector3(to, y - 0.16, z + 0.07), Vector3(to, y, z + 0.07), Vector3(to, y, z - 0.07)], CHARCOAL)
	# Rows of panels that lean south. Their picture is one panel, so UV counts panels.
	var lean := deg_to_rad(13.0)
	var long := 2.9
	var across := 8
	for i in 8:
		var south := z1 - 0.3 - i * 3.2
		var low := y + 0.5
		var a := Vector3(x0 + 0.25, low, south)
		var b := Vector3(x1 - 0.25, low, south)
		var back := Vector3(0, sin(lean) * long, -cos(lean) * long)
		var n := Vector3(0, cos(lean), sin(lean))
		var p := [a, b, b + back, a + back]
		var u := [Vector2(0, 2), Vector2(across, 2), Vector2(across, 0), Vector2.ZERO]
		for t: int in [0, 2, 1, 0, 3, 2]: panels.corner(p[t], n, Color.WHITE, u[t])
		steel.quad(p[0] - n * 0.04, p[1] - n * 0.04, p[2] - n * 0.04, p[3] - n * 0.04, -n, Color("8f9498"))
		for x: float in [x0 + 0.6, (x0 + x1) * 0.5, x1 - 0.6]:
			steel.block(Vector3(x - 0.03, y + 0.2, south + back.z + 0.05), Vector3(x + 0.03, low + back.y - 0.05, south + back.z + 0.11), STEEL)


static func _ring(x: float, z: float, hx: float, hz: float, y: float) -> Array:
	return [Vector3(x - hx, y, z - hz), Vector3(x + hx, y, z - hz), Vector3(x + hx, y, z + hz), Vector3(x - hx, y, z + hz)]


# Fourteen metres, read from both ends of the street.
static func _pylon(steel: Bag, glow: Bag, g: float) -> void:
	var x := 8.4
	var z := 55.6
	for off: float in [-0.9, 0.9]: steel.hull(_ring(x + off, z, 0.16, 0.24, g), _ring(x + off, z, 0.12, 0.2, 7.4), CHARCOAL)
	steel.block(Vector3(x - 1.8, 7.3, z - 0.26), Vector3(x + 1.8, 13.9, z + 0.26), CHARCOAL)
	for s: float in [-1.0, 1.0]:
		var n := Vector3(0, 0, s)
		var face := z + s * 0.272
		glow.block(Vector3(x - 1.82, 7.3, z + s * 0.2), Vector3(x - 1.72, 13.9, z + s * 0.28), RED, NEON)
		glow.block(Vector3(x + 1.72, 7.3, z + s * 0.2), Vector3(x + 1.82, 13.9, z + s * 0.28), RED, NEON)
		glow.quad(Vector3(x - 1.62, 10.75, face), Vector3(x + 1.62, 10.75, face), Vector3(x + 1.62, 13.7, face), Vector3(x - 1.62, 13.7, face), n, RED, Vector2(0.35, 0.75))
		glow.outline(_bolt(2.3), _facing(Vector3(x, 12.22, face + s * 0.012), n), Color.WHITE, LETTERS)
		glow.word("KING CITY", 0.44, _facing(Vector3(x, 10.3, face), n), Color.WHITE, LETTERS, 3.1)
		glow.word("SUPERCHARGER", 0.36, _facing(Vector3(x, 9.58, face), n), Color.WHITE, LETTERS, 3.1)
		glow.word("8 STALLS", 0.36, _facing(Vector3(x, 8.95, face), n), Color.WHITE, LETTERS, 3.1)
		glow.quad(Vector3(x - 1.62, 7.5, face), Vector3(x + 1.62, 7.5, face), Vector3(x + 1.62, 8.5, face), Vector3(x - 1.62, 8.5, face), n, TURQUOISE, Vector2(0.25, 0.6))
		glow.word("VALLEY DINER", 0.32, _facing(Vector3(x, 8.0, face + s * 0.012), n), PALE, LETTERS, 2.9)


# How high the diner's roof begins over there: it rises towards the street.
static func _soffit(x: float) -> float:
	return remap(x, 12.4, 24.9, 4.05, 3.45)


static func _diner(paint: Bag, steel: Bag, glow: Bag, glass: Bag, g: float) -> void:
	var t := 0.25
	var top := _soffit(WEST) + 0.02
	# The street front: what is left between its openings.
	for pier: Array in [[NORTH, 56.0], [58.4, 59.1], [60.7, 61.0], [73.6, SOUTH]]: paint.block(Vector3(WEST, g, pier[0]), Vector3(WEST + t, top, pier[1]), CREAM)
	paint.block(Vector3(WEST, PANE_HIGH, 56.0), Vector3(WEST + t, top, 73.6), CREAM)
	paint.block(Vector3(WEST, g, 56.0), Vector3(WEST + t, 1.05, 58.4), CREAM)
	paint.block(Vector3(WEST, g, 61.0), Vector3(WEST + t, PANE_LOW, 73.6), CREAM)
	# Its north side, glazed as far as the kitchen, and the two plain ones.
	paint.block(Vector3(WEST + t, g, NORTH), Vector3(20.2, PANE_LOW, NORTH + t), CREAM)
	paint.block(Vector3(20.2, g, NORTH), Vector3(EAST, PANE_HIGH, NORTH + t), CREAM)
	for z: float in [NORTH, SOUTH - t]:
		paint.hull([Vector3(WEST + t, PANE_HIGH, z), Vector3(EAST, PANE_HIGH, z), Vector3(EAST, PANE_HIGH, z + t), Vector3(WEST + t, PANE_HIGH, z + t)],
			[Vector3(WEST + t, _soffit(WEST + t), z), Vector3(EAST, _soffit(EAST), z), Vector3(EAST, _soffit(EAST), z + t), Vector3(WEST + t, _soffit(WEST + t), z + t)], CREAM)
	paint.block(Vector3(WEST + t, g, SOUTH - t), Vector3(EAST, PANE_HIGH, SOUTH), CREAM)
	paint.block(Vector3(EAST - t, g, NORTH + t), Vector3(EAST, _soffit(EAST), SOUTH - t), CREAM)
	paint.block(Vector3(EAST, g, 62.0), Vector3(EAST + 0.04, 2.3, 63.0), TURQUOISE)
	# Coral tiles round the order window.
	paint.block(Vector3(WEST - 0.03, g, 55.9), Vector3(WEST, 1.05, 58.5), CORAL)
	# Fluted steel below the glass and a band above it, round the corner.
	_flutes(steel, Vector3(WEST, g + 0.06, 73.6), Vector3(WEST, g + 0.06, 60.95), Vector3.LEFT, 0.72, 6)
	_flutes(steel, Vector3(WEST, g + 0.06, NORTH), Vector3(20.2, g + 0.06, NORTH), Vector3.FORWARD, 0.72, 6)
	_flutes(steel, Vector3(WEST, PANE_HIGH + 0.05, SOUTH), Vector3(WEST, PANE_HIGH + 0.05, NORTH), Vector3.LEFT, 0.3, 3)
	_flutes(steel, Vector3(WEST, PANE_HIGH + 0.05, NORTH), Vector3(EAST, PANE_HIGH + 0.05, NORTH), Vector3.FORWARD, 0.3, 3)
	# Glass, its bars and its sills.
	var x := WEST + 0.1
	glass.quad(Vector3(x, PANE_LOW, 61.0), Vector3(x, PANE_LOW, 73.6), Vector3(x, PANE_HIGH, 73.6), Vector3(x, PANE_HIGH, 61.0), Vector3.LEFT, Color.WHITE)
	glass.quad(Vector3(x, g, 59.1), Vector3(x, g, 60.7), Vector3(x, PANE_HIGH, 60.7), Vector3(x, PANE_HIGH, 59.1), Vector3.LEFT, Color.WHITE)
	glass.quad(Vector3(WEST + t, PANE_LOW, NORTH + 0.1), Vector3(20.2, PANE_LOW, NORTH + 0.1), Vector3(20.2, PANE_HIGH, NORTH + 0.1), Vector3(WEST + t, PANE_HIGH, NORTH + 0.1), Vector3.FORWARD, Color.WHITE)
	for i in 7:
		var z := 61.0 + i * 2.1
		steel.block(Vector3(WEST + 0.03, PANE_LOW, z - 0.035), Vector3(WEST + 0.17, PANE_HIGH, z + 0.035), STEEL)
	for i in 4:
		var at := lerpf(WEST + t, 20.2, i / 3.0)
		steel.block(Vector3(at - 0.035, PANE_LOW, NORTH + 0.03), Vector3(at + 0.035, PANE_HIGH, NORTH + 0.17), STEEL)
	steel.block(Vector3(WEST - 0.06, PANE_LOW - 0.05, 60.95), Vector3(WEST + 0.2, PANE_LOW + 0.02, 73.65), STEEL)
	steel.block(Vector3(WEST, PANE_LOW - 0.05, NORTH - 0.06), Vector3(20.25, PANE_LOW + 0.02, NORTH + 0.2), STEEL)
	# Two doors with long handles.
	for z: float in [59.1, 59.87, 60.63]: steel.block(Vector3(WEST + 0.03, g, z), Vector3(WEST + 0.17, PANE_HIGH, z + 0.07), STEEL)
	for y: float in [g, 1.05, 2.35, PANE_HIGH - 0.08]: steel.block(Vector3(WEST + 0.04, y, 59.1), Vector3(WEST + 0.16, y + 0.08, 60.7), STEEL)
	for z: float in [59.72, 60.08]: steel.bar(Vector3(WEST - 0.05, 0.95, z), Vector3(WEST - 0.05, 1.65, z), 0.018, 0.018, 6, STEEL)
	_order_window(paint, steel, glow, g)
	_inside(glow, g)
	# The roof: turquoise above, pale below, a line of coral neon along its edge.
	var rx0 := 12.4
	var rx1 := 24.9
	var rz0 := 54.0
	var rz1 := 75.0
	var thick := Vector3.UP * 0.3
	var under := [Vector3(rx0, _soffit(rx0), rz0), Vector3(rx1, _soffit(rx1), rz0), Vector3(rx1, _soffit(rx1), rz1), Vector3(rx0, _soffit(rx0), rz1)]
	paint.hull(under, under.map(func(p: Vector3) -> Vector3: return p + thick), TURQUOISE)
	var drop := Vector3.DOWN * 0.012
	paint.quad(under[0] + drop, under[1] + drop, under[2] + drop, under[3] + drop, Vector3.DOWN, PALE)
	for edge: Array in [[0, 3, Vector3.LEFT], [0, 1, Vector3.FORWARD], [3, 2, Vector3.BACK]]:
		var out: Vector3 = edge[2] * 0.04
		var p: Vector3 = under[edge[0]] + Vector3.UP * 0.1
		var q: Vector3 = under[edge[1]] + Vector3.UP * 0.1
		glow.hull([p, q, q + out, p + out], [p + Vector3.UP * 0.07, q + Vector3.UP * 0.07, q + out + Vector3.UP * 0.07, p + out + Vector3.UP * 0.07], CORAL, NEON)
	# Small lamps in the overhang.
	for i in 10: glow.bar(Vector3(13.3, _soffit(13.3) - 0.03, 55.6 + i * 2.1), Vector3(13.3, _soffit(13.3) - 0.014, 55.6 + i * 2.1), 0.09, 0.09, 8, WARM, Vector2(0.5, 3.0))
	# What a kitchen has on its roof.
	steel.block(Vector3(21.0, 3.7, 57.2), Vector3(22.8, 4.9, 58.8), Color("aeb2b0"))
	steel.bar(Vector3(22.2, 3.7, 61.2), Vector3(22.2, 5.2, 61.2), 0.22, 0.22, 10, STEEL)
	steel.bar(Vector3(22.2, 5.2, 61.2), Vector3(22.2, 5.4, 61.2), 0.36, 0.1, 10, STEEL)


## Half-round bands one above the other along a wall.
static func _flutes(bag: Bag, a: Vector3, b: Vector3, n: Vector3, high: float, count: int) -> void:
	var each := high / count
	for i in count:
		for k in 4:
			var p := PI * k / 4.0
			var q := PI * (k + 1) / 4.0
			var lp := Vector3.UP * (i * each + each * 0.5 * (1.0 - cos(p))) + n * (0.01 + sin(p) * 0.045)
			var lq := Vector3.UP * (i * each + each * 0.5 * (1.0 - cos(q))) + n * (0.01 + sin(q) * 0.045)
			var np := (Vector3.DOWN * cos(p) + n * sin(p)).normalized()
			var nq := (Vector3.DOWN * cos(q) + n * sin(q)).normalized()
			bag._smooth([a + lp, b + lp, b + lq, a + lq], [np, np, nq, nq], STEEL, Vector2.ZERO)


static func _order_window(paint: Bag, steel: Bag, glow: Bag, _g: float) -> void:
	steel.block(Vector3(WEST - 0.4, 1.05, 55.95), Vector3(WEST + 0.3, 1.1, 58.45), STEEL)
	for z: float in [56.3, 58.1]: steel.block(Vector3(WEST - 0.34, 0.8, z - 0.02), Vector3(WEST - 0.03, 1.05, z + 0.02), STEEL)
	steel.block(Vector3(WEST + 0.03, 1.1, 57.17), Vector3(WEST + 0.17, PANE_HIGH, 57.23), STEEL)
	# A striped awning.
	for i in 10:
		var z := 55.9 + i * 0.26
		var tone := CORAL if i % 2 == 0 else PALE
		paint.hull([Vector3(WEST, 2.9, z), Vector3(WEST, 2.9, z + 0.26), Vector3(WEST - 1.0, 2.52, z + 0.26), Vector3(WEST - 1.0, 2.52, z)],
			[Vector3(WEST, 2.93, z), Vector3(WEST, 2.93, z + 0.26), Vector3(WEST - 1.0, 2.55, z + 0.26), Vector3(WEST - 1.0, 2.55, z)], tone)
		paint.block(Vector3(WEST - 1.02, 2.34, z), Vector3(WEST - 1.0, 2.55, z + 0.26), tone)
	# Words on a board over it, between the awning and the roof.
	glow.block(Vector3(WEST - 0.14, 3.34, 55.95), Vector3(WEST - 0.06, 3.84, 58.45), TURQUOISE, Vector2(0.2, 0.9))
	glow.word("ORDER HERE", 0.24, _facing(Vector3(WEST - 0.15, 3.59, 57.2), Vector3.LEFT), PALE, LETTERS, 2.3)
	# Napkins, mustard, ketchup and a bell on the sill.
	paint.block(Vector3(WEST - 0.3, 1.1, 56.15), Vector3(WEST - 0.16, 1.22, 56.3), CHARCOAL)
	paint.bar(Vector3(WEST - 0.22, 1.1, 56.45), Vector3(WEST - 0.22, 1.28, 56.45), 0.03, 0.012, 8, Color("d9a21b"))
	paint.bar(Vector3(WEST - 0.22, 1.1, 56.55), Vector3(WEST - 0.22, 1.28, 56.55), 0.03, 0.012, 8, Color("b32018"))
	steel.bar(Vector3(WEST - 0.2, 1.1, 58.1), Vector3(WEST - 0.2, 1.15, 58.1), 0.05, 0.015, 8, STEEL)


# The room as it is seen through the glass, lit by itself. Nobody goes in.
static func _inside(glow: Bag, g: float) -> void:
	var y := g + 0.01
	var x0 := WEST + 0.25
	var z0 := NORTH + 0.25
	var z1 := SOUTH - 0.25
	var back := 20.2
	for i in 7:
		for k in 24:
			var a := Vector2(x0 + i * 0.793, z0 + k * 0.771)
			glow.flat(a.x, a.y, a.x + 0.793, a.y + 0.771, y, Color("e9dcc2") if (i + k) % 2 else Color("3b3a3a"), INSIDE)
	glow.quad(Vector3(x0, PANE_HIGH, z0), Vector3(back, PANE_HIGH, z0), Vector3(back, PANE_HIGH, z1), Vector3(x0, PANE_HIGH, z1), Vector3.DOWN, Color("f6e6c8"), INSIDE)
	glow.quad(Vector3(back, y, z0), Vector3(back, y, z1), Vector3(back, PANE_HIGH, z1), Vector3(back, PANE_HIGH, z0), Vector3.LEFT, Color("efcf98"), INSIDE)
	glow.quad(Vector3(x0, y, z1), Vector3(back, y, z1), Vector3(back, PANE_HIGH, z1), Vector3(x0, PANE_HIGH, z1), Vector3.FORWARD, Color("efcf98"), INSIDE)
	# The kitchen behind the order window, apart from the room.
	glow.block(Vector3(x0 + 0.2, y, 58.75), Vector3(back, PANE_HIGH, 58.85), Color("d9e2dd"), INSIDE)
	glow.block(Vector3(16.6, y, 56.0), Vector3(17.2, 1.1, 58.6), Color("b9bfc0"), INSIDE)
	glow.block(Vector3(16.5, 2.2, 56.0), Vector3(17.3, 2.9, 58.6), Color("a7adae"), INSIDE)
	# A turquoise dado, shelves and a menu in lights behind the counter.
	glow.block(Vector3(back - 0.04, y, 59.0), Vector3(back, 1.15, z1), TURQUOISE, INSIDE)
	for i in 3:
		var z := 61.2 + i * 3.6
		glow.block(Vector3(back - 0.08, 1.85, z), Vector3(back - 0.02, 2.65, z + 2.9), Color("2c3a3c"), DULL)
		for k in 4: glow.block(Vector3(back - 0.1, 1.98 + k * 0.16, z + 0.2), Vector3(back - 0.08, 2.03 + k * 0.16, z + 1.5 + 0.35 * (k % 3)), Color("ffe9bd"), Vector2(0.6, 1.8))
	# The counter with its stools.
	glow.block(Vector3(18.3, y, 60.4), Vector3(18.9, 1.08, 73.0), CORAL, INSIDE)
	glow.block(Vector3(18.1, 1.08, 60.3), Vector3(19.0, 1.14, 73.1), Color("f4efe2"), INSIDE)
	for i in 9:
		var z := 61.0 + i * 1.4
		glow.bar(Vector3(17.6, y, z), Vector3(17.6, 0.72, z), 0.04, 0.04, 6, Color("c3c6c7"), INSIDE)
		glow.bar(Vector3(17.6, 0.72, z), Vector3(17.6, 0.84, z), 0.19, 0.19, 10, CORAL, INSIDE)
	# Booths along the windows, a lamp over each table.
	for i in 6:
		var z := 61.2 + i * 2.1
		for s: float in [0.0, 1.6]:
			glow.block(Vector3(14.85, y, z + s), Vector3(16.2, 0.55, z + s + 0.45), CORAL.darkened(0.12), INSIDE)
			var b := z + s + (0.0 if s == 0.0 else 0.33)
			glow.block(Vector3(14.85, 0.55, b), Vector3(16.2, 1.25, b + 0.12), CORAL, INSIDE)
		glow.block(Vector3(14.85, 0.78, z + 0.65), Vector3(16.1, 0.83, z + 1.4), Color("f4efe2"), INSIDE)
		glow.bar(Vector3(15.5, 2.25, z + 1.02), Vector3(15.5, 2.95, z + 1.02), 0.01, 0.01, 4, CHARCOAL, DULL)
		glow.bar(Vector3(15.5, 2.02, z + 1.02), Vector3(15.5, 2.25, z + 1.02), 0.2, 0.05, 10, WARM, Vector2(0.9, 3.0))


# Two boards in a V on the roof, so that it is read from either end of the street.
static func _diner_sign(paint: Bag, steel: Bag, glow: Bag) -> void:
	var apex := Vector3(13.5, 6.2, 65.0)
	var turn := deg_to_rad(34.0)
	var wide := 6.4
	for s: float in [-1.0, 1.0]:
		var along := Vector3(sin(turn), 0, s * cos(turn))
		var n := Vector3(-cos(turn), 0, s * sin(turn))
		var frame := _facing(apex + along * wide * 0.5, n)
		paint.box(frame.translated_local(Vector3(0, 0, -0.14)), Vector3(wide, 2.1, 0.24), TURQUOISE)
		# A coral frame round it.
		for edge: Array in [[0.0, 1.0, wide, 0.1], [0.0, -1.0, wide, 0.1], [-wide * 0.5 + 0.05, 0.0, 0.1, 2.1], [wide * 0.5 - 0.05, 0.0, 0.1, 2.1]]:
			glow.box(frame.translated_local(Vector3(edge[0], edge[1], 0.0)), Vector3(edge[2], edge[3], 0.07), CORAL, NEON)
		glow.word("SALINAS VALLEY", 0.42, frame.translated_local(Vector3(0, 0.52, 0.01)), PALE, LETTERS, wide - 0.9)
		glow.word("DINER", 0.92, frame.translated_local(Vector3(0, -0.38, 0.01)), Color("ffdf9e"), LETTERS, wide - 0.9)
		for side: float in [-1.0, 1.0]:
			for k in 3: glow.bulb(frame * Vector3(side * (wide * 0.5 - 0.5 - k * 0.3), -0.38, 0.03), 0.07, WARM, NEON)
		for k: float in [0.15, 0.5, 0.9]:
			var p := apex + along * wide * k - n * 0.14
			steel.bar(Vector3(p.x, _soffit(p.x) + 0.28, p.z), Vector3(p.x, 5.2, p.z), 0.05, 0.05, 6, CHARCOAL)
	# A star on a mast where the two meet.
	steel.bar(Vector3(apex.x + 0.1, 4.25, apex.z), Vector3(apex.x + 0.1, 8.5, apex.z), 0.07, 0.04, 8, STEEL)
	var star := Vector3(apex.x + 0.1, 8.5, apex.z)
	glow.bulb(star, 0.2, Color("ffe2a0"), NEON)
	for i in 14:
		var h := 1.0 - 2.0 * (i + 0.5) / 14.0
		var r := sqrt(1.0 - h * h)
		var to := Vector3(r * cos(i * 2.39996), h, r * sin(i * 2.39996))
		glow.bar(star + to * 0.1, star + to * (0.75 if i % 2 else 0.5), 0.035, 0.0, 4, Color("ffcf70"), NEON)


static func _patio(paint: Bag, steel: Bag, glow: Bag, plan: Dictionary, g: float) -> void:
	var shades := [TURQUOISE, CORAL, Color("e6b24c"), TURQUOISE]
	for i: int in plan.tables.size():
		var at := Vector3(plan.tables[i][0], g, plan.tables[i][1])
		# A round table on a foot, and a bench on each side of it.
		paint.bar(at + Vector3.UP * 0.7, at + Vector3.UP * 0.75, 0.55, 0.55, 16, PALE)
		steel.bar(at + Vector3.UP * 0.69, at + Vector3.UP * 0.735, 0.565, 0.565, 16, STEEL)
		steel.bar(at, at + Vector3.UP * 0.7, 0.07, 0.05, 8, CHARCOAL)
		steel.bar(at, at + Vector3.UP * 0.03, 0.3, 0.26, 12, CHARCOAL)
		for k in 4:
			var turned := Transform3D(Basis(Vector3.UP, k * PI * 0.5), at)
			paint.box(turned.translated_local(Vector3(0, 0.425, 0.9)), Vector3(0.95, 0.05, 0.36), shades[i])
			for side: float in [-0.36, 0.36]: steel.box(turned.translated_local(Vector3(side, 0.2, 0.9)), Vector3(0.04, 0.4, 0.26), CHARCOAL)
		# The umbrella: eight fields in two colours.
		steel.bar(at + Vector3.UP * 0.75, at + Vector3.UP * 2.78, 0.022, 0.022, 6, STEEL)
		var tip := at + Vector3.UP * 2.74
		for k in 8:
			var a := at + Vector3(cos(k * TAU / 8) * 1.4, 2.28, sin(k * TAU / 8) * 1.4)
			var b := at + Vector3(cos((k + 1) * TAU / 8) * 1.4, 2.28, sin((k + 1) * TAU / 8) * 1.4)
			var n := (b - tip).cross(a - tip).normalized()
			if n.y < 0.0: n = -n
			var tone: Color = shades[i] if k % 2 == 0 else PALE
			paint.tri(tip, a, b, n, tone)
			paint.tri(tip, a, b, -n, tone.darkened(0.15))
			var hem := Vector3.DOWN * 0.13
			var out := (Vector3(a.x + b.x, 0, a.z + b.z) * 0.5 - Vector3(at.x, 0, at.z)).normalized()
			paint.quad(a, b, b + hem, a + hem, out, tone)
			paint.quad(a, b, b + hem, a + hem, -out, tone.darkened(0.15))
		paint.bar(at + Vector3(0.2, 0.75, -0.12), at + Vector3(0.2, 0.86, -0.12), 0.05, 0.05, 6, Color("b32018"))
	# The pergola over the two tables at the south end.
	var timber := Color("9a6a43")
	for x: float in [7.5, 12.0]:
		for z: float in [66.0, 73.5]: paint.block(Vector3(x - 0.08, g, z - 0.08), Vector3(x + 0.08, 3.1, z + 0.08), timber)
		paint.block(Vector3(x - 0.06, 3.1, 65.6), Vector3(x + 0.06, 3.3, 73.9), timber)
	for i in 21:
		var z := 65.8 + i * 0.395
		paint.block(Vector3(7.0, 3.3, z - 0.03), Vector3(12.35, 3.42, z + 0.03), timber.lightened(0.08))
	# Strings of bulbs from a mast and the pergola to the diner's eaves.
	steel.bar(Vector3(7.5, g, 58.8), Vector3(7.5, 3.75, 58.8), 0.045, 0.035, 8, CHARCOAL)
	var eave := 12.45
	for line: Array in [[Vector3(7.5, 3.7, 58.8), Vector3(eave, 4.0, 59.4)], [Vector3(7.5, 3.7, 58.8), Vector3(eave, 4.0, 65.4)],
		[Vector3(7.5, 3.35, 65.6), Vector3(eave, 4.0, 62.6)], [Vector3(7.5, 3.7, 58.8), Vector3(7.5, 3.35, 65.6)]]:
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		var count := ceili(a.distance_to(b) / 0.5)
		var last := a
		for i in range(1, count + 1):
			var k := i / float(count)
			var p := a.lerp(b, k) + Vector3.DOWN * 0.45 * 4.0 * k * (1.0 - k)
			steel.bar(last, p, 0.008, 0.008, 3, CHARCOAL)
			if i < count: glow.bulb(p + Vector3.DOWN * 0.07, 0.055, WARM, Vector2(0.8, 2.6))
			last = p


# What feeds the posts, at the north end behind the last stall.
static func _cabinets(paint: Bag, steel: Bag, glow: Bag, g: float) -> void:
	paint.block(Vector3(15.1, g, 19.05), Vector3(20.1, g + 0.1, 20.15), CONCRETE)
	for i in 4:
		var x := 15.25 + i * 1.2
		paint.block(Vector3(x, g + 0.1, 19.15), Vector3(x + 1.1, 2.1, 20.05), WHITE)
		glow.block(Vector3(x + 0.1, 1.86, 20.05), Vector3(x + 1.0, 1.9, 20.065), RED, NEON)
		for k in 6: steel.block(Vector3(x + 0.15, 0.5 + k * 0.1, 20.05), Vector3(x + 0.95, 0.54 + k * 0.1, 20.07), Color("9ea2a4"))


static func _highway_sign(paint: Bag, steel: Bag, glow: Bag) -> void:
	var z := -78.0
	for x: float in [5.5, 9.7]: steel.block(Vector3(x - 0.08, 0.1, z - 0.08), Vector3(x + 0.08, 4.5, z + 0.08), Color("8d9294"))
	paint.block(Vector3(5.1, 2.5, z + 0.08), Vector3(10.1, 4.7, z + 0.13), PAINTED)
	var face := z + 0.137
	glow.quad(Vector3(5.16, 2.56, face), Vector3(10.04, 2.56, face), Vector3(10.04, 4.64, face), Vector3(5.16, 4.64, face), Vector3.BACK, SIGN_GREEN, Vector2(0.0, 0.5))
	var shown := Vector2(0.05, 0.9)
	face += 0.01
	# The font has no arrow.
	glow.outline(PackedVector2Array([Vector2(-0.42, 0), Vector2(-0.05, 0.3), Vector2(-0.05, 0.1), Vector2(0.42, 0.1), Vector2(0.42, -0.1), Vector2(-0.05, -0.1), Vector2(-0.05, -0.3)]),
		_facing(Vector3(5.85, 4.08, face), Vector3.BACK), Color.WHITE, shown)
	glow.word("HIGHWAY 1", 0.46, _facing(Vector3(8.15, 4.08, face), Vector3.BACK), Color.WHITE, shown, 3.4)
	glow.word("BIG SUR / MCWAY FALLS", 0.32, _facing(Vector3(7.6, 3.1, face), Vector3.BACK), Color.WHITE, shown, 4.5)


static func _planter(paint: Bag, row: Array, g: float) -> void:
	var a := Vector3(row[0], g, row[1])
	var b := Vector3(row[2], g + 0.4, row[3])
	paint.block(a, b, CONCRETE.lightened(0.08))
	paint.flat(a.x + 0.15, a.z + 0.15, b.x - 0.15, b.z - 0.15, b.y + 0.006, SOIL)
	# Tufts of dry grass.
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(row)
	for i in ceili((b.x - a.x) * (b.z - a.z) * 0.9):
		var p := Vector3(dice.randf_range(a.x + 0.35, b.x - 0.35), b.y, dice.randf_range(a.z + 0.35, b.z - 0.35))
		var tone := Color("c9a95c").lerp(Color("8d9257"), dice.randf())
		for k in 9:
			var way := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * dice.randf_range(0.1, 0.34)
			paint.bar(p + way * 0.12, p + way + Vector3.UP * dice.randf_range(0.3, 0.6), 0.02, 0.0, 3, tone)


## A valley oak: a short bent trunk, limbs that go out level and droop, and a broad crown in clumps.
static func _oak(paint: Bag, leaves: Bag, foot: Vector3, size: float, seed_: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_ * 7919
	var bark := Color("6f6253")
	var at := foot
	var thick := 0.34 * size
	var lean := dice.randf() * TAU
	for i in 3:
		var to := at + Vector3(cos(lean) * 0.22, 0.75, sin(lean) * 0.22) * size
		paint.bar(at, to, thick * (1.25 if i == 0 else 1.0), thick * 0.88, 8, bark)
		at = to
		thick *= 0.88
		lean += dice.randf_range(1.2, 2.6)
	var heart := foot + Vector3.UP * 3.6 * size
	var clumps: Array[Vector3] = [heart + Vector3.UP * 1.5 * size]
	var limbs := 6
	for i in limbs:
		var turn := lean + i * TAU / limbs + dice.randf_range(-0.3, 0.3)
		var out := Vector3(cos(turn), 0, sin(turn))
		var from := at + Vector3.DOWN * dice.randf_range(0.0, 0.5) * size
		var knee := from + (out * dice.randf_range(0.8, 1.1) + Vector3.UP * dice.randf_range(0.7, 1.1)).rotated(Vector3.UP, 0.3) * size
		var end := knee + (out.rotated(Vector3.UP, dice.randf_range(-0.6, 0.6)) * 1.1 + Vector3.UP * dice.randf_range(0.1, 0.5)) * size
		paint.bar(from, knee, thick * 0.55, thick * 0.38, 6, bark)
		paint.bar(knee, end, thick * 0.38, thick * 0.12, 5, bark)
		clumps.append(end)
		clumps.append(knee + Vector3.UP * 0.8 * size)
	for clump in clumps:
		var wide := dice.randf_range(0.95, 1.25) * size
		for i in 15:
			var h := 1.0 - 2.0 * (i + 0.5) / 15.0
			var turn := i * 2.39996 + dice.randf() * 0.6
			var off := Vector3(cos(turn) * sqrt(1.0 - h * h), h * 0.62, sin(turn) * sqrt(1.0 - h * h)) * wide * dice.randf_range(0.55, 0.95)
			var p := clump + off
			# Lit as one round crown, and darker within and below.
			var n := ((p - heart) * Vector3(1.0, 1.3, 1.0) + Vector3.UP * 0.6 * size).normalized()
			var deep := clampf((p - heart).length() / (2.6 * size), 0.0, 1.0)
			var tone := Color.WHITE * lerpf(0.5, 1.05, deep) * lerpf(0.82, 1.0, clampf(n.y + 0.5, 0.0, 1.0))
			tone.a = 1.0
			var frame := Basis(Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 1), dice.randf_range(-1, 1)).normalized(), dice.randf() * TAU)
			_card(leaves, p, frame.x * 0.72 * size, frame.y * 0.72 * size, n, tone)


# One card with leaves on it, the same from both sides and lit alike.
static func _card(bag: Bag, p: Vector3, x: Vector3, y: Vector3, n: Vector3, tone: Color) -> void:
	var at := [p - x - y, p + x - y, p + x + y, p - x + y]
	var u := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for i: int in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]: bag.corner(at[i], n, tone, u[i])


## Lobed leaves scattered over a picture, clear between them.
static func _leaf() -> StandardMaterial3D:
	const WIDE := 128
	var ground := Color("5f6b38")
	ground.a = 0.0
	var picture := Image.create_empty(WIDE, WIDE, false, Image.FORMAT_RGBA8)
	picture.fill(ground)
	var dice := RandomNumberGenerator.new()
	dice.seed = 41
	for i in 120:
		var turn := dice.randf() * TAU
		var away := sqrt(dice.randf()) * 52.0
		var middle := Vector2(64, 64) + Vector2(cos(turn), sin(turn)) * away
		var along := Vector2.from_angle(dice.randf() * TAU)
		var long := dice.randf_range(6.5, 10.5)
		var tone := Color("48582c").lerp(Color("8b8f4a"), dice.randf())
		for y in range(maxi(0, int(middle.y - long)), mini(WIDE, int(middle.y + long) + 1)):
			for x in range(maxi(0, int(middle.x - long)), mini(WIDE, int(middle.x + long) + 1)):
				var d := Vector2(x, y) - middle
				var k := d.dot(along) / long
				if absf(k) > 1.0: continue
				if absf(d.dot(along.orthogonal())) < long * 0.5 * sqrt(1.0 - k * k) * (0.78 + 0.22 * cos(k * 15.0)): picture.set_pixel(x, y, tone)
	picture.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(picture)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	# Low, or the crowns thin out in the distance as the picture grows smaller.
	mat.alpha_scissor_threshold = 0.3
	mat.roughness = 0.9
	mat.metallic_specular = 0.2
	return mat


## One panel: six cells by nine in a light frame.
static func _panel() -> StandardMaterial3D:
	var picture := Image.create_empty(96, 144, false, Image.FORMAT_RGB8)
	picture.fill(Color("a9b0b6"))
	picture.fill_rect(Rect2i(3, 3, 90, 138), Color("46597a"))
	for x in 6:
		for y in 9: picture.fill_rect(Rect2i(4 + x * 15, 4 + y * 15 + y / 3, 13, 13), Color("12234a") if (x + y) % 2 else Color("152952"))
	picture.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(picture)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.roughness = 0.2
	mat.metallic = 0.25
	return mat


# The floor of the valley from the town's edge out, and the hills that close it.
static func _valley(bag: Bag) -> void:
	var folds := FastNoiseLite.new()
	folds.seed = 21
	folds.frequency = 0.014
	folds.fractal_octaves = 3
	var turns: Array[float] = []
	for i in 120: turns.append(i * TAU / 120.0)
	# The town's four corners, so that no gap is left at them.
	var c := atan2(HALF.y, HALF.x)
	for turn: float in [c, PI - c, PI + c, TAU - c]: turns.append(turn)
	turns.sort()
	var steps := [0.0, 0.5, 1.0, FOOT + 10.0, FOOT + 19.0, FOOT + 28.0, FOOT + 37.0, FOOT + 45.0, CREST, CREST + 14.0]
	var points := []
	for turn in turns:
		var out := Vector2(cos(turn), sin(turn))
		var near := minf(HALF.x / maxf(absf(out.x), 1e-6), HALF.y / maxf(absf(out.y), 1e-6))
		var row := []
		for step: float in steps:
			var r: float = lerpf(near, FOOT, step) if step <= 1.0 else step
			var p := out * r
			var y := _rise(p, folds)
			var n := Vector3(_rise(p - Vector2(1.5, 0), folds) - _rise(p + Vector2(1.5, 0), folds), 3.0, _rise(p - Vector2(0, 1.5), folds) - _rise(p + Vector2(0, 1.5), folds)).normalized()
			row.append([Vector3(p.x, y, p.y), n, _dry(p, y, folds), p])
		points.append(row)
	for i in points.size():
		var a: Array = points[i]
		var b: Array = points[(i + 1) % points.size()]
		for k in steps.size() - 1:
			for one: Array in [a[k], b[k + 1], b[k], a[k], a[k + 1], b[k + 1]]: bag.corner(one[0], one[1], one[2], one[3])
	# Rows of lettuce in two fields, east and west. The picture under them is the grass, so these tones are over it.
	for side: float in [-1.0, 1.0]:
		for i in 27:
			var x := side * (62.0 + i * 1.9)
			var tone := Color(0.42, 0.72, 0.5) if (i / 9) % 2 == 0 else Color(0.62, 0.86, 0.5)
			var p := [Vector3(x - 0.55, 0.17, -78.0), Vector3(x + 0.55, 0.17, -78.0), Vector3(x + 0.55, 0.17, 78.0), Vector3(x - 0.55, 0.17, 78.0)]
			for t: int in [0, 1, 2, 0, 2, 3]: bag.corner(p[t], Vector3.UP, tone, Vector2(p[t].x, p[t].z))
			var q := [Vector3(x + 0.55, 0.14, -78.0), Vector3(x + 1.35, 0.14, -78.0), Vector3(x + 1.35, 0.14, 78.0), Vector3(x + 0.55, 0.14, 78.0)]
			for t: int in [0, 1, 2, 0, 2, 3]: bag.corner(q[t], Vector3.UP, Color(0.6, 0.48, 0.42), Vector2(q[t].x, q[t].z))
	# Oaks on the slopes, thickest in the folds: domes, no more than dark dots from the town.
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i in 420:
		var turn := dice.randf() * TAU
		var p := Vector2(cos(turn), sin(turn)) * dice.randf_range(FOOT + 6.0, CREST - 2.0)
		if folds.get_noise_2d(p.x * 1.6, p.y * 1.6) < dice.randf_range(-0.05, 0.25): continue
		var wide := dice.randf_range(1.5, 3.0)
		var at := Vector3(p.x, _rise(p, folds) - 0.4, p.y)
		var tone := Color(0.3, 0.42, 0.34) * dice.randf_range(0.8, 1.15)
		var rings := [Vector2(0.8, 0.0), Vector2(1.0, 0.45), Vector2(0.62, 1.0), Vector2(0.0, 1.2)]
		for k in 7:
			var a := Vector3(cos(k * TAU / 7), 0, sin(k * TAU / 7)) * wide
			var b := Vector3(cos((k + 1) * TAU / 7), 0, sin((k + 1) * TAU / 7)) * wide
			for h in 3:
				var low: Vector2 = rings[h]
				var high: Vector2 = rings[h + 1]
				var n0 := Vector3.UP * (0.15 + h * 0.4)
				var n1 := Vector3.UP * (0.55 + h * 0.4)
				var side := [a * low.x + Vector3.UP * low.y * wide, b * low.x + Vector3.UP * low.y * wide, b * high.x + Vector3.UP * high.y * wide, a * high.x + Vector3.UP * high.y * wide]
				bag._smooth(side.map(func(q: Vector3) -> Vector3: return at + q), [(a / wide + n0).normalized(), (b / wide + n0).normalized(), (b / wide + n1).normalized(), (a / wide + n1).normalized()], tone, p)


static func _rise(p: Vector2, folds: FastNoiseLite) -> float:
	var r := p.length()
	# A hand below the town's own ground, which ends where this begins.
	if r <= FOOT: return 0.12
	var west := clampf(-p.x / r, 0.0, 1.0)
	var east := clampf(p.x / r, 0.0, 1.0)
	var high := 15.0 + 24.0 * west * west + 11.0 * east * east
	var ridge := 1.0 - absf(folds.get_noise_2d(p.x * 1.6, p.y * 1.6)) * 1.7
	var up := smoothstep(FOOT, CREST, r)
	return 0.12 + high * (up * (0.5 + 0.35 * ridge) + up * (1.0 - up) * 0.5 * folds.get_noise_2d(p.x + 300.0, p.y) + up * 0.22 * folds.get_noise_2d(p.x * 0.7, p.y * 0.7 - 200.0))


# Over the picture of the grass: as it is at the town's edge, golden on the slopes, paler with the air before the crest, green-grey in the west.
static func _dry(p: Vector2, y: float, folds: FastNoiseLite) -> Color:
	var up := clampf(y / 26.0, 0.0, 1.0)
	var out := Color(1.0, 1.0, 1.0).lerp(Color(1.12, 0.98, 0.78), smoothstep(FOOT - 30.0, FOOT + 20.0, p.length()))
	out = out.lerp(Color(0.7, 0.8, 0.78), clampf(-p.x / 190.0, 0.0, 1.0) * 0.6 * smoothstep(0.1, 0.6, up))
	out = out.lerp(Color(0.98, 1.06, 1.3), up * 0.4)
	return out * (1.0 - 0.42 * clampf(folds.get_noise_2d(p.x * 1.6, p.y * 1.6), -0.3, 0.6)) * (1.0 + 0.16 * folds.get_noise_2d(p.x * 2.6, p.y * 2.6))

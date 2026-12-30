extends Node3D
## What makes a landmark and no front can hold: sheets of light bars, canopies, a vaulted roof, a gate, a colonnade, a fountain, a spire, a roof on a
## trunk, screens. Each row of data/landmarks.json names a maker below and its numbers. Metres, x east, z south, `turn` in degrees about y.

const Shapes := preload("res://addons/anka_world/props/shapes.gd")
const Boards := preload("res://addons/anka_world/fronts/boards.gd")
const GOLD := 0.25

var main: Node
var ware := ShaderMaterial.new()
## Bars and edges that shine at night, and pictures on screens.
var glows: Array[StandardMaterial3D] = []
var made := {}


func setup(to: Node) -> void:
	main = to
	ware.shader = preload("res://addons/anka_world/roadside/ware.gdshader")
	for row in JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json")).rows:
		if row.has("show") and (not main.parts.has("finish") or row.show != main.parts.finish.show): continue
		var s := Shapes.new()
		var light := Shapes.new()
		call(row.make, row, s, light)
		var mesh := ArrayMesh.new()
		s.add_to(mesh, ware)
		if light.triangles(): light.add_to(mesh, glow(row))
		if mesh.get_surface_count() == 0: continue
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.name = row.id
		node.visibility_range_end = row.get("seen", 1500.0)
		add_child(node)
		made[row.id] = node


func glow(row: Dictionary) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(row.get("light_off", "c9ced6"))
	mat.roughness = 0.35
	mat.emission_enabled = true
	mat.emission = Color(row.get("light", "dfe6ff"))
	if row.has("light_by_show") and main.parts.has("finish") and row.light_by_show.has(main.parts.finish.show):
		mat.emission = Color(row.light_by_show[main.parts.finish.show])
	mat.set_meta("full", row.get("bright", 6.0))
	glows.append(mat)
	return mat


func lit(_sun: float) -> void:
	var share: float = main.parts.finish.show_now() if main.parts.has("finish") else 0.0
	for mat in glows: mat.emission_energy_multiplier = maxf(share, mat.get_meta("day", 0.0)) * mat.get_meta("full")


static func tone(row: Dictionary, key := "tone", usual := "d9d8d2", rough := 0.6) -> Color:
	var c := Color(row.get(key, usual))
	c.a = row.get("rough", rough)
	return c


static func three(v: Array, y := 0.0) -> Vector3: return Vector3(v[0], y, v[1])


## Height of a line of [metres along, height] at some way along.
static func line_at(line: Array, s: float) -> float:
	for i in line.size() - 1:
		if s <= line[i + 1][0]: return remap(s, line[i][0], line[i + 1][0], line[i][1], line[i + 1][1])
	return line[-1][1]


## Whoever walks or drives there is stopped.
func solid(id: String, at: Vector3, size: Vector3, turn := 0.0) -> void:
	main.town.footing.blocks["landmark " + id] = {"at": at + Vector3.UP * size.y * 0.5, "size": size, "rotation": turn}


# A frame at the foot of a wall that runs from left to right as seen: x along it, z towards whoever looks.
static func wall(row: Dictionary) -> Array:
	var a := three(row.from)
	var b := three(row.to)
	var along := (b - a).normalized()
	var out := Vector3(-along.z, 0, along.x)
	return [Transform3D(Basis(along, Vector3.UP, out), a + out * row.get("out", 0.0)), a.distance_to(b)]


## Upright bars before a wall, between two broken lines, and rails across them.
func bars(row: Dictionary, s: Shapes, light: Shapes) -> void:
	var w := wall(row)
	var frame: Transform3D = w[0]
	var from: float = row.top[0][0]
	var to: float = row.top[-1][0]
	var many := roundi((to - from) / row.every)
	var c := tone(row)
	var other := tone(row, "second", row.get("tone", "d9d8d2"))
	for i in many + 1:
		var x := from + (to - from) * i / many
		var low := line_at(row.low, x)
		var high := line_at(row.top, x) - low
		if high < 0.4: continue
		s.bar(Transform3D(frame.basis * Basis(Vector3.BACK, PI / 2), frame * Vector3(x, low + high * 0.5, 0)), Vector3(high, row.wide, row.deep), c if i % 2 == 0 else other, 0.0)
		if not row.has("light"): continue
		if not row.has("joint"):
			light.bar(Transform3D(frame.basis * Basis(Vector3.BACK, PI / 2), frame * Vector3(x, low + high * 0.5, row.deep * 0.5 + 0.015)), Vector3(high - 0.1, row.wide * 0.55, 0.03), Color.WHITE, 0.0)
			continue
		# The fin continues through the dark joint between two lengths of light.
		var y := line_at(row.joint.line, x)
		var half: float = row.joint.gap * 0.5
		var runs := [Vector2(low + 0.05, minf(y - half, low + high - 0.05)),
				Vector2(maxf(y + half, low + 0.05), low + high - 0.05)]
		for run: Vector2 in runs:
			if run.y <= run.x: continue
			light.bar(Transform3D(frame.basis * Basis(Vector3.BACK, PI / 2), frame * Vector3(x, (run.x + run.y) * 0.5, row.deep * 0.5 + 0.015)), Vector3(run.y - run.x, row.wide * 0.55, 0.03), Color.WHITE, 0.0)
	for rail in row.get("rails", []):
		for i in rail.line.size() - 1:
			var a := frame * Vector3(rail.line[i][0], rail.line[i][1], rail.get("back", 0.0))
			var b := frame * Vector3(rail.line[i + 1][0], rail.line[i + 1][1], rail.get("back", 0.0))
			var x := (b - a).normalized()
			var z := frame.basis.z
			s.bar(Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5), Vector3(a.distance_to(b), rail.high, rail.deep), tone(rail, "tone", "2b2f35", 0.45), 0.0)


# A box with sharp edges. bar() rounds its light over the whole of a side, which makes a pipe of anything a metre high.
static func slab(at: Transform3D, size: Vector3, tint: Color, s: Shapes) -> void:
	var y := size.y * 0.5
	var z := size.z * 0.5
	s.plate(at, PackedVector2Array([Vector2(z, y), Vector2(z, -y), Vector2(-z, -y), Vector2(-z, y)]), size.x, tint, 0.0, 10.0)


## A flat roof along a wall, with a line of light on its edge.
func canopy(row: Dictionary, s: Shapes, light: Shapes) -> void:
	var w := wall(row)
	var f: Transform3D = w[0]
	slab(f * Transform3D(Basis(), Vector3(w[1] * 0.5, row.at, row.deep * 0.5)), Vector3(w[1], row.thick, row.deep), tone(row, "tone", "50565c", 0.45), s)
	if row.has("light") and row.get("edge", true):
		light.bar(f * Transform3D(Basis(), Vector3(w[1] * 0.5, row.at, row.deep + 0.02)), Vector3(w[1], 0.09, 0.03), Color.WHITE, 0.0)
	if row.has("downlights"):
		var lamps: Dictionary = row.downlights
		var count := floori((w[1] - lamps.first - lamps.wide * 0.5) / lamps.every) + 1
		for i in count:
			var p := Vector3(lamps.first + i * lamps.every, row.at - row.thick * 0.5 - 0.01, row.deep - lamps.inset)
			light.bar(f * Transform3D(Basis(), p), Vector3(lamps.wide, 0.025, lamps.wide), Color.WHITE, 0.0)
	# Ribs that carry it, a hand deeper at the wall than at the edge.
	if row.has("ribs"):
		for i in roundi(w[1] / row.ribs) + 1:
			var x: float = w[1] * i / roundi(w[1] / row.ribs)
			s.bar(f * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(x, row.at - row.thick * 0.5 - 0.2, row.deep * 0.5)), Vector3(0.16, 0.42, row.deep), tone(row, "rib", row.get("tone", "50565c"), 0.45), 0.0)


## Points of light over those that a front has, in another colour: a star, a band. tools/dress.py picks them out of the front's own (data/finish/points.json).
func points(row: Dictionary, _s: Shapes, light: Shapes) -> void:
	for one in JSON.parse_string(FileAccess.get_file_as_string("res://data/finish/points.json")).get(row.id, []):
		light.bar(Transform3D(Basis(Vector3.UP, one[3]), Vector3(one[0], one[1], one[2])), Vector3(row.point, row.point, 0.08), Color.WHITE, 0.0)


## Round pillars along a wall, clad in drums with a joint between them. `out` is where their middles stand.
func pillars(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var w := wall(row)
	var f: Transform3D = w[0]
	for x in row.along:
		var at: Vector3 = f * Vector3(x, 0, 0)
		var line := PackedVector2Array([Vector2(row.radius + 0.05, 0.0), Vector2(row.radius + 0.05, 0.15)])
		var y := 0.15
		while y < row.high - 0.05:
			var top := minf(y + row.get("drum", 1.4), row.high)
			for p in [[row.radius, y], [row.radius, top - 0.02], [row.radius - 0.02, top - 0.015], [row.radius - 0.02, top]]: line.append(Vector2(p[0], p[1]))
			y = top
		s.turned(Transform3D(Basis(Vector3.RIGHT, -PI / 2), at), line, 20, tone(row, "tone", "cfc6c4", 0.45))
		solid("%s %.1f" % [row.id, x], at, Vector3(row.radius * 1.6, row.high, row.radius * 1.6), f.basis.get_euler().y)


## A lit board on a wall: a picture made of its own name, for nobody's advertisement was copied.
func screen(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var w := wall(row)
	var f: Transform3D = w[0]
	s.bar(f * Transform3D(Basis(), Vector3(w[1] * 0.5, row.low + row.high * 0.5, -0.12)), Vector3(w[1] + 0.3, row.high + 0.3, 0.24), tone(row, "tone", "33373b", 0.45), 0.02)
	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(w[1], row.high)
	face.mesh = quad
	var mat := StandardMaterial3D.new()
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.colors = PackedColorArray([Color(row.colours[0]), Color(row.colours[1])])
	ramp.fill_to = Vector2(1, 1)
	mat.albedo_texture = ramp
	mat.roughness = 0.4
	mat.emission_enabled = true
	mat.emission_texture = ramp
	mat.set_meta("full", row.get("bright", 1.6))
	mat.set_meta("day", 0.25)
	glows.append(mat)
	face.material_override = mat
	face.transform = f * Transform3D(Basis(), Vector3(w[1] * 0.5, row.low + row.high * 0.5, 0.02))
	face.visibility_range_end = 900.0
	add_child(face)
	if not row.has("text"): return
	var text := Label3D.new()
	text.text = row.text
	text.font_size = 160
	text.pixel_size = row.high * row.get("letters", 0.2) / 160.0
	text.modulate = Color(row.get("ink", "ffffff"))
	text.outline_size = 0
	text.double_sided = false
	text.transform = face.transform * Transform3D(Basis(), Vector3(0, 0, 0.04))
	text.visibility_range_end = 500.0
	add_child(text)


## A broad colonnade, an entrance awning hung on rods, and a name over the court.
## Read the edge from the wall survey. The columns stay solid just like those of the main hall.
func court(row: Dictionary, s: Shapes, light: Shapes) -> void:
	var edge: Dictionary = row.traces[0]
	var w := wall(edge)
	var f: Transform3D = w[0]
	var place := {"id": row.id, "from": edge.from, "to": edge.to, "seen": row.seen}
	var bottom: float = row.head - row.thick
	# The bright lip covers only the top of a deeper beam. The four shafts
	# meet its underside. The lip and underside are one closed profile.
	var deep: float = row.deep
	var ledge: float = row.head - row.fascia
	var profile := PackedVector2Array([Vector2(deep, row.head), Vector2(deep, ledge),
		Vector2(deep - 0.07, ledge), Vector2(deep - 0.07, bottom),
		Vector2(0, bottom), Vector2(0, row.head)])
	s.plate(f.translated_local(Vector3(w[1] * 0.5, 0, 0)), profile, w[1], tone(row), 0.0, 10.0)
	pillars(place.merged(row.columns).merged({"high": bottom}), s, light)
	letters(place.merged(row.letters).merged({"low": row.head + 0.02, "out": row.deep - 0.2}), s, light)
	for station in row.columns.along:
		var h: float = bottom - row.height
		var c := tone(row)
		s.bar(f.translated_local(Vector3(station, row.height + h * 0.5, -0.26)), Vector3(0.55, h, 0.52), c)
		s.bar(f.translated_local(Vector3(station, bottom - 0.18, row.deep * 0.45)), Vector3(0.55, 0.36, row.deep), c)
	var shade: Dictionary = row.shade
	var metal := tone(shade, "tone", "3d3839", 0.4)
	var middle: float = w[1] * 0.5
	s.bar(f.translated_local(Vector3(middle, shade.at, shade.deep * 0.5)), Vector3(shade.wide, shade.thick, shade.deep), metal, 0.025)
	for i in int(shade.rods):
		var x: float = middle + (float(i) / (shade.rods - 1) - 0.5) * (shade.wide - 0.8)
		var a := f * Vector3(x, shade.at + 1.5, 0)
		var b := f * Vector3(x, shade.at + shade.thick * 0.5, shade.deep - 0.2)
		s.tube(PackedVector3Array([a, b]), PackedFloat32Array([0.024]), 6, metal)


## The two parts of a tower number share a baseline rule. Both use the same edge as the counted balconies.
func tower(row: Dictionary, s: Shapes, light: Shapes) -> void:
	for trace in row.traces:
		if not trace.has("number"): continue
		var mark: Dictionary = trace.number
		var frame: Transform3D = wall(trace)[0]
		frame.origin = frame * Vector3(mark.along, mark.level, mark.out)
		s.bar(frame, Vector3(mark.width, 0.085, 0.10), tone(mark), 0.01)
		var a: Vector3 = frame.origin - frame.basis.x * (mark.width * 0.5)
		var b: Vector3 = frame.origin + frame.basis.x * (mark.width * 0.5)
		for upper in [true, false]:
			var low: float = mark.level + (0.16 if upper else -mark.high - 0.16)
			letters({"from": [a.x, a.z], "to": [b.x, b.z], "font": mark.font, "span": mark.width, "seen": row.seen,
				"low": low, "high": mark.high, "words": [[mark.top if upper else mark.bottom, mark.tone]]}, s, light)


## Letters that stand by themselves on an edge, a colour for each word, in the middle of the line: `words` [[text, colour], ...], `high` of a capital, `low` where they stand.
func letters(row: Dictionary, _s: Shapes, _light: Shapes) -> void:
	var w := wall(row)
	var f: Transform3D = w[0]
	var font: Font = Boards.fonts("res://assets/finish/common/fonts").get(row.get("font", "be-vietnam-pro"))
	var made_ := []
	var wide := 0.0
	for word in row.words:
		var mesh := TextMesh.new()
		mesh.text = word[0]
		if font: mesh.font = font
		mesh.font_size = 64
		# A capital has some seven tenths of the size of its font.
		mesh.pixel_size = row.high / (64.0 * 0.7)
		mesh.depth = 0.14
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(word[1])
		paint.roughness = 0.45
		mesh.material = paint
		made_.append([mesh, mesh.get_aabb()])
		wide += mesh.get_aabb().size.x + row.high * 0.12
	# Normal signs follow the type. If both dimensions were measured, fit the
	# whole inscription, including spaces, after the font has produced its mesh.
	var length: float = wide - row.high * 0.12
	var stretch := Vector3.ONE
	if row.has("span"):
		var high := 0.0
		for one in made_: high = maxf(high, one[1].size.y)
		stretch = Vector3(row.span / length, row.high / high, 1.0)
	var x: float = w[1] * 0.5 - length * stretch.x * 0.5 + row.get("shift", 0.0)
	for one in made_:
		var node := MeshInstance3D.new()
		node.mesh = one[0]
		var box: AABB = one[1]
		node.transform = f * Transform3D(Basis.from_scale(stretch), Vector3(x - box.position.x * stretch.x, row.low - box.position.y * stretch.y, 0.0))
		node.visibility_range_end = row.get("seen", 500.0)
		add_child(node)
		x += (box.size.x + row.high * 0.12) * stretch.x


static func placed(row: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(row.get("turn", 0.0))), Vector3(row.at[0], row.get("base", 0.0), row.at[1]))


## A vault over a hall: an arc across x, straight along z, with a gable in each end.
func vault(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var f := placed(row)
	var half: float = row.span * 0.5
	var r: float = (half * half + row.rise * row.rise) / (2.0 * row.rise)
	var edge := asin(half / r)
	var arc := PackedVector2Array()
	for i in 33:
		var a := lerpf(-edge, edge, i / 32.0)
		arc.append(Vector2(sin(a) * r, cos(a) * r - r + row.rise))
	var rows := []
	for z in [-0.5, 0.5]:
		var one := PackedVector3Array()
		for p in arc: one.append(f * Vector3(p.x, p.y, z * row.long))
		rows.append(one)
	s.skin(rows, tone(row, "tone", "d5d8da", 0.5), false, [], -1.0 if _down(rows) else 1.0)
	# The gable: a rim that stands out, and a wall set back.
	for side in [-1.0, 1.0]:
		var rim := PackedVector3Array()
		for p in arc: rim.append(f * Vector3(p.x, p.y - 0.4, side * (row.long * 0.5 + 0.35)))
		s.tube(rim, PackedFloat32Array([0.75]), 8, tone(row, "trim", "e3e0d8", 0.7))
		var face := PackedVector2Array(arc)
		s.plate(f * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(0, 0, side * row.long * 0.5)), _facing(face), 0.3, tone(row, "gable", "dedad0", 0.8))


static func _down(rows: Array) -> bool:
	var a: Vector3 = rows[0][17] - rows[0][15]
	return a.cross(rows[1][16] - rows[0][16]).y < 0.0


# plate() takes an outline in (z, y).
static func _facing(arc: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in arc: out.append(Vector2(p.x, p.y))
	if Geometry2D.is_polygon_clockwise(out): out.reverse()
	return out


## A turned shape: a spire, a trunk, a basin. `profile` is [radius, height] from below.
func spire(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var f := placed(row) * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)
	for part in row.parts:
		var line := PackedVector2Array()
		for p in part.profile: line.append(Vector2(p[0], p[1]))
		s.turned(f, line, int(part.get("sides", 24)), tone(part, "tone", "ddd8cc", 0.75))
	if row.has("star"): burst(placed(row) * Transform3D(Basis(), Vector3(0, row.star.at, 0)), row.star, s)


# Pointed leaves round a ball, some up, some out, some down.
func burst(f: Transform3D, how: Dictionary, s: Shapes) -> void:
	var c := Color(how.tone)
	c.a = GOLD
	var ring := PackedVector2Array()
	for i in 9: ring.append(Vector2(sin(PI * i / 8.0) * how.reach * 0.42, -cos(PI * i / 8.0) * how.reach * 0.42))
	s.turned(f * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO), ring, 12, c)
	for tier in [[0.25, 8, 0.0], [0.85, 7, 0.4], [-0.45, 7, 0.2]]:
		for k in tier[1]:
			var a: float = TAU * k / tier[1] + tier[2]
			var way := Vector3(cos(a) * cos(tier[0]), sin(tier[0]), sin(a) * cos(tier[0]))
			s.tube(PackedVector3Array([f * (way * how.reach * 0.3), f * (way * how.reach * 0.62), f * (way * how.reach)]), PackedFloat32Array([how.reach * 0.13, how.reach * 0.17, 0.01]), 5, c)
	s.tube(PackedVector3Array([f * Vector3.ZERO, f * Vector3(0, how.reach * 0.7, 0), f * Vector3(0, how.reach * 1.25, 0)]), PackedFloat32Array([how.reach * 0.2, how.reach * 0.16, 0.01]), 6, c)


## A gate like a triumphal arch: a high middle with one arch, a lower wing with a small one on each side. Its front looks along +z.
func gate(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var f := placed(row)
	var c := tone(row, "tone", "e2dfd6", 0.75)
	var trim := tone(row, "trim", "ece9e1", 0.7)
	arched(f, row.wide, row.high, row.deep, row.arch[0], row.arch[1], c, s)
	for y in [row.high * 0.72, row.high - 0.4]: s.bar(f * Transform3D(Basis(), Vector3(0, y, 0)), Vector3(row.wide + 1.4, 0.8, row.deep + 1.4), trim, 0.1)
	s.bar(f * Transform3D(Basis(), Vector3(0, row.high + 0.7, 0)), Vector3(row.wide * 0.62, 1.4, row.deep * 0.6), c, 0.05)
	for side in [-1.0, 1.0]:
		var g := f * Transform3D(Basis(), Vector3(side * (row.wide + row.wing[0]) * 0.5, 0, 0))
		arched(g, row.wing[0], row.wing[1], row.wing[2], row.wing[3], row.wing[4], c, s)
		s.bar(g * Transform3D(Basis(), Vector3(0, row.wing[1], 0)), Vector3(row.wing[0] + 1.0, 0.7, row.wing[2] + 1.0), trim, 0.08)
		for x in [-1.0, 1.0]:
			# Flat pillars on the middle, front and back.
			s.bar(f * Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(side * (row.wide * 0.5 - 1.1), row.high * 0.36, x * (row.deep * 0.5 + 0.12))), Vector3(row.high * 0.7, 1.3, 0.3), trim, 0.03)
		var pier: float = (row.wide - row.arch[0]) * 0.5
		solid(row.id + str(side), f * Vector3(side * (row.arch[0] + pier) * 0.5, 0, 0), Vector3(pier, row.high, row.deep), f.basis.get_euler().y)
		for x in [-1.0, 1.0]:
			var small: float = (row.wing[0] - row.wing[3]) * 0.5
			solid(row.id + str(side) + str(x), g * Vector3(x * (row.wing[3] + small) * 0.5, 0, 0), Vector3(small, row.wing[1], row.wing[2]), f.basis.get_euler().y)


# A block with a round-headed passage along z.
func arched(f: Transform3D, wide: float, high: float, deep: float, door: float, crown: float, c: Color, s: Shapes) -> void:
	var r := door * 0.5
	var foot := crown - r
	var pier := (wide - door) * 0.5
	for side in [-1.0, 1.0]: s.bar(f * Transform3D(Basis(), Vector3(side * (r + pier * 0.5), high * 0.5, 0)), Vector3(pier, high, deep), c, 0.0)
	# Over the passage: slices whose undersides follow the arch.
	var many := 14
	for i in many:
		var a := PI * i / many
		var b := PI * (i + 1) / many
		var x0 := -cos(a) * r
		var x1 := -cos(b) * r
		var low := [foot + sin(a) * r, foot + sin(b) * r]
		var rows := []
		for z in [-0.5, 0.5]:
			rows.append(PackedVector3Array([f * Vector3(x0, low[0], z * deep), f * Vector3(x1, low[1], z * deep)]))
		s.skin(rows, c)
		s.skin(rows, c, false, [], -1.0)
		for z in [-0.5, 0.5]:
			var face := [PackedVector3Array([f * Vector3(x0, low[0], z * deep), f * Vector3(x1, low[1], z * deep)]), PackedVector3Array([f * Vector3(x0, high, z * deep), f * Vector3(x1, high, z * deep)])]
			s.skin(face, c, false, [], 1.0 if z > 0 else -1.0)
	s.bar(f * Transform3D(Basis(), Vector3(0, high - 0.05, 0)), Vector3(door, 0.1, deep), c, 0.0)


## Columns in two rows along an arc round `at`, under a flat beam. Degrees are counted from +z towards +x of its frame.
func colonnade(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var f := placed(row)
	var c := tone(row, "tone", "e2dfd6", 0.75)
	var many: int = int(row.columns)
	for end in row.arcs:
		var path := []
		for i in many:
			var a: float = deg_to_rad(lerpf(end[0], end[1], i / float(many - 1)))
			var way := Vector3(sin(a), 0, cos(a))
			path.append(way)
			for r in [row.radius - row.deep * 0.5, row.radius + row.deep * 0.5]:
				var at: Vector3 = f * (way * r)
				s.turned(Transform3D(Basis(Vector3.RIGHT, -PI / 2), at), PackedVector2Array([Vector2(0.62, 0), Vector2(0.62, 0.35), Vector2(0.45, 0.45), Vector2(0.4, row.high - 1.5), Vector2(0.6, row.high - 1.2)]), 14, c)
				solid("%s %s %d" % [row.id, str(end[0]) + str(r), i], at, Vector3(1.0, row.high, 1.0))
		var beam := []
		for p in [[-1, 0.0], [-1, 1.2], [1, 1.2], [1, 0.0], [-1, 0.0]]:
			var one := PackedVector3Array()
			for way in path: one.append(f * (way * (row.radius + p[0] * (row.deep * 0.5 + 0.7)) + Vector3.UP * (row.high - 1.2 + p[1])))
			beam.append(one)
		# One sheet for each side, so that edges stay sharp.
		for i in 4:
			s.skin([beam[i], beam[i + 1]], c, false, [], 1.0)
			s.skin([beam[i + 1], beam[i]], c, false, [], 1.0)
		for k in [0, many - 1]: s.bar(f * Transform3D(Basis(Vector3.UP, atan2(path[k].x, path[k].z)), path[k] * row.radius + Vector3.UP * (row.high - 0.6)), Vector3(0.5, 1.2, row.deep + 1.4), c, 0.0)


## A basin with a stepped pedestal and one standing figure. The figure is a stand-in: draped, without a face.
func fountain(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var c := tone(row, "tone", "dcdad4", 0.8)
	var rim := PackedVector3Array()
	for p in row.rim: rim.append(Vector3(p[0], 0.62, p[1]))
	rim.append(rim[0])
	s.tube(rim, PackedFloat32Array([0.42]), 6, c)
	var f := placed(row)
	var up := f * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)
	var k: float = row.high / 13.6
	s.turned(up, _scaled([[5.2, 0], [5.2, 0.9], [4.7, 1.1], [3.4, 1.4], [3.2, 2.2], [2.5, 2.5], [2.3, 4.6], [3.0, 5.0], [3.0, 5.5], [1.4, 5.7], [0, 5.72]], k), 12, c)
	# Robe, body, head and arms.
	s.turned(up, _scaled([[1.35, 5.6], [1.2, 6.4], [0.95, 8.2], [0.72, 9.4], [0.86, 10.4], [0.95, 11.3], [0.62, 11.8], [0.27, 12.0], [0.27, 12.2], [0.43, 12.6], [0.45, 13.0], [0.3, 13.45], [0, 13.6]], k), 16, c)
	for arm in [[[0.8, 11.4, 0], [1.6, 10.9, 0.6], [1.9, 12.1, 1.1]], [[-0.8, 11.4, 0], [-1.35, 10.3, 0.3], [-0.9, 9.5, 0.9]]]:
		var path := PackedVector3Array()
		for p in arm: path.append(f * (Vector3(p[0], p[1], p[2]) * k))
		s.tube(path, PackedFloat32Array([0.32 * k, 0.26 * k, 0.17 * k]), 8, c)
	for i in int(row.get("groups", 6)):
		var a: float = TAU * i / row.get("groups", 6)
		var at: Vector3 = f * Vector3(cos(a) * row.reach, 0, sin(a) * row.reach)
		s.turned(Transform3D(Basis(Vector3.RIGHT, -PI / 2), at), PackedVector2Array([Vector2(1.7, 0), Vector2(1.5, 0.9), Vector2(1.0, 1.3), Vector2(1.15, 2.0), Vector2(0.7, 2.7), Vector2(0.35, 3.0), Vector2(0, 3.4)]), 9, c)
	solid(row.id, f.origin, Vector3(9, 5, 9))


static func _scaled(list: Array, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in list: out.append(Vector2(p[0], p[1]) * k)
	return out


## A round roof on one trunk that opens into ribs.
func parasol(row: Dictionary, s: Shapes, light: Shapes) -> void:
	var f := placed(row)
	var c := tone(row, "tone", "c9ccce", 0.45)
	var up := f * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)
	s.turned(up, PackedVector2Array([Vector2(0.1, row.high), Vector2(row.reach, row.high), Vector2(row.reach + 0.15, row.high + 0.25), Vector2(row.reach, row.high + row.thick), Vector2(0.1, row.high + row.thick + 0.35), Vector2(0, row.high + row.thick + 0.35)]), 48, c)
	s.turned(up, PackedVector2Array([Vector2(0.95, 0), Vector2(0.8, 0.5), Vector2(0.62, row.high * 0.45), Vector2(0.75, row.high * 0.62)]), 20, c)
	for i in int(row.ribs):
		var a: float = TAU * i / row.ribs
		var way := Vector3(cos(a), 0, sin(a))
		var path := PackedVector3Array()
		for p in [[0.6, 0.45], [0.95, 0.68], [2.0, 0.86], [4.2, 0.96], [row.reach * 0.86, 0.995]]: path.append(f * (way * p[0] + Vector3.UP * row.high * p[1]))
		s.tube(path, PackedFloat32Array([0.2, 0.2, 0.17, 0.14, 0.09]), 6, c)
	if row.has("light"):
		for i in 12:
			var a := TAU * (i + 0.5) / 12
			light.turned(Transform3D(Basis(Vector3.RIGHT, PI / 2), f * Vector3(cos(a) * row.reach * 0.7, row.high - 0.01, sin(a) * row.reach * 0.7)), PackedVector2Array([Vector2(0.22, 0.0), Vector2(0.2, 0.05), Vector2(0, 0.05)]), 12, Color.WHITE)
	solid(row.id, f.origin, Vector3(1.6, row.high, 1.6))

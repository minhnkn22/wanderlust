extends Node3D
## Data-driven architectural landmarks built from dimensions: fin walls, canopies, vaults, gates,
## colonnades (with optional stone floor and bay downlights), fountains, spires, round parasols,
## pillars, points of light, lit screens, 3D lettering, awnings, basins and porch/window lights.
##
## Each row in `landmarks.json` names a maker (`make`) and its measures (metres, Y up, X east,
## Z south, `turn` in degrees about Y). Zero place names or coordinates live in this module.
##
##   var landmarks := Landmarks.new()
##   add_child(landmarks)
##   landmarks.setup(rows, {"footing": town.footing, "fonts": fonts, "points_path": points_json, "cheap": false})
##   landmarks.lit(sun_y, show_share, trading_share, wet_amount)

const Shapes := preload("../props/shapes.gd")
const Porch := preload("../lighting/porch.gd")
const WARE_SHADER := preload("../roadside/ware.gdshader")
const GOLD := 0.25

var ware := ShaderMaterial.new()
var plaster: ShaderMaterial
var glows: Array[StandardMaterial3D] = []
var made := {}
var porch := Porch.new()
## Solid boxes registered into footing (`id -> {at, size, rotation}`), also handed out for hulls/tests.
var solids := {}
## Colonnade floor descriptors (`[{at, turn, radius, deep, arcs, over, past}]`) for lawn-mask clearing.
var floors_meta: Array = []

var _footing: Object = null
var _fonts := {}
var _points_data := {}
var _show := ""
var _ground_y := 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(porch) and porch.get_parent() == null:
		porch.free()


## Build landmarks from `rows` (Array of Dictionaries).
## `opts`: `{footing, fonts, points_path, porches, show, cheap, worn, ground_y}`
func setup(rows: Array, opts: Dictionary = {}) -> bool:
	_footing = opts.get("footing", null)
	_fonts = opts.get("fonts", {})
	_show = str(opts.get("show", ""))
	_ground_y = float(opts.get("ground_y", 0.0))
	if _footing != null and "kerb" in _footing and not opts.has("ground_y"):
		_ground_y = float(_footing.kerb)
	_points_data = {}
	var points_path := str(opts.get("points_path", ""))
	if not points_path.is_empty() and FileAccess.file_exists(points_path):
		var p = JSON.parse_string(FileAccess.get_file_as_string(points_path))
		if p is Dictionary: _points_data = p

	if porch.get_parent() == null:
		add_child(porch)
	porch.on = not bool(opts.get("cheap", false))

	ware.shader = WARE_SHADER
	ware.set_shader_parameter("worn", float(opts.get("worn", 1.0)))
	plaster = ware.duplicate()
	plaster.set_shader_parameter("joints", Vector2(2.4, 1.2))

	var all_rows: Array = []
	var throws_map: Dictionary = {}
	var instead_map: Dictionary = {}
	var porches_cfg = opts.get("porches", {})
	if porches_cfg is Dictionary:
		throws_map = porches_cfg.get("throws", {}) if porches_cfg.get("throws") is Dictionary else {}
		instead_map = porches_cfg.get("instead", {}) if porches_cfg.get("instead") is Dictionary else {}
	for raw in rows:
		if raw is Dictionary: all_rows.append(raw.duplicate(true))
	if porches_cfg is Dictionary and porches_cfg.get("rows") is Array:
		for raw in porches_cfg.rows:
			if raw is Dictionary: all_rows.append(raw.duplicate(true))

	for row: Dictionary in all_rows:
		var rid := str(row.get("id", ""))
		if throws_map.has(rid): row["throws"] = throws_map[rid]
		if instead_map.has(rid) and instead_map[rid] is Dictionary: row.merge(instead_map[rid], true)
		if row.has("show") and str(row.show) != _show: continue
		var maker := str(row.get("make", ""))
		if maker.is_empty() or not has_method(maker):
			push_warning("landmarks.gd: unknown landmark maker '%s' for '%s'" % [maker, rid])
			continue
		var s := Shapes.new()
		var light := Shapes.new()
		call(maker, row, s, light)
		var mesh := ArrayMesh.new()
		var use_plaster := bool(row.get("plaster", false)) or maker == "court"
		if row.has("joints") and row.joints is Array and row.joints.size() >= 2:
			var custom_mat: ShaderMaterial = ware.duplicate()
			custom_mat.set_shader_parameter("joints", Vector2(float(row.joints[0]), float(row.joints[1])))
			s.add_to(mesh, custom_mat)
		else:
			s.add_to(mesh, plaster if use_plaster else ware)
		if light.triangles():
			light.add_to(mesh, glow(row))
		if mesh.get_surface_count() == 0: continue
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.name = rid if not rid.is_empty() else maker
		if maker == "parasol": node.layers = Porch.ROOF
		node.visibility_range_end = float(row.get("seen", 1500.0))
		add_child(node)
		if not rid.is_empty(): made[rid] = node
	return true


func materials() -> Array[ShaderMaterial]:
	return [ware, plaster]


func glow(row: Dictionary) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(str(row.get("light_off", "c9ced6")))
	mat.roughness = 0.35
	mat.emission_enabled = true
	mat.emission = Color(str(row.get("light", "dfe6ff")))
	if row.has("light_by_show") and row.light_by_show is Dictionary and row.light_by_show.has(_show):
		mat.emission = Color(str(row.light_by_show[_show]))
	mat.set_meta("full", float(row.get("bright", 6.0)))
	if row.has("night"): mat.set_meta("night", float(row.night))
	if row.has("day"): mat.set_meta("day", float(row.day))
	glows.append(mat)
	return mat


## Update emissions, porch lights and wetness.
func lit(sun_y: float, show_share := 0.0, trading_share := 0.0, wet_amount := 0.0) -> void:
	for look in [ware, plaster]:
		look.set_shader_parameter("wet", wet_amount)
	var dark := smoothstep(0.06, -0.06, sun_y)
	for mat in glows:
		mat.emission_energy_multiplier = maxf(maxf(show_share, float(mat.get_meta("day", 0.0))), float(mat.get_meta("night", 0.0)) * dark) * float(mat.get_meta("full"))
	porch.lit(show_share, trading_share, dark)


## Clear grass blades under any colonnade rows that carry a stone `floor` specification.
static func bare_colonnades(rows: Array, image: Image, town_frame: Array) -> void:
	if image == null or town_frame.size() < 4: return
	var metres := Vector2(float(town_frame[2]), float(town_frame[3])) / Vector2(image.get_size())
	for one in rows:
		if not (one is Dictionary) or str(one.get("make", "")) != "colonnade" or not one.has("floor"):
			continue
		var fl: Dictionary = one.floor if one.floor is Dictionary else {}
		var over := float(fl.get("over", 0.95))
		var past := float(fl.get("past", 1.1))
		var f := placed(one)
		var half: float = float(one.deep) * 0.5 + over
		var radius := float(one.radius)
		for arc: Array in one.arcs:
			var a_min := deg_to_rad(minf(float(arc[0]), float(arc[1]))) - past / radius
			var a_max := deg_to_rad(maxf(float(arc[0]), float(arc[1]))) + past / radius
			var done := {}
			for i in ceili((a_max - a_min) * radius / (metres.x * 0.5)) + 1:
				var a := minf(a_min + i * metres.x * 0.5 / radius, a_max)
				for k in range(-ceili(half / (metres.y * 0.5)), ceili(half / (metres.y * 0.5)) + 1):
					var r: float = radius + clampf(k * metres.y * 0.5, -half, half)
					var p := f * Vector3(sin(a) * r, 0.0, cos(a) * r)
					var at := Vector2i(((Vector2(p.x, p.z) - Vector2(float(town_frame[0]), float(town_frame[1]))) / metres).floor())
					if done.has(at) or at.x < 0 or at.y < 0 or at.x >= image.get_width() or at.y >= image.get_height(): continue
					done[at] = true
					image.set_pixelv(at, Color(0, 0, 0, 1))


static func tone(row: Dictionary, key := "tone", usual := "d9d8d2", rough := 0.6) -> Color:
	var c := Color(str(row.get(key, usual)))
	c.a = float(row.get("rough", rough))
	return c


static func three(v: Array, y := 0.0) -> Vector3:
	return Vector3(float(v[0]), y, float(v[1]))


static func line_at(line: Array, s: float) -> float:
	for i in line.size() - 1:
		if s <= float(line[i + 1][0]):
			return remap(s, float(line[i][0]), float(line[i + 1][0]), float(line[i][1]), float(line[i + 1][1]))
	return float(line[-1][1])


func solid(sid: String, at: Vector3, size: Vector3, turn := 0.0) -> void:
	var entry := {"at": at + Vector3.UP * size.y * 0.5, "size": size, "rotation": turn}
	solids[sid] = entry
	if _footing != null and "blocks" in _footing:
		_footing.blocks["landmark " + sid] = entry


static func wall(row: Dictionary) -> Array:
	var a := three(row.from)
	var b := three(row.to)
	var along := (b - a).normalized()
	var out := Vector3(-along.z, 0.0, along.x)
	return [Transform3D(Basis(along, Vector3.UP, out), a + out * float(row.get("out", 0.0))), a.distance_to(b)]


func bars(row: Dictionary, s: Shapes, light: Shapes) -> void:
	var w := wall(row)
	var frame: Transform3D = w[0]
	var from := float(row.top[0][0])
	var to := float(row.top[-1][0])
	var many := maxi(roundi((to - from) / float(row.every)), 1)
	var c := tone(row)
	var other := tone(row, "second", str(row.get("tone", "d9d8d2")))
	for i in many + 1:
		var x := from + (to - from) * i / many
		var low := line_at(row.low, x)
		var high := line_at(row.top, x) - low
		if high < 0.4: continue
		s.bar(Transform3D(frame.basis * Basis(Vector3.BACK, PI / 2), frame * Vector3(x, low + high * 0.5, 0)), Vector3(high, float(row.wide), float(row.deep)), c if i % 2 == 0 else other, 0.0)
		if not row.has("light"): continue
		if not row.has("joint"):
			light.bar(Transform3D(frame.basis * Basis(Vector3.BACK, PI / 2), frame * Vector3(x, low + high * 0.5, float(row.deep) * 0.5 + 0.015)), Vector3(high - 0.1, float(row.wide) * 0.55, 0.03), Color.WHITE, 0.0)
			continue
		var y := line_at(row.joint.line, x)
		var half := float(row.joint.gap) * 0.5
		var runs := [Vector2(low + 0.05, minf(y - half, low + high - 0.05)), Vector2(maxf(y + half, low + 0.05), low + high - 0.05)]
		for run: Vector2 in runs:
			if run.y <= run.x: continue
			light.bar(Transform3D(frame.basis * Basis(Vector3.BACK, PI / 2), frame * Vector3(x, (run.x + run.y) * 0.5, float(row.deep) * 0.5 + 0.015)), Vector3(run.y - run.x, float(row.wide) * 0.55, 0.03), Color.WHITE, 0.0)
	for rail in row.get("rails", []):
		for i in rail.line.size() - 1:
			var a := frame * Vector3(float(rail.line[i][0]), float(rail.line[i][1]), float(rail.get("back", 0.0)))
			var b := frame * Vector3(float(rail.line[i + 1][0]), float(rail.line[i + 1][1]), float(rail.get("back", 0.0)))
			var x := (b - a).normalized()
			var z := frame.basis.z
			s.bar(Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5), Vector3(a.distance_to(b), float(rail.high), float(rail.deep)), tone(rail, "tone", "2b2f35", 0.45), 0.0)


static func slab(at: Transform3D, size: Vector3, tint: Color, s: Shapes) -> void:
	var y := size.y * 0.5
	var z := size.z * 0.5
	s.plate(at, PackedVector2Array([Vector2(z, y), Vector2(z, -y), Vector2(-z, -y), Vector2(-z, y)]), size.x, tint, 0.0, 10.0)


func canopy(row: Dictionary, s: Shapes, light: Shapes) -> void:
	var w := wall(row)
	var f: Transform3D = w[0]
	var span: float = w[1]
	slab(f * Transform3D(Basis(), Vector3(span * 0.5, float(row.at), float(row.deep) * 0.5)), Vector3(span, float(row.thick), float(row.deep)), tone(row, "tone", "50565c", 0.45), s)
	if row.has("light") and bool(row.get("edge", true)):
		light.bar(f * Transform3D(Basis(), Vector3(span * 0.5, float(row.at), float(row.deep) + 0.02)), Vector3(span, 0.09, 0.03), Color.WHITE, 0.0)
	if row.has("downlights"):
		var lamps: Dictionary = row.downlights
		var count := floori((span - float(lamps.first) - float(lamps.wide) * 0.5) / float(lamps.every)) + 1
		for i in count:
			var p := Vector3(float(lamps.first) + i * float(lamps.every), float(row.at) - float(row.thick) * 0.5 - 0.01, float(row.deep) - float(lamps.inset))
			light.bar(f * Transform3D(Basis(), p), Vector3(float(lamps.wide), 0.025, float(lamps.wide)), Color.WHITE, 0.0)
		if row.has("throws"):
			porch.row(f * Transform3D(Basis(), Vector3(span * 0.5, float(row.at) - float(row.thick) * 0.5 - 0.05, float(row.deep) - float(lamps.inset))), span, Color(str(row.light)), float(row.throws))
	if row.has("ribs"):
		var rib_count := maxi(roundi(span / float(row.ribs)), 1)
		for i in rib_count + 1:
			var x := span * i / rib_count
			s.bar(f * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(x, float(row.at) - float(row.thick) * 0.5 - 0.2, float(row.deep) * 0.5)), Vector3(0.16, 0.42, float(row.deep)), tone(row, "rib", str(row.get("tone", "50565c")), 0.45), 0.0)


func window(row: Dictionary, _s: Shapes, _light: Shapes) -> void:
	var w := wall(row)
	porch.window(w[0] * Transform3D(Basis(), Vector3(w[1] * 0.5, (float(row.low) + float(row.high)) * 0.5, 0.0)), Vector2(w[1], float(row.high) - float(row.low)), Color(str(row.light)), float(row.throws))


func points(row: Dictionary, _s: Shapes, light: Shapes) -> void:
	var rid := str(row.get("id", ""))
	for one in _points_data.get(rid, []):
		light.bar(Transform3D(Basis(Vector3.UP, float(one[3])), Vector3(float(one[0]), float(one[1]), float(one[2]))), Vector3(float(row.point), float(row.point), 0.08), Color.WHITE, 0.0)


func pillars(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var w := wall(row)
	var f: Transform3D = w[0]
	var radius := float(row.radius)
	var high := float(row.high)
	for x_raw in row.along:
		var x := float(x_raw)
		var at: Vector3 = f * Vector3(x, 0.0, 0.0)
		var line := PackedVector2Array([Vector2(radius + 0.05, 0.0), Vector2(radius + 0.05, 0.15)])
		var y := 0.15
		while y < high - 0.05:
			var top := minf(y + float(row.get("drum", 1.4)), high)
			for p in [[radius, y], [radius, top - 0.02], [radius - 0.02, top - 0.015], [radius - 0.02, top]]:
				line.append(Vector2(p[0], p[1]))
			y = top
		s.turned(Transform3D(Basis(Vector3.RIGHT, -PI / 2), at), line, 20, tone(row, "tone", "cfc6c4", 0.45))
		solid("%s %.1f" % [str(row.get("id", "pillar")), x], at, Vector3(radius * 1.6, high, radius * 1.6), f.basis.get_euler().y)


func screen(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var w := wall(row)
	var f: Transform3D = w[0]
	var span: float = w[1]
	var low := float(row.low)
	var high := float(row.high)
	s.bar(f * Transform3D(Basis(), Vector3(span * 0.5, low + high * 0.5, -0.12)), Vector3(span + 0.3, high + 0.3, 0.24), tone(row, "tone", "33373b", 0.45), 0.02)
	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(span, high)
	face.mesh = quad
	var mat := StandardMaterial3D.new()
	var ramp := GradientTexture2D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.colors = PackedColorArray([Color(str(row.colours[0])), Color(str(row.colours[1]))])
	ramp.fill_to = Vector2(1, 1)
	mat.albedo_texture = ramp
	mat.roughness = 0.4
	mat.emission_enabled = true
	mat.emission_texture = ramp
	mat.set_meta("full", float(row.get("bright", 1.6)))
	mat.set_meta("day", 0.25)
	glows.append(mat)
	face.material_override = mat
	face.transform = f * Transform3D(Basis(), Vector3(span * 0.5, low + high * 0.5, 0.02))
	face.visibility_range_end = 900.0
	add_child(face)
	if not row.has("text"): return
	var text := Label3D.new()
	text.text = str(row.text)
	text.font_size = 160
	text.pixel_size = high * float(row.get("letters", 0.2)) / 160.0
	text.modulate = Color(str(row.get("ink", "ffffff")))
	text.outline_size = 0
	text.double_sided = false
	text.transform = face.transform * Transform3D(Basis(), Vector3(0.0, 0.0, 0.04))
	text.visibility_range_end = 500.0
	add_child(text)


func court(row: Dictionary, s: Shapes, light: Shapes) -> void:
	var edge: Dictionary = row.traces[0]
	var w := wall(edge)
	var f: Transform3D = w[0]
	var span: float = w[1]
	var place := {"id": row.id, "from": edge.from, "to": edge.to, "seen": row.seen}
	var head := float(row.head)
	var bottom := head - float(row.thick)
	var deep := float(row.deep)
	var ledge := head - float(row.fascia)
	var profile := PackedVector2Array([Vector2(deep, head), Vector2(deep, ledge), Vector2(deep - 0.07, ledge), Vector2(deep - 0.07, bottom), Vector2(0.0, bottom), Vector2(0.0, head)])
	s.plate(f.translated_local(Vector3(span * 0.5, 0.0, 0.0)), profile, span, tone(row), 0.0, 10.0)
	pillars(place.merged(row.columns).merged({"high": bottom}), s, light)
	letters(place.merged(row.letters).merged({"low": head + 0.02, "out": deep - 0.2}), s, light)
	for station_raw in row.columns.along:
		var station := float(station_raw)
		var h := bottom - float(row.height)
		var c := tone(row)
		s.bar(f.translated_local(Vector3(station, float(row.height) + h * 0.5, -0.26)), Vector3(0.55, h, 0.52), c)
		s.bar(f.translated_local(Vector3(station, bottom - 0.18, deep * 0.45)), Vector3(0.55, 0.36, deep), c)
	var shade: Dictionary = row.shade
	var metal := tone(shade, "tone", "3d3839", 0.4)
	var middle := span * 0.5
	s.bar(f.translated_local(Vector3(middle, float(shade.at), float(shade.deep) * 0.5)), Vector3(float(shade.wide), float(shade.thick), float(shade.deep)), metal, 0.025)
	for i in int(shade.rods):
		var x := middle + (float(i) / maxf(float(shade.rods) - 1.0, 1.0) - 0.5) * (float(shade.wide) - 0.8)
		var a := f * Vector3(x, float(shade.at) + 1.5, 0.0)
		var b := f * Vector3(x, float(shade.at) + float(shade.thick) * 0.5, float(shade.deep) - 0.2)
		s.tube(PackedVector3Array([a, b]), PackedFloat32Array([0.024]), 6, metal)


func tower(row: Dictionary, s: Shapes, light: Shapes) -> void:
	for trace in row.traces:
		if not trace.has("number"): continue
		var mark: Dictionary = trace.number
		var frame: Transform3D = wall(trace)[0]
		frame.origin = frame * Vector3(float(mark.along), float(mark.level), float(mark.out))
		s.bar(frame, Vector3(float(mark.width), 0.085, 0.10), tone(mark), 0.01)
		var a: Vector3 = frame.origin - frame.basis.x * (float(mark.width) * 0.5)
		var b: Vector3 = frame.origin + frame.basis.x * (float(mark.width) * 0.5)
		for upper in [true, false]:
			var low: float = float(mark.level) + (0.16 if upper else -float(mark.high) - 0.16)
			letters({"from": [a.x, a.z], "to": [b.x, b.z], "font": mark.font, "span": mark.width, "seen": row.seen,
				"low": low, "high": mark.high, "words": [[mark.top if upper else mark.bottom, mark.tone]]}, s, light)


func letters(row: Dictionary, _s: Shapes, _light: Shapes) -> void:
	var w := wall(row)
	var f: Transform3D = w[0]
	var font: Font = _fonts.get(str(row.get("font", "be-vietnam-pro")), null)
	var made_ := []
	var wide := 0.0
	var high_val := float(row.high)
	for word in row.words:
		var mesh := TextMesh.new()
		mesh.text = str(word[0])
		if font != null: mesh.font = font
		mesh.font_size = 64
		mesh.pixel_size = high_val / (64.0 * 0.7)
		mesh.depth = 0.14
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(str(word[1]))
		paint.roughness = 0.45
		mesh.material = paint
		var box := mesh.get_aabb()
		made_.append([mesh, box])
		wide += box.size.x + high_val * 0.12
	var length: float = maxf(wide - high_val * 0.12, 0.001)
	var stretch := Vector3.ONE
	if row.has("span"):
		var max_h := 0.0
		for one in made_: max_h = maxf(max_h, one[1].size.y)
		if max_h > 0.0:
			stretch = Vector3(float(row.span) / length, high_val / max_h, 1.0)
	var x: float = w[1] * 0.5 - length * stretch.x * 0.5 + float(row.get("shift", 0.0))
	for one in made_:
		var node := MeshInstance3D.new()
		node.mesh = one[0]
		var box: AABB = one[1]
		node.transform = f * Transform3D(Basis.from_scale(stretch), Vector3(x - box.position.x * stretch.x, float(row.low) - box.position.y * stretch.y, 0.0))
		node.visibility_range_end = float(row.get("seen", 500.0))
		add_child(node)
		x += (box.size.x + high_val * 0.12) * stretch.x


static func placed(row: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(row.get("turn", 0.0)))), Vector3(float(row.at[0]), float(row.get("base", 0.0)), float(row.at[1])))


func vault(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var f := placed(row)
	var half := float(row.span) * 0.5
	var rise := float(row.rise)
	var long := float(row.long)
	var r := (half * half + rise * rise) / (2.0 * rise)
	var edge := asin(half / r)
	var arc := PackedVector2Array()
	for i in 33:
		var a := lerpf(-edge, edge, i / 32.0)
		arc.append(Vector2(sin(a) * r, cos(a) * r - r + rise))
	var rows := []
	for z in [-0.5, 0.5]:
		var one := PackedVector3Array()
		for p in arc: one.append(f * Vector3(p.x, p.y, z * long))
		rows.append(one)
	s.skin(rows, tone(row, "tone", "d5d8da", 0.5), false, [], -1.0 if _down(rows) else 1.0)
	for side in [-1.0, 1.0]:
		var rim := PackedVector3Array()
		for p in arc: rim.append(f * Vector3(p.x, p.y - 0.4, side * (long * 0.5 + 0.35)))
		s.tube(rim, PackedFloat32Array([0.75]), 8, tone(row, "trim", "e3e0d8", 0.7))
		var face := PackedVector2Array(arc)
		s.plate(f * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(0.0, 0.0, side * long * 0.5)), _facing(face), 0.3, tone(row, "gable", "dedad0", 0.8))


static func _down(rows: Array) -> bool:
	var a: Vector3 = rows[0][17] - rows[0][15]
	return a.cross(rows[1][16] - rows[0][16]).y < 0.0


static func _facing(arc: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in arc: out.append(Vector2(p.x, p.y))
	if Geometry2D.is_polygon_clockwise(out): out.reverse()
	return out


func spire(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var f := placed(row) * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)
	for part in row.parts:
		var line := PackedVector2Array()
		for p in part.profile: line.append(Vector2(float(p[0]), float(p[1])))
		s.turned(f, line, int(part.get("sides", 24)), tone(part, "tone", "ddd8cc", 0.75))
	if row.has("star"):
		burst(placed(row) * Transform3D(Basis(), Vector3(0.0, float(row.star.at), 0.0)), row.star, s)


func burst(f: Transform3D, how: Dictionary, s: Shapes) -> void:
	var c := Color(str(how.tone))
	c.a = GOLD
	var reach := float(how.reach)
	var ring := PackedVector2Array()
	for i in 9: ring.append(Vector2(sin(PI * i / 8.0) * reach * 0.42, -cos(PI * i / 8.0) * reach * 0.42))
	s.turned(f * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO), ring, 12, c)
	for tier in [[0.25, 8, 0.0], [0.85, 7, 0.4], [-0.45, 7, 0.2]]:
		for k in int(tier[1]):
			var a: float = TAU * k / float(tier[1]) + float(tier[2])
			var way := Vector3(cos(a) * cos(float(tier[0])), sin(float(tier[0])), sin(a) * cos(float(tier[0])))
			s.tube(PackedVector3Array([f * (way * reach * 0.3), f * (way * reach * 0.62), f * (way * reach)]), PackedFloat32Array([reach * 0.13, reach * 0.17, 0.01]), 5, c)
	s.tube(PackedVector3Array([f * Vector3.ZERO, f * Vector3(0.0, reach * 0.7, 0.0), f * Vector3(0.0, reach * 1.25, 0.0)]), PackedFloat32Array([reach * 0.2, reach * 0.16, 0.01]), 6, c)


func gate(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var f := placed(row)
	var c := tone(row, "tone", "e2dfd6", 0.75)
	var trim := tone(row, "trim", "ece9e1", 0.7)
	var wide := float(row.wide)
	var high := float(row.high)
	var deep := float(row.deep)
	var wing: Array = row.wing
	arched(f, wide, high, deep, float(row.arch[0]), float(row.arch[1]), c, s)
	for y in [high * 0.72, high - 0.4]:
		s.bar(f * Transform3D(Basis(), Vector3(0.0, y, 0.0)), Vector3(wide + 1.4, 0.8, deep + 1.4), trim, 0.1)
	s.bar(f * Transform3D(Basis(), Vector3(0.0, high + 0.7, 0.0)), Vector3(wide * 0.62, 1.4, deep * 0.6), c, 0.05)
	for side in [-1.0, 1.0]:
		var g := f * Transform3D(Basis(), Vector3(side * (wide + float(wing[0])) * 0.5, 0.0, 0.0))
		arched(g, float(wing[0]), float(wing[1]), float(wing[2]), float(wing[3]), float(wing[4]), c, s)
		s.bar(g * Transform3D(Basis(), Vector3(0.0, float(wing[1]), 0.0)), Vector3(float(wing[0]) + 1.0, 0.7, float(wing[2]) + 1.0), trim, 0.08)
		for x in [-1.0, 1.0]:
			s.bar(f * Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(side * (wide * 0.5 - 1.1), high * 0.36, x * (deep * 0.5 + 0.12))), Vector3(high * 0.7, 1.3, 0.3), trim, 0.03)
		var pier := (wide - float(row.arch[0])) * 0.5
		solid(str(row.id) + str(side), f * Vector3(side * (float(row.arch[0]) + pier) * 0.5, 0.0, 0.0), Vector3(pier, high, deep), f.basis.get_euler().y)
		for x in [-1.0, 1.0]:
			var small := (float(wing[0]) - float(wing[3])) * 0.5
			solid(str(row.id) + str(side) + str(x), g * Vector3(x * (float(wing[3]) + small) * 0.5, 0.0, 0.0), Vector3(small, float(wing[1]), float(wing[2])), f.basis.get_euler().y)


func arched(f: Transform3D, wide: float, high: float, deep: float, door: float, crown: float, c: Color, s: Shapes) -> void:
	var r := door * 0.5
	var foot := crown - r
	var pier := (wide - door) * 0.5
	for side in [-1.0, 1.0]:
		s.bar(f * Transform3D(Basis(), Vector3(side * (r + pier * 0.5), high * 0.5, 0.0)), Vector3(pier, high, deep), c, 0.0)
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
	s.bar(f * Transform3D(Basis(), Vector3(0.0, high - 0.05, 0.0)), Vector3(door, 0.1, deep), c, 0.0)


func colonnade(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var f := placed(row)
	var c := tone(row, "tone", "e2dfd6", 0.75)
	var many := int(row.columns)
	var radius := float(row.radius)
	var deep := float(row.deep)
	var high := float(row.high)
	for end in row.arcs:
		var path := []
		for i in many:
			var a := deg_to_rad(lerpf(float(end[0]), float(end[1]), i / maxf(float(many - 1), 1.0)))
			var way := Vector3(sin(a), 0.0, cos(a))
			path.append(way)
			for r in [radius - deep * 0.5, radius + deep * 0.5]:
				var at: Vector3 = f * (way * r)
				s.turned(Transform3D(Basis(Vector3.RIGHT, -PI / 2), at), PackedVector2Array([Vector2(0.62, 0.0), Vector2(0.62, 0.35), Vector2(0.45, 0.45), Vector2(0.4, high - 1.5), Vector2(0.6, high - 1.2)]), 14, c)
				solid("%s %s %d" % [str(row.id), str(end[0]) + str(r), i], at, Vector3(1.0, high, 1.0))
		var beam := []
		for p in [[-1, 0.0], [-1, 1.2], [1, 1.2], [1, 0.0], [-1, 0.0]]:
			var one := PackedVector3Array()
			for way in path: one.append(f * (way * (radius + float(p[0]) * (deep * 0.5 + 0.7)) + Vector3.UP * (high - 1.2 + float(p[1]))))
			beam.append(one)
		for i in 4:
			s.skin([beam[i], beam[i + 1]], c, false, [], 1.0)
			s.skin([beam[i + 1], beam[i]], c, false, [], 1.0)
		for k in [0, many - 1]:
			s.bar(f * Transform3D(Basis(Vector3.UP, atan2(path[k].x, path[k].z)), path[k] * radius + Vector3.UP * (high - 0.6)), Vector3(0.5, 1.2, deep + 1.4), c, 0.0)
	if row.has("floor"):
		_colonnade_floor(row, f)


func _colonnade_floor(row: Dictionary, f: Transform3D) -> void:
	var fl: Dictionary = row.floor if row.floor is Dictionary else {}
	var over := float(fl.get("over", 0.95))
	var past := float(fl.get("past", 1.1))
	var proud := float(fl.get("proud", 0.012))
	var stone := Color(str(fl.get("stone", "b9b4a8")))
	var joint := Color(str(fl.get("joint", "7d796f")))
	var radius := float(row.radius)
	var deep := float(row.deep)
	var high := float(row.high)
	var half := deep * 0.5 + over
	var inner := radius - half
	var bay_lamp_mat: StandardMaterial3D = null
	if bool(fl.get("lamps", true)):
		bay_lamp_mat = glow({"light": str(fl.get("lamp_tone", "ffe6c2")), "light_off": str(fl.get("lamp_tone", "ffe6c2")), "bright": float(fl.get("lamp_bright", 2.6)), "day": 0.1, "night": 1.0})
	var disc := CylinderMesh.new()
	disc.top_radius = 0.16
	disc.bottom_radius = 0.16
	disc.height = 0.03
	disc.radial_segments = 16
	disc.rings = 0
	for arc: Array in row.arcs:
		var a_min := deg_to_rad(minf(float(arc[0]), float(arc[1]))) - past / radius
		var a_max := deg_to_rad(maxf(float(arc[0]), float(arc[1]))) + past / radius
		var s := Shapes.new()
		var dice := RandomNumberGenerator.new()
		dice.seed = 9
		var at_fn := func(a: float, r: float, y: float) -> Vector3: return f * Vector3(sin(a) * r, _ground_y + y, cos(a) * r)
		var flat := func(a0: float, a1: float, r0: float, r1: float, y: float, tint: Color) -> void:
			var rows_ := []
			for r in [r1, r0]:
				var line := PackedVector3Array()
				for k in 3: line.append(at_fn.call(lerpf(a0, a1, k / 2.0), r, y))
				rows_.append(line)
			s.skin(rows_, tint)
		var dark := joint
		dark.a = 0.9
		var many_m := maxi(ceili((a_max - a_min) * radius / 4.0), 1)
		for i in many_m:
			flat.call(lerpf(a_min, a_max, i / float(many_m)), lerpf(a_min, a_max, (i + 1) / float(many_m)), inner, inner + half * 2.0, proud - 0.006, dark)
		var edge := 0.22
		var wide := (half * 2.0 - edge * 2.0) / 5.0
		for course in 7:
			var r0 := inner if course == 0 else inner + edge + (course - 1) * wide
			var d := edge if course in [0, 6] else wide
			var l := 1.3 if course in [0, 6] else 1.05
			var cnt := maxi(roundi((a_max - a_min) * (r0 + d * 0.5) / l), 1)
			var off := 0.5 if course % 2 else 0.0
			for i in range(-1, cnt + 1):
				var a0 := clampf(lerpf(a_min, a_max, (i + off) / cnt), a_min, a_max)
				var a1 := clampf(lerpf(a_min, a_max, (i + 1 + off) / cnt), a_min, a_max)
				if a1 - a0 < 0.002: continue
				var gap := 0.004
				var base_c := stone.darkened(0.16) if course in [0, 6] else stone
				var out_c := base_c.lightened(dice.randf_range(0.0, 0.07)).darkened(dice.randf_range(0.0, 0.07))
				out_c.a = 0.78
				flat.call(a0 + gap / r0, a1 - gap / r0, r0 + gap, r0 + d - gap, proud, out_c)
		var fmesh := ArrayMesh.new()
		s.add_to(fmesh, ware)
		var fnode := MeshInstance3D.new()
		fnode.mesh = fmesh
		fnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fnode.visibility_range_end = 420.0
		add_child(fnode)
		if bay_lamp_mat != null:
			var bays := int(row.columns) - 1
			for i in bays:
				var a := deg_to_rad(lerpf(float(arc[0]), float(arc[1]), (i + 0.5) / maxf(float(bays), 1.0)))
				var pos := f * Vector3(sin(a) * radius, high - 1.215, cos(a) * radius)
				var lamp := MeshInstance3D.new()
				lamp.mesh = disc
				lamp.material_override = bay_lamp_mat
				lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				lamp.visibility_range_end = 220.0
				lamp.position = pos
				add_child(lamp)
				if i % 2 == 0:
					porch.row(Transform3D(Basis(Vector3.UP, a + f.basis.get_euler().y), pos), 3.0, Color(str(fl.get("porch_tone", "ffe2ba"))), float(fl.get("porch_throws", 1.5)))


func fountain(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var c := tone(row, "tone", "dcdad4", 0.8)
	var rim := PackedVector3Array()
	for p in row.rim: rim.append(Vector3(float(p[0]), 0.62, float(p[1])))
	rim.append(rim[0])
	s.tube(rim, PackedFloat32Array([0.42]), 6, c)
	var f := placed(row)
	var up := f * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)
	var k := float(row.high) / 13.6
	s.turned(up, _scaled([[5.2, 0], [5.2, 0.9], [4.7, 1.1], [3.4, 1.4], [3.2, 2.2], [2.5, 2.5], [2.3, 4.6], [3.0, 5.0], [3.0, 5.5], [1.4, 5.7], [0, 5.72]], k), 12, c)
	s.turned(up, _scaled([[1.35, 5.6], [1.2, 6.4], [0.95, 8.2], [0.72, 9.4], [0.86, 10.4], [0.95, 11.3], [0.62, 11.8], [0.27, 12.0], [0.27, 12.2], [0.43, 12.6], [0.45, 13.0], [0.3, 13.45], [0, 13.6]], k), 16, c)
	for arm in [[[0.8, 11.4, 0], [1.6, 10.9, 0.6], [1.9, 12.1, 1.1]], [[-0.8, 11.4, 0], [-1.35, 10.3, 0.3], [-0.9, 9.5, 0.9]]]:
		var path := PackedVector3Array()
		for p in arm: path.append(f * (Vector3(float(p[0]), float(p[1]), float(p[2])) * k))
		s.tube(path, PackedFloat32Array([0.32 * k, 0.26 * k, 0.17 * k]), 8, c)
	var groups := int(row.get("groups", 6))
	for i in groups:
		var a := TAU * i / float(maxi(groups, 1))
		var at: Vector3 = f * Vector3(cos(a) * float(row.reach), 0.0, sin(a) * float(row.reach))
		s.turned(Transform3D(Basis(Vector3.RIGHT, -PI / 2), at), PackedVector2Array([Vector2(1.7, 0), Vector2(1.5, 0.9), Vector2(1.0, 1.3), Vector2(1.15, 2.0), Vector2(0.7, 2.7), Vector2(0.35, 3.0), Vector2(0, 3.4)]), 9, c)
	solid(str(row.id), f.origin, Vector3(9.0, 5.0, 9.0))


static func _scaled(list: Array, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in list: out.append(Vector2(float(p[0]), float(p[1])) * k)
	return out


func facing(row: Dictionary, _s: Shapes, _light: Shapes) -> void:
	porch.facing(Vector3(float(row.from[0]), float(row.from[1]), float(row.from[2])), Vector3(float(row.to[0]), float(row.to[1]), float(row.to[2])), float(row.reach), Color(str(row.light)), float(row.throws))


func parasol(row: Dictionary, s: Shapes, light: Shapes) -> void:
	var f := placed(row)
	var c := tone(row, "tone", "c9ccce", 0.45)
	var up := f * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)
	var high := float(row.high)
	var reach := float(row.reach)
	var thick := float(row.thick)
	s.turned(up, PackedVector2Array([Vector2(0.1, high), Vector2(reach, high), Vector2(reach + 0.15, high + 0.25), Vector2(reach, high + thick), Vector2(0.1, high + thick + 0.35), Vector2(0.0, high + thick + 0.35)]), 48, c)
	s.turned(up, PackedVector2Array([Vector2(0.95, 0.0), Vector2(0.8, 0.5), Vector2(0.62, high * 0.45), Vector2(0.75, high * 0.62)]), 20, c)
	var ribs := int(row.ribs)
	for i in ribs:
		var a := TAU * i / float(maxi(ribs, 1))
		var way := Vector3(cos(a), 0.0, sin(a))
		var path := PackedVector3Array()
		for p in [[0.6, 0.45], [0.95, 0.68], [2.0, 0.86], [4.2, 0.96], [reach * 0.86, 0.995]]:
			path.append(f * (way * float(p[0]) + Vector3.UP * high * float(p[1])))
		s.tube(path, PackedFloat32Array([0.2, 0.2, 0.17, 0.14, 0.09]), 6, c)
	if row.has("light"):
		for i in 12:
			var a := TAU * (i + 0.5) / 12.0
			light.turned(Transform3D(Basis(Vector3.RIGHT, PI / 2), f * Vector3(cos(a) * reach * 0.7, high - 0.01, sin(a) * reach * 0.7)), PackedVector2Array([Vector2(0.22, 0.0), Vector2(0.2, 0.05), Vector2(0.0, 0.05)]), 12, Color.WHITE)
		if row.has("throws"):
			porch.roof(f.origin, high, reach, 12, Color(str(row.light)), float(row.throws))
	solid(str(row.id), f.origin, Vector3(1.6, high, 1.6))


## Simple freestanding architectural monument / obelisk / pillar block (useful for any place or test).
func monument(row: Dictionary, s: Shapes, light: Shapes) -> void:
	var f := placed(row)
	var wide := float(row.get("wide", 2.0))
	var deep := float(row.get("deep", wide))
	var high := float(row.get("high", 6.0))
	s.bar(f * Transform3D(Basis(), Vector3(0.0, high * 0.5, 0.0)), Vector3(wide, high, deep), tone(row, "tone", "d2cec4", 0.7), 0.04)
	if row.has("light"):
		light.bar(f * Transform3D(Basis(), Vector3(0.0, high + 0.08, 0.0)), Vector3(wide * 0.7, 0.14, deep * 0.7), Color.WHITE, 0.01)
	solid(str(row.get("id", "monument")), f.origin, Vector3(wide, high, deep), f.basis.get_euler().y)


## Striped awning on a wall or placed frame.
func awning(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var f := placed(row)
	var wide := float(row.wide)
	var many := maxi(roundi(wide / float(row.get("stripe", 0.28))), 1)
	var step := wide / many
	var fall := float(row.get("fall", 0.2))
	var out := float(row.out)
	var low := float(row.low)
	var high := float(row.high)
	var tones: Array = row.get("tones", ["b3261e", "f2efe6"])
	for i in many:
		var outline := PackedVector2Array([Vector2(out, low), Vector2(out, low - fall), Vector2(out - 0.01, low - fall), Vector2(out - 0.01, low - 0.014), Vector2(0.0, high - 0.014), Vector2(0.0, high)])
		var c := Color(str(tones[i % tones.size()]))
		c.a = 0.92
		s.plate(f * Transform3D(Basis(), Vector3((i + 0.5) * step - wide * 0.5, 0.0, 0.0)), outline, step, c, 0.0, 10.0)
	var steel := Color("3a3d3f")
	steel.a = 0.45
	for x in [-wide * 0.5 + 0.04, 0.0, wide * 0.5 - 0.04]:
		s.tube(PackedVector3Array([f * Vector3(x, high - 0.03, 0.0), f * Vector3(x, low - 0.03, out - 0.02)]), PackedFloat32Array([0.013]), 6, steel)
		s.tube(PackedVector3Array([f * Vector3(x, low - 0.25, 0.0), f * Vector3(x, low - 0.03, out - 0.02)]), PackedFloat32Array([0.011]), 6, steel)
	s.tube(PackedVector3Array([f * Vector3(-wide * 0.5, low - 0.03, out - 0.02), f * Vector3(wide * 0.5, low - 0.03, out - 0.02)]), PackedFloat32Array([0.014]), 6, steel)


## Illuminated stone water basin with bowl on a stem.
func basin(row: Dictionary, s: Shapes, _light: Shapes) -> void:
	var f := placed(row)
	var r := float(row.reach)
	var stone := tone(row, "tone", "c9c5bb", 0.7)
	var up := f * Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)
	s.turned(up, PackedVector2Array([Vector2(r, 0.0), Vector2(r, 0.1), Vector2(r - 0.08, 0.12), Vector2(r - 0.08, 0.4), Vector2(r, 0.44), Vector2(r, 0.52), Vector2(r - 0.42, 0.52), Vector2(r - 0.42, 0.1), Vector2(0.0, 0.1)]), 40, stone)
	s.turned(up, PackedVector2Array([Vector2(0.5, 0.1), Vector2(0.42, 0.5), Vector2(0.2, 0.7), Vector2(0.16, 1.25), Vector2(0.3, 1.38), Vector2(r * 0.36, 1.62), Vector2(r * 0.38, 1.7), Vector2(r * 0.34, 1.7), Vector2(0.0, 1.5)]), 28, stone)
	var water := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = r - 0.41
	disc.bottom_radius = r - 0.41
	disc.height = 0.01
	disc.radial_segments = 40
	disc.rings = 0
	water.mesh = disc
	water.material_override = glow({"light": "1d3a3e", "light_off": "1d3a3e", "bright": 0.5, "night": 1.0})
	water.position = f.origin + Vector3.UP * 0.42
	add_child(water)
	porch.under(f.origin + Vector3.UP * 0.45, 9.0, Color("cfeaf0"), float(row.get("throws", 2.0)))
	solid(str(row.get("id", "basin")), f.origin, Vector3(r * 2.0, 0.6, r * 2.0))

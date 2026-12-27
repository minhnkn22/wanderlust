extends Node3D
## Bubuey's: the café in its court off Berkeley Street, Santa Monica, as the laser survey and the café's own photographs have it.
##
## The scene beside this is written by sources/venues/sm_bubueys/make.py and carries what the story reads: `Floors`, `Solids`
## and `Anchors`, in the metres of the town in data/story/sm_berkeley. Mount it at the town's origin. This script draws the place
## under `Court`, whose x runs from the mouth of the court into it, z across it toward the café, y up: the frame of plan.json.
##
## The string lights and the lamps inside come on by themselves when the sun is low. `lit(true)` or `lit(false)` holds them.
const Furnished := preload("res://addons/anka_world/interior/furnished.gd")
const Scanned := preload("res://addons/anka_world/environment/scanned.gd")
const Grove := preload("res://addons/anka_world/planting/grove.gd")
const Standing := preload("res://addons/anka_world/people/standing.gd")
const DATA := "res://data/story/sm_bubueys"
const SCANS := "res://assets/story/sm_bubueys/scans"
const PLANTS := "res://assets/story/sm_bubueys/plants"
## Ten people of Microsoft Rocketbox who stand about, as the rest of the game has them.
const PEOPLE := "res://assets/people/lookout"
const WARM := Color(1.0, 0.78, 0.5)

var court := Node3D.new()
var place := {}
var plan := {}
var scans: RefCounted
var room: Node3D
var yard: Node3D
var grove: Node3D
var people: Array[MeshInstance3D] = []
## What the builder below has gathered: material -> SurfaceTool.
var _tools := {}
var _order := []
var _bulbs := PackedVector3Array()
var _glow: StandardMaterial3D
var _lamps: Array[OmniLight3D] = []
var _made := {}
var _canvas: Array[StandardMaterial3D] = []
var _held := -1
var _day_held := false
var _on := false
var _since := 9.0


func _ready() -> void:
	place = JSON.parse_string(FileAccess.get_file_as_string(DATA.path_join("place.json")))
	plan = place.plan
	court.name = "Court"
	court.position = Vector3(place.origin[0], place.origin[1], place.origin[2])
	court.rotation.y = place.yaw
	add_child(court)
	scans = Scanned.open(SCANS)
	_furniture()
	_ground()
	_hall()
	_shed()
	_front()
	_court_things()
	_shades()
	_commit("Built")
	_plants()
	_people()
	_string_lights()
	_words()
	_lamps_inside()
	lit(false)
	_held = -1


func _process(dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if grove and camera: grove.update(camera.global_position - global_position)
	for one in people: one.step(dt)
	_since += dt
	if _since < 0.1: return
	_since = 0.0
	var sun := _sun()
	if sun == null: return
	var up := smoothstep(-0.05, 0.3, sun.global_basis.z.y) * (1.0 if sun.visible else 0.0)
	for m in _canvas: m.emission_energy_multiplier = 0.0 if _on else 0.15 * up
	if grove and not _day_held:
		var high := maxf(sun.global_basis.z.y, 0.0)
		var beam := Vector3(sun.light_color.r, sun.light_color.g, sun.light_color.b) * sun.light_energy * high * (1.0 if sun.visible else 0.0)
		grove.light(Vector3(0.22, 0.27, 0.36) * smoothstep(-0.1, 0.25, sun.global_basis.z.y) + beam * 0.3)
	if _held >= 0: return
	# The way the light travels is -Z of the sun: it is low when that hardly points down.
	var low := sun.global_basis.z.y < 0.12 or not sun.visible or sun.light_energy < 0.05
	if low != _on: _light(low)


## Hold the lamps on or off, whatever the sun does. `lit_by_sun()` gives them back to it.
func lit(on: bool) -> void:
	_held = 1 if on else 0
	_light(on)


func lit_by_sun() -> void:
	_held = -1


## A point of the plan, in court metres, where it is in the world.
func at(p: Vector3) -> Vector3:
	return court.global_transform * p


func _sun() -> DirectionalLight3D:
	var top := get_tree().current_scene if is_inside_tree() else null
	if top == null: return null
	for one in top.find_children("*", "DirectionalLight3D", true, false): return one
	return null


func _light(on: bool) -> void:
	_on = on
	if _glow:
		_glow.emission_energy_multiplier = 3.2 if on else 0.0
		_glow.albedo_color = Color(1.0, 0.93, 0.8) if on else Color(0.93, 0.9, 0.84)
	for lamp in _lamps: lamp.visible = on or lamp.get_meta(&"inside", false)


# ---------- furniture, from tools/interior ----------

func _furniture() -> void:
	room = _furnished("room")
	# What stands inside is in the shed's own shade: it need not be drawn again for the sun's.
	if room:
		var seen := {}
		for node: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in node.mesh.get_surface_count():
				var plain: BaseMaterial3D = node.mesh.surface_get_material(i)
				if plain and not seen.has(plain.resource_name):
					seen[plain.resource_name] = true
					_wood(plain, plain.resource_name)
	yard = _furnished("yard")
	if yard:
		var nothing := StandardMaterial3D.new()
		nothing.albedo_color = Color(1, 1, 1, 0)
		nothing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		nothing.alpha_scissor_threshold = 0.5
		nothing.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var paint := {}
		for node: MeshInstance3D in yard.find_children("*", "MeshInstance3D", true, false):
			for i in node.mesh.get_surface_count():
				var plain: BaseMaterial3D = node.mesh.surface_get_material(i)
				if plain == null: continue
				var finish := plain.resource_name
				if finish == "accent.void" or finish == "wall.paint":
					node.set_surface_override_material(i, nothing)
				elif not paint.has(finish):
					paint[finish] = true
					_outdoors(plain, finish)


## Timber and stone have their colour in a drawn picture, which the models come without: here it is as one tone.
const TONES := {"timber.frame": Color(0.6, 0.43, 0.27), "stone.counter": Color(0.17, 0.16, 0.15), "joinery.deep": Color(0.3, 0.2, 0.13), "joinery.dark": Color(0.2, 0.14, 0.1)}


func _wood(m: BaseMaterial3D, finish: String) -> void:
	if not TONES.has(finish): return
	m.albedo_color = TONES[finish]
	m.roughness = 0.35 if finish == "stone.counter" else 0.6


## Furniture that stands in the weather: paint that is no longer new, glaze that shines.
func _outdoors(m: BaseMaterial3D, finish: String) -> void:
	_wood(m, finish)
	if finish == "joinery.white":
		m.albedo_color = Color(0.86, 0.85, 0.81)
		m.roughness = 0.62
	elif finish.begins_with("accent.") and not finish in ["accent.soil", "accent.concrete", "accent.clay"]:
		m.roughness = 0.22
		m.metallic_specular = 0.6
	elif finish == "accent.soil":
		m.albedo_color = Color(0.16, 0.12, 0.09)
		m.roughness = 1.0


func _furnished(name: String) -> Node3D:
	var made: Node3D = Furnished.new()
	made.name = name.capitalize()
	court.add_child(made)
	if not made.open(DATA.path_join(name + ".json")):
		made.queue_free()
		return null
	return made


# ---------- the builder: flat pieces by material, laid in metres ----------

func _tool(m: Material) -> SurfaceTool:
	if not _tools.has(m):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[m] = st
		_order.append(m)
	return _tools[m]


## Everything gathered so far becomes one mesh, a surface a material.
func _commit(called: String, shadows := true) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for m: Material in _order:
		var st: SurfaceTool = _tools[m]
		st.generate_tangents()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	_tools.clear()
	_order.clear()
	var node := MeshInstance3D.new()
	node.name = called
	node.mesh = mesh
	if not shadows: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	court.add_child(node)
	return node


## Texture metres of a point on a face with normal n: across and down a wall, x and z on a floor, along the ridge and down a roof.
func _uv(p: Vector3, n: Vector3, turned: bool) -> Vector2:
	var uv: Vector2
	if absf(n.y) > 0.95: uv = Vector2(p.x, p.z)
	else:
		var across := Vector3.UP.cross(n).normalized()
		uv = Vector2(p.dot(across), -p.dot(n.cross(across)))
	return Vector2(uv.y, uv.x) if turned else uv


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, turned: bool) -> void:
	# Godot shows the side on which the corners run clockwise.
	var corners := [a, b, c] if (c - a).cross(b - a).dot(n) > 0.0 else [a, c, b]
	for p: Vector3 in corners:
		st.set_normal(n)
		st.set_uv(_uv(p, n, turned))
		st.add_vertex(p)


func _quad(m: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n := Vector3.ZERO, turned := false) -> void:
	if n == Vector3.ZERO: n = (c - a).cross(b - a).normalized()
	var st := _tool(m)
	_tri(st, a, b, c, n, turned)
	_tri(st, a, c, d, n, turned)


## A box between two corners. `faces` names those to draw: any of "x-", "x+", "y-", "y+", "z-", "z+", or all but the underside.
func _box(m: Material, lo: Vector3, hi: Vector3, faces: Array = ["x-", "x+", "y+", "z-", "z+"], turned := false) -> void:
	for face: String in faces:
		var axis := "xyz".find(face[0])
		var side := 1.0 if face[1] == "+" else -1.0
		var n := Vector3.ZERO
		n[axis] = side
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var at_ := hi[axis] if side > 0 else lo[axis]
		var corners := []
		for pair in [[lo[u], lo[v]], [hi[u], lo[v]], [hi[u], hi[v]], [lo[u], hi[v]]]:
			var p := Vector3.ZERO
			p[axis] = at_
			p[u] = pair[0]
			p[v] = pair[1]
			corners.append(p)
		_quad(m, corners[0], corners[1], corners[2], corners[3], n, turned)


## An upright wall from `from` along the unit vector `along`, `length` long, its top at `top` (a height, or [[distance, height] ...]),
## with openings [from, to, sill, head] left out. `n` is the side it shows.
func _wall(m: Material, from: Vector3, along: Vector3, length: float, top, n: Vector3, holes: Array = [], turned := false) -> void:
	var line: Array = top if top is Array else [[0.0, top], [length, top]]
	var cuts := [0.0, length]
	for h in holes: cuts.append_array([clampf(h[0], 0.0, length), clampf(h[1], 0.0, length)])
	for row in line: cuts.append(clampf(row[0], 0.0, length))
	cuts.sort()
	for i in cuts.size() - 1:
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		if b - a < 1e-4: continue
		var spans := [[0.0, -1.0]]          # [bottom, top], -1 for the wall's own top
		var inside := holes.filter(func(h): return h[0] <= a + 1e-4 and h[1] >= b - 1e-4)
		inside.sort_custom(func(p, q): return p[2] < q[2])
		for h in inside:
			spans[-1][1] = h[2]
			spans.append([h[3], -1.0])
		for span in spans:
			var a_top: float = _height(line, a) if span[1] < 0.0 else span[1]
			var b_top: float = _height(line, b) if span[1] < 0.0 else span[1]
			if a_top - span[0] < 1e-4 and b_top - span[0] < 1e-4: continue
			var pa := from + along * a
			var pb := from + along * b
			_quad(m, pa + Vector3.UP * span[0], pb + Vector3.UP * span[0], pb + Vector3.UP * b_top, pa + Vector3.UP * a_top, n, turned)


func _height(line: Array, at_: float) -> float:
	for i in line.size() - 1:
		if at_ <= line[i + 1][0] + 1e-6:
			var t: float = inverse_lerp(line[i][0], line[i + 1][0], at_)
			return lerpf(line[i][1], line[i + 1][1], clampf(t, 0.0, 1.0))
	return line[-1][1]


## A round bar from a to b.
func _bar(m: Material, a: Vector3, b: Vector3, r: float, sides := 6) -> void:
	var st := _tool(m)
	var way := (b - a).normalized()
	var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(way)
	for i in sides:
		var t0 := TAU * i / sides
		var t1 := TAU * (i + 1) / sides
		var n0 := side * cos(t0) + up * sin(t0)
		var n1 := side * cos(t1) + up * sin(t1)
		var corners := [a + n0 * r, a + n1 * r, b + n1 * r, b + n0 * r]
		var normals := [n0, n1, n1, n0]
		var mid := (n0 + n1).normalized()
		for k: int in ([0, 1, 2, 0, 2, 3] if (corners[2] - corners[0]).cross(corners[1] - corners[0]).dot(mid) > 0.0 else [0, 2, 1, 0, 3, 2]):
			st.set_normal(normals[k])
			st.set_uv(Vector2(float(i + (1 if k in [1, 2] else 0)) / sides, 0.0 if k < 2 else 1.0))
			st.add_vertex(corners[k])


## A sheet between four corners that hangs `sag` at its middle, seen from both sides by its material.
func _sheet(m: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, sag: float, cells := 6) -> void:
	var st := _tool(m)
	var grid := []
	for j in cells + 1:
		var row := []
		for i in cells + 1:
			var s := float(i) / cells
			var t := float(j) / cells
			var p := a.lerp(b, s).lerp(d.lerp(c, s), t)
			p.y -= sag * 16.0 * s * (1.0 - s) * t * (1.0 - t)
			row.append(p)
		grid.append(row)
	for j in cells:
		for i in cells:
			var p0: Vector3 = grid[j][i]
			var p1: Vector3 = grid[j][i + 1]
			var p2: Vector3 = grid[j + 1][i + 1]
			var p3: Vector3 = grid[j + 1][i]
			var n := (p2 - p0).cross(p1 - p0).normalized()
			if n.y < 0.0: n = -n
			for p: Vector3 in [p0, p1, p2, p0, p2, p3]:
				st.set_normal(n)
				st.set_uv(Vector2(p.x, p.z))
				st.add_vertex(p)


## Galvanised sheet: the scan calls it bare metal, which in shade shows nothing but the sky. Zinc that has stood for years is dull.
func _iron(tint: Color) -> Material:
	var m: StandardMaterial3D = scans.surface("corrugated_iron_03", tint, true)
	m.metallic = 0.0
	m.metallic_texture = null
	m.metallic_specular = 0.6
	m.albedo_color = tint * 1.18
	return m


func _paint(colour: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var key := "paint %s %s %s" % [colour.to_html(), rough, metal]
	if not _made.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = colour
		m.roughness = rough
		m.metallic = metal
		_made[key] = m
	return _made[key]


func _cloth(colour: Color) -> StandardMaterial3D:
	var key := "cloth " + colour.to_html()
	if not _made.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = colour
		m.roughness = 0.95
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		# The sun comes through canvas.
		m.backlight_enabled = true
		m.backlight = Color(0.9, 0.86, 0.74)
		# Canvas glows with the day that falls on its other side: Compatibility has no light through a sheet.
		m.emission_enabled = true
		m.emission = colour
		m.emission_energy_multiplier = 0.0
		_canvas.append(m)
		_made[key] = m
	return _made[key]


# ---------- the ground ----------

func _ground() -> void:
	var concrete: Material = scans.surface("concrete_floor_worn_001", Color(2.25, 2.18, 2.02), true)
	var asphalt: Material = scans.surface("asphalt_04", Color(0.82, 0.82, 0.84), true)
	var c: Dictionary = plan.court
	var s: Dictionary = plan.shed
	var edge: float = plan.yard.edge
	# The court and what lies before the café are one slab, two centimetres over the street.
	_box(concrete, Vector3(edge, -0.2, plan.hall.wall), Vector3(c.to, 0.02, s.near), ["y+", "x-"])
	_box(concrete, Vector3(edge, -0.2, s.near), Vector3(s.front, 0.02, s.far + 1.5), ["y+", "x-", "z+"])
	# The street's own asphalt runs up to it, and past the hall's front.
	_box(asphalt, Vector3(plan.yard.hedge - 1.0, -0.2, -46.0), Vector3(edge, 0.008, 30.0), ["y+"])
	_box(asphalt, Vector3(edge, -0.2, -46.0), Vector3(0.0, 0.008, plan.hall.wall), ["y+"])
	_box(asphalt, Vector3(edge, -0.2, s.far + 1.5), Vector3(s.to, 0.008, 30.0), ["y+"])
	# Three bays in paint that cars have worn.
	var line := _paint(Color(0.8, 0.8, 0.76), 0.9)
	var bay: Array = plan.story.bay
	for i in 4:
		var z: float = bay[2] - 1.35 + (i - 1) * 2.7
		_box(line, Vector3(edge - 5.2, 0.0, z - 0.05), Vector3(edge - 0.3, 0.011, z + 0.05), ["y+"])
	# A hedge closes the far side of the street.
	var leaf := _paint(Color(0.1, 0.17, 0.07), 1.0)
	_box(leaf, Vector3(plan.yard.hedge - 1.0, 0.0, -44.0), Vector3(plan.yard.hedge, 1.6, 24.0))


# ---------- the hall on the south-east side ----------

func _hall() -> void:
	var h: Dictionary = plan.hall
	var iron: Material = _iron(Color(1.05, 1.07, 1.1))
	var concrete: Material = scans.surface("concrete_floor_worn_001", Color(1.9, 1.86, 1.76), true)
	var plaster: Material = scans.surface("painted_plaster_wall", Color(0.9, 0.88, 0.82), true)
	var band := _paint(Color(0.8, 0.79, 0.74), 0.85)
	var z: float = h.wall
	var sheet_top: float = h.foot + h.sheet
	# A concrete foot that stands 12 cm proud, corrugated sheet on it, a pale band under the roof.
	_box(concrete, Vector3(h.from, 0.0, z), Vector3(h.to, h.foot, z + 0.12), ["y+", "z+", "x-"])
	_wall(iron, Vector3(h.from, h.foot, z), Vector3.RIGHT, h.to - h.from, sheet_top - h.foot, Vector3.BACK)
	_box(band, Vector3(h.from, sheet_top, z - 0.3), Vector3(h.to, h.top, z + 0.03), ["z+", "y-", "y+", "x-"])
	# Its other sides, which nobody has photographed for us: plain plaster.
	_wall(plaster, Vector3(h.from, 0.0, z - h.deep), Vector3.BACK, h.deep, h.top, Vector3.LEFT)
	_wall(plaster, Vector3(h.to, 0.0, z - h.deep), Vector3.BACK, h.deep, h.top, Vector3.RIGHT)
	_wall(plaster, Vector3(h.from, 0.0, z - h.deep), Vector3.RIGHT, h.to - h.from, h.top, Vector3.FORWARD)
	_quad(_paint(Color(0.5, 0.5, 0.48), 0.9), Vector3(h.from, h.top, z - h.deep), Vector3(h.to, h.top, z - h.deep), Vector3(h.to, h.top, z), Vector3(h.from, h.top, z), Vector3.UP)
	# A pipe along the foot, two that come down the sheet, a box where they meet.
	var steel := _paint(Color(0.55, 0.56, 0.56), 0.5, 0.6)
	_bar(steel, Vector3(h.from + 0.4, h.foot + 0.09, z + 0.07), Vector3(27.0, h.foot + 0.09, z + 0.07), 0.028)
	for x: float in [6.3, 17.8]:
		_bar(steel, Vector3(x, h.foot + 0.09, z + 0.05), Vector3(x, sheet_top - 0.4, z + 0.05), 0.022)
		_box(_paint(Color(0.48, 0.5, 0.5), 0.6, 0.4), Vector3(x - 0.09, 1.3, z), Vector3(x + 0.09, 1.56, z + 0.1))
	# The line drawings, in white paint on the sheet.
	var drawing := StandardMaterial3D.new()
	drawing.albedo_texture = load(DATA.path_join("mural.png"))
	drawing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drawing.roughness = 0.7
	drawing.render_priority = 1
	var art := MeshInstance3D.new()
	var face := QuadMesh.new()
	face.size = Vector2(22.0, 4.0)
	art.mesh = face
	art.material_override = drawing
	art.position = Vector3(1.2 + 11.0, h.foot + 0.25 + 2.0, z + 0.012)
	art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	art.name = "Drawings"
	court.add_child(art)


# ---------- the long shed with the café in it ----------

func _shed() -> void:
	var s: Dictionary = plan.shed
	var r: Dictionary = plan.rooms
	var stucco: Material = scans.surface("painted_plaster_wall", Color(1.36, 1.35, 1.3), true)
	var boards: Material = scans.surface("white_planks_clean", Color(1.22, 1.21, 1.17), true)
	var roof: Material = _iron(Color(0.62, 0.64, 0.66))
	var long: float = s.to - s.front
	# Toward the court: stucco, with the café's two windows.
	var holes := []
	for w in r.court_windows: holes.append([w.x - w.width / 2 - s.front, w.x + w.width / 2 - s.front, w.sill, w.head])
	_wall(stucco, Vector3(s.front, 0.0, s.near - 0.015), Vector3.RIGHT, long, s.eaves, Vector3.FORWARD, holes)
	_wall(stucco, Vector3(s.front, 0.0, s.far), Vector3.RIGHT, long, s.eaves, Vector3.BACK)
	_wall(stucco, Vector3(s.to, 0.0, s.near), Vector3.BACK, s.far - s.near, [[0.0, s.eaves], [s.ridge_at - s.near, s.ridge], [s.far - s.near, s.eaves]], Vector3.RIGHT)
	# Toward the street: white boards laid flat, up to a false front that hides the gable.
	holes = [[r.door.z - r.door.width / 2 - s.near, r.door.z + r.door.width / 2 - s.near, 0.0, r.door.height]]
	for w in r.hatches: holes.append([w.z - w.width / 2 - s.near, w.z + w.width / 2 - s.near, w.sill, w.head])
	for w in r.clerestory: holes.append([w.z - w.width / 2 - s.near, w.z + w.width / 2 - s.near, r.clerestory_sill, r.clerestory_head])
	_wall(boards, Vector3(s.front - 0.015, 0.0, s.near - 0.015), Vector3.BACK, s.far - s.near + 0.015, s.false_front, Vector3.LEFT, holes.map(func(h): return [h[0] + 0.015, h[1] + 0.015, h[2], h[3]]), true)
	_wall(boards, Vector3(s.front + 0.14, s.eaves, s.near), Vector3.BACK, s.far - s.near, s.false_front - s.eaves, Vector3.RIGHT, [], true)
	_box(_paint(Color(0.9, 0.89, 0.85), 0.7), Vector3(s.front - 0.04, s.false_front, s.near - 0.03), Vector3(s.front + 0.18, s.false_front + 0.06, s.far + 0.03), ["x-", "x+", "y+", "y-", "z-", "z+"])
	_box(boards, Vector3(s.front, s.eaves, s.near - 0.001), Vector3(s.front + 0.14, s.false_front, s.near), ["z-"], true)
	# Reveals of the door and the hatches, a board deep.
	var white := _paint(Color(0.9, 0.89, 0.85), 0.7)
	var deep: float = r.wall
	_box(white, Vector3(s.front, 0.0, r.door.z - r.door.width / 2 - 0.05), Vector3(s.front + deep, r.door.height, r.door.z - r.door.width / 2), ["z+", "x-"])
	_box(white, Vector3(s.front, 0.0, r.door.z + r.door.width / 2), Vector3(s.front + deep, r.door.height, r.door.z + r.door.width / 2 + 0.05), ["z-", "x-"])
	_box(white, Vector3(s.front, r.door.height, r.door.z - r.door.width / 2 - 0.05), Vector3(s.front + deep, r.door.height + 0.05, r.door.z + r.door.width / 2 + 0.05), ["y-", "x-"])
	# The roof: corrugated, its ridge along the shed, a hand over the court.
	var over := 0.35
	var slope: float = (s.ridge - s.eaves) / (s.ridge_at - s.near)
	_quad(roof, Vector3(s.front + 0.14, s.eaves - over * slope, s.near - over), Vector3(s.to, s.eaves - over * slope, s.near - over), Vector3(s.to, s.ridge, s.ridge_at), Vector3(s.front + 0.14, s.ridge, s.ridge_at))
	_quad(roof, Vector3(s.front + 0.14, s.ridge, s.ridge_at), Vector3(s.to, s.ridge, s.ridge_at), Vector3(s.to, s.eaves, s.far), Vector3(s.front + 0.14, s.eaves, s.far))
	var fascia := _paint(Color(0.86, 0.85, 0.8), 0.7)
	_box(fascia, Vector3(s.front + 0.14, s.eaves - over * slope - 0.14, s.near - over - 0.02), Vector3(s.to, s.eaves - over * slope + 0.02, s.near - over), ["z-", "y-"])
	_quad(fascia, Vector3(s.front + 0.14, s.eaves - over * slope - 0.02, s.near - over), Vector3(s.to, s.eaves - over * slope - 0.02, s.near - over), Vector3(s.to, s.eaves - 0.02, s.near), Vector3(s.front + 0.14, s.eaves - 0.02, s.near), Vector3.DOWN)
	# Gutter and its pipe.
	var steel := _paint(Color(0.7, 0.71, 0.7), 0.45, 0.5)
	_bar(steel, Vector3(s.front + 0.2, s.eaves - over * slope - 0.06, s.near - over - 0.07), Vector3(s.to, s.eaves - over * slope - 0.1, s.near - over - 0.07), 0.055)
	_bar(steel, Vector3(8.4, s.eaves - over * slope - 0.1, s.near - over - 0.07), Vector3(8.4, s.eaves - 0.75, s.near - 0.05), 0.035)
	_bar(steel, Vector3(8.4, s.eaves - 0.75, s.near - 0.05), Vector3(8.4, 0.1, s.near - 0.05), 0.035)


# ---------- before the café ----------

func _front() -> void:
	var s: Dictionary = plan.shed
	var y: Dictionary = plan.yard
	var steel := _paint(Color(0.2, 0.2, 0.2), 0.5, 0.5)
	var canvas := _cloth(Color(0.93, 0.9, 0.82))
	var high: float = y.canopy_height
	for c in y.canopies:
		var x0: float = c[0]
		var x1: float = c[1]
		var z0: float = c[2]
		var z1: float = c[3]
		for x: float in [x0, x1]:
			for z: float in [z0, z1]:
				_bar(steel, Vector3(x, 0.0, z), Vector3(x, high, z), 0.028)
		for x: float in [x0, x1]: _bar(steel, Vector3(x, high, z0), Vector3(x, high, z1), 0.022)
		for z: float in [z0, z1]: _bar(steel, Vector3(x0, high, z), Vector3(x1, high, z), 0.022)
		# The canvas rises to a low ridge and hangs a hand over the frame.
		var mid := (z0 + z1) / 2.0
		_bar(steel, Vector3(x0, high + 0.5, mid), Vector3(x1, high + 0.5, mid), 0.018)
		_sheet(canvas, Vector3(x0 - 0.1, high + 0.02, z0 - 0.1), Vector3(x1 + 0.1, high + 0.02, z0 - 0.1), Vector3(x1 + 0.1, high + 0.52, mid), Vector3(x0 - 0.1, high + 0.52, mid), 0.035, 4)
		_sheet(canvas, Vector3(x0 - 0.1, high + 0.52, mid), Vector3(x1 + 0.1, high + 0.52, mid), Vector3(x1 + 0.1, high + 0.02, z1 + 0.1), Vector3(x0 - 0.1, high + 0.02, z1 + 0.1), 0.035, 4)
		for x: float in [x0 - 0.1, x1 + 0.1]:
			_quad(canvas, Vector3(x, high + 0.02, z0 - 0.1), Vector3(x, high + 0.02, z1 + 0.1), Vector3(x, high + 0.52, mid), Vector3(x, high + 0.52, mid), Vector3(signf(x - (x0 + x1) / 2), 0, 0))
			_quad(canvas, Vector3(x, high - 0.16, z0 - 0.1), Vector3(x, high - 0.16, z1 + 0.1), Vector3(x, high + 0.02, z1 + 0.1), Vector3(x, high + 0.02, z0 - 0.1), Vector3(signf(x - (x0 + x1) / 2), 0, 0))
		for z: float in [z0 - 0.1, z1 + 0.1]:
			_quad(canvas, Vector3(x0 - 0.1, high - 0.16, z), Vector3(x1 + 0.1, high - 0.16, z), Vector3(x1 + 0.1, high + 0.02, z), Vector3(x0 - 0.1, high + 0.02, z), Vector3(0, 0, signf(z - mid)))
		_string(Vector3(x0, high - 0.08, z0), Vector3(x1, high - 0.08, z1), 0.22, 0.45)
		_string(Vector3(x0, high - 0.08, z1), Vector3(x1, high - 0.08, z0), 0.22, 0.45)
	# A corrugated flap over the two hatches, held up on two struts.
	var r: Dictionary = plan.rooms
	var iron: Material = _iron(Color(0.95, 0.96, 0.98))
	var z_from: float = r.hatches[0].z - 0.85
	var z_to: float = r.hatches[-1].z + 0.85
	var head: float = r.hatches[0].head + 0.1
	_quad(iron, Vector3(s.front - 0.02, head + 0.28, z_from), Vector3(s.front - 0.02, head + 0.28, z_to), Vector3(s.front - 0.95, head, z_to), Vector3(s.front - 0.95, head, z_from))
	_quad(iron, Vector3(s.front - 0.02, head + 0.27, z_from), Vector3(s.front - 0.02, head + 0.27, z_to), Vector3(s.front - 0.95, head - 0.01, z_to), Vector3(s.front - 0.95, head - 0.01, z_from), Vector3(-0.28, -0.95, 0).normalized())
	for z: float in [z_from + 0.15, z_to - 0.15]:
		_bar(steel, Vector3(s.front - 0.02, head - 0.75, z), Vector3(s.front - 0.85, head + 0.01, z), 0.012)
	# A shelf under the hatches to lean on.
	var timber: Material = scans.surface("weathered_brown_planks", Color(1.15, 1.0, 0.85), true)
	_box(timber, Vector3(s.front - 0.3, r.hatches[0].sill - 0.045, z_from + 0.2), Vector3(s.front, r.hatches[0].sill, z_to - 0.2), ["x-", "y+", "y-", "z-", "z+"])
	# The board with the name, on the false front over the door.
	_box(timber, Vector3(s.front - 0.05, 2.78, r.door.z - 1.55), Vector3(s.front, 3.62, r.door.z + 1.55), ["x-", "y+", "y-", "z-", "z+"], true)


# ---------- along the court ----------

func _court_things() -> void:
	var s: Dictionary = plan.shed
	var c: Dictionary = plan.court
	var cedar: Material = scans.surface("weathered_brown_planks", Color(2.0, 1.66, 1.28), true)
	var e: Array = c.enclosure
	# A lean-to of cedar boards against the shed, where the café keeps what it needs.
	_box(cedar, Vector3(e[0], 0.0, e[2]), Vector3(e[1], e[3], s.near), ["x-", "x+", "z-"])
	var frame := _paint(Color(0.9, 0.89, 0.85), 0.7)
	for x: float in [e[0], (e[0] + e[1]) / 2.0, e[1]]:
		_box(frame, Vector3(x - 0.045, 0.0, e[2] - 0.02), Vector3(x + 0.045, e[3], e[2]), ["x-", "x+", "z-"])
	for y: float in [0.05, e[3] - 0.05]:
		_box(frame, Vector3(e[0], y - 0.045, e[2] - 0.02), Vector3(e[1], y + 0.045, e[2]), ["y-", "y+", "z-"])
	var iron: Material = _iron(Color(0.8, 0.82, 0.84))
	_quad(iron, Vector3(e[0] - 0.08, e[3] + 0.02, e[2] - 0.12), Vector3(e[1] + 0.08, e[3] + 0.02, e[2] - 0.12), Vector3(e[1] + 0.08, e[3] + 0.2, s.near), Vector3(e[0] - 0.08, e[3] + 0.2, s.near))
	# The court ends at a fence of boards.
	_box(cedar, Vector3(c.to, 0.0, plan.hall.wall), Vector3(c.to + 0.06, 2.3, s.near), ["x-", "y+"], true)
	# On the shed's wall: meters and their pipes, a grey door, a barred window, as on every such wall.
	var grey := _paint(Color(0.47, 0.49, 0.5), 0.55, 0.3)
	var dark := _paint(Color(0.2, 0.21, 0.22), 0.5, 0.4)
	var z: float = s.near
	for i in 3:
		var x := 12.0 + i * 0.42
		_box(grey, Vector3(x, 1.25, z - 0.14), Vector3(x + 0.3, 1.72, z))
		_bar(dark, Vector3(x + 0.15, 1.72, z - 0.05), Vector3(x + 0.15, 2.4, z - 0.05), 0.014)
		_bar(dark, Vector3(x + 0.15, 1.25, z - 0.05), Vector3(x + 0.15, 0.95, z - 0.05), 0.014)
	_bar(dark, Vector3(11.9, 0.95, z - 0.05), Vector3(13.3, 0.95, z - 0.05), 0.018)
	_bar(dark, Vector3(12.15, 2.4, z - 0.05), Vector3(21.0, 2.4, z - 0.05), 0.014)
	_box(grey, Vector3(13.4, 0.9, z - 0.2), Vector3(13.95, 1.9, z))
	var door := _paint(Color(0.42, 0.45, 0.47), 0.6)
	_box(_paint(Color(0.82, 0.81, 0.77), 0.7), Vector3(15.0, 0.0, z - 0.03), Vector3(16.1, 2.14, z), ["z-", "x-", "x+", "y+"])
	_box(door, Vector3(15.07, 0.02, z - 0.045), Vector3(16.03, 2.07, z), ["z-", "x-", "x+", "y+"])
	_bar(_paint(Color(0.75, 0.75, 0.73), 0.3, 0.9), Vector3(15.93, 1.02, z - 0.05), Vector3(15.93, 1.02, z - 0.11), 0.022)
	var pane := _paint(Color(0.05, 0.06, 0.07), 0.1)
	for x: float in [18.2, 24.5]:
		_box(_paint(Color(0.82, 0.81, 0.77), 0.7), Vector3(x - 0.06, 1.14, z - 0.03), Vector3(x + 1.16, 2.16, z), ["z-", "x-", "x+", "y+", "y-"])
		_box(pane, Vector3(x, 1.2, z - 0.035), Vector3(x + 1.1, 2.1, z), ["z-"])
		for i in 8: _bar(dark, Vector3(x + 0.07 + i * 0.137, 1.16, z - 0.07), Vector3(x + 0.07 + i * 0.137, 2.14, z - 0.07), 0.008, 4)
		for h: float in [1.3, 2.0]: _bar(dark, Vector3(x - 0.02, h, z - 0.07), Vector3(x + 1.12, h, z - 0.07), 0.008, 4)
	# Bins at the far end.
	for i in 3:
		var x := 26.2 + i * 0.75
		var colour: Color = [Color(0.08, 0.2, 0.12), Color(0.1, 0.16, 0.3), Color(0.1, 0.1, 0.1)][i]
		var bin := _paint(colour, 0.5)
		_box(bin, Vector3(x, 0.0, z - 0.78), Vector3(x + 0.6, 1.0, z - 0.1))
		_box(bin, Vector3(x - 0.02, 1.0, z - 0.82), Vector3(x + 0.62, 1.06, z - 0.08), ["x-", "x+", "y+", "z-", "z+", "y-"])
	# A wall lamp over the grey door and one by the lean-to.
	for x: float in [15.55, 8.9]:
		_box(dark, Vector3(x - 0.07, 2.3, z - 0.16), Vector3(x + 0.07, 2.42, z))
		_bulbs.append(Vector3(x, 2.27, z - 0.1))


# ---------- shade over the court ----------

func _shades() -> void:
	var s: Dictionary = plan.shed
	var canvas := _cloth(Color(0.94, 0.91, 0.83))
	var steel := _paint(Color(0.6, 0.6, 0.58), 0.4, 0.7)
	var hall: float = plan.hall.wall
	for i in plan.court.sails.size():
		var sail: Array = plan.court.sails[i]
		# Each sail is tied high on the hall and low on the shed's eaves, and the next one the other way.
		var high := 3.35 if i % 2 == 0 else 2.75
		var low := 2.6 if i % 2 == 0 else 3.2
		var a := Vector3(sail[0], high, hall + 0.15)
		var b := Vector3(sail[1], low + 0.25, hall + 0.15)
		var c := Vector3(sail[1], high - 0.45, s.near - 0.45)
		var d := Vector3(sail[0], low, s.near - 0.45)
		_sheet(canvas, a, b, c, d, 0.16)
		for p: Vector3 in [a, b]: _bar(steel, p, Vector3(p.x, p.y + 0.12, hall + 0.01), 0.006, 3)
		for p: Vector3 in [c, d]: _bar(steel, p, Vector3(p.x, s.eaves - 0.2, s.near - 0.36), 0.006, 3)
	# String lights in long sags from the hall to the shed, all down the seating.
	var n := 7
	for i in n:
		var x0: float = 1.2 + i * (plan.court.seating - 2.0) / (n - 1)
		var x1: float = x0 + (1.6 if i % 2 == 0 else -1.6)
		_string(Vector3(x0, 3.5, hall + 0.03), Vector3(clampf(x1, 0.6, plan.court.seating), s.eaves - 0.25, s.near - 0.36), 0.3, 0.5)


## A cord from a to b that hangs `sag` at its middle, with a bulb every `apart` metres.
func _string(a: Vector3, b: Vector3, sag: float, apart: float) -> void:
	var cord := _paint(Color(0.06, 0.06, 0.06), 0.6)
	var steps := maxi(4, int(a.distance_to(b) / apart))
	var last := a
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var p := a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
		_bar(cord, last, p, 0.005, 3)
		if i < steps: _bulbs.append(p - Vector3.UP * 0.05)
		last = p


func _string_lights() -> void:
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color(0.93, 0.9, 0.84)
	_glow.roughness = 0.15
	_glow.emission_enabled = true
	_glow.emission = WARM
	var bulb := SphereMesh.new()
	bulb.radius = 0.028
	bulb.height = 0.07
	bulb.radial_segments = 6
	bulb.rings = 3
	bulb.material = _glow
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = bulb
	many.instance_count = _bulbs.size()
	for i in _bulbs.size(): many.set_instance_transform(i, Transform3D(Basis.IDENTITY, _bulbs[i]))
	var node := MultiMeshInstance3D.new()
	node.name = "Bulbs"
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	court.add_child(node)
	# What all those bulbs throw together: a few lamps without shadows, each reaching its own stretch.
	var y: Dictionary = plan.yard
	var spots := [Vector3(4.0, 2.7, 0.6), Vector3(11.5, 2.7, 0.6), Vector3(19.0, 2.7, 0.6)]
	for c in y.canopies: spots.append(Vector3((c[0] + c[1]) / 2.0, y.canopy_height - 0.3, (c[2] + c[3]) / 2.0))
	for p: Vector3 in spots: _lamp(p, 7.5, 1.6, false)


func _lamp(p: Vector3, reach: float, energy: float, inside: bool) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = p
	lamp.omni_range = reach
	lamp.light_energy = energy
	lamp.light_color = Color(1.0, 0.93, 0.84) if inside else WARM
	lamp.shadow_enabled = false
	lamp.omni_attenuation = 1.4
	lamp.set_meta(&"inside", inside)
	court.add_child(lamp)
	_lamps.append(lamp)


## The room has no window to the sun before noon: its own lamps are on all day, as they are there.
func _lamps_inside() -> void:
	_lamp(Vector3(2.6, 2.2, 11.0), 7.0, 0.9, true)
	_lamp(Vector3(5.0, 2.2, 12.6), 5.0, 0.7, true)
	_lamp(Vector3(3.5, 2.2, 4.6), 5.0, 0.6, true)


# ---------- what grows ----------

## The palm at the mouth, small trees and bushes in the pots and boxes, climbers on the walls: grown by Atum World's
## tools/planting from sources/venues/sm_bubueys/plants.json. They stand in the town's frame, where their shaders measure.
func _plants() -> void:
	if not FileAccess.file_exists(PLANTS.path_join("planting.json")): return
	grove = Grove.new()
	grove.name = "Plants"
	add_child(grove)
	if not grove.open(PLANTS, {"near": 46.0, "mid": 400.0, "band": 6.0, "step": 1.5, "breeze": 0.06}): return
	var rows := {}
	for row in place.get("plants", []):
		var p: Vector3 = court.transform * Vector3(row[1][0], row[1][1], row[1][2])
		if not rows.has(row[0]): rows[row[0]] = PackedFloat32Array()
		rows[row[0]].append_array([p.x, p.y, p.z, row[2] + place.yaw, row[3]])
	for kind: String in rows: grove.plant(kind, rows[kind])
	grove.finish()
	grove.light(Vector3(0.5, 0.55, 0.6))


## The light on level ground, as lighting/light_rig.gd has it: `sky_light() + sun_light() * 0.3`. Without it the place reads it off the sun.
func daylight(day: Vector3) -> void:
	_day_held = true
	if grove: grove.light(day)


# ---------- who is there ----------

func _people() -> void:
	for row in place.get("people", []):
		var folder := PEOPLE.path_join(row.who)
		if not FileAccess.file_exists(folder.path_join("standing.json")): continue
		var one: MeshInstance3D = Standing.new()
		court.add_child(one)
		one.habits = row.get("habits", {})
		if not one.open(folder, people.size() + 7):
			one.queue_free()
			continue
		one.position = Vector3(row.at[0], 0.02, row.at[1])
		one.rotation.y = deg_to_rad(row.turn)
		one.name = "Person_" + str(row.who)
		people.append(one)


# ---------- words ----------

func _words() -> void:
	var s: Dictionary = plan.shed
	var r: Dictionary = plan.rooms
	_label("BUBUEY'S", Vector3(s.front - 0.06, 3.27, r.door.z), -PI / 2, 0.52, Color(0.96, 0.94, 0.88))
	_label("coffee  ·  breakfast  ·  all day", Vector3(s.front - 0.06, 2.92, r.door.z), -PI / 2, 0.13, Color(0.96, 0.94, 0.88))
	var menu = JSON.parse_string(FileAccess.get_file_as_string(DATA.path_join("menu.json")))
	if not menu is Dictionary: return
	# The board behind the counter, in chalk.
	var b: Array = menu.board
	var wide: float = menu.width
	for i in menu.columns.size():
		var column: Dictionary = menu.columns[i]
		var z: float = b[2] - wide / 2 + wide * (i + 0.5) / menu.columns.size()
		_label(column.title, Vector3(b[0], b[1] + 0.3, z), -PI / 2, 0.07, Color(0.98, 0.9, 0.6))
		var lines := PackedStringArray()
		for row in column.rows: lines.append("%s   %s" % [row[0], row[1]])
		_label("\n".join(lines), Vector3(b[0], b[1] - 0.06, z), -PI / 2, 0.042, Color(0.95, 0.95, 0.92))


## Words on a wall that faces court -x when `turn` is -90 degrees.
func _label(text: String, p: Vector3, turn: float, size: float, colour: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = size / 96.0
	label.outline_size = 0
	label.modulate = colour
	label.shaded = true
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.position = p
	label.rotation.y = turn
	court.add_child(label)

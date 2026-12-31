extends Node3D
## What stands and lies beside a country road, as tools/streets/roadside.py wrote it: gravel thrown off the lanes, grass that nobody mows, steel rails
## over a drop, delineators, and loose rock at the foot of a cut bank.
##
##   var side := Roadside.new()
##   add_child(side)
##   side.open({"gravel": scans.picture("gravel_road", "albedo"), "stones": "res://assets/stones/boulders"})
##   side.lay(sheet, func(x, z): return land.height_at(x, z))
##
##   Roadside.along(road, {...})      # an onward/road.gd: every stretch that brings a roadside.json gets one, now and as they come
##
## All of it is drawn in squares of `cell` metres, each kind as one mesh, and none farther than its `reach`. Nothing is drawn by chance: the same
## sheet gives the same blades. Sizes are those of a region's rules and may be told in open(): the defaults are California's.

const Stones := preload("../stones/stones.gd")
const Bits := preload("../display/bits.gd")
const DEFAULTS := {
	"cell": 96.0,
	# A steel beam of two waves on wooden posts with blocks, its top 31 inches over the road, a post every 6 feet 3 inches (the sheet has them),
	# the ends run into the ground over two posts. Standard plans of Caltrans, A77.
	"rail": {"top": 0.79, "deep": 0.31, "wave": 0.083, "post": Vector2(0.15, 0.2), "block": 0.2, "steel": Color("8f9394"), "wood": Color("5d5246"), "reach": 1200.0},
	# A white post 48 inches high with a reflector that faces who comes.
	"posts": {"high": 1.2, "wide": 0.09, "tone": Color("d9d9d2"), "mark": Color("f2efe2"), "reach": 420.0},
	# The gravel: a picture of it, how many metres that covers, and what it is tinted with. Without a picture it is the tone alone.
	"gravel": null,
	# `tone` multiplies the picture, each of red, green and blue by itself and by more than 1 if need be: the mean of a scan of gravel is not that of the gravel here.
	"verge": {"metres": 2.0, "tone": Color(1, 1, 1), "lift": 0.04, "reach": 220.0},
	# Tufts on every square metre of verge, how high the common ones and the few tall ones stand, their tones in even light.
	"grass": {"thick": 2.0, "high": Vector2(0.16, 0.38), "tall": Vector2(0.5, 0.95), "few": 0.05, "blades": 26, "reach": 70.0,
		"tones": [Color("a89a62"), Color("8f8a55"), Color("77793f"), Color("b3a577")]},
	# A folder of scanned stones for stones/stones.gd, and what it is told. None without a folder.
	"stones": "",
	"debris": {"tones": [Color("8a8073"), Color("7a7064"), Color("9c907e")], "reach": 120.0, "cell": 96.0},
}

var profile := {}
var _steel: StandardMaterial3D
var _blades: StandardMaterial3D
var _gravel: ShaderMaterial
var _tuft: ArrayMesh
var _post: ArrayMesh
## How much was laid, for whoever counts: metres of rail and verge, posts, tufts, stones.
var laid := {"rail": 0.0, "verge": 0.0, "posts": 0, "tufts": 0, "stones": 0}
var _bits := Bits.new()
# [x, z, r, g, b, ...] of the sheet, and the verge's materials by tint.
var _tints := PackedFloat32Array()
var _toned := {}


## For a road of onward/road.gd. A stretch's sheet is `roadside.json` in its folder, and its ground is its own.
static func along(road: Node, look := {}) -> void:
	var script: GDScript = load("res://addons/anka_world/streets/roadside.gd")
	var lay_one := func(stretch: Node3D, sheet, later: bool) -> void:
		if not sheet is Dictionary or stretch.has_node("Roadside"): return
		var side: Node3D = script.new()
		side.name = "Roadside"
		stretch.add_child(side)
		side.open(look)
		# Sheets of neighbours overlap as their grounds do, and each ground is drawn only on its own part: what a sheet has beyond that would lie on ground nobody sees.
		if stretch.get("own") is Rect2: side.only = stretch.own
		# Nobody drives through a steel rail. The walls go when the stretch's ground goes.
		var town = stretch.get("town")
		if town and town.get("footing"): town.footing.add_walls(side.walls(sheet))
		# A stretch that comes while somebody drives is laid a little in each frame, among the road's other work (all of it at once in road.fill(), behind a curtain);
		# what is there at the beginning at once.
		later = later and road.get("bits") != null
		# What is called later knows the stretch, the road and the edge by their numbers: a lambda that holds a node which has been freed meanwhile is an error when it is called.
		var stretch_id := stretch.get_instance_id()
		var side_id := side.get_instance_id()
		var road_id := road.get_instance_id()
		# lay() groups pieces by distance while reading the sheet.
		if later:
			var eye = road.get("_eye")
			if eye is Vector3 and eye.is_finite(): side.near = eye - stretch.position
		side.lay(sheet, func(x: float, z: float) -> float:
			var on := instance_from_id(stretch_id) as Node3D
			return on.land.height_at(x, z) if on != null and on.land != null and on.land.heights != null else 0.0, later)
		if later:
			# Nearest to whoever is on the way first, each ring when the ground under it is drawn.
			side.drawn = func(places: PackedVector2Array) -> bool:
				var on := instance_from_id(stretch_id) as Node3D
				if on == null or on.land == null: return false
				if not on.land.has_method("complete") or on.land.complete(): return true
				if places.is_empty() or not on.land.has_method("near_complete"): return false
				for place in places:
					if not on.land.near_complete(Vector3(place.x, 0.0, place.y) + on.position, 24.0): return false
				return true
			road.bits.add(_pump.bind(stretch_id, side_id, road_id))
	# Sheets of stretches that travel: asked for when the stretch begins to arrive, so that its edge can be laid the moment it is seen. By id: the sheet, or true while it is on its way.
	var sheets := {}
	var ask := func(id: String) -> void:
		if sheets.has(id) or not road.has_method("brings") or not road.brings(id, "roadside.json"): return
		sheets[id] = true
		var road_id := road.get_instance_id()
		road.later.ask(road.folder.path_join(id).path_join("roadside.json"), func(bytes: PackedByteArray) -> bool:
			var way := instance_from_id(road_id) as Node
			if way == null: return true
			var sheet = JSON.parse_string(bytes.get_string_from_utf8())
			if not sheet is Dictionary: return false
			var on = way.stretches.get(id)
			# Its stretch is seen already: laid now. Or it is still on its way: kept for it. Or it was given up.
			if on != null and on.visible and on.land != null:
				sheets.erase(id)
				lay_one.call(on, sheet, true)
			elif on != null or (way.get("_coming") is Dictionary and way._coming.get("id", "") == id): sheets[id] = sheet
			else: sheets.erase(id)
			return true)
	var one := func(stretch: Node3D, later := true) -> void:
		var path: String = stretch.folder.path_join("roadside.json")
		if stretch.has_node("Roadside"): return
		if FileAccess.file_exists(path): lay_one.call(stretch, JSON.parse_string(FileAccess.get_file_as_string(path)), later)
		# A stretch that travels piece by piece has its sheet where it came from: onward/road.gd knows whether, and onward/later.gd fetches it.
		elif sheets.get(stretch.id) is Dictionary:
			var sheet: Dictionary = sheets[stretch.id]
			sheets.erase(stretch.id)
			lay_one.call(stretch, sheet, true)
		else: ask.call(stretch.id)
	for stretch in road.stretches.values(): one.call(stretch, false)
	road.came.connect(one)
	if road.has_signal("coming"): road.coming.connect(ask)
	if road.has_signal("cancel_extras"):
		road.cancel_extras.connect(func(id: String) -> void:
			if sheets.get(id) is bool and is_instance_valid(road.later):
				road.later.cancel(road.folder.path_join(id).path_join("roadside.json"))
			sheets.erase(id))
	if road.has_signal("left"): road.left.connect(func(id: String) -> void: sheets.erase(id))


# The queue can outlive any of these nodes. A new bound call for each piece
# avoids a closure holding its own reference after the work is finished.
static func _pump(stretch_id: int, side_id: int, road_id: int) -> void:
	var on := instance_from_id(stretch_id) as Node3D
	var edge := instance_from_id(side_id) as Node3D
	var way := instance_from_id(road_id) as Node
	if on == null or edge == null or way == null or on.land == null or on.land.heights == null or on.is_queued_for_deletion(): return
	if not edge.more(): return
	var next := _pump.bind(stretch_id, side_id, road_id)
	if not edge.waiting: way.bits.add(next)
	elif way.is_inside_tree():
		way.get_tree().process_frame.connect(func() -> void:
			var still := instance_from_id(road_id) as Node
			if still != null: still.bits.add(next), CONNECT_ONE_SHOT)


func open(more := {}) -> void:
	profile = DEFAULTS.duplicate(true)
	for key: String in more:
		if profile.get(key) is Dictionary and more[key] is Dictionary: profile[key].merge(more[key], true)
		else: profile[key] = more[key]
	# Out of a file colours come as "#8f9394" or [r, g, b], and pairs as [a, b].
	for part: Dictionary in [profile.rail, profile.posts, profile.verge, profile.grass, profile.debris]:
		for word: String in part:
			if word in ["steel", "wood", "tone", "mark"]: part[word] = _colour(part[word])
			elif word == "tones": part[word] = part[word].map(_colour)
			elif part[word] is Array and part[word].size() == 2: part[word] = Vector2(part[word][0], part[word][1])
	_steel = StandardMaterial3D.new()
	_steel.vertex_color_use_as_albedo = true
	_steel.vertex_color_is_srgb = true
	_steel.roughness = 0.62
	_steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	_blades = StandardMaterial3D.new()
	_blades.vertex_color_use_as_albedo = true
	_blades.vertex_color_is_srgb = true
	_blades.roughness = 1.0
	_blades.cull_mode = BaseMaterial3D.CULL_DISABLED
	_gravel = ShaderMaterial.new()
	_gravel.shader = preload("roadside.gdshader")
	_gravel.set_shader_parameter("tone", Vector3(profile.verge.tone.r, profile.verge.tone.g, profile.verge.tone.b))
	_gravel.set_shader_parameter("metres", profile.verge.metres)
	_gravel.set_shader_parameter("grain", _grain())
	if profile.gravel is Texture2D:
		_gravel.set_shader_parameter("gravel", profile.gravel)
		_gravel.set_shader_parameter("pictured", true)
	_tuft = _grown(int(profile.grass.blades))
	_post = _marker()


## Set before lay() and walls(): only what begins in this rectangle is laid, for a sheet that reaches over a neighbour's ground, where the neighbour lays its own. None: all of it.
var only := Rect2()


func _mine(x: float, z: float) -> bool: return not only.has_area() or only.has_point(Vector2(x, z))


## Set before lay(..., true), for a sheet that comes while somebody is on the way: what is nearest to `near` is laid first and stands before anything farther is begun,
## in rings: the first ends `rings[0]` metres beyond the sheet's nearest point, each next one as much farther as `rings` says, and on in steps of its last number.
## So the first metres are there at once, and never more than one ring's corners are held in memory before they are shown (a whole stretch's are some 30 MB).
## `drawn` is asked for each ring with some of the places it stands on, x and z in the sheet's metres (none: whether all the ground is there), and the ring
## waits while it says no: more() then does nothing, and `waiting` is true. Heights are known before ground is drawn, and an edge would hang in the air.
var near := Vector3.INF
var rings := [300.0]
var drawn := Callable()
var waiting := false


## With `later` nothing is laid yet: call more() in every frame until it says false, and a long road's edge holds no frame up (some 300 ms at once for 6 km).
func lay(sheet: Dictionary, ground: Callable, later := false) -> bool:
	if sheet.get("version") != 1.0:
		push_error("No roadside of version 1")
		return false
	if profile.is_empty(): open()
	_tints = PackedFloat32Array(sheet.get("tints", {}).get("at", []))
	var rails: Array = sheet.get("rails", [])
	var edges: Array = sheet.get("edges", [])
	# Pieces of an edge: [points, first, last].
	var slices := []
	for edge: Dictionary in edges:
		var flat: Array = edge.points
		var n := flat.size() / 4
		if n < 2: continue
		for first in range(0, n - 1, 40): slices.append([flat, first, mini(first + 40, n - 1)])
	if not later or not near.is_finite():
		_ring(rails, slices, ground)
	else:
		# How far each piece is: its first point tells in which ring it is, its farthest how much ground it needs.
		var here := Vector2(near.x, near.z)
		var least := INF
		var rail_far := []
		for rail: Dictionary in rails:
			var span := _span(rail.points, 3, 0, rail.points.size() / 3 - 1, here)
			rail_far.append(span)
			least = minf(least, span.x)
		var slice_far := []
		for slice: Array in slices:
			var span := _span(slice[0], 4, slice[1], slice[2], here)
			slice_far.append(span)
			least = minf(least, span.x)
		var most := 0.0
		for span: Vector2 in rail_far + slice_far: most = maxf(most, span.x)
		# Where each ring ends: the first ones as `rings` says, then on in steps of the last.
		var ends := []
		var end := least
		while is_finite(least) and (ends.is_empty() or end < most):
			end += rings[mini(ends.size(), rings.size() - 1)]
			ends.append(end)
		var from := -INF
		for k in ends.size():
			var to: float = ends[k]
			var some_rails := []
			var some_slices := []
			# Where this ring stands: some of its points, a few tens of metres apart.
			var places := PackedVector2Array()
			for i in rails.size():
				if rail_far[i].x <= from or rail_far[i].x > to: continue
				some_rails.append(rails[i])
				var flat: Array = rails[i].points
				for j in range(0, flat.size() / 3, 16): places.append(Vector2(flat[j * 3], flat[j * 3 + 2]))
				places.append(Vector2(flat[-3], flat[-1]))
			for i in slices.size():
				if slice_far[i].x <= from or slice_far[i].x > to: continue
				some_slices.append(slices[i])
				for j: int in [slices[i][1], (slices[i][1] + slices[i][2]) / 2, slices[i][2]]: places.append(Vector2(slices[i][0][j * 4], slices[i][0][j * 4 + 2]))
			from = to
			if some_rails.is_empty() and some_slices.is_empty(): continue
			_bits.add(_gate.bind(places))
			_bits.add(_ring.bind(some_rails, some_slices, ground))
		_bits.add(_gate.bind(PackedVector2Array()))
	_bits.add(_markers.bind(sheet.get("posts", []), ground))
	var rows: Array = sheet.get("stones", []).filter(func(row: Array) -> bool: return _mine(row[0], row[1]))
	if rows.size() and profile.stones != "":
		_bits.add(func() -> void:
			var stones := Stones.new()
			add_child(stones)
			if stones.open(profile.stones):
				stones.lay(rows, ground, profile.debris)
				laid.stones += stones.laid.size())
	if not later: _bits.all()
	return true


# Metres from `here` to the first of points `first` to `last` (each `step` numbers, x and z its first and third), and to the farthest of them.
static func _span(flat: Array, step: int, first: int, last: int, here: Vector2) -> Vector2:
	var far := 0.0
	for i in range(first, last + 1): far = maxf(far, here.distance_to(Vector2(flat[i * step], flat[i * step + 2])))
	return Vector2(here.distance_to(Vector2(flat[first * step], flat[first * step + 2])), far)


# Stands before a ring's work and lets it through when its ground is there.
func _gate(places: PackedVector2Array) -> void:
	if not drawn.is_valid() or drawn.call(places): return
	waiting = true
	_bits.add(_gate.bind(places))


# Rails and pieces of edges, gathered into their squares and then shown: one ring is whole before the next begins.
func _ring(rails: Array, slices: Array, ground: Callable) -> void:
	_rails(rails, ground)
	_verges(slices, ground)


## Some of what lay(..., true) left to do, at least one piece. Whether there is more.
func more(ms := 0.0) -> bool:
	waiting = false
	return _bits.more(ms)


func more_left() -> bool:
	return not _bits.empty()


func _exit_tree() -> void: _bits.drop()


static func _colour(told: Variant) -> Color:
	if told is Color: return told
	if told is Array: return Color(told[0], told[1], told[2])
	return Color(str(told))


static func _dice(x: float, z: float, k := 0) -> float:
	var v := sin(x * 12.9898 + z * 78.233 + k * 37.719) * 43758.5453
	return v - floorf(v)


func _cell(x: float, z: float, size: float) -> Vector2i: return Vector2i(floori(x / size), floori(z / size))


# One mesh for each square out of what was gathered for it: {cell: [vertices, normals, colours, (uvs)]}.
func _show(parts: Dictionary, material: Material, reach: float, shade: bool, size: float) -> void:
	for key: Vector2i in parts:
		var part: Array = parts[key]
		if part[0].is_empty(): continue
		var middle := Vector3((key.x + 0.5) * size, 0.0, (key.y + 0.5) * size)
		var low := INF
		for v: Vector3 in part[0]: low = minf(low, v.y)
		middle.y = low
		# Corners that several triangles share are kept once: a quarter of the memory.
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		var at := PackedVector3Array()
		var up := PackedVector3Array()
		var tone := PackedColorArray()
		var uv := PackedVector2Array()
		var order := PackedInt32Array()
		var known := {}
		for i in part[0].size():
			var corner := [part[0][i], part[1][i], part[2][i]]
			if not known.has(corner):
				known[corner] = at.size()
				at.append(part[0][i] - middle)
				up.append(part[1][i])
				tone.append(part[2][i])
				if part.size() > 3: uv.append(part[3][i])
			order.append(known[corner])
		data[Mesh.ARRAY_VERTEX] = at
		data[Mesh.ARRAY_NORMAL] = up
		data[Mesh.ARRAY_COLOR] = tone
		if part.size() > 3: data[Mesh.ARRAY_TEX_UV] = uv
		data[Mesh.ARRAY_INDEX] = order
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = material
		node.position = middle
		node.visibility_range_end = reach
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


static func _quad(part: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: Color) -> void:
	# Seen from where it faces the corners run against the clock, and the triangles with it, as the engine wants them.
	var up := (b - a).cross(d - a).normalized()
	part[0].append_array([a, c, b, a, d, c])
	for k in 6:
		part[1].append(up)
		part[2].append(tone)


# A box between two corners of a frame: `along`, `out` and up, from the foot's middle.
static func _box(part: Array, foot: Vector3, along: Vector3, out: Vector3, half: Vector2, low: float, high: float, tone: Color) -> void:
	var a := along * half.x * (-1.0 if along.cross(Vector3.UP).dot(out) < 0.0 else 1.0)
	var o := out * half.y
	var l := foot + Vector3.UP * low
	var h := foot + Vector3.UP * high
	_quad(part, l - a + o, l + a + o, h + a + o, h - a + o, tone)
	_quad(part, l + a - o, l - a - o, h - a - o, h + a - o, tone)
	_quad(part, l + a + o, l + a - o, h + a - o, h + a + o, tone)
	_quad(part, l - a - o, l - a + o, h - a + o, h - a - o, tone)
	_quad(part, h - a + o, h + a + o, h + a - o, h - a - o, tone)


## The rails as walls for streets/footing.gd, `add_walls`: rows of x, z, x, z, the height of the beam's top and of the road less a hand, one for each span between two posts.
## The first and last spans taper into the ground unless a rail continues into the next sheet.
## An optional entry_dir or exit_dir gives the common tangent [x,z] in the direction of the points.
func walls(sheet: Dictionary) -> Array:
	if profile.is_empty(): open()
	var out := []
	for rail: Dictionary in sheet.get("rails", []):
		var flat: Array = rail.points
		if flat.size() >= 3 and not _mine(flat[0], flat[2]): continue
		for i in range(0 if rail.has("entry_dir") else 1, flat.size() / 3 - (1 if rail.has("exit_dir") else 2)):
			var a := Vector3(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2])
			var b := Vector3(flat[i * 3 + 3], flat[i * 3 + 4], flat[i * 3 + 5])
			out.append([a.x, a.z, b.x, b.z, maxf(a.y, b.y) + profile.rail.top, minf(a.y, b.y) - 0.1])
	return out


func _rails(rails: Array, ground: Callable) -> void:
	var p: Dictionary = profile.rail
	var size: float = profile.cell * 2.0
	var parts := {}
	# The beam from its lower rim to its upper: how far towards the road, and how high over its middle.
	var d: float = p.deep * 0.5
	var wave := [Vector2(0.0, -d), Vector2(p.wave, -d * 0.72), Vector2(p.wave, -d * 0.4), Vector2(0.0, -d * 0.1), Vector2(0.0, d * 0.1), Vector2(p.wave, d * 0.4), Vector2(p.wave, d * 0.72), Vector2(0.0, d)]
	for rail: Dictionary in rails: _bits.add(_rail.bind(rail, ground, parts, wave))
	_bits.add(func() -> void:
		for key: Vector2i in parts: _bits.add(_show.bind({key: parts[key]}, _steel, p.reach, true, size)))


func _rail(rail: Dictionary, ground: Callable, parts: Dictionary, wave: Array) -> void:
	var p: Dictionary = profile.rail
	var size: float = profile.cell * 2.0
	var d: float = p.deep * 0.5
	var flat: Array = rail.points
	var n := flat.size() / 3
	if n < 3 or not _mine(flat[0], flat[2]): return
	var at: Array[Vector3] = []
	for i in n: at.append(Vector3(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2]))
	var start := -2 if rail.has("entry_dir") else 0
	var finish := n + 1 if rail.has("exit_dir") else n - 1
	for i in n:
		var way := (at[mini(i + 1, n - 1)] - at[maxi(i - 1, 0)])
		if i == 0 and start < 0: way = Vector3(rail.entry_dir[0],0,rail.entry_dir[1])
		way.y = 0.0
		way = way.normalized()
		# The road is to the left of the way the points run.
		var face := Vector3(way.z, 0.0, -way.x)
		var key := _cell(at[i].x, at[i].z, size)
		if not parts.has(key): parts[key] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
		var part: Array = parts[key]
		# How high the beam's middle is here: down to the ground at both ends.
		var foot := Vector3(at[i].x, minf(ground.call(at[i].x, at[i].z), at[i].y), at[i].z)
		var end := mini(i - start, finish - i)
		var high: float = (p.top - d) * minf(end / 2.0, 1.0) + d * 0.3
		# At a cut only the following section owns the post.
		if end > 0 and i < n - 1:
			_box(part, foot, way, face, p.post * 0.5, -0.1, at[i].y - foot.y + high + d * 0.6, p.wood)
			_box(part, foot + face * (p.post.y * 0.5 + p.block * 0.5), way, face, Vector2(p.post.x, p.block) * 0.5, at[i].y - foot.y + high - d, at[i].y - foot.y + high + d, p.wood)
		if i == n - 1: continue
		var next := at[i + 1]
		var way2 := (at[mini(i + 2, n - 1)] - at[i])
		if i == n-2 and finish >= n: way2 = Vector3(rail.exit_dir[0],0,rail.exit_dir[1])
		way2.y = 0.0
		way2 = way2.normalized()
		var face2 := Vector3(way2.z, 0.0, -way2.x)
		var end2 := mini(i + 1 - start, finish - 1 - i)
		var high2: float = (p.top - d) * minf(end2 / 2.0, 1.0) + d * 0.3
		var out: float = p.post.y * 0.5 + p.block
		for k in wave.size() - 1:
			var a: Vector3 = at[i] + face * (out + wave[k].x) + Vector3.UP * (high + wave[k].y)
			var b: Vector3 = next + face2 * (out + wave[k].x) + Vector3.UP * (high2 + wave[k].y)
			var c: Vector3 = next + face2 * (out + wave[k + 1].x) + Vector3.UP * (high2 + wave[k + 1].y)
			var e: Vector3 = at[i] + face * (out + wave[k + 1].x) + Vector3.UP * (high + wave[k + 1].y)
			# A sheet, seen from the road and from behind: its material hides neither side.
			_quad(part, a, e, c, b, p.steel)
		laid.rail += at[i].distance_to(next)


func _verges(slices: Array, ground: Callable) -> void:
	var v: Dictionary = profile.verge
	var size: float = profile.cell
	var broad: float = size * 2.0
	var strips := {}
	var tufts := {}
	for slice: Array in slices: _bits.add(_verge.bind(slice[0], slice[1], slice[2], ground, strips, tufts))
	_bits.add(func() -> void:
		for key: Vector2i in strips: _bits.add(_show.bind({key: strips[key]}, _gravel_at(key, broad), v.reach, false, broad))
		for key: Vector2i in tufts: _bits.add(_tufts.bind(key, tufts[key])))


# The verge's material for a square: the place's own tone times what the sheet has for there ("tints" of tools/streets/verge_tone.py, the photograph's
# colour place by place), those within a square's breadth of its middle weighed by how near they are, or else the nearest. The same shader and
# pictures with other numbers: no new program, and no draw more.
func _gravel_at(key: Vector2i, size: float) -> ShaderMaterial:
	if _tints.size() < 5: return _gravel
	var middle := Vector2((key.x + 0.5) * size, (key.y + 0.5) * size)
	var sum := Vector3.ZERO
	var weight := 0.0
	var nearest := Vector3.ONE
	var least := INF
	for i in _tints.size() / 5:
		var far := middle.distance_to(Vector2(_tints[i * 5], _tints[i * 5 + 1]))
		var tint := Vector3(_tints[i * 5 + 2], _tints[i * 5 + 3], _tints[i * 5 + 4])
		if far < least:
			least = far
			nearest = tint
		if far < size:
			sum += tint * (1.0 - far / size)
			weight += 1.0 - far / size
	var tint := (sum / weight if weight > 0.0 else nearest).snappedf(0.02)
	if not _toned.has(tint):
		var one: ShaderMaterial = _gravel.duplicate()
		var tone: Color = profile.verge.tone
		one.set_shader_parameter("tone", Vector3(tone.r, tone.g, tone.b) * tint)
		_toned[tint] = one
	return _toned[tint]


# Points `first` to `last` of one edge: their gravel and grass into the squares where they lie.
func _verge(flat: Array, first: int, last: int, ground: Callable, strips: Dictionary, tufts: Dictionary) -> void:
	var v: Dictionary = profile.verge
	var g: Dictionary = profile.grass
	var size: float = profile.cell
	var broad: float = size * 2.0
	var n := flat.size() / 4
	var rows := []
	for i in range(first, last + 1):
		var here := Vector3(flat[i * 4], flat[i * 4 + 1], flat[i * 4 + 2])
		var j := mini(i + 1, n - 1)
		var h := maxi(i - 1, 0)
		var way := Vector3(flat[j * 4] - flat[h * 4], 0.0, flat[j * 4 + 2] - flat[h * 4 + 2]).normalized()
		# Beyond the asphalt is to the right of the way the points run.
		var out := Vector3(-way.z, 0.0, way.x)
		# It thins out towards its ends, where a side road or a bridge begins.
		var wide: float = flat[i * 4 + 3] * minf(minf(i, n - 1 - i) / 2.0 + 0.3, 1.0)
		var mid: Vector3 = here + out * wide * 0.45
		var rim: Vector3 = here + out * wide
		mid.y = ground.call(mid.x, mid.z) + v.lift
		rim.y = ground.call(rim.x, rim.z) + v.lift
		# From just inside the asphalt's rim, on the ground there or on the road, whichever is higher: gravel lies against the edge.
		var inner: Vector3 = here - out * 0.06
		inner.y = maxf(ground.call(inner.x, inner.z) + v.lift, here.y - 0.01)
		rows.append([inner, mid, rim, out, wide])
		# Grass: little at the asphalt, more farther out, and some beyond the gravel.
		var count: float = g.thick * wide * here.distance_to(Vector3(flat[j * 4], flat[j * 4 + 1], flat[j * 4 + 2]))
		# The last point of a piece is the first of the next, and the last of all has no way on.
		for k in (floori(count) + (1 if _dice(here.x, here.z, 90) < count - floorf(count) else 0)) if i < last and _mine(here.x, here.z) else 0:
			var far: float = sqrt(_dice(here.x, here.z, k * 7 + 1)) * (wide + 0.5) + 0.15
			var spot: Vector3 = here + out * far + way * _dice(here.x, here.z, k * 7 + 2) * 2.0
			spot.y = ground.call(spot.x, spot.z)
			var tall: bool = _dice(here.x, here.z, k * 7 + 3) < g.few
			var span: Vector2 = g.tall if tall else g.high
			var high: float = lerpf(span.x, span.y, _dice(here.x, here.z, k * 7 + 4))
			var key := _cell(spot.x, spot.z, size)
			if not tufts.has(key): tufts[key] = []
			var tone: Color = g.tones[int(_dice(here.x, here.z, k * 7 + 5) * g.tones.size()) % g.tones.size()]
			tufts[key].append([Transform3D(Basis(Vector3.UP, _dice(here.x, here.z, k * 7 + 6) * TAU).scaled(Vector3(high * (0.55 if tall else 0.9), high, high * (0.55 if tall else 0.9))), spot), tone])
	for i in range(first, last):
		var a: Array = rows[i - first]
		var b: Array = rows[i + 1 - first]
		if not _mine(flat[i * 4], flat[i * 4 + 2]): continue
		var key := _cell(a[0].x, a[0].z, broad)
		if not strips.has(key): strips[key] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
		var part: Array = strips[key]
		for q in [[a[0], b[0], b[1], a[1], 1.0, 1.0, 0.8, 0.8], [a[1], b[1], b[2], a[2], 0.8, 0.8, 0.0, 0.0]]:
			var corners := [q[0], q[1], q[2], q[0], q[2], q[3]]
			var cover := [q[4], q[5], q[6], q[4], q[6], q[7]]
			for c in 6:
				part[0].append(corners[c])
				part[1].append(Vector3.UP)
				part[2].append(Color(1, 1, 1, cover[c]))
				part[3].append(Vector2(corners[c].x, corners[c].z))
		laid.verge += a[0].distance_to(b[0])


func _tufts(key: Vector2i, list: Array) -> void:
	var g: Dictionary = profile.grass
	var size: float = profile.cell
	var middle := Vector3((key.x + 0.5) * size, list[0][0].origin.y, (key.y + 0.5) * size)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = _tuft
	many.instance_count = list.size()
	for i in list.size():
		var put: Transform3D = list[i][0]
		put.origin -= middle
		many.set_instance_transform(i, put)
		many.set_instance_color(i, list[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _blades
	node.position = middle
	node.visibility_range_end = g.reach + size * 0.71
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	laid.tufts += list.size()


func _markers(posts: Array, ground: Callable) -> void:
	var size: float = profile.cell * 4.0
	var cells := {}
	for i in posts.size() / 4:
		var at := Vector3(posts[i * 4], 0.0, posts[i * 4 + 2])
		if not _mine(at.x, at.z): continue
		at.y = minf(ground.call(at.x, at.z), posts[i * 4 + 1])
		var key := _cell(at.x, at.z, size)
		if not cells.has(key): cells[key] = []
		cells[key].append(Transform3D(Basis(Vector3.UP, posts[i * 4 + 3]), at))
	for key: Vector2i in cells:
		var list: Array = cells[key]
		var middle := Vector3((key.x + 0.5) * size, list[0].origin.y, (key.y + 0.5) * size)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _post
		many.instance_count = list.size()
		for i in list.size():
			var put: Transform3D = list[i]
			put.origin -= middle
			many.set_instance_transform(i, put)
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = _steel
		node.position = middle
		node.visibility_range_end = profile.posts.reach + size * 0.71
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		laid.posts += list.size()


# A flat post that looks along +Z, with its reflector near the top.
func _marker() -> ArrayMesh:
	var p: Dictionary = profile.posts
	var part := [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	_box(part, Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, Vector2(p.wide * 0.5, 0.006), -0.05, p.high, p.tone)
	var w: float = p.wide * 0.42
	var z := 0.009
	_quad(part, Vector3(-w, p.high - 0.2, z), Vector3(w, p.high - 0.2, z), Vector3(w, p.high - 0.04, z), Vector3(-w, p.high - 0.04, z), p.mark)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = part[0]
	data[Mesh.ARRAY_NORMAL] = part[1]
	data[Mesh.ARRAY_COLOR] = part[2]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh


# A tuft one metre high: blades that bend outwards, dark at the foot.
static func _grown(blades: int) -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var at := PackedVector3Array()
	var up := PackedVector3Array()
	var tone := PackedColorArray()
	for b in blades:
		var turn := dice.randf() * TAU
		var lean := Vector3(cos(turn), 0.0, sin(turn))
		var side := Vector3(-lean.z, 0.0, lean.x) * dice.randf_range(0.022, 0.045)
		var foot := lean * dice.randf_range(0.0, 0.35)
		var high := dice.randf_range(0.5, 1.0)
		var bend := dice.randf_range(0.15, 0.7)
		var knee := foot + lean * bend * 0.3 + Vector3.UP * high * 0.55
		var tip := foot + lean * bend + Vector3.UP * high
		at.append_array([foot - side, foot + side, knee + side * 0.7, foot - side, knee + side * 0.7, knee - side * 0.7, knee - side * 0.7, knee + side * 0.7, tip])
		for shade in [0.55, 0.55, 0.9, 0.55, 0.9, 0.9, 0.9, 0.9, 1.0]: tone.append(Color(shade, shade, shade))
		# Lit like the ground it stands on: blades have no side that could be dark.
		for k in 9: up.append((Vector3.UP + lean * 0.25).normalized())
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = at
	data[Mesh.ARRAY_NORMAL] = up
	data[Mesh.ARRAY_COLOR] = tone
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh


# Grey grains that repeat, by which the gravel thins out towards the grass.
static func _grain() -> ImageTexture:
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var image := Image.create(128, 128, true, Image.FORMAT_L8)
	for y in 128:
		for x in 128: image.set_pixel(x, y, Color(dice.randf(), 0, 0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

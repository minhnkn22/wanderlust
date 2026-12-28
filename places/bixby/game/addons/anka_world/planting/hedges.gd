extends Node3D
## Hedges and clipped bushes as long, as broad and as high as somebody measured them: tools/houses/bounds.py reads them out of a laser survey.
##
## A body with the leaves of a hedge that tools/planting has grown (`form` hedge), and twigs that break its faces near by. A short one is round like a bush.
##
##   var hedges := Hedges.new()
##   add_child(hedges)
##   hedges.open("res://assets/plants", {"near": 40.0})
##   hedges.plant("fig", line, wide, high, tone)    # Vector3 along its middle on the ground, metres each, and a colour in even light or Color.TRANSPARENT for its own
##   hedges.update(camera.position)                 # every frame
##
## A town has more of them than anybody sees at once. Those are only noted, and stand as long as the eye is near:
##
##   hedges.note("fig", line, wide, high, tone)     # as plant()
##   hedges.follow(camera.position)                 # every frame instead of update(). One hedge a frame at most is made. fill(eye) makes all that is near at once
##
## It touches the ground at the points of the line. Whoever walks into it asks somebody else: it has no body for physics.

const Grove := preload("grove.gd")
const LEAF := preload("leaf.gdshader")
const DEFAULTS := {
	# Metres to which twigs stand out, to which its shade falls, and to which it is drawn at all.
	"near": 40.0, "shade": 70.0, "far": 1200.0, "band": 8.0, "breeze": 0.06,
	# Twigs on a square metre, and the longest piece that is hidden or shown at once.
	"twigs": 13.0, "piece": 9.0,
}
const DEEP := 0.86           # the dark body near by, as a share of the whole
const FACE := Rect2(0.02, 0.02, 0.96, 0.46)          # where the page of a hedge has leaf over leaf, a metre by half a metre. Its small copies bring in what lies beyond its edge, which drew pale lines from pane to pane
const LEAVE := 1.25          # a noted hedge goes when the eye is so many times `far` away
const FOOT := 0.3            # metres that it goes on below the ground, for slopes

var profile := {}
var book := {}
var _folder := ""
var _materials: Array[ShaderMaterial] = []
var _means := {}
var _panes := 0
var _twigs := 0
var _hedges := 0
var _metres := 0.0
# What note() was told: {"row": [kind, line, wide, high, tone], "box": Rect2 on the ground, "nodes": [], "looks": []}
var _noted: Array[Dictionary] = []
var _standing := {}
var _looked := Vector3.INF
var _queue := PackedInt32Array()
# The noted one that is growing, a little in each frame: what _begin() gave, and `index`.
var _growing := {}
# The part of the picture that the kind at hand has.
var _page := Rect2(0, 0, 1, 1)


func open(folder: String, more := {}) -> bool:
	clear()
	profile = DEFAULTS.merged(more, true)
	_folder = folder
	var read = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("planting.json")))
	if not read is Dictionary or read.get("version") != 1.0:
		push_error("No plants of version 1 in " + folder)
		return false
	book = read
	return true


func clear() -> void:
	for child in get_children(): child.free()
	_materials = []
	_noted = []
	_standing = {}
	_looked = Vector3.INF
	_queue = PackedInt32Array()
	_growing = {}
	_panes = 0
	_twigs = 0
	_hedges = 0
	_metres = 0.0


func update(eye: Vector3) -> void:
	var seen := Grove.in_world(self, eye)
	for mat in _materials: mat.set_shader_parameter("eye", seen)


## Told now and grown when the eye comes near. Says whether plant() would take it.
func note(kind: String, line: PackedVector3Array, wide: PackedFloat32Array, high: PackedFloat32Array, tone := Color.TRANSPARENT) -> bool:
	if not book.get("plants", {}).has(kind) or book.plants[kind].form != "hedge" or line.size() < 2 or wide.size() != line.size() or high.size() != line.size():
		push_error("No hedge " + kind)
		return false
	var box := Rect2(line[0].x, line[0].z, 0, 0)
	for p in line: box = box.expand(Vector2(p.x, p.z))
	_noted.append({"row": [kind, line, wide, high, tone], "box": box, "nodes": [], "looks": []})
	_looked = Vector3.INF
	return true


## Every frame, for those that were noted. One long hedge at once took a tenth of a second in a browser, so each call makes a third of a piece of one, time-budgeted on leaves. Returns whether it made anything.
func follow(eye: Vector3) -> bool:
	return _follow(eye, 3000)


func _follow(eye: Vector3, budget_usec: int) -> bool:
	update(eye)
	if eye.distance_to(_looked) > 4.0:
		_looked = eye
		var wanted := []
		for i in _noted.size():
			var away := _away(_noted[i].box, eye)
			if _standing.has(i):
				if away > profile.far * LEAVE: _fell(i)
			elif away < profile.far: wanted.append([away, i])
		wanted.sort_custom(func(a, b): return a[0] > b[0])
		_queue = PackedInt32Array(wanted.map(func(w): return w[1]))
	if _growing.is_empty():
		if _queue.is_empty(): return false
		var next := _queue[-1]
		_queue.resize(_queue.size() - 1)
		var looks := _materials.size()
		_growing = _begin.callv(_noted[next].row)
		if _growing.is_empty(): return true
		_growing.index = next
		_noted[next].looks = _materials.slice(looks)
		for mat: ShaderMaterial in _noted[next].looks:
			mat.set_shader_parameter("eye", Grove.in_world(self, eye))
			mat.set_shader_parameter("daylight", _day)
		_standing[next] = true
	var children := get_child_count()
	var more := _piece(_growing, budget_usec)
	_noted[_growing.index].nodes.append_array(get_children().slice(children))
	if not more: _growing = {}
	return true


## All that is near, at once: for a first picture, behind a curtain.
func fill(eye: Vector3) -> void:
	_looked = Vector3.INF
	while _follow(eye, 0): pass


## As for grove.gd: the shaders are made behind a curtain and not when the first hedge comes near.
func rehearse(at: Vector3) -> void:
	if _noted.is_empty() or not is_inside_tree(): return
	var children := get_child_count()
	var looks := _materials.size()
	var had := [_hedges, _metres, _panes, _twigs]
	plant(_noted[0].row[0], PackedVector3Array([at, at + Vector3(1, 0, 0)]), PackedFloat32Array([0.5, 0.5]), PackedFloat32Array([0.5, 0.5]))
	_hedges = had[0]
	_metres = had[1]
	_panes = had[2]
	_twigs = had[3]
	var stood := get_children().slice(children)
	var worn := _materials.slice(looks)
	for node: MeshInstance3D in stood:
		node.custom_aabb = AABB(-Vector3.ONE * 5e4, Vector3.ONE * 1e5)
		node.scale = Vector3.ONE * 1e-4
	for i in 3:
		if is_inside_tree(): await get_tree().process_frame
	# Cleared in the meantime, it has gone with the others.
	if stood.is_empty() or not is_instance_valid(stood[0]): return
	for node: Node in stood: node.queue_free()
	for mat in worn: _materials.erase(mat)


func _away(box: Rect2, eye: Vector3) -> float:
	var at := Vector2(eye.x, eye.z)
	return at.distance_to(at.clamp(box.position, box.end))


func _fell(i: int) -> void:
	if _growing.get("index", -1) == i: _growing = {}
	var one: Dictionary = _noted[i]
	for node: Node in one.nodes: node.free()
	for mat in one.looks: _materials.erase(mat)
	one.nodes = []
	one.looks = []
	_standing.erase(i)
	_hedges -= 1


var _day := Vector3.ZERO


## As for grove.gd: some of the light on level ground comes through the leaves.
func light(day: Vector3) -> void:
	_day = day
	for mat in _materials: mat.set_shader_parameter("daylight", day)


func materials() -> Array[ShaderMaterial]: return _materials


func counts() -> Dictionary: return {"hedges": _hedges, "metres": _metres, "panes": _panes, "twigs": _twigs}


func plant(kind: String, line: PackedVector3Array, wide: PackedFloat32Array, high: PackedFloat32Array, tone := Color.TRANSPARENT) -> bool:
	if not book.get("plants", {}).has(kind) or book.plants[kind].form != "hedge":
		push_error("No hedge " + kind)
		return false
	if line.size() < 2 or wide.size() != line.size() or high.size() != line.size():
		push_error("A hedge needs two places at least, and its breadth and height at each")
		return false
	var work := _begin(kind, line, wide, high, tone)
	if work.is_empty(): return false
	while _piece(work): pass
	return true


# All of a hedge but its meshes. Nothing without the picture of its leaves.
func _begin(kind: String, line: PackedVector3Array, wide: PackedFloat32Array, high: PackedFloat32Array, tone := Color.TRANSPARENT) -> Dictionary:
	var row: Dictionary = book.plants[kind]
	var leaf := Grove.picture(_folder.path_join(row.leaf))
	if not leaf: return {}
	if row.has("mean"): _means[kind] = Vector3(row.mean[0], row.mean[1], row.mean[2]).max(Vector3.ONE * 0.004)
	var tint := _tint(kind, leaf, tone)
	var work := {"rings": _rings(line, wide, high), "from": 0, "step": 0, "twig": row.get("twig", 0.32), "page": Rect2(row.cell[0], row.cell[1], row.cell[2], row.cell[2]) if row.has("cell") else Rect2(0, 0, 1, 1),
		"near": _material(leaf, tint, 0.0, profile.near), "full": _material(leaf, tint, profile.near, 1e7), "shade": _material(leaf, tint, 0.0, 1e7), "dice": RandomNumberGenerator.new()}
	work.dice.seed = hash(Vector2i(roundi(line[0].x * 10.0), roundi(line[0].z * 10.0)))
	_hedges += 1
	_metres += work.rings.long
	return work


# The next third of the next piece of it: its dark inside, which throws the shadow, its twigs, its skin from afar. Whether there is more.
func _piece(work: Dictionary, budget_usec := 0) -> bool:
	var rings: Dictionary = work.rings
	var many: int = rings.at.size()
	var per := maxi(1, roundi(profile.piece / 0.5))
	var a: int = work.from
	var b := mini(a + per, many - 1)
	# No crumb at the end.
	if many - 1 - b < per / 3: b = many - 1
	_page = work.page
	var middle: Vector3 = (rings.at[a] + rings.at[b]) * 0.5
	match work.step:
		0:
			_show(_body(rings, a, b, 0.97, middle), work.full, middle, profile.far)
			work.step = 1
		1:
			var core := _body(rings, a, b, DEEP, middle)
			_show(core, work.near, middle, profile.near + profile.piece)
			_show(core, work.shade, middle, profile.shade).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			work.step = 2
		2:
			var mesh := _leaves_step(work, rings, a, b, work.twig, middle, work.dice, budget_usec)
			if mesh == null:
				return true
			_show(mesh, work.near, middle, profile.near + profile.piece)
			work.from = b
			work.step = 0
	return work.step > 0 or b < many - 1


func _show(mesh: ArrayMesh, look: ShaderMaterial, at: Vector3, far: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = look
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = far
	add_child(node)
	return node


func _material(leaf: Texture2D, tint: Vector3, from: float, to: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = LEAF
	mat.set_shader_parameter("map", leaf)
	mat.set_shader_parameter("span", Vector2(from, to))
	mat.set_shader_parameter("band", profile.band)
	mat.set_shader_parameter("breeze", profile.breeze)
	mat.set_shader_parameter("whole", Vector4(tint.x, tint.y, tint.z, 1.0))
	_materials.append(mat)
	return mat


# A photograph has the gaps between the leaves as well, so some of the scan's own green stays.
func _tint(kind: String, leaf: ImageTexture, tone: Color) -> Vector3:
	if tone.a <= 0.0: return Vector3.ONE
	if not _means.has(kind):
		var image := leaf.get_image()
		image.clear_mipmaps()
		if image.is_compressed(): image.decompress()
		var sum := Vector3.ZERO
		var n := 0.0
		for x in range(4, image.get_width() - 4, 23):
			for y in range(4, image.get_height() / 2 - 4, 23):
				var c := image.get_pixel(x, y).srgb_to_linear()
				sum += Vector3(c.r, c.g, c.b)
				n += 1.0
		_means[kind] = (sum / n).max(Vector3.ONE * 0.004)
	var c := tone.srgb_to_linear()
	return Vector3.ONE.lerp(Vector3(c.r, c.g, c.b) / _means[kind], 0.65).clamp(Vector3.ONE * 0.4, Vector3.ONE * 1.8)


# Every half metre: where, which way, half its breadth, its height, how far round the end takes it in.
func _rings(line: PackedVector3Array, wide: PackedFloat32Array, high: PackedFloat32Array) -> Dictionary:
	var along := PackedFloat32Array([0.0])
	for i in range(1, line.size()): along.append(along[i - 1] + maxf(line[i].distance_to(line[i - 1]), 1e-4))
	var long := along[-1]
	var n := maxi(2, roundi(long / 0.5))
	var out := {"at": [], "way": [], "half": [], "high": [], "end": [], "long": long, "round": clampf(1.0 - (long - 1.6) / 2.6, 0.0, 1.0)}
	# Panes from foot to foot, each about as high as the picture of leaves, or a high hedge would have long ones.
	var around := 0.0
	for i in line.size(): around = maxf(around, 2.0 * high[i] + wide[i])
	out["around"] = clampi(2 * roundi(around / 1.1), 8, 48)
	var k := 0
	for i in n + 1:
		var s := long * i / n
		while k < along.size() - 2 and along[k + 1] < s: k += 1
		var t := clampf((s - along[k]) / (along[k + 1] - along[k]), 0.0, 1.0)
		out.at.append(line[k].lerp(line[k + 1], t))
		out.half.append(maxf(lerpf(wide[k], wide[k + 1], t) * 0.5, 0.12))
		out.high.append(maxf(lerpf(high[k], high[k + 1], t), 0.2))
		# Clipped ends are square with a soft edge. A bush is round.
		var left := minf(s, long - s)
		var soft: float = lerpf(0.35, long * 0.5, out.round)
		out.end.append(sqrt(clampf(1.0 - pow(1.0 - minf(left / soft, 1.0), 2.0), 0.0, 1.0)))
	for i in n + 1:
		var way: Vector3 = out.at[mini(i + 1, n)] - out.at[maxi(i - 1, 0)]
		out.way.append(Vector3(way.x, 0.0, way.z).normalized())
	return out


# A place on the skin: `t` from one foot over the top to the other, 0 to 1, and which way it looks.
func _skin(rings: Dictionary, i: int, t: float, share: float) -> Array:
	var turn := PI * t
	# Between a box with soft corners and half an egg.
	var hard: float = lerpf(5.0, 2.2, rings.round)
	var c := cos(turn)
	var s := sin(turn)
	var r := pow(pow(absf(c), hard) + pow(absf(s), hard), -1.0 / hard)
	var across: Vector3 = Vector3(-rings.way[i].z, 0.0, rings.way[i].x)
	var at: Vector3 = rings.at[i]
	var end: float = rings.end[i]
	# Uneven by some centimetres, the same wherever the world begins.
	var lump := 0.045 * (sin(at.x * 2.3 + at.z * 1.1 + t * 7.0) + sin(at.z * 2.9 - at.x * 0.7 - t * 11.0) + 1.4 * sin(at.x * 0.61 - at.z * 0.83 + t * 4.0))
	var half: float = (rings.half[i] + lump) * share * lerpf(lerpf(0.8, 0.55, rings.round), 1.0, end)
	var high: float = (rings.high[i] * lerpf(0.93 - 0.56 * rings.round, 1.0, end) + lump) * lerpf(1.0, share, 0.5)
	var out: Vector3 = (across * signf(c) * pow(absf(c), hard - 1.0) / half + Vector3.UP * pow(s, hard - 1.0) / high).normalized()
	return [at + across * c * r * half + Vector3.UP * (s * r * (high + FOOT) - FOOT), out]


func _body(rings: Dictionary, a: int, b: int, share: float, middle: Vector3) -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	var at := PackedVector3Array()
	var facing := PackedVector3Array()
	var uv := PackedVector2Array()
	var told := PackedColorArray()
	var each := PackedInt32Array()
	var last: int = rings.at.size() - 1
	var around: int = rings.around
	var corner := func(i: int, t: float, u: float, v: float, n: Vector3) -> void:
		var one := _skin(rings, i, t, share)
		at.append(one[0] - middle)
		facing.append((n if n else one[1] + Vector3(0, 0.2, 0)).normalized())
		uv.append(_page.position + _page.size * (FACE.position + FACE.size * Vector2(u, v)))
		var up: float = clampf((one[0].y - rings.at[i].y) / rings.high[i], 0.0, 1.0)
		# Shoots stand out and hollows lie in shade, in patches of a metre or two.
		var p: Vector3 = one[0]
		var patch := sin(p.x * 1.9 + 2.0 * sin(p.y * 1.7 + p.z * 0.6)) * sin(p.z * 2.1 - 1.6 * sin(p.y * 1.3 - p.x * 0.8)) + 0.5 * sin(p.x * 5.1 + p.y * 4.3) * sin(p.z * 4.7 - p.y * 3.9)
		told.append(Color(0.0, 0.5, clampf((0.42 + 0.5 * up) * (0.72 if share < 0.9 else 1.0) + 0.15 * patch, 0.12, 1.0), 0.0))
	for i in range(a, b):
		for k in around:
			# The picture is a metre long. Each pane has some half of it, this way round or that, or a high hedge shows the same leaves in rows.
			var luck := hash(Vector2i(roundi(rings.at[i].x * 10.0) + k * 7919, roundi(rings.at[i].z * 10.0)))
			var u := (luck % 64) / 126.0
			var v0 := float((luck >> 8) & 1)
			var n := at.size()
			corner.call(i, float(k) / around, u, v0, Vector3.ZERO)
			corner.call(i + 1, float(k) / around, u + 0.5, v0, Vector3.ZERO)
			corner.call(i + 1, float(k + 1) / around, u + 0.5, 1.0 - v0, Vector3.ZERO)
			corner.call(i, float(k + 1) / around, u, 1.0 - v0, Vector3.ZERO)
			each.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	for i in [0, last]:
		if i < a or i > b or (i == last and b != last): continue
		var way: Vector3 = rings.way[i] * (-1.0 if i == 0 else 1.0)
		# From side to side in panes of a metre by half a metre as well: one picture over all of it hung down in strings.
		var wide := maxi(1, roundi(2.0 * rings.half[i]))
		for k in around / 2:
			for m in wide:
				var luck := hash(Vector3i(i, k, m))
				var u := (luck % 64) / 126.0
				var v0 := float((luck >> 8) & 1)
				var n := at.size()
				for c in [Vector2(m, k), Vector2(m + 1, k), Vector2(m + 1, k + 1), Vector2(m, k + 1)]:
					corner.call(i, c.y / around, u + 0.5 * (c.x - m), v0 if c.y == k else 1.0 - v0, way + Vector3(0, 0.2, 0))
					var right: Vector3 = _skin(rings, i, 1.0 - c.y / around, share)[0] - middle
					at[-1] = at[-1].lerp(right, c.x / wide)
				each.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	data[Mesh.ARRAY_VERTEX] = at
	data[Mesh.ARRAY_NORMAL] = facing
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_COLOR] = told
	data[Mesh.ARRAY_INDEX] = each
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	_panes += each.size() / 6
	return mesh


func _leaves_step(work: Dictionary, rings: Dictionary, a: int, b: int, size: float, middle: Vector3, dice: RandomNumberGenerator, budget_usec: int) -> ArrayMesh:
	var st: Dictionary = work.get("_leaf", {})
	if st.is_empty():
		st = {"i": a, "at": PackedVector3Array(), "facing": PackedVector3Array(), "uv": PackedVector2Array(), "told": PackedColorArray(), "each": PackedInt32Array()}
		work._leaf = st
	var at: PackedVector3Array = st.at
	var facing: PackedVector3Array = st.facing
	var uv: PackedVector2Array = st.uv
	var told: PackedColorArray = st.told
	var each: PackedInt32Array = st.each
	var last: int = rings.at.size() - 1
	var card := func(p: Vector3, n: Vector3, open: float) -> void:
		var way := (n.cross(Vector3(dice.randfn(), dice.randfn(), dice.randfn())) + n * 0.55 + Vector3(0, 0.45, 0)).normalized()
		var spin := (n + 0.6 * Vector3(dice.randfn(), dice.randfn(), dice.randfn())).normalized()
		var side := way.cross(spin)
		if side.length_squared() < 1e-3: side = way.cross(Vector3.RIGHT)
		side = side.normalized()
		var real := size * dice.randf_range(0.8, 1.25)
		var foot := p - middle - way * real * 0.5 - n * 0.03
		var first := at.size()
		var half := dice.randi() % 2 * 0.5
		var phase := dice.randf()
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			at.append(foot + side * (c.x - 0.5) * real + way * c.y * real)
			facing.append((n + 0.35 * spin + Vector3(0, 0.25, 0)).normalized())
			uv.append(_page.position + _page.size * Vector2(half + 0.004 + 0.492 * c.x, 0.996 - 0.492 * c.y))
			told.append(Color(0.0, phase, open * lerpf(0.7, 1.0, c.y), 0.25 * c.y))
		each.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
		_twigs += 1
	var began := Time.get_ticks_usec() if budget_usec > 0 else 0
	var done_segs := 0
	var i: int = st.i
	while i < b:
		if done_segs > 0 and budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec:
			st.i = i
			st.at = at
			st.facing = facing
			st.uv = uv
			st.told = told
			st.each = each
			return null
		var around: float = 2.0 * rings.high[i] + 2.0 * rings.half[i]
		var long: float = rings.at[i].distance_to(rings.at[i + 1])
		var many: float = profile.twigs * around * long
		for k in int(many + dice.randf()):
			# As many on each metre of its outline: steep sides take most of it.
			var s := dice.randf() * around
			var t := 0.0
			var side: float = rings.high[i]
			if s < side: t = 0.28 * s / side
			elif s > around - side: t = 1.0 - 0.28 * (around - s) / side
			else: t = lerpf(0.28, 0.72, (s - side) / (around - 2.0 * side))
			var one := _skin(rings, i, t, 1.0)
			var two := _skin(rings, i + 1, t, 1.0)
			var w := dice.randf()
			var p: Vector3 = one[0].lerp(two[0], w)
			var up: float = clampf((p.y - rings.at[i].y) / rings.high[i], 0.0, 1.0)
			if p.y < rings.at[i].y: continue
			card.call(p, one[1].lerp(two[1], w).normalized(), clampf(0.5 + 0.5 * up + dice.randfn() * 0.08, 0.3, 1.0))
		i += 1
		done_segs += 1
	for end_i in [0, last]:
		if end_i < a or end_i > b or (end_i == last and b != last): continue
		var way: Vector3 = rings.way[end_i] * (-1.0 if end_i == 0 else 1.0)
		for k in int(profile.twigs * 1.6 * rings.half[end_i] * rings.high[end_i]):
			var one: Vector3 = _skin(rings, end_i, dice.randf(), 1.0)[0]
			var p: Vector3 = (rings.at[end_i] + Vector3.UP * rings.high[end_i] * 0.4).lerp(one, sqrt(dice.randf()))
			if p.y < rings.at[end_i].y: continue
			card.call(p, way, clampf(0.45 + 0.5 * (p.y - rings.at[end_i].y) / rings.high[end_i], 0.3, 1.0))
	work.erase("_leaf")
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = at
	data[Mesh.ARRAY_NORMAL] = facing
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_COLOR] = told
	data[Mesh.ARRAY_INDEX] = each
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh

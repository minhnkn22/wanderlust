extends Node3D
## The fronts and roofs of a whole town, from the records of tools/fronts/bake.py.
##
##   var fronts := Fronts.new()
##   add_child(fronts)
##   fronts.setup(styles, "res://data/fronts", scans)      # styles: the dictionary that the records were made with
##   fronts.fill(camera.position)                          # everything near, at once
##   fronts.follow(camera.position)                        # every frame
##   fronts.light(rig.sky_light() + rig.sun_light() * 0.3, rig.sun_direction, 0.4)
##
## Every strip of a front is there twice: as one quad on which a shader works out windows with rooms behind them, and,
## within `near` metres across the ground, as cells of real geometry. The same record makes both, and the shaders agree
## strip by strip about which of them is drawn, so nothing overlaps and nothing is missing.

const Threads := preload("../threads.gd")
const Pictures := preload("../pictures.gd")
const Cells := preload("cells.gd")
const Boards := preload("boards.gd")
const Bits := preload("../display/bits.gd")
## How warm the lamps over each trade are, 1 as candles and 0 as daylight.
const WARMTH := {"cafe": 0.95, "bakery": 1.0, "clothes": 0.6, "books": 0.8, "kitchen": 0.55, "grocer": 0.35, "hardware": 0.2, "electronics": 0.1, "pharmacy": 0.0, "restaurant": 0.7, "salon": 0.6, "clinic": 0.05}
## Over 2.4 m, and what hangs from the ceiling: 0 lamps, 1 a duct with spots, 2 tubes, 3 a fan and globes. See recipes/goods/rooms.py.
const UPPER := {"cafe": ["menu", 0], "bakery": ["menu", 3], "restaurant": ["frames", 3], "salon": ["plain", 1], "clinic": ["plain", 2], "grocer": ["stock", 2], "hardware": ["stock", 2], "kitchen": ["stock", 0],
	"pharmacy": ["stock", 2], "books": ["frames", 0], "electronics": ["plain", 1], "clothes": ["frames", 1]}
## Who stands in where a picture of a trade is missing.
const ALIKE := {"restaurant": "cafe", "salon": "pharmacy", "clinic": "pharmacy"}
const FIELDS := 20
const SKINS := 12
const HERE := "res://addons/anka_world/fronts/"

## Metres across the ground to where geometry ends.
var near := 110.0:
	set(value):
		near = value
		tell("anka_front_near", near)
## Metres to which every cell throws a shadow of its own, balconies and all. Past that the wall does, in a single draw. Less than half of all draws in a street
## of Saigon were shadows of fronts that nobody could tell apart.
var shade := 1e9:
	set(value):
		shade = value
		tell("anka_front_shade", shade)
## All near cells of one shape in one draw, whichever house they are of, in place of one for each section of the town. Fewer draws, and cells behind one's back
## are sent along. Say so before the first fill().
var together := false
## For a place whose houses break, streets/ruins.gd. Say so before setup(). It costs the graphics card what every `discard` does, so it is off.
var breaks := false
## Only sections in here are there, in its own metres: where another town goes on, it has the same houses. Before setup().
var own := Rect2(-1e9, -1e9, 2e9, 2e9)
## Without cloths, pots, blinds and bars, and without what `carved` and `homely` ask for, for weak hardware. Before setup().
var plain := false
## Walls and panes of near cells, and far strips with and without openings, each have a program of their own: one draw more for each shape with a window and for each tile, and much less work in
## each pixel of plain wall. Say so before setup().
var apart := false
## Rain pipes and the caps of kitchen fans on walls without windows, drawn and not built. They come with `carved`. Say so before setup().
var fitted := false
## Washing, pots, blinds, bars and air conditioners also past `near`, drawn on the strips by the same dice as the cells have them, glass that differs from window to window, curtains that are as
## light by day as daylight makes them, and stains as long as a house is high. Say so before setup().
var lived := false
## Lit shop interiors by day (`trading()`), clear shop glass, ceiling light tubes, reflective tiled shop floors, softer opposite-street window reflections and sharper goods lookups. Before setup().
var shops := false
## Large-scale sun-bleaching and damp fields on painted walls, and painted-over render patches. Before setup().
var weathered_paint := false
## Ignore specular highlights in custom light() from lights with `light_specular == 0` (bounce fills). Before setup().
var dull_glass := false
## Clamp grazing-angle glass AO by sky visibility so occluded panes do not mirror bright sky. Before setup().
var occlude_panes := false
## Subtle idle motion (leaning, head turns, hand movement) on shop guests using head positions loaded from data (`heads.json` beside guest images or `guest_heads()`). Before setup().
var living_guests := false
## Calm exterior wall light strips (`slot == 19` and `anka_line()`) up close with cylindrical rolloff while keeping full skyline brightness from afar. Before setup().
var calm_strips := false
## Near-view emission cap for `calm_strips`.
var strip_near := 1.9:
	set(value):
		strip_near = maxf(value, 0.0)
		if calm_strips: tell("anka_front_strip_near", strip_near)
## Trade -> over-2.4 m wall texture name (e.g. `{"books": "plain", "clothes": "plain"}`) or `[over_name, ceiling_kind]`, applied in `goods()`.
var upper_walls := {}
## Camera (or any Node3D in its viewport) used when `sparing` culls near cells.
var watched: Node3D
## Cull near cells behind the camera or outside its horizontal view into flat shell fallback strips (`_flat`). Set true before setup(); may be toggled at run time to compare cost.
var sparing := false:
	set(to):
		sparing = to
		if _spared: _stale[0] = true
var index := {}
var shown := {}
var counted := {"tiles": 0, "far_triangles": 0, "near_triangles": 0, "near_nodes": 0}
var _records := PackedFloat32Array()
var _kinds: Array[ArrayMesh] = []
# Which of those meshes each kind wears.
var _worn := PackedInt32Array()
var _bodies := {}                 # kinds that are bodies, by number
var _solid := ShaderMaterial.new()
var _panes := ShaderMaterial.new()
var _blind := ShaderMaterial.new()
var _flat := ShaderMaterial.new()
var _closed := {}                 # kinds without an opening, by number
var _clear := ShaderMaterial.new()
var _shell := ShaderMaterial.new()
var _deck := ShaderMaterial.new()
var _spared := false
var _flats: MultiMeshInstance3D
var _seen_nodes := {}
var _shade_nodes := {}
var _stood := Vector3.INF
var _ahead := Vector3.ZERO
var _wide := 0.0
const _APART := 24.0
const _SPARE := 0.17
const _TURN := 0.996
const _STEP := 1.5
const _BEHIND := 3.0
var _task := -1
## What tools/fronts/beside.py wrote for these records, before setup(): how far the neighbours of each strip stand out before it. A wall past `shade` gets their shadow then.
var beside := PackedByteArray()
var _trades := PackedStringArray()
# Those of them that have whole rooms, in the order of the pictures.
var _roomy := PackedStringArray()
var _more: Array[ShaderMaterial] = []
var _loading: Dictionary
var _shaded := Vector3.INF
## Metres over the ground above which only the box of a house throws a shadow, if there are any (`boxes`, with `together`). A tower of forty storeys has thousands
## of cells, and all but the lowest are far off for whoever stands at its foot.
var tall := 24.0
# Whether houses throw the shadows of boxes, and what is added to the number of a mesh for cells so high up that only the box throws one.
var _boxed := false
var _walls := PackedFloat32Array()
var _boxes: Array[MeshInstance3D] = []
const HIGH := 100000
var _grid := {}
var _strips: Array[MultiMeshInstance3D] = []
var _shadow_box := ShaderMaterial.new()
var _stale := {}
var _all := {}
var _made := {}
# Pictures of walls that somebody shows already: the towns along a road have the same.
static var _layers := {}
var _looked := Vector3.INF         # where nothing was missing


func setup(styles: Dictionary, folder: String, scans: RefCounted = null) -> bool:
	var bits := Bits.new()
	var fine := begin(styles, folder, scans, bits)
	bits.all()
	return fine


## The same a bit at a time. Nothing else may be asked of it before the last.
func begin(styles: Dictionary, folder: String, scans: RefCounted, bits: Bits) -> bool:
	var of := func(name: String) -> PackedByteArray: return FileAccess.get_file_as_bytes(folder.path_join(name)) if FileAccess.file_exists(folder.path_join(name)) else PackedByteArray()
	return _begin(styles, FileAccess.get_file_as_string(folder.path_join("index.json")), of.call("records.bin"), of.call("roofs.bin"), of.call("boxes.bin"), scans, false, bits)


## Same as setup(), from already-fetched buffers (avoids MEMFS on web). Pass `defer_far = true` to build far tiles incrementally via step_far().
func setup_from_bytes(styles: Dictionary, idx_text: String, rec_bytes: PackedByteArray, roof_bytes: PackedByteArray, box_bytes: PackedByteArray, scans: RefCounted = null, defer_far := false) -> bool:
	var bits := Bits.new()
	var fine := _begin(styles, idx_text, rec_bytes, roof_bytes, box_bytes, scans, defer_far, bits)
	bits.all()
	return fine


func _begin(styles: Dictionary, idx_text: String, rec_bytes: PackedByteArray, roof_bytes: PackedByteArray, box_bytes: PackedByteArray, scans: RefCounted, defer_far: bool, bits: Bits) -> bool:
	var read = JSON.parse_string(idx_text)
	if not read is Dictionary or read.get("version") != 1.0 or read.fields != FIELDS:
		push_error("No fronts of version 1")
		return false
	index = read
	if Array(index.kinds) != styles.kinds.keys() or Array(index.palettes) != styles.palettes.keys():
		push_error("The records were made with other styles. Run tools/fronts/bake.py again")
		# Nothing is drawn then. Reading on would run out of the records on another thread, and the game would never end.
		index = {}
		return false
	_records = rec_bytes.to_float32_array()
	var roofs := roof_bytes.to_float32_array()
	var rows := 0
	var corners := 0
	for row in index.sections:
		rows = maxi(rows, int(maxf(row.strips[0] + row.strips[1], row.blocks[0] + row.blocks[1])))
		corners = maxi(corners, int(row.flats[0] + row.flats[1]))
	_walls = box_bytes.to_float32_array() if not box_bytes.is_empty() else PackedFloat32Array()
	# Older records do not say how many boxes there are.
	if _records.size() != rows * FIELDS or roofs.size() != corners * 4 or _walls.size() != int(index.get("boxes", _walls.size() / 6)) * 6:
		push_error("The records are not whole. Run tools/fronts/bake.py again")
		index = {}
		_records = PackedFloat32Array()
		_walls = PackedFloat32Array()
		return false
	_beside()
	index.sections = index.sections.filter(func(row): return own.has_point(_middle(row)))
	_styles = styles
	for i in index.kinds.size():
		var kind: Dictionary = styles.kinds[index.kinds[i]]
		if kind.has("body"): _bodies[i] = true
		elif Cells.said(kind, "back") == Cells.WORDS.back.blind: _closed[i] = true
	_kinds.clear()
	_spared = sparing
	bits.add(func():
		var custom := breaks or plain or fitted or lived or shops or weathered_paint or dull_glass or occlude_panes or living_guests or calm_strips
		for pair in [[_solid, "cell"], [_clear, "clear"], [_shell, "shell"], [_deck, "deck"]]:
			var flat_part := "ANKA_FLAT_SHELL" if pair[1] == "shell" and _spared else ""
			pair[0].shader = _worded(pair[1], flat_part) if pair[1] != "deck" and (custom or not flat_part.is_empty()) else load(HERE + pair[1] + ".gdshader")
		if apart:
			_solid.shader = _worded("cell", "ANKA_WALLS")
			_panes.shader = _worded("cell", "ANKA_PANES")
			_blind.shader = _worded("shell", "ANKA_BLIND")
		if _spared:
			_flat.shader = _shell.shader
			_flat.set_shader_parameter("anka_front_flat", true)
			if not _more.has(_flat): _more.append(_flat)
		_tables(styles, scans)
		if lived and not plain:
			tell("anka_front_curtains", 0.26)
			tell("anka_front_sorts", 0.6)
		if calm_strips:
			tell("anka_front_strip_near", strip_near)
		near = near)
	bits.add(func():
		var bare := {"washing": 0.0, "plants": 0.0, "shut": 0.0, "screen": 0.0} if plain else {}
		var alike := Cells.alike(index.kinds.map(func(k): return styles.kinds[k].merged(bare, true)))
		_worn = alike[0]
		bits.each(alike[1], 4, func(some): for whole in some: _kinds.append(Cells.mesh(whole, apart)))
		if defer_far: _pending_roofs = roofs
		else: bits.add(func(): _far(roofs, bits)))
	return true


# The fourth number of a record's colour is free. It holds 11 bits, which is what the card keeps of it.
func _beside() -> void:
	if beside.is_empty(): return
	if beside.size() < 12 or beside.slice(0, 4).get_string_from_ascii() != "ATBS" or beside.decode_u32(4) != _records.size() / FIELDS or beside.size() != 12 + beside.decode_u32(8) * 6:
		push_warning("What stands beside the fronts was worked out for other records. Run tools/fronts/beside.py again")
		return
	var many := beside.decode_u32(8)
	var at := beside.slice(12, 12 + many * 4).to_int32_array()
	for i in many: _records[at[i] * FIELDS + 15] = beside.decode_u16(12 + many * 4 + i * 2)
	beside = PackedByteArray()


var _pending_roofs := PackedFloat32Array()
var _pending_boxes := false


## Release heavy arrays immediately on stretch eviction.
func release_memory() -> void:
	if _task >= 0:
		Threads.finish(_task)
		_task = -1
	_records = PackedFloat32Array()
	_walls = PackedFloat32Array()
	_pending_roofs = PackedFloat32Array()
	_kinds.clear()
	_worn = PackedInt32Array()
	_more.clear()
	_styles = {}
	_stale.clear()
	_made.clear()
	shown.clear()
	_all.clear()
	_seen_nodes.clear()
	_shade_nodes.clear()
	_flats = null
	_stood = Vector3.INF
	_boxes.clear()
	_strips.clear()
	_grid.clear()
	index = {}


var _styles := {}
var _holes := []


# The same shader, which leaves out what `open` was told, or for a plain front all that `carved` and `homely` ask for: a test that is never true still makes a large program slower.
func _worded(name: String, part := "") -> Shader:
	var words := "shader_type spatial;" \
		+ ("\n#define ANKA_HOLES" if breaks else "") \
		+ ("\n#define ANKA_PLAIN" if plain else "") \
		+ ("\n#define ANKA_FITTED" if fitted else "") \
		+ ("\n#define ANKA_LIVED" if lived and not plain else "") \
		+ ("\n#define ANKA_SHOPS" if shops else "") \
		+ ("\n#define ANKA_WEATHERED_PAINT" if weathered_paint else "") \
		+ ("\n#define ANKA_DULL_GLASS" if dull_glass else "") \
		+ ("\n#define ANKA_PANE_OCCLUSION" if occlude_panes else "") \
		+ ("\n#define ANKA_LIVING_GUESTS" if living_guests else "") \
		+ ("\n#define ANKA_CALM_STRIPS" if calm_strips else "") \
		+ ("\n#define " + part if part else "")
	var out := Shader.new()
	out.code = FileAccess.get_file_as_string(HERE + name + ".gdshader").replace("shader_type spatial;", words).replace("#include \"", "#include \"" + HERE).replace(HERE + "res://", "res://")
	return out


## Something else stands in place of a stretch of wall from now on, 64 at the most, the oldest close again. `place`: its lower middle, X along the wall, Z to the street.
func open(place: Transform3D, size: Vector2) -> void:
	_holes.append([place, size])
	if _holes.size() > 64: _holes.pop_front()
	var at := PackedVector4Array()
	var way := PackedVector4Array()
	for one in _holes:
		var x: Vector3 = one[0].basis.x.normalized()
		at.append(Vector4(one[0].origin.x, one[0].origin.y, one[0].origin.z, one[1].x * 0.5))
		way.append(Vector4(x.x, x.z, one[1].y, 0.0))
	tell("anka_front_hole_at", at)
	tell("anka_front_hole_way", way)
	tell("anka_front_holes", _holes.size())


## What a stretch of wall looks like: {colour, openings: [{rect: from its lower middle on, in metres, glass, open: nothing in it}]}, or {} where no front is.
func seen(place: Transform3D, size: Vector2) -> Dictionary:
	var out := {}
	var to := place.affine_inverse()
	var here := Rect2(-size.x * 0.5, 0, size.x, size.y)
	for row in index.get("sections", []):
		if not _box(row).grow(1.0).has_point(place.origin + Vector3.UP * 0.5): continue
		for i in range(int(row.strips[0]), int(row.strips[0] + row.strips[1])):
			var k := i * FIELDS
			var p := to * Vector3(_records[k + 3], _records[k + 7], _records[k + 11])
			if absf(p.z) > 0.6 or p.x > here.end.x or p.x + _records[k + 16] < here.position.x: continue
			if (to.basis * Vector3(_records[k], _records[k + 4], _records[k + 8])).x < 0.98: continue
			var n: Dictionary = _styles.kinds[index.kinds[int(_records[k + 12])]]
			var cell := Vector2(_records[k + 16], _records[k + 17])
			for storey in int(_records[k + 14]):
				var one := Rect2(Vector2(p.x, p.y + storey * cell.y), cell)
				if not one.intersects(here): continue
				var part := one.intersection(here).get_area()
				if part > out.get("part", 0.0):
					out.part = part
					out.colour = Color(palette_of(_styles.palettes, index.palettes[int(_records[k + 13])]).wall[0])
				if Cells.said(n, "back") == 3.0: continue # a blind wall
				var hole := Rect2(one.position + Vector2(Cells.said(n, "left"), Cells.said(n, "sill")), cell - Vector2(Cells.said(n, "left") + Cells.said(n, "right"), Cells.said(n, "sill") + Cells.said(n, "head"))).intersection(here)
				if hole.size.x > 0.2 and hole.size.y > 0.2: out.get_or_add("openings", []).append({"rect": hole, "glass": Cells.said(n, "back") == 0.0, "open": Cells.said(n, "back") == 4.0})
	out.erase("part")
	return out


## A house is gone: nothing is drawn within this outline any more, walls, roofs and what stands on them. `stays` says of a place, a Vector2, whether another house stands
## there, whose eaves are kept, and `yards` are outlines in it that are not the house.
func raze(ring: PackedVector2Array, stays := Callable(), yards := []) -> void:
	var wide: Array = Geometry2D.offset_polygon(ring, 0.7)
	if wide.is_empty(): return
	# The thread that makes cells reads what is changed here.
	if _task >= 0: _finish()
	var mine := func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, ring) and not yards.any(func(yard): return Geometry2D.is_point_in_polygon(p, yard))
	var eaves := []
	for yard in yards: eaves.append_array(Geometry2D.offset_polygon(yard, -0.7))
	# By a place a little inside of what it stands on, or the wall of a neighbour that it leans on would go as well.
	var strip := func(rows: PackedFloat32Array, i: int) -> bool:
		var from := Vector2(rows[i + 3], rows[i + 11])
		var along := Vector2(rows[i], rows[i + 8]) * rows[i + 16]
		var out := Vector2(rows[i + 2], rows[i + 10]).normalized()
		if Cells.said(_styles.kinds[index.kinds[int(rows[i + 12])]], "body") == 0.0: return mine.call(from + along * 0.5 - out * 0.3)
		# A body such as a roof runs towards the viewer from its far edge, and may hang over a yard: by most of it.
		return [0.1, 0.5, 0.9].filter(func(share):
			var p: Vector2 = from + along * share + out * rows[i + 18] * 0.5
			return Geometry2D.is_point_in_polygon(p, ring) and not (stays.is_valid() and stays.call(p))).size() > 1
	# Eaves stand out, but not those of the house beside it.
	var gone := func(p: Vector2) -> bool:
		if mine.call(p): return true
		return Geometry2D.is_point_in_polygon(p, wide[0]) and not eaves.any(func(yard): return Geometry2D.is_point_in_polygon(p, yard)) and not (stays.is_valid() and stays.call(p))
	for i in range(0, _records.size(), FIELDS):
		# The middle of a strip or a body.
		if strip.call(_records, i): for k in 12: _records[i + k] = 0.0
	for node in get_children():
		if node is MultiMeshInstance3D and node not in _all.values():
			var rows: PackedFloat32Array = node.multimesh.buffer
			var any := false
			for i in range(0, rows.size(), FIELDS):
				if rows[i] == 0.0 and rows[i + 8] == 0.0 or not strip.call(rows, i): continue
				any = true
				for k in 12: rows[i + k] = 0.0
			if any: node.multimesh.buffer = rows
		elif node is MeshInstance3D and node.mesh is ArrayMesh and node.mesh.get_surface_count():
			var arrays: Array = node.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index_ = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
			var kept := PackedInt32Array()
			for t in range(0, index_.size(), 3):
				var middle := (points[index_[t]] + points[index_[t + 1]] + points[index_[t + 2]]) / 3.0
				if not gone.call(Vector2(middle.x, middle.z)): kept.append_array([index_[t], index_[t + 1], index_[t + 2]])
			if kept.size() == index_.size(): continue
			arrays[Mesh.ARRAY_INDEX] = kept
			var mesh := ArrayMesh.new()
			if kept.size(): mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			node.mesh = mesh
	# Near by at once, or its neighbours would be missing for some frames.
	var there := Rect2(ring[0], Vector2.ZERO)
	for p in ring: there = there.expand(p)
	for id in shown.keys():
		var row: Dictionary = shown[id].row
		if not there.grow(1.0).intersects(Rect2(row.low[0], row.low[2], row.high[0] - row.low[0], row.high[2] - row.low[2]).grow(0.1)): continue
		_drop(id)
		_loading = row
		_made = cells(row)
		_show()
	if _stale: _gather()
## Where these houses lie, when a long road has moved the world: tell it what `position` is now.
func lie() -> void: tell("anka_front_zero", Vector2(global_position.x, global_position.z) if is_inside_tree() else Vector2(position.x, position.z))


# A house belongs to the square of 64 metres in which its middle lies, and so does all that is drawn of it.
static func _middle(row: Dictionary) -> Vector2:
	var key: PackedStringArray = String(row.id).split("_")
	return (Vector2(int(key[1]), int(key[2])) + Vector2(0.5, 0.5)) * 64.0 if key.size() == 3 and key[0] == "h" else Vector2(row.low[0] + row.high[0], row.low[2] + row.high[2]) * 0.5


func _exit_tree() -> void:
	Boards.forget()
	if _task >= 0: Threads.finish(_task)
	_task = -1


## The materials of all walls, for whoever lights them: roadside/lamps.gd.
func materials() -> Array[ShaderMaterial]:
	var all: Array[ShaderMaterial] = [_solid, _shell]
	if apart: all.append_array([_panes, _blind])
	if _flat.shader: all.append(_flat)
	return all


# Each surface of a cell gets what it is made of.
func _wear(mesh: ArrayMesh) -> void:
	for i in mesh.get_surface_count(): mesh.surface_set_material(i, {"panes": _panes, "clear": _clear}.get(mesh.surface_get_name(i), _solid))


## A material of your own whose shader includes front.gdshaderinc, such as spill.gdshader, knows from now on what the walls know.
func adopt(mat: ShaderMaterial) -> void:
	for one in _solid.shader.get_shader_uniform_list():
		var value = _solid.get_shader_parameter(one.name)
		if value != null and String(one.name).begins_with("anka_front"): mat.set_shader_parameter(one.name, value)
	_more.append(mat)


func tell(key: String, value: Variant) -> void:
	for mat in [_solid, _clear, _shell, _deck] + ([_panes, _blind] if apart else []) + _more: mat.set_shader_parameter(key, value)


## What stands across the street, for panes to mirror: metres to it, how high it is and its colour. And with it goods behind shop windows.
func across(far: float, high: float, tone: Color) -> void:
	tell("anka_front_across", Vector2(far, high))
	var c := tone.srgb_to_linear()
	tell("anka_front_across_tone", Vector3(c.r, c.g, c.b))


## How rooms are lit. `daylight`: how much of the sky they get through their own window. `tones`: shares with a warm, a neutral and a cold lamp. `floors`: the share
## of floors of large buildings that stay dark. `homes`: how much brighter a lit room is than a shop, for in a picture of a night street it burns out.
func rooms(daylight := 1.0, tones := Vector3(0.5, 0.36, 0.14), floors := 0.0, homes := 1.0, afar := true) -> void:
	tell("anka_front_homes", homes)
	tell("anka_front_daylight", daylight)
	tell("anka_front_tones", tones)
	tell("anka_front_floors", floors)
	tell("anka_front_afar", float(afar))


## The share of roller shutters that are up at this hour, and how many bills are stuck to blind walls. Only kinds with a `room` deeper than 7 m have a
## shop behind their shutter.
func open_shops(share: float, bills := 0.0) -> void:
	tell("anka_front_open", share)
	tell("anka_front_bills", bills)


## Share of shops open now and how bright their interior lamps burn (with `shops = true`, and `spill.gdshader`).
func trading(open_share: float, lamp_energy := 0.0) -> void:
	tell("anka_front_trading", open_share)
	tell("anka_front_shop_lamp", lamp_energy)


## True once shop signs have finished hanging (or headless / no signs in styles).
func named() -> bool:
	if DisplayServer.get_name() == "headless" or not _styles.get("signs"): return true
	var rows = _solid.get_shader_parameter("anka_front_word_rows")
	return rows != null and float(rows) > 0.0


static func _short_f32(v: float) -> float: return PackedFloat32Array([v])[0]


## The row in the list of shop signs worn by a strip with `seed_`, matching `anka_row()` in 32-bit float math.
static func sign_row(seed_: float, rows: int) -> int:
	if rows <= 0: return 0
	var three := _short_f32(seed_ * 3.0)
	return int(_short_f32(_short_f32(_short_f32(three - floorf(three)) * float(rows)) * _short_f32(0.9999)))


## Indices of ground-floor shop strips (deep room behind glass or shutter, with sign hood or shop/storefront kind name).
func shop_strips() -> PackedInt32Array:
	var sells := PackedByteArray()
	for name in index.get("kinds", []):
		var kind: Dictionary = _styles.kinds[name]
		sells.append(int(not kind.has("body") and float(kind.get("room", 4.5)) > 7.0 and kind.get("back", "glass") in ["glass", "shutter"] and (kind.get("hood_slot", "") == "sign" or "shop" in name or "storefront" in name)))
	var out := PackedInt32Array()
	for section in index.get("sections", []):
		for i in range(int(section.strips[0]), int(section.strips[0] + section.strips[1])):
			if sells[int(_records[i * FIELDS + 12])] and _records[i * FIELDS + 7] < 1.0: out.append(i)
	return out


## Transform at the foot of strip `i` under the middle of its opening (X along wall, Z outward).
func strip_place(i: int) -> Transform3D:
	var k: int = i * FIELDS
	var kind: Dictionary = _styles.kinds[index.kinds[int(_records[k + 12])]]
	var middle: float = (float(kind.get("left", 0.0)) + _records[k + 16] - float(kind.get("right", 0.0))) * 0.5
	return Transform3D(Basis(Vector3.UP, atan2(_records[k + 2], _records[k + 10])), Vector3(_records[k + 3] + _records[k] * middle, _records[k + 7], _records[k + 11] + _records[k + 8] * middle))


var _boards: SubViewport


## Boards over the shops, in whatever language the place speaks: texts, or entries as boards.gd wants them, 96 at the most (Boards.MOST). `trade` in an entry names what is sold
## there, one of the pictures given to goods(), and goes with its sign. Without it the room behind that sign is bare. `faces`: Boards.fonts(folder). `tones`: pairs of ground and ink that a place's signs wear. Drawn once, two in a frame, and they hang when all are done.
func signs(words: Array, faces := {}, tones := []) -> void:
	if words.is_empty(): return
	if words.size() > Boards.MOST: push_warning("%d names for shops, and only the first %d are drawn" % [words.size(), Boards.MOST])
	words = words.slice(0, Boards.MOST)
	var trades := PackedInt32Array()
	trades.resize(Boards.MOST)
	trades.fill(-1)
	for i in words.size():
		if words[i] is Dictionary and words[i].has("trade"):
			trades[i] = _trades.find(words[i].trade)
			if trades[i] < 0: trades[i] = _trades.find(ALIKE.get(words[i].trade, ""))
			if trades[i] < 0 and _trades: push_warning("Nobody has drawn what a %s sells" % words[i].trade)
	tell("anka_front_trade", trades)
	if DisplayServer.get_name() == "headless": return
	var boards := Boards.new()
	add_child(boards)
	if _boards: _boards.queue_free()
	_boards = boards
	if tones: boards.tones = tones
	# Shaders look at it as soon as there are rows.
	var early := boards.open(words.size())
	if early: tell("anka_front_words", early)
	var picture: Texture2D = await boards.draw(words, faces)
	if not is_inside_tree(): return
	if picture != early: tell("anka_front_words", picture)
	tell("anka_front_word_rows", float(words.size()))


## The letters that the names were drawn with are still on the card, 70 MB for ninety names, because giving them back makes one picture wait. Call this where the view cuts to another.
func signs_done() -> void: if _boards: _boards.let_go()


## Boards that were drawn beforehand (tools/fronts/boards.py), so many rows of them: for a place that comes while somebody drives, and has no frame to give for drawing its own.
func written(picture: Texture2D, rows: int) -> void:
	tell("anka_front_words", picture)
	tell("anka_front_word_rows", float(rows))

## Lit lettering burns by day too in many streets. In photographs of one under a closed sky it had once to twice the light of the white wall that it hung on: 0.5. Without this it is paint until lamps come on.
func signs_by_day(share: float) -> void: tell("anka_front_sign_day", share)


## What shops sell: pictures of shelves and of what stands at the front, by trade, from recipes/goods. Before signs().
func goods(folder: String) -> void:
	var walls := []
	var stands := []
	_trades = PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder): return
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".shelves.bin"): continue
		var name := file.trim_suffix(".shelves.bin")
		if not FileAccess.file_exists(folder.path_join(name + ".stand.bin")): continue
		walls.append(folder.path_join(file))
		stands.append(folder.path_join(name + ".stand.bin"))
		_trades.append(name)
	if walls.is_empty(): return
	for pair in [["anka_front_goods", walls, Image.FORMAT_RGB8], ["anka_front_stands", stands, Image.FORMAT_RGBA8]]:
		var layers := Pictures.layers(pair[1], func(): return pair[1].map(func(path):
			var image := Pictures.load_image(path)
			if image and not image.is_compressed():
				image.convert(pair[2])
				image.generate_mipmaps()
			return image))
		if layers: tell(pair[0], layers)
	tell("anka_front_goods_kinds", float(walls.size()))
	_rooms(folder.path_join("rooms"))
	# Whoever does not say what is sold has painted walls, too.
	var eats := 1 << 15
	var warm := PackedFloat32Array()
	warm.resize(maxi(16, _trades.size()))
	for i in _trades.size():
		if _trades[i] in ["cafe"]: eats |= 1 << i
		warm[i] = WARMTH.get(_trades[i], 0.5)
	tell("anka_front_eats", eats)
	tell("anka_front_warm", warm)


# Whole rooms for trades that have no shelves, and what is over the heads of all. A plain look does without, and so do the simple renderer and whoever has not brought the pictures: then somebody of the same sort stands in.
func _rooms(folder: String) -> void:
	var book = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("rooms.json"))) if FileAccess.file_exists(folder.path_join("rooms.json")) else null
	if plain or RenderingServer.get_current_rendering_method() == "gl_compatibility" or book == null: return
	var paths: Array = book.layers.map(func(name): return folder.path_join(name + ".bin"))
	var layers := Pictures.layers(paths, func(): return paths.map(func(path):
		var image := Image.new()
		if image.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) != OK: return null
		image.convert(Image.FORMAT_RGBA8)
		image.generate_mipmaps()
		return image))
	if layers == null: return
	for kind in book.kinds:
		if not _trades.has(kind) and _trades.size() < 15: _trades.append(kind)
	var scenes := PackedInt32Array()
	var uppers := PackedInt32Array()
	scenes.resize(16)
	uppers.resize(16)
	scenes.fill(-1)
	var over: Array = book.layers.filter(func(name): return name.begins_with("over.")).map(func(name): return name.trim_prefix("over."))
	for i in _trades.size():
		scenes[i] = book.kinds.find(_trades[i])
		var up: Array = UPPER.get(_trades[i], ["plain", 2])
		var over_name: String = str(up[0])
		var ceil_kind: int = int(up[1])
		if upper_walls.has(_trades[i]):
			var ov = upper_walls[_trades[i]]
			if ov is Array and ov.size() >= 2:
				over_name = str(ov[0])
				ceil_kind = int(ov[1])
			else:
				over_name = str(ov)
		uppers[i] = maxi(over.find(over_name), 0) + 4 * ceil_kind
	_roomy = PackedStringArray(book.kinds)
	tell("anka_front_rooms", layers)
	tell("anka_front_scene", scenes)
	tell("anka_front_upper", uppers)
	tell("anka_front_rooms_at", Vector3i(book.kinds.size(), book.kinds.size() * 3, book.kinds.size() * 3 + over.size()))


## People with faces in the rooms of goods(), after it. Those are drawn with a coarse crowd at 160 pixels a metre, which is enough across a road and not from the footway. `folder` holds for
## every kind of room KIND.near.bin and KIND.mid.bin, WebP with nothing round what stands there, 4.8 by 2.4 m like those of recipes/goods/rooms.py but of any size, all alike: the rows 1.5 and
## 3.2 m behind the pane. They are looked up in place of the others, so they cost their memory and no time. Says whether it took them: not if one is missing, nor on a plain look.
## KIND.near.2.bin and KIND.mid.2.bin for every kind are a second company, and shops next door to each other never have the same one in front. counter.bin and counter.json are who stands at the
## back wall: twelve pictures of 0.8 by 1.2 m in two rows, and for each kind [left and upper edge as shares of the back wall, the first of its pictures, how many].
func guests(folder: String) -> bool:
	if plain or _roomy.is_empty(): return false
	var paths := []
	for kind in _roomy: paths.append_array([folder.path_join(kind + ".near.bin"), folder.path_join(kind + ".mid.bin")])
	if not paths.all(FileAccess.file_exists): return false
	var second := paths.map(func(path): return path.trim_suffix(".bin") + ".2.bin")
	var sets := 2 if second.all(FileAccess.file_exists) else 1
	if sets == 2: paths.append_array(second)
	var counters := PackedVector4Array()
	var who = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("counter.json"))) if FileAccess.file_exists(folder.path_join("counter.json")) and FileAccess.file_exists(folder.path_join("counter.bin")) else null
	if who is Dictionary:
		for kind in _roomy.slice(0, 4):
			var at: Array = who.get(kind, [0, 0, 0, 0])
			counters.append(Vector4(at[0], at[1], at[2], at[3]))
		counters.resize(4)
		paths.append(folder.path_join("counter.bin"))
	var layers := Pictures.layers(paths, func(): return paths.map(func(path):
		var image := Image.new()
		if image.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) != OK: return null
		image.convert(Image.FORMAT_RGBA8)
		image.generate_mipmaps()
		return image))
	if layers == null: return false
	tell("anka_front_guests", layers)
	tell("anka_front_guests_kinds", _roomy.size())
	tell("anka_front_guests_sets", sets)
	tell("anka_front_guests_counter", paths.size() - 1 if counters else -1)
	if counters: tell("anka_front_counters", counters)
	if living_guests and FileAccess.file_exists(folder.path_join("heads.json")):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("heads.json")))
		_load_guest_heads(parsed, sets)
	return true


## Supply data-driven guest head positions for `living_guests = true`:
## `rows` is an Array of up to 16 guest layers, each an Array of up to 4 `[u, v, facing_street]` entries
## (where `facing_street` is 1.0 facing the street, 0.0 profile, or -1.0 absent).
## `counter_head` is the head `[u, v, facing]` in a counter attendant cell (set z < 0 to keep counter staff still).
func guest_heads(rows: Array, counter_head := Vector3(0.54, 0.52, 1.0)) -> void:
	var table := PackedVector3Array()
	table.resize(64)
	table.fill(Vector3(0.0, 0.0, -1.0))
	var row_count := mini(rows.size(), 16)
	for r in row_count:
		var entries = rows[r]
		if not entries is Array:
			continue
		for k in mini(entries.size(), 4):
			var h = entries[k]
			if h is Vector3:
				table[r * 4 + k] = h
			elif h is Array and h.size() >= 3:
				table[r * 4 + k] = Vector3(float(h[0]), float(h[1]), float(h[2]))
	tell("anka_front_guest_heads", table)
	tell("anka_front_guest_head_rows", row_count)
	tell("anka_front_counter_head", counter_head)


func _load_guest_heads(parsed: Variant, sets: int) -> void:
	if parsed is Array:
		guest_heads(parsed)
		return
	if not parsed is Dictionary:
		return
	var counter_head := Vector3(0.54, 0.52, 1.0)
	if parsed.has("counter") and parsed.counter is Array and parsed.counter.size() >= 3:
		counter_head = Vector3(float(parsed.counter[0]), float(parsed.counter[1]), float(parsed.counter[2]))
	if parsed.has("rows") and parsed.rows is Array:
		guest_heads(parsed.rows, counter_head)
		return
	# Map keyed by room trade name: {kind: {near: [...], mid: [...], near_2?: [...], mid_2?: [...]}}
	var rows: Array = []
	for s in sets:
		var suffix := "" if s == 0 else "_2"
		for kind in _roomy:
			var entry: Dictionary = parsed.get(kind, {})
			rows.append(entry.get("near" + suffix, []))
			rows.append(entry.get("mid" + suffix, []))
	guest_heads(rows, counter_head)


## How far years and rain show on the walls (0 to 1, a wet city up to 2), by a picture of streaks from an edge above. Dirty feet and streaks under roofs need the
## materials to be bound to a field: environment/field.gd, or field_still.gd for a whole town at once.
func weather(much: float, streaks: Texture2D, mended := -1.0) -> void:
	tell("anka_front_weather", much)
	tell("anka_front_mended", much if mended < 0.0 else mended)
	tell("anka_front_streaks", streaks)


## Relief finer than any shadow in the picture, and all relief past `shade`, where cells throw none: thin shadows under ledges and sills and beside pillars, worn edges, plaster that is not quite
## flat. `much` 1 is a wall of good work. `uneven`: the skin in the styles whose scan lends its waves to all others.
func carved(much: float, uneven := "") -> void:
	tell("anka_front_carved", much)
	var at: int = _styles.get("skins", {}).keys().find(uneven)
	var means = _solid.get_shader_parameter("anka_front_means")
	tell("anka_front_uneven", Vector2(means[at].w, means[at].y) if at >= 0 and means != null else Vector2(-1.0, 1.0))


## Windows at home as people have them: veils, blinds, curtains left half open, no two storeys alike. And how far panes mirror the houses that stand there and not a street that is the same
## everywhere, which needs the materials bound to a map of heights (environment/still.gd).
func homely(dressed: float, mirrors := 0.0) -> void:
	tell("anka_front_dressed", dressed)
	tell("anka_front_mirrors", mirrors)


## Light on level ground outside in display units, the way to the sun, the share of rooms with a lamp on, and how far the
## lights on the outside of buildings are up.
func light(outside: Vector3, sun: Vector3, lit: float, show_ := 0.0) -> void:
	tell("anka_front_outside", outside)
	tell("anka_front_sun", sun)
	tell("anka_front_lit", lit)
	tell("anka_front_show", show_)


func _tables(styles: Dictionary, scans: RefCounted) -> void:
	var names: Array = styles.skins.keys()
	var paint := Image.create_empty(24, styles.palettes.size(), false, Image.FORMAT_RGBAF)
	var row := 0
	for key in styles.palettes:
		var palette := palette_of(styles.palettes, key)
		for slot in Cells.SLOTS:
			if not palette.has(slot): continue
			var said: Array = palette[slot]
			var color := Color(said[0]).srgb_to_linear()
			# Glass has no skin. It says what share it mirrors instead, and a light how strong it is.
			color.a = float(said[1]) if slot in ["glass", "clear", "light", "led", "led b"] else float(names.find(said[1]))
			if color.a < 0.0: push_error("Palette %s wants the skin %s, which is not there" % [key, said[1]])
			paint.set_pixel(Cells.SLOTS[slot], row, color)
		# Column 15 holds numbers: how much of the house is lived in, how old its paint is, how strongly it is floodlit, and how many of its rooms have nothing to draw before the window.
		paint.set_pixel(15, row, Color(palette.get("lived", 1.0), palette.get("age", 0.15), palette.get("flood", 0.0), 1.0 - float(palette.get("curtains", 1.0))))
		# Column 22 is the colour of the floodlight, which is that of the strips unless `flood_tone` says so.
		var flood := Color(str(palette.get("flood_tone", palette.get("light", ["ffffff"])[0]))).srgb_to_linear()
		paint.set_pixel(22, row, flood)
		row += 1
	tell("anka_front_paint", ImageTexture.create_from_image(paint))
	var table := Image.create_empty(Cells.TABLE.size(), styles.kinds.size(), false, Image.FORMAT_RGBAF)
	row = 0
	for key in styles.kinds:
		var n := Cells.numbers(styles.kinds[key])
		for i in Cells.TABLE.size(): table.set_pixel(i, row, Color(n[i * 4], n[i * 4 + 1], n[i * 4 + 2], n[i * 4 + 3]))
		row += 1
	tell("anka_front_kinds", ImageTexture.create_from_image(table))
	var skins := PackedVector4Array()
	var means := PackedVector4Array()
	var scanned := []
	for key in names:
		var skin: Dictionary = styles.skins[key]
		var layer := -1.0
		if skin.has("scan") and scans:
			if scans.has(skin.scan) if scans.has_method("has") else _picture(scans, skin.scan, "diff") and _picture(scans, skin.scan, "nor_gl"):
				layer = scanned.size()
				scanned.append(skin.scan)
		skins.append(Vector4(skin.get("metres", 1.0), skin.get("rough", 0.8), skin.get("metal", 0.0), skin.get("own", 0.0)))
		var mean: Array = skin.get("mean", [1.0, 1.0, 1.0])
		means.append(Vector4(mean[0], mean[1], mean[2], layer))
	skins.resize(SKINS)
	means.resize(SKINS)
	tell("anka_front_true", bool(styles.get("true_colour", false)))
	tell("anka_front_skins", skins)
	tell("anka_front_means", means)
	for part in {"diff": "anka_front_skin", "nor_gl": "anka_front_relief"} if scanned else {}:
		var scope := str(scans.folder) if "folder" in scans and str(scans.folder) != "" else str(scans.get_instance_id())
		var key := "%s of %s %s" % [part, scanned, scope]
		var kept = _layers[key].get_ref() if _layers.has(key) else null
		if kept:
			tell({"diff": "anka_front_skin", "nor_gl": "anka_front_relief"}[part], kept)
			continue
		var read := func(): return scanned.map(func(name): return _picture(scans, name, part))
		# Those that lie in files of their own can be packed beforehand. Others came through the importer, which has a form of its own for them.
		var layers := Pictures.layers(scanned.map(func(name): return scans.file(name, part)), read) if scans.has_method("file") else null
		if layers == null:
			layers = Texture2DArray.new()
			var images: Array[Image] = []
			images.assign(read.call())
			# Scans of one place may come in two sizes. A stack of pictures has one: the smallest.
			var least: int = images.map(func(image): return image.get_width()).min()
			var same_fmt := images.all(func(image): return image.get_format() == images[0].get_format() and image.get_width() == least and image.get_height() == least)
			if not same_fmt:
				for image in images:
					if image.is_compressed(): image.decompress()
					if image.get_width() != least: image.resize(least, least, Image.INTERPOLATE_LANCZOS)
					image.convert(Image.FORMAT_RGB8)
					image.generate_mipmaps()
			if layers.create_from_images(images) != OK: continue
		_layers[key] = weakref(layers)
		tell({"diff": "anka_front_skin", "nor_gl": "anka_front_relief"}[part], layers)


func _picture(scans: RefCounted, name: String, part: String) -> Image:
	if scans.has_method("image"): return scans.image(name, part)
	var texture: Texture2D = scans._picture(name, part)
	return texture.get_image() if texture else null


## A palette with what it takes over from another.
static func palette_of(all: Dictionary, key: String) -> Dictionary:
	var own: Dictionary = all[key]
	return palette_of(all, own.like).merged(own, true) if own.has("like") else own


func _box(row: Dictionary) -> AABB:
	var low := Vector3(row.low[0], row.low[1], row.low[2])
	return AABB(low, Vector3(row.high[0], row.high[1], row.high[2]) - low)


func _instances(mesh: Mesh, buffer: PackedFloat32Array, box: AABB, material: Material) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = buffer.size() / FIELDS
	many.buffer = buffer
	many.custom_aabb = box
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.custom_aabb = box
	node.material_override = material
	return node


# What is always there, in tiles: a quad for each strip, the bodies on the roofs, the flat roofs.
func _far(flats: PackedFloat32Array, bits: Bits) -> void:
	var sheet := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3(1, 1, 0), Vector3.UP])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var tiles := {}
	for row in index.sections:
		var key := Vector2i(row.tile[0], row.tile[1])
		if not tiles.has(key): tiles[key] = []
		tiles[key].append(row)
	counted.tiles = tiles.size()
	for rows in tiles.values(): bits.add(func(): _tile(rows, sheet, flats))


func _tile(rows: Array, sheet: ArrayMesh, flats: PackedFloat32Array) -> void:
	var box := _box(rows[0])
	var strips := PackedFloat32Array()
	var bodies := {}
	var at := PackedVector3Array()
	var code := PackedVector2Array()
	for row in rows:
		box = box.merge(_box(row))
		strips.append_array(_records.slice(row.strips[0] * FIELDS, (row.strips[0] + row.strips[1]) * FIELDS))
		for run in _runs(row.blocks):
			var there: PackedFloat32Array = bodies.get(run[0], PackedFloat32Array())
			there.append_array(_records.slice(run[1] * FIELDS, run[2] * FIELDS))
			bodies[run[0]] = there
		for i in range(int(row.flats[0]) * 4, int(row.flats[0] + row.flats[1]) * 4, 4):
			at.append(Vector3(flats[i], flats[i + 1], flats[i + 2]))
			code.append(Vector2(flats[i + 3], 0))
	var closed := PackedFloat32Array()
	if apart:
		var open_ := PackedFloat32Array()
		for i in range(0, strips.size(), FIELDS):
			if _closed.has(int(strips[i + 12])): closed.append_array(strips.slice(i, i + FIELDS))
			else: open_.append_array(strips.slice(i, i + FIELDS))
		strips = open_
	for pair in [[strips, _shell], [closed, _blind]]:
		if pair[0].is_empty(): continue
		var wall := _instances(sheet, pair[0], box, pair[1])
		_strips.append(wall)
		add_child(wall)
		counted.far_triangles += pair[0].size() / FIELDS * 2
	for kind in bodies:
		_wear(_kinds[_worn[kind]])
		add_child(_instances(_kinds[_worn[kind]], bodies[kind], box, null))
		counted.far_triangles += bodies[kind].size() / FIELDS * _triangles(_worn[kind])
	if at.is_empty(): return
	var up := PackedVector3Array()
	up.resize(at.size())
	up.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_NORMAL] = up
	arrays[Mesh.ARRAY_TEX_UV] = code
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _deck
	add_child(node)
	counted.far_triangles += at.size() / 3


## Far houses throw the shadows of plain boxes, one quad for each wall, in place of one for each strip of windows: a tower has thousands of those. The walls come with the records, as high
## as they were built. Only records from before that need `outlines`, which streets/footing.gd has. Set `shade` first: nearer than that nothing changes.
func boxes(outlines := PackedFloat32Array(), foot := -0.5) -> void:
	var bits := Bits.new()
	begin_boxes(bits, outlines, foot)
	bits.all()


## The same a bit at a time.
func begin_boxes(bits: Bits, outlines := PackedFloat32Array(), foot := -0.5) -> void:
	# As high as they are drawn, which a place may know better than its map. Records from before that have the walls of the town alone.
	var row_ := 5 if _walls.is_empty() else 6
	if _walls: outlines = _walls
	_shadow_box.shader = load(HERE + "box.gdshader")
	_shadow_box.set_shader_parameter("anka_front_shade", shade)
	_more.append(_shadow_box)
	_boxed = true
	_grid.clear()
	var lowest := INF
	for row in index.get("sections", []): lowest = minf(lowest, row.low[1])
	for row in index.get("sections", []):
		for x in range(floori(row.low[0] / 64.0), floori(row.high[0] / 64.0) + 1):
			for z in range(floori(row.low[2] / 64.0), floori(row.high[2] / 64.0) + 1):
				if not _grid.has(Vector2i(x, z)): _grid[Vector2i(x, z)] = []
				_grid[Vector2i(x, z)].append(row)
	var by := {}
	for from in range(0, outlines.size(), row_ * 400): bits.add(func(): _lay_boxes(by, outlines, from, mini(from + row_ * 400, outlines.size()), row_, foot, lowest))
	bits.add(func():
		for part in by.values(): bits.add(func(): _stand_boxes(part))
		for node in _strips: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bits.add(func():
			_walls = PackedFloat32Array()
			_grid.clear()
			_strips.clear()))


func _lay_boxes(by: Dictionary, outlines: PackedFloat32Array, from: int, to: int, row_: int, foot: float, lowest: float) -> void:
	for i in range(from, to, row_):
		var under: float = foot if row_ == 5 else outlines[i + 5]
		var a := Vector2(outlines[i], outlines[i + 1])
		var b := Vector2(outlines[i + 2], outlines[i + 3])
		var middle := (a + b) * 0.5
		if not own.has_point(middle): continue
		var key := Vector2i(floori(middle.x / 384.0), floori(middle.y / 384.0))
		if not by.has(key): by[key] = [PackedVector3Array(), PackedVector2Array(), PackedInt32Array(), PackedVector2Array()]
		var part: Array = by[key]
		# Half a metre inside, or it would darken doors and balconies of the wall itself.
		var way := (b - a).normalized() * 0.5
		var in_ := Vector2(-way.y, way.x)
		var first: int = part[0].size()
		part[0].append_array([Vector3(a.x + in_.x, under, a.y + in_.y), Vector3(b.x + in_.x, under, b.y + in_.y), Vector3(b.x + in_.x, outlines[i + 4], b.y + in_.y), Vector3(a.x + in_.x, outlines[i + 4], a.y + in_.y)])
		# Over that height the cells of a wall leave it to the box, even near by. Where two sections meet on a slope the lower one counts, for a gap would let the sun through.
		var over := INF
		for row in _sections_at(a, b) if outlines[i + 4] > lowest + tall else []:
			if minf(a.x, b.x) <= row.high[0] and maxf(a.x, b.x) >= row.low[0] and minf(a.y, b.y) <= row.high[2] and maxf(a.y, b.y) >= row.low[2]: over = minf(over, row.low[1])
		for k in 4:
			part[1].append(middle)
			part[3].append(Vector2(over + tall if is_finite(over) and together else 1e6, 0.0))
		part[2].append_array([first, first + 1, first + 2, first, first + 2, first + 3])


func _stand_boxes(part: Array) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = part[0]
	arrays[Mesh.ARRAY_TEX_UV] = part[1]
	arrays[Mesh.ARRAY_TEX_UV2] = part[3]
	arrays[Mesh.ARRAY_INDEX] = part[2]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	_boxes.append(node)
	node.mesh = mesh
	node.material_override = _shadow_box
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(node)


# The sections that a wall may reach into.
func _sections_at(a: Vector2, b: Vector2) -> Array:
	var out := []
	for x in range(floori(minf(a.x, b.x) / 64.0), floori(maxf(a.x, b.x) / 64.0) + 1):
		for z in range(floori(minf(a.y, b.y) / 64.0), floori(maxf(a.y, b.y) / 64.0) + 1): out.append_array(_grid.get(Vector2i(x, z), []))
	return out


func _triangles(kind: int) -> int:
	var all := 0
	for i in _kinds[kind].get_surface_count(): all += _kinds[kind].surface_get_array_index_len(i) / 3
	return all


# Records lie sorted by kind: [kind, first, end] for each run.
func _runs(span: Array) -> Array:
	var out := []
	var end := int(span[0] + span[1])
	var i := int(span[0])
	while i < end:
		var kind := int(_records[i * FIELDS + 12])
		var j := i + 1
		while j < end and int(_records[j * FIELDS + 12]) == kind: j += 1
		out.append([kind, i, j])
		i = j
	return out


func _away(row: Dictionary, at: Vector3) -> float:
	return Vector2(maxf(maxf(row.low[0] - at.x, at.x - row.high[0]), 0.0), maxf(maxf(row.low[2] - at.z, at.z - row.high[2]), 0.0)).length()


## Builds the nearest missing section on another thread, one at a time, and lets go of far ones.
func follow(at: Vector3) -> void:
	_step(at)
	if _stale or (_spared and _moved(at)): _gather()


func _step(at: Vector3) -> void:
	if index.is_empty(): return
	if shade < near and at.distance_to(_shaded) > 3.0:
		_shaded = at
		for id in shown: _cast(shown[id])
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task): return
		_finish()
	elif at.distance_to(_looked) < 4.0: return
	for id in shown.keys():
		if _away(shown[id].row, at) > near * 1.25: _drop(id)
	var best := {}
	var least := near
	for row in index.get("sections", []):
		if shown.has(row.id): continue
		var d := _away(row, at)
		if d < least:
			least = d
			best = row
	_looked = Vector3.INF if best else at
	if best:
		_loading = best
		_task = Threads.loading(func(): _made = cells(best))


func _cast(one: Dictionary) -> void:
	if _spared: return
	var on := _away(one.row, _shaded) < shade + 4.0
	if together:
		if one.throws != on:
			one.throws = on
			for mesh in one.parts: _stale[mesh % HIGH] = true
		return
	for part in one.node.get_children(): part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func ready_far() -> bool:
	return _pending_roofs.is_empty() and not _pending_boxes


## Finish deferred far tiles & shadow boxes one phase per frame (called by Stretch.follow() when incremental).
func step_far() -> bool:
	if not _pending_roofs.is_empty():
		var r := _pending_roofs
		_pending_roofs = PackedFloat32Array()
		var bits := Bits.new()
		_far(r, bits)
		bits.all()
		return false
	if _pending_boxes:
		_pending_boxes = false
		boxes()
		return true
	return true


func queue_boxes() -> void:
	_pending_boxes = true


func fill(at: Vector3) -> void:
	while not ready_far(): step_far()
	while true:
		if _task >= 0: _finish()
		_step(at)
		if _task < 0: break
	if _stale or (_spared and _moved(at)): _gather()


## Every kind of cell once, too small to see, before `at` for two pictures. Call it behind a curtain: the shader of rails, say, is otherwise made when the first balcony comes near, and a browser stood still for 1.3 s in the middle of a street.
func rehearse(at: Vector3) -> void:
	if index.is_empty() or not is_inside_tree(): return
	var nothing := PackedFloat32Array()
	nothing.resize(FIELDS)
	var stood: Array[Node] = []
	# One of each shape of mesh and way to throw a shadow is what shaders differ by.
	var had := {}
	for mesh in _kinds:
		var parts := range(mesh.get_surface_count()).map(func(i): return mesh.surface_get_name(i))
		if had.has(parts): continue
		had[parts] = true
		_wear(mesh)
		var node := _instances(mesh, nothing, AABB(at - Vector3.ONE * 5.0, Vector3.ONE * 10.0), null)
		add_child(node)
		stood.append(node)
	# Not `frame_post_draw`: without a screen that never comes.
	for i in 3:
		if is_inside_tree(): await get_tree().process_frame
	for node in stood:
		if is_instance_valid(node): node.queue_free()


## A section's strips as cells: {mesh: buffer for a MultiMesh}, or stretches when `sparing` is enabled. Runs on any thread.
func cells(row: Dictionary) -> Dictionary:
	if _spared: return _spared_cells(row)
	var out := {}
	var upper: float = row.low[1] + tall if _boxed and together else INF
	for run in _runs(row.strips):
		var buffer := PackedFloat32Array()
		var tops := PackedFloat32Array()
		var at := 0
		for i in range(run[1], run[2]):
			var one := _records.slice(i * FIELDS, (i + 1) * FIELDS)
			var y := one[7]
			var high := one[17]
			var seed_ := one[19]
			# What stands over the strip stands over its last storey.
			var said := one[15]
			for storey in int(one[14]):
				one[7] = y + storey * high
				one[19] = fposmod(seed_ + storey * 0.61803, 1.0)
				one[15] = said if storey == int(one[14]) - 1 else float(int(said) & 255)
				if one[7] > upper: tops.append_array(one)
				else: buffer.append_array(one)
				at += FIELDS
		var mesh := _worn[run[0]]
		for k in 2:
			var some := tops if k else buffer
			if some.is_empty(): continue
			var key := mesh + HIGH * k
			if out.has(key): out[key].append_array(some)
			else: out[key] = some
	return out


func _finish() -> void:
	Threads.finish(_task)
	_task = -1
	_show()


func _show() -> void:
	if _spared:
		var all := 0
		for part: Dictionary in _made.values():
			for mesh in part.cells: all += part.cells[mesh].size() / FIELDS * _triangles(mesh % HIGH)
		shown[_loading.id] = {"walls": _made.values(), "row": _loading, "triangles": all}
		counted.near_triangles += all
		_stale[0] = true
		_made = {}
		return
	if together:
		var all := 0
		for mesh in _made: all += _made[mesh].size() / FIELDS * _triangles(mesh % HIGH)
		shown[_loading.id] = {"parts": _made, "row": _loading, "triangles": all, "box": _box(_loading), "throws": _away(_loading, _shaded) < shade + 4.0 if _shaded != Vector3.INF else true}
		counted.near_triangles += all
		for mesh in _made: _stale[mesh % HIGH] = true
		_made = {}
		return
	var node := Node3D.new()
	node.name = _loading.id
	var triangles := 0
	for kind in _made:
		var part := _instances(_kinds[kind], _made[kind], _box(_loading), null)
		var mesh := _kinds[kind]
		_wear(mesh)
		node.add_child(part)
		triangles += _made[kind].size() / FIELDS * _triangles(kind)
	add_child(node)
	shown[_loading.id] = {"node": node, "row": _loading, "triangles": triangles}
	if shade < near and _shaded != Vector3.INF: _cast(shown[_loading.id])
	counted.near_triangles += triangles
	counted.near_nodes += node.get_child_count()
	_made = {}


# One MultiMesh for each shape, and a second one for those that throw no shadows.
func _gather() -> void:
	if _spared:
		_gather_spared()
		return
	for mesh in _stale:
		for throws in [true, false]:
			var buffer := PackedFloat32Array()
			var box := AABB()
			for one in shown.values():
				for part in [mesh, mesh + HIGH]:
					if (one.throws and part == mesh) != throws or not one.parts.has(part): continue
					box = one.box if buffer.is_empty() else box.merge(one.box)
					buffer.append_array(one.parts[part])
			var key := Vector2i(mesh, int(throws))
			var node: MultiMeshInstance3D = _all.get(key)
			if node: node.visible = not buffer.is_empty()
			if buffer.is_empty(): continue
			if node == null:
				node = _instances(_kinds[mesh], buffer, box, null)
				_wear(_kinds[mesh])
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if throws else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(node)
				_all[key] = node
				continue
			# Room for more is made in steps, or every step would ask the card for new memory.
			var many := node.multimesh
			var count := buffer.size() / FIELDS
			if many.instance_count < count or many.instance_count > count * 2 + 64: many.instance_count = count + count / 4 + 8
			buffer.resize(many.instance_count * FIELDS)
			many.buffer = buffer
			many.visible_instance_count = count
			many.custom_aabb = box
			node.custom_aabb = box
	_stale.clear()
	counted.near_nodes = _all.values().filter(func(n): return n.visible).size()


func _drop(id: String) -> void:
	counted.near_triangles -= shown[id].triangles
	if _spared:
		shown.erase(id)
		_stale[0] = true
		return
	if together:
		for mesh in shown[id].parts: _stale[mesh % HIGH] = true
		shown.erase(id)
		return
	counted.near_nodes -= shown[id].node.get_child_count()
	shown[id].node.queue_free()
	shown.erase(id)


# Stretches of wall facing one way for `sparing` frustum/backface culling. Runs on any thread.
func _spared_cells(row: Dictionary) -> Dictionary:
	var out := {}
	var upper: float = row.low[1] + tall if _boxed else INF
	var ends := _ends(row)
	for i in range(int(row.strips[0]), int(row.strips[0] + row.strips[1])):
		var one := _records.slice(i * FIELDS, (i + 1) * FIELDS)
		var right := Vector2(one[0], one[8])
		var face := Vector2(one[2], one[10])
		var middle := Vector2(one[3], one[11]) + right * one[16] * 0.5
		var corner := not _goes_on(ends, one, true) or not _goes_on(ends, one, false)
		var key := Vector4i(roundi(face.angle() / 0.17), floori(middle.dot(right) / _APART), floori(middle.dot(face) / 6.0), int(corner))
		var part: Dictionary = out.get(key, {})
		if part.is_empty():
			part = {"cells": {}, "strips": PackedFloat32Array(), "low": Vector3.INF, "high": -Vector3.INF, "face": face, "before": INF, "corner": corner}
			out[key] = part
		part.strips.append_array(one)
		part.before = minf(part.before, middle.dot(part.face))
		var half := Vector3(absf(right.x), 0, absf(right.y)) * one[16] * 0.5 + Vector3.ONE * 2.0
		part.low = part.low.min(Vector3(middle.x, one[7], middle.y) - half)
		part.high = part.high.max(Vector3(middle.x, one[7] + one[14] * one[17], middle.y) + half)
		var y := one[7]
		var seed_ := one[19]
		var said := int(one[15])
		var mesh := _worn[int(one[12])]
		for storey in int(one[14]):
			one[7] = y + storey * one[17]
			one[19] = fposmod(seed_ + storey * 0.61803, 1.0)
			one[15] = said if storey == int(one[14]) - 1 else said & 255
			var at := mesh + (HIGH if one[7] > upper else 0)
			var rows: PackedFloat32Array = part.cells.get(at, PackedFloat32Array())
			rows.append_array(one)
			part.cells[at] = rows
	return out


func _ends(row: Dictionary) -> Dictionary:
	var ends := {}
	for i in range(int(row.strips[0]), int(row.strips[0] + row.strips[1])):
		var at := i * FIELDS
		var foot := Vector2(_records[at + 3], _records[at + 11])
		for last in [false, true]:
			var key := Vector2i(((foot + Vector2(_records[at], _records[at + 8]) * _records[at + 16] * float(last)) * 2.0).round())
			if not ends.has(key): ends[key] = []
			ends[key].append([last, Vector2(_records[at + 2], _records[at + 10])])
	return ends


static func _goes_on(ends: Dictionary, one: PackedFloat32Array, first: bool) -> bool:
	var key := Vector2i(((Vector2(one[3], one[11]) + Vector2(one[0], one[8]) * one[16] * float(not first)) * 2.0).round())
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			for other in ends.get(key + Vector2i(x, y), []):
				if other[0] == first and other[1].dot(Vector2(one[2], one[10])) > 0.995: return true
	return false


func _lens() -> Camera3D:
	if watched == null or not watched.is_inside_tree(): return null
	if watched is Camera3D: return watched as Camera3D
	return watched.get_viewport().get_camera_3d()


func _moved(at: Vector3) -> bool:
	if index.is_empty(): return false
	var lens := _lens()
	if lens == null: return at.distance_to(_stood) > _STEP
	return lens.global_position.distance_to(_stood) > _STEP or lens.global_basis.z.dot(_ahead) < _TURN or absf(_open(lens) - _wide) > 0.05


func _open(lens: Camera3D) -> float:
	var size := lens.get_viewport().get_visible_rect().size
	var up := tan(deg_to_rad(lens.fov) * 0.5)
	var across := up * size.x / maxf(size.y, 1.0)
	var pitch := asin(clampf(absf(lens.global_basis.z.y), 0.0, 1.0))
	var level := cos(pitch) - up * sin(pitch)
	return PI if level < 0.15 else atan(across / level)


func _gather_spared() -> void:
	_stale.clear()
	var lens := _lens()
	var eye := lens.global_position if lens else _shaded if _shaded.is_finite() else Vector3.ZERO
	_stood = eye
	_ahead = lens.global_basis.z if lens else Vector3.ZERO
	_wide = _open(lens) if lens else PI
	var all_round := _wide + _SPARE > PI * 0.48
	var way := -Vector2(_ahead.x, _ahead.z).normalized()
	var left := way.rotated(PI * 0.5 - _wide - _SPARE)
	var right := way.rotated(_wide + _SPARE - PI * 0.5)
	var at := Vector2(eye.x, eye.z)
	var seen := {}
	var dark := {}
	var flat := PackedFloat32Array()
	var box := AABB(eye, Vector3.ZERO)
	for one in shown.values():
		for wall: Dictionary in one.walls:
			var low: Vector3 = wall.low
			var high: Vector3 = wall.high
			var away := Vector2(maxf(maxf(low.x - at.x, at.x - high.x), 0.0), maxf(maxf(low.z - at.y, at.y - high.z), 0.0)).length()
			if sparing and away > near + _STEP: continue
			box = box.merge(AABB(low, high - low))
			if away < shade + _STEP:
				for mesh: int in wall.cells: if mesh < HIGH: _put_spared(dark, mesh, wall)
			var middle := Vector2(low.x + high.x, low.z + high.z) * 0.5 - at
			var reach := Vector2(high.x - low.x, high.z - low.z).length() * 0.5 + _STEP
			if sparing and (not wall.corner and at.dot(wall.face) - wall.before < -_BEHIND - _STEP or not all_round and (middle.dot(left) < -reach or middle.dot(right) < -reach)):
				flat.append_array(wall.strips)
			else:
				for mesh: int in wall.cells: _put_spared(seen, mesh, wall)
	_lay_spared(_seen_nodes, seen, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_lay_spared(_shade_nodes, dark, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	if _flat.shader:
		if _flats == null and flat.size():
			_flats = _instances(_strip_quad(), flat, box, _flat)
			_flats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_flats)
		elif _flats:
			_fill_spared(_flats, flat, box)
	counted.near_nodes = (_seen_nodes.values() + _shade_nodes.values()).filter(func(n): return n.visible).size()


static func _put_spared(into: Dictionary, mesh: int, wall: Dictionary) -> void:
	var kind := mesh % HIGH
	if not into.has(kind): into[kind] = []
	into[kind].append([wall.cells[mesh], wall])


func _lay_spared(nodes: Dictionary, rows: Dictionary, shade_: GeometryInstance3D.ShadowCastingSetting) -> void:
	for mesh in nodes: if not rows.has(mesh): nodes[mesh].visible = false
	for mesh: int in rows:
		var buffer := PackedFloat32Array()
		var low := Vector3.INF
		var high := -Vector3.INF
		for pair in rows[mesh]:
			buffer.append_array(pair[0])
			low = low.min(pair[1].low)
			high = high.max(pair[1].high)
		var box := AABB(low, high - low)
		if nodes.has(mesh): _fill_spared(nodes[mesh], buffer, box)
		else:
			_wear(_kinds[mesh])
			nodes[mesh] = _instances(_kinds[mesh], buffer, box, null)
			nodes[mesh].cast_shadow = shade_
			add_child(nodes[mesh])


func _fill_spared(node: MultiMeshInstance3D, buffer: PackedFloat32Array, box: AABB) -> void:
	node.visible = not buffer.is_empty()
	if buffer.is_empty(): return
	var many := node.multimesh
	var count := buffer.size() / FIELDS
	if many.instance_count < count: many.instance_count = count + count / 2 + 8
	buffer.resize(many.instance_count * FIELDS)
	many.buffer = buffer
	many.visible_instance_count = count
	many.custom_aabb = box
	node.custom_aabb = box


static func _strip_quad() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3(1, 1, 0), Vector3.UP])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

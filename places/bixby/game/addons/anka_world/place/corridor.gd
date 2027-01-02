extends Node3D
## Generic parcelled street-corridor streamer and optional coastal bay/sea layer
## for mounted place packages (`facts.corridor` in `data/place.json`).
##
## Dresses a `streets/town.gd` with aerial-coloured road sheets (`streets/sheet.gd`),
## streams kerbside streets (`kerbside/street.gd`), signals (`streets/signals.gd`),
## facade blocks (`fronts/fronts.gd`), laser-measured house meshes (`architecture/homes.gd`),
## coastal bluffs (`streets/bank.gd`), street trees/shrubs/hedges/turf, and an optional
## coastal bay/sea (`water/sea.gd`) — all driven from package data without place names.

const Place := preload("../place.gd")
const Pictures := preload("../pictures.gd")
const Sheet := preload("../streets/sheet.gd")
const Fronts := preload("../fronts/fronts.gd")
const Homes := preload("../architecture/homes.gd")
const Thicket := preload("../planting/thicket.gd")
const Hedges := preload("../planting/hedges.gd")
const Turf := preload("../planting/turf.gd")
const Growth := preload("../planting/growth.gd")
const Street := preload("../kerbside/street.gd")
const Signals := preload("../streets/signals.gd")
const Cycle := preload("../streets/signal_cycle.gd")
const Bank := preload("../streets/bank.gd")
const Sea := preload("../water/sea.gd")
const Bits := preload("../display/bits.gd")
const Glb := preload("../display/glb_meshes.gd")
const Simple := preload("../display/simple.gd")

const PACE := 4.0

var sheet: Sheet
var parts: Array = []
var trees: Thicket
var shrubs: Thicket
var hedges: Hedges
var turf: Turf
var sea: Sea
var shore := {}

var _id := ""
var _cfg := {}
var _footing
var _bluff: Bank.Heights
var _scans := {}
var _stucco_diff: Texture2D
var _stucco_norm: Texture2D
var _stucco_scale := 1.7
var _stucco_tone := Color(0.934, 0.934, 0.934)
var _bluff_dir := ""
var _bluff_stretch := ""
var _root_dir := ""
var _street_prefix := ""
var _houses_prefix := ""
var _homes_prefix := ""
var _homes_seen := 340.0
var _shows := 0.0
var _rig: Node
var _lit := Vector3.INF
var _coast_cfg := {}
var _coast_dir := ""
var _coast_node: Node3D
var _coast_bits := Bits.new()
var _coast_begun := false
var _saved_far := 0.0
var _far_camera: Camera3D
var _plants_enabled := true
var _coast_enabled := true
var _cheap := false


class _RoofScans extends RefCounted:
	var files := {}

	func has(scan_name: String) -> bool:
		return files.has(scan_name)

	func image(scan_name: String, part_name: String) -> Image:
		var pair: Array = files.get(scan_name, [])
		if pair.size() < 2: return null
		var path: String = pair[0] if part_name == "diff" else pair[1]
		if path.is_empty() or not FileAccess.file_exists(path): return null
		return Pictures.load_image(path, false)


class _Soil extends RefCounted:
	var footing
	var bluff: Bank.Heights

	func height_at(x: float, z: float) -> float:
		var y: float = bluff.height_at(x, z) if bluff else NAN
		return footing.base(x, z) + footing.kerb if is_nan(y) else y


class _StagingFooting extends RefCounted:
	var target
	var kerb := 0.15
	var record := true
	var _posts := []
	var _walls := []
	var _boxes := []

	func _init(footing, should_record := true) -> void:
		target = footing
		record = should_record
		if footing != null: kerb = footing.kerb

	func base(x: float, z: float) -> float:
		return target.base(x, z) if target != null else 0.0

	func floor_height_at(at: Vector3) -> float:
		return target.floor_height_at(at) if target != null else 0.0

	func ride(pose: Transform3D, axles: float, width: float) -> Transform3D:
		return target.ride(pose, axles, width) if target != null else pose

	func add_posts(rows: Array) -> void:
		if record and not rows.is_empty(): _posts.append_array(rows)

	func add_walls(rows: Array) -> void:
		if record and not rows.is_empty(): _walls.append_array(rows)

	func add_boxes(rows: Array) -> void:
		if record and not rows.is_empty(): _boxes.append_array(rows)

	func commit(bits: Bits) -> void:
		if not record or target == null: return
		if not _posts.is_empty():
			var ps := _posts
			bits.add(func(): target.add_posts(ps))
		if not _walls.is_empty():
			bits.each(_walls, 120, func(some): target.add_walls(some))
		if not _boxes.is_empty():
			var bs := _boxes
			bits.add(func(): target.add_boxes(bs))
		_posts = []
		_walls = []
		_boxes = []


class _Part extends RefCounted:
	var of
	var word := ""
	var way := PackedVector2Array()
	var brings: Array = []
	var comes := 430.0
	var goes := 700.0
	var houses: Fronts
	var homes: Homes
	var things: Street
	var signals: Signals
	var bank: Bank
	var bits := Bits.new()
	var begun := false
	var _block := {}
	var _cycles := {}
	var _staged: _StagingFooting
	var _walled := false

	func folder(prefix: String) -> String:
		return of._root_dir.path_join(prefix + word)

	func away(eye: Vector3) -> float:
		var out := INF
		for p in way: out = minf(out, p.distance_squared_to(Vector2(eye.x, eye.z)))
		return sqrt(out)

	func whole() -> bool:
		return begun and bits.empty()

	func grow(ms := PACE) -> void:
		if whole(): return
		if not begun:
			begun = true
			_staged = _StagingFooting.new(of._footing, not _walled) if of._footing != null else null
			for step_fn: Callable in [_put_bank, _put_things, _put_signals, _put_homes, _put_houses, _put_boxes, _put_commit, _put_done]:
				bits.add(step_fn)
		if ms == INF: bits.all()
		else: bits.more(ms)

	func shut() -> void:
		if houses: houses.release_memory()
		for one in [houses, homes, things, signals, bank]:
			if is_instance_valid(one):
				if one.get_parent(): one.get_parent().remove_child(one)
				one.free()
		houses = null
		homes = null
		things = null
		signals = null
		bank = null
		_block = {}
		_cycles = {}
		_staged = null
		bits.drop()
		begun = false

	func _put_bank() -> void:
		if word != of._bluff_stretch or of._bluff == null or of._bluff_dir.is_empty(): return
		if not FileAccess.file_exists(of._bluff_dir.path_join("bank.bin")): return
		bank = Bank.new()
		of.add_child(bank)
		var b_opts := {}
		if of._scans.has("grain"): b_opts["grain"] = of._scans["grain"]
		if of._scans.has("means"): b_opts["mean"] = of._scans["means"].x
		if not bank.begin(of._bluff_dir, _staged, b_opts, bits, of._bluff):
			bank.queue_free()
			bank = null

	func _put_things() -> void:
		if of._street_prefix.is_empty() or not (of._street_prefix in brings): return
		var dir := folder(of._street_prefix)
		if not FileAccess.file_exists(dir.path_join("street.json")): return
		things = Street.new()
		things.reach = 300.0
		of.add_child(things)
		if not things.begin(dir, _staged, bits):
			things.queue_free()
			things = null
			return
		var bpath := dir.path_join("block.json")
		if FileAccess.file_exists(bpath):
			var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(bpath))
			if read is Dictionary: _block = read

	func _put_signals() -> void:
		if _block.is_empty() or not (_block.get("signals") is Array) or things == null: return
		var footing = _staged if _staged != null else of._footing
		signals = Signals.new()
		signals.glass = things.glass
		of.add_child(signals)
		var rows := []
		for one in _block.signals:
			var heads := [float(one.arm) - 0.35]
			if float(one.arm) > 9.0: heads.append(float(one.arm) - 3.9)
			var foot := Vector3(float(one.at[0]), footing.base(float(one.at[0]), float(one.at[1])) + footing.kerb, float(one.at[1]))
			rows.append({
				"at": Transform3D(Basis(Vector3.UP, atan2(-float(one.to[0]), -float(one.to[1]))), foot),
				"id": "%s/%d" % [str(one.id), int(one.group)],
				"arm": float(one.arm),
				"lamp": float(one.lamp),
				"heads": heads,
				"beside": [0.0],
				"walk": [0.0],
				"button": 90.0,
			})
			if not _cycles.has(one.id):
				_cycles[one.id] = Cycle.new([Cycle.turn(15.6, 17.0, 26.0), Cycle.turn(11.2, 21.0, 14.0)], 17.0 * _cycles.size())
		signals.begin(rows, bits)
		if _walled or _staged == null: return
		bits.add(func(): _staged.add_posts(signals.posts.map(func(post): return [post[0].x, post[0].z, post[1] * 2.0])))
		if _block.get("walls") is Array:
			bits.each(_block.walls, 60, func(some): _staged.add_walls(some.map(func(w):
				var soil: float = of.soil_at(footing, float(w[0]), float(w[1]))
				return [float(w[0]), float(w[1]), float(w[2]), float(w[3]), soil + float(w[4]), soil - 1.0])))

	func _put_homes() -> void:
		if of._homes_prefix.is_empty() or not (of._homes_prefix in brings): return
		var dir := folder(of._homes_prefix)
		var gpath := dir.path_join("homes.glb.bin")
		if not FileAccess.file_exists(gpath): return
		var file := FileAccess.open(gpath, FileAccess.READ)
		if file == null or file.get_length() < 20 or file.get_32() != 0x46546c67 or file.get_32() != 2 or file.get_32() != file.get_length():
			if file != null: file.close()
			return
		file.close()
		homes = Homes.new()
		homes.reach = of._homes_seen
		if of._stucco_diff != null and of._stucco_norm != null:
			homes.stucco(of._stucco_diff, of._stucco_norm, of._stucco_scale, of._stucco_tone)
		of.add_child(homes)
		if not homes.begin(dir, bits, _staged):
			homes.queue_free()
			homes = null

	func _put_houses() -> void:
		if of._houses_prefix.is_empty() or not (of._houses_prefix in brings): return
		var dir := folder(of._houses_prefix)
		if not FileAccess.file_exists(dir.path_join("index.json")): return
		var styles: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("styles.json")))
		if not (styles is Dictionary): return
		houses = Fronts.new()
		houses.together = true
		houses.near = 60.0
		houses.shade = 45.0
		houses.plain = true
		of.add_child(houses)
		var roof_scans = of._make_roof_scans() if DisplayServer.get_name() != "headless" else null
		if houses.begin(styles, dir, roof_scans, bits):
			bits.add(_put_signs)
			bits.add(func(): of._shine_part(self))
		else:
			houses.queue_free()
			houses = null

	func _put_signs() -> void:
		if houses == null: return
		var spath := folder(of._houses_prefix).path_join("signs.bin")
		if not FileAccess.file_exists(spath): return
		var picture := Image.new()
		if picture.load_webp_from_buffer(FileAccess.get_file_as_bytes(spath)) != OK: return
		picture.generate_mipmaps()
		houses.written(ImageTexture.create_from_image(picture), picture.get_height() * 8 / picture.get_width())

	func _put_boxes() -> void:
		if houses == null: return
		houses.begin_boxes(bits)
		houses.lie()

	func _put_commit() -> void:
		if _staged != null:
			_staged.commit(bits)

	func _put_done() -> void:
		_walled = true
		_staged = null
		_block = {}
		of._shine_part(self)

	func change(at: float) -> void:
		if signals == null or not whole(): return
		for sid in _cycles:
			var now: Array = _cycles[sid].at(at)
			for k in now.size():
				signals.show_as("%s/%d" % [str(sid), k], now[k].lamp, now[k].walk, now[k].hand, now[k].left)


func _exit_tree() -> void:
	teardown()


static func soil_at(footing, x: float, z: float) -> float:
	return footing.base(x, z) + footing.kerb


func setup(place_id: String, town: Node3D, cfg: Dictionary, opts: Dictionary = {}) -> bool:
	teardown()
	if town == null or not (cfg is Dictionary) or cfg.is_empty(): return false
	_id = place_id
	_cfg = cfg.duplicate(true)
	_footing = town.footing
	_plants_enabled = bool(opts.get("plants", true))
	_coast_enabled = bool(opts.get("coast", true))
	_cheap = bool(opts.get("cheap", false))

	var streets_dir := Place.ref(place_id, str(cfg.get("streets", "")))
	if streets_dir.is_empty() or not DirAccess.dir_exists_absolute(streets_dir):
		return false

	_root_dir = Place.ref(place_id, str(cfg.get("root", "data")))
	_street_prefix = str(cfg.get("street_prefix", ""))
	_houses_prefix = str(cfg.get("houses_prefix", ""))
	_homes_prefix = str(cfg.get("homes_prefix", ""))
	_bluff_dir = Place.ref(place_id, str(cfg.get("bluff", ""))) if cfg.has("bluff") else ""
	_bluff_stretch = str(cfg.get("bluff_stretch", ""))
	_homes_seen = float(cfg.get("homes_seen", 340.0))

	_load_scans(cfg.get("scans", {}))

	sheet = Sheet.new()
	sheet.gardens = streets_dir
	var tints_cfg = cfg.get("tints", {})
	if tints_cfg is Dictionary:
		for k in tints_cfg:
			var v = tints_cfg[k]
			if v is String and Sheet.TINTS.has(v):
				sheet.tints[str(k)] = Sheet.TINTS[v]
			elif v is Array and v.size() >= 2 and v[1] is Array and v[1].size() >= 3:
				sheet.tints[str(k)] = [int(v[0]), Color(float(v[1][0]), float(v[1][1]), float(v[1][2]))]
	sheet.dress(town, _scans)

	if FileAccess.file_exists(streets_dir.path_join("bank.json")):
		_bluff = Bank.Heights.read(streets_dir)

	if _plants_enabled and cfg.has("plants"):
		var pdir := Place.ref(place_id, str(cfg.plants))
		if not pdir.is_empty() and FileAccess.file_exists(pdir.path_join("planting.json")):
			_plant(pdir)

	if not _cheap and _plants_enabled and cfg.get("turf") is Dictionary:
		var tc: Dictionary = cfg.turf
		turf = Turf.new()
		add_child(turf)
		var low_a: Array = tc.get("low", [0.205, 0.285, 0.11])
		var high_a: Array = tc.get("high", [0.43, 0.52, 0.23])
		turf.setup(sheet.yard, town.plan.section, 1.0, func(x, z): return soil_at(_footing, x, z), {
			"low": Color(float(low_a[0]), float(low_a[1]), float(low_a[2])),
			"high": Color(float(high_a[0]), float(high_a[1]), float(high_a[2])),
		})

	if _coast_enabled and cfg.get("coast") is Dictionary and cfg.coast.has("folder"):
		var cdir := Place.ref(place_id, str(cfg.coast.folder))
		if not cdir.is_empty() and FileAccess.file_exists(cdir.path_join("sea.json")):
			_coast_cfg = cfg.coast.duplicate(true)
			_coast_dir = cdir
			_coast_node = Node3D.new()
			_coast_node.name = "coast"
			_coast_node.visible = false
			add_child(_coast_node)

	var comes := float(cfg.get("comes", 430.0))
	var goes := float(cfg.get("goes", 700.0))
	var ways_path := streets_dir.path_join("ways.json")
	if FileAccess.file_exists(ways_path):
		var ways: Variant = JSON.parse_string(FileAccess.get_file_as_string(ways_path))
		if ways is Dictionary:
			for wname in ways:
				var brings := []
				if not _street_prefix.is_empty() and DirAccess.dir_exists_absolute(_root_dir.path_join(_street_prefix + str(wname))):
					brings.append(_street_prefix)
				if not _houses_prefix.is_empty() and DirAccess.dir_exists_absolute(_root_dir.path_join(_houses_prefix + str(wname))):
					brings.append(_houses_prefix)
				if brings.is_empty(): continue
				var part := _Part.new()
				part.of = self
				part.word = str(wname)
				part.brings = brings
				part.comes = comes
				part.goes = goes
				for p in ways[wname]:
					part.way.append(Vector2(float(p[0]), float(p[1])))
				parts.append(part)

	var homes_path := streets_dir.path_join("homes.json")
	if not _homes_prefix.is_empty() and FileAccess.file_exists(homes_path):
		var hways: Variant = JSON.parse_string(FileAccess.get_file_as_string(homes_path))
		if hways is Dictionary:
			var h_come := float(cfg.get("homes_come", 400.0))
			var h_go := float(cfg.get("homes_go", 440.0))
			for hname in hways:
				var hdir := _root_dir.path_join(_homes_prefix + str(hname))
				if not FileAccess.file_exists(hdir.path_join("homes.glb.bin")): continue
				var part := _Part.new()
				part.of = self
				part.word = str(hname)
				part.brings = [_homes_prefix]
				part.comes = h_come
				part.goes = h_go
				for p in hways[hname]:
					part.way.append(Vector2(float(p[0]), float(p[1])))
				parts.append(part)
	return true


func _load_scans(raw: Variant) -> void:
	_scans = {}
	_stucco_diff = null
	_stucco_norm = null
	if not (raw is Dictionary): return
	for key in ["grain", "relief", "slab", "cracks"]:
		if raw.has(key):
			var p := Place.ref(_id, str(raw[key]))
			if not p.is_empty() and FileAccess.file_exists(p):
				var tex := Pictures.load_texture(p, key != "relief")
				if tex != null: _scans[key] = tex
	if raw.has("rim"): _scans["rim"] = float(raw.rim)
	if raw.get("means") is Array and raw.means.size() >= 3:
		_scans["means"] = Vector3(float(raw.means[0]), float(raw.means[1]), float(raw.means[2]))
	if raw.has("stucco"):
		var sp := Place.ref(_id, str(raw.stucco))
		if not sp.is_empty() and FileAccess.file_exists(sp):
			_stucco_diff = Pictures.load_texture(sp, true)
	if raw.has("stucco_n"):
		var sn := Place.ref(_id, str(raw.stucco_n))
		if not sn.is_empty() and FileAccess.file_exists(sn):
			_stucco_norm = Pictures.load_texture(sn, false)
	_stucco_scale = float(raw.get("stucco_scale", 1.7))
	if raw.get("stucco_tone") is Array and raw.stucco_tone.size() >= 3:
		_stucco_tone = Color(float(raw.stucco_tone[0]), float(raw.stucco_tone[1]), float(raw.stucco_tone[2]))


func _make_roof_scans() -> _RoofScans:
	var raw: Variant = _cfg.get("scans", {})
	if not (raw is Dictionary) or not raw.has("shingle") or not raw.has("shingle_n"): return null
	var dpath := Place.ref(_id, str(raw.shingle))
	var npath := Place.ref(_id, str(raw.shingle_n))
	if dpath.is_empty() or npath.is_empty(): return null
	var out := _RoofScans.new()
	out.files = {"shingle": [dpath, npath]}
	return out


func _plant(pdir: String) -> void:
	var soil := _Soil.new()
	soil.footing = _footing
	soil.bluff = _bluff
	var standing: Growth
	var layers := [
		["trees", "trees", {"near": 17.0, "mid": 62.0, "far": 420.0, "tile": 64.0, "level": 0.12, "shade": 34.0}],
		["low", "scrub", {"near": 11.0, "mid": 34.0, "far": 110.0, "tile": 64.0, "level": 0.3}],
	]
	for spec in layers:
		var fname: String = spec[0]
		var jpath := pdir.path_join(fname + ".json")
		if not FileAccess.file_exists(jpath): continue
		var g := Growth.new()
		if not g.open(jpath, soil): continue
		var many := Thicket.new()
		add_child(many)
		var prof: Dictionary = {"scene_fog": true, "breeze": 0.07, "tasks": 2, "mid_shadows": false}.merged(spec[2])
		if not many.open(pdir, prof):
			many.queue_free()
			continue
		many.take(g, spec[1], g.tall if fname == "trees" else g.low)
		if fname == "trees":
			trees = many
			standing = g
		else:
			shrubs = many
	var hpath := pdir.path_join("hedges.json")
	var rows: Array = []
	if FileAccess.file_exists(hpath):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(hpath))
		if parsed is Array: rows = parsed
	if standing != null and _footing != null:
		_root_plants(_footing, standing, rows)
	if not rows.is_empty():
		hedges = Hedges.new()
		add_child(hedges)
		if hedges.open(pdir, {"near": 13.0, "band": 4.0, "shade": 26.0, "far": 130.0, "twigs": 16.0}):
			for one in rows:
				var line := PackedVector3Array()
				for p in one.line:
					line.append(Vector3(float(p[0]), soil.height_at(float(p[0]), float(p[1])), float(p[1])))
				hedges.note("hedge", line, PackedFloat32Array(one.wide), PackedFloat32Array(one.high), Color(float(one.tone[0]), float(one.tone[1]), float(one.tone[2])))
		else:
			hedges.queue_free()
			hedges = null


func _root_plants(footing, growth: Growth, hedges_rows: Array) -> void:
	var trunks := []
	for i in range(0, growth._trees.size(), growth.TREE):
		var tall: float = growth._trees[i + 2]
		trunks.append([growth._trees[i], growth._trees[i + 1], clampf(tall * 0.029, 0.12, 0.75)])
	if not trunks.is_empty(): footing.add_posts(trunks)
	var rows := []
	for one in hedges_rows:
		var ring := PackedVector2Array()
		for side in [1.0, -1.0]:
			var edge := PackedVector2Array()
			for i in one.line.size():
				var at := Vector2(float(one.line[i][0]), float(one.line[i][1]))
				var before: Array = one.line[maxi(i - 1, 0)]
				var after: Array = one.line[mini(i + 1, one.line.size() - 1)]
				var way := Vector2(float(after[0]) - float(before[0]), float(after[1]) - float(before[1])).normalized()
				edge.append(at + way.orthogonal() * side * float(one.wide[i]) * 0.42)
			if side < 0.0: edge.reverse()
			ring.append_array(edge)
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			var low := soil_at(footing, a.x, a.y)
			rows.append([a.x, a.y, b.x, b.y, low + float(one.high.max()), low - 1.0])
	if not rows.is_empty(): footing.add_walls(rows)


func _begin_coast() -> void:
	if _coast_begun or _coast_node == null or _coast_dir.is_empty(): return
	_coast_begun = true
	var told: Variant = JSON.parse_string(FileAccess.get_file_as_string(_coast_dir.path_join("sea.json")))
	if not (told is Dictionary): return
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.roughness = 0.95
	look.metallic_specular = 0.15
	var paint: Material = Simple.tinted(look)
	var gpath := _coast_dir.path_join("sea.glb.bin")
	if FileAccess.file_exists(gpath):
		var file := Glb.open(gpath)
		if file != null:
			for i in file.count:
				_coast_bits.add(func():
					var mesh := ArrayMesh.new()
					for part in file.surfaces(i):
						mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part[1])
						mesh.surface_set_material(mesh.get_surface_count() - 1, paint)
					var node := MeshInstance3D.new()
					node.mesh = mesh
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					_coast_node.add_child(node))
	Sea.ahead(_coast_bits)
	_coast_bits.add(func():
		var bpath := _coast_dir.path_join("bed.bin")
		if not FileAccess.file_exists(bpath): return
		var raw := FileAccess.get_file_as_bytes(bpath).decompress(int(told.bytes), FileAccess.COMPRESSION_DEFLATE)
		var bed := Image.create_from_data(int(told.columns), int(told.rows), false, Image.FORMAT_RH, raw)
		sea = Sea.new()
		_coast_node.add_child(sea)
		sea.setup(float(told.level), ImageTexture.create_from_image(bed), Rect2(float(told.at[0]), float(told.at[1]), float(told.columns) * float(told.cell), float(told.rows) * float(told.cell)))
		var tint_d := {}
		for k in ["fades", "deep", "sand", "white"]:
			if _coast_cfg.has(k): tint_d[k] = _coast_cfg[k]
		if not tint_d.is_empty(): sea.tint(tint_d)
		var wind := float(_coast_cfg.get("wind", 4.0))
		var way_a: Array = _coast_cfg.get("way", [0.9, -0.45])
		var sw_a: Array = _coast_cfg.get("swell", [0.8, 110.0])
		sea.blow(wind, Vector2(float(way_a[0]), float(way_a[1])), float(sw_a[0]), float(sw_a[1]))
		var spath := _coast_dir.path_join("shore.json")
		if FileAccess.file_exists(spath):
			var sh: Variant = JSON.parse_string(FileAccess.get_file_as_string(spath))
			if sh is Dictionary: shore = sh)


func _leave_coast() -> void:
	if _coast_node != null:
		for child in _coast_node.get_children():
			_coast_node.remove_child(child)
			child.free()
		_coast_node.visible = false
	sea = null
	shore = {}
	_coast_bits.drop()
	_coast_begun = false
	if _saved_far > 0.0 and is_instance_valid(_far_camera):
		_far_camera.far = _saved_far
	_saved_far = 0.0
	_far_camera = null


func _follow_coast(eye: Vector3, camera: Camera3D, dt: float, sync := false) -> void:
	if _coast_node == null or _coast_cfg.is_empty(): return
	var comes := float(_coast_cfg.get("comes", -2650.0))
	var begins := float(_coast_cfg.get("begins", -2420.0))
	var goes := float(_coast_cfg.get("goes", -2300.0))
	var far_m := float(_coast_cfg.get("far", 60000.0))
	if eye.x < (comes if sync else begins) and not _coast_begun:
		_begin_coast()
	elif _coast_begun and eye.x > goes:
		_leave_coast()
		return
	if _coast_begun:
		if sync: _coast_bits.all()
		else: _coast_bits.more(3.0)
	_coast_node.visible = _coast_begun and _coast_bits.empty() and eye.x < comes + 40.0
	if not _coast_node.visible or sea == null: return
	if camera != null and camera.far < far_m:
		_saved_far = camera.far
		_far_camera = camera
		camera.far = far_m
	sea.show_at(dt, camera.global_position if camera != null else to_global(eye))


func fill(eye: Vector3, camera: Camera3D = null) -> void:
	for one in [trees, shrubs, hedges]:
		if one: one.fill(eye)
	if turf: turf.fill(eye)
	_follow_coast(eye, camera, 0.0, true)
	for part in parts:
		var far: float = part.away(eye)
		if far > part.comes:
			if part.begun and far > part.goes: part.shut()
			continue
		part.grow(INF)
		if part.houses: part.houses.fill(eye)


func step(dt: float, eye: Vector3, camera: Camera3D = null) -> void:
	if trees: trees.follow(eye)
	if shrubs: shrubs.follow(eye)
	if hedges: hedges.follow(eye)
	if turf: turf.follow(eye)
	var grew := false
	for part in parts:
		var far: float = part.away(eye)
		if part.begun and far > part.goes:
			part.shut()
		elif not grew and not part.whole() and (part.begun or far < part.comes):
			part.grow(PACE)
			grew = true
		if part.whole() and part.houses:
			part.houses.follow(eye)
	_follow_coast(eye, camera, dt, false)
	_shows += dt
	if fposmod(_shows, 0.25) < dt:
		for part in parts: part.change(_shows)


func light(rig: Node) -> void:
	_rig = rig
	if _rig == null: return
	_lit = _rig.sun_direction
	var day: Vector3 = _rig.sun_light() * maxf(_lit.y, 0.0) + _rig.sky_light()
	for one in [trees, shrubs, hedges]:
		if one: one.light(day)
	for part in parts:
		_shine_part(part)


func _shine_part(part: _Part) -> void:
	if _rig == null or not _lit.is_finite(): return
	var dark: float = 1.0 - smoothstep(-0.08, 0.03, _lit.y)
	if part.things: part.things.night(dark)
	if part.homes:
		var day: float = smoothstep(-0.06, 0.12, _lit.y)
		var above: Vector3 = _rig.sky_light()
		var level := above.lerp(_rig.sun_light(), 0.3)
		part.homes.light(Color(above.x, above.y, above.z) * 1.15, Color(level.x, level.y, level.z), day, 1.0 - day)
	if part.signals: part.signals.power = lerpf(3.0, 1.6, dark)
	if part.houses:
		part.houses.light(_rig.sky_light() + _rig.sun_light() * 0.25, _lit, 0.55 * (1.0 - smoothstep(-0.06, 0.12, _lit.y)) + 0.04, 1.0 - smoothstep(-0.06, 0.04, _lit.y))


func teardown() -> void:
	_leave_coast()
	if is_instance_valid(_coast_node):
		if _coast_node.get_parent() == self: remove_child(_coast_node)
		_coast_node.free()
	_coast_node = null
	for part in parts:
		part.shut()
	parts.clear()
	for one in [trees, shrubs, hedges, turf]:
		if is_instance_valid(one):
			if one.has_method("clear"): one.clear()
			if one.get_parent() == self: remove_child(one)
			one.free()
	trees = null
	shrubs = null
	hedges = null
	turf = null
	sheet = null
	_bluff = null
	_footing = null
	_scans.clear()
	_stucco_diff = null
	_stucco_norm = null
	_cfg.clear()
	_coast_cfg.clear()
	_rig = null
	_lit = Vector3.INF
	_id = ""

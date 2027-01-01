extends Node3D
## The streets of Santa Monica from Dewey Street to Berkeley Street and on to the sea: what is drawn on the town that tools/streets built, beyond its plain colours. The scene mounts it like any other place ("extras" in journey.json), and it finds the
## town beside it. The ground and the outlines of the houses stay with the town; trunks, hedges, posts, parked cars and garden walls are told to it here, once, as walls.
const Sheet := preload("res://addons/anka_world/streets/sheet.gd")
const Fronts := preload("res://addons/anka_world/fronts/fronts.gd")
const Homes := preload("res://addons/anka_world/architecture/homes.gd")
const Thicket := preload("res://addons/anka_world/planting/thicket.gd")
const Grove := preload("res://addons/anka_world/planting/grove.gd")
const Hedges := preload("res://addons/anka_world/planting/hedges.gd")
const Turf := preload("res://addons/anka_world/planting/turf.gd")
const Growth := preload("res://addons/anka_world/planting/growth.gd")
const Street := preload("res://addons/anka_world/kerbside/street.gd")
const Signals := preload("res://addons/anka_world/streets/signals.gd")
const Cycle := preload("res://addons/anka_world/streets/signal_cycle.gd")
const LotCars := preload("res://addons/anka_world/streets/lot_cars.gd")
const Rehearsal := preload("res://addons/anka_world/display/rehearsal.gd")
const Bank := preload("res://addons/anka_world/streets/bank.gd")
const Coast := preload("res://story/places/sm_coast.gd")
const Later := preload("res://addons/anka_world/onward/later.gd")
const Bits := preload("res://addons/anka_world/display/bits.gd")
const Distant := preload("res://addons/anka_world/vehicles/distant.gd")
const DEWEY := "res://data/story/sm_dewey/"
const BLUFF := "res://data/story/sm_bluff"
const HERE := "res://data/story/sm_streets/"
const PLANTS := "res://data/story/sm_plants/"
const PARKED_PARCEL := "res://assets/cars/sm_parked"
const CAR_SHELVES := ["res://assets/cars", PARKED_PARCEL]
const STORY := "res://data/story/"
## Metres from the eye at which the houses and street things of a stretch come, and at which they go again.
const COMES := 430.0
const GOES := 700.0
## From where on a page fetches its files. At 40 miles an hour that is 25 s before they are wanted.
const ASKS := 900.0
## Houses that are drawn whole are seen so far, and are there for as little longer as leaves time to build them: 30 MB of meshes for 430 m of street, two or three of these at a time.
const SEEN := 340.0
const HOMES_COME := 400.0
const HOMES_GO := 440.0
## Milliseconds of a frame that go into a stretch that is coming.
const PACE := 4.0

var sheet: Sheet
## The stretches of the way, each with its houses and all that stands at its kerbs. See Part.
var parts: Array[Part] = []
## The bay, the beach, the mountains and the pier, there while somebody is near the water.
var coast: Coast
## Brings what the page left out of its first download. Without it everything has to lie in the game.
var later: Node
var _bluff: Bank.Heights
## Every tree, and the shrubs of the front gardens. One set of pictures for all of them.
var trees: Thicket
var shrubs: Thicket
var hedges: Hedges
## Blades on the lawns and verges near the eye.
var turf: Turf
## How many parked cars are whole near the eye. The only whole model is the one that the player drives, so in the story it is there anyway.
var whole_cars := 1
## Without it no poles, signals, parked cars and bridge, to measure what they cost.
var furnished := true
## Frames in which building took longer than twice PACE: what was built and the milliseconds, for tests/streets_drive.gd.
var took := []
## The light copies of all parked cars. Every stretch has the same models, so they stay once they are read.
var models := {}
var _footing
var _shows := 0.0
var _told := -1
var _rig: Node
var _lit := Vector3.INF
var _hour := 9.0
var _rehearsed := false
var _plants_done := false
var _plants_asked := false
var _plants_begun := false
var _plants_rooted := false
var _plants_rests := 0
var _plants_tries := 0
var _parked_asked := false
var _parked_rests := 0
var _parked_tries := 0
var _exited := false
var plants_folder := PLANTS
var _plant_bits := Bits.new()
var _hedge_leaf: ImageTexture


## What fronts.gd asks for the pictures of roofs: those that the guest room's block brings anyway.
class Scans extends RefCounted:
	const FILES := {"shingle": ["shingle.jpg", "shingle_n.png"]}

	func has(name: String) -> bool: return FILES.has(name)

	func image(name: String, part: String) -> Image:
		var texture: Texture2D = load(DEWEY + FILES[name][0 if part == "diff" else 1])
		return texture.get_image()


func _ready() -> void:
	var story := get_parent()
	if "town" in story and story.town: dress(story.town)


## For anybody who has a town and no story.
func dress(town) -> void:
	# Whoever adds it to something with a town has it dressed already: see _ready().
	if sheet: return
	sheet = Sheet.new()
	# Lawns, beds, drives and paths, as far as sources/streets/sm/homes.py has drawn them.
	sheet.gardens = HERE
	# Between two directions the line is yellow in this country. The green of the cycle lanes is darker than new paint, years old and driven on.
	sheet.tints = {"line_centre": Sheet.TINTS.line_yellow, "bike_green": [4, Color(.050, .195, .060)]}
	# The scans are those of the block round the guest room, so that nobody sees where one ground ends and the other begins.
	sheet.dress(town, {"grain": load(DEWEY + "grit.jpg"), "relief": load(DEWEY + "grit_n.png"), "slab": load(DEWEY + "walk.jpg"), "cracks": load(HERE + "cracks.png"), "rim": .015, "means": Vector3(.176, .295, .5)})
	later = town.later
	if later == null and OS.has_feature("web"):
		later = Later.new()
		add_child(later)
	# The heights of the bluff lie here too, for the feet of the trees on it. The rest of it comes with the stretch along the sea.
	if FileAccess.file_exists(HERE + "bank.json"): _bluff = Bank.Heights.read(HERE)
	_footing = town.footing
	if Later.whole(plants_folder.trim_suffix("/")) and FileAccess.file_exists(plants_folder + "planting.json"):
		_plant(town.footing)
		_plants_done = true
	elif later == null:
		_plants_done = true
	turf = Turf.new()
	add_child(turf)
	# In the light of the day: the colours that sheet.gdshader gives the same grass from above.
	turf.setup(sheet.yard, town.plan.section, 1.0, func(x, z): return soil_at(_footing, x, z), {"low": Color(.205, .285, .11), "high": Color(.43, .52, .23)})
	coast = Coast.new()
	coast.later = later
	add_child(coast)
	var ways: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HERE + "ways.json"))
	for name in ways:
		var part := Part.new()
		part.of = self
		part.word = name
		for p in ways[name]: part.way.append(Vector2(p[0], p[1]))
		parts.append(part)
	# Houses that are drawn whole come in shorter stretches than what stands at the kerbs. The first of them, sm_homes, travels with the first download.
	if not FileAccess.file_exists(HERE + "homes.json"): return
	ways = JSON.parse_string(FileAccess.get_file_as_string(HERE + "homes.json"))
	for name in ways:
		var part := Part.new()
		part.of = self
		part.word = name
		part.brings = ["sm_homes"]
		part.comes = HOMES_COME
		part.goes = HOMES_GO
		for p in ways[name]: part.way.append(Vector2(p[0], p[1]))
		parts.append(part)


## Buffers footing writes (posts, walls, car boxes) until every step of a Part succeeds.
class StagingFooting extends RefCounted:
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


## One stretch of the way, there while somebody is near it. What it told the ground about walls and posts stays with the ground.
class Part extends RefCounted:
	var of
	## What its folders are called after: sm_houses and sm_street, sm_houses_olympic and sm_street_olympic.
	var word := ""
	var way := PackedVector2Array()
	## What it has: the beginnings of the names of its folders.
	var brings := ["sm_street", "sm_houses"]
	var comes := COMES
	var goes := GOES
	var houses: Fronts
	## The houses that are drawn whole, on the roofs that the laser saw. The others are in `houses`.
	var homes: Homes
	## Poles, wires, lamps, signs, bridges. The lights at the crossings. The cars at the kerb.
	var things: Street
	var signals: Signals
	var parked: LotCars
	var bank: Bank
	## What is left to do until all of it is there. A few milliseconds in a frame, so that nobody who drives notices.
	var bits := Bits.new()
	var begun := false
	var doing := ""
	var _block := {}
	var _cycles := {}
	var _staged: StagingFooting
	var _walled := false
	var _asked := false
	# It was there, and somebody drove on. Then it is not fetched again before they turn back.
	var _left := false
	## What came was not whole: until then, in ms of the clock, it is not tried again.
	var rests := 0
	var _tries := 0

	func resting() -> bool: return Time.get_ticks_msec() < rests

	func folder(what: String) -> String: return STORY + what + word

	func folders() -> Array: return brings.map(folder) + ([BLUFF] if word == "_shore" else [])

	func here() -> bool:
		if of.later == null: return true
		if "sm_street" in brings and word != "" and not of._parked_ready(): return false
		return folders().all(func(one): return Later.whole(one))

	## Somebody turned back before they got here.
	func forget() -> void:
		if not _asked or begun: return
		for one in folders(): of.later.leave(one)
		_asked = false

	## Asks for its files, if this is a page that has not got them.
	func ask(far: float) -> void:
		if _asked or (_left and far > maxf(goes - 60.0, comes)): return
		_asked = true
		for one in folders():
			if not Later.whole(one): of.later.bring(one, func(): pass, far)

	func away(eye: Vector3) -> float:
		var out := INF
		for p in way: out = minf(out, p.distance_squared_to(Vector2(eye.x, eye.z)))
		return sqrt(out)

	func whole() -> bool: return begun and bits.empty()

	## Some more towards all of it, or all at once behind a curtain.
	func grow(ms := PACE) -> void:
		if whole() or resting(): return
		var t := Time.get_ticks_usec()
		if not begun:
			begun = true
			_staged = StagingFooting.new(of._footing, not _walled) if of._footing != null else null
			for step: Callable in [_put_bank, _put_things, _put_signals, _put_cars, _put_homes, _put_houses, _put_boxes, _put_commit, _put_away]: bits.add(func():
				doing = word + step.get_method()
				step.call())
		if ms == INF: bits.all()
		else: bits.more(ms)
		var spent := (Time.get_ticks_usec() - t) / 1000.0
		if spent > PACE * 2.0: of.took.append([doing, spent])

	func shut() -> void:
		if houses: houses.release_memory()
		for one in [houses, homes, things, signals, parked, bank]:
			if one: one.queue_free()
		homes = null
		bank = null
		houses = null
		things = null
		signals = null
		parked = null
		_block = {}
		_cycles = {}
		_staged = null
		bits.drop()
		begun = false
		_drop()
		_asked = false
		_left = true

	# What came is not what it should be: away with it, and once more in a while. Until then the street is not whole.
	func _fail(what: String) -> void:
		push_warning("%s is not whole" % folder(what))
		shut()
		_left = false
		_tries += 1
		rests = Time.get_ticks_msec() + mini(1000 << mini(_tries, 4), 15000)

	# All of it is in memory. What came as a parcel goes, and comes again out of what the browser keeps.
	# Shared sm_parked.pck stays mounted across _mid/_olympic/_shore and is dropped when sm_streets leaves Santa Monica.
	func _drop() -> void:
		for one in folders(): Later.drop_pack(one)

	func _put_commit() -> void:
		if _staged != null:
			_staged.commit(bits)

	func _put_away() -> void:
		_walled = true
		_staged = null
		_block = {}
		_drop()
		of.shine(self)

	# The bluff belongs to the stretch along the sea.
	func _put_bank() -> void:
		if word != "_shore" or of._bluff == null: return
		bank = Bank.new()
		of.add_child(bank)
		if not bank.begin(BLUFF, _staged, {"grain": load(DEWEY + "grit.jpg"), "mean": .176}, bits, of._bluff):
			_fail("sm_bluff")

	func _put_things() -> void:
		if not of.furnished or "sm_street" not in brings: return
		if not FileAccess.file_exists(folder("sm_street") + "/street.json"):
			if word != "": _fail("sm_street")
			return
		things = Street.new()
		things.reach = 300.0
		of.add_child(things)
		if not things.begin(folder("sm_street"), _staged, bits):
			_fail("sm_street")
			return
		var read = JSON.parse_string(FileAccess.get_file_as_string(folder("sm_street") + "/block.json"))
		if not read is Dictionary:
			_fail("sm_street")
			return
		_block = read

	func _put_signals() -> void:
		if _block.is_empty(): return
		var footing = _staged if _staged != null else of._footing
		signals = Signals.new()
		signals.glass = things.glass
		of.add_child(signals)
		var rows := []
		for one in _block.signals:
			var heads := [one.arm - .35]
			if one.arm > 9.0: heads.append(one.arm - 3.9)
			var foot := Vector3(one.at[0], footing.base(one.at[0], one.at[1]) + footing.kerb, one.at[1])
			rows.append({"at": Transform3D(Basis(Vector3.UP, atan2(-one.to[0], -one.to[1])), foot), "id": "%s/%d" % [one.id, one.group], "arm": one.arm, "lamp": one.lamp, "heads": heads, "beside": [0.0], "walk": [0.0], "button": 90.0})
			if not _cycles.has(one.id): _cycles[one.id] = Cycle.new([Cycle.turn(15.6, 17.0, 26.0), Cycle.turn(11.2, 21.0, 14.0)], 17.0 * _cycles.size())
		signals.begin(rows, bits)
		if _walled or _staged == null: return
		bits.add(func(): _staged.add_posts(signals.posts.map(func(post): return [post[0].x, post[0].z, post[1] * 2.0])))
		bits.each(_block.walls, 60, func(some): _staged.add_walls(some.map(func(w):
			var soil: float = of.soil_at(footing, w[0], w[1])
			return [w[0], w[1], w[2], w[3], soil + w[4], soil - 1.0])))

	func _put_cars() -> void:
		if _block.is_empty() or _block.cars.is_empty(): return
		for row in _block.cars:
			var car := LotCars.car_dir(CAR_SHELVES, String(row.car))
			if (not of.models.has(car) and not FileAccess.file_exists(car + "/far.glb.bin")) or not FileAccess.file_exists(car + "/sheet.json"):
				of._fail_parked()
				_fail("sm_street")
				return
		parked = LotCars.new()
		parked.still = true
		parked.near = 13.0
		parked.whole = of.whole_cars
		parked.reach = 170.0
		parked.cast = 45.0
		of.add_child(parked)
		for row in _block.cars:
			var car := LotCars.car_dir(CAR_SHELVES, String(row.car))
			if of.models.has(car): continue
			of.models[car] = []
			bits.add(func(): of.models[car] = Distant.kept(car))
		bits.add(func(): parked.begin_beside(_block.cars, CAR_SHELVES, _staged if _staged != null else of._footing, bits))

	func _put_homes() -> void:
		if "sm_homes" not in brings: return
		# A truncated parcel can still have its JSON. Retry it before sending
		# an incomplete GLB header to the model reader.
		var file := FileAccess.open(folder("sm_homes").path_join("homes.glb.bin"), FileAccess.READ)
		if not file or file.get_length() < 20 or file.get_32() != 0x46546c67 or file.get_32() != 2 or file.get_32() != file.get_length():
			_fail("sm_homes")
			return
		file.close()
		homes = Homes.new()
		homes.reach = SEEN
		homes.stucco(load("res://story/places/sm_dewey/stucco.jpg"), load("res://story/places/sm_dewey/stucco_n.png"), 1.7, Color(.934, .934, .934))
		of.add_child(homes)
		if not homes.begin(folder("sm_homes"), bits, _staged): _fail("sm_homes")

	func _put_houses() -> void:
		if "sm_houses" not in brings: return
		if not FileAccess.file_exists(folder("sm_houses") + "/index.json"):
			if word != "": _fail("sm_houses")
			return
		var styles = JSON.parse_string(FileAccess.get_file_as_string(folder("sm_houses") + "/styles.json"))
		if not styles is Dictionary:
			_fail("sm_houses")
			return
		houses = Fronts.new()
		houses.together = true
		houses.near = 60.0
		houses.shade = 45.0
		houses.plain = true
		of.add_child(houses)
		if houses.begin(styles, folder("sm_houses"), Scans.new() if DisplayServer.get_name() != "headless" else null, bits):
			bits.add(_put_signs)
			bits.add(func(): of.shine(self))
			return
		_fail("sm_houses")

	## The invented names over the shops, drawn beforehand: sources/streets/sm/styles.py.
	func _put_signs() -> void:
		var picture := Image.new()
		if not FileAccess.file_exists(folder("sm_houses") + "/signs.bin") or picture.load_webp_from_buffer(FileAccess.get_file_as_bytes(folder("sm_houses") + "/signs.bin")) != OK: return
		picture.generate_mipmaps()
		houses.written(ImageTexture.create_from_image(picture), picture.get_height() * 8 / picture.get_width())

	func _put_boxes() -> void:
		if houses == null: return
		houses.begin_boxes(bits)
		houses.lie()

	func change(at: float) -> void:
		if signals == null or not whole(): return
		for id in _cycles:
			var now: Array = _cycles[id].at(at)
			for k in now.size(): signals.show_as("%s/%d" % [id, k], now[k].lamp, now[k].walk, now[k].hand, now[k].left)


static func soil_at(footing, x: float, z: float) -> float: return footing.base(x, z) + footing.kerb


# A trunk stops whoever walks or drives, its crown nobody, and a hedge is a wall as wide as it is. How thick a trunk is nobody measured: a thirty-fourth of the tree's height.
func _root(footing, growth, hedges_: Array) -> void:
	var trunks := []
	for i in range(0, growth._trees.size(), growth.TREE):
		var tall: float = growth._trees[i + 2]
		trunks.append([growth._trees[i], growth._trees[i + 1], clampf(tall * .029, .12, .75)])
	footing.add_posts(trunks)
	var rows := []
	for one in hedges_:
		var ring := PackedVector2Array()
		for side in [1.0, -1.0]:
			var edge := PackedVector2Array()
			for i in one.line.size():
				var at := Vector2(one.line[i][0], one.line[i][1])
				var before: Array = one.line[maxi(i - 1, 0)]
				var after: Array = one.line[mini(i + 1, one.line.size() - 1)]
				var way := Vector2(after[0] - before[0], after[1] - before[1]).normalized()
				edge.append(at + way.orthogonal() * side * one.wide[i] * .42)
			if side < 0.0: edge.reverse()
			ring.append_array(edge)
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			var low := soil_at(footing, a.x, a.y)
			rows.append([a.x, a.y, b.x, b.y, low + one.high.max(), low - 1.0])
	footing.add_walls(rows)


# On the ground of the town, a kerb above the lanes where nobody drives.
class Soil extends RefCounted:
	var footing
	var bluff: Bank.Heights

	func height_at(x: float, z: float) -> float:
		var y: float = bluff.height_at(x, z) if bluff else NAN
		return footing.base(x, z) + footing.kerb if is_nan(y) else y


func _parked_ready() -> bool:
	if later == null: return true
	if Later.whole(PARKED_PARCEL, "ready"): return true
	return FileAccess.file_exists("res://assets/cars/vw_t1/far.glb.bin") and not Later._dropped.has(PARKED_PARCEL)


func _fail_parked() -> void:
	Later.drop_pack(PARKED_PARCEL)
	_parked_asked = false
	_parked_tries += 1
	_parked_rests = Time.get_ticks_msec() + mini(1000 << mini(_parked_tries, 4), 15000)


func _tend_parked(eye: Vector3) -> void:
	if later == null or _parked_ready():
		_parked_asked = false
		return
	if Time.get_ticks_msec() < _parked_rests: return
	var nearest := INF
	var any_begun := false
	for part in parts:
		if "sm_street" not in part.brings or part.word == "": continue
		nearest = minf(nearest, part.away(eye))
		if part.begun: any_begun = true
	if nearest < ASKS:
		if not _parked_asked:
			_parked_asked = true
			later.bring(PARKED_PARCEL, func(): _parked_asked = false, nearest, "ready")
	elif _parked_asked and not any_begun and nearest > ASKS + 150.0:
		later.leave(PARKED_PARCEL)
		_parked_asked = false


func plants_resting() -> bool: return Time.get_ticks_msec() < _plants_rests


func _shut_plants() -> void:
	_plant_bits.drop()
	for one in [trees, shrubs, hedges]:
		if is_instance_valid(one):
			if one.get_parent(): one.get_parent().remove_child(one)
			one.free()
	trees = null
	shrubs = null
	hedges = null
	_hedge_leaf = null
	_plants_begun = false
	_plants_done = false
	_plants_asked = false
	Later.drop_pack(plants_folder.trim_suffix("/"))


func _fail_plants() -> void:
	push_warning("%s is not whole" % plants_folder.trim_suffix("/"))
	_shut_plants()
	_plants_tries += 1
	_plants_rests = Time.get_ticks_msec() + mini(1000 << mini(_plants_tries, 4), 15000)


func _tend_plants(sync := false) -> void:
	if _plants_done or _footing == null or _exited or plants_resting(): return
	var pfolder := plants_folder.trim_suffix("/")
	if later != null and not Later.whole(pfolder):
		if not _plants_asked:
			_plants_asked = true
			later.bring(pfolder, func(): pass, 0.0)
		return
	if not _plants_begun:
		_plants_begun = true
		_plant_begin(_footing, _plant_bits)
	if sync: _plant_bits.all()
	else: _plant_bits.more(PACE)


func _plant_begin(footing, bits: Bits) -> void:
	var pdir := plants_folder if plants_folder.ends_with("/") else plants_folder + "/"
	if not FileAccess.file_exists(pdir + "planting.json"):
		_fail_plants()
		return
	var soil := Soil.new()
	soil.footing = footing
	soil.bluff = _bluff
	var state := {"standing": null, "rows": []}
	var finish_hedges := func():
		if not is_instance_valid(self) or _exited: return
		if shrubs == null or shrubs.failed:
			_fail_plants()
			return
		var read = JSON.parse_string(FileAccess.get_file_as_string(pdir + "hedges.json"))
		if not read is Array:
			_fail_plants()
			return
		state.rows = read
		hedges = Hedges.new()
		add_child(hedges)
		if not hedges.open(pdir, {"near": 13.0, "band": 4.0, "shade": 26.0, "far": 130.0, "twigs": 16.0}):
			_fail_plants()
			return
		if hedges.book.get("plants", {}).has("hedge"):
			_hedge_leaf = Grove.picture(pdir + hedges.book.plants["hedge"].leaf)
			if _hedge_leaf == null:
				_fail_plants()
				return
		for one in state.rows:
			var line := PackedVector3Array()
			for p in one.line: line.append(Vector3(p[0], soil.height_at(p[0], p[1]), p[1]))
			hedges.note("hedge", line, PackedFloat32Array(one.wide), PackedFloat32Array(one.high), Color(one.tone[0], one.tone[1], one.tone[2]))
		if state.standing and not _plants_rooted:
			_root(footing, state.standing, state.rows)
			_plants_rooted = true
		_plants_done = true
		Later.drop_pack(plants_folder.trim_suffix("/"))
		_lit = Vector3.INF
	var open_shrubs := func():
		if not is_instance_valid(self) or _exited: return
		if trees == null or trees.failed:
			_fail_plants()
			return
		var g := Growth.new()
		if not g.open(pdir + "low.json", soil):
			_fail_plants()
			return
		var many := Thicket.new()
		add_child(many)
		if not many.open(pdir, {"scene_fog": true, "breeze": .07, "tasks": 2, "mid_shadows": false, "near": 11.0, "mid": 34.0, "far": 110.0, "tile": 64.0, "level": .3}):
			_fail_plants()
			return
		many.take(g, "scrub", g.low)
		shrubs = many
		shrubs.begin_bits(bits)
		bits.add(finish_hedges)
	bits.add(func():
		if not is_instance_valid(self) or _exited: return
		var g := Growth.new()
		if not g.open(pdir + "trees.json", soil):
			_fail_plants()
			return
		var many := Thicket.new()
		add_child(many)
		if not many.open(pdir, {"scene_fog": true, "breeze": .07, "tasks": 2, "mid_shadows": false, "near": 17.0, "mid": 62.0, "far": 420.0, "tile": 64.0, "level": .12, "shade": 34.0}):
			_fail_plants()
			return
		many.take(g, "trees", g.tall)
		trees = many
		state.standing = g
		trees.begin_bits(bits)
		bits.add(open_shrubs))


func _plant(footing) -> void:
	if not FileAccess.file_exists(PLANTS + "planting.json"): return
	var soil := Soil.new()
	soil.footing = footing
	soil.bluff = _bluff
	var standing
	for one in [["trees", {"near": 17.0, "mid": 62.0, "far": 420.0, "tile": 64.0, "level": .12, "shade": 34.0}], ["low", {"near": 11.0, "mid": 34.0, "far": 110.0, "tile": 64.0, "level": .3}]]:
		var growth := Growth.new()
		if not growth.open(PLANTS + one[0] + ".json", soil): continue
		var many := Thicket.new()
		add_child(many)
		many.open(PLANTS, {"scene_fog": true, "breeze": .07, "tasks": 2, "mid_shadows": false}.merged(one[1]))
		many.take(growth, "trees" if one[0] == "trees" else "scrub", growth.tall if one[0] == "trees" else growth.low)
		if one[0] == "trees":
			trees = many
			standing = growth
		else: shrubs = many
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(PLANTS + "hedges.json"))
	if standing: _root(footing, standing, rows)
	hedges = Hedges.new()
	add_child(hedges)
	if not hedges.open(PLANTS, {"near": 13.0, "band": 4.0, "shade": 26.0, "far": 130.0, "twigs": 16.0}): return
	for one in rows:
		var line := PackedVector3Array()
		for p in one.line: line.append(Vector3(p[0], soil.height_at(p[0], p[1]), p[1]))
		hedges.note("hedge", line, PackedFloat32Array(one.wide), PackedFloat32Array(one.high), Color(one.tone[0], one.tone[1], one.tone[2]))


func set_hour(h: float) -> void:
	_hour = h
	_lit = Vector3.INF


func lit_by(rig: Node) -> void:
	_rig = rig
	_lit = Vector3.INF


## Whether all that one sees at once stands: story.gd keeps the curtain until then.
var around: bool:
	get:
		if not _plants_done: return false
		var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
		if camera == null: return true
		var eye := to_local(camera.global_position)
		for part in parts:
			if part.away(eye) < part.comes and not part.whole(): return false
		return coast == null or eye.x >= coast.COMES or coast.visible


## Drives deferred plant/part staging while story.gd waits behind a curtain (_settled).
func step_curtain(eye_world: Vector3) -> void:
	var eye := to_local(eye_world)
	_tend_plants(true)
	_tend_parked(eye)
	if _plants_done:
		for one in [trees, shrubs, hedges]:
			if one: one.follow(eye)
	if turf: turf.follow(eye)
	for part in parts:
		if part.resting(): continue
		var far := part.away(eye)
		if not part.begun and far < ASKS and not part.here(): part.ask(far)
		elif not part.whole() and (part.begun or far < part.comes) and part.here():
			part.grow(INF)
			if part.houses: part.houses.fill(eye)


## Everything near, before anybody sees it.
func arrive() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	var eye := to_local(camera.global_position)
	for one in [trees, shrubs, hedges]:
		if one: one.fill(eye)
		# The square round the guest room has plants of its own: the first of these stands 75 m on.
		if one and not _rehearsed: one.rehearse(eye)
	if turf: turf.fill(eye)
	if coast: coast.arrive(eye)
	for part in parts:
		if part.away(eye) > part.comes:
			if part.begun and part.away(eye) > part.goes: part.shut()
			continue
		# On a page it stands as soon as its files are there: see _tend().
		if not part.here() or part.resting(): continue
		part.grow(INF)
		if part.parked:
			part.parked.near = 0.0
			part.parked.sync(eye)
			part.parked.near = 13.0
		if not _rehearsed:
			for one in [part.things, part.parked, part.homes]:
				if one: one.rehearse(camera.global_position)
			if part.signals: Rehearsal.of(part.signals, camera.global_position)
		if part.houses:
			part.houses.fill(eye)
			if not _rehearsed: part.houses.rehearse(eye)
	_rehearsed = true


# Stretches come and go with the eye, some milliseconds of one of them in a frame.
func _tend(eye: Vector3) -> void:
	_tend_parked(eye)
	for part in parts:
		if part._asked and not part.begun and part.away(eye) > ASKS + 150.0: part.forget()
	for part in parts:
		if part.resting(): continue
		var far := part.away(eye)
		if part.begun and far > part.goes: part.shut()
		elif not part.begun and far < ASKS and not part.here(): part.ask(far)
		elif not part.whole() and (part.begun or (far < part.comes and part.here())):
			part.grow()
			return


# Lights change by the clock of the machine, and not by the story's, which stands still while somebody talks.
func _change(dt: float) -> void:
	_shows += dt
	if fposmod(_shows, .25) < dt:
		for part in parts: part.change(_shows)
	# Whoever lets the car drive itself is led round those that stand in the lane.
	var there := 0
	for i in parts.size():
		if parts[i].parked and parts[i].whole(): there |= 1 << i
	if _told == there: return
	var story := get_parent()
	if "ride" in story and story.ride and "town" in story and story.ride.town == story.town:
		var bodies := []
		for part in parts:
			if part.parked and part.whole(): bodies.append_array(part.parked.bodies())
		story.ride.traffic.stand(bodies)
		# Which lanes are wide enough for this car: asked now, and not in the picture in which it is to drive itself.
		if story.ride.traffic.net and not story.ride.traffic.net.lanes.is_empty():
			story.ride.traffic.fits(0, story.ride.driver.kind)
		_told = there


# The light of the hour on whatever just came.
func shine(part: Part) -> void:
	if _rig == null or not _lit.is_finite(): return
	var dark: float = 1.0 - smoothstep(-.08, .03, _lit.y)
	if part.things: part.things.night(dark)
	if part.homes:
		var day: float = smoothstep(-.06, .12, _lit.y)
		var above: Vector3 = _rig.sky_light()
		var level := above.lerp(_rig.sun_light(), .3)
		part.homes.light(Color(above.x, above.y, above.z) * 1.15, Color(level.x, level.y, level.z), day, 1.0 - day)
	if part.signals: part.signals.power = lerpf(3.0, 1.6, dark)
	if part.houses: part.houses.light(_rig.sky_light() + _rig.sun_light() * .25, _lit, .55 * (1.0 - smoothstep(-.06, .12, _lit.y)) + .04, 1.0 - smoothstep(-.06, .04, _lit.y))


## Release visual street stretches, thicket tiles, and bay meshes before a heavy road scene builds.
func trim_for_travel() -> void:
	for part in parts:
		if part.begun:
			part.shut()
			part._left = false
	for one in [trees, shrubs]:
		if one: one.forget(Rect2(-1e6, -1e6, 2e6, 2e6))
	if coast and coast._begun:
		coast._leave()
		coast._left = false


func _enter_tree() -> void:
	_exited = false


func _exit_tree() -> void:
	_exited = true
	_plant_bits.drop()
	if _plants_asked and not _plants_begun and is_instance_valid(later):
		later.leave(plants_folder.trim_suffix("/"))
		_plants_asked = false
	Later.drop_pack(plants_folder.trim_suffix("/"))
	if is_instance_valid(later): later.leave(PARKED_PARCEL)
	_parked_asked = false
	Later.drop_pack(PARKED_PARCEL)
	for part in parts:
		part.bits.drop()
		if is_instance_valid(later): part.forget()


# Whoever leaves the town while a part of it is being built.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_plant_bits.drop()
		if _plants_asked and not _plants_begun and is_instance_valid(later):
			later.leave(plants_folder.trim_suffix("/"))
		Later.drop_pack(plants_folder.trim_suffix("/"))
		if is_instance_valid(later): later.leave(PARKED_PARCEL)
		Later.drop_pack(PARKED_PARCEL)
		for part in parts:
			if part.begun: part.shut()
			else:
				part.bits.drop()
				# What has come goes too, also when whoever fetched it went first.
				part._drop()
			if is_instance_valid(later): part.forget()
		for one in [trees, shrubs, hedges]:
			if is_instance_valid(one): one.clear()
		_hedge_leaf = null
		models.clear()
		sheet = null


func _process(_dt: float) -> void:
	var story := get_parent()
	if story != null and "_warm" in story and story._warm >= 0: return
	_tend_plants(false)
	var camera := get_viewport().get_camera_3d()
	if camera:
		var eye := to_local(camera.global_position)
		if _plants_done:
			if trees: trees.follow(eye)
			if shrubs: shrubs.follow(eye)
			if hedges: hedges.follow(eye)
		if turf: turf.follow(eye)
		_tend(eye)
		if coast: coast.follow(eye, camera, _dt)
		for part in parts:
			if not part.whole(): continue
			if part.houses: part.houses.follow(eye)
			if part.parked: part.parked.sync(eye)
	_change(_dt)
	if _rig and _lit.distance_squared_to(_rig.sun_direction) > .00002:
		_lit = _rig.sun_direction
		var day: Vector3 = _rig.sun_light() * maxf(_lit.y, 0.0) + _rig.sky_light()
		if _plants_done:
			for one in [trees, shrubs, hedges]:
				if one: one.light(day)
		for part in parts: shine(part)

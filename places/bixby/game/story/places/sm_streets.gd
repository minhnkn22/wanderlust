extends Node3D
## The streets of Santa Monica from Dewey Street to Berkeley Street and on to the sea: what is drawn on the town that tools/streets built, beyond its plain colours. The scene mounts it like any other place ("extras" in journey.json), and it finds the
## town beside it. The ground and the outlines of the houses stay with the town; trunks, hedges, posts, parked cars and garden walls are told to it here, once, as walls.
const Sheet := preload("res://addons/anka_world/streets/sheet.gd")
const Fronts := preload("res://addons/anka_world/fronts/fronts.gd")
const Thicket := preload("res://addons/anka_world/planting/thicket.gd")
const Hedges := preload("res://addons/anka_world/planting/hedges.gd")
const Growth := preload("res://addons/anka_world/planting/growth.gd")
const Street := preload("res://addons/anka_world/kerbside/street.gd")
const Signals := preload("res://addons/anka_world/streets/signals.gd")
const Cycle := preload("res://addons/anka_world/streets/signal_cycle.gd")
const LotCars := preload("res://addons/anka_world/streets/lot_cars.gd")
const Rehearsal := preload("res://addons/anka_world/display/rehearsal.gd")
const Bank := preload("res://addons/anka_world/streets/bank.gd")
const Coast := preload("res://story/places/sm_coast.gd")
const Later := preload("res://addons/anka_world/onward/later.gd")
const DEWEY := "res://data/story/sm_dewey/"
const BLUFF := "res://data/story/sm_bluff"
const HERE := "res://data/story/sm_streets/"
const PLANTS := "res://data/story/sm_plants/"
const STORY := "res://data/story/"
## Metres from the eye at which the houses and street things of a stretch come, and at which they go again.
const COMES := 430.0
const GOES := 700.0
## From where on a page fetches its files. At 40 miles an hour that is 25 s before they are wanted.
const ASKS := 900.0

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
## How many parked cars are whole near the eye. The only whole model is the one that the player drives, so in the story it is there anyway.
var whole_cars := 1
## Without it no poles, signals, parked cars and bridge, to measure what they cost.
var furnished := true
var _footing
var _shows := 0.0
var _told := -1
var _rig: Node
var _lit := Vector3.INF
var _hour := 9.0
var _rehearsed := false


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
	sheet = Sheet.new()
	# Between two directions the line is yellow in this country.
	sheet.tints = {"line_centre": Sheet.TINTS.line_yellow}
	# The scans are those of the block round the guest room, so that nobody sees where one ground ends and the other begins.
	sheet.dress(town, {"grain": load(DEWEY + "grit.jpg"), "relief": load(DEWEY + "grit_n.png"), "slab": load(DEWEY + "walk.jpg"), "cracks": load(HERE + "cracks.png"), "rim": .015, "means": Vector3(.176, .295, .5)})
	later = town.later
	if later == null and OS.has_feature("web"):
		later = Later.new()
		add_child(later)
	# The heights of the bluff lie here too, for the feet of the trees on it. The rest of it comes with the stretch along the sea.
	if FileAccess.file_exists(HERE + "bank.json"): _bluff = Bank.Heights.read(HERE)
	_plant(town.footing)
	_footing = town.footing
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


## One stretch of the way, there while somebody is near it. What it told the ground about walls and posts stays with the ground.
class Part extends RefCounted:
	var of
	## What its folders are called after: sm_houses and sm_street, sm_houses_olympic and sm_street_olympic.
	var word := ""
	var way := PackedVector2Array()
	var houses: Fronts
	## Poles, wires, lamps, signs, bridges. The lights at the crossings. The cars at the kerb.
	var things: Street
	var signals: Signals
	var parked: LotCars
	var bank: Bank
	## How much of it is there: one step in a frame, so that nobody who drives notices.
	var done := 0
	var _steps: Array[Callable] = [_put_bank, _put_things, _put_signals, _put_cars, _put_houses, _put_boxes]
	var _block := {}
	var _cycles := {}
	var _walled := false
	var _asked := false

	func folder(what: String) -> String: return STORY + what + word

	func folders() -> Array: return [folder("sm_street"), folder("sm_houses")] + ([BLUFF] if word == "_shore" else [])

	func here() -> bool: return of.later == null or folders().all(func(one): return Later.whole(one))

	## Asks for its files, if this is a page that has not got them.
	func ask(far: float) -> void:
		if _asked: return
		_asked = true
		for one in folders():
			if not Later.whole(one): of.later.bring(one, func(): pass, far)

	func away(eye: Vector3) -> float:
		var out := INF
		for p in way: out = minf(out, p.distance_squared_to(Vector2(eye.x, eye.z)))
		return sqrt(out)

	func whole() -> bool: return done >= _steps.size()

	## One more step towards all of it.
	func grow() -> void:
		if whole(): return
		_steps[done].call()
		done += 1
		if whole(): of.shine(self)

	func shut() -> void:
		for one in [houses, things, signals, parked, bank]:
			if one: one.queue_free()
		bank = null
		houses = null
		things = null
		signals = null
		parked = null
		_block = {}
		_cycles = {}
		done = 0
		# What came as a parcel goes with it, and comes again out of what the browser keeps.
		if of.later:
			for one in folders(): Later.drop_pack(one)
		_asked = false

	# The bluff belongs to the stretch along the sea.
	func _put_bank() -> void:
		if word != "_shore" or of._bluff == null: return
		bank = Bank.new()
		of.add_child(bank)
		bank.open(BLUFF, null if _walled else of._footing, {"grain": load(DEWEY + "grit.jpg"), "mean": .176})

	func _put_things() -> void:
		if not of.furnished or not FileAccess.file_exists(folder("sm_street") + "/street.json"): return
		things = Street.new()
		things.reach = 300.0
		of.add_child(things)
		things.open(folder("sm_street"), null if _walled else of._footing)
		_block = JSON.parse_string(FileAccess.get_file_as_string(folder("sm_street") + "/block.json"))

	func _put_signals() -> void:
		if _block.is_empty(): return
		var footing = of._footing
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
		signals.setup(rows)
		if _walled: return
		_walled = true
		footing.add_posts(signals.posts.map(func(post): return [post[0].x, post[0].z, post[1] * 2.0]))
		var walls := []
		for w in _block.walls: walls.append([w[0], w[1], w[2], w[3], of.soil_at(footing, w[0], w[1]) + w[4], of.soil_at(footing, w[0], w[1]) - 1.0])
		footing.add_walls(walls)

	func _put_cars() -> void:
		if _block.is_empty() or _block.cars.is_empty(): return
		parked = LotCars.new()
		parked.still = true
		parked.near = 13.0
		parked.whole = of.whole_cars
		parked.reach = 170.0
		parked.cast = 45.0
		of.add_child(parked)
		parked.beside(_block.cars, "res://assets/cars", of._footing)

	func _put_houses() -> void:
		if not FileAccess.file_exists(folder("sm_houses") + "/index.json"): return
		houses = Fronts.new()
		houses.together = true
		houses.near = 60.0
		houses.shade = 45.0
		houses.plain = true
		of.add_child(houses)
		if houses.setup(JSON.parse_string(FileAccess.get_file_as_string(folder("sm_houses") + "/styles.json")), folder("sm_houses"), Scans.new() if DisplayServer.get_name() != "headless" else null): return
		houses.queue_free()
		houses = null

	func _put_boxes() -> void:
		if houses == null: return
		houses.boxes()
		houses.lie()

	func change(at: float) -> void:
		if signals == null: return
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


## Everything near, before anybody sees it.
func arrive() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	var eye := to_local(camera.global_position)
	for one in [trees, shrubs, hedges]:
		if one: one.fill(eye)
		# The square round the guest room has plants of its own: the first of these stands 75 m on.
		if one and not _rehearsed: one.rehearse(eye)
	if coast: coast.arrive(eye)
	for part in parts:
		if part.away(eye) > COMES:
			if part.done and part.away(eye) > GOES: part.shut()
			continue
		# On a page it stands as soon as its files are there: see _tend().
		if not part.here(): continue
		while not part.whole(): part.grow()
		if part.parked:
			part.parked.near = 0.0
			part.parked.sync(eye)
			part.parked.near = 13.0
		if not _rehearsed:
			for one in [part.things, part.parked]:
				if one: one.rehearse(camera.global_position)
			if part.signals: Rehearsal.of(part.signals, camera.global_position)
		if part.houses:
			part.houses.fill(eye)
			if not _rehearsed: part.houses.rehearse(eye)
	_rehearsed = true


# Stretches come and go with the eye, one step of one of them in a frame.
func _tend(eye: Vector3) -> void:
	for part in parts:
		var far := part.away(eye)
		if part.done and far > GOES: part.shut()
		elif part.done == 0 and far < ASKS and not part.here(): part.ask(far)
		elif not part.whole() and (part.done or far < COMES):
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
		if parts[i].parked: there |= 1 << i
	if _told == there: return
	var story := get_parent()
	if "ride" in story and story.ride and "town" in story and story.ride.town == story.town:
		var bodies := []
		for part in parts:
			if part.parked: bodies.append_array(part.parked.bodies())
		story.ride.traffic.stand(bodies)
		_told = there


# The light of the hour on whatever just came.
func shine(part: Part) -> void:
	if _rig == null or not _lit.is_finite(): return
	var dark: float = 1.0 - smoothstep(-.08, .03, _lit.y)
	if part.things: part.things.night(dark)
	if part.signals: part.signals.power = lerpf(3.0, 1.6, dark)
	if part.houses: part.houses.light(_rig.sky_light() + _rig.sun_light() * .25, _lit, .55 * (1.0 - smoothstep(-.06, .12, _lit.y)) + .04, 1.0 - smoothstep(-.06, .04, _lit.y))


func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		var eye := to_local(camera.global_position)
		if trees: trees.follow(eye)
		if shrubs: shrubs.follow(eye)
		if hedges: hedges.follow(eye)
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
		for one in [trees, shrubs, hedges]:
			if one: one.light(day)
		for part in parts: shine(part)

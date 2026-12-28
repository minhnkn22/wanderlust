extends Node3D
## One stretch of a long road: its ground, streets, bridges and sea, what grows there, who stands there, all out of one folder made by tools/landscape. It knows its own metres only, and lies
## where road.gd puts it. A place that is a single stretch can use it alone.
##
##   var here := Stretch.new()
##   add_child(here)
##   here.take(Stretch.read("res://data/stretches/bixby", row), look)      # `read` on any thread: it takes some seconds
##   here.fill(eye)
##   here.follow(dt, eye)                                                  # every frame, both in the world
##
## In the folder: town/, ground.webp, and if there are any growth.json with floor.webp, shore.json, falls.json, bridges/*, parked.json, people.json,
## houses/ of tools/houses/scattered.py.

const Town := preload("../streets/town.gd")
const Land := preload("../landscape/land.gd")
const Surface := preload("../landscape/ground.gd")
const Sea := preload("../water/sea.gd")
const Growth := preload("../planting/growth.gd")
const Bridge := preload("../streets/bridge.gd")
const Parked := preload("../streets/lot_cars.gd")
const Visitors := preload("../people/visitors.gd")
const Fall := preload("../water/fall.gd")
const Network := preload("../streets/network.gd")
const Fronts := preload("../fronts/fronts.gd")
## What the town draws of open ground, which is the land's to dress.
const GROUND := ["ground", "grass", "wood", "sand", "path"]
# Metres from its parked cars and people within which they are looked after.
const CLOSE := 700.0
# And within which they are made, one kind a frame.
const NEARER := 1600.0

var id := ""
## Where its zero lies on the road's map, in whole metres east and south.
var at := Vector2i.ZERO
## The ground that is its own to draw, and the sides through which the road goes on: 0 west, 1 north, 2 east, 3 south.
var own := Rect2(-1e9, -1e9, 2e9, 2e9)
var ends := []
var folder := ""
var town: Town
var land: Land
var sea: Sea
var _swell := Rect2()
var growth: Growth
var net: Network
## { level, shore }, for audio/coast_sound.gd, or {}.
var shore := {}
## The waterfalls that its map knows, each a water/fall.gd. Those that it draws are visible.
var falls: Array[Fall] = []
var parked: Parked
var visitors: Visitors
var bridges: Array[Bridge] = []
## The houses, if somebody measured them. Without, the town draws its own plain ones.
var houses: Fronts
var _styles := {}
var materials: Array[ShaderMaterial] = []
var _to_come: Array[Callable] = []
var _look := {}
var _lit := []


## Incremental reader that performs the same steps as read() one step per call, for threadless web exports.
class Reader:
	extends RefCounted
	var from := ""
	var row := {}
	var look := {}
	var remote_town := ""
	var consume_staged := false
	var done := false
	var result := {}
	var _step := 0
	var _out := {}
	var _bridge_names: PackedStringArray = PackedStringArray()
	var _bridge_idx := 0

	static func begin(folder_: String, row_ := {}, look_ := {}, remote_town_ := "", consume_staged_ := false) -> Reader:
		var r := Reader.new()
		r.from = folder_
		r.row = row_
		r.look = look_
		r.remote_town = remote_town_
		r.consume_staged = consume_staged_
		return r

	func cancel() -> void:
		for one in _out.get("bridges", []):
			if is_instance_valid(one): one.free()
		_out.clear()
		result.clear()
		done = true

	static func _drop_file(path: String) -> void:
		if path.is_empty() or not FileAccess.file_exists(path): return
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f: f.close()
		DirAccess.remove_absolute(path)

	static func _drop_dir(path: String) -> void:
		if path.is_empty() or not DirAccess.dir_exists_absolute(path): return
		for sub in DirAccess.get_directories_at(path): _drop_dir(path.path_join(sub))
		for file in DirAccess.get_files_at(path): _drop_file(path.path_join(file))
		DirAccess.remove_absolute(path)

	static func _bed_picture(heights: Land.Heights) -> ImageTexture:
		var cols := heights.columns
		var rows := heights.rows
		var band := 256
		if cols * rows <= cols * band:
			var small := Image.create_from_data(cols, rows, false, Image.FORMAT_RF, heights.y.to_byte_array())
			small.convert(Image.FORMAT_RH)
			return ImageTexture.create_from_image(small)
		var half := PackedByteArray()
		var r := 0
		while r < rows:
			var take := mini(band, rows - r)
			var chunk := Image.create_from_data(cols, take, false, Image.FORMAT_RF, heights.y.slice(r * cols, (r + take) * cols).to_byte_array())
			chunk.convert(Image.FORMAT_RH)
			half.append_array(chunk.get_data())
			r += take
		var image := Image.create_from_data(cols, rows, false, Image.FORMAT_RH, half)
		half.clear()
		return ImageTexture.create_from_image(image)

	func step() -> bool:
		if done: return true
		match _step:
			0:
				if not FileAccess.file_exists(from.path_join("town/town.json")):
					done = true
					return true
				var town_ := Town.read(from.path_join("town"))
				if town_.is_empty() or not town_.has("land"):
					done = true
					return true
				if consume_staged:
					for f in ["town/town.json", "town/land.bin", "town/levels.bin", "town/buildings.json"]:
						_drop_file(from.path_join(f))
				_out = {"folder": from, "row": row, "town": town_, "net": Network.new(), "bridges": []}
				if not remote_town.is_empty(): _out.remote_town = remote_town
			1:
				if not _out.net.open(from.path_join("town")):
					_fail()
					return true
				if consume_staged: _drop_file(from.path_join("town/network.json"))
			2:
				_out.photo = Surface.picture(from.path_join("ground.webp"))
				if consume_staged:
					_drop_file(from.path_join("ground.webp"))
					_drop_file(from.path_join("ground.atex"))
				if _out.photo == null:
					_fail()
					return true
			3:
				_out.bed = _bed_picture(_out.town.land.heights)
			4:
				for what in ["shore", "falls", "parked", "people"]:
					var p := from.path_join(what + ".json")
					if FileAccess.file_exists(p):
						_out[what] = JSON.parse_string(FileAccess.get_file_as_string(p))
						if consume_staged: _drop_file(p)
				if look.get("sea", {}): _out.swell = Sea.bent(from)
				if consume_staged:
					_drop_file(from.path_join("swell.json"))
					_drop_file(from.path_join("swell.bin"))
			5:
				var gpath := from.path_join("growth.json")
				if FileAccess.file_exists(gpath):
					var grown := Growth.new()
					var ok := grown.open_floor(gpath) if (not look.is_empty() and not look.has("plants")) else grown.open(gpath, _out.town.land.heights)
					if ok: _out.growth = grown
					if consume_staged:
						_drop_file(gpath)
						_drop_file(from.path_join("growth.bin"))
			6:
				if _out.has("growth") and _out.growth.below:
					var bpath := from.path_join(_out.growth.below)
					_out.below = Surface.picture(bpath)
					if consume_staged:
						_drop_file(bpath)
						_drop_file(bpath.get_basename() + ".atex")
			7:
				if FileAccess.file_exists(from.path_join("houses/index.json")):
					_out.houses = JSON.parse_string(FileAccess.get_file_as_string(from.path_join("houses/styles.json")))
				var shelf := from.path_join("bridges")
				if DirAccess.dir_exists_absolute(shelf): _bridge_names = DirAccess.get_directories_at(shelf)
			_:
				if _bridge_idx < _bridge_names.size():
					var shelf := from.path_join("bridges")
					var bdir := shelf.path_join(_bridge_names[_bridge_idx])
					var bridge := Bridge.new()
					bridge.materials = look.get("bridges", {})
					_out.bridges.append(bridge)
					var ok := bridge.open(bdir, _out.town.footing)
					if consume_staged: _drop_dir(bdir)
					if not ok:
						_fail()
						return true
					_bridge_idx += 1
					return false
				result = _out
				done = true
				return true
		_step += 1
		if _step == 8 and _bridge_names.is_empty():
			result = _out
			done = true
			return true
		return false

	func _fail() -> void:
		for one in _out.get("bridges", []):
			if is_instance_valid(one): one.free()
		_out.clear()
		result.clear()
		done = true


## Truncate and unlink staged files already consumed by Stretch.read(), keeping only houses/ for Stretch.take() / end_at().
static func drop_staged_core(from: String) -> void:
	if from.is_empty() or not DirAccess.dir_exists_absolute(from): return
	for f in ["town/town.json", "town/land.bin", "town/levels.bin", "town/buildings.json", "town/network.json",
			"ground.webp", "ground.atex", "floor.webp", "floor.atex", "growth.json", "growth.bin",
			"swell.json", "swell.bin", "shore.json", "falls.json", "parked.json", "people.json"]:
		Reader._drop_file(from.path_join(f))
	Reader._drop_dir(from.path_join("bridges"))


## All of it that needs no scene, or {} if there is no such stretch. `row` is its line in the list of tools/landscape/onward.py, and `look` as for take().
static func read(from: String, row := {}, look := {}) -> Dictionary:
	var town_ := Town.read(from.path_join("town"))
	if town_.is_empty() or not town_.has("land"): return {}
	var out := {"folder": from, "row": row, "town": town_, "net": Network.new(), "photo": Surface.picture(from.path_join("ground.webp")), "bed": picture(town_.land.heights)}
	if out.photo == null or not out.net.open(from.path_join("town")): return {}
	for what in ["shore", "falls", "parked", "people"]:
		if FileAccess.file_exists(from.path_join(what + ".json")): out[what] = JSON.parse_string(FileAccess.get_file_as_string(from.path_join(what + ".json")))
	if FileAccess.file_exists(from.path_join("growth.json")):
		var grown := Growth.new()
		var gpath := from.path_join("growth.json")
		var ok := grown.open_floor(gpath) if (not look.is_empty() and not look.has("plants")) else grown.open(gpath, town_.land.heights)
		if ok: out.growth = grown
		if out.has("growth") and grown.below: out.below = Surface.picture(from.path_join(grown.below))
	if look.get("sea", {}): out.swell = Sea.bent(from)
	if FileAccess.file_exists(from.path_join("houses/index.json")): out.houses = JSON.parse_string(FileAccess.get_file_as_string(from.path_join("houses/styles.json")))
	out.bridges = []
	var shelf := from.path_join("bridges")
	if DirAccess.dir_exists_absolute(shelf):
		for name in DirAccess.get_directories_at(shelf):
			var bridge := Bridge.new()
			bridge.materials = look.get("bridges", {})
			out.bridges.append(bridge)
			if bridge.open(shelf.path_join(name), town_.footing): continue
			# A road over a hole is no road.
			for one in out.bridges: one.free()
			return {}
	return out


## The heights as a picture for the sea, half as fine as the ground: a seabed has no more to tell.
## Converts in row bands so a large stretch never allocates a full 32-bit float byte copy beside the grid.
static func picture(heights: Land.Heights) -> ImageTexture:
	return Reader._bed_picture(heights)


## `look`, what all stretches have in common:
##   scans      environment/scanned.gd, open
##   ground     which scan is what, as in landscape/ground.gd: {"plants", "soil", "rock", "cliff"}
##   finishes   materials of the streets by finish, for town.gd
##   bridges    materials of bridges by finish
##   sea        {"level", "wind", "way": [x, z], "swell", "length"}, or none for dry country. A bay's murky water adds "fades", "deep", "sand" as in water/sea.gd, tint()
##   cars, people   shelves for those who stand there: "res://assets/cars", "res://assets/people/lookout"
##   bind       a function that gets every new material that shows the air, such as light_rig.gd's bind()
##   houses     what the fronts of houses are told: a function that gets each new fronts/fronts.gd before its setup()
##   scrub      metres from which on the ground itself looks like scrub, as nobody draws it any more
##   shade      metres to which the sun's shade is drawn, 100 as Godot has it: directional_shadow_max_distance
##   reach      metres to which streets are seen, 4000
func take(got: Dictionary, look: Dictionary) -> bool:
	if got.is_empty(): return false
	folder = got.folder
	_look = look
	var row: Dictionary = got.row
	id = row.get("id", folder.get_file())
	name = id
	if row.has("at"): at = Vector2i(int(row.at[0]), int(row.at[1]))
	if row.has("own"): own = Rect2(row.own[0], row.own[1], row.own[2] - row.own[0], row.own[3] - row.own[1])
	ends = row.get("ends", []).map(func(side): return int(side))
	if row.has("open"): own = own.merge(_beyond(got.town.land.heights, int(row.open)))
	net = got.net
	shore = got.get("shore", {})
	growth = got.get("growth")
	var water: Dictionary = look.get("sea", {})
	var frame := Rect2(got.town.land.heights.x, got.town.land.heights.z, (got.town.land.heights.columns - 1) * got.town.land.heights.cell, (got.town.land.heights.rows - 1) * got.town.land.heights.cell)
	land = Land.new()
	add_child(land)
	land.own = own
	if look.has("incremental"): land.incremental = bool(look.incremental)
	land.material = Surface.surface(look.scans, got.photo, frame, look.ground)
	land.material.set_shader_parameter("scrub", Vector2(look.get("scrub", 0.0) if growth else 0.0, 2.4))
	if got.get("below"): Surface.below(land.material, got.below, growth.ground(), look.get("shade", 100.0))
	if water:
		land.water = water.level
		land.material.set_shader_parameter("water", water.level)
	land.take(got.town.land)
	materials.append(land.material)
	town = Town.new()
	add_child(town)
	town.own = own
	town.reach = look.get("reach", 4000.0)
	if look.has("later"): town.later = look.later
	if got.has("remote_town"): town.remote_folder = str(got.remote_town)
	if look.has("incremental"): town.incremental = bool(look.incremental)
	town.materials = look.get("finishes", {}).duplicate()
	# The town draws the strip beside its roads. It is the same ground.
	for finish in GROUND: town.materials[finish] = land.material
	if got.get("houses") is Dictionary:
		_styles = got.houses
		_build(look)
	town.take(got.town)
	town.footing.beyond = land
	if water:
		sea = Sea.new()
		add_child(sea)
		sea.setup(water.level, got.bed, Rect2(frame.position - Vector2.ONE * land.cell * 0.5, frame.size + Vector2.ONE * land.cell), got.photo, frame)
		sea.blow(water.wind, Vector2(water.way[0], water.way[1]), water.swell, water.length)
		sea.tint(water)
		# Reckoned for another swell it is of no use here.
		var swell: Dictionary = got.get("swell", {})
		if Sea.fits(swell, Vector2(water.way[0], water.way[1]), water.length):
			sea.bend(swell.late, swell.frame)
			_swell = swell.frame
		materials.append(sea.water)
	for one in got.get("falls", {}).get("falls", []):
		var fall := Fall.new()
		add_child(fall)
		if not fall.setup(one, land):
			fall.free()
			continue
		falls.append(fall)
		materials.append_array(fall.materials)
	claim()
	for mat in materials:
		if look.has("bind"): look.bind.call(mat)
		mat.set_shader_parameter("anka_air_share", 1.0)
	# Both neighbours know a bridge near their line. It is drawn by the one in whose ground its middle lies, and so with all that stands there.
	bridges.assign(got.bridges)
	for bridge in bridges:
		add_child(bridge)
		bridge.visible = own.has_point(bridge.middle)
	for what in ["parked", "people"]:
		if got.has(what): got[what] = got[what].filter(func(one): return own.has_point(Vector2(one.at[0], one.at[1])))
	# Those who stand there come when somebody comes near them.
	if got.has("parked") and look.has("cars"): _to_come.append(func():
		parked = Parked.new()
		add_child(parked)
		parked.beside(got.parked, look.cars, town.footing))
	if got.has("people") and look.has("people"): _to_come.append(func():
		visitors = Visitors.new()
		add_child(visitors)
		visitors.set_down(got.people, look.people, town.footing))
	return true


# The houses as they were measured, and none of the town's.
func _build(look: Dictionary) -> void:
	town.without = []
	houses = Fronts.new()
	houses.own = own
	houses.together = true
	if look.has("houses"): look.houses.call(houses)
	add_child(houses)
	if not houses.setup(_styles, folder.path_join("houses"), look.scans if DisplayServer.get_name() != "headless" else null):
		houses.free()
		houses = null
		return
	houses.boxes()
	houses.lie()
	if _lit: houses.light(_lit[0], _lit[1], _lit[2])
	town.without = ["wall", "roof"]
	if look.has("bind"):
		for mat in houses.materials(): look.bind.call(mat)


# Where the road ends for now, all ground that is known is drawn: the half beyond that side as well.
func _beyond(heights: Land.Heights, side: int) -> Rect2:
	var low := own.position
	var high := own.end
	match side:
		0: low.x = heights.x
		1: low.y = heights.z
		2: high.x = heights.x + (heights.columns - 1) * heights.cell
		3: high.y = heights.z + (heights.rows - 1) * heights.cell
	return Rect2(low, high - low)


## The road does not go on through that side after all, so all ground that is known there is drawn.
func end_at(side: int) -> void:
	own = own.merge(_beyond(land.heights, side))
	land.own = own
	land.take({"heights": land.heights, "taken": land._taken})
	town.own = own
	if houses:
		houses.free()
		_build(_look)
	town.take({"folder": town.folder, "plan": town.plan, "footing": town.footing, "land": town.ground})
	for bridge in bridges: bridge.visible = own.has_point(bridge.middle)
	claim()


## Which falls are drawn here: those that land in this ground or a step beyond it. Neighbours reckon a fall each on its own map, some centimetres apart, so at a line both may claim it. The road
## lets one of them have it.
func claim() -> void:
	for fall in falls: fall.visible = own.grow(1.0).has_point(Vector2(fall.foot.x, fall.foot.z))


## Its place in the world, where the world's zero lies at `origin` on the road's map. Patterns stay where they are.
func lie(origin: Vector2i) -> void:
	position = Vector3(at.x - origin.x, 0, at.y - origin.y)
	for mat in materials: mat.set_shader_parameter("anka_origin", Vector2(origin))
	if houses: houses.lie()
	# Pictures of the ground lie on the ground.
	var first := Vector2(land.x + position.x, land.z + position.z)
	var size := Vector2((land.columns - 1) * land.cell, (land.rows - 1) * land.cell)
	land.material.set_shader_parameter("photo_frame", Vector4(first.x, first.y, 1.0 / size.x, 1.0 / size.y))
	if growth:
		var under: Rect2 = growth.ground()
		land.material.set_shader_parameter("below_frame", Vector4(under.position.x + position.x, under.position.y + position.z, 1.0 / under.size.x, 1.0 / under.size.y))
	if sea:
		sea.water.set_shader_parameter("photo_frame", Vector4(first.x, first.y, 1.0 / size.x, 1.0 / size.y))
		sea.water.set_shader_parameter("bed_frame", Vector4(first.x - land.cell * 0.5, first.y - land.cell * 0.5, 1.0 / (size.x + land.cell), 1.0 / (size.y + land.cell)))
		if _swell.has_area(): sea.water.set_shader_parameter("late_frame", Vector4(_swell.position.x + position.x, _swell.position.y + position.z, 1.0 / _swell.size.x, 1.0 / _swell.size.y))


## Its own ground in the world.
func box() -> Rect2: return Rect2(own.position + Vector2(position.x, position.z), own.size)


## Metres from its own ground to somebody in the world. 0 inside.
func away(from: Vector3) -> float:
	var p := Vector2(from.x, from.z)
	var b := box()
	return p.distance_to(p.clamp(b.position, b.end))


## Light on level ground outside, the way to the sun, and the share of rooms with a lamp on: fronts/fronts.gd, light().
func light(outside: Vector3, sun: Vector3, lit: float) -> void:
	_lit = [outside, sun, lit]
	if houses: houses.light(outside, sun, lit)


func complete(eye: Vector3) -> bool: return land.complete() and town.complete(eye)


## All that is in sight, at once: behind a curtain.
func fill(eye: Vector3) -> void:
	town.fill(eye)
	if houses: houses.fill(eye - position)
	land.fill(eye)
	while _to_come: _to_come.pop_front().call()


func follow(dt: float, eye: Vector3) -> void:
	town.follow(eye)
	if houses: houses.follow(eye - position)
	land.follow(eye)
	if sea: sea.show_at(dt, eye)
	for fall in falls: if fall.visible: fall.show_at(dt)
	var far := away(eye)
	if far < NEARER and _to_come: _to_come.pop_front().call()
	if far > CLOSE: return
	if parked: parked.sync(eye - position)
	if visitors: visitors.step(dt, eye - position)


func _exit_tree() -> void:
	materials.clear()
	bridges.clear()
	falls.clear()
	_to_come.clear()
	_look = {}
	growth = null
	net = null

extends Node3D
## What the story sounds like where one is: the car, the air, steps, cars that go by, and what a place says of itself in its venue file:
##
##   "heard": rows of audio/place_sound.gd, `at` an anchor's name or [x, y, z] in the place's own metres. `bank` names another set of
##   recordings than the everyday ones, "cafe" of assets/sounds: a page fetches that on the way, and it is heard once it is there
##   "rooms": [{"ring": [[x, z], ...], "step": "step_wood", "shut": 26, "open": 9}]   what its walls take in dB, with the door shut and open
##
## Without recordings it is quiet.

const Bank := preload("res://addons/anka_world/audio/bank.gd")
const Later := preload("res://addons/anka_world/onward/later.gd")
const Voices := preload("res://addons/anka_world/audio/voices.gd")
const Acoustics := preload("res://addons/anka_world/audio/acoustics.gd")
const Outdoors := preload("res://addons/anka_world/audio/outdoors.gd")
const AirSound := preload("res://addons/anka_world/audio/air_sound.gd")
const CarSound := preload("res://addons/anka_world/audio/car_sound.gd")
const CoastSound := preload("res://addons/anka_world/audio/coast_sound.gd")
const PlaceSound := preload("res://addons/anka_world/audio/place_sound.gd")
const BANK := "res://assets/sounds/%s/sounds"
const STEP := 50.0
## What the player does is heard as if beside them, also where the eye hangs behind a wall.
const HERE := {"occlude": false}

var bank: Bank
var voices := Voices.new()
## Which room one is in, and what its walls take from whatever sounds elsewhere.
var acoustics := Acoustics.new()
var air := AirSound.new()
var car := CarSound.new()
## The sea, along the shore of a road's stretches, or of a town whose place says where it breaks.
var coast := CoastSound.new()
var _shore = null
var places := {}
## dB that walls take from what is outside, at the ear.
var loss: float:
	get: return acoustics.outdoor_loss_db()
var _game
var _phase := 0.0
var _door := {}
var _prefetched := false


func setup(game) -> void:
	_game = game
	for node in [voices, air, car, coast]: add_child(node)
	bank = _open("everyday")
	if bank == null: return
	Bank.protect()
	voices.setup(bank)
	# The glass of the car dulls the world as well, so that is done once for both, in hear().
	acoustics.muffle_outdoors_bus = false
	# A kerb is no bomb.
	acoustics.blast_effect = false
	voices.acoustics = acoustics
	air.setup(bank)
	coast.setup(bank, {"level": 0.0, "shore": []}, Flat.new())
	if game.ride:
		car.setup(bank, voices, game.ride.car)
		game.ride.bumped.connect(func(closing): car.knock(closing, _inside()))
	settle()


func open_deferred_everyday(later_node: Object) -> Bank:
	var at := BANK % "everyday"
	if later_node == null or not FileAccess.file_exists(at + ".json"): return null
	return Bank.open_later(at + ".json", at.get_base_dir().path_join("clips"), later_node)


func _open(name: String) -> Bank:
	var at := BANK % name
	if FileAccess.file_exists(at + ".bin") and Later.whole(at.get_base_dir()):
		return Bank.open(at + ".json", at + ".bin") if FileAccess.file_exists(at + ".json") else null
	if name == "everyday" and _game != null and _game.later != null and FileAccess.file_exists(at + ".json"):
		return open_deferred_everyday(_game.later)
	return null


class Flat extends RefCounted:
	func height_at(_x: float, _z: float) -> float: return 0.0


# Whose shore it is now. Told apart by what of it is there, so that the ear hears on while stretches come and go.
func _sea(dt: float, ear: Vector3, all: float) -> void:
	var road = _game.road
	var beach = null
	if road != null and road.here == null: road = null
	if road == null:
		for id in _game.extra_shells:
			var root = _game.extra_shells[id].root
			if is_instance_valid(root) and "coast" in root and is_instance_valid(root.coast) and root.coast.shore: beach = root.coast
	var now := [road.get_instance_id(), road.stretches.keys(), road.origin] if road != null else [beach.get_instance_id()] if beach != null else []
	if now != _shore:
		# The same road goes on under the ear. Anything else is another sea.
		var by := Vector3.INF
		if road != null and _shore and _shore[0] == now[0]:
			var moved: Vector2i = _shore[2] - now[2]
			by = Vector3(moved.x, 0, moved.y)
		_shore = now
		if road != null:
			var line: Dictionary = road.shore()
			if by.is_finite(): coast.carry_over(line, road, by)
			else: coast.along(line, road)
			var waves: Dictionary = road.look.get("sea", {})
			coast.swell(float(waves.get("swell", 1.6)), float(waves.get("length", 110.0)))
		elif beach != null:
			coast.along(beach.shore, beach.shore.ground)
			coast.swell(beach.swell.x, beach.swell.y)
		else: coast.along({"level": 0.0, "shore": []}, Flat.new())
	coast.sync(dt, ear, all)


## A film or a station plays on the page: the world goes on more quietly behind it.
func step_back(on: bool) -> void:
	var was := AudioServer.get_bus_volume_db(0)
	create_tween().tween_method(func(db: float): AudioServer.set_bus_volume_db(0, db), was, -14.0 if on else 0.0, 0.6)


func _inside() -> bool: return _game.ride and _game.ride.seated and not _game.ride.outside


## The places of this scene, once they are mounted. Recordings that are still on their way are heard once they are there.
func settle() -> void:
	for id in places: places[id].queue_free()
	places.clear()
	acoustics.clear_rooms()
	_door.clear()
	if bank == null or _game == null: return
	for id: String in _game.shells:
		var shell = _game.shells[id]
		var venue: Dictionary = _game.journey.venues.get(id, {})
		acoustics.add_rooms(id, venue.get("rooms", []), shell.frame, func(_room): return 1.0 if not shell.has_door() or shell.door_open() else 0.0)
		if not venue.has("heard"): continue
		var here := PlaceSound.new()
		add_child(here)
		places[id] = here
		here.setup_venue(venue, shell.frame, shell.anchors, bank, voices, _open_set)


func _open_set(name: String) -> Bank:
	var set := _open(name)
	if set != null and name == "cafe": prefetch_cafe()
	return set


## Prefetch café one-shot clips (e.g. till) when approaching or opening the café.
func prefetch_cafe() -> void:
	if bank == null or not bank.is_deferred(): return
	for i in bank.clips.get("till", []).size():
		bank.prefetch("till", i, 20.0)


## The room somebody is in, with the place it belongs to as `owner`; empty in the open.
func room(at: Vector3) -> Dictionary: return acoustics.room_at(at)


## Prefetch car and foot one-shot clips on a deferred bank ahead of their first trigger.
func prefetch_everyday() -> void:
	if bank == null or not bank.is_deferred() or _prefetched: return
	_prefetched = true
	for clip_name in ["step_wood", "step_stone", "door_open", "door_shut", "door_shut_in", "indicator", "wiper"]:
		for i in bank.clips.get(clip_name, []).size():
			bank.prefetch(clip_name, i, 50.0)


func hear(dt: float) -> void:
	if bank == null or dt <= 0.0: return
	if bank.is_deferred() and not _prefetched: prefetch_everyday()
	var ear: Vector3 = _game.camera.global_position
	acoustics.sync(dt, ear)
	voices.listener = ear
	if _game.ride:
		var load: float = maxf(0.0, _game.hud.keys.way("move", "car").y) if _inside() else 0.0
		car.sync(dt, ear, {"inside": _inside(), "awake": _game.ride.seated, "load": load})
	if not _inside(): Outdoors.muffle(clampf(loss / 30.0, 0.0, 1.0), dt)
	var all := loss + car.loss
	air.sync(dt, {"night": 1.0 - _game.rig.day, "leaves": 0.6, "loss": all})
	_sea(dt, ear, all)
	for id in places: places[id].sync(dt, ear, NAN, car.loss)
	# A step whenever a foot comes down, on what lies there.
	if floori(_game.walker.phase) != floori(_phase) and _game.state() == "foot":
		voices.play(acoustics.room_step(_game.walker.body), STEP, _game.walker.body, &"Master", 0.06, 0.0, HERE)
	_phase = _game.walker.phase
	for id in _game.shells:
		var shell = _game.shells[id]
		if not shell.has_door(): continue
		for dkey in shell.door_positions():
			var open: bool = shell.door_open(dkey)
			if _door.has(dkey) and _door[dkey] != open: voices.play("door_open" if open else "door_shut", 58.0, shell.door_positions()[dkey], &"Master", 0.04, 0.0, HERE)
			_door[dkey] = open


## One sound at the ear or at a point: a till, a cup.
func say(clip: String, level: float, at = null) -> void:
	if bank: voices.play(clip, level, at, &"Master", 0.04, 0.0, HERE)

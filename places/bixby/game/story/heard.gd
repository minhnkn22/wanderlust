extends Node3D
## What the story sounds like where one is: the car, the air, steps, cars that go by, and what a place says of itself in its venue file:
##
##   "heard": rows of audio/place_sound.gd, `at` an anchor's name or [x, y, z] in the place's own metres
##   "rooms": [{"ring": [[x, z], ...], "step": "step_wood", "shut": 26, "open": 9}]   what its walls take in dB, with the door shut and open
##
## Without recordings it is quiet.

const Bank := preload("res://addons/anka_world/audio/bank.gd")
const Voices := preload("res://addons/anka_world/audio/voices.gd")
const Outdoors := preload("res://addons/anka_world/audio/outdoors.gd")
const AirSound := preload("res://addons/anka_world/audio/air_sound.gd")
const CarSound := preload("res://addons/anka_world/audio/car_sound.gd")
const PlaceSound := preload("res://addons/anka_world/audio/place_sound.gd")
const BANK := "res://assets/sounds/everyday/sounds"
const STEP := 50.0

var bank: Bank
var voices := Voices.new()
var air := AirSound.new()
var car := CarSound.new()
var places := {}
## dB that walls take from what is outside, at the ear.
var loss := 0.0
var _game
var _rooms := {}
var _phase := 0.0
var _door := {}


func setup(game) -> void:
	_game = game
	for node in [voices, air, car]: add_child(node)
	if not FileAccess.file_exists(BANK + ".json"): return
	bank = Bank.open(BANK + ".json", BANK + ".bin")
	if bank == null: return
	Bank.protect()
	voices.setup(bank)
	air.setup(bank)
	if game.ride:
		car.setup(bank, voices, game.ride.car)
		game.ride.bumped.connect(func(closing): car.knock(closing, _inside()))
	settle()


func _inside() -> bool: return _game.ride and _game.ride.seated and not _game.ride.outside


## The places of this scene, once they are mounted.
func settle() -> void:
	for id in places: places[id].queue_free()
	places.clear()
	_rooms.clear()
	_door.clear()
	if bank == null or _game == null: return
	for id: String in _game.shells:
		var shell = _game.shells[id]
		var venue: Dictionary = _game.journey.venues.get(id, {})
		_rooms[id] = []
		for room: Dictionary in venue.get("rooms", []):
			var ring := PackedVector2Array()
			for p in room.ring:
				var at: Vector3 = shell.frame * Vector3(p[0], 0, p[1])
				ring.append(Vector2(at.x, at.z))
			_rooms[id].append({"ring": ring, "room": room})
		if not venue.has("heard"): continue
		var one := PlaceSound.new()
		add_child(one)
		one.setup(bank, voices, venue.heard, func(at): return shell.anchors.get(at, Vector3.INF) if at is String else shell.frame * Vector3(at[0], at[1], at[2]))
		places[id] = one


## The room somebody is in, with the place it belongs to; empty in the open.
func room(at: Vector3) -> Dictionary:
	for id in _rooms:
		for one in _rooms[id]:
			if absf(at.y - _game.shells[id].frame.origin.y) < 4.0 and Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), one.ring):
				return {"id": id, "room": one.room}
	return {}


func hear(dt: float) -> void:
	if bank == null or dt <= 0.0: return
	var ear: Vector3 = _game.camera.global_position
	voices.listener = ear
	var here := room(ear)
	var walls := 0.0
	if here:
		var shell = _game.shells[here.id]
		walls = float(here.room.get("open" if not shell.has_door() or shell.door_open() else "shut", 20.0))
	loss = move_toward(loss, walls, dt * 40.0)
	if _game.ride:
		var load: float = maxf(0.0, _game.hud.keys.way("move", "car").y) if _inside() else 0.0
		car.sync(dt, ear, {"inside": _inside(), "awake": _game.ride.seated, "load": load})
	if not _inside(): Outdoors.muffle(clampf(loss / 30.0, 0.0, 1.0), dt)
	var all := loss + car.loss
	air.sync(dt, {"night": 1.0 - _game.rig.day, "leaves": 0.6, "loss": all})
	for id in places: places[id].sync(dt, ear, all)
	# A step whenever a foot comes down, on what lies there.
	if floori(_game.walker.phase) != floori(_phase) and _game.state() == "foot":
		var under := room(_game.walker.body)
		voices.play(str(under.room.get("step", "step_stone")) if under else "step_stone", STEP, _game.walker.body, &"Master", 0.06)
	_phase = _game.walker.phase
	for id in _game.shells:
		var shell = _game.shells[id]
		if not shell.has_door(): continue
		var open: bool = shell.door_open()
		if _door.has(id) and _door[id] != open: voices.play("door_open" if open else "door_shut", 58.0, shell.anchors.get("door"), &"Master")
		_door[id] = open


## One sound at the ear or at a point: a till, a cup.
func say(clip: String, level: float, at = null) -> void:
	if bank: voices.play(clip, level, at)

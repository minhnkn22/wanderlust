extends Node3D
# What is heard, from recordings and at the levels a meter would show: the player's car, those that pass, steps, leaves by day and crickets by night.
# The recordings are Atum World's everyday sounds. None is from Hanoi.

const Bank := preload("res://addons/anka_world/audio/bank.gd")
const Voices := preload("res://addons/anka_world/audio/voices.gd")
const Passes := preload("res://addons/anka_world/audio/passes.gd")
const Outdoors := preload("res://addons/anka_world/audio/outdoors.gd")
const AirSound := preload("res://addons/anka_world/audio/air_sound.gd")
const CarSound := preload("res://addons/anka_world/audio/car_sound.gd")
const CoastSound := preload("res://addons/anka_world/audio/coast_sound.gd")
const SHORE := "res://data/ground/shore.json"
const AT := "res://assets/sounds/everyday/sounds"
# How many trees and crickets there are to be heard, as shares of all that air_sound.gd has.
const LEAVES := 0.95
const CRICKETS := 0.93

var main
var bank: Bank
var voices := Voices.new()
var passes := Passes.new()
var air := AirSound.new()
var car := CarSound.new()
## Small waves on the beach of the salt lagoon.
var coast: CoastSound
var muted := false
var _late := 0.0
var _beach := Vector2.ZERO
var _phase := 0.0


func setup(place) -> void:
	main = place
	bank = Bank.open(AT + ".json", AT + ".bin")
	Bank.protect()
	for node in [voices, passes, air, car]: add_child(node)
	voices.setup(bank)
	air.setup(bank)
	passes.setup(bank, Outdoors.setup())
	if FileAccess.file_exists(SHORE):
		coast = CoastSound.new()
		add_child(coast)
		var shore: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHORE))
		coast.setup(bank, shore, Level.new())
		# Nothing on level ground hides a wave, so that few looks at it do.
		coast.budget = 40
		for row in shore.shore: _beach += Vector2(row[0], row[1]) / shore.shore.size()
		var waves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/surfaces.json")).evening.waves
		coast.swell(waves.high, waves.long)
	if not main.ride: return
	car.setup(bank, voices, main.ride.car)
	main.ride.bumped.connect(func(closing): car.knock(closing, inside()))


func inside() -> bool:
	return main.ride and main.ride.seated and main.parts.driving.seat() == "seat"


func step(dt: float, eye: Vector3) -> void:
	if dt <= 0.0 or not bank or main.capturing: return
	voices.listener = eye
	if main.ride:
		car.sync(dt, eye, {"inside": inside(), "awake": main.ride.seated or main.ride.signals == 2, "rain": main.rain, "horn": main.hud.keys.held("horn", "car") and main.state() == "car", "load": maxf(0.0, main.hud.keys.way("move", "car").y)})
	# Who passes is asked twenty times a second: with a hundred vehicles about, asking is what takes the time.
	_late += dt
	if _late >= 0.05:
		var others := {}
		for v in main.traffic.vehicles:
			# There is no recording of a motorbike yet, and a car's would be wrong. Nobody hears one three streets away.
			if v.away or v.kind.as == "motorcycle" or main.ride and is_same(v, main.ride.driver.me): continue
			var at: Vector3 = main.traffic.pose(v).origin
			if at.distance_squared_to(eye) < 150.0 * 150.0: others[v.id] = at + Vector3.UP * 0.4
		passes.update(_late, eye, others, car.loss)
		_late = 0.0
	air.sync(dt, {"rain": main.rain, "night": 1.0 - main.rig.day, "leaves": LEAVES, "crickets": CRICKETS, "loss": car.loss})
	# A kilometre inland there is nothing to hear of it.
	if coast and Vector2(eye.x - _beach.x, eye.z - _beach.y).length() < 700.0: coast.sync(dt, eye, car.loss)
	# A step whenever a foot comes down.
	if floori(main.walker.phase) != floori(_phase) and main.state() == "foot": voices.play("step_stone", 50.0, main.walker.body, &"Master", 0.06)
	_phase = main.walker.phase


func act(id: String) -> bool:
	if id != "mute": return false
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	main.hud.say("Sound off" if muted else "Sound on")
	return true


# The delta is as level as it looks.
class Level:
	func height_at(_x: float, _z: float) -> float: return 0.0

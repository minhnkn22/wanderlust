extends Node3D
# What is heard, from recordings and at the levels a meter would show: the player's car, those that pass, steps, leaves by day and crickets by
# night. Who sounds is in main.heard, which `driving` and `life` write. The recordings are Atum World's everyday sounds. None is from Hanoi.

const Bank := preload("res://addons/anka_world/audio/bank.gd")
const Bed := preload("res://addons/anka_world/audio/bed.gd")
const Voices := preload("res://addons/anka_world/audio/voices.gd")
const Passes := preload("res://addons/anka_world/audio/passes.gd")
const Outdoors := preload("res://addons/anka_world/audio/outdoors.gd")
const AT := "res://assets/sounds/everyday/sounds"
const NONE := -60.0

var main
var bank: Bank
var beds := {}
var voices := Voices.new()
var passes := Passes.new()
var muted := false
var _phase := 0.0
var _night := 0.0
var _tick := false
var _door := 0.0


func setup(place) -> void:
	main = place
	bank = Bank.open(AT + ".json", AT + ".bin")
	Bank.protect()
	var out := Outdoors.setup()
	add_child(voices)
	voices.setup(bank)
	add_child(passes)
	passes.setup(bank, out)
	for name in ["motor", "tyres", "cabin_road", "cabin_wind", "horn", "wind", "leaves", "crickets"]:
		var player := AudioStreamPlayer.new()
		player.bus = out if name in ["wind", "leaves", "crickets", "tyres"] else &"Master"
		add_child(player)
		beds[name] = Bed.new(bank, name, player)


func lit(sun_height: float) -> void:
	_night = 1.0 - smoothstep(-0.1, 0.05, sun_height)


func step(dt: float, eye: Vector3) -> void:
	if dt <= 0.0 or not bank: return
	var car: Dictionary = main.heard.get("car", {})
	var within: bool = car.get("within", false)
	var speed: float = absf(car.get("speed", 0.0))
	voices.listener = eye
	Outdoors.muffle(1.0 if within else 0.0, dt)
	# Shut glass takes about 24 dB(A).
	var loss := 24.0 if within else 0.0
	beds.wind.set_level(36.0 - loss, dt)
	beds.leaves.set_level(33.0 - loss, dt)
	beds.crickets.set_level(40.0 - loss if _night > 0.3 else NONE, dt, 1.5)
	# Rolling noise grows by 9 dB for each doubling of speed, wind by about 15.
	var away: float = eye.distance_to(car.get("at", eye))
	var moves := speed > 0.4
	var rolling := 30.0 * log(maxf(speed, 0.4) / 31.3) / log(10.0)
	var rushing := 50.0 * log(maxf(speed, 0.4) / 31.3) / log(10.0)
	var pitch := clampf(0.7 + speed / 50.0, 0.7, 1.4)
	beds.tyres.set_level(74.0 + rolling - Bank.spread(maxf(away, 4.0) / 4.0) - loss if moves else NONE, dt, 7.0, pitch)
	beds.cabin_road.set_level(63.0 + rolling if within and moves else NONE, dt, 7.0, pitch)
	beds.cabin_wind.set_level(57.0 + rushing if within and moves else NONE, dt, 7.0, 0.9 + speed / 160.0)
	var pulls: float = minf(absf(car.get("load", 0.0)), 4.0)
	beds.motor.set_level(minf(38.0 + 6.0 * speed, 45.0) + 2.0 * pulls - Bank.spread(maxf(away, 2.0) / 2.0) if moves else NONE, dt, 9.0, clampf(0.35 + speed / 16.0, 0.35, 2.6))
	beds.horn.set_level((82.0 if within else 88.0 - Bank.spread(maxf(away, 2.0) / 2.0)) if car.get("horn", false) else NONE, dt, 70.0)
	if car.get("tick", false) != _tick:
		_tick = not _tick
		if within: voices.play("indicator", 44.0)
	var door: float = car.get("door", 0.0)
	if _door < 0.05 and door >= 0.05: voices.play("door_open", 62.0, car.at)
	if _door > 0.12 and door <= 0.12: voices.play("door_shut", 72.0, car.at)
	_door = door
	var bump: float = car.get("bump", 0.0)
	if bump > 0.8: voices.play("crunch", 60.0 + minf(bump * 2.0, 22.0), car.at)
	passes.update(dt, eye, main.heard.get("traffic", {}), loss)
	if not main.ride:
		var phase: float = main.walker.phase
		if floorf(phase) != floorf(_phase) and main.walker.stride.velocity.length() > 0.3: voices.play("step_stone", 50.0, main.walker.body)
		_phase = phase


func _unhandled_key_input(event: InputEvent) -> void:
	if not main or main.capturing or not event.pressed or event.echo or event.physical_keycode != KEY_M: return
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	main.say.emit("Sound off" if muted else "Sound on")

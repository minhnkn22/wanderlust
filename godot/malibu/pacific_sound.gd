extends Node3D
# What Malibu sounds like from where the camera is: sea, weather, night and
# the car. Every sound is a recording from data/sounds, listed with its maker
# in DATA.md. Levels are dB(A) at the ear. See docs/godot-sound.md.
const Bank := preload("res://addons/anka_world/audio/bank.gd")
const Bed := preload("res://addons/anka_world/audio/bed.gd")
const Voices := preload("res://addons/anka_world/audio/voices.gd")
const Outdoors := preload("res://addons/anka_world/audio/outdoors.gd")
const NONE := -100.0
# The swell drawn on the water turns at this rate, in radians a second.
const SWELL := 0.985

var bank: Bank
var voices := Voices.new()
var beds := {}
var breakers: Array[AudioStreamPlayer3D] = []
var field: PackedByteArray
var muted := false
# Set each frame by main.gd.
var shelter := 0.0
var cabin := false
var speed := 0.0
var load := 0.0
var aperture := 0.0
var honking := false
var night := 0.0
# What walls or glass take from outdoor sound at the ear, in dB.
var loss := 0.0
var _turn := 0
var _coming: Dictionary
var _wave := NAN
var _surf := NONE


func setup(tide: PackedByteArray) -> void:
	field = tide
	bank = Bank.open("res://data/sounds.json", "res://data/sounds.bin")
	Bank.protect()
	var out := Outdoors.setup()
	for name in ["shore", "foam", "lapping"]: _bed(name, _spatial(out))
	for name in ["wind", "leaves", "rain", "crickets", "tyres", "tyres_wet", "horn"]: _bed(name, _flat(out))
	for name in ["rain_roof", "cabin_road", "cabin_wind", "motor", "fridge", "window"]: _bed(name, _flat(&"Master"))
	for i in 2: breakers.append(_spatial(out))
	voices.setup(bank)
	add_child(voices)
	_coming = bank.take("breaker")


func _spatial(bus: StringName) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.attenuation_filter_cutoff_hz = 20500.0
	player.panning_strength = 0.6
	player.bus = bus
	add_child(player)
	return player


func _flat(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func _bed(name: String, player: Node) -> void:
	beds[name] = Bed.new(bank, name, player)


func set_muted(value: bool) -> void:
	if muted == value: return
	muted = value
	voices.silence(value)
	if muted:
		for name in beds: beds[name].stop()
		for player in breakers: player.stop()


# src/tide.js uses bilinear interpolation between the 4 m survey vertices.
func distance_at(x: float, z: float) -> float:
	var u := clampf((x + 19000.0) * 0.25, 0.0, 1619.9999)
	var v := clampf((z + 3980.0) * 0.25, 0.0, 469.9999)
	var k := int(u) + 1621 * int(v)
	var a := lerpf(field[k], field[k + 1], u - int(u))
	var b := lerpf(field[k + 1621], field[k + 1622], u - int(u))
	return lerpf(a, b, v - int(v)) - 127.0


# A long shore is a line of sound: 3 dB for each doubling of distance, with
# a little more lost to the air and the ground on the way.
static func surf_level(distance: float) -> float:
	return 67.0 - 10.0 * log(maxf(distance, 6.0) / 6.0) / log(10.0) - 0.035 * maxf(distance - 6.0, 0.0)


func mix_at(p: Vector3, clock: float, rain: float, delta: float) -> void:
	if muted: return
	var x := p.x
	var z := p.z
	var q := distance_at(x, z)
	var grad := Vector3(
		distance_at(x + 8, z) - distance_at(x - 8, z), 0.0,
		distance_at(x, z + 8) - distance_at(x, z - 8)
	)
	var sea := Vector3(0.27, 0, 0.963).lerp(grad.normalized(), smoothstep(2, 12, grad.length()))
	# Offshore the wash broadens below the listener and the fizz comes
	# back from the beach. Avoid a position discontinuity through the head.
	var offshore := smoothstep(-16, 16, q)
	beds.shore.player.position = sea * 3.0 + Vector3.DOWN * (1.0 + 9.0 * offshore)
	for player in breakers: player.position = beds.shore.player.position
	beds.foam.player.position = sea * (4.0 - 7.44 * offshore) + Vector3.DOWN * 1.5

	var distance := maxf(0, -q)
	var shut := 1.0 - aperture if cabin else 0.0
	# Shut glass takes 24 dB(A), a door left open to the street about 12.
	loss = 24.0 * shut + (5.0 if cabin else 0.0) + 13.0 * shelter
	Outdoors.muffle(maxf(shut, 0.3 * shelter), delta)
	_surf = surf_level(distance) + 3.0 * rain - loss
	beds.shore.set_level(_surf - 3.0, delta)
	beds.foam.set_level(_surf - 7.0 - 0.12 * distance - 6.0 * offshore, delta)
	_break(x, z, clock, distance)
	voices.listener = global_position

	var gust := 2.4 * sin(clock * 0.71) + 1.4 * cos(clock * 1.11)
	var inland := smoothstep(30.0, 90.0, distance)
	beds.wind.set_level(39.0 + 15.0 * rain + gust - loss, delta)
	beds.leaves.set_level(35.0 * inland + 9.0 * rain + 1.3 * gust - loss if inland > 0.0 else NONE, delta)
	beds.crickets.set_level(43.0 * inland * (1.0 - rain) - loss if night * inland > 0.3 else NONE, delta, 1.5)
	beds.rain.set_level(41.0 + 22.0 * rain - loss if rain > 0.02 else NONE, delta)
	beds.rain_roof.set_level(42.0 + 22.0 * rain if cabin and rain > 0.02 else NONE, delta)
	_road(rain, delta)
	beds.horn.set_level((82.0 if cabin else 86.0) if honking else NONE, delta, 70.0)


# Each breaker is one recorded wave, started so that it falls when the drawn
# one does. Same retarded phase and group envelope as swell.js surfMix.
func _break(x: float, z: float, clock: float, distance: float) -> void:
	var t := clock - distance / 343.0
	var u := 0.963 * x - 0.27 * z
	var phase := SWELL * t + 0.54 * sin(u * 0.073 + 0.27 * t) + 0.23 * sin(u * 0.194 - 0.39 * t)
	var group := 0.13 * sin(0.279 * t + u * 0.023) + 0.08 * cos(0.19 * t + u * 0.071)
	# Waves are numbered by the turn in which they fall.
	var falls := (phase + 9.0 * 0.344 - 0.25) / TAU
	var lead: float = _coming.peak * SWELL / TAU
	if is_nan(_wave) or absf(_wave - falls - lead) > 1.9: _wave = ceilf(falls + lead)
	if falls + lead < _wave: return
	_wave += 1.0
	var level := _surf + 3.0 + 28.0 * group
	if Bank.gain(level) < -50.0: return
	var player := breakers[_turn]
	_turn = 1 - _turn
	player.stream = _coming.stream
	player.volume_db = Bank.gain(level)
	player.pitch_scale = randf_range(0.93, 1.05)
	player.play()
	_coming = bank.take("breaker")


# Rolling noise grows 9 dB for each doubling of speed, wind noise about 15.
# A Model Y holds about 67 dB(A) at 70 mph with the windows shut. That is
# taken 3 dB lower here, so the radio still carries. The motor is a
# faint whine that is only plain when pulling away.
func _road(rain: float, delta: float) -> void:
	if speed < 0.15:
		for name in ["tyres", "tyres_wet", "cabin_road", "cabin_wind", "motor"]: beds[name].set_level(NONE, delta)
		return
	var rolling := 30.0 * log(speed / 31.3) / log(10.0)
	var rushing := 50.0 * log(speed / 31.3) / log(10.0)
	var pitch := clampf(0.72 + speed / 70.0, 0.72, 1.3)
	var outside := 72.0 + rolling - (22.0 * (1.0 - aperture) + 3.0 if cabin else 0.0)
	var wet := smoothstep(0.05, 0.5, rain)
	beds.tyres.set_level(outside - 14.0 * wet, delta, 7.0, pitch)
	beds.tyres_wet.set_level(outside + 3.0 if wet > 0.0 else NONE, delta, 7.0, pitch)
	beds.cabin_road.set_level(63.0 + rolling if cabin else NONE, delta, 7.0, pitch)
	beds.cabin_wind.set_level(minf(57.0 + 14.0 * aperture + rushing, 76.0) if cabin else NONE, delta, 7.0, 0.9 + speed / 160.0)
	var pulling := 9.0 * clampf(load, 0.0, 1.0) - 8.0 * smoothstep(6.0, 25.0, speed)
	beds.motor.set_level(minf(40.0 + 6.0 * speed, 47.0) + pulling, delta, 9.0, clampf(0.35 + speed / 16.0, 0.35, 2.6))


# The indicator's two notes come from the same switch, on and off.
func tick(on: bool) -> void:
	voices.play("indicator", 50.0 if cabin else 26.0, null, &"Master", 0.02)

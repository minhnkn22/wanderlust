extends Node3D

# The browser's low wash, breaking lip, treble foam and wind. Render the four
# filtered noise loops once. Native players then handle looping and azimuth
# without a streaming generator, per-frame PCM writes or shared bus changes.
const RATE := 22050
var wash := AudioStreamPlayer3D.new()
var foam := AudioStreamPlayer3D.new()
var air := AudioStreamPlayer.new()
var breaker := AudioStreamPlayer3D.new()
var field: PackedByteArray
var muted := false
var shelter := 0.0


func setup(tide: PackedByteArray) -> void:
	field = tide
	for player in [wash, breaker, foam]:
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		player.attenuation_filter_cutoff_hz = 18000.0
		player.panning_strength = 0.6
		add_child(player)
	add_child(air)
	_start(wash, 175.0, 0.0, 3)
	_start(breaker, 850.0, 220.0, 4)
	_start(foam, 5100.0, 2100.0, 3)
	_start(air, 295.0, 65.0, 5)
	vehicle_audio()


func _start(player, high: float, low: float, seconds: int) -> void:
	var noise := RandomNumberGenerator.new()
	noise.seed = int(high)
	var samples := PackedByteArray()
	var size := RATE * seconds
	samples.resize(size * 2)
	var a := 1.0 - exp(-TAU * high / RATE)
	var b := 1.0 - exp(-TAU * low / RATE)
	var lp := 0.0
	var bass := 0.0
	for i in size:
		lp += a * (noise.randf_range(-1.0, 1.0) - lp)
		bass += b * (lp - bass)
		var fade := minf(1.0, mini(i, size - 1 - i) / 160.0)
		samples.encode_s16(i * 2, int((lp - bass) * 22200.0 * fade))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = size
	clip.data = samples
	player.stream = clip
	player.volume_db = -80.0
	if not muted:
		player.play()


func set_muted(value: bool) -> void:
	if muted == value:
		return
	muted = value
	for player in get_children():
		# The first spatial playback is deferred until the physics frame.
		# Pausing an unstarted stream would still let it become audible.
		if player == relay: continue
		if muted:
			player.stop()
			player.volume_db = -80.0
		else:
			player.play()


# src/tide.js uses bilinear interpolation between the 4 m survey vertices.
func distance_at(x: float, z: float) -> float:
	var u := clampf((x + 19000.0) * 0.25, 0.0, 1619.9999)
	var v := clampf((z + 3980.0) * 0.25, 0.0, 469.9999)
	var k := int(u) + 1621 * int(v)
	var a := lerpf(field[k], field[k + 1], u - int(u))
	var b := lerpf(field[k + 1621], field[k + 1622], u - int(u))
	return lerpf(a, b, v - int(v)) - 127.0


func mix_at(p: Vector3, clock: float, rain: float, delta: float) -> void:
	if muted:
		return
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
	wash.position = sea * 3.0 + Vector3.DOWN * (1.0 + 9.0 * offshore)
	breaker.position = wash.position
	foam.position = sea * (4.0 - 7.44 * offshore) + Vector3.DOWN * 1.5

	# Same retarded phase and group envelope as swell.js surfMix.
	var distance := maxf(0, -q)
	var t := clock - distance / 343.0
	var u := 0.963 * x - 0.27 * z
	var phase := 0.985*t + 0.54*sin(u*0.073 + 0.27*t) + 0.23*sin(u*0.194 - 0.39*t)
	var group := 0.84 + 0.13*sin(0.279*t + u*0.023) + 0.08*cos(0.19*t + u*0.071)
	var crash := smoothstep(0.03, 0.99, cos(phase + 9.0*0.344 - 0.25)) * group
	var fizz := smoothstep(-0.65, 0.91, cos(phase - 0.344 - 0.54))
	var shore := 1.0 - smoothstep(5, 100, distance)
	var ocean := (1.0 - smoothstep(8, 175, distance)) * (1.0 + 0.52 * rain)
	var closed = 1.0-aperture if cabin else 0.0
	ocean *= (1.-.82*closed)*(1.-.62*shelter)
	motor.pitch_scale = (92. + 8.*speed)/92.
	motor.volume_linear = .042*minf(1.,speed/14.)
	tire.pitch_scale = .8 + speed/44.
	tire.volume_linear = minf(.38,speed*.012)*(1.-.73*closed)
	horn.volume_linear = lerpf(horn.volume_linear, (0.2 if cabin else 0.34) if honking else 0.0, 1.0 - exp(-delta * 70.0))
	var blend := 1.0 - exp(-delta * 7.0)
	wash.volume_linear = lerpf(wash.volume_linear, ocean * (0.102 + 0.198*crash), blend)
	breaker.volume_linear = lerpf(breaker.volume_linear, ocean * (0.046 + 0.192*crash), blend)
	var bubbles := shore * (1.0 - 0.54 * offshore) * (0.007 + 0.048 * fizz)
	foam.volume_linear = lerpf(foam.volume_linear, (ocean * bubbles + 0.041 * rain * (1.-.85*shelter))*(1.-.85*closed), blend)
	var wind := (0.037 + 0.12*rain) * (1.0 + 0.29*sin(clock * 0.71) + 0.16*cos(clock * 1.11))
	air.volume_linear = lerpf(air.volume_linear, wind*(1.-.9*closed)*(1.-.91*shelter), blend)

# Use the browser's EV pitch curve and tyre/air attenuation. No streaming
# buffers, generated media downloads or changes to the system audio bus.
var tire := AudioStreamPlayer.new()
var motor := AudioStreamPlayer.new()
var cabin := false
var speed := 0.0
var aperture := 0.0

func vehicle_audio():
	add_child(tire)
	add_child(motor)
	_start(tire, 185., 52., 3)
	var samples := PackedByteArray()
	samples.resize(RATE*2)
	for i in RATE:
		samples.encode_s16(i*2, int(12000*sin(TAU*92.*i/RATE) + 1800*sin(TAU*184.*i/RATE)))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = samples
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = RATE
	motor.stream = clip
	motor.volume_db = -80.
	if not muted:
		motor.play()
	_horn()
	_relay()


# Two electric disc horns a major third apart, as most cars carry. Each is
# a near-square buzz with a rattling plate, so the overtones run high.
var horn := AudioStreamPlayer.new()
var relay := AudioStreamPlayer.new()
var honking := false

func _horn():
	add_child(horn)
	var samples := PackedByteArray()
	samples.resize(RATE * 2)
	# Whole cycles in one second, so the loop has no seam.
	for i in RATE:
		var t := float(i) / RATE
		var sum := 0.0
		for tone in [[415.0, 1.0], [523.0, 0.86]]:
			for k in range(1, 15):
				var f: float = tone[0] * k
				if f > RATE * 0.46: break
				# The dish rings near 2 to 3.5 kHz.
				var ring := 1.0 + 2.2 * exp(-pow((f - 2700.0) / 900.0, 2.0))
				sum += tone[1] * sin(TAU * f * t + k * k * 0.7) / k * ring
		samples.encode_s16(i * 2, int(clampf(sum * 0.26, -1.0, 1.0) * 26000.0))
	horn.stream = _loop(samples)
	horn.volume_db = -80.0
	if not muted: horn.play()


# The indicator's tick and lower tock, a soft knock on a trim panel.
func _relay():
	add_child(relay)
	var samples := PackedByteArray()
	var size := int(RATE * 0.05)
	samples.resize(size * 2)
	for i in size:
		var t := float(i) / RATE
		var knock := sin(TAU * 1450.0 * t) * exp(-t * 210.0) + 0.6 * sin(TAU * 610.0 * t) * exp(-t * 130.0)
		samples.encode_s16(i * 2, int(knock * 15000.0))
	relay.stream = _loop(samples)
	relay.stream.loop_mode = AudioStreamWAV.LOOP_DISABLED


func _loop(samples: PackedByteArray) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = samples
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = samples.size() / 2
	return clip


func tick(on: bool):
	if muted: return
	relay.pitch_scale = 1.0 if on else 0.82
	relay.volume_db = -19.0 if cabin else -34.0
	relay.play()

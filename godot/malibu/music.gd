extends Node

# Keep the browser's media and master gain local to these two players.
const LEVEL := 1.85 * 0.43
var players: Array[AudioStreamPlayer] = []
var current: AudioStreamPlayer
var outgoing: AudioStreamPlayer
var fade_time := 0.0
var target := 0.0
var gain := 0.0
var silent := true
var frozen := false
# In a browser the music travels behind the road.
var _later := preload("res://addons/anka_world/onward/later.gd").new()


func _init() -> void:
	add_child(_later, false, INTERNAL_MODE_FRONT)


func _ready() -> void:
	# Load alongside the other cabin audio, off the driving input path.
	for track in [1, 2]:
		var player := AudioStreamPlayer.new()
		var path := "res://data/music%d.bin" % track
		# In a browser only once somebody wants to hear it: they are 13 MB.
		if _later.here(path): _later.ask(path, _arrived.bind(player))
		else: player.set_meta(&"from", path)
		add_child(player)
		players.append(player)
	set_process(false)


func _arrived(bytes: PackedByteArray, player: AudioStreamPlayer) -> bool:
	player.stream = _clip(bytes)
	# Somebody may have asked for it before it came.
	if player.stream and current == player and not frozen: player.play()
	return player.stream != null


func _clip(bytes: PackedByteArray) -> AudioStreamWAV:
	if bytes.slice(0, 4).get_string_from_ascii() != "MUS1":
		push_error("Rebake music with godot/music.mjs")
		return null
	var clip := AudioStreamWAV.new()
	clip.mix_rate = bytes.decode_u32(4)
	clip.loop_begin = bytes.decode_u32(8)
	clip.stereo = true
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = (bytes.size() - 12) >> 2 # Two int16 channels per frame.
	clip.data = bytes.slice(12)
	return clip


func sync(track: int, volume: float = 0.72, paused: bool = false, muted: bool = false) -> void:
	var next := players[track - 1] if track >= 1 and track <= players.size() else null
	var requested := LEVEL * clampf(volume, 0.0, 1.0)
	var quiet := muted or requested == 0.0
	var unchanged := target == requested and frozen == paused and silent == quiet
	if next == current and (not current or unchanged):
		return
	if next and next.has_meta(&"from"):
		_later.ask(next.get_meta(&"from"), _arrived.bind(next))
		next.remove_meta(&"from")
	if next != current:
		if outgoing:
			outgoing.stop()
		outgoing = current if next and not frozen and not paused else null
		if current and not outgoing:
			current.stop()
		fade_time = 0.0
		current = next
		if not outgoing:
			gain = requested
		if not current:
			set_process(false)
			return
	frozen = paused
	silent = quiet
	target = requested
	_apply_gain()
	# Godot reports playing == false when a stream is paused.
	if current.playing or current.stream_paused:
		current.stream_paused = frozen
	elif not frozen and current.stream:
		current.play()
	if outgoing:
		outgoing.stream_paused = frozen
	set_process(not frozen and (outgoing != null or gain != target))


func _apply_gain() -> void:
	var level := 0.0 if silent else gain
	current.volume_linear = level
	if outgoing:
		outgoing.volume_linear = level * exp(-fade_time / 0.04)


func _process(delta: float) -> void:
	gain = lerpf(gain, target, 1.0 - exp(-delta / 0.08))
	if absf(gain - target) < 0.00001:
		gain = target
	if outgoing:
		fade_time += delta
		if fade_time >= 0.44:
			outgoing.stop()
			outgoing = null
	_apply_gain()
	if not outgoing and gain == target:
		set_process(false)

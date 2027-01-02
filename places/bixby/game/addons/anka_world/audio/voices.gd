extends Node3D
# Short sounds: a step, a door, a wiper stroke. A fixed set of players takes
# turns, so a burst of events never builds nodes or cuts a frame.
const Bank := preload("bank.gd")
const Acoustics := preload("acoustics.gd")
const LATE_MS := 150

## Emitted when an acoustic 3D sound actually starts playing (after any propagation delay).
signal arrived(name: String, at: Vector3, player: Node)

var bank: Bank
var listener := Vector3.ZERO
var muted := false
## Optional Acoustics instance. Null by default (all acoustic processing off until requested).
var acoustics: Acoustics = null
var _near: Array[AudioStreamPlayer] = []
var _placed: Array[AudioStreamPlayer3D] = []


func setup(source: Bank, count := 10) -> void:
	bank = source
	for i in count:
		var near := AudioStreamPlayer.new()
		add_child(near)
		_near.append(near)
		var placed := AudioStreamPlayer3D.new()
		# The level is worked out from the distance when a sound starts.
		placed.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		placed.attenuation_filter_cutoff_hz = 20500.0
		placed.panning_strength = 0.7
		add_child(placed)
		_placed.append(placed)


# `level` is dB(A) one metre away, or at the ear when no place is given.
# `vary` is the spread in pitch that keeps repeats from sounding copied.
# Optional `options` (used only when `acoustics` is set): {"delay": bool, "occlude": bool, "blast": bool, "inside": bool}.
# "inside": it is in the same room as whoever hears it, whatever the outline of the room says.
func play(name: String, level: float, at = null, bus := &"Master", vary := 0.04, from := 0.0, options := {}) -> Node:
	if muted or not bank or not bank.clips.has(name): return null
	if acoustics != null and acoustics.enabled and at != null:
		return _play_acoustic(name, level, Vector3(at), bus, vary, from, options)
	if at != null: level -= Bank.spread(listener.distance_to(at))
	var volume := Bank.gain(level)
	if volume < -58.0: return null
	var clip := bank.take(name)
	if clip.stream == null:
		if bank.is_deferred():
			var asked := Time.get_ticks_msec()
			bank.prefetch(name, int(clip.get("index", 0)), 0.0, func(s: AudioStreamWAV) -> void:
				if not is_instance_valid(self) or muted or s == null: return
				if Time.get_ticks_msec() - asked > LATE_MS: return
				_start(s, volume, at, bus, vary, from))
		return null
	return _start(clip.stream, volume, at, bus, vary, from)


func _play_acoustic(name: String, base_level: float, at: Vector3, bus: StringName, vary: float, from: float, options: Dictionary) -> Node:
	if not acoustics._synced:
		acoustics.ear = listener
	else:
		listener = acoustics.ear
	var ear_pos := acoustics.ear
	# Cull sources already far below audibility before queueing a delay.
	if Bank.gain(base_level - Bank.spread(ear_pos.distance_to(at))) < -58.0:
		return null
	var rows: Array = bank.clips[name]
	var is_loop := not rows.is_empty() and bool(rows[0].get("loop", false))
	var allow_delay := bool(options.get("delay", not is_loop))
	var wait := acoustics.delay_for(at, not allow_delay)
	if wait > 0.0:
		acoustics.schedule(wait, at, self, func(pos: Vector3) -> void:
			if is_instance_valid(self) and not muted:
				_play_acoustic_now(name, base_level, pos, bus, vary, from, options))
		return null
	return _play_acoustic_now(name, base_level, at, bus, vary, from, options)


func _play_acoustic_now(name: String, base_level: float, at: Vector3, bus: StringName, vary: float, from: float, options: Dictionary) -> Node:
	if muted or not bank or not bank.clips.has(name) or acoustics == null or not acoustics.enabled:
		return null
	var ear_pos := acoustics.ear if acoustics._synced else listener
	var do_occlude := acoustics.occlusion_enabled and bool(options.get("occlude", true))
	var init_occ := acoustics.initial_occlusion(at) if do_occlude else 0.0
	var occ := init_occ if init_occ >= 0.0 else 0.0
	var arrived_level := base_level - Bank.spread(ear_pos.distance_to(at)) - acoustics.loss_for(occ, acoustics.wall_loss_db)
	var volume := Bank.gain(arrived_level - acoustics.sample_duck_db())
	if volume < -58.0:
		return null
	var target_bus := acoustics.bus_for(bus, occ) if do_occlude else bus
	var clip := bank.take(name)
	if clip.stream == null:
		if bank.is_deferred():
			var asked := Time.get_ticks_msec()
			bank.prefetch(name, int(clip.get("index", 0)), 0.0, func(s: AudioStreamWAV) -> void:
				if not is_instance_valid(self) or muted or s == null: return
				if Time.get_ticks_msec() - asked > LATE_MS: return
				var p := _start(s, volume, at, target_bus, vary, from)
				_finish_acoustic(name, p, at, base_level, bus, arrived_level, init_occ, do_occlude, options))
		return null
	var player := _start(clip.stream, volume, at, target_bus, vary, from)
	_finish_acoustic(name, player, at, base_level, bus, arrived_level, init_occ, do_occlude, options)
	return player


func _finish_acoustic(name: String, player: Node, at: Vector3, base_level: float, bus: StringName,
		arrived_level: float, init_occ: float, do_occlude: bool, options: Dictionary) -> void:
	if player == null or acoustics == null:
		return
	if acoustics.should_use_stream_playback():
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	if do_occlude and player is AudioStreamPlayer3D:
		acoustics.track(player, at, base_level, bus, true, init_occ, bool(options.get("inside", false)))
	if bool(options.get("blast", true)):
		acoustics.trigger_arrived_blast(arrived_level)
	arrived.emit(name, at, player)


func _start(stream: AudioStreamWAV, volume: float, at, bus: StringName, vary: float, from: float) -> Node:
	var player := _free(_placed if at != null else _near)
	if at != null and acoustics != null: acoustics.untrack(player) # it may still stand behind the wall of its last sound
	player.stream = stream
	player.volume_db = volume
	player.pitch_scale = 1.0 + randf_range(-vary, vary)
	player.bus = bus
	if at != null: player.global_position = at
	player.play(from)
	return player


## The whole world has moved by `by`, with all that sounds in it: onward/road.gd.
func carry_over(by: Vector3) -> void:
	listener += by
	for player in _placed: player.position += by


# An idle player, or the quietest one.
func _free(from: Array) -> Node:
	var best: Node = from[0]
	for player in from:
		if not player.playing: return player
		if player.volume_db < best.volume_db: best = player
	return best


func silence(value: bool) -> void:
	if muted == value: return
	muted = value
	if muted:
		if acoustics != null:
			acoustics.cancel_for(self)
			for player in _placed: acoustics.untrack(player)
		for player in _near + _placed: player.stop()


## Call before a cache sweep to unpin completed takes in the player pool.
func release_idle() -> void:
	for player in _near:
		if not player.playing and not player.stream_paused: player.stream = null
	for player in _placed:
		if not player.playing and not player.stream_paused: player.stream = null

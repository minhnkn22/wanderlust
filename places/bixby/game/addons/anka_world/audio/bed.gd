extends RefCounted
# One continuous sound: surf, rain, tyres. Say how loud it is now and it
# eases there. It stops when nobody could hear it, and comes back somewhere
# else in the recording, so a return does not begin with the same wave.
const Bank := preload("bank.gd")

var player: Node # AudioStreamPlayer or AudioStreamPlayer3D
var level := 0.0 # current linear gain
## Optional Acoustics instance for smooth wall occlusion without delay/pitch drift.
var acoustics = null
## It stands in the same room as whoever hears it, for the rooms of `acoustics`.
var inside := false
var _length := 1.0
var _bank: Bank
var _name := ""
var _loaded := false
var _lazy := false
var _base_bus := &""


func _init(bank: Bank, name: String, on: Node, lazy := false) -> void:
	player = on
	_lazy = lazy
	_bank = bank
	_name = name
	player.volume_linear = 0.0
	if not lazy and not bank.is_deferred():
		player.stream = bank.stream(name)
		_length = player.stream.get_length()
		_loaded = true


# `loudness` in dB(A) at the listener. `rate` is how fast it follows, per second.
func set_level(loudness: float, dt: float, rate := 7.0, pitch := 1.0, muted := false) -> void:
	if muted:
		if acoustics != null: acoustics.untrack(player)
		if _loaded and (level > 0.0 or _lazy or player.playing): stop()
		return
	var eff_loudness := loudness
	if acoustics != null and acoustics.enabled and player is AudioStreamPlayer3D:
		if _base_bus == &"": _base_bus = player.bus
		var pos: Vector3 = player.global_position if player.is_inside_tree() else player.position
		var level_1m := loudness + Bank.spread(acoustics.ear.distance_to(pos))
		if loudness > Bank.SILENT + 1.0:
			if acoustics.voice_info(player).is_empty():
				var init_occ: float = acoustics.initial_occlusion(pos)
				acoustics.track(player, pos, level_1m, _base_bus, false, init_occ, inside)
				if acoustics.should_use_stream_playback():
					player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
			else:
				acoustics.update_tracked(player, pos, level_1m)
			eff_loudness -= float(acoustics.loss_of(player)) + float(acoustics.sample_duck_db())
		else:
			acoustics.untrack(player)
	var target := db_to_linear(Bank.gain(eff_loudness))
	if target < 0.0005: target = 0.0
	if not _loaded:
		if target == 0.0:
			level = 0.0
			return
		var s := _bank.stream(_name)
		if s == null: return
		player.stream = s
		_length = s.get_length()
		_loaded = true
	level = lerpf(level, target, 1.0 - exp(-dt * rate))
	if level < 0.0003 and target == 0.0:
		level = 0.0
		if player.playing or _lazy: stop()
	elif not player.playing and player.is_inside_tree():
		player.play(randf() * _length)
	player.volume_linear = level
	player.pitch_scale = pitch


func stop() -> void:
	if acoustics != null: acoustics.untrack(player)
	level = 0.0
	player.volume_linear = 0.0
	player.stop()
	if _lazy and _loaded:
		player.stream = null
		_loaded = false

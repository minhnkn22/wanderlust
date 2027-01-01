extends RefCounted
# Recordings packed by tools/sound_bank.py. Every clip arrives at one
# loudness, so callers state how loud a thing really is, in dB(A), and
# gain() turns that into a playback level.

# The level at which a clip plays unchanged, and how far quiet and loud are
# pulled together. A real horn is 70 dB above a footstep, more than a room
# with a laptop in it can hold.
const REFERENCE := 72.0
const RATIO := 0.6
const SILENT := -80.0

var clips := {}
var credits := {}
var _data: FileAccess
var _clips_dir := ""
var _later: Object
var _loading := {}
var _waiters := {}
var _streams := {}
var _since_sweep := 0.0
var _last := {}
var _random := RandomNumberGenerator.new()


# `index` is NAME.json and `data` NAME.bin. Null when either is missing.
static func open(index: String, data: String) -> RefCounted:
	var record = JSON.parse_string(FileAccess.get_file_as_string(index))
	var file := FileAccess.open(data, FileAccess.READ)
	if not record is Dictionary or not file:
		push_error("No sound bank at " + index)
		return null
	var bank = load("res://addons/anka_world/audio/bank.gd").new()
	bank.clips = record.clips
	bank.credits = record.credits
	bank._data = file
	bank._random.seed = hash(record.name)
	var end := 0
	for name in record.clips:
		for row in record.clips[name]: end = maxi(end, int(row.at + row.bytes))
	if end != file.get_length():
		push_error("The sound bank and its index differ: " + data)
		return null
	return bank


## Opens a bank backed by per-clip raw QOA files fetched on demand via `later` (`clips_dir/<name>_<i>.bin`),
## avoiding a permanent sounds.bin copy in browser MEMFS and skipping unused clips.
static func open_later(index: String, clips_dir: String, later: Object) -> RefCounted:
	var record = JSON.parse_string(FileAccess.get_file_as_string(index))
	if not record is Dictionary or later == null:
		push_error("No sound bank index at " + index)
		return null
	var bank = load("res://addons/anka_world/audio/bank.gd").new()
	bank.clips = record.clips
	bank.credits = record.credits
	bank._clips_dir = clips_dir
	bank._later = later
	bank._random.seed = hash(record.name)
	return bank


func is_deferred() -> bool:
	return _later != null


func has_loaded(name: String, i := 0) -> bool:
	return _streams.has("%s/%d" % [name, i])


## Call once per bank per frame. A player, pending playback or caller holding
## a stream pins it automatically. Pass zero interval and size on teardown.
func sweep(dt: float, interval := 30.0, minimum_bytes := 65536) -> int:
	_since_sweep += dt
	if _since_sweep < interval: return 0
	_since_sweep = 0.0
	var dropped := 0
	for key: String in _streams.keys():
		var stream: AudioStreamWAV = _streams[key]
		if stream.get_reference_count() > 2: continue # dictionary and local
		# Read the index. Asking a WAV for its data copies the whole buffer.
		var slot := key.rsplit("/", true, 1)
		if clips[slot[0]][int(slot[1])].bytes < minimum_bytes: continue
		_streams.erase(key)
		dropped += 1
	return dropped


static func _make_stream(row: Dictionary, bytes: PackedByteArray) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_QOA
	clip.mix_rate = int(row.rate)
	clip.stereo = row.stereo
	clip.data = bytes
	if row.loop:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		# It runs up to its beginning once, so the beginning sounds the same each time.
		clip.loop_begin = int(row.get("lead", 0))
		clip.loop_end = int(row.frames)
	return clip


## Pre-requests clip `i` of `name` from `later` (no-op for local banks or already-loaded clips).
## Optional `on_ready(stream: AudioStreamWAV)` is called when the clip arrives.
func prefetch(name: String, i := 0, away := 0.0, on_ready := Callable()) -> void:
	if _later == null or not clips.has(name): return
	var list: Array = clips[name]
	if i < 0 or i >= list.size(): return
	var key := "%s/%d" % [name, i]
	if _streams.has(key):
		if on_ready.is_valid(): on_ready.call(_streams[key])
		return
	if on_ready.is_valid():
		_waiters.get_or_add(key, []).append(on_ready)
	if _loading.has(key): return
	_loading[key] = true
	var row: Dictionary = list[i]
	var path := _clips_dir.path_join("%s_%d.bin" % [name, i])
	_later.ask(path, func(bytes: PackedByteArray) -> bool:
		if bytes.size() != int(row.bytes): return false
		_loading.erase(key)
		var made := _make_stream(row, bytes)
		_streams[key] = made
		var cbs: Array = _waiters.get(key, [])
		_waiters.erase(key)
		for cb: Callable in cbs:
			if cb.is_valid(): cb.call(made)
		return true, away)


# Playback level in dB for a sound of `level` dB(A) where the listener is.
static func gain(level: float) -> float:
	return maxf(SILENT, (level - REFERENCE) * RATIO)


# Many true levels at once can pass full scale. Catch the sum on the way out,
# so a truck beside an open window is loud and not broken.
static func protect(bus := 0, ceiling := -1.0) -> void:
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectHardLimiter: return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = ceiling
	limiter.release = 0.25
	AudioServer.add_bus_effect(bus, limiter, 0)


# What a small source loses by `distance` metres, given its level at 1 m.
static func spread(distance: float) -> float:
	return 20.0 * log(maxf(distance, 0.3)) / log(10.0)


func stream(name: String, i := 0) -> AudioStreamWAV:
	var key := "%s/%d" % [name, i]
	if not _streams.has(key):
		if _later != null:
			prefetch(name, i, 0.0)
			return _streams.get(key, null)
		var row: Dictionary = clips[name][i]
		_data.seek(int(row.at))
		_streams[key] = _make_stream(row, _data.get_buffer(int(row.bytes)))
	return _streams[key]


# Another recording of the same event, never the one just heard.
# `peak` is when it is loudest, in seconds.
func take(name: String) -> Dictionary:
	var count: int = clips[name].size()
	var i := _random.randi() % count
	if count > 1 and i == _last.get(name, -1):
		i = (i + 1 + _random.randi() % (count - 1)) % count
	_last[name] = i
	return {"stream": stream(name, i), "peak": float(clips[name][i].peak), "index": i}

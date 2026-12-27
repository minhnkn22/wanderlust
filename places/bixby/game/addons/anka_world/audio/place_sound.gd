extends Node3D
## What is heard in one place, from a list that lies with the place's data: a fridge that hums, cups that are set down now and then.
##
##   here.setup(bank, voices, rows, func(at): return Vector3)   # `at` as the list has it: an anchor's name or [x, y, z] of the place. Vector3.INF if there is none
##   here.sync(dt, ear, 0.0)                                    # every frame; the last is what walls or glass take, in dB, from what is not `inside`
##
## A row:  {"clip": "fridge", "at": [6.9, 1.0, 12.6], "level": 42, "reach": 6}                       goes on all the time
##         {"clip": "cup", "at": ["table_2", "counter"], "level": 55, "reach": 8, "every": [10, 30]}  now and then, at one of these, seconds between
## `level` is dB(A) at 1 m, `reach` the metres after which it is not heard. `inside`: true for what stands in the same room as whoever is indoors.
## A clip that the bank lacks is not heard, so a list may name what is still to be recorded.

const Bank := preload("bank.gd")
const Bed := preload("bed.gd")
const Outdoors := preload("outdoors.gd")

var _voices
var _beds := []
var _single := []
var _random := RandomNumberGenerator.new()


func setup(bank: Bank, voices, rows: Array, where: Callable) -> void:
	_voices = voices
	_random.seed = hash(rows)
	var out := Outdoors.setup()
	for row: Dictionary in rows:
		if not bank.clips.has(row.clip): continue
		var spots := PackedVector3Array()
		for one in (row.at if row.at is Array and not row.at.is_empty() and not row.at[0] is float and not row.at[0] is int else [row.at]):
			var spot: Vector3 = where.call(one)
			if spot.is_finite(): spots.append(spot)
		if spots.is_empty():
			push_warning("Nothing sounds there: %s at %s" % [row.clip, row.at])
			continue
		if row.has("every"):
			_single.append({"row": row, "spots": spots, "wait": _random.randf_range(0.3, 1.0) * float(row.every[1])})
			continue
		var player := AudioStreamPlayer3D.new()
		# The level is worked out from the distance, as in voices.gd.
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		player.attenuation_filter_cutoff_hz = 20500.0
		player.panning_strength = 0.7
		player.bus = &"Master" if row.get("inside", false) else out
		add_child(player)
		player.global_position = spots[0]
		_beds.append({"row": row, "at": spots[0], "bed": Bed.new(bank, row.clip, player)})


func sync(dt: float, ear: Vector3, loss := 0.0) -> void:
	if dt <= 0.0: return
	_voices.listener = ear
	for one in _beds:
		one.bed.set_level(heard(one.row, one.at.distance_to(ear), loss), dt)
	for one in _single:
		one.wait -= dt
		if one.wait > 0.0: continue
		one.wait = _random.randf_range(float(one.row.every[0]), float(one.row.every[1]))
		var spot: Vector3 = one.spots[_random.randi() % one.spots.size()]
		var level := heard(one.row, spot.distance_to(ear), loss)
		if level > 0.0: _voices.play(one.row.clip, level + Bank.spread(spot.distance_to(ear)), spot, &"Master" if one.row.get("inside", false) else Outdoors.BUS)


## dB(A) at the ear, or silence.
static func heard(row: Dictionary, distance: float, loss := 0.0) -> float:
	var reach: float = row.get("reach", 20.0)
	if distance >= reach: return -100.0
	# The last quarter of its reach takes it away without a step.
	var edge := 24.0 * smoothstep(0.75, 1.0, distance / reach)
	return float(row.level) - Bank.spread(distance) - edge - (0.0 if row.get("inside", false) else loss)


## The whole world has moved by `by`.
func carry_over(by: Vector3) -> void:
	for one in _beds:
		one.at += by
		one.bed.player.position += by
	for one in _single:
		for i in one.spots.size(): one.spots[i] += by


func stop() -> void:
	for one in _beds: one.bed.stop()

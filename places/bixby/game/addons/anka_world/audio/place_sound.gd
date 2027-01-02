extends Node3D
## What is heard in one place, from a list that lies with the place's data: a fridge that hums, cups that are set down now and then,
## passing cars along a street line, or multi-bank venue soundscapes (e.g. everyday + cafe) whose recordings may arrive later.
##
##   here.setup(bank, voices, rows, func(at): return Vector3)
##   here.setup_venue(venue_data, frame, anchors, bank, voices, open_bank_fn)
##   here.sync(dt, ear)              # reads room muffling from voices.acoustics when loss is omitted (NAN)
##   here.sync(dt, ear, loss_db)     # or explicit dB(A) wall/glass loss for non-inside rows
##   here.sync(dt, ear, NAN, car.loss)   # the glass of a car round the ear, on top of the walls and for every row
##
## A row:  {"clip": "fridge", "at": [6.9, 1.0, 12.6], "level": 42, "reach": 6, "inside": true}      goes on all the time
##         {"clip": "cup", "at": ["table_2", "counter"], "level": 55, "reach": 8, "every": [10, 30]} now and then
##         {"clip": "pass", "at": [[-20, 1, -16], [24, 1, -20]], "level": 78, "reach": 70, "every": [18, 60]} along a line
##         {"clip": "murmur", "bank": "cafe", "at": "court", "level": 54, "reach": 18}               named extra bank
## `level` is dB(A) at 1 m, `reach` the metres after which it is not heard. `inside`: true for what stands in the same room.
## A clip that the bank lacks is not heard, so a list may name what is still to be recorded.

const Bank := preload("bank.gd")
const Bed := preload("bed.gd")
const Outdoors := preload("outdoors.gd")
const Voices := preload("voices.gd")

var retry_interval := 2.0

var _voices
var _beds := []
var _single := []
var _extra_voices := {}     # bank_name -> Voices node
var _pending_banks := []    # [{bank_name, rows, where}]
var _open_bank := Callable()
var _retry_clock := 0.0
var _random := RandomNumberGenerator.new()


func setup(bank: Bank, voices, rows: Array, where: Callable) -> void:
	_voices = voices
	_random.seed = hash(rows)
	_attach_rows(bank, voices, rows, where)


## Sets up a venue's `heard` array with multi-bank support and optional deferred bank loading.
## `venue_data` holds `"heard": [...]`; `anchors` maps named places to world Vector3;
## `open_bank(name: String) -> Bank` returns an extra Bank or null if not downloaded yet.
func setup_venue(venue_data: Dictionary, frame: Transform3D, anchors: Dictionary,
		default_bank: Bank, voices, open_bank := Callable()) -> void:
	_voices = voices
	_open_bank = open_bank
	var rows: Variant = venue_data.get("heard", [])
	if not rows is Array or rows.is_empty():
		return
	_random.seed = hash(rows)
	var where := func(at: Variant) -> Vector3:
		if at is String:
			return anchors.get(at, Vector3.INF)
		if at is Array and at.size() >= 3:
			return frame * Vector3(float(at[0]), float(at[1]), float(at[2]))
		if at is Vector3:
			return frame * at
		return Vector3.INF
	var groups := {}
	for raw in rows:
		if not raw is Dictionary:
			continue
		var bname := str(raw.get("bank", "everyday"))
		if not groups.has(bname):
			groups[bname] = []
		groups[bname].append(raw)
	for bname in groups:
		if bname == "everyday" or bname == "":
			if default_bank != null:
				_attach_rows(default_bank, voices, groups[bname], where)
		else:
			_pending_banks.append({"bank_name": bname, "rows": groups[bname], "where": where})
	_try_pending_banks()


func _try_pending_banks() -> void:
	if _pending_banks.is_empty() or not _open_bank.is_valid():
		return
	for item: Dictionary in _pending_banks.duplicate():
		var bname: String = str(item.bank_name)
		var b: Variant = _open_bank.call(bname)
		if b == null or not (b is Bank):
			continue
		_pending_banks.erase(item)
		var speak := Voices.new()
		speak.name = "Voices_" + bname
		add_child(speak)
		speak.setup(b)
		if _voices != null and _voices.get("acoustics") != null:
			speak.acoustics = _voices.acoustics
		_extra_voices[bname] = speak
		_attach_rows(b, speak, item.rows, item.where)


func _attach_rows(bank: Bank, voices, rows: Array, where: Callable) -> void:
	if bank == null:
		return
	var out := Outdoors.setup()
	for row: Dictionary in rows:
		if not row.has("clip") or not bank.clips.has(row.clip):
			continue
		var spots := PackedVector3Array()
		var is_line := false
		var raw_at: Variant = row.get("at")
		if raw_at is Array and raw_at.size() == 2 and raw_at[0] is Array and raw_at[1] is Array:
			var a: Vector3 = where.call(raw_at[0])
			var b: Vector3 = where.call(raw_at[1])
			if a.is_finite() and b.is_finite():
				spots.append(a)
				spots.append(b)
				is_line = true
		else:
			var items: Array = raw_at if (raw_at is Array and not raw_at.is_empty() and not (raw_at[0] is float) and not (raw_at[0] is int)) else [raw_at]
			for one in items:
				var spot: Vector3 = where.call(one)
				if spot.is_finite():
					spots.append(spot)
		if spots.is_empty():
			push_warning("Nothing sounds there: %s at %s" % [row.clip, row.at])
			continue
		if row.has("every"):
			_single.append({
				"row": row,
				"spots": spots,
				"line": is_line,
				"voices": voices,
				"wait": _random.randf_range(0.3, 1.0) * float(row.every[1]),
			})
			continue
		var player := AudioStreamPlayer3D.new()
		# The level is worked out from the distance, as in voices.gd.
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		player.attenuation_filter_cutoff_hz = 20500.0
		player.panning_strength = 0.7
		var is_in := bool(row.get("inside", false))
		player.bus = &"Master" if is_in else out
		add_child(player)
		player.position = spots[0]
		var bed := Bed.new(bank, row.clip, player)
		if voices != null and voices.get("acoustics") != null:
			bed.acoustics = voices.acoustics
			bed.inside = is_in
		_beds.append({"row": row, "at": spots[0], "spots": spots, "line": is_line, "bed": bed, "inside": is_in})


func sync(dt: float, ear: Vector3, loss := NAN, glass := 0.0) -> void:
	if dt <= 0.0:
		return
	var ac = _voices.get("acoustics") if _voices != null else null
	var eff_loss := loss
	if is_nan(eff_loss):
		eff_loss = float(ac.outdoor_loss_db()) if (ac != null and ac.has_method("outdoor_loss_db")) else 0.0
	if _voices != null:
		_voices.listener = ear
	for bname in _extra_voices:
		_extra_voices[bname].listener = ear
	if not _pending_banks.is_empty():
		_retry_clock -= dt
		if _retry_clock <= 0.0:
			_retry_clock = maxf(0.1, retry_interval)
			_try_pending_banks()
	var walls_by_voice: bool = ac != null and ac.has_method("has_rooms") and ac.has_rooms() and ac.enabled and ac.occlusion_enabled
	for one in _beds:
		var pos: Vector3 = one.at
		if bool(one.line) and one.spots.size() >= 2:
			pos = Geometry3D.get_closest_point_to_segment(ear, one.spots[0], one.spots[1])
			one.at = pos
			one.bed.player.position = pos
		var bed_loss := eff_loss
		var exempt_in := true
		if ac != null and ac.has_method("has_rooms") and ac.has_rooms():
			bed_loss = maxf(0.0, float(ac.room_loss_between(ear, pos, bool(one.inside))))
			exempt_in = false
		elif bool(one.inside):
			bed_loss = 0.0
		# What stands in the world has the walls taken off by the acoustics themselves.
		if walls_by_voice: bed_loss = 0.0
		one.bed.set_level(heard(one.row, pos.distance_to(ear), bed_loss, exempt_in) - glass, dt)
	for one in _single:
		one.wait -= dt
		if one.wait > 0.0:
			continue
		one.wait = _random.randf_range(float(one.row.every[0]), float(one.row.every[1]))
		var spot: Vector3
		if bool(one.line) and one.spots.size() >= 2:
			spot = one.spots[0].lerp(one.spots[1], _random.randf())
		else:
			spot = one.spots[_random.randi() % one.spots.size()]
		var is_in := bool(one.row.get("inside", false))
		var s_loss := eff_loss
		var exempt_s := true
		if ac != null and ac.has_method("has_rooms") and ac.has_rooms():
			s_loss = maxf(0.0, float(ac.room_loss_between(ear, spot, is_in)))
			exempt_s = false
		elif is_in:
			s_loss = 0.0
		var level := heard(one.row, spot.distance_to(ear), s_loss, exempt_s) - glass
		if level > 0.0 and one.voices != null:
			if walls_by_voice: level += s_loss
			one.voices.play(one.row.clip, level + Bank.spread(spot.distance_to(ear)), spot, &"Master" if is_in else Outdoors.BUS, 0.04, 0.0, {"inside": is_in})


func bed_count() -> int:
	return _beds.size()


func single_count() -> int:
	return _single.size()


func pending_bank_count() -> int:
	return _pending_banks.size()


## dB(A) at the ear, or silence.
static func heard(row: Dictionary, distance: float, loss := 0.0, exempt_inside := true) -> float:
	var reach: float = row.get("reach", 20.0)
	if distance >= reach:
		return -100.0
	# The last quarter of its reach takes it away without a step.
	var edge := 24.0 * smoothstep(0.75, 1.0, distance / reach)
	var eff := 0.0 if (exempt_inside and bool(row.get("inside", false))) else loss
	return float(row.level) - Bank.spread(distance) - edge - eff


## The whole world has moved by `by`.
func carry_over(by: Vector3) -> void:
	for one in _beds:
		one.at += by
		for i in one.spots.size():
			one.spots[i] += by
		one.bed.player.position += by
	for one in _single:
		for i in one.spots.size():
			one.spots[i] += by
	for bname in _extra_voices:
		_extra_voices[bname].carry_over(by)


func stop() -> void:
	for one in _beds:
		one.bed.stop()

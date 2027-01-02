extends RefCounted
## Turns spoken sounds into what a mouth does while a line is said. Pure: the same words, reader and time always give the same mouth.
##
##   var line := Words.line(text, reader, 3.4, 5.0)    # 3.4 s is as long as the subtitle stays; reader(text) -> word rows
##   line.at(1.2)              # then line.mouth holds how much of each of SHAPES, line.brow and line.nod what goes with it
##   line.ends                 # when all is said. Before that time, or at it, the mouth is shut again
##   line.words                # [[word, from, to], …]
##
## A game supplies `reader(text) -> Array` returning [{word, sounds: [{of: "Ta", long: 1.0}], pause, mark, loud, shouts, weight}]
## and a pace in syllables a second. Each character in `of` is a key of SOUNDS, which says how lips and jaw stand.

const SHAPES := ["open", "oh", "eh", "ff", "shut", "teeth"]	# mouth shapes in face.gd
## How much of each shape a sound is, and how much of a syllable's time it takes.
const SOUNDS := {
	"a": [[0.46, 0.0, 0.12, 0.0, 0.0, 0.0], 1.6],	# open central
	"A": [[0.36, 0.0, 0.34, 0.0, 0.0, 0.0], 1.6],	# near-open front
	"x": [[0.25, 0.0, 0.16, 0.0, 0.0, 0.0], 1.3],	# mid central, unstressed
	"E": [[0.24, 0.0, 0.62, 0.0, 0.0, 0.04], 1.6],	# open-mid front
	"e": [[0.10, 0.0, 0.74, 0.0, 0.0, 0.10], 1.6],	# close-mid front
	"i": [[0.03, 0.0, 0.62, 0.0, 0.0, 0.26], 1.5],	# close front
	"I": [[0.09, 0.0, 0.48, 0.0, 0.0, 0.12], 1.3],	# near-close front
	"U": [[0.06, 0.0, 0.26, 0.0, 0.0, 0.24], 1.5],	# close back unrounded
	"o": [[0.32, 0.50, 0.0, 0.0, 0.0, 0.0], 1.6],	# open-mid rounded
	"O": [[0.13, 0.80, 0.0, 0.0, 0.0, 0.0], 1.6],	# close-mid rounded
	"u": [[0.03, 0.95, 0.0, 0.0, 0.0, 0.0], 1.6],	# close rounded
	"w": [[0.02, 0.88, 0.0, 0.0, 0.0, 0.0], 0.8],	# rounded glide
	"j": [[0.04, 0.0, 0.52, 0.0, 0.0, 0.18], 0.7],	# palatal glide
	"M": [[0.0, 0.0, 0.0, 0.0, 1.0, 0.0], 0.95],	# bilabial closure
	"F": [[0.03, 0.0, 0.0, 0.90, 0.0, 0.0], 0.85],	# lower lip against upper teeth
	"T": [[0.09, 0.0, 0.12, 0.0, 0.0, 0.16], 0.6],	# tongue behind the teeth
	"S": [[0.06, 0.34, 0.0, 0.0, 0.0, 0.20], 0.7],	# postalveolar rounded
	"R": [[0.09, 0.26, 0.0, 0.0, 0.0, 0.04], 0.6],	# rhotic
	"K": [[0.13, 0.0, 0.05, 0.0, 0.0, 0.0], 0.5]}	# back of the mouth
const VOWELS := "aAxEeiIUoOu"
## How much of its neighbours a sound of the tongue takes on. Lips and teeth take on nothing.
const LEANS := {"T": 0.5, "K": 0.7, "R": 0.4, "S": 0.3}
## Syllables in a second when there is time enough and no pace is given.
const PACE := 5.0
const FIRST := 0.08	# seconds between the first letter on the screen and the first sound
const CLOSES := 0.12	# and what lips need to come to rest
## Seconds of silence after each mark. `BREATH` is as short as they get when there is little time.
const MARKS := {",": 0.18, ";": 0.28, ":": 0.28, ".": 0.40, "!": 0.40, "?": 0.40, "…": 0.48, "—": 0.28, "–": 0.24, "·": 0.30, "\n": 0.35, "(": 0.10, ")": 0.10, "↔": 0.15}
const BREATH := 0.35


## One line, or as much of it as stands on the screen at a time.
class Line extends RefCounted:
	var words := []
	## Seconds until it is said and the mouth is at rest.
	var ends := 0.0
	var t := 0.0
	var mouth := PackedFloat32Array([0, 0, 0, 0, 0, 0])
	## From 0 to 1, brows on the word that matters. In radians, how far the head is bowed.
	var brow := 0.0
	var nod := 0.0
	var syllables := 0
	var _times := PackedFloat32Array()
	var _rows := []	# [when, sound, how loud]
	var _beats := []	# [when, brow, nod]
	# Between which two of the rows it is now, and how the lips stand at both.
	var _here := -1
	var _from: PackedFloat32Array
	var _to: PackedFloat32Array

	func over() -> bool: return t >= ends

	func at(when: float) -> void:
		var last := _times.size() - 1
		if last < 0:
			t = when
			return
		var now := 0 if when < t or _here < 0 else _here
		t = when
		while now < last - 1 and _times[now + 1] <= when: now += 1
		if now != _here:
			_here = now
			_from = _key(_rows, now)
			_to = _key(_rows, now + 1)
		var k := smoothstep(_times[_here], _times[_here + 1], when)
		for i in 6: mouth[i] = lerpf(_from[i], _to[i], k)
		brow = 0.0
		nod = 0.0
		for beat in _beats:
			if absf(when - beat[0]) > 0.6: continue
			var much: float = smoothstep(-0.12, 0.03, when - beat[0]) * (1.0 - smoothstep(0.10, 0.58, when - beat[0]))
			brow += beat[1] * much
			nod += beat[2] * much

	# How the lips stand for one sound between its neighbours.
	func _key(rows: Array, i: int) -> PackedFloat32Array:
		var out := PackedFloat32Array([0, 0, 0, 0, 0, 0])
		var s: String = rows[i][1]
		if not s: return out
		var own: Array = SOUNDS[s][0]
		for k in 6: out[k] = own[k] * (1.0 if k in [3, 4] else rows[i][2])
		var leans: float = LEANS.get(s, 0.0)
		if not leans: return out
		for k in 3:
			var near := 0.0
			for j in [i - 1, i + 1]:
				var other: String = rows[j][1]
				if other and other in VOWELS + "w": near += SOUNDS[other][0][k] * rows[j][2] * (0.35 if j < i else 0.65)
			out[k] = lerpf(out[k], near, leans * (0.6 if k == 0 else 1.0))
		return out


## `seconds` is how long the words stand there. They are said at `pace` syllables a second, and faster only if they would not be over by then.
## `reader` takes `text` and returns word rows: [{word, sounds: [{of, long}], pause, mark, loud, shouts, weight}].
static func line(text: String, reader: Callable, seconds: float, pace := PACE) -> Line:
	var out := Line.new()
	if not reader.is_valid() or pace <= 0.0: return out
	var said: Array = reader.call(text)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(text)
	# As long as each syllable and silence would like to be.
	var speaks := 0.0
	var waits := 0.0
	var pauses := []
	var longs := []
	for i in said.size():
		var one: Dictionary = said[i]
		var pause: float = 0.0 if i == said.size() - 1 else float(one.get("pause", 0.0))
		pauses.append(pause)
		var row_longs := []
		for part in one.sounds: row_longs.append(float(part.get("long", 1.0)))
		if pause > 0.0 and not row_longs.is_empty(): row_longs[-1] *= 1.35	# the last syllable before a breath is drawn out
		longs.append(row_longs)
		waits += pause
		for part_long in row_longs:
			speaks += part_long / pace
			out.syllables += 1
	if not out.syllables: return out
	var room := maxf(seconds - FIRST - CLOSES - 0.02, 0.05)
	var hush := clampf((room - speaks) / waits, BREATH, 1.0) if waits else 1.0
	var haste := minf(1.0, room / (speaks + waits * hush))
	var lead := FIRST * minf(1.0, seconds)
	var now := lead
	var rows := [[0.0, "", 0.0]]	# [when, sound, how loud]
	var phrase := 0
	for i in said.size():
		var one: Dictionary = said[i]
		var begins := now
		var row_longs: Array = longs[i]
		var one_loud: float = float(one.get("loud", 1.0))
		for p in one.sounds.size():
			var part: Dictionary = one.sounds[p]
			var part_long: float = row_longs[p]
			var long: float = part_long / pace * haste
			var share := 0.0
			for s: String in part.of: share += SOUNDS[s][1]
			if share <= 0.0: continue
			# Nobody opens the jaw twice alike. It sinks a little toward the end of a sentence.
			var loud: float = dice.randf_range(0.84, 1.10) * one_loud * (1.0 - 0.02 * mini(phrase, 7)) * lerpf(0.86, 1.0, clampf(part_long, 0.0, 1.0))
			for s: String in part.of:
				var takes: float = long * SOUNDS[s][1] / share
				if s in "MF" or s in VOWELS and takes > 0.12:
					# Held for a moment: lips that only touch in passing would not be seen to close.
					rows.append([now + takes * 0.22, s, loud])
					rows.append([now + takes * 0.72, s, loud])
				else: rows.append([now + takes * 0.5, s, loud])
				now += takes
			phrase += 1
		out.words.append([one.get("word", ""), begins, now])
		if pauses[i] > 0.0:
			var still: float = pauses[i] * hush * haste
			if still > 0.12:
				rows.append([now + 0.07, "", 0.0])
				rows.append([now + still - 0.05, "", 0.0])
			now += still
			phrase = 0
	rows.append([now + CLOSES * minf(1.0, haste + 0.3), "", 0.0])
	out.ends = minf(rows[-1][0], seconds)
	rows[-1][0] = out.ends
	out._rows = rows
	for row in rows: out._times.append(row[0])
	_beat(out, said, dice)
	return out


# One word of a sentence at most is meant, and not every one of them.
static func _beat(out: Line, said: Array, dice: RandomNumberGenerator) -> void:
	var last := -9.0
	var best := -1
	var most := 0.0
	for i in said.size():
		var one: Dictionary = said[i]
		var mark: String = one.get("mark", "")
		var ends: bool = mark in ".!?…\n" and mark != "" or i == said.size() - 1
		var weighs: float = one.sounds.size() * 0.3 + float(one.get("weight", 1.0)) + (3.0 if one.get("shouts", false) else 0.0) + (1.4 if ends and mark in ["!", "?"] else 0.0) + dice.randf() * 0.5
		if weighs > most:
			most = weighs
			best = i
		if not ends: continue
		var when: float = out.words[best][1] + 0.05
		var asks: bool = mark == "?"
		var shouts: bool = said[best].get("shouts", false)
		var much := 0.75 if asks else 0.85 if shouts else 0.55 if mark == "!" else 0.40
		var lifts: bool = asks or shouts or dice.randf() < (0.5 if mark == "!" else 0.22)
		var nods: bool = not asks and dice.randf() < 0.38
		if when - last > 1.1 and (lifts or nods):
			out._beats.append([when, much * dice.randf_range(0.75, 1.0) if lifts else 0.0, dice.randf_range(0.025, 0.055) if nods else 0.0])
			last = when
		most = 0.0
		best = -1

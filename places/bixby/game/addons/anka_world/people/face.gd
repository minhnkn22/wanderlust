extends Node
## Keeps a face alive: lids that blink, eyes that glance, an expression, and a mouth that moves with words.
## Lids may be bones (LIDS) or blend shapes (LID_SHAPES). All else is a mix of blend shapes named by MOODS;
## any shape a body lacks is left out. Works only inside `seen` metres of the active camera.
##
##   face.mood("worried")           until the next one
##   face.mood("hurt", 0.8)         for that many seconds, then back to the one before
##
## Set `says` to a Words.Line whose time the caller moves on, or set `talking = true` for syllables of no language.

const Words := preload("words.gd")
const NEAR := 8.0	# metres, default distance for lids, eyes and mouth
const SEEN := 22.0	# metres, default distance for expressions; beyond this no shape is written
const SHUT := 0.66	# radians from an open lid to a shut one
const LIDS := ["LEyeBlinkTop", "REyeBlinkTop"]
const EYES := ["LEye", "REye"]
const LID_SHAPES := ["lid_half", "lid", "wide"]
## Shares of each shape. `lid` lets the upper lids down (up below nought), `down` lowers the eyes, in radians.
const MOODS := {
	"neutral": {},
	"smile": {"smile_l": 1.0, "smile_r": 0.9, "squint": 0.40, "inner": 0.22, "outer_l": 0.28, "outer_r": 0.28, "lid": 0.03},
	"grin": {"smile_l": 0.7, "smile_r": 0.75, "grin": 0.8, "squint": 0.65, "outer_l": 0.2, "outer_r": 0.2, "lid": 0.06},
	"angry": {"frown": 0.85, "sneer": 0.40, "press": 0.55, "sad": 0.25, "squint": 0.25, "lid": 0.02},
	"worried": {"inner": 0.95, "frown": 0.30, "sad": 0.50, "teeth": 0.12, "lid": -0.10},
	"surprised": {"inner": 0.80, "outer_l": 0.75, "outer_r": 0.75, "open": 0.30, "lid": -0.28},
	"hurt": {"frown": 0.70, "inner": 0.60, "squint": 0.85, "sneer": 0.45, "teeth": 0.55, "open": 0.10, "lid": 0.20},
	"tired": {"inner": 0.45, "sad": 0.35, "squint": 0.10, "open": 0.07, "lid": 0.24, "down": 0.10},
	"smug": {"smile_l": 1.0, "smile_r": 0.10, "press": 0.15, "outer_l": 0.70, "squint": 0.25, "frown": 0.12, "lid": 0.15}}
## What words leave of a mood's mouth.
const GIVES_WAY := {"grin": 0.35, "teeth": 0.35, "press": 0.15, "open": 0.4, "sad": 0.7, "smile_l": 0.75, "smile_r": 0.75}
## Shapes that go as fast as lips do.
const QUICK := ["open", "oh", "eh", "ff", "shut"]
## Mouths of a syllable that nobody wrote down, open and then half shut, as [shape, how much].
const VOWELS := [[["open", 0.34]], [["open", 0.22], ["eh", 0.4]], [["oh", 0.75]], [["eh", 0.8]], [["open", 0.14], ["oh", 0.5]], [["open", 0.42], ["eh", 0.2]]]
const CONSONANTS := [[["shut", 0.9]], [["ff", 0.7]], [["eh", 0.25]], [["shut", 0.4], ["oh", 0.2]], [["eh", 0.35], ["open", 0.05]], []]

var rig: Skeleton3D
var skin: ShaderMaterial	# of the head, for its creases
## Active Words.Line whose clock the caller advances, or null.
var says: Variant = null
## True to move the mouth with unscripted syllables when `says` is null.
var talking := false
## Distances in metres: blinks, gaze and speech stop past `near`; expressions stop past `seen`.
var near := NEAR
var seen := SEEN
## Set it to have the next picture show the mood at once, as after a cut.
var at_once := false

var _middles: Array[Vector3] = []	# of the eyes, left and right
var _bones := {}
var _lid := [-1, -1, -1]
var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _blink := 1.0	# when the next one begins
var _again := false
var _turn := 0.0
var _gaze := Vector2.ZERO
var _aim := Vector2.ZERO
var _awake := true
var _rests := ["neutral", 1.0]	# the mood that stays and how strong
var _brief := ["", 1.0]
var _until := 0.0
var _faces: Array[MeshInstance3D] = []
var _names := PackedStringArray()
var _wants := PackedFloat32Array()
var _shown := PackedFloat32Array()
var _drawn := PackedFloat32Array()
var _eased := Vector2.ZERO	# lid and down of the mood
var _mouth := {}
var _next := 0.0	# when the mouth goes on to the next shape
var _vowel := false
var _left := 0	# syllables until the next breath
var _stress := 0.0
var _speaks := false


## `eyes` are the centres of the two eyeballs in skeleton rest space, `lifted` shifts them for this build,
## `faces` are the meshes that have blend shapes, `own` seeds blinks and glances.
func setup(skeleton: Skeleton3D, eyes: Array, lifted: Vector3, faces: Array, own: int, paint: ShaderMaterial = null) -> void:
	rig = skeleton
	skin = paint
	name = "Face"
	process_priority = 2
	_middles.clear()
	for p: Array in eyes: _middles.append(Vector3(p[0], p[1], p[2]) + lifted)
	_bones.clear()
	for bone: String in LIDS + EYES: _bones[bone] = rig.find_bone(bone)
	_faces.assign(faces.filter(func(f): return f and f.mesh and f.mesh.get_blend_shape_count() > 0))
	_names.clear()
	if _faces: for i in _faces[0].mesh.get_blend_shape_count(): _names.append(_faces[0].mesh.get_blend_shape_name(i))
	for i in 3: _lid[i] = _names.find(LID_SHAPES[i])
	for all in [_wants, _shown, _drawn]:
		all.resize(_names.size())
		all.fill(0.0)
	_rng.seed = own
	_blink = _rng.randf_range(0.5, 4.0)


## One of MOODS. With `seconds` it passes, without it stays. `much` from 0 to 1 is how strong.
func mood(id: String, seconds := 0.0, much := 1.0) -> void:
	if not MOODS.has(id):
		push_warning("No such mood: " + id)
		return
	if seconds > 0.0:
		_brief = [id, much]
		_until = _now + seconds
	else:
		_rests = [id, much]
		_brief = ["", 1.0]


## What the face shows now, or is about to.
func feels() -> String: return _brief[0] if _brief[0] else _rests[0]


func _process(delta: float) -> void:
	if not rig: return
	_now += delta
	if _brief[0] and _now > _until: _brief = ["", 1.0]
	var camera := get_viewport().get_camera_3d()
	var far := camera.global_position.distance_squared_to(rig.global_position + Vector3.UP * 1.6) if camera else INF
	if far > near * near:
		if _awake: _lids(0.0, Vector2.ZERO)
		_awake = false
		if far < seen * seen: _express(delta, false)
		return
	_awake = true
	# Down in 0.07 s and up in 0.15 s, every few seconds and at times twice.
	var t := _now - _blink
	var lid := 0.0
	if t > 0.0:
		lid = smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(0.09, 0.24, t))
		if t > 0.26:
			_again = not _again and _rng.randf() < 0.15
			_blink = _now + (0.06 if _again else _rng.randf_range(1.8, 5.5))
	# Eyes jump and rest. A listener's go over a face: some centimetres at a metre and a half.
	if _now > _turn:
		_turn = _now + _rng.randf_range(0.4, 2.2)
		_aim = Vector2(_rng.randfn(0.0, 0.035), _rng.randfn(0.0, 0.018)).clampf(-0.12, 0.12)
	_gaze = _gaze.lerp(_aim, 1.0 - exp(-delta * 45.0))
	_express(delta, _talks())
	_lids(maxf(lid, _eased.x + lid * (1.0 - _eased.x)), _gaze + Vector2(0.0, _eased.y))


## Lids from 0 open to 1 shut, eyes in radians to the left and down, jaw from 0 to 1. For a picture: `set_process(false)` first.
func pose(lid: float, gaze: Vector2, jaw: float, id := "neutral") -> void:
	var row: Dictionary = MOODS.get(id, {})
	for i in _names.size(): _shown[i] = row.get(_names[i], 0.0) + (jaw * 0.8 if _names[i] == "open" else 0.0)
	_draw()
	_lids(maxf(lid, row.get("lid", 0.0)), gaze + Vector2(0.0, row.get("down", 0.0)))


# Whoever has a line speaks until its last word. Whoever has none, as long as `talking` is true.
func _talks() -> bool:
	if says: return not says.over()
	return talking


func _express(delta: float, speaks: bool) -> void:
	if _names.is_empty(): return
	var line = says if speaks else null
	var now: Array = _brief if _brief[0] else _rests
	var row: Dictionary = MOODS[now[0]]
	# Nobody holds a face quite still.
	var much: float = now[1] * (1.0 + 0.07 * sin(_now * 0.9 + _blink))
	if line: for i in line.mouth.size(): _mouth[Words.SHAPES[i]] = line.mouth[i]
	elif speaks: _speak()
	elif _speaks: _mouth = {}
	_speaks = speaks
	_stress = line.brow if line else move_toward(_stress, 0.0, delta * 1.6)
	# Lips that meet do so on a smiling face too, and a round mouth cannot be a wide one.
	var parts: float = 1.0 - _mouth.get("shut", 0.0) if speaks else 1.0
	var wide: float = 1.0 - 0.4 * _mouth.get("oh", 0.0) if speaks else 1.0
	for i in _names.size():
		var shape := _names[i]
		var want: float = row.get(shape, 0.0) * much
		if speaks:
			want *= GIVES_WAY.get(shape, 1.0)
			if shape in ["open", "teeth", "grin"]: want *= parts
			elif shape in ["smile_l", "smile_r"]: want *= wide
			want += _mouth.get(shape, 0.0)
		if _stress > 0.0 and shape in ["inner", "outer_l", "outer_r"]: want += _stress * 0.45
		_wants[i] = want
	# A mood comes over a face in a quarter of a second, pain at once, and lips are quicker than all of it.
	var soft := 1.0 if at_once else 1.0 - exp(-delta * (16.0 if _brief[0] else 6.5))
	at_once = false
	# A line has its own softness. Syllables of no language get theirs here.
	var quick := 1.0 - exp(-delta * (70.0 if line else 24.0))
	for i in _names.size(): _shown[i] = lerpf(_shown[i], _wants[i], quick if _names[i] in QUICK or line and _names[i] == "teeth" else soft)
	_eased = _eased.lerp(Vector2(row.get("lid", 0.0), row.get("down", 0.0)) * now[1], soft)
	_draw()


# Vowels and what is between them take turns, about five syllables in a second, with a breath after some.
func _speak() -> void:
	if not _speaks:
		_next = _now
		_left = _rng.randi_range(4, 9)
		_vowel = false
	if _now < _next: return
	_mouth = {}
	if _left <= 0:
		_left = _rng.randi_range(4, 11)
		_next = _now + _rng.randf_range(0.14, 0.34)
		_vowel = false
		return
	_vowel = not _vowel
	var loud := _rng.randf_range(0.55, 1.15)
	var from: Array = VOWELS if _vowel else CONSONANTS
	for part: Array in from[_rng.randi() % from.size()]: _mouth[part[0]] = part[1] * loud
	_next = _now + (_rng.randf_range(0.09, 0.19) if _vowel else _rng.randf_range(0.05, 0.09))
	if _vowel:
		_left -= 1
		# Brows go up on the word that matters.
		if _rng.randf() < 0.10: _stress = _rng.randf_range(0.5, 1.0)


func _draw() -> void:
	var moved := false
	for i in _names.size():
		if absf(_shown[i] - _drawn[i]) < 0.004 and not (_shown[i] < 0.004 and _drawn[i] != 0.0): continue
		_drawn[i] = _shown[i] if _shown[i] >= 0.004 else 0.0
		for face in _faces: face.set_blend_shape_value(i, _drawn[i])
		moved = moved or not _names[i] in ["ff", "shut", "oh", "lid", "lid_half", "wide"]
	if moved and skin: _crease()


# Skin folds where the shapes push it together. The shapes themselves are too smooth for that, so the shader of the head draws it.
func _crease() -> void:
	var is_ := {}
	for i in _names.size(): is_[_names[i]] = _drawn[i]
	# A wide vowel pulls the cheeks back a little too.
	var both: float = maxf(maxf(is_.get("grin", 0.0) * 0.85, is_.get("sneer", 0.0) * 0.8), maxf(is_.get("eh", 0.0), is_.get("teeth", 0.0)) * 0.35)
	var smile_l: float = is_.get("smile_l", 0.0)
	var smile_r: float = is_.get("smile_r", 0.0)
	skin.set_shader_parameter("brows", Vector4(is_.get("inner", 0.0), is_.get("outer_l", 0.0), is_.get("outer_r", 0.0), is_.get("frown", 0.0)).clampf(0.0, 1.0))
	skin.set_shader_parameter("folds", Vector4(is_.get("squint", 0.0) + 0.25 * maxf(smile_l, smile_r), maxf(smile_l * 0.9, both), maxf(smile_r * 0.9, both), maxf(is_.get("sad", 0.0), is_.get("press", 0.0) * 0.6)).clampf(0.0, 1.0))


func _lids(lid: float, gaze: Vector2) -> void:
	for i in mini(2, _middles.size()):
		_around(EYES[i], _middles[i], Basis.from_euler(Vector3(gaze.y, gaze.x, 0.0)))
	# An eye that looks down takes the upper lid with it.
	var shut := clampf(lid + gaze.y * 0.9, -0.30, 1.0)
	if _lid[0] >= 0 or _lid[1] >= 0 or _lid[2] >= 0:
		var shares := [1.0 - absf(shut * 2.0 - 1.0) if shut > 0.0 else 0.0, maxf(shut * 2.0 - 1.0, 0.0), maxf(-shut / 0.30, 0.0)]
		for i in 3:
			if _lid[i] < 0: continue
			for face in _faces: face.set_blend_shape_value(_lid[i], shares[i])
		return
	for i in mini(2, _middles.size()):
		_around(LIDS[i], _middles[i], Basis(Vector3.RIGHT, shut * SHUT))


# The bones of a library may lie a little beside the eyes of a reshaped head, and a lid has to slide on its own eye.
func _around(bone: String, middle: Vector3, turn: Basis) -> void:
	var i: int = _bones.get(bone, -1)
	if i < 0: return
	var off := middle - rig.get_bone_global_rest(i).origin
	rig.set_bone_pose_position(i, rig.get_bone_rest(i).origin + off - turn * off)
	rig.set_bone_pose_rotation(i, turn.get_rotation_quaternion())

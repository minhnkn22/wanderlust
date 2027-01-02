extends Node3D
## The host places this root facing -Z, then calls step() once. The +Z figure turns under it.
## Without setup() the figure of a standing visitor keeps its own clock and contacts.

const Feet := preload("feet.gd")
const Wrists := preload("wrists.gd")
const Gestures := preload("gestures.gd")
const Face := preload("face.gd")
const Words := preload("words.gd")
const FLAT := Vector3(1, 0, 1)
## Metres a second from which on somebody walks, runs, and walks again.
const STROLL := 0.12
const RUNS := 2.45
const WALKS := 2.10
## Seconds to settle onto the ground after taking over from a baked walk.
const JOIN := 0.14
## As far as a head turns on the shoulders and nods, in radians.
const GAZE := Vector2(1.15, 0.55)
const BEATS := ["talk_a", "talk_b", "talk_c", "nod", "talk_a", "talk_c"]

var figure: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var feet: Feet
var wrists: Wrists
## func(world: Vector3) -> float, the height of the floor there or NAN.
var floor_at := Callable()
## Leave the bones alone while the gesture clock runs.
var poses := true
## Whoever supplies a line advances its clock.
var says: Words.Line
var talking := false
var held := {}
## Off the ground: the feet hang as the clip has them. Whoever lets an actor jump says so.
var air := false
## Height of what they sit on over their feet. NAN asks floor_at for the ground behind them.
var sits_at := NAN
## Height of a table over the feet, in metres. NAN leaves "table" poses at their authored height.
var table_at := NAN
## Height of a wall or rail to lean on over the feet, in metres. NAN leaves lean as authored.
var wall_at := NAN
## Horizontal distance behind the feet to a wall to lean on, in metres. NAN leaves lean as authored.
var wall_gap := NAN
## After the host moves, seat() returns world contacts for this step or {}.
var seat := Callable()
## A last pose supplied by the host, before wrist limits and the face.
var perform := Callable()
var speed := 0.0

## True when the camera stands right behind the head: draw only shadows so the body never fills the lens.
var visible_only_as_shadow := false:
	set(to):
		if visible_only_as_shadow == to: return
		visible_only_as_shadow = to
		_apply_shadow_only()
var _saved_shadows := {}

var _serves := false
var _seated_share := 0.0
var _standing := Transform3D.IDENTITY

var _last := Vector3.INF
var _facing := 0.0
var _lag := 0.0
var _velocity := Vector3.ZERO
var _phase := 0.0
var _cut := false
var _joining := 0.0
var _gaits := {}
var _plays: Array[Gestures.Play] = []
var _look: Variant = null
var _gaze := Vector2.ZERO
var _gazing := Vector2.ZERO
var _glance := Vector2.ZERO
var _glance_in := 1.5
var _word_in := 0.3
var _time := 0.0
var _random := RandomNumberGenerator.new()
var _bones := {}
var _fit := {}
var _lids := []
var _mouths := []
var _blink := 2.0
var _reach := {}
var _life: Face


func _init(body: Node3D = null) -> void:
	if body: _hang(body)


func _hang(body: Node3D) -> void:
	figure = body
	figure.rotation.y = PI
	if figure.get_parent() != self: add_child(figure)
	_standing = figure.transform
	if visible_only_as_shadow: _apply_shadow_only()


func _apply_shadow_only() -> void:
	if figure == null or not is_instance_valid(figure): return
	if visible_only_as_shadow:
		for node in figure.find_children("*", "GeometryInstance3D", true, false):
			var gi := node as GeometryInstance3D
			if not _saved_shadows.has(gi): _saved_shadows[gi] = gi.cast_shadow
			if _saved_shadows[gi] != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	else:
		for gi in _saved_shadows.keys():
			if is_instance_valid(gi): gi.cast_shadow = _saved_shadows[gi]
		_saved_shadows.clear()


## On a new root, give a still figure with one humanoid skeleton and clips fitted to its name.
func setup(who: Node3D, clips: AnimationLibrary, ground := Callable()) -> void:
	_hang(who)
	skeleton = who.find_children("*", "Skeleton3D", true, false)[0]
	floor_at = ground
	player = AnimationPlayer.new()
	add_child(player)
	player.root_node = player.get_path_to(skeleton.get_parent())
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var id = who.get("id") if "id" in who else String(who.name)
	_random.seed = hash([id, get_index(), get_parent().get_child_count() if get_parent() else 0])
	_time = _random.randf() * 20.0
	_blink = _random.randf_range(0.5, 4.0)
	feet = Feet.new(skeleton)
	wrists = Wrists.new(skeleton)
	skeleton.motion_scale = skeleton.get_bone_global_rest(skeleton.find_bone("Hips")).origin.y
	player.add_animation_library("", clips)
	for clip in ["Walk", "Run"]:
		if player.has_animation(clip): _gaits[clip] = Feet.gait(player.get_animation(clip), skeleton)
	if player.has_animation("Idle"):
		player.play("Idle")
		# Two people side by side do not breathe together.
		player.seek(_random.randf() * player.current_animation_length)
	for bone in ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "RightShoulder", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"]: _bones[bone] = skeleton.find_bone(bone)
	var arms: Array = ["left", "right"].map(func(s): return skeleton.get_bone_global_rest(wrists.hands[s].upper).origin)
	_fit = {"chest": (arms[0] + arms[1]) * 0.5, "head": _rest("Head").origin, "hips": _rest("Hips").origin.y / Gestures.WROTE.hips,
		"arm": (wrists.hands.right.to_elbow.length() + wrists.hands.right.to_wrist.length()) / Gestures.WROTE.arm}
	_fit.short = maxf(0.0, Gestures.WROTE.chest.y - _fit.chest.y + Gestures.WROTE.arm * (1.0 - _fit.arm))
	_fit.sits = Gestures.WROTE.head.y - Gestures.WROTE.hips - (_fit.head.y - _rest("Hips").origin.y)
	# A fitted face is part of the figure. Drive it here so its eyes are final too.
	for child in figure.get_children():
		if child is Face:
			_life = child
			if _life.is_node_ready(): _life.set_process(false)
			else: _life.ready.connect(_life.set_process.bind(false), CONNECT_ONE_SHOT)
			return
	_faces()
	var body := skeleton.get_parent()
	if body.has_signal("dressed"): body.connect("dressed", _faces)


func _rest(bone: String) -> Transform3D: return skeleton.get_bone_global_rest(_bones[bone])


## Plays one gesture. Unknown ids leave the current gesture alone. `seconds` sets the duration of a hold.
func act(id: String, seconds := 0.0) -> bool:
	var one := Gestures.play(id, seconds)
	if not one: return false
	rest()
	_plays.append(one)
	return true


## What they are doing, or "".
func doing() -> String:
	return "" if _plays.is_empty() or _plays[-1].ends else _plays[-1].id


## An expression, one of Face.MOODS: neutral, smile, grin, angry, worried, surprised, hurt, tired, smug. It stays, or passes after `seconds`.
func mood(id: String, seconds := 0.0, much := 1.0) -> void:
	if _life: _life.mood(id, seconds, much)


## Current facial mood id, or "neutral" when no fitted face is present.
func feels() -> String:
	return _life.feels() if _life else "neutral"


## Carries a tray in front with both hands, level, standing and walking, until rest() or another gesture. Its origin is the middle of its underside.
## It stays in the right hand afterwards: hold(null) or release() takes it away.
func serve(tray: Node3D) -> void:
	hold(tray)
	act("tray", INF)


## Lets go of a gesture that is held.
func rest() -> void:
	for one in _plays: one.ends = true


## Puts a thing into a hand, or takes it away with null. Its origin lies in the hollow of the fist, +Y runs along the knuckles and out at the thumb, +Z
## looks out of the palm, which is where whoever holds a phone sees its screen. A meta "fingers" names one of Wrists.SHAPES, without it they close to a grip.
func hold(thing: Node3D, hand := "right") -> void:
	if thing and holding(hand) == thing: return
	if held.has(hand) and is_instance_valid(held[hand]): held[hand].queue_free()
	held.erase(hand)
	if not thing: return
	for other in held.keys():
		if holding(other) == thing: release(other)
	# One that stood in the world lies as it did in the last hand, or straight in the palm in its own size.
	if thing.get_parent():
		thing.get_parent().remove_child(thing)
		thing.transform = thing.get_meta("in_hand", Transform3D(Basis.from_scale(thing.scale), Vector3.ZERO))
	thing.set_meta("in_hand", thing.transform)
	var at := BoneAttachment3D.new()
	at.bone_name = ("Left" if hand == "left" else "Right") + "Hand"
	skeleton.add_child(at)
	at.transform = skeleton.get_bone_global_pose(wrists.hands[hand].hand)
	var palm := Node3D.new()
	palm.transform = wrists.grip(hand)
	at.add_child(palm)
	thing.top_level = false
	palm.add_child(thing)
	held[hand] = at
	at.set_meta("fingers", thing.get_meta("fingers", "grip"))


## The object currently held in `hand`, or null.
func holding(hand := "right") -> Node3D:
	if not held.has(hand) or not is_instance_valid(held[hand]): return null
	var grip := held[hand].get_child(0) as Node3D
	return grip.get_child(0) as Node3D if grip and grip.get_child_count() > 0 else null


## Removes and returns the object held in `hand` without freeing it, or null.
func release(hand := "right") -> Node3D:
	var thing := holding(hand)
	if thing and thing.get_parent():
		thing.get_parent().remove_child(thing)
		thing.top_level = false
		thing.transform = thing.get_meta("in_hand", Transform3D.IDENTITY)
	if held.has(hand) and is_instance_valid(held[hand]): held[hand].queue_free()
	held.erase(hand)
	return thing


## True while seated via `seat` or a seated gesture (`stool`, `chair`, `sit_kerb`).
func is_seated() -> bool:
	if _seated_share > 0.5: return true
	for one in _plays:
		if not one.ends and one.one.has("seat") and one.share() > 0.25: return true
	return false


## What a hand held lies at `place`, in the space of the figure, and the fingers let go of it: by a share, so that it does not jump. After step().
func lays(place: Transform3D, share: float, hand := "right") -> void:
	if not held.has(hand) or not is_instance_valid(held[hand]): return
	var grip := held[hand].get_child(0) as Node3D
	if not grip.get_child_count(): return
	var thing := grip.get_child(0) as Node3D
	held[hand].set_meta("lies", share > 0.5)
	thing.top_level = share > 0.0
	var lies: Transform3D = thing.get_meta("in_hand", Transform3D.IDENTITY)
	thing.transform = lies
	if share <= 0.0: return
	var size := Transform3D(Basis.from_scale(lies.basis.get_scale()), Vector3.ZERO)
	thing.global_transform = (grasp(hand).orthonormalized() * lies).interpolate_with(figure.global_transform.orthonormalized() * place * size, smoothstep(0.0, 1.0, share))


## Somewhere else at once, without a walk there: a cut, a car, a chair.
func reset() -> void:
	if _seated_share > 0.0: figure.transform = _standing
	_seated_share = 0.0
	_last = Vector3.INF
	_plays.clear()
	_joining = 0.0


## Has walked like this before anybody looked: how fast, and at which share of the clip.
func goes_on(velocity: Vector3, share: float) -> void:
	reset()
	_last = global_position
	_facing = global_rotation.y
	_velocity = velocity
	speed = velocity.length()
	_lag = 0.0
	feet.reset()
	if speed < STROLL or not player.has_animation("Walk"): return
	_joining = JOIN
	player.play("Walk", 0.0)
	_phase = fposmod(share - _gaits.Walk.legs[0].from, 1.0)


## Sits as this gesture has it, at that share of its round, and sat there before. "" lets them stand.
func sits(id: String, share := 0.0) -> void:
	if id and not Gestures.table().get(id, {}).has("hold"): return
	if not _plays or _plays[-1].id != id or _plays[-1].rate != 0.0:
		_plays.clear()
		if not id or not act(id, INF): return
		_plays[-1].rate = 0.0
		_plays[-1].weight = 1.0
	var hold: Array = _plays[-1].one.hold
	_plays[-1].t = lerpf(hold[0], hold[1], share)


## A point in the world to look at, or null.
func look(at: Variant) -> void: _look = at


## Where the middle of a palm is in the world, for whoever hands something over.
func palm(hand := "right") -> Vector3: return grasp(hand).origin


## The same with the way it is turned. A thing in the hand lies in this at its own transform; Godot moves it there when it draws.
func grasp(hand := "right") -> Transform3D:
	return skeleton.global_transform * skeleton.get_bone_global_pose(wrists.hands[hand].hand) * wrists.grip(hand)


## Middle of the eyes in world space. A rig without eye bones uses the head's gaze point.
func eyes() -> Vector3:
	for pair in [["LeftEye", "RightEye"], Face.EYES]:
		var left := skeleton.find_bone(pair[0])
		var right := skeleton.find_bone(pair[1])
		if left >= 0 and right >= 0:
			return skeleton.global_transform * ((skeleton.get_bone_global_pose(left).origin + skeleton.get_bone_global_pose(right).origin) * 0.5)
	return skeleton.global_transform * (skeleton.get_bone_global_pose(_bones.Head) * Vector3(0, 0.09, 0.05))


func step(dt: float) -> void:
	if dt <= 0.0 or not player: return
	_time += dt
	var ride: Dictionary = seat.call() if seat.is_valid() else {}
	var w := clampf(ride.get("w", 1.0), 0.0, 1.0) if ride and poses else 0.0
	# The machine's travel is never the first stride back on foot.
	if w < 1.0 and _seated_share > 0.0:
		figure.transform = _standing
		if _seated_share == 1.0: _last = Vector3.INF
	_seated_share = w
	_move(dt)
	if not poses:
		_gesture(dt)
		return
	_advance(dt)
	_gesture(dt)
	if w == 1.0:
		_sit(dt, ride)
	else:
		_on_foot(dt)
		if w > 0.0: _blend(ride, w)
	_held(dt)
	if perform.is_valid(): perform.call(dt)
	wrists.limit()
	_level_tray()
	_face(dt)


# What is served lies level on both palms, however the arms had to reach.
func _level_tray() -> void:
	var share := 0.0
	for one in _plays: if one.id == "tray": share = one.share()
	if share <= 0.0 and not _serves: return
	_serves = share > 0.0
	var middle := figure.global_transform.orthonormalized().affine_inverse() * ((palm("left") + palm("right")) * 0.5)
	lays(Transform3D(Basis.IDENTITY, middle + Vector3(0.0, 0.0, Gestures.TRAY_AHEAD)), share)


func _on_foot(dt: float) -> void:
	var keys := []
	for one in _plays: keys.append(Gestures.pose(one.one, one.t))
	var how := _body(keys)
	var place := figure.global_transform.orthonormalized()
	var walks := player.current_animation in _gaits and speed >= STROLL
	if walks:
		var ahead := place.basis.z.signed_angle_to(_velocity, Vector3.UP) if _velocity.length() > 0.05 else 0.0
		how.merge({"gait": _gaits[player.current_animation], "phase": _shown(), "stretch": _stretch(), "way": wrapf(ahead * 2.0, -PI, PI) * 0.5})
	if air: how.air = true
	if _joining > 0.0:
		how.joining = smoothstep(0.0, JOIN, _joining)
		_joining -= dt
	feet.step(dt, place, floor_at, _velocity, how)
	_head(dt, keys)
	_arms(keys)


# Only a change of seat needs both endpoints. Sample the same clip again
# without advancing time, then blend local rotations to keep every limb rigid.
func _blend(ride: Dictionary, w: float) -> void:
	var standing := figure.transform
	var hip := skeleton.to_global(skeleton.get_bone_global_pose(_bones.Hips).origin)
	var before: Array[Transform3D] = []
	for i in skeleton.get_bone_count(): before.append(skeleton.get_bone_pose(i))
	skeleton.reset_bone_poses()
	player.advance(0.0)
	_sit(0.0, ride)
	figure.transform = standing.interpolate_with(figure.transform, w)
	for i in before.size():
		skeleton.set_bone_pose(i, before[i].interpolate_with(skeleton.get_bone_pose(i), w))
	# Rotating about the soles would swing the hips out in a wide bank.
	figure.global_position += hip.lerp(ride.hip, w) - skeleton.to_global(skeleton.get_bone_global_pose(_bones.Hips).origin)


func _sit(dt: float, ride: Dictionary) -> void:
	var way := Basis(Vector3.UP, ride.ahead) * (ride.get("slope", Basis.IDENTITY) as Basis) * Basis(Vector3.UP, ride.turn)
	figure.global_transform = Transform3D(way, ride.hip) * _standing
	var above := skeleton.get_bone_global_pose(_bones.Hips)
	figure.global_position += ride.hip - skeleton.to_global(above.origin)
	var breath := sin(_time * TAU * 0.24) * 0.008
	var third := Basis(Vector3.UP, ride.twist / 3.0) * Basis(Vector3.RIGHT, (ride.lean + breath) / 3.0)
	for bone in ["Spine", "Chest", "UpperChest"]: _spin(bone, third)
	_spin("Neck", Basis(Vector3.RIGHT, ride.nod - breath * 0.8))
	var into := skeleton.global_transform.affine_inverse()
	var turn := into.basis.orthonormalized()
	var level := skeleton.global_basis.orthonormalized()
	for i in 2:
		var leg := feet.legs[i]
		var name := "Left" if i == 0 else "Right"
		var knee: Vector3 = ride.lk if i == 0 else ride.rk
		# The sheet fits a bent leg from Idle. Other seats specify the pole directly.
		if ride.has("leg_bend"):
			var bend: Vector2 = ride.leg_bend[i] if ride.leg_bend is Array else ride.leg_bend
			_spin(name + "UpperLeg", Basis(Vector3.UP, atan2(knee.x, knee.z)) * Basis(Vector3.RIGHT, bend.x))
			_spin(name + "LowerLeg", Basis(Vector3.RIGHT, bend.y))
			knee = Vector3.ZERO
		var shoe_key := "l_shoe" if i == 0 else "r_shoe"
		var toes_key := "l_toes" if i == 0 else "r_toes"
		var shoe: Basis = ride[shoe_key] if ride.has(shoe_key) else level * Basis(Vector3.UP, leg.side * 0.12)
		var toes: Basis = ride[toes_key] if ride.has(toes_key) else shoe
		feet._bend(leg, above, into, skeleton.global_transform, [ride.lf if i == 0 else ride.rf, shoe, toes], knee)
	_head(dt, [])
	for i in 2:
		var side := "left" if i == 0 else "right"
		var elbow: Vector3 = ride.le if i == 0 else ride.re
		if ride.has("grips"):
			var palm: Array = ride.palms[i]
			wrists.place(side, into * (ride.grips[i] as Vector3), elbow, turn * (palm[0] as Vector3), turn * (palm[1] as Vector3))
			var shape_spec: Variant = ride.get("hand_shape", "cup" if ride.get("passenger", false) else "grip")
			var hand_shape: Array = Wrists.SHAPES.get(shape_spec, Wrists.SHAPES.grip) if shape_spec is String else shape_spec
			wrists.shape(side, hand_shape)
		else:
			wrists.reach(side, into * (ride.L if i == 0 else ride.R), elbow)
			wrists.shape(side, Wrists.SHAPES.fist, ride.get("fist", 0.8))


# --- going

func _move(dt: float) -> void:
	var at := global_position
	var yaw := global_rotation.y
	var went := (at - _last) * FLAT if _last.is_finite() else Vector3.ZERO
	var jumped := not _last.is_finite() or went.length() > maxf(0.8, 12.0 * dt)
	if jumped:
		_joining = 0.0
		_cut = true
		went = Vector3.ZERO
		_velocity = Vector3.ZERO
		_lag = 0.0
		feet.reset()
	else: _lag = wrapf(_lag + _facing - yaw, -PI, PI)
	_last = at
	_facing = yaw
	# Somebody who is turned at once still turns in a moment.
	_lag -= clampf(_lag * 9.0, -6.5, 6.5) * dt if absf(_lag) > 0.002 else _lag
	if _seated_share < 1.0: figure.rotation.y = PI + _lag
	_velocity = _velocity.lerp(went / dt, 1.0 - exp(-18.0 * dt))
	speed = _velocity.length()
	var clip: String = player.current_animation
	if clip in _gaits:
		var back := went.dot(figure.global_basis.z) < -0.35 * went.length()
		_phase = fposmod(_phase + (-1.0 if back else 1.0) * went.length() / (_gaits[clip].stride * _stretch()), 1.0)


# A short step for a stroll and a long one for haste: both the length and the beat grow with the speed.
func _stretch() -> float:
	var usual: float = _gaits[player.current_animation].speed
	return clampf(pow(maxf(speed, 0.05) / usual, 0.5), 0.42, 1.22)


# The walks begin their share when the left foot lands, so one can take over from another.
func _shown() -> float: return fposmod(_phase + _gaits[player.current_animation].legs[0].from, 1.0)


func _advance(dt: float) -> void:
	var was: String = player.current_animation
	var clip := "Idle"
	if speed >= STROLL and _seated_share == 0.0: clip = "Run" if "Run" in _gaits and speed > (WALKS if was == "Run" else RUNS) else "Walk"
	if player.has_animation(clip) and was != clip:
		if was not in _gaits and clip in _gaits:
			# The foot that is further back goes first.
			var front := figure.global_basis.z
			var soles := feet.legs.map(func(leg): return (leg.ankle as Vector3).z + leg.offset.dot(front))
			_phase = 0.24 if soles[0] >= soles[1] else 0.74
		# After a cut they stand as they stand. Feet that were set down out of half a step would have to sort themselves out first.
		player.play(clip, 0.0 if _cut or _seated_share == 1.0 else 0.22 if clip != "Idle" else 0.30)
	_cut = false
	if player.current_animation in _gaits:
		var long := player.current_animation_length
		player.seek(fposmod(_shown() * long - dt, long))
	skeleton.reset_bone_poses()
	player.advance(dt)


# --- the back, the hips and the head

func _gesture(dt: float) -> void:
	for one in _plays:
		if speed > 0.25 and not one.one.get("carries", false) and not (one.one.get("walk", false) and one.left < 1e6): one.ends = true
		# A pose held by sits() has no clock until it is released.
		if one.ends and one.rate == 0.0: one.rate = 1.0
		one.step(dt)
	_plays = _plays.filter(func(one): return not one.ends or one.weight > 0.0)
	_word_in -= dt
	if not talking or _word_in > 0.0: return
	# Hands that go with words: never the same one twice running, never as large or as fast as the last time, and often none at all.
	_word_in = _random.randf_range(0.5, 2.2)
	var busy := doing()
	if busy and busy not in BEATS or not busy and not _plays.is_empty(): return
	var id: String = BEATS[_random.randi() % BEATS.size()]
	if busy == id or held.has("right") and id != "talk_c": id = "nod"
	if not act(id): return
	_plays[-1].rate = _random.randf_range(0.82, 1.15)
	_plays[-1].much = _random.randf_range(0.62, 1.0)
	_word_in += _plays[-1].one.keys[-1][0] * 0.7


func _sum(keys: Array, key: String, usual: Variant) -> Variant:
	var out = usual
	for i in keys.size(): out += keys[i].get(key, usual) * _plays[i].share()
	return out


# Turns a bone and all that hangs on it, about its own joint, in the space of the skeleton.
func _spin(bone: String, by: Basis) -> void:
	var i: int = _bones[bone]
	var parent := skeleton.get_bone_parent(i)
	var above := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	skeleton.set_bone_pose_rotation(i, (above.inverse() * by * skeleton.get_bone_global_pose(i).basis).get_rotation_quaternion())


func _body(keys: Array) -> Dictionary:
	var how := {}
	var hip: Vector3 = _sum(keys, "hip", Vector3.ZERO) * _fit.hips
	for i in keys.size():
		if not _plays[i].one.has("seat"): continue
		var high: float = sits_at if is_finite(sits_at) or _plays[i].one.seat is bool else _plays[i].one.seat
		if is_nan(high):
			var behind := figure.global_transform * Vector3(0, 0, -0.32)
			var ground: float = floor_at.call(behind) if floor_at.is_valid() else NAN
			high = clampf(ground - global_position.y, 0.0, 0.6) if is_finite(ground) else 0.0
		hip.y += (high + 0.115 - _rest("Hips").origin.y) * _plays[i].share() * _seated(_plays[i])
	# The bar hangs where it hangs. Whoever is shorter jumps higher to it.
	for i in keys.size(): if _plays[i].one.get("to") == "root" and keys[i].has("hip"): hip.y += clampf(keys[i].hip.y / 0.10, 0.0, 1.0) * _fit.short * _plays[i].share()
	var wall_lean := 0.0
	if is_finite(wall_at) or is_finite(wall_gap):
		var hips_scale: float = _fit.hips
		var chest_y: float = (_fit.chest as Vector3).y
		for i in keys.size():
			if not _plays[i].one.get("wall", false): continue
			var s: float = _plays[i].share()
			if is_finite(wall_gap):
				var shift: float = clampf(0.25 * hips_scale - wall_gap, -0.12 * hips_scale, 0.055 * hips_scale)
				hip.z += shift * s
			if is_finite(wall_at) and wall_at < chest_y - 0.12:
				var support: float = clampf((wall_at - _rest("Hips").origin.y) / maxf(chest_y - _rest("Hips").origin.y, 0.2), 0.0, 1.0)
				wall_lean -= float(keys[i].get("lean", 0.0)) * (1.0 - support) * 0.75 * s
	if hip != Vector3.ZERO:
		var i: int = _bones.Hips
		skeleton.set_bone_pose_position(i, skeleton.get_bone_pose_position(i) + (skeleton.get_bone_global_pose(skeleton.get_bone_parent(i)).basis.inverse() * hip if skeleton.get_bone_parent(i) >= 0 else hip))
	# Breath: the chest comes up and the shoulders with it.
	var breath := sin(_time * TAU * 0.24) * 0.010
	var lean: float = _sum(keys, "lean", 0.0) + wall_lean - breath
	var turn: float = _sum(keys, "twist", 0.0)
	var side: float = _sum(keys, "side", 0.0)
	if keys or breath:
		var third := Basis(Vector3.UP, turn / 3.0) * Basis(Vector3.RIGHT, lean / 3.0) * Basis(Vector3.BACK, -side / 3.0)
		for bone in ["Spine", "Chest", "UpperChest"]: _spin(bone, third)
		# The face stays up when the back bends.
		_spin("Neck", Basis(Vector3.RIGHT, -lean * 0.45) * Basis(Vector3.UP, -turn * 0.5))
	var up: float = _sum(keys, "sh", 0.0) + breath * 1.2
	_spin("LeftShoulder", Basis(Vector3.BACK, up))
	_spin("RightShoulder", Basis(Vector3.BACK, -up))
	for i in keys.size():
		if _plays[i].one.has("air") and _plays[i].share() > 0.5: how.air = true
		if _plays[i].ends or not keys[i].has("lf") or keys[i].lfw * _plays[i].share() < 0.5: continue
		how.stand = [keys[i].lf * Vector3(_fit.hips, 1, _fit.hips), keys[i].rf * Vector3(_fit.hips, 1, _fit.hips)]
	return how


static func _seated(one: Gestures.Play) -> float:
	return smoothstep(0.1, 1.0, one.t / one.one.hold[0])


func _head(dt: float, keys: Array) -> void:
	var head := skeleton.get_bone_global_pose(_bones.Head)
	var faces := (head.basis * _rest("Head").basis.inverse()).orthonormalized() * Vector3.BACK
	var shows := Vector2(atan2(faces.x, faces.z), -asin(clampf(faces.y, -1.0, 1.0)))
	_glance_in -= dt
	if _glance_in <= 0.0:
		_glance_in = _random.randf_range(1.4, 4.5)
		_glance = Vector2(_random.randf_range(-0.22, 0.22), _random.randf_range(-0.05, 0.08)) if _random.randf() < 0.6 else Vector2.ZERO
	var want := _glance if speed < STROLL else Vector2.ZERO
	if _look is Vector3 and _look.is_finite():
		var way: Vector3 = skeleton.global_transform.affine_inverse() * (_look as Vector3) - head.origin - Vector3(0, 0.09, 0.05)
		var to := Vector2(atan2(way.x, way.z), -atan2(way.y, Vector2(way.x, way.z).length()))
		# Nobody looks through the back of their own head.
		if absf(to.x) < 2.0: want = Vector2(clampf(to.x, -GAZE.x, GAZE.x), clampf(to.y, -GAZE.y, GAZE.y)) - shows * Vector2(1.0, 0.8)
	# A head sets off softly and arrives softly.
	const PULL := 8.5
	_gazing += ((want - _gaze) * PULL * PULL - _gazing * 2.0 * PULL) * dt
	_gazing = _gazing.limit_length(5.0)
	_gaze += _gazing * dt
	var by := _gaze + Vector2(_sum(keys, "turn", 0.0), _sum(keys, "nod", 0.0) + (says.nod if says else 0.0))
	var tilt: float = _sum(keys, "tilt", 0.0)
	if absf(by.x) > 0.35: _spin("UpperChest", Basis(Vector3.UP, (absf(by.x) - 0.35) * signf(by.x) * 0.22))
	by.x -= maxf(absf(by.x) - 0.35, 0.0) * signf(by.x) * 0.22
	for row in [["Neck", 0.4], ["Head", 0.6]]:
		var across := Basis(Vector3.UP, shows.x + by.x * 0.5) * Vector3.RIGHT
		_spin(row[0], Basis(Vector3.UP, by.x * row[1]) * Basis(across, by.y * row[1]) * Basis(Vector3.BACK, -tilt * row[1]))


# --- the arms

# How what a hand goes with has moved from where it is at rest, and where a place that was written for the usual body is on this one.
func _frame(to: String, at: Vector3, side: String, one := {}) -> Array:
	match to:
		"head":
			var now := skeleton.get_bone_global_pose(_bones.Head) * _rest("Head").affine_inverse()
			return [now.orthonormalized() * (_fit.head + at - Gestures.WROTE.head), now.basis.orthonormalized()]
		"root": return [at, Basis.IDENTITY]
		# What lies on the table is where it is, and the mouth of somebody short is lower.
		"table":
			var mouth: float = smoothstep(0.40, 0.74, at.y - (skeleton.get_bone_global_pose(_bones.Hips).origin.y - 0.115))
			var shift: float = -float(_fit.sits) * mouth
			if is_finite(table_at):
				var seat_v = one.get("seat", 0.5)
				var wrote: float = float(one.get("table", 0.46 if seat_v is float and float(seat_v) < 0.30 else 0.74))
				shift += (table_at - wrote) * (1.0 - mouth)
			return [at + Vector3(0, shift, 0), Basis.IDENTITY]
		"knees":
			var name := side.capitalize() + "LowerLeg"
			var wrote := Vector3(0.109 if side == "left" else -0.109, 0.497, 0.016)
			return [skeleton.get_bone_global_pose(_bones[name]).origin + at - wrote, Basis.IDENTITY]
	var chest := skeleton.get_bone_global_pose(_bones.UpperChest) * _rest("UpperChest").affine_inverse()
	return [chest.orthonormalized() * (_fit.chest + (at - Gestures.WROTE.chest) * _fit.arm), chest.basis.orthonormalized()]


func _arms(keys: Array) -> void:
	var hips_scale: float = _fit.hips
	var chest_y: float = (_fit.chest as Vector3).y
	for i in keys.size():
		var one := _plays[i]
		var pose: Dictionary = keys[i]
		var low_wall: bool = bool(one.one.get("wall", false)) and is_finite(wall_at) and wall_at < chest_y - 0.12
		for side in ["left", "right"]:
			var s := "L" if side == "left" else "R"
			if not pose.has(s + "w"): continue
			var share: float = clampf(pose[s + "w"], 0.0, 1.0) * one.share()
			if share <= 0.001: continue
			if low_wall:
				var sign_ := 1.0 if side == "left" else -1.0
				var ledge_y: float = clampf(wall_at + 0.035, _rest("Hips").origin.y - 0.06 * hips_scale, chest_y - 0.08)
				var ledge_z: float = -clampf(wall_gap if is_finite(wall_gap) else 0.22 * hips_scale, 0.16 * hips_scale, 0.32 * hips_scale)
				var ledge := Vector3(sign_ * 0.25 * hips_scale, ledge_y, ledge_z)
				wrists.place(side, ledge, Vector3(sign_ * 0.65, -0.5, -0.75), Vector3(0, -1, 0), Vector3(sign_ * 0.35, 0.0, 0.92).normalized(), 0.0, share)
				wrists.shape(side, Wrists.SHAPES.flat, share)
				continue
			var there := _frame(one.one.get("to", "chest"), pose[s], side, one.one)
			var turned: Basis = there[1]
			var at: Vector3 = there[0]
			# A hand between the table and the knee.
			if pose.get(s + "k", 0.0) > 0.0: at = at.lerp(_frame("knees", pose[s], side)[0], pose[s + "k"])
			var looks: Vector3 = pose[s + "p"]
			var ahead: Vector3 = pose.get(s + "a", Vector3.ZERO)
			if pose.has(s + "t"): ahead = Wrists.fingers_of(side, looks, pose[s + "t"])
			if one.one.has("aims"):
				var aim := _aim(side)
				var from := skeleton.get_bone_global_pose(wrists.hands[side].upper).origin
				at = from + aim * (at - from)
				turned = aim * turned
			wrists.place(side, at, turned * pose[s + "e"], turned * looks, turned * ahead, pose[s + "b"], share)
			if pose.has(s + "h"): wrists.shape(side, pose[s + "h"], share)


func _held(dt: float) -> void:
	for side in ["left", "right"]:
		if held.has(side) and (not is_instance_valid(held[side]) or not held[side].get_child(0).get_child_count()):
			hold(null, side)
		var on: bool = held.has(side) and not held[side].get_meta("lies", false)
		_reach[side] = move_toward(_reach.get(side, 0.0), 1.0 if on else 0.0, dt * 6.0)
		if on: wrists.shape(side, Wrists.SHAPES[held[side].get_meta("fingers", "grip")], _reach[side])


# A finger points at what the eyes look at, as far as that arm goes.
func _aim(side: String) -> Basis:
	if not _look is Vector3 or not _look.is_finite(): return Basis.IDENTITY
	var from := skeleton.get_bone_global_pose(wrists.hands[side].upper).origin
	var way: Vector3 = skeleton.global_transform.affine_inverse() * (_look as Vector3) - from
	var inward := -1.0 if side == "left" else 1.0
	var yaw := clampf(atan2(way.x, way.z) * inward, -1.3, 0.6) * inward
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, clampf(-atan2(way.y, Vector2(way.x, way.z).length()), -0.8, 0.6))


# --- the face

# Simple blink and jaw shapes on a body without a fitted face.
func _faces() -> void:
	_lids.clear()
	_mouths.clear()
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh: continue
		for i in mesh.get_blend_shape_count():
			var name := String((mesh.mesh as ArrayMesh).get_blend_shape_name(i)).to_lower() if mesh.mesh is ArrayMesh else ""
			if "blink" in name or "eyesclosed" in name: _lids.append([mesh, i])
			elif name == "jaw" or "jawopen" in name or "mouthopen" in name or name.ends_with("_aa"): _mouths.append([mesh, i])


func _face(dt: float) -> void:
	if _life:
		_life.says = says
		_life.talking = talking
		_life._process(dt)
		return
	if _lids:
		_blink -= dt
		if _blink < -0.16: _blink = _random.randf_range(1.8, 6.0)
		var shut := 1.0 - absf(clampf(-_blink / 0.16, 0.0, 1.0) * 2.0 - 1.0)
		for lid in _lids: lid[0].set_blend_shape_value(lid[1], shut)
	for mouth in _mouths:
		var open := 0.0
		if says:
			if not says.over(): open = 1.6 * says.mouth[0] + 0.25 * says.mouth[1] + 0.2 * says.mouth[2]
		elif talking: open = 0.32 + 0.30 * sin(_time * 21.0) * sin(_time * 7.3)
		mouth[0].set_blend_shape_value(mouth[1], lerpf(mouth[0].get_blend_shape_value(mouth[1]), open, 1.0 - exp(-20.0 * dt)))

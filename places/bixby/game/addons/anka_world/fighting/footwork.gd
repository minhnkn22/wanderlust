extends RefCounted
## Synchronous combat footwork, height-matched strikes, and prop wrist regripping.
## Runs directly inside Host.step() right after AnimationPlayer.advance(dt) so all
## bones are final before returning (obeying one-person.md Rule 4; no SkeletonModifier3D).
## Operates in the +Z figure's space under a -Z fighter root.

const Book := preload("book.gd")
const Feet := preload("../people/feet.gd")
const Wrists := preload("../people/wrists.gd")

const FLAT := Vector3(1, 0, 1)
## Reference hips and shoulders of the 1.8 m body clips were authored on (metres).
const WRITTEN_HIPS := 0.895
const WRITTEN_SHOULDERS := 1.428
## Crouched guard leg-length factor, knee share/cap, spine lean cap, and stair cap (stand-in).
const CROUCH := 0.9
const GIVES := 0.045
const KNEES := 0.4
const KNEES_MOST := 0.045
const LEAN_MOST := 0.42
const COMES := 0.15
const GOES := 6.0
const OFF_MOST := 0.22

var skeleton: Skeleton3D
var figure: Node3D
var feet: Feet
var wrists: Wrists
## Radians of forward/back chest lean applied this tick to match target shoulder height.
var leaned := 0.0

var _velocity := Vector3.ZERO
var _was := Vector3.INF
var _rested := true
var _off := 0.0
var _shoulder_height := 0.0
var _bones := {}


func _init(rig: Skeleton3D, fig: Node3D, shared_feet: Feet = null, shared_wrists: Wrists = null) -> void:
	skeleton = rig
	figure = fig
	feet = shared_feet if shared_feet != null else Feet.new(rig)
	wrists = shared_wrists if shared_wrists != null else Wrists.new(rig)
	for bname in ["Hips", "Chest", "UpperChest", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"]:
		_bones[bname] = rig.find_bone(bname)
	_shoulder_height = shoulder_offset(rig)


## How much higher (or lower) this skeleton's shoulders stand in a guard than the reference rig.
static func shoulder_offset(rig: Skeleton3D) -> float:
	if not is_instance_valid(rig): return 0.0
	if rig.has_meta("_fight_shoulder_off"):
		return float(rig.get_meta("_fight_shoulder_off"))
	var hi := rig.find_bone("Hips")
	var lu := rig.find_bone("LeftUpperArm")
	var ru := rig.find_bone("RightUpperArm")
	if hi < 0 or lu < 0 or ru < 0: return 0.0
	var hips_y := rig.get_bone_global_rest(hi).origin.y
	var sh_y := (rig.get_bone_global_rest(lu).origin.y + rig.get_bone_global_rest(ru).origin.y) * 0.5
	var out := (hips_y - WRITTEN_HIPS) * CROUCH + (sh_y - hips_y) - (WRITTEN_SHOULDERS - WRITTEN_HIPS)
	rig.set_meta("_fight_shoulder_off", out)
	return out


## Pre-analyzes walk/run gaits and guard standing anchors once before combat starts.
func prewarm(player: AnimationPlayer) -> void:
	if not is_instance_valid(player) or not is_instance_valid(skeleton): return
	for clip in player.get_animation_list():
		var film := player.get_animation(clip)
		if clip in ["Walk", "Run"]:
			Feet.gait(film, skeleton)
		elif player.has_animation(clip + "_walk"):
			Feet.standing(film, skeleton)


## Updates smoothed horizontal velocity once per physics step after moving the fighter.
func went(world_pos: Vector3, dt: float) -> void:
	if dt <= 0.0: return
	if _was.is_finite():
		_velocity = _velocity.lerp((world_pos - _was) * FLAT / dt, 1.0 - exp(-24.0 * dt))
	_was = world_pos


func reset() -> void:
	_was = Vector3.INF
	_velocity = Vector3.ZERO
	_off = 0.0
	leaned = 0.0
	_rested = true
	if feet: feet.reset()
	if wrists: wrists.let_go()


## Runs height-matched knee/spine aim, grounded foot planting, and prop wrist regrip.
## Call `finish_wrists()` after any additional IK (e.g. Grab contacts) so wrist limits stay last.
func apply(dt: float, ctx: Dictionary) -> void:
	if dt <= 0.0 or not is_instance_valid(skeleton) or not is_instance_valid(figure): return
	var stands: bool = bool(ctx.get("stands", true))
	var player: AnimationPlayer = ctx.get("player")
	var book: Book = ctx.get("book")
	leaned = 0.0
	_off = _reach_for(dt, player, book, ctx) if stands else 0.0
	if absf(_off) > 0.0005 and _bones.get("Hips", -1) >= 0:
		var hi: int = _bones.Hips
		skeleton.set_bone_pose_position(hi, skeleton.get_bone_pose_position(hi) + Vector3(0.0, _knees(), 0.0))
	if stands:
		_legs(dt, player, ctx.get("floor_at", Callable()))
	elif not _rested:
		feet.reset()
	_rested = not stands
	if stands:
		_lean(player, book, float(ctx.get("prop_hits", 0.0)))
		_grip(dt, player, book)


## Clamps both wrists inside physiological limits. Always call last after all arm IK.
func finish_wrists() -> void:
	if wrists: wrists.limit()


func _knees() -> float:
	return clampf(_off * KNEES, -KNEES_MOST, KNEES_MOST)


func _clip_id(player: AnimationPlayer) -> String:
	if not is_instance_valid(player): return ""
	return String(player.current_animation).trim_prefix("fight/")


func _reach_for(dt: float, player: AnimationPlayer, book: Book, ctx: Dictionary) -> float:
	var rest := _off * exp(-GOES * dt)
	if not is_instance_valid(player) or book == null:
		return rest if absf(rest) > 0.001 else 0.0
	var clip := _clip_id(player)
	var hit: Dictionary = book.hits.get(clip, {})
	if hit.is_empty() or not bool(hit.get("aims", true)):
		return rest if absf(rest) > 0.001 else 0.0
	var limb := String(hit.feel[2]) if hit.has("feel") and hit.feel.size() >= 3 else ""
	if not (limb.ends_with("Hand") or limb.ends_with("Forearm")):
		return rest if absf(rest) > 0.001 else 0.0
	var target_rig: Skeleton3D = ctx.get("target_rig")
	if not is_instance_valid(target_rig):
		return rest if absf(rest) > 0.001 else 0.0
	var lands := float(book.contact.get(clip, 0.2))
	var t := player.current_animation_position
	var dy := float(ctx.get("target_y", 0.0)) - float(ctx.get("self_y", 0.0))
	var off := clampf(shoulder_offset(target_rig) - _shoulder_height + dy, -OFF_MOST, OFF_MOST)
	var w := smoothstep(lands - COMES, lands, t) * exp(-GOES * maxf(0.0, t - float(hit.next)))
	return lerpf(rest, off, w)


func _lean(player: AnimationPlayer, book: Book, prop_hits: float) -> void:
	var left := _off - _knees()
	if absf(left) < 0.001 or not is_instance_valid(player) or book == null: return
	var to_rig := skeleton.global_basis.orthonormalized().inverse() * figure.global_basis.orthonormalized()
	var across := (to_rig * Vector3.RIGHT).normalized()
	var up := (to_rig * Vector3.UP).normalized()
	var ahead := across.cross(up)
	var bones := [_bones.get("Chest", -1), _bones.get("UpperChest", -1)]
	for i in 2:
		var bi: int = bones[i]
		if bi < 0: continue
		var at := skeleton.get_bone_global_pose(bi)
		var way := _strikes(player, book, prop_hits) - at.origin
		var flat := Vector2(way.dot(up), way.dot(ahead))
		var to := acos(clampf((flat.x + left * (0.5 if i == 0 else 1.0)) / maxf(flat.length(), 0.05), -1.0, 1.0)) - flat.angle()
		to = clampf(to, -LEAN_MOST * 0.5, LEAN_MOST * 0.5)
		var parent := skeleton.get_bone_parent(bi)
		var above := skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
		skeleton.set_bone_pose_rotation(bi, (above.inverse() * Quaternion(across, to) * at.basis.get_rotation_quaternion()).normalized())
		left -= (Basis(across, to) * way - way).dot(up)
		leaned += to


func _strikes(player: AnimationPlayer, book: Book, prop_hits: float) -> Vector3:
	var clip := _clip_id(player)
	var limb := String(book.hits[clip].feel[2]) if book.hits.has(clip) else "R Hand"
	var side := "Left" if limb.begins_with("L") else "Right"
	var bname := side + ("LowerArm" if limb.ends_with("Forearm") else "Hand")
	var bi: int = _bones.get(bname, skeleton.find_bone(bname))
	if bi < 0: return Vector3.ZERO
	var hand := skeleton.get_bone_global_pose(bi).origin
	if prop_hits <= 0.0 or not book.moves.has(clip): return hand
	var tip := Book.tip(book.moves[clip], player.current_animation_position, book.mirrored)
	if tip == Vector3.ZERO: return hand
	return hand + skeleton.global_basis.orthonormalized().inverse() * (figure.global_basis.orthonormalized() * tip) * prop_hits


func _grip(dt: float, player: AnimationPlayer, book: Book) -> void:
	if not is_instance_valid(player) or book == null:
		wrists.let_go()
		return
	var clip := _clip_id(player)
	var tip := Book.tip(book.moves[clip], player.current_animation_position, book.mirrored) if book.moves.has(clip) else Vector3.ZERO
	if tip == Vector3.ZERO:
		wrists.let_go()
		return
	var bar := skeleton.global_basis.orthonormalized().inverse() * (figure.global_basis.orthonormalized() * tip.rotated(Vector3.RIGHT, leaned))
	for side in ["right", "left"]:
		wrists.regrip(side, bar, dt)


func _legs(dt: float, player: AnimationPlayer, floor_at: Callable) -> void:
	var place := figure.global_transform.orthonormalized()
	var clip := String(player.current_animation) if is_instance_valid(player) else ""
	var how := {}
	var under: float = floor_at.call(place.origin) if floor_at.is_valid() else place.origin.y
	feet.drop_most = GIVES + maxf(0.0, _knees())
	feet.sunk_most = 0.0
	if is_instance_valid(player) and clip in ["Walk", "Run"]:
		var film := player.get_animation(clip)
		var ahead := place.basis.z.signed_angle_to(_velocity, Vector3.UP) if _velocity.length() > 0.3 else 0.0
		how = {
			"gait": Feet.gait(film, skeleton),
			"phase": player.current_animation_position / maxf(film.length, 0.01),
			"way": wrapf(ahead * 2.0, -PI, PI) * 0.5,
		}
		feet.drop_most = Feet.DROP
		feet.sunk_most = 0.06
	elif is_instance_valid(player) and clip.ends_with("_walk") and player.has_animation(clip.trim_suffix("_walk")):
		how.stand = Feet.standing(player.get_animation(clip.trim_suffix("_walk")), skeleton)
		feet.drop_most = 0.15
	how.raised = _knees()
	if is_finite(under) and place.origin.y - under > 0.09:
		how.air = true
	var use_ground := floor_at if floor_at.is_valid() and _uneven(place, under, floor_at) else Callable()
	feet.step(dt, place, use_ground, _velocity, how)


func _uneven(place: Transform3D, under: float, floor_at: Callable) -> bool:
	if not is_finite(under): return false
	for way: Vector3 in [Vector3(0.4, 0, 0.5), Vector3(-0.4, 0, 0.5), Vector3(0.3, 0, -0.5), Vector3(-0.3, 0, -0.5)]:
		var y: float = floor_at.call(place * way)
		if is_finite(y) and absf(y - place.origin.y) > 0.004: return true
	return false

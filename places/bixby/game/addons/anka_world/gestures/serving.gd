extends RefCounted
## One right hand over Player.step(). The prop starts and ends at rest, in
## world metres, and moves only in the closed palm. On foot it stays there.
## The lip on a lid and the edge of a bun face back towards the wearer (+Z).

const Limbs := preload("limbs.gd")
## Model Y cabin metres, from the cup recess and an estimated spot behind it.
## Pass the actual holder or place on the table to pose() in world metres.
const CUP := Vector3(-0.0475, 0.814, -0.236)
const FOOD := Vector3(-0.0475, 0.838, -0.076)
const LIP := Vector3(0, 0.09, 0.026)
const BITE := Vector3(0, 0.05, 0.042)
const SECONDS := 2.9

var _arm := Limbs.new()
var _grip := {}


func open(folder: String) -> bool:
	_grip.clear()
	if not _arm.open(folder): return false
	var found := {}
	for kind in ["sip", "eat", "sip_scaled", "eat_scaled"]:
		if not _arm.has(kind): return false
		var data: Array = _arm.clips[kind].get("grip", [])
		if data.size() != 7: return false
		var q := Quaternion(data[3], data[4], data[5], data[6])
		if not q.is_normalized(): return false
		found[kind] = Transform3D(Basis(q.normalized()), Vector3(data[0], data[1], data[2]))
	_grip = found
	return true


## how: car, seat or foot. kind: sip or eat. phase: 0..1, contact at 0.5.
## Drive or seat with phase 0 or 1 leaves the live arm wholly alone.
func pose(rig: Skeleton3D, how: String, kind: String, phase: float, rest: Transform3D) -> Transform3D:
	if rig == null or kind not in ["sip", "eat"] or _grip.is_empty(): return rest
	var walking := how == "foot"
	var t := clampf(minf(phase, 1.0 - phase), 0.0, 0.5)
	if not walking and (t <= 0.0 or how not in ["car", "seat"]): return rest
	var clip := kind if how == "car" else kind + "_scaled"
	var arm := _arm.bones(rig, clip)
	var upper := rig.find_bone("Bip01_MUpperLip")
	var lower := rig.find_bone("Bip01_MBottomLip")
	if upper < 0 or lower < 0 or arm.size() < 3 or arm.has(-1): return rest
	var frame := rig.global_transform
	# The imported Rocketbox spine has -Y to the right. Level the carry
	# against gravity while walking. A table or car supplies its own frame.
	var right := -frame.basis.y.slide(Vector3.UP).normalized()
	var facing := Basis(right, Vector3.UP, right.cross(Vector3.UP)) if walking else rest.basis.orthonormalized()
	var mouth := frame * rig.get_bone_global_pose(upper).origin.lerp(rig.get_bone_global_pose(lower).origin, 0.5)
	var shoulder := frame * rig.get_bone_global_pose(arm[0]).origin
	if walking:
		rest = Transform3D(facing, shoulder + facing * Vector3(-0.025, -0.30, -0.31))
	var near := smoothstep(0.08 if walking else 0.26, 0.445, t)
	var held := _path(rest, facing, mouth, kind == "sip", walking, t, near)
	var grip: Transform3D = _grip[clip]
	grip.origin *= frame.basis.get_scale().x
	var closed := 1.0 if walking else smoothstep(0.14, 0.20, t)
	var reach := 1.0 if walking else smoothstep(0.0, 0.15, t)
	var from := _arm.now(rig, clip) if reach < 1.0 else PackedVector4Array()
	_arm.lay(rig, clip, _arm.at(clip, 0.0, closed))
	var target := held * grip.inverse()
	# Approach from the side with room for the open thumb.
	target.origin += facing * Vector3(0.032, 0.020, 0.025) * (1.0 - closed)
	_fit(rig, arm, target, facing, near)
	if reach < 1.0: _arm.lay(rig, clip, from, 1.0 - reach)
	if not walking and t <= 0.20: return rest
	return (frame * rig.get_bone_global_pose(arm[2])).orthonormalized() * grip


# Both directions along the same path. Lift straight out of the holder, clear
# the rim and chin, then tip around the drinking opening while it touches the lip.
static func _path(rest: Transform3D, facing: Basis, mouth: Vector3, sip: bool, walking: bool, t: float, near: float) -> Transform3D:
	var lift := 0.0 if walking else 0.105 * smoothstep(0.20, 0.29, t)
	var tip := lerpf(0.75, 1.16, smoothstep(0.44, 0.5, t)) if sip else 0.80
	var turn := facing * Basis(Vector3.RIGHT, tip * near) * Basis(Vector3.UP, (0.48 if sip else 0.80) * near) * Basis(Vector3.BACK, -0.34 * near)
	var start := rest.origin + rest.basis.y * lift
	var end := mouth - turn * (LIP if sip else BITE)
	var at := start.lerp(end, near) + facing * Vector3(0.045, 0.0, -0.12) * sin(PI * near)
	return Transform3D(turn, at)


# Two bones, no stretch. The shoulder and the two lengths are live, including
# the figure's driving fit. Carry the twist of the baked forearm into the bend.
static func _fit(rig: Skeleton3D, arm: PackedInt32Array, wrist: Transform3D, facing: Basis, near: float) -> void:
	var frame := rig.global_transform
	var upper := frame * rig.get_bone_global_pose(arm[0])
	var fore := frame * rig.get_bone_global_pose(arm[1])
	var hand := frame * rig.get_bone_global_pose(arm[2])
	var a := upper.origin.distance_to(fore.origin)
	var b := fore.origin.distance_to(hand.origin)
	var span := wrist.origin - upper.origin
	var d := clampf(span.length(), absf(a - b) + 0.001, a + b - 0.001)
	var along := (a * a + d * d - b * b) / (2.0 * d)
	var line := span.normalized() if span.length_squared() > 0.000001 else -facing.z
	# Down and out, with the elbow moving a little back under the wrist.
	var pole := (facing * Vector3(0.45, -1.0, 0.04 + 0.11 * near)).slide(line)
	if pole.length_squared() < 0.0001: pole = facing.z.slide(line)
	pole = pole.normalized()
	var elbow := line * along + pole * sqrt(maxf(0.0, a * a - along * along))
	var u := elbow.normalized()
	var f := (line * d - elbow).normalized()
	var hinge := f.cross(u).normalized()
	var top := Basis(u, hinge.cross(u), hinge)
	var twist := rig.get_bone_pose_rotation(arm[1])
	var roll := Quaternion(twist.x, 0, 0, twist.w).normalized()
	var bottom := Basis(f, hinge.cross(f), hinge) * Basis(roll)
	var parent := frame * rig.get_bone_global_pose(rig.get_bone_parent(arm[0]))
	rig.set_bone_pose_rotation(arm[0], (parent.basis.orthonormalized().transposed() * top).get_rotation_quaternion())
	rig.set_bone_pose_rotation(arm[1], (top.transposed() * bottom).get_rotation_quaternion())
	rig.set_bone_pose_rotation(arm[2], (bottom.transposed() * wrist.basis).get_rotation_quaternion())

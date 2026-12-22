extends RefCounted
# Rocketbox head axes: +X up, +Y forward, +Z left. In eye space +X
# looks ahead. All distances are in the original metre-scale rig.
var rig: Skeleton3D
var ids := {}
var phase: float
var attention := 0.
var glance := Vector2.ZERO
var active := false
var closure := 0.
var greeting := 0.
# The rig rests wide-eyed. An awake lid covers the top of the iris by a
# millimetre or two, and a smile lifts the lower one.
const AWAKE := .2
var engaged := false

func _init(root: Node3D, identity: String):
	rig = root.find_child("Skeleton3D", true, false)
	phase = fposmod(identity.hash() * .618033989, 7.)
	for side in ["L","R"]:
		for part in ["Eye","EyeBlinkTop","EyeBlinkBottom","InnerEyebrow","OuterEyebrow","MouthCorner","Cheek"]:
			var key: String = side+part
			ids[key] = rig.find_bone("Bip01_"+key)
			assert(ids[key]>=0,key)
	ids.Head = rig.find_bone("Bip01_Head")

func eye_center() -> Vector3:
	var left := rig.get_bone_global_pose(ids.LEye).origin
	var right := rig.get_bone_global_pose(ids.REye).origin
	return rig.to_global((left+right)*.5)

func offset(key: String, movement: Vector3):
	var bone: int = ids[key]
	rig.set_bone_pose_position(bone,rig.get_bone_rest(bone).origin+movement)

# Call after sampling a body clip. Its rotation channels are absolute,
# while the facial translations are always measured from the bind pose.
func sample(actor: Node3D, time: float, dt: float, visible: bool, target: Vector3, engage: bool, chat: bool):
	if not visible and not active: return
	active = visible
	var t := time+phase
	var cycle := fposmod(t,7.1+.15*phase)
	var since := minf(absf(cycle-1.03),absf(cycle-4.83-.32*sin(phase)))
	closure = 1.-smoothstep(.018,.113,since) if visible else 0.
	var local := actor.global_basis.orthonormalized().inverse()*(target-actor.global_position)
	var yaw := atan2(local.x,local.z)
	var looking := visible and engage and absf(yaw)<1.15
	if looking and not engaged: greeting = time
	engaged = looking
	attention = lerpf(attention,float(looking),1.-exp(-6.*dt)) if visible else 0.
	var aim := Vector2.ZERO
	if looking:
		# The authored idle can already be looking sideways. Turn only the
		# remaining angle, in the sampled head's frame, not the torso's.
		var pivot := rig.global_transform*rig.get_bone_global_pose(ids.Head)
		var direction := pivot.basis.orthonormalized().inverse()
		var ahead := direction*(rig.global_basis*rig.get_bone_global_pose(ids.LEye).basis.x)
		var ray := direction*(target-eye_center())
		aim.x=clampf(atan2(ray.z,ray.y)-atan2(ahead.z,ahead.y),-.59,.59)
		aim.y=clampf(atan2(ray.x,ray.y)-atan2(ahead.x,ahead.y),-.31,.31)
	glance = glance.lerp(aim if looking else Vector2.ZERO,1.-exp(-9.*dt)) if visible else Vector2.ZERO
	var warmth := attention*(1. if chat else .6)
	if attention>.001:
		var turn := Quaternion(Vector3.RIGHT,.62*glance.x)
		var dip := sin(PI*clampf((time-greeting)/.53,0.,1.))
		var nod := Quaternion(Vector3.BACK,-.62*glance.y+.086*attention*dip+.014*warmth*sin(5.*t))
		rig.set_bone_pose_rotation(ids.Head,rig.get_bone_pose_rotation(ids.Head)*turn*nod)
	var lid := lerpf(AWAKE,1.,closure) if visible else 0.
	var squint := maxf(closure,.25*warmth)
	for side in ["L","R"]:
		var sign_x := 1. if side=="L" else -1.
		offset(side+"EyeBlinkTop",Vector3(-.014,.002,0)*lid)
		offset(side+"EyeBlinkBottom",Vector3(.005,.001,0)*squint)
		offset(side+"InnerEyebrow",Vector3(.0024,.0005,0)*warmth)
		offset(side+"OuterEyebrow",Vector3(.001,0,0)*warmth)
		offset(side+"MouthCorner",Vector3(.006,-.002,sign_x*.004)*warmth)
		offset(side+"Cheek",Vector3(.002,.001,0)*warmth)
		if visible:
			var eye: int = ids[side+"Eye"]
			var flick := .034*tanh(5.*sin(t*1.78))*(1.-attention*.74)
			var aim_eye := Vector2(-sign_x*.014,0)
			if attention>.001:
				# Sample after the head turn. Aim each eye from its own socket.
				var socket := rig.global_transform*rig.get_bone_global_pose(eye)
				var ray := socket.basis.orthonormalized().inverse()*(target-socket.origin)
				var correction := Vector2(atan2(ray.z,ray.x),atan2(ray.y,maxf(.05,ray.x)))
				aim_eye = aim_eye.lerp(correction.limit_length(.32),attention)
			var sweep := Quaternion(Vector3.DOWN,aim_eye.x+flick)
			var tilt := Quaternion(Vector3.BACK,aim_eye.y+.012*sin(t))
			rig.set_bone_pose_rotation(eye,rig.get_bone_pose_rotation(eye)*sweep*tilt)

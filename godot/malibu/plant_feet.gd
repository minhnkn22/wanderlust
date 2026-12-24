extends RefCounted
# Local two-link solve on the sampled pose, preserving the shoe orientation.
# Only correct abrupt ground changes. The captured gait owns flat surfaces.
static func plant(rig: Skeleton3D, chain: Array, rise: float):
	if absf(rise) < .001: return
	var thigh:=rig.get_bone_global_pose(chain[0])
	var shin:=rig.get_bone_global_pose(chain[1])
	var shoe:=rig.get_bone_global_pose(chain[2])
	var a:=thigh.origin
	var b:=shin.origin
	var c:=shoe.origin
	var goal:=c+rig.global_basis.inverse()*(Vector3.UP*rise)
	var axis:=(goal-a).normalized()
	var upper:=a.distance_to(b)
	var lower:=b.distance_to(c)
	var dist:=clampf(a.distance_to(goal),absf(upper-lower)+.001,upper+lower-.001)
	var projected:=(upper*upper+dist*dist-lower*lower)/(2.*dist)
	var pole:=(b-a).slide((c-a).normalized())
	var forward: Vector3=chain[3]
	if pole.dot(forward)<.008: pole=forward
	var knee:=a+axis*projected+pole.slide(axis).normalized()*sqrt(maxf(0.,upper*upper-projected*projected))
	thigh.basis=Basis(Quaternion((b-a).normalized(),(knee-a).normalized()))*thigh.basis
	rig.set_bone_global_pose(chain[0],thigh)
	shin=rig.get_bone_global_pose(chain[1])
	var moved:=rig.get_bone_global_pose(chain[2]).origin
	shin.basis=Basis(Quaternion((moved-shin.origin).normalized(),(goal-shin.origin).normalized()))*shin.basis
	rig.set_bone_global_pose(chain[1],shin)
	shoe.origin=rig.get_bone_global_pose(chain[2]).origin
	rig.set_bone_global_pose(chain[2],shoe)

static func apply(actor: Dictionary,game,legs: Array,dt: float):
	var root: Node3D=actor.root
	var road=game.road
	var s: float=game.foot_s
	var lateral:float=absf((game.feet*road.frame(s)).x)
	if lateral<road.kerb-.35 or lateral>road.kerb+3.15 or road.on_deck(game.feet):
		actor.erase("supports")
		return
	var rig:Skeleton3D=actor.face.rig
	var forward:=root.global_basis.z.normalized()
	var bend:=rig.global_basis.inverse()*forward
	var chains:=[]
	var heights:=[]
	for names in legs:
		var foot:=rig.find_bone(names[2])
		var toe:=rig.find_bone(names[2].replace("Foot","Toe0"))
		var heel:=rig.to_global(rig.get_bone_global_pose(foot).origin)
		var tip:=rig.to_global(rig.get_bone_global_pose(toe).origin)
		# The outer rim can overhang a kerb without carrying any weight.
		var support:float=maxf(road.floor_y(heel,s),road.floor_y(heel.lerp(tip,.35),s))
		# Retain the standing level while the heel rolls off it. A rim
		# behind the ankle alone must never pull a walker up a step.
		var rim:float=road.floor_y(heel-forward*.045,s)
		heights.append(maxf(support,minf(game.feet.y,rim)))
		chains.append([rig.find_bone(names[0]),rig.find_bone(names[1]),foot,bend])
	var low:=minf(heights[0],heights[1])
	var high:=maxf(heights[0],heights[1])
	# Keep the calibrated flat gait, and limit the vertical speed as a heel
	# rolls off an edge. Reset history across teleports and jump transitions.
	if game.foot.state==game.Stride.GATHER or high-low>.31 or maxf(absf(high-game.feet.y),absf(low-game.feet.y))<.036:
		heights=[game.feet.y,game.feet.y]
	if game.foot.state==game.Stride.SETTLE and not actor.has("supports"):
		actor.supports=[game.feet.y,game.feet.y]
		actor.support_at=game.feet
	if actor.has("supports") and game.feet.distance_to(actor.support_at)<.55:
		for i in 2:
			heights[i]=move_toward(actor.supports[i],heights[i],dt*2.25)
	actor.supports=heights
	actor.support_at=game.feet
	low=minf(heights[0],heights[1])
	root.global_position.y+=low-game.feet.y
	for i in 2: plant(rig,chains[i],heights[i]-low)

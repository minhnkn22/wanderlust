extends RefCounted
## Mercado's fixed masonry has one layer. The same detached course stops
## blocking new sounds and the next step as soon as it stops shielding heat.
const Heat:=preload("heat.gd")
const GLASS:=64 # solid to feet, transparent to sight
var field:Heat
var _step:=PhysicsShapeQueryParameters3D.new()

func _init(world_field:Heat) -> void:
	field=world_field
	var body:=CapsuleShape3D.new()
	body.radius=.24
	body.height=1.75
	_step.shape=body
	_step.collision_mask=Heat.SHIELD|GLASS

# A single obstructed shot still carries around a corner. This is an
# estimated level at onset, not a room response or a filter on the mix.
func transmission(at:Vector3) -> float:
	var ear:=field.get_viewport().get_camera_3d()
	if not ear: return 1.
	return lerpf(.25,1.,field.exposure(at,ear.global_position))

func route(feet:Vector3,velocity:Vector3,goal:Vector3) -> Vector3:
	if velocity.is_zero_approx(): return velocity
	var world:=field.get_world_3d().direct_space_state
	_step.transform=Transform3D(Basis.IDENTITY,feet+Vector3.UP*.88)
	var reach:=minf(1.1,feet.distance_to(goal))
	var direction:=velocity.normalized()
	# Prefer the pavement side (+Z) if both detours are clear. Preserve
	# the original destination and head directly for it once clear.
	var side:=-1. if direction.x>0. else 1.
	for angle in [0.,side*PI/3.,-side*PI/3.,side*PI/2.,-side*PI/2.]:
		var way:=direction.rotated(Vector3.UP,angle)
		_step.motion=way*reach
		var fractions:=world.cast_motion(_step)
		if fractions.size()==2 and fractions[0]>=1.:
			return velocity if angle==0. else way*velocity.length()
	return Vector3.ZERO

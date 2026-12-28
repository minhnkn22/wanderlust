extends RefCounted
## The view of a game on foot: from behind somebody and past their shoulder, nearer in a room, never in a wall. The figure is the game's.
##
##   camera.global_transform = shoulder.eye(walker, yaw, pitch, dt)      # every drawn frame
##   if shoulder.close(): show the figure as a shadow only               # no room behind it: the eye is in its back
##   shoulder.reset()                                                    # before a cut
##
## Looking up, the eye stays low behind them and turns on up.

const Boom := preload("boom.gd")
const Sight := preload("sight.gd")

## Metres over the feet that it turns about, from there to the eye, the same in a room, and to the right.
var height := 1.18
var arm := 3.28
var arm_inside := 1.9
var side := 0.47
## Radians that it looks down when the look is level, and how far the arm itself goes down and up.
var down := 0.25
var arm_turns := Vector2(-1.36, 0.17)
var looks := Vector2(-1.45, 1.1)
var boom := Boom.new()
var _sight
var _at := Vector3.INF


# With a wall at their back there is no arm at all: the eye stays on their side of it and rises to their own.
func _init() -> void: boom.shortest = 0.02


func reset() -> void:
	boom.reset()
	_sight = null


func close() -> bool: return boom.length < 0.75


func eye(walker, yaw: float, pitch: float, dt: float) -> Transform3D:
	var ground = walker.ground
	# Whoever is suddenly somewhere else did not walk there.
	if _at.distance_to(walker.body) > 2.0: reset()
	_at = walker.body
	var focus: Vector3 = walker.body + Vector3.UP * (height - walker.rise - 0.18 * walker.lift - 0.057 * walker.stride.load)
	var tilt := clampf(pitch - down, looks.x, looks.y)
	var turn := Basis(Vector3.UP, yaw)
	var ray := turn * (Basis(Vector3.RIGHT, clampf(tilt, arm_turns.x, arm_turns.y)) * Vector3.BACK)
	var most := arm if is_nan(ground.height(ground.floors, walker.body)) else arm_inside
	_sight = Sight.about(ground, focus, arm + side, _sight, dt)
	var at := boom.place(_sight, focus, ray, most, turn.x, side, dt)
	at.y += (walker.eye_height - height) * (1.0 - smoothstep(0.2, 0.75, boom.length))
	at.y = maxf(at.y, walker.body.y - walker.lift + 0.2)
	return Transform3D(turn * Basis(Vector3.RIGHT, tilt), at)

extends "player.gd"
## The figure of player.gd with somebody of performer.gd in its place: the same steps, seats, doors and hands, and a face that bears being looked at.
## Without a performer it is player.gd and nothing else.
##
##   var figure := PlayerClose.new()
##   figure.open("res://assets/people/players/pm")                        # the one whose motions it has
##   figure.become("/folder/of/packs", {"who": "somebody", "wears": "m_shirt"})    # False, and the figure stays as it is, if they are not there
##   figure.close.dye({"top": Color("7f8f76")})
##
## A call of open() puts the plain figure back.

const Performer := preload("performer.gd")

# The figures of player.gd were bound on their backs: up is +Z of their mesh, and they look along -Y.
const LAID := Transform3D(Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP), Vector3.ZERO)

var close: Performer
var _seen := "all"


func open(folder: String) -> bool:
	if not super(folder): return false
	be_plain()
	return true


func become(folder: String, plan: Dictionary, number := 1) -> bool:
	if not _actor: return false
	var one := Performer.new()
	plan = plan.duplicate()
	plan.erase("moves")
	add_child(one)
	if not one.open(folder, plan, number):
		one.queue_free()
		return false
	be_plain()
	close = one
	for part in _parts: part.visible = false
	if not rig.skeleton_updated.is_connected(_follow): rig.skeleton_updated.connect(_follow)
	_show(_seen)
	_follow()
	return true


func be_plain() -> void:
	if close: close.queue_free()
	close = null
	for part in _parts: part.visible = true


func glow(light: Vector3, from := Vector3.BACK) -> void:
	super(light, from)
	if close: close.glow(light, from)


func warm() -> Array[MeshInstance3D]:
	var all := super()
	if close:
		for part in [close.head, close.hair, close.brows, close.body]: if part: all.append(part)
	return all


func step(dt: float, now: Dictionary) -> void:
	super(dt, now)
	if close and is_visible_in_tree(): close.step(dt)


func _show(seen: String) -> void:
	super(seen)
	_seen = seen
	if close == null: return
	for part: MeshInstance3D in [close.head, close.hair, close.body]:
		if part: part.cast_shadow = ONLY if seen == "shadow" or (seen == "headless" and part != close.body) else ON
	close.brows.visible = seen == "all"


# Hands close round a cup after step(), so the bones are read when all of that is done.
func _follow() -> void:
	if close == null or not is_visible_in_tree(): return
	close.global_transform = _actor.global_transform * Transform3D(HALF_TURN, Vector3.ZERO)
	close.follow(rig, close.global_transform.affine_inverse() * rig.global_transform, _body.skin, LAID)

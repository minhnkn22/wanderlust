extends Node3D
# The cable from the nearest charging post to the car's port, with the post's own plug on its end.
const Cable := preload("res://addons/anka_world/props/cable.gd")
# The charging post whose cable this is, or null.
var post
var cable := Cable.new()
var plug := Node3D.new()
# How far the plug goes into the port.
const IN := 0.03
var _pose := Transform3D.IDENTITY
var _of


func _ready():
	add_child(cable)
	add_child(plug)


# `cut`: the picture jumps, so the cable is at rest already.
# `sheet` is the car's.
func update_lead(g, sheet: Dictionary, forecourt, dt: float, cut := false):
	visible = g.charging
	if not visible:
		post = null
		_pose = Transform3D.IDENTITY
		return
	var car: Transform3D = g.car.transform
	var port: Dictionary = sheet.port
	post = forecourt.post(car * _vector(port.at))
	if car != _pose:
		_pose = car
		_lay(car, _vector(port.at), _vector(port.out).normalized(), Vector2(sheet.size[1], sheet.size[0]) * 0.5, forecourt)
	if cut: cable.settle()
	else: cable.advance(dt)


func _lay(car: Transform3D, port: Vector3, out: Vector3, half: Vector2, forecourt) -> void:
	var side := signf(port.x)
	_dress(car, port - out * IN, out)
	var grip: Vector3 = plug.transform * post.spot("grip")
	var from: Vector3 = post.point("outlet")
	var sill: Vector3 = post.point("sill")
	var ahead: Vector3 = -post.basis.z
	var way := [from, from + Vector3.DOWN * 0.12, sill + Vector3.UP * 0.06, sill + ahead * 0.3 + Vector3.DOWN * 0.25]
	var start: Vector3 = car.affine_inverse() * way[-1]
	# Round the car and not under it, however it stands to the post.
	var room := Rect2(-half.x, -half.y, half.x * 2.0, half.y * 2.0).grow(0.22)
	for at in Cable.around(Vector2(start.x, start.z), Vector2(room.end.x * side + 0.3 * side, port.z + 0.1), room).slice(1):
		way.append(car * Vector3(at.x, 0.05, at.y))
	way.append(grip + car.basis * Vector3(0.12 * side, -0.16, 0.0))
	way.append(grip)
	cable.material_override = post.body.finishes.rubber
	cable.lay(way, 0.0125, forecourt.ground(post))


# The post's own plug, its tip in the port and its cable end along `out`.
func _dress(car: Transform3D, port: Vector3, out: Vector3) -> void:
	if _of != post:
		for old in plug.get_children(): old.queue_free()
		for part: MeshInstance3D in post.body.parts.plug:
			var copy: MeshInstance3D = part.duplicate()
			copy.visible = true
			plug.add_child(copy)
		_of = post
	var tip: Vector3 = post.spot("tip")
	var along: Vector3 = (post.spot("grip") - tip).normalized()
	var turn := Basis(Quaternion(along, (car.basis * out).normalized()))
	plug.transform = Transform3D(turn, car * port - turn * tip)


func _vector(at: Array) -> Vector3:
	return Vector3(at[0], at[1], at[2])

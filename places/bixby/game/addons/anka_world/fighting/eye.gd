extends RefCounted
## Camera-local radians and degrees to subtract from the base FOV. Use real seconds.
var at := Vector3.ZERO
var _force := Vector2.ZERO
var _beat := 0.0
var _age := 1.0
var _finish := false
var _shake := 0.0


func contact(point: Vector3, impulse: Vector3, force: float, finish := false, camera_basis := Basis.IDENTITY) -> void:
	at = point
	var v := camera_basis.inverse() * impulse.normalized()
	_force = Vector2(v.x, v.y)
	_finish = finish
	_beat = 1.0 if finish else lerpf(0.26, 1.0, smoothstep(0.65, 2.05, force))
	_age = 0.0


func jolt(much: float) -> void:
	_shake = maxf(_shake, much)


func tick(real_dt: float, shake := 1.0, wave := true) -> Dictionary:
	_age += real_dt
	var t := _age / (1.22 if _finish else 1.0)
	var kick := smoothstep(0.0, 0.034, t) * (1.0 - smoothstep(0.034, 0.096, t))
	var recoil := smoothstep(0.062, 0.118, t) * (1.0 - smoothstep(0.118, 0.216, t))
	var turn := Vector3(0.037 * _force.y, -0.024 * _force.x, -0.044 * _force.x)
	turn *= (kick - 0.24 * recoil) * _beat * (1.2 if _finish else 1.0)
	turn.x += _shake * 0.04
	_shake = move_toward(_shake, 0.0, real_dt * 5.0)
	var power := _beat * _beat
	var zoom := smoothstep(0.0, 0.050, t) * (1.0 - smoothstep(0.060, 0.19 + 0.12 * power, t))
	var phase := minf(1.0, _age / (0.205 if _finish else 0.158))
	var strength := (1.0 if _finish else 0.82) * smoothstep(0.68, 0.95, _beat)
	return {"turn": turn * shake, "zoom": zoom * (6.1 if _finish else 4.6 * power),
		"shock": Vector2(phase, strength if wave and phase < 1.0 else 0.0)}

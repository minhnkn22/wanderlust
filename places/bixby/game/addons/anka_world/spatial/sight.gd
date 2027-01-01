extends RefCounted
## Supply a first-hit ray (empty dictionary on a miss), excluding the observer.
var ray: Callable
var closed: Callable # chest position -> bool
var perch: Callable # feet -> stable platform id, empty string on ordinary ground
var perch_distance := 60.0
var room_distance := 50.0
var chest_height := 1.3


func _init(first_hit: Callable) -> void:
	ray = first_hit


func can_spawn_at(observer: Vector3, at: Vector3, camera: Camera3D, minimum: float) -> bool:
	var distance := observer.distance_squared_to(at)
	if distance < minimum * minimum: return false
	if perch.is_valid():
		var platform: String = perch.call(at)
		if platform != "" and (distance < perch_distance * perch_distance or platform == perch.call(observer)):
			return false
	var target := at + Vector3.UP * chest_height
	if closed.is_valid() and distance < room_distance * room_distance and closed.call(target):
		return false
	if not camera.is_position_in_frustum(target): return true
	var hit: Dictionary = ray.call(camera.get_camera_transform().origin, target)
	return not hit.is_empty()


## Specify the exact physics shape when the target itself can intercept the ray.
func can_reach(eye: Vector3, chest: Vector3, aim: Vector3, reach: float,
		body: CollisionObject3D = null, shape := -1) -> bool:
	if chest.distance_squared_to(aim) > reach * reach: return false
	return _clear(eye, aim, body, shape) or _clear(chest, aim, body, shape)


func _clear(origin: Vector3, aim: Vector3, body: CollisionObject3D, shape: int) -> bool:
	var hit: Dictionary = ray.call(origin, aim)
	return hit.is_empty() or (body != null and shape >= 0 and hit.collider == body and hit.shape == shape)

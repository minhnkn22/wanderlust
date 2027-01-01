extends RefCounted
## Short, decelerating travel. A prediction never commits a hit.
const FLAT := Vector3(1, 0, 1)
const RADIUS := 0.285
const WIDTH := 0.64
const DRAG := 7.5
var way: Vector3
var speed: float


func _init(direction: Vector3, metres_per_second: float):
	way = (direction * FLAT).normalized()
	speed = metres_per_second


static func lane(host, who: Node3D, direction: Vector3, travel: float) -> Dictionary:
	var start := who.global_position
	var stop := travel
	var wall := {}
	var low := false
	var partner: Node3D
	for height in [1.16, 0.38]:
		var from: Vector3 = start + Vector3.UP * height
		var hit: Dictionary = host.ray(from, from + direction * (travel + RADIUS))
		if hit.is_empty(): continue
		var room := maxf(0.0, from.distance_to(hit.position) - RADIUS)
		if room > stop or (not wall.is_empty() and room >= stop - 0.015): continue
		stop = room
		wall = hit
		low = height < 1.0
	for g: Node3D in host.around(start, travel + 1.15):
		if g == who or g == host.me() or not host.eligible(g): continue
		var offset := g.global_position - start
		if absf(offset.y) > 0.72: continue
		var along := offset.dot(direction)
		var side := (offset * FLAT - direction * along).length_squared()
		if along <= 0.0 or side >= WIDTH * WIDTH: continue
		var room := maxf(0.0, along - sqrt(WIDTH * WIDTH - side))
		if room >= stop or host.ray(start + Vector3.UP, g.global_position + Vector3.UP): continue
		stop = room
		partner = g
	return {"distance": stop, "wall": {} if partner else wall, "low": low, "partner": partner}


## Returns {} while moving, otherwise the final obstacle or an open-ground stop.
func advance(host, who: Node3D, dt: float) -> Dictionary:
	if dt <= 0.0: return {}
	var start := who.global_position
	var next := maxf(0.0, speed - DRAG * dt)
	var travel := (speed + next) * 0.5 * minf(dt, speed / DRAG)
	var scan := lane(host, who, way, travel)
	var to := start + way * float(scan.distance)
	var ground: Dictionary = host.ray(to + Vector3.UP * 0.29, to - Vector3.UP * 0.51)
	if ground.is_empty() or ground.normal.y < 0.58: return {"edge": true}
	to.y = ground.position.y
	host.move_fighter(who, (to - start) / dt, dt)
	if who.global_position.distance_to(to) > 0.06: return {"blocked": true}
	speed = next
	if scan.partner or scan.wall or speed <= 0.05: return scan
	return {}

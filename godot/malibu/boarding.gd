extends RefCounted

# One simulation clock. The trip already owns its final state, so saving or
# skipping a transfer cannot replay an interaction or create a second cup.
const ALIGN := 0.44
var clip: Dictionary
var enter: bool
var elapsed := 0.0
var path := PackedVector3Array()
var length := 0.0
var span := 0.0
var initial: float
var from: Transform3D
var cockpit: bool
var first: bool
var held := {}
var fov: float
var offset: Vector3
var step := 0.0
var pivot_phase := 0.0
var pivot_angle := 0.0

# Move through the same measured contact poses at different rates. Exiting
# takes weight on the leading foot, entering settles onto the cushion.
func pose_time(t: float) -> float:
	var anchor:=.39 if enter else .56
	var accent:=.026 if enter else .021
	var pose:=1.-t if enter else t
	var free:=smoothstep(.16,.32,pose)*(1.-smoothstep(.6,.735,pose))
	return t+accent*sin(TAU*(t-anchor))*sin(PI*t)*free

var fraction := 0.0
var point: Vector3
var yaw: float
var stand: float
var opening: float
var approaching := false
var ground := NAN


func _init(game, data: Dictionary):
	clip = data
	enter = not game.driving
	initial = game.facing - game.car.rotation.y
	cockpit = game.driver_view
	first = cockpit or game.first_person
	# A fresh movement request skips. Let go of keys already down at F.
	for key in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_SPACE]:
		if Input.is_physical_key_pressed(key):
			held[key] = true
	from = game.camera.transform
	fov = game.camera.fov
	offset = from.origin - game.feet
	if game.first_person:
		offset = Vector3.BACK.rotated(Vector3.UP, game.yaw) * 3.28
		offset.y = 2.2


# Same candidates and 16 cm samples as boarding.js, checked against the
# native car envelope, world contacts and live traffic.
func plan(game, landing: Vector3) -> bool:
	var start: Vector3 = game.feet
	start.y = landing.y
	var options := [[start, landing]]
	for end in [-1, 1]:
		var near: Vector3 = game.car.transform * Vector3(1.43, 0, end * 2.88)
		var far: Vector3 = game.car.transform * Vector3(-1.54, 0, end * 2.88)
		options.append([start, far, landing])
		options.append([start, near, far, landing])
	for route in options:
		var total := 0.0
		for i in range(1, route.size()):
			if not game.clear_path(route[i], route[i-1]):
				total = INF
				break
			total += route[i].distance_to(route[i-1])
		if is_finite(total) and (path.is_empty() or total < length):
			path = PackedVector3Array(route)
			length = total
	if length > 0.001:
		span = length / 1.62 + 0.38
	return not path.is_empty()


func walk_in(game, time: float) -> void:
	var f := clampf(time / span, 0, 1)
	var r := minf(0.32, 0.32 / span)
	var travel := f - r / 2
	if f < r:
		travel = f * f / (2 * r)
	elif f > 1 - r:
		travel = 1 - r - (1 - f) ** 2 / (2 * r)
	var distance := length * travel / (1 - r)
	point = path[0]
	yaw = initial
	var s := 0.0
	for i in range(1, path.size()):
		var delta := path[i] - path[i-1]
		var meters := delta.length()
		var angle: float = atan2(-delta.x, -delta.z) - game.car.rotation.y
		var weight := smoothstep(0, 0.37, time) if i == 1 else smoothstep(s-0.33, s+0.33, distance)
		yaw = lerp_angle(yaw, angle, weight)
		point += delta * clampf((distance - s) / maxf(0.001, meters), 0, 1)
		s += meters


# The floor under the body, eased across a kerb or a road edge so the door
# step never reads as a jump. The landing often straddles such an edge.
func floor_under(game, dt: float) -> float:
	var target: float = game.road.floor_y(point, game.station)
	ground = target if is_nan(ground) or dt <= 0 else lerpf(ground, target, 1.0 - exp(-12.0 * dt))
	return ground


func advance(game, dt: float) -> bool:
	elapsed += dt
	var pre := span + ALIGN if enter else 0.0
	step = clampf((elapsed - pre) / clip.duration, 0, 1)
	var progress:=pose_time(step)
	fraction = 1.0 - progress if enter else progress
	var index: float = fraction * (clip.frames.size()-1)
	var i := mini(floori(index), clip.frames.size()-2)
	var a: Array = clip.frames[i]
	var b: Array = clip.frames[i+1]
	var t := index - i
	point = game.car.transform * Vector3(lerpf(a[0], b[0], t), 0, lerpf(a[1], b[1], t))
	yaw = lerpf(a[2], b[2], t)
	stand = lerpf(a[3], b[3], t)
	opening = lerpf(a[4], b[4], t)
	var seat := point.y
	pivot_phase=1.0
	approaching = elapsed < span
	if enter and elapsed < pre:
		var target := yaw
		yaw = initial
		if span > 0:
			walk_in(game, elapsed)
		pivot_phase=clampf((elapsed-span)/ALIGN,0.,1.)
		pivot_angle=angle_difference(yaw,target)
		yaw = lerp_angle(yaw, target, smoothstep(span, pre, elapsed))
	elif not enter and step == 1:
		pivot_phase=clampf((elapsed-clip.duration)/ALIGN,0.,1.)
		pivot_angle=angle_difference(yaw,game.facing-game.car.rotation.y)
		yaw = lerp_angle(yaw, game.facing-game.car.rotation.y, smoothstep(clip.duration, clip.duration+ALIGN, elapsed))
	point.y = lerpf(seat, floor_under(game, dt), stand)
	return elapsed >= span + ALIGN + clip.duration


func camera(game) -> void:
	var cam: Camera3D = game.camera
	# Follow the shift from seated hips to the standing shoulder.
	var lift := smoothstep(.42,.79,fraction)
	var follow: Vector3 = game.car.transform * Vector3(0,1.36+.22*lift,4.27).rotated(Vector3.UP,-1.29+.24*lift)
	var center: Vector3 = game.car.transform * Vector3(-.78-.45*lift,.83+.21*lift,.12*lift)
	var start := smoothstep(0,0.64,elapsed)
	var finish := smoothstep(0.69,1,step) if enter else smoothstep(.78,1.,elapsed/(clip.duration+ALIGN))
	var walk := 1.0 - smoothstep(0.56,1,elapsed/span) if approaching else 0.0
	var aim := center.lerp(point + Vector3.UP * 0.97, walk)
	if walk > 0:
		# Swing around the walker instead of passing through their head
		# when approaching from the opposite side of the car.
		var end := follow - center
		var begin := offset - Vector3.UP * 0.97
		var horizontal := Vector2(end.x,end.z).slerp(Vector2(begin.x,begin.z),walk)
		follow = aim + Vector3(horizontal.x,lerpf(end.y,begin.y,walk),horizontal.y)
	var shot := Transform3D(Basis.IDENTITY,follow).looking_at(aim)
	var result := from.interpolate_with(shot,start).interpolate_with(cam.transform,finish)
	# Pass through the front window opening before retreating past the pillar.
	if cockpit and start < 1:
		var local: Vector3 = result.origin * game.car.transform
		local.z = lerpf((from.origin * game.car.transform).z, local.z, smoothstep(0.28,0.85,start))
		result.origin = game.car.transform * local
	# Lift the boom when crossing the car from the passenger side.
	if not cockpit:
		var local: Vector3 = result.origin * game.car.transform
		var across := 1.0 - smoothstep(0,1.06,maxf(absf(local.x)-1,absf(local.z)-2.42))
		var weight := across * start * (1-finish)
		result.origin.y += weight * maxf(0,2.27-result.origin.y)
		if weight > 0 and Vector2(result.origin.x-aim.x,result.origin.z-aim.z).length() > 0.05:
			result = result.interpolate_with(result.looking_at(aim),weight)
	cam.transform = result
	cam.fov = lerpf(lerpf(fov,47+15*walk,start),cam.fov,finish)

extends CharacterBody3D
## One rideable horse, mule or ox: obeys plain numeric input, goes uphill,
## jumps fences or refuses when too high or unsafe to land, slides along walls,
## stays off cliffs, and optionally tires at a gallop. Works on walking/ground.gd,
## any underfoot floor_at callable, or 3D physics terrain.
##
##   var m := Mount.new()
##   add_child(m)
##   m.setup("courier", 7, ground)
##   m.put(start_pos, start_yaw)
##   m.drive(dt, go, turn, spur)   # go [-1,1], turn [-1,1], spur [0,1]
##
## Owns no game rules (ownership, stables, coins, quests, combat, camera).

const Horse := preload("horse.gd")
const Ground := preload("../walking/ground.gd")

const WALK := 1.8
const TROT := 4.0
const CANTER := 7.0
const BACKS := 1.3
const FALLS := 12.0
## Radius of the fore/hind pillars and how high they hang over the hooves.
const THICK := 0.34
const HANGS := 0.55
## Metres the ground may rise or drop within a single step.
const RISES := 0.6
const DROPS := 1.1
## Highest obstacle that can be jumped.
const LEAPS := 1.3
## Maximum horizontal travel per collision substep (keeps 20 Hz gallop safe).
const SUBSTEP := 0.25
## Metres below the last firm footing after which a fall is out of the world.
const ABYSS := 40.0
## Walls of the ground nearer than this are looked at, gathered anew after so many metres or seconds.
const NEAR := 42.0
const NEAR_MOVED := 6.0
const Near := preload("../walking/near.gd")

## gallop top speed (m/s) and seconds of continuous gallop before blowing.
const KINDS := {
	"pony": {"gallop": 12.0, "wind": 24.0},
	"courier": {"gallop": 14.0, "wind": 38.0},
	"war": {"gallop": 13.0, "wind": 32.0},
	"mule": {"gallop": 9.0, "wind": 50.0},
	"ox": {"gallop": 2.4, "wind": 90.0},
}
## Maximum turn speed (rad/s) by forward speed (m/s).
const TURNS := [[0.0, 1.9], [1.8, 1.9], [4.0, 1.5], [7.0, 1.05], [10.0, 0.75], [14.0, 0.58]]

signal refused(reason: String)
signal landed(at: Vector3, impact_speed: float)
signal exhausted

var kind := "pony"
var seed := 1
var body: Node3D
## Optional walking/ground.gd or underfoot-compatible object (floors/blocks/floor_height_at/floor_at).
var ground: Object = null
## Optional func(world: Vector3) -> float returning ground Y or NAN.
var floor_at := Callable()
## Optional func(world: Vector3) -> bool returning true where water is too deep.
var water_at := Callable()
## Optional func(world: Vector3) -> bool returning true under a low roof.
var ceiling_at := Callable()
## Optional func(world: Vector3) -> Vector3 returning a safe point for fallback reset.
var nearest_safe := Callable()
## Optional func(foot: int, at: Vector3, hard: float) for audio/bank.gd hoof sounds.
## foot is 0..3 for hooves and -1 on jump landing.
var on_hoof := Callable():
	set(v):
		on_hoof = v
		if is_instance_valid(body): body.on_hoof = v
## Optional func(reason: String) called when the mount refuses ("wall", "edge", "too_high", "no_landing").
var on_refuse := Callable()
## Also query Godot 3D physics (walls and floors on wall_mask/ground_mask) when inside tree.
var use_physics := true
var ground_mask := 1
var wall_mask := 1
var body_layer := 16

## Set false if a game does not want stamina / wind limits.
var tires := true
## Optional speed/stamina overrides; <= 0 uses KINDS defaults.
var max_speed := 0.0
var stamina_seconds := 0.0
## Optional hitched cart (cart.gd).
var cart: Node3D = null

## Held: reined in to a stand whatever `drive` asks. `rider.gd` sets it while somebody gets on or off.
var halt := false

var yaw := 0.0
var speed := 0.0
var spin := 0.0
var pitch := 0.0
var wind := 1.0
var blown := false
var flying := false
var lift := 0.0
## Reason for the most recent refusal in this step: "", "wall", "edge", "too_high", "no_landing".
var refuses := ""

static var _pillar_shape: CapsuleShape3D = null
static var _rider_shape: CapsuleShape3D = null
static var _probe_shape: CapsuleShape3D = null

var _long := 0.65
var _fore := CollisionShape3D.new()
var _hind := CollisionShape3D.new()
var _rider_cap := CollisionShape3D.new()
var _probe := PhysicsShapeQueryParameters3D.new()
var _ahead := 99.0
var _look := 0.0
var _round := 0.0
var _fence := 0.0
var _leaping := 0.0
var _balked := 0.0
var _backing := 0.0
var _free_side := 0.0
var _pushed := 0.0
var _good: Array[Transform3D] = []
var _good_in := 0.0
var _stuck := 0.0
var _under := 0.0
var _footing := 0.0
var _near := Near.new(NEAR, NEAR_MOVED)
var _way := PackedVector3Array()
var _leg := 0
var _pace := 0.0


func setup(what := "pony", looks := 1, ground_obj: Object = null, coat_ := "", assets_dir := Horse.DEFAULT_ASSETS) -> void:
	kind = what if KINDS.has(what) else "pony"
	seed = looks
	ground = ground_obj
	name = "%s_%d" % [kind, looks]
	collision_layer = body_layer
	collision_mask = wall_mask
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	body = Horse.create(kind, looks, coat_, assets_dir)
	body.auto_step = false
	body.floor_at = _hoof_floor
	body.ground_mask = ground_mask
	if on_hoof.is_valid(): body.on_hoof = on_hoof
	add_child(body)
	body.set_process(false)
	_long = clampf(float(body.size.length) * 0.5 - THICK - 0.04, 0.35, 0.8)
	if _pillar_shape == null:
		_pillar_shape = CapsuleShape3D.new()
		_pillar_shape.radius = THICK
		_pillar_shape.height = 1.0
	for row: Array in [[_fore, -_long], [_hind, _long]]:
		row[0].shape = _pillar_shape
		row[0].position = Vector3(0, HANGS + 0.5, row[1])
		add_child(row[0])
	if _rider_shape == null:
		_rider_shape = CapsuleShape3D.new()
		_rider_shape.radius = 0.24
		_rider_shape.height = 0.95
	_rider_cap.shape = _rider_shape
	_rider_cap.position = Vector3(0, 1.56, 0.05)
	_rider_cap.disabled = true
	add_child(_rider_cap)
	if _probe_shape == null:
		_probe_shape = CapsuleShape3D.new()
		_probe_shape.radius = THICK - 0.05
		_probe_shape.height = 0.9
	_probe.shape = _probe_shape
	_probe.collision_mask = wall_mask
	_probe.exclude = ignored()


# ----------------------------------------------------------- queries

func top() -> float:
	return max_speed if max_speed > 0.0 else float(KINDS[kind].gallop)


func breath() -> float:
	return stamina_seconds if stamina_seconds > 0.0 else float(KINDS[kind].wind)


func forward() -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3.FORWARD


func side() -> Vector3:
	return Basis(Vector3.UP, yaw).x


func half_length() -> float:
	return _long


## This body and what it was told to pass through: `add_collision_exception_with(player)`.
func ignored() -> Array[RID]:
	var out: Array[RID] = [get_rid()]
	for other in get_collision_exceptions(): out.append(other.get_rid())
	return out


func can_jump() -> bool:
	return not flying and cart == null and _fence > 0.0


func manned(on: bool) -> void:
	_rider_cap.disabled = not on


## Standing spot beside the horse on `side_sign` (-1 left, +1 right), settled on ground.
func beside(side_sign: float, far := 0.62) -> Vector3:
	var s := -1.0 if side_sign < 0.0 else 1.0
	var at := global_position + side() * s * (float(body.size.width) * 0.5 + far - 0.2) + forward() * -0.02
	var y := _floor(at, global_position.y)
	return Vector3(at.x, y, at.z) if is_finite(y) else at


## Places the mount cleanly on the ground at `at` facing `to` radians.
func put(at: Vector3, to: float) -> void:
	_way.clear()
	speed = 0.0
	spin = 0.0
	flying = false
	lift = 0.0
	yaw = to
	pitch = 0.0
	refuses = ""
	_leaping = 0.0
	_balked = 0.0
	_backing = 0.0
	_stuck = 0.0
	_good.clear()
	_good_in = 0.0
	_probe.exclude = ignored()
	var y := _floor(at, at.y)
	global_position = Vector3(at.x, y, at.z) if is_finite(y) else at
	_footing = global_position.y
	if not _fits(global_position, yaw):
		for i in 24:
			var off := Vector3(0.45 + 0.3 * int(i / 8), 0, 0).rotated(Vector3.UP, TAU * i / 8.0)
			for turn_off: float in [0.0, PI * 0.5, 0.8, -0.8]:
				var fy := _floor(global_position + off, global_position.y)
				var cand := Vector3(global_position.x + off.x, fy, global_position.z + off.z)
				if is_nan(fy) or not _fits(cand, yaw + turn_off): continue
				global_position = cand
				yaw += turn_off
				_dress(0.001)
				body.reset_feet()
				return
	_dress(0.001)
	body.reset_feet()


# ----------------------------------------------------------- ground & obstacles

func _hoof_floor(p: Vector3) -> float:
	return _floor(p, p.y)


## Ground height at `at`, or NAN where hooves cannot stand (void, cliff, deep water, sheer wall).
func _floor(at: Vector3, from_y: float) -> float:
	var best := NAN
	if floor_at.is_valid():
		var fy: float = floor_at.call(Vector3(at.x, from_y, at.z))
		if is_finite(fy): best = fy
	elif ground != null:
		if ground.has_method("floor_height_at"):
			var gy: float = ground.floor_height_at(Vector3(at.x, from_y, at.z))
			if is_finite(gy): best = gy
		elif ground.has_method("floor_at"):
			var gy: float = ground.floor_at(at.x, at.z)
			if is_finite(gy): best = gy
	if is_nan(best) and use_physics and is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space:
			var ray := PhysicsRayQueryParameters3D.create(
				Vector3(at.x, from_y + 1.15, at.z),
				Vector3(at.x, from_y - DROPS - 0.5, at.z),
				ground_mask)
			var hit := space.intersect_ray(ray)
			if not hit.is_empty() and hit.normal.y >= 0.45:
				best = hit.position.y
	if is_finite(best) and water_at.is_valid() and water_at.call(Vector3(at.x, best, at.z)):
		return NAN
	return best


func _blocks() -> Dictionary: return _near.of(ground, global_position)


## Distance and outward horizontal normal if circle (p, radius) penetrates box `b` at height `y`.
## Returns Vector4(penetration, nx, 0, nz), with x <= 0 when clear.
static func _box_hit(b: Dictionary, p: Vector3, y: float, radius: float, flying_: bool) -> Vector4:
	if b.has("low") and (y < float(b.low) or y > float(b.high)): return Vector4.ZERO
	var sz: Vector3 = b.size
	var top_y: float = float(b.at.y) + sz.y * 0.5
	var bot_y: float = float(b.at.y) - sz.y * 0.5
	if flying_ and y + 0.15 >= top_y: return Vector4.ZERO
	if top_y <= y + 0.25 or bot_y >= y + 1.75: return Vector4.ZERO
	var rot: float = float(b.get("rotation", 0.0))
	var q: Vector3 = (p - (b.at as Vector3)).rotated(Vector3.UP, -rot)
	var hx := sz.x * 0.5
	var hz := sz.z * 0.5
	var cx := clampf(q.x, -hx, hx)
	var cz := clampf(q.z, -hz, hz)
	var dx := q.x - cx
	var dz := q.z - cz
	var d2 := dx * dx + dz * dz
	if d2 >= radius * radius: return Vector4.ZERO
	var local_n: Vector3
	var pen: float
	if d2 > 1e-10:
		var d := sqrt(d2)
		pen = radius - d
		local_n = Vector3(dx / d, 0.0, dz / d)
	else:
		var ox := hx - absf(q.x)
		var oz := hz - absf(q.z)
		if ox <= oz:
			pen = ox + radius
			local_n = Vector3(1.0 if q.x >= 0.0 else -1.0, 0.0, 0.0)
		else:
			pen = oz + radius
			local_n = Vector3(0.0, 0.0, 1.0 if q.z >= 0.0 else -1.0)
	var wn := local_n.rotated(Vector3.UP, rot)
	return Vector4(pen, wn.x, 0.0, wn.z)


func _fits(at: Vector3, to: float) -> bool:
	var turn := Basis(Vector3.UP, to)
	var blocks := _blocks()
	if not blocks.is_empty():
		for z: float in [-_long, _long]:
			var p := at + turn * Vector3(0, 0, z)
			for id in blocks:
				if _box_hit(blocks[id], p, at.y, THICK, flying).x > 0.0:
					return false
	if use_physics and is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space:
			for z: float in [-_long, _long]:
				_probe.transform = Transform3D(Basis.IDENTITY, at + turn * Vector3(0, HANGS + 0.52, z))
				if not space.intersect_shape(_probe, 1).is_empty():
					return false
	return true


## Metres the shoulder pillar can advance from `from` along `dir` before hitting a wall.
func _clear_for(from: Vector3, dir: Vector3, far: float) -> float:
	var best := far
	var blocks := _blocks()
	if not blocks.is_empty():
		var step := 0.25
		var d := step
		while d <= best:
			var p := from + dir * d
			var hit := false
			for id in blocks:
				if _box_hit(blocks[id], p, from.y, THICK - 0.04, false).x > 0.0:
					hit = true
					break
			if hit:
				best = maxf(0.0, d - step)
				break
			d += step
	if use_physics and is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space:
			_probe.transform = Transform3D(Basis.IDENTITY, from + Vector3(0, HANGS + 0.52, 0))
			_probe.motion = dir * best
			var part := space.cast_motion(_probe)
			_probe.motion = Vector3.ZERO
			if part.size() > 0: best = minf(best, best * part[0])
	return best


func _roof(at: Vector3) -> bool:
	if ceiling_at.is_valid(): return bool(ceiling_at.call(at))
	if use_physics and is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space:
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.0, 0), at + Vector3(0, 3.3, 0), wall_mask)
			return not space.intersect_ray(ray).is_empty()
	return false


## Metres to the next wall, low roof, cliff drop or sheer rise ahead.
func _see_ahead(far: float) -> float:
	var dir := forward()
	var y := global_position.y
	var slope_dir := (dir + Vector3(0, tan(pitch), 0)).normalized()
	var best := _clear_for(global_position + dir * _long + Vector3(0, tan(pitch) * _long, 0), slope_dir, far)
	var roofed := best < 9.0 and _roof(global_position)
	var step := 0.55
	var at := _long + 0.35
	var was := y
	while at < minf(best, far) + _long:
		var on := _floor(global_position + dir * at, was)
		if is_nan(on) or on - was > RISES + step * 0.55 or was - on > DROPS:
			return minf(best, maxf(0.0, at - _long - 0.45))
		if best < 9.0 and _long + best - at < 3.4 and not roofed and _roof(Vector3(global_position.x + dir.x * at, on, global_position.z + dir.z * at)):
			return minf(best, maxf(0.0, at - _long - 0.6))
		was = on
		at += step
		step = minf(step * 1.35, 2.5)
	return best


## Gentle steer away from a narrow obstacle ahead toward the side with more room.
func _way_round(asked: float) -> float:
	if _ahead > minf(asked - 0.1, 2.2 + speed * 0.9): return 0.0
	var best := 0.0
	var most := _ahead + 0.7
	for off: float in [0.45, -0.45, 0.9, -0.9, 1.35, -1.35]:
		var dir := forward().rotated(Vector3.UP, off)
		var far := _clear_for(global_position + dir * (_long * 0.8), dir, 6.0)
		var on := _floor(global_position + dir * (_long + 1.2), global_position.y)
		if is_nan(on) or absf(on - global_position.y) > DROPS: far = 0.0
		if far > most + absf(off) * 0.5:
			most = far
			best = signf(off)
	return best


## Height of a jumpable fence ahead (0.35..LEAPS), or 0.
func _fence_ahead() -> float:
	if _ahead > 9.0: return 0.0
	var high := 0.0
	var blocks := _blocks()
	if not blocks.is_empty():
		for more: float in [0.12, 0.35, 0.6]:
			var over := global_position + forward() * (_long + THICK + _ahead + more)
			for id in blocks:
				var b: Dictionary = blocks[id]
				if _box_hit(b, over, global_position.y, THICK, false).x > 0.0:
					var h: float = float(b.at.y) + float(b.size.y) * 0.5 - global_position.y
					high = maxf(high, h)
	if use_physics and is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space:
			for more: float in [0.12, 0.3, 0.5]:
				var over := global_position + forward() * (_long + THICK + _ahead + more)
				var ray := PhysicsRayQueryParameters3D.create(over + Vector3(0, 2.6, 0), over + Vector3(0, 0.2, 0), wall_mask)
				var hit := space.intersect_ray(ray)
				if not hit.is_empty(): high = maxf(high, hit.position.y - global_position.y)
	return high if high > 0.35 and high <= LEAPS else 0.0


func _settle(dt: float) -> void:
	var y := global_position.y
	var a := _floor(global_position + forward() * _long, y)
	var b := _floor(global_position - forward() * _long, y)
	var to := y
	if is_nan(a) and is_nan(b): to = NAN
	elif is_nan(a): to = b
	elif is_nan(b): to = a
	else: to = (a + b) * 0.5
	_under = to
	if flying:
		lift -= FALLS * dt
		y += lift * dt
		if is_finite(to) and y <= to and lift < 0.0: _land(to)
		else: global_position.y = y
		pitch = lerpf(pitch, clampf(lift * 0.07, -0.35, 0.35), 1.0 - exp(-8.0 * dt))
		if y < _footing - ABYSS: reset()
		return
	if is_nan(to) or to < y - DROPS:
		flying = true
		lift = 0.0
		return
	_footing = to
	global_position.y = lerpf(y, to, 1.0 - exp(-16.0 * dt))
	var slope := 0.0 if is_nan(a) or is_nan(b) else atan2(a - b, 2.0 * _long)
	pitch = lerpf(pitch, clampf(slope, -0.6, 0.6), 1.0 - exp(-9.0 * dt))


func _land(y: float) -> void:
	flying = false
	_footing = y
	global_position.y = y
	var hard := -lift
	lift = 0.0
	if on_hoof.is_valid(): on_hoof.call(-1, global_position, clampf(hard / 10.0, 0.3, 1.0))
	landed.emit(global_position, hard)


func _turn(by: float) -> void:
	if by == 0.0: return
	var to := wrapf(yaw + by, -PI, PI)
	if _fits(global_position, to):
		yaw = to
		return
	var turn := Basis(Vector3.UP, to)
	for off: Vector3 in [Vector3(0.12, 0, 0), Vector3(-0.12, 0, 0), Vector3(0, 0, 0.14), Vector3(0, 0, -0.14), Vector3(0.12, 0, 0.12), Vector3(-0.12, 0, 0.12)]:
		var cand := global_position + turn * off
		if _fits(cand, to) and _ground_safe(cand, to):
			global_position = cand
			yaw = to
			return
	spin = 0.0


## True when the ground under the moving end is solid and within step/drop limits.
func _ground_safe(at: Vector3, heading: float) -> bool:
	if flying: return true
	var dir := Basis(Vector3.UP, heading) * Vector3.FORWARD
	var y := at.y
	var lead := at + dir * (_long if speed >= 0.0 else -_long)
	var fy := _floor(lead, y)
	if is_nan(fy) or fy < y - DROPS or fy > y + RISES + 0.15: return false
	var mid := _floor(at, y)
	if is_nan(mid) or mid < y - DROPS or mid > y + RISES + 0.15: return false
	return true


func _go(dt: float) -> void:
	var total := absf(speed * dt)
	if total < 1e-5: return
	var steps := maxi(1, int(ceilf(total / SUBSTEP)))
	var sub_dt := dt / float(steps)
	var blocks := _blocks()
	for _s in steps:
		var motion := forward() * speed * sub_dt
		if motion.length() < 1e-5: break
		if not flying:
			var next := global_position + motion
			if not _ground_safe(next, yaw):
				speed = 0.0
				_refuse("edge")
				break
		if not blocks.is_empty():
			motion = _move_blocks(motion, blocks, sub_dt)
		if use_physics and is_inside_tree() and motion.length() >= 1e-5:
			_move_physics(motion, sub_dt)
		elif motion.length() >= 1e-5:
			global_position += motion


func _move_blocks(motion: Vector3, blocks: Dictionary, dt: float) -> Vector3:
	var rem := motion
	var turn := Basis(Vector3.UP, yaw)
	for _iter in 3:
		var cand := global_position + rem
		var worst := Vector4.ZERO
		for z: float in [-_long, _long]:
			var p := cand + turn * Vector3(0, 0, z)
			for id in blocks:
				var h := _box_hit(blocks[id], p, cand.y, THICK, flying)
				if h.x > worst.x: worst = h
		if worst.x <= 0.0:
			return rem
		var n := Vector3(worst.y, 0.0, worst.w)
		if n.length() < 0.2: return Vector3.ZERO
		n = n.normalized()
		# Keep outside the obstacle and preserve any outward depenetration while sliding along the face.
		var pushed := cand + n * (worst.x + 1e-4)
		var delta := pushed - global_position
		delta.y = 0.0
		if not _ground_safe(global_position + delta, yaw):
			speed = 0.0
			_refuse("edge")
			return Vector3.ZERO
		var head := absf(forward().dot(n))
		if signf(speed) > 0.0 and head < 0.9:
			var along := forward().slide(n)
			if along.length() > 0.1:
				_turn(clampf(wrapf(atan2(-along.x, -along.z) - yaw, -PI, PI), -1.6 * dt, 1.6 * dt))
		speed = move_toward(speed, 0.0, absf(speed) * head * minf(1.0, dt * 14.0))
		if head > 0.75:
			_refuse("wall")
			speed = clampf(speed, -0.4, 0.4)
		rem = delta
	return rem if _fits(global_position + rem, yaw) else Vector3.ZERO


func _move_physics(motion: Vector3, dt: float) -> void:
	for _i in 3:
		if motion.length() < 1e-4: break
		var before := global_position
		var hit := move_and_collide(motion)
		if not flying and not _ground_safe(global_position, yaw):
			global_position = before
			speed = 0.0
			_refuse("edge")
			break
		if hit == null: break
		var n := hit.get_normal()
		n.y = 0.0
		if n.length() < 0.2: break
		n = n.normalized()
		var head := absf(forward().dot(n))
		if signf(speed) > 0.0 and head < 0.9:
			var along := forward().slide(n)
			if along.length() > 0.1:
				_turn(clampf(wrapf(atan2(-along.x, -along.z) - yaw, -PI, PI), -1.6 * dt, 1.6 * dt))
		speed = move_toward(speed, 0.0, absf(speed) * head * minf(1.0, dt * 14.0))
		if head > 0.75:
			_refuse("wall")
			speed = clampf(speed, -0.4, 0.4)
		motion = hit.get_remainder().slide(n)
		motion.y = 0.0


func _refuse(why: String) -> void:
	if refuses == "": refuses = why
	refused.emit(why)
	if on_refuse.is_valid(): on_refuse.call(why)


# ----------------------------------------------------------- riding & autonomous

## One frame of numeric control.
## `go`: -1 brake/back up, +1 forward (0..0.5 walk, >0.5 trot -> canter).
## `turn`: +1 left, -1 right.
## `spur`: 0..1 gallop effort (capped to canter when `tires` and `blown`).
func drive(dt: float, go: float, turn: float, spur := 0.0, walk_only := false) -> void:
	if dt <= 0.0: return
	go = clampf(go, -1.0, 1.0)
	turn = clampf(turn, -1.0, 1.0)
	spur = clampf(spur, 0.0, 1.0)
	refuses = ""
	if halt:
		go = -1.0 if speed > 0.25 else 0.0
		turn = 0.0
		spur = 0.0
		_backing = 0.0
	_look -= dt
	if _look <= 0.0:
		_look = 0.1
		_probe.exclude = ignored()
		var asked := 3.0 if speed < 2.0 else clampf(speed * speed / 8.0 + 3.0, 14.0, 26.0)
		_ahead = _see_ahead(asked) if speed > -0.1 else 99.0
		_fence = _fence_ahead() if _ahead < asked and not flying and cart == null else 0.0
		_round = _way_round(asked) if go > 0.1 and not flying and _fence == 0.0 else 0.0
	if _leaping > 0.0:
		_leaping -= dt
		if go < 0.0: _leaping = 0.0
		else:
			_ahead = _see_ahead(10.0)
			_fence = _fence_ahead()
			_try_leap()
			go = 1.0
			turn = 0.0
	# Held on against a wall: step back and turn toward open room.
	_balked = _balked + dt if go > 0.1 and absf(speed) < 0.3 and _ahead < 0.9 and _fence == 0.0 else 0.0
	if _balked > 0.9:
		_balked = 0.0
		_backing = 1.1
		_free_side = 1.0 if _clear_for(global_position, forward().rotated(Vector3.UP, 1.3), 5.0) >= _clear_for(global_position, forward().rotated(Vector3.UP, -1.3), 5.0) else -1.0
	if _backing > 0.0:
		_backing -= dt
		if go > 0.1:
			go = -1.0
			turn = _free_side
		else: _backing = 0.0
	_pushed = _pushed + dt if go > 0.1 else 0.0
	var cap := top() * clampf(1.0 - maxf(0.0, pitch) * 0.75, 0.55, 1.0)
	var want := 0.0
	var rate := 2.4
	if go > 0.1:
		want = WALK if walk_only or go < 0.5 else (CANTER if _pushed > 1.6 and _ahead > 11.0 else TROT)
		if spur > 0.05 and not walk_only:
			var gallop_cap := CANTER if tires and (blown or wind <= 0.0) else cap
			want = maxf(want, lerpf(CANTER, gallop_cap, spur))
		want = minf(want, cap)
		if cart != null and cart.has_method("top"): want = minf(want, float(cart.top()))
		rate = 3.6 if speed < TROT else 3.0
		# Look ahead and slow before walls or cliffs.
		var room := maxf(0.0, _ahead - 0.25)
		if want * want > 11.0 * room:
			want = minf(want, sqrt(11.0 * room))
			if _fence > 0.0 and room > 1.3 or _leaping > 0.0: want = maxf(want, minf(speed, CANTER))
			elif room < 0.4:
				want = 0.0
				_refuse("wall" if _clear_for(global_position + forward() * _long, forward(), 1.5) < 0.8 else "edge")
		if want < speed: rate = 9.0 if _ahead < 9.0 else 3.0
	elif go < -0.1:
		want = 0.0 if speed > 0.25 else -BACKS * (0.6 if cart != null else 1.0)
		rate = 8.0 if speed > 0.25 else 2.0
	elif speed < 0.0: rate = 5.0
	if flying: rate = 0.0
	speed = move_toward(speed, want, rate * dt)
	if speed < -0.1 and not _behind_free(): speed = 0.0
	var most := _turns()
	if cart != null: most *= 0.55 if absf(speed) > 0.3 else 0.25
	if go > 0.1 and _round != 0.0 and turn * _round >= 0.0: turn = clampf(turn + _round * 0.75, -1.0, 1.0)
	spin = move_toward(spin, turn * most, dt * 9.0) if not flying else 0.0
	_turn(spin * dt)
	if cart != null and cart.has_method("allows") and not cart.allows(self, dt):
		speed = move_toward(speed, 0.0, 14.0 * dt)
		_refuse("wall")
	else:
		_go(dt)
	_settle(dt)
	_tires(dt)
	_remember(dt, go)
	velocity = forward() * speed
	_dress(dt)
	if cart != null and cart.has_method("follow"): cart.follow(self, dt)


## Autonomous step when not ridden (settles, recovers wind, follows a waypoint path if sent).
func step(dt: float) -> void:
	if dt <= 0.0: return
	if _leg < _way.size():
		_follow(dt)
		return
	speed = move_toward(speed, 0.0, dt * 6.0)
	spin = 0.0
	_settle(dt)
	_tires(dt)
	velocity = forward() * speed
	_dress(dt)
	if cart != null and cart.has_method("follow"): cart.follow(self, dt)


func send(way: PackedVector3Array, pace: float) -> void:
	_way = way
	_leg = 1 if way.size() > 1 else 0
	_pace = pace


func arrived() -> bool:
	return _leg >= _way.size()


func _follow(dt: float) -> void:
	while _leg < _way.size() and Vector2(_way[_leg].x - global_position.x, _way[_leg].z - global_position.z).length() < 1.1 + speed * 0.22:
		_leg += 1
	if _leg >= _way.size():
		drive(dt, 0.0, 0.0)
		return
	var goal: Vector3 = _way[_leg]
	var to := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	var turn_err := wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI)
	var left := to.length()
	for i in range(_leg + 1, _way.size()): left += _way[i].distance_to(_way[i - 1])
	var want_v := minf(_pace, sqrt(maxf(0.0, left - 0.3) * 6.0))
	if absf(turn_err) > 0.8: want_v = minf(want_v, 2.0)
	var go_in := clampf(want_v / TROT, 0.0, 1.0)
	var spur_in := clampf((want_v - CANTER) / maxf(top() - CANTER, 0.1), 0.0, 1.0) if want_v > CANTER else 0.0
	drive(dt, go_in, clampf(turn_err * 2.5, -1.0, 1.0), spur_in, want_v <= WALK + 0.2)


func _turns() -> float:
	var v := absf(speed)
	for i in range(1, TURNS.size()):
		if v <= TURNS[i][0]: return lerpf(TURNS[i - 1][1], TURNS[i][1], inverse_lerp(TURNS[i - 1][0], TURNS[i][0], v))
	return TURNS[-1][1]


func _behind_free() -> bool:
	var back := global_position - forward() * (_long + 0.6)
	var y := _floor(back, global_position.y)
	if is_nan(y) or absf(y - global_position.y) > DROPS: return false
	return _fits(global_position - forward() * 0.25, yaw)


func _tires(dt: float) -> void:
	if not tires:
		wind = 1.0
		blown = false
		return
	if speed > CANTER + 0.6: wind = maxf(0.0, wind - dt / breath())
	elif speed < CANTER - 1.0: wind = minf(1.0, wind + dt / (26.0 if speed > 2.5 else 14.0))
	if wind <= 0.0 and not blown:
		blown = true
		exhausted.emit()
	elif wind > 0.35:
		blown = false


## Jump over a fence ahead, or rear when standing in open ground. Returns true if jump queued/started.
func jump() -> bool:
	if flying or cart != null: return false
	_ahead = _see_ahead(10.0)
	_fence = _fence_ahead()
	if _fence == 0.0 and speed < 2.8:
		body.act("rear")
		return false
	if _fence == 0.0 and _ahead < 2.0:
		body.act("shy")
		_refuse("too_high")
		return false
	_leaping = 2.5
	_try_leap()
	return flying or _leaping > 0.0


func _try_leap() -> void:
	var up := sqrt(2.0 * FALLS * maxf(0.85, _fence + 0.25))
	var go_on := maxf(speed, 5.0)
	var long := go_on * 2.0 * up / FALLS
	if _fence > 0.0 and _ahead > maxf(0.9, long * 0.32): return
	_leaping = 0.0
	var dir := forward()
	var room := false
	for part: float in [1.0, 0.8, 1.2]:
		var cand_xz := global_position + dir * long * part
		var to := _floor(cand_xz, global_position.y + 0.8)
		if is_finite(to) and absf(to - global_position.y) <= DROPS + 0.5 and _fits(Vector3(cand_xz.x, to, cand_xz.z), yaw):
			go_on *= part
			room = true
			break
	if not room:
		body.act("shy")
		_refuse("no_landing")
		return
	speed = go_on
	lift = up
	flying = true


func _remember(dt: float, go: float) -> void:
	_good_in -= dt
	if _good_in <= 0.0 and not flying:
		_good_in = 0.5
		if _fits(global_position, yaw) and is_finite(_under):
			_good.append(Transform3D(Basis(Vector3.UP, yaw), global_position))
			if _good.size() > 12: _good.pop_front()
	_stuck = _stuck + dt if not _fits(global_position, yaw) and (absf(go) > 0.2 or absf(speed) < 0.25) else 0.0
	if _stuck > 1.0: reset()


## Recovers out of any wedged spot to the last known clear position (or nearest_safe).
func reset() -> void:
	_stuck = 0.0
	speed = 0.0
	spin = 0.0
	flying = false
	lift = 0.0
	while not _good.is_empty():
		var t: Transform3D = _good.pop_back()
		if t.origin.distance_to(global_position) < 0.7 and not _good.is_empty(): continue
		var to_yaw := t.basis.get_euler().y
		if _fits(t.origin, to_yaw):
			yaw = to_yaw
			global_position = t.origin
			_footing = t.origin.y
			_dress(0.001)
			body.reset_feet()
			return
	if nearest_safe.is_valid():
		var safe: Vector3 = nearest_safe.call(global_position)
		put(safe, yaw)


func _dress(dt: float) -> void:
	global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	# The horse body stays upright and tilts its own trunk from its hooves on the slope.
	body.rotation.x = -pitch
	body.move(forward() * speed, spin)
	body.step(dt)

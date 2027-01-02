extends "../people/boarding.gd"
## Saddle, stirrup and rein contacts for people/controller.gd (`person.seat`), plus
## smooth mounting and dismounting from either side that can be reversed halfway
## without a jump.
##
## Static pose helpers (pure world-space dictionaries, usable directly):
##   person.seat = func() -> Dictionary: return Rider.sit(horse, {"speed": speed})
##   Rider.climb(horse, side, k)       side -1 left, +1 right; k 0 on foot .. 1 seated
##   Rider.bench(at, k, side, ground)  on a cart bench
##
## Stateful helper (owns the mount/dismount clock and safe ground placement):
##   var rider := Rider.new(mount, person)
##   rider.mount(-1.0)    # from left (-1) or right (+1)
##   rider.step(dt)       # call right after mount.drive(dt, ...)
##   rider.dismount()     # always succeeds; reversing mid-mount never jumps

const UP := 1.25
const DOWN := 0.95
## The horse stands before anybody gets off, or after this many seconds at the latest.
const STANDS := 0.5
const WAITS := 6.0
## Nobody gets on a horse that runs past.
const RUNS := 1.5
## Offset from stirrup tread to ankle bone, and from fist centre back to wrist bone.
const ANKLE := Vector3(0, 0.105, 0.075)
const FIST := 0.085

## Getting on from the near side (`side` -1 left, +1 right).
## [k, hip, turn toward horse, lean, near foot, far foot, near hand, far hand].
## "S" stirrup ankle, "R" rein wrist, "C" saddle hip, "g<y>" height above ground.
const KEYS := [
	[0.00, [0.62, "g0.94", 0.06], 0.95, 0.05, [0.56, "g0.1", -0.12], [0.72, "g0.1", 0.18], [0.46, "g0.82", -0.10], [0.52, "g0.82", 0.22]],
	[0.20, [0.56, "g0.88", 0.08], 1.05, 0.28, "S", [0.68, "g0.1", 0.24], [0.06, 0.15, -0.34], [0.08, 0.12, 0.20]],
	[0.44, [0.40, -0.10, 0.04], 0.95, 0.62, "S", [0.62, -0.72, 0.42], [0.04, 0.15, -0.34], [0.06, 0.12, 0.18]],
	[0.66, [0.21, 0.24, -0.02], 0.42, 0.72, "S", [0.10, 0.16, 0.66], [0.04, 0.15, -0.34], [0.02, 0.12, 0.06]],
	[0.82, [0.05, 0.19, -0.02], 0.10, 0.50, "S", [-0.34, 0.02, 0.38], [0.04, 0.16, -0.36], [-0.04, 0.15, -0.30]],
	[1.00, "C", 0.0, 0.12, "S", "S", "R", "R"]]

var mount_node: Node3D
## Optional per-frame sit options: {"aim": Vector3, "low": float, "kick": float, "wring": float}.
var options := {}

var _probe: PhysicsShapeQueryParameters3D


func _init(of_mount: Node3D = null, of_person: Node3D = null) -> void:
	mount_node = of_mount
	person = of_person
	up_time = UP
	down_time = DOWN
	run_speed = RUNS
	stand_speed = STANDS
	wait_time = WAITS


func _has_vehicle() -> bool:
	return is_instance_valid(mount_node) and is_instance_valid(mount_node.get("body"))


func _vehicle_speed() -> float:
	var v: Variant = mount_node.get("speed") if is_instance_valid(mount_node) else null
	return float(v) if v != null else 0.0


func _vehicle_stands() -> bool:
	return absf(_vehicle_speed()) < stand_speed and mount_node.get("flying") != true


func _vehicle_pose() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _mount_yaw()), mount_node.global_position)


func _hold(on: bool) -> void:
	if is_instance_valid(mount_node) and "halt" in mount_node: mount_node.halt = on


func _on_mount_start() -> void:
	if mount_node.get("cart") == null and is_instance_valid(mount_node.get("body")):
		mount_node.body.act("mount_dip")


func _on_mounted() -> void:
	if is_instance_valid(mount_node) and mount_node.has_method("manned"):
		mount_node.manned(true)


func _on_swing_off() -> void:
	if is_instance_valid(mount_node) and mount_node.has_method("manned"):
		mount_node.manned(false)


func _on_dismounted() -> void:
	if is_instance_valid(mount_node) and mount_node.has_method("manned"):
		mount_node.manned(false)


## Callable bound to `person.seat`. Returns the world-space contact dictionary for this frame.
func pose() -> Dictionary:
	if state == IDLE or not _has_vehicle():
		return {}
	var cart: Node3D = mount_node.get("cart")
	if is_instance_valid(cart):
		return bench(cart.bench(), progress, side, cart.global_position.y)
	var horse: Node3D = mount_node.body
	if progress >= 1.0:
		var o := options.duplicate()
		o["speed"] = float(mount_node.get("speed"))
		o["turn"] = float(mount_node.get("spin"))
		if bool(mount_node.get("flying")): o["low"] = maxf(float(o.get("low", 0.0)), 0.6)
		return sit(horse, o)
	return climb(horse, side, progress)


func _mount_yaw() -> float:
	if not is_instance_valid(mount_node): return 0.0
	var cart: Node3D = mount_node.get("cart")
	if is_instance_valid(cart): return float(cart.yaw)
	return float(mount_node.yaw)


func _stand_yaw_for(side_sign: float) -> float:
	return _mount_yaw() + 0.95 * side_sign


func _stand_spot(side_sign: float) -> Vector3:
	var cart: Node3D = mount_node.get("cart")
	if is_instance_valid(cart):
		var b: Transform3D = cart.bench()
		var p := b.origin + Basis(Vector3.UP, float(cart.yaw)) * Vector3(1.12 * side_sign, 0.0, -0.1)
		var y: float = mount_node._floor(p, cart.global_position.y) if mount_node.has_method("_floor") else cart.global_position.y
		return Vector3(p.x, y if is_finite(y) else cart.global_position.y, p.z)
	var horse: Node3D = mount_node.body
	var seat: Vector3 = horse.saddle().origin
	var yaw := _mount_yaw()
	var at := Vector3(seat.x, mount_node.global_position.y, seat.z) + Basis(Vector3.UP, yaw) * Vector3(0.62 * side_sign, 0.0, 0.06)
	if mount_node.has_method("_floor"):
		var y: float = mount_node._floor(at, mount_node.global_position.y)
		if is_finite(y): at.y = y
	return at


func _spot_ok(at: Vector3) -> bool:
	if not is_instance_valid(mount_node): return true
	if absf(at.y - mount_node.global_position.y) > 0.9: return false
	if mount_node.has_method("_floor"):
		var y: float = mount_node._floor(at, mount_node.global_position.y)
		if is_nan(y) or absf(y - mount_node.global_position.y) > 0.9: return false
	if mount_node.has_method("_blocks"):
		var blocks: Dictionary = mount_node._blocks()
		for id in blocks:
			if mount_node._box_hit(blocks[id], at, at.y, 0.28, false).x > 0.0: return false
	if not _physics_clear(at): return false
	return super._spot_ok(at)


## Room for somebody standing at `at` between the walls of the physics world.
func _physics_clear(at: Vector3) -> bool:
	if mount_node.get("use_physics") != true or not mount_node.is_inside_tree(): return true
	var space := mount_node.get_world_3d().direct_space_state
	if space == null: return true
	if _probe == null:
		var body := CapsuleShape3D.new()
		body.radius = 0.25
		body.height = 1.3
		_probe = PhysicsShapeQueryParameters3D.new()
		_probe.shape = body
	_probe.collision_mask = mount_node.wall_mask
	if mount_node.has_method("ignored"): _probe.exclude = mount_node.ignored()
	_probe.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 1.1, 0))
	return space.intersect_shape(_probe, 1).is_empty()


func _pick_dismount_spot(want_side: float) -> Array:
	for s: float in [want_side, -want_side]:
		var at := _stand_spot(s)
		if _spot_ok(at): return [at, s]
	# Both sides blocked: try behind the horse, then in front, then the horse's own spot.
	var fwd: Vector3 = mount_node.forward() if mount_node.has_method("forward") else -mount_node.global_basis.z
	var half: float = float(mount_node.body.size.length) * 0.5 + 0.65
	for sign_fb: float in [-1.0, 1.0]:
		var cand := mount_node.global_position + fwd * sign_fb * half
		if mount_node.has_method("_floor"):
			var y: float = mount_node._floor(cand, mount_node.global_position.y)
			if is_finite(y): cand.y = y
		if _spot_ok(cand): return [cand, want_side]
	return [mount_node.global_position, want_side]


func _ground_y(at: Vector3, fallback: float) -> float:
	if is_instance_valid(mount_node) and mount_node.has_method("_floor"):
		var y: float = mount_node._floor(at, fallback)
		if is_finite(y): return y
	return super._ground_y(at, fallback)


# ----------------------------------------------------------- pure pose solvers

## Seated pose in the saddle across all gaits and slopes.
## `o` keys: speed, turn, low (0..1 crouch), aim (Vector3 world dir), kick (-1..1), wring, upper.
static func sit(h: Node3D, o := {}) -> Dictionary:
	var seat: Transform3D = h.saddle()
	var b := seat.basis.orthonormalized()
	var euler := b.get_euler(EULER_ORDER_YXZ)
	var yaw := euler.y
	var flat := Basis(Vector3.UP, yaw)
	var speed: float = o.get("speed", 0.0)
	var fast := smoothstep(7.5, 12.0, speed)
	var low: float = maxf(float(o.get("low", 0.0)), fast * 0.75)
	var hip := seat.origin + flat * Vector3(0, 0.055 * fast, 0.045 - 0.09 * fast)
	var slope_pitch := asin(clampf(-b.z.y, -0.6, 0.6))
	var lean := maxf(0.05, 0.05 + 0.12 * smoothstep(2.0, 6.0, speed) + 0.60 * low + maxf(0.0, slope_pitch) * 0.7 + minf(0.0, slope_pitch) * 0.35)
	var bank := clampf(euler.z * 0.65, -0.25, 0.25)
	var out := {
		"hip": hip,
		"ahead": yaw,
		"slope": Basis(Vector3.BACK, bank),
		"turn": 0.0,
		"lean": lean,
		"twist": 0.0,
		"nod": -0.05 - 0.10 * low,
		"tilt": 0.0,
		"w": 1.0,
		"wring": float(o.get("wring", 0.0)),
		"upper": String(o.get("upper", "")),
		"L": _wrist(h, -1.0, flat),
		"R": _wrist(h, 1.0, flat),
		"le": Vector3(0.55, -1, -0.55),
		"re": Vector3(-0.55, -1, -0.55),
		"lf": h.stirrup(-1) + flat * ANKLE,
		"rf": h.stirrup(1) + flat * ANKLE,
		"lk": Vector3(0.62, 0.2, 1),
		"rk": Vector3(-0.62, 0.2, 1),
		"fist": 0.85,
	}
	if o.has("aim"):
		var way: Vector3 = o.aim
		var near := wrapf(atan2(-way.x, -way.z) - yaw, -PI, PI)
		out.twist = clampf(near * 0.62, -1.15, 1.15)
		var shoulder := hip + Vector3(0, 0.50, 0) + Basis(Vector3.UP, yaw + out.twist) * Vector3(0.17, 0, -0.06)
		out.R = shoulder + way.normalized() * 0.47 + Vector3(0, 0.02, 0)
		out.re = Vector3(-0.8, -1, 0)
		out.lean = minf(out.lean, 0.18)
	if absf(float(o.get("kick", 0.0))) > 0.01:
		var k: float = float(o.kick)
		out["lf" if k < 0.0 else "rf"] = hip + flat * Vector3((0.32 + 0.62 * absf(k)) * signf(k), -0.55 + 0.42 * absf(k), -0.12)
		out.tilt = -0.15 * k
	return out


static func _wrist(h: Node3D, side_sign: float, flat: Basis) -> Vector3:
	return h.rein(side_sign) + flat * Vector3(0.012 * side_sign, 0.03, FIST)


## Part of the way up or down: `k` 0 on the ground beside the horse to 1 in the saddle,
## from `way` (-1 left, +1 right). `w` eases cleanly from 0 to 1.
static func climb(h: Node3D, way: float, k: float) -> Dictionary:
	k = clampf(k, 0.0, 1.0)
	var i := 0
	while i < KEYS.size() - 2 and float(KEYS[i + 1][0]) < k: i += 1
	var a: Array = KEYS[i]
	var z: Array = KEYS[i + 1]
	var u := smoothstep(0.0, 1.0, (k - float(a[0])) / (float(z[0]) - float(a[0])))
	var end := sit(h)
	var at := func(key: Array, j: int, side_sign: float) -> Vector3: return _point(h, key[j], way, side_sign, end)
	var near := -1.0 if way < 0.0 else 1.0
	var out := end.duplicate()
	out.hip = (at.call(a, 1, near) as Vector3).lerp(at.call(z, 1, near), u)
	out.slope = Basis.IDENTITY
	out.turn = lerpf(float(a[2]), float(z[2]), u) * near
	out.lean = lerpf(float(a[3]), float(z[3]), u)
	out.nod = -0.12
	out.w = smoothstep(0.0, BLEND, k)
	var one := "L" if near < 0.0 else "R"
	var two := "R" if near < 0.0 else "L"
	out[one.to_lower() + "f"] = (at.call(a, 4, near) as Vector3).lerp(at.call(z, 4, near), u)
	out[two.to_lower() + "f"] = (at.call(a, 5, -near) as Vector3).lerp(at.call(z, 5, -near), u)
	out[one] = (at.call(a, 6, near) as Vector3).lerp(at.call(z, 6, near), u)
	out[two] = (at.call(a, 7, -near) as Vector3).lerp(at.call(z, 7, -near), u)
	out.fist = 0.75
	if k < 0.75: out[two.to_lower() + "k"] = Vector3(0.3 * near, 0.0, 1)
	return out


static func _point(h: Node3D, what: Variant, way: float, side_sign: float, end: Dictionary) -> Vector3:
	var limb := "L" if side_sign < 0.0 else "R"
	if what is String: return end.hip if what == "C" else (end[limb.to_lower() + "f"] if what == "S" else end[limb])
	var here: Transform3D = h.global_transform
	var flat := Basis(Vector3.UP, end.ahead)
	var seat: Vector3 = h.saddle().origin
	var at: Vector3 = Vector3(seat.x, 0, seat.z) + flat * Vector3(float(what[0]) * way, 0, float(what[2]))
	if what[1] is String: at.y = here.origin.y + float((what[1] as String).substr(1))
	else: at.y = seat.y + float(what[1])
	return at


## Seated on a cart bench (`at`: driver pelvis transform facing -Z), climbing over the wheel as `k` goes 0 -> 1.
static func bench(at: Transform3D, k := 1.0, way := -1.0, ground_y := 0.0) -> Dictionary:
	var b := at.basis.orthonormalized()
	var yaw := b.get_euler(EULER_ORDER_YXZ).y
	var flat := Basis(Vector3.UP, yaw)
	var o := at.origin
	var out := {
		"hip": o, "ahead": yaw, "slope": Basis.IDENTITY, "turn": 0.0, "lean": 0.16, "twist": 0.0, "nod": 0.0, "w": 1.0,
		"L": o + flat * Vector3(-0.11, 0.24, -0.36), "R": o + flat * Vector3(0.11, 0.24, -0.36),
		"le": Vector3(0.6, -1, -0.4), "re": Vector3(-0.6, -1, -0.4),
		"lf": o + flat * Vector3(-0.15, -0.36, -0.50), "rf": o + flat * Vector3(0.15, -0.36, -0.52),
		"lk": Vector3(0.25, 0.6, 1), "rk": Vector3(-0.25, 0.6, 1), "fist": 0.85,
	}
	if k >= 1.0: return out
	k = clampf(k, 0.0, 1.0)
	var foot := Vector3(o.x, ground_y, o.z) + flat * Vector3(1.12 * way, 0, -0.1)
	var u := smoothstep(0.0, 1.0, k)
	var hip := foot + Vector3(0, 0.94, 0)
	out.hip = hip.lerp(o, u) + Vector3(0, 0.26 * sin(PI * u), 0)
	out.turn = 1.1 * way * (1.0 - u)
	out.lean = 0.16 + 0.5 * sin(PI * u)
	out.w = smoothstep(0.0, BLEND, k)
	var near := "lf" if way < 0.0 else "rf"
	var far := "rf" if way < 0.0 else "lf"
	var sn := smoothstep(0.05, 0.5, k)
	var sf := smoothstep(0.45, 0.95, k)
	out[near] = (foot + flat * Vector3(0.0, 0.1, -0.12)).lerp(out[near], sn) + Vector3(0, 0.2 * sin(PI * sn), 0)
	out[far] = (foot + flat * Vector3(0.05 * way, 0.1, 0.12)).lerp(out[far], sf) + Vector3(0, 0.35 * sin(PI * sf), 0)
	return out

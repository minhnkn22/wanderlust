extends Node3D
## Live leather reins from the horse's bit rings to the rider's hands (or draped
## to the neck rein points when unmounted), and long driving reins when hitched
## to a `cart.gd` (or `long_reins = true`): from the bit through the harness
## terret rings on the collar/pad/yoke to the driver's palms, including a team
## of two, put away when nobody drives.
##
## Call `update()` right after stepping the horse, cart and rider/driver so both
## ends match the final bones.

const SEGMENTS := 10
const FRONT_SEGMENTS := 8
const BACK_SEGMENTS := 14
const BIGHT_SEGMENTS := 6
const WIDTH := 0.015
## How far off the line of the model the rein lies at most, for a horse of one metre: that line touches
## the neck where it bends.
const CLEAR := 0.020
const TERRET_RADIUS := 0.028
## Radius of the neck around its three bones, as a share of the withers: [horses, ox].
const NECK := [0.145, 0.21]
const NECK_TAPER: Array[float] = [1.15, 0.985, 0.82]

var horse: Node3D
## Optional team of two horses `[near_left, off_right]` for pair driving.
## Auto-populated from `cart.mounts` when `cart` has two hitched mounts.
var horses: Array[Node3D] = []
## Optional `cart.gd` node: enables long driving reins, front-board clearance and pair detection.
var cart: Node3D = null
## Set true to draw long driving reins even without a `cart.gd` node.
var long_reins := false
## Draw small harness terret rings at each horse's `terret(side)` in long-reins mode.
var show_terrets := true
## Optional people/controller.gd (reads palm("left") and palm("right")).
var person: Node3D
## Optional func(side: float) -> Vector3 overriding where the rein ends at the hand (-1 left, +1 right).
var hand_at := Callable()
## Slack factor (1.08 means 8% extra length before pulling taut).
var slack := 1.08
## Slack factor for the long span from terret to driver's palms.
var long_slack := 1.05
var colour := Color(0.11, 0.06, 0.032)
var terret_colour := Color(0.58, 0.44, 0.18)
## Farther from the camera than this, or out of its view, nothing is worked out or drawn. 0 draws at any distance.
## Turn `cull_offscreen` off where a second camera or a mirror looks on.
var cull_distance := 50.0
var cull_offscreen := true


## One animal as the reins meet it, in its own space: where nothing may go through it.
class Body:
	var node: Node3D
	var inv: Transform3D
	var right: Vector3
	var withers: float
	var half_w: float
	var bits: Array
	var rings: Array
	var lines: Array
	var neck: PackedVector3Array
	var neck_r: float
	## The back from withers to rump: x and z in its own space, y in the world, and half its width there.
	var x := PackedFloat32Array()
	var y := PackedFloat32Array()
	var z := PackedFloat32Array()
	var hw: PackedFloat32Array


var _mesh := ArrayMesh.new()
var _view := MeshInstance3D.new()
var _mat := StandardMaterial3D.new()
var _terret_mesh := ImmediateMesh.new()
var _terret_view := MeshInstance3D.new()
var _terret_mat := StandardMaterial3D.new()
var _hides: Array[Node3D] = []
var _lines := { -1: PackedVector3Array(), 1: PackedVector3Array() }
var _team_lines: Array[PackedVector3Array] = []
var _ends := { -1: [Vector3.ZERO, Vector3.ZERO], 1: [Vector3.ZERO, Vector3.ZERO] }
var _terrets: Array[Vector3] = []
var _at := PackedVector3Array()
var _normals := PackedVector3Array()


func _init(of_horse: Node3D = null, of_person: Node3D = null, of_cart: Node3D = null) -> void:
	horse = of_horse
	person = of_person
	cart = of_cart
	top_level = true
	_mat.albedo_color = colour
	_mat.roughness = 0.62
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_view.mesh = _mesh
	_view.material_override = _mat
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_view)
	_terret_mat.albedo_color = terret_colour
	_terret_mat.metallic = 0.78
	_terret_mat.roughness = 0.34
	_terret_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_terret_view.mesh = _terret_mesh
	_terret_view.material_override = _terret_mat
	_terret_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_terret_view)


func _exit_tree() -> void:
	_hide_horses([])


func _hide_horses(want: Array[Node3D]) -> void:
	if want == _hides: return
	for prev in _hides:
		if is_instance_valid(prev) and not prev in want and prev.has_method("own_reins"):
			prev.own_reins(true)
	var kept: Array[Node3D] = []
	for h in want:
		if is_instance_valid(h) and h.has_method("own_reins"):
			if not h in _hides: h.own_reins(false)
			kept.append(h)
	_hides = kept


## True while reins are currently drawn (false when put away, untacked, far off or out of the picture).
func active() -> bool:
	return _view.visible


## Returns [bit_world, hand_world] of the most recently drawn rein on `side` (-1 left, +1 right).
func endpoints(side: float) -> Array:
	return _ends[-1 if side < 0.0 else 1]


## The points of the rein drawn last on `side`, from the bit to the hand.
func line(side: float) -> PackedVector3Array:
	return _lines[-1 if side < 0.0 else 1]


## Every drawn rein polyline (2 for single horse, 4 for a team of two).
func team_lines() -> Array[PackedVector3Array]:
	return _team_lines


## World positions of the harness terrets used in the most recent long-reins update.
func terret_points() -> Array[Vector3]:
	return _terrets


func _is_long() -> bool:
	return long_reins or is_instance_valid(cart)


func _has_driver() -> bool:
	if hand_at.is_valid(): return true
	if is_instance_valid(person) and person.has_method("palm"):
		if person.has_method("is_seated"):
			return bool(person.is_seated())
		return true
	return false


func _team() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if not horses.is_empty():
		for h in horses:
			if is_instance_valid(h) and h.has_method("bit") and h.tacked():
				out.append(h)
		return out
	if is_instance_valid(cart) and cart.get("mounts") is Array and cart.mounts.size() >= 2:
		for m in cart.mounts:
			if is_instance_valid(m) and is_instance_valid(m.get("body")):
				var b: Node3D = m.body
				if b.has_method("bit") and b.tacked(): out.append(b)
		if out.size() >= 2: return out
		out.clear()
	if is_instance_valid(horse) and horse.has_method("bit") and horse.tacked():
		out.append(horse)
	return out


func _put_away() -> void:
	_mesh.clear_surfaces()
	_terret_mesh.clear_surfaces()
	_view.visible = false
	_terret_view.visible = false
	_lines[-1] = PackedVector3Array()
	_lines[1] = PackedVector3Array()
	_team_lines.clear()
	_terrets.clear()
	_hide_horses([])


## Whether the camera could see any of it. Without a camera yes.
func _seen(at: Vector3, radius: float) -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null: return true
	var to := at - cam.global_position
	var far := to.length()
	if cull_distance > 0.0 and far > cull_distance + radius: return false
	if not cull_offscreen or far <= radius or cam.projection != Camera3D.PROJECTION_PERSPECTIVE: return true
	var size := get_viewport().get_visible_rect().size
	var corner := tan(deg_to_rad(cam.fov * 0.5)) * Vector2(1.0, maxf(size.x / size.y, size.y / size.x)).length()
	return acos(clampf(-to.dot(cam.global_basis.z.normalized()) / far, -1.0, 1.0)) <= atan(corner) + asin(radius / far)


func update() -> void:
	var long := _is_long()
	var team: Array[Node3D] = []
	if long: team = _team()
	elif is_instance_valid(horse) and horse.has_method("bit") and horse.tacked(): team.append(horse)
	if team.is_empty() or (long and not _has_driver()):
		_put_away()
		return
	_hide_horses(team)
	_view.visible = _seen(team[0].global_position, 6.0 if long else 3.0)
	_terret_view.visible = false
	if not _view.visible: return
	_team_lines.clear()
	_terrets.clear()
	_at.clear()
	_normals.clear()
	var hand_l := _hand(-1.0)
	var hand_r := _hand(1.0)
	var bodies: Array[Body] = []
	for h in team: bodies.append(_body(h, long))
	if long: _drive(bodies, hand_l, hand_r)
	else: _ride(bodies[0], hand_l, hand_r)
	_emit_bight(hand_l, hand_r, -team[0].global_basis.orthonormalized().z)
	var rows := []
	rows.resize(Mesh.ARRAY_MAX)
	rows[Mesh.ARRAY_VERTEX] = _at
	rows[Mesh.ARRAY_NORMAL] = _normals
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, rows)


func _body(h: Node3D, driving: bool) -> Body:
	var b := Body.new()
	var xf := h.global_transform.orthonormalized()
	b.node = h
	b.inv = xf.affine_inverse()
	b.right = xf.basis.x
	b.withers = h.size.get("withers", 1.3)
	b.half_w = float(h.size.get("width", 0.56)) * 0.5
	if h.has_method("rein_points"):
		var points: Dictionary = h.rein_points(driving)
		b.bits = points.bits
		b.lines = points.lines
		if driving:
			b.rings = points.rings
			b.neck = points.neck
			b.neck_r = NECK[int(h.get("kind") == "ox")] * b.withers
			b.hw = points.hw
			for p: Vector3 in points.spine:
				var at := b.inv * p
				b.x.append(at.x)
				b.y.append(p.y)
				b.z.append(at.z)
		return b
	# An animal of somebody else's, that only says where its bits are: a box as long and wide as it is.
	b.bits = [h.bit(-1), h.bit(1)]
	b.lines = [PackedVector3Array(), PackedVector3Array()]
	if driving:
		for s: float in [-1.0, 1.0]:
			b.rings.append(h.terret(s) if h.has_method("terret") else h.rein(s) + b.right * (s * 0.06 * b.withers) + Vector3.UP * (0.06 * b.withers))
		var top := h.global_position.y + maxf(float(h.size.get("height", 1.2)), b.withers) + 0.008
		b.x = [0.0, 0.0]
		b.y = [top, top]
		b.z = [float(h.size.get("nose", -1.0)), float(h.size.get("rump", 0.95))]
		b.hw = [b.half_w, b.half_w]
	return b


func _ride(b: Body, hand_l: Vector3, hand_r: Vector3) -> void:
	for i in 2:
		var s := i * 2 - 1
		var bit: Vector3 = b.bits[i]
		var hand := hand_r if i else hand_l
		var out := b.right * float(s)
		# Along the neck where the model has reins of its own, drawn to where the hand is now.
		var pts := _along_neck(b.lines[i], bit, hand, out, CLEAR * b.withers, true)
		if pts.is_empty():
			var far := bit.distance_to(hand)
			var extra := maxf(0.0, b.withers * 0.56 * slack - far)
			pts = _free(bit, hand, SEGMENTS, out * 0.022, clampf(sqrt(extra * 0.16), 0.012, 0.18))
		_keep(s, pts, out, hand)


func _drive(bodies: Array[Body], hand_l: Vector3, hand_r: Vector3) -> void:
	var board := _board()
	# Of two abreast the near (left) one is first. The outer reins go to the hands.
	var near := bodies[0]
	var off := bodies[-1]
	var outer_l := _strand(near, 0, hand_l, bodies, board)
	var outer_r := _strand(off, 1, hand_r, bodies, board)
	_keep(-1, outer_l, near.right * -0.45 + Vector3.UP * 0.89, hand_l)
	_keep(1, outer_r, off.right * 0.45 + Vector3.UP * 0.89, hand_r)
	if bodies.size() > 1:
		# Coupling reins: each inner bit passes through its own inner terret to a buckle on the opposite outer rein.
		var buckle_l := outer_l[mini(outer_l.size() - 2, maxi(1, int(outer_l.size() * 0.62)))]
		var buckle_r := outer_r[mini(outer_r.size() - 2, maxi(1, int(outer_r.size() * 0.62)))]
		_keep(0, _strand(near, 1, buckle_r, bodies, board), near.right * 0.45 + Vector3.UP * 0.89, buckle_r)
		_keep(0, _strand(off, 0, buckle_l, bodies, board), off.right * -0.45 + Vector3.UP * 0.89, buckle_l)
	_terret_mesh.clear_surfaces()
	for b in bodies:
		_terrets.append_array(b.rings)
		if not show_terrets or (b.node.has_method("harnessed") and b.node.harnessed()): continue
		_terret_view.visible = true
		_terret_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for ring: Vector3 in b.rings: _emit_terret(ring, b.inv.basis.transposed())
		_terret_mesh.surface_end()


## Remembers one strap and draws it. Side 0 is a coupling rein, which has no hand.
func _keep(s: int, pts: PackedVector3Array, hint: Vector3, hand: Vector3) -> void:
	_team_lines.append(pts)
	if s != 0:
		_lines[s] = pts
		_ends[s] = [pts[0], hand]
	_emit_ribbon(pts, hint)


## The rein of the model itself, its ends drawn to `from` and `to` and held off the neck. Empty where the model has none.
## With `inward` the far end goes toward the middle only past the withers: before that the neck is in the way.
func _along_neck(model: PackedVector3Array, from: Vector3, to: Vector3, out: Vector3, clear: float, inward: bool) -> PackedVector3Array:
	var n := model.size() - 1
	if n < 2: return PackedVector3Array()
	var pts := model.duplicate()
	var to_from := from - model[0]
	var to_end := to - model[n]
	var late := out * minf(0.0, to_end.dot(out)) if inward else Vector3.ZERO
	to_end -= late
	for i in n + 1:
		var t := float(i) / float(n)
		pts[i] += to_from * ((1.0 - t) * (1.0 - t)) + to_end * (t * t) + late * pow(t, 12.0) + out * (clear * sin(PI * t))
	return pts


## A strap between two points with nothing in its way: pushed aside in the middle by `push`, hanging by `sag`.
func _free(from: Vector3, to: Vector3, n: int, push: Vector3, sag: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	pts.resize(n + 1)
	for i in n + 1:
		var t := float(i) / float(n)
		pts[i] = from.lerp(to, t) + push * sin(PI * t)
		pts[i].y -= sag * 4.0 * t * (1.0 - t)
	return pts


## One driving rein: bit -> harness terret (clearing the neck) -> target (driver's palm or coupling buckle).
func _strand(b: Body, side: int, target: Vector3, bodies: Array[Body], board: Dictionary) -> PackedVector3Array:
	var bit: Vector3 = b.bits[side]
	var ring: Vector3 = b.rings[side]
	var out := b.right * float(side * 2 - 1)
	var pts := _along_neck(b.lines[side], bit, ring, out, CLEAR * 1.9 * b.withers, false)
	if pts.is_empty():
		var push := out * maxf(0.055 * b.withers, b.half_w * 0.32) + Vector3.UP * (0.04 * b.withers)
		pts = _free(bit, ring, FRONT_SEGMENTS, push, clampf(bit.distance_to(ring) * 0.035, 0.008, 0.045))
	var away := (out * 0.78 + Vector3.UP * 0.62).normalized()
	for k in b.neck.size():
		var c := b.neck[k]
		var r := b.neck_r * NECK_TAPER[k]
		var rr := r * r
		for i in range(1, pts.size() - 1):
			var d := pts[i].distance_squared_to(c)
			if d < rr: pts[i] += away * (r - sqrt(d) + 0.02)
	pts.append_array(_over_backs(ring, target, bodies, board))
	return pts


## From the ring to the target, without the ring itself: one smooth sagging curve, lifted only where an animal's posed
## back or the front board of the cart is in the way, by the upper convex hull, so there is never a corner in mid-air.
func _over_backs(ring: Vector3, target: Vector3, bodies: Array[Body], board: Dictionary) -> PackedVector3Array:
	var far := ring.distance_to(target)
	var sag := clampf(sqrt(maxf(0.0, far * (long_slack - 1.0)) * 0.14), 0.04, 0.16)
	var pts := _free(ring, target, BACK_SEGMENTS, Vector3.ZERO, sag)
	var least := PackedFloat32Array()
	least.resize(BACK_SEGMENTS + 1)
	least.fill(-INF)
	for b in bodies: _lift_over(b, pts, least)
	if not board.is_empty(): _lift_board(board, pts, least)
	var hull: Array[int] = [0]
	var free := true
	for i in range(1, BACK_SEGMENTS + 1):
		if i < BACK_SEGMENTS:
			if least[i] <= pts[i].y: continue
			free = false
		var y := target.y if i == BACK_SEGMENTS else least[i]
		while hull.size() >= 2:
			var ya := ring.y if hull[-2] == 0 else least[hull[-2]]
			var yb := least[hull[-1]]
			if (yb - ya) * float(i - hull[-1]) > (y - yb) * float(hull[-1] - hull[-2]): break
			hull.pop_back()
		hull.append(i)
	# In the way may also be less than the straight line: then the strap hangs by less, and bends over nothing.
	if not free: _lay(pts, least, hull, sag)
	pts.remove_at(0)
	return pts


## Raises `least` to what the strap needs to clear this animal's back, where it runs over it.
func _lift_over(b: Body, pts: PackedVector3Array, least: PackedFloat32Array) -> void:
	var n := b.z.size()
	var from := b.inv * pts[0]
	var to := b.inv * pts[BACK_SEGMENTS]
	# Two abreast: the rein of one mostly stays beside the other.
	var side := b.half_w + 0.2
	if (from.x > side and to.x > side) or (from.x < -side and to.x < -side): return
	var inv := b.inv
	var first := b.z[0] - 0.04
	var last := b.z[n - 1] + 0.08
	var bx := b.x
	var by := b.y
	var bz := b.z
	var bw := b.hw
	var k := 0
	for i in range(1, BACK_SEGMENTS):
		var at := inv * pts[i]
		if at.z < first or at.z > last: continue
		while k < n - 2 and bz[k + 1] < at.z: k += 1
		while k > 0 and bz[k] > at.z: k -= 1
		var u := clampf((at.z - bz[k]) / maxf(bz[k + 1] - bz[k], 1e-4), 0.0, 1.0)
		var hw := lerpf(bw[k], bw[k + 1], u)
		var beside := absf(at.x - lerpf(bx[k], bx[k + 1], u))
		if beside > hw + 0.055: continue
		var round_ := clampf(beside / maxf(hw, 0.06) * 2.0 - 1.0, 0.0, 1.0)
		least[i] = maxf(least[i], lerpf(by[k], by[k + 1], u) - round_ * round_ * 0.022 * b.withers + 0.032)


func _board() -> Dictionary:
	if not is_instance_valid(cart) or not cart.has_method("front_board"): return {}
	var board: Dictionary = cart.front_board()
	if board.is_empty(): return {}
	var xf := cart.global_transform.orthonormalized()
	return {"xf": xf, "inv": xf.affine_inverse(), "z": float(board.z), "half_x": float(board.half_x) + 0.06, "top": float(board.top) + 0.032}


func _lift_board(board: Dictionary, pts: PackedVector3Array, least: PackedFloat32Array) -> void:
	var inv: Transform3D = board.inv
	var xf: Transform3D = board.xf
	var z: float = board.z
	var half_x: float = board.half_x
	for i in range(1, BACK_SEGMENTS):
		var at := inv * pts[i]
		if absf(at.z - z) > 0.14 or absf(at.x) > half_x: continue
		least[i] = maxf(least[i], (xf * Vector3(at.x, board.top, z)).y)


## Lays the strap over the points of the hull: between two of them it sags as far as there is room.
func _lay(pts: PackedVector3Array, least: PackedFloat32Array, hull: Array[int], sag: float) -> void:
	var ys := PackedFloat32Array()
	ys.resize(BACK_SEGMENTS + 1)
	ys[0] = pts[0].y
	ys[BACK_SEGMENTS] = pts[BACK_SEGMENTS].y
	for seg in hull.size() - 1:
		var ia := hull[seg]
		var ib := hull[seg + 1]
		if ib < BACK_SEGMENTS: ys[ib] = least[ib]
		var span := float(ib - ia)
		var drop := sag * (span / BACK_SEGMENTS) * (span / BACK_SEGMENTS)
		for j in range(ia + 1, ib):
			var u := float(j - ia) / span
			ys[j] = lerpf(ys[ia], ys[ib], u)
			if least[j] > -INF: drop = minf(drop, maxf(0.0, (ys[j] - least[j]) / maxf(4.0 * u * (1.0 - u), 0.01)))
		for j in range(ia + 1, ib):
			var u := float(j - ia) / span
			ys[j] -= drop * 4.0 * u * (1.0 - u)
	# Rounds a sharp top over something narrow, and never goes below it.
	for _pass in 4:
		var before := ys[0]
		for i in range(1, BACK_SEGMENTS):
			var y := ys[i]
			var mean := (before + 2.0 * y + ys[i + 1]) * 0.25
			before = y
			if least[i] > -INF: ys[i] = maxf(least[i], mean)
			elif least[i - 1] > -INF or least[i + 1] > -INF: ys[i] = maxf(y, mean)
			else: ys[i] = mean
	for i in BACK_SEGMENTS + 1: pts[i].y = ys[i]


func _hand(side_sign: float) -> Vector3:
	if hand_at.is_valid():
		var p: Variant = hand_at.call(side_sign)
		if p is Vector3 and (p as Vector3).is_finite(): return p
	if is_instance_valid(person) and person.has_method("palm"):
		var sname := "left" if side_sign < 0.0 else "right"
		return person.palm(sname)
	return horse.rein(side_sign)


func _emit_bight(hl: Vector3, hr: Vector3, hint: Vector3) -> void:
	var far := hl.distance_to(hr)
	if far > 0.01 and far < 1.2:
		_emit_ribbon(_free(hl, hr, BIGHT_SEGMENTS, Vector3.ZERO, clampf(0.04 + far * 0.08, 0.03, 0.12)), hint)


func _emit_terret(center: Vector3, basis: Basis) -> void:
	const SIDES := 12
	var r_out := TERRET_RADIUS
	var r_in := TERRET_RADIUS * 0.72
	var axis_x := basis.x
	var axis_y := basis.y
	var normal := basis.z
	for i in SIDES:
		var a0 := TAU * float(i) / float(SIDES)
		var a1 := TAU * float(i + 1) / float(SIDES)
		var d0 := axis_x * cos(a0) + axis_y * sin(a0)
		var d1 := axis_x * cos(a1) + axis_y * sin(a1)
		var o0 := center + d0 * r_out
		var o1 := center + d1 * r_out
		var i0 := center + d0 * r_in
		var i1 := center + d1 * r_in
		_terret_mesh.surface_set_normal(normal)
		_terret_mesh.surface_add_vertex(i0)
		_terret_mesh.surface_add_vertex(o0)
		_terret_mesh.surface_add_vertex(o1)
		_terret_mesh.surface_add_vertex(i0)
		_terret_mesh.surface_add_vertex(o1)
		_terret_mesh.surface_add_vertex(i1)


## Adds one flat strap to the strip that all of them share; two corners said twice join it to the last one.
func _emit_ribbon(pts: PackedVector3Array, hint: Vector3) -> void:
	var n := pts.size()
	if n < 2: return
	var join := not _at.is_empty()
	var before := pts[0]
	for i in n:
		var here := pts[i]
		var tangent := (pts[i + 1] if i < n - 1 else here) - before
		before = here
		var across := tangent.cross(hint)
		if across.length_squared() < 1e-9: across = tangent.cross(Vector3.UP)
		if across.length_squared() < 1e-9: across = Vector3.RIGHT
		across = across.normalized() * (WIDTH * 0.5)
		var normal := across.cross(tangent).normalized()
		if join and i == 0:
			_at.append(_at[-1])
			_at.append(pts[0] - across)
			_normals.append(normal)
			_normals.append(normal)
		_at.append(here - across)
		_at.append(here + across)
		_normals.append(normal)
		_normals.append(normal)

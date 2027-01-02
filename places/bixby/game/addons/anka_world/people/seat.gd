extends RefCounted
## A rider or passenger sheet in metres, −Z forward. Give the machine's world
## transform AFTER suspension and the fork's turn about its pivot in machine space.
const Wrists := preload("wrists.gd")
const Boarding := preload("boarding.gd")
const Feet := preload("feet.gd")

const DEFAULT_FOOT_OUT := Vector2(0.30, -0.02)
const DEFAULT_FOOT_LIFT := 0.05
const DEFAULT_SOLE := 0.073
const SEATED_LEG_BEND := Vector2(-1.35, 1.2)
const STAND_LEG_BEND := Vector2(-0.32, 0.30)


static func _vec3(a: Variant, side := 1.0) -> Vector3:
	if a is Vector3: return Vector3(side * a.x, a.y, a.z)
	return Vector3(side * float(a[0]), float(a[1]), float(a[2]))


static func _vec2(v: Variant, fallback: Vector2) -> Vector2:
	if v is Vector2: return v
	if v is Array and v.size() >= 2: return Vector2(float(v[0]), float(v[1]))
	return fallback


static func _ground_y(floor_at: Callable, at: Vector3, fallback: float) -> float:
	if floor_at.is_valid():
		var y: float = floor_at.call(at)
		if is_finite(y) and absf(y - fallback) < 0.85: return y
	return fallback


## By how much a leg of length `long` is too short to reach down `way` from the hip (metres).
static func lacks(way: Vector3, long: float) -> float:
	return way.y - sqrt(maxf(0.0, pow(long * 0.995, 2.0) - way.x * way.x - way.z * way.z))


## How far a foot pitches downward (radians) when its ankle stands `lack` metres higher than
## flat-footed while its toes stay flat on the road.
static func tiptoe(leg: RefCounted, lack: float) -> float:
	var least := 0.0
	var most := 1.05
	var base_low := INF
	for p: Vector3 in leg.sole_foot: base_low = minf(base_low, p.y)
	for p: Vector3 in leg.sole_toes: base_low = minf(base_low, leg.joint.y + p.y)
	if not is_finite(base_low): base_low = leg.points[0].y
	for _k in 10:
		var pitch := (least + most) * 0.5
		var foot := Basis(Vector3.RIGHT, pitch)
		var low := INF
		for p: Vector3 in leg.sole_foot: low = minf(low, (foot * p).y)
		for p: Vector3 in leg.sole_toes: low = minf(low, (foot * leg.joint).y + p.y)
		if low > base_low - lack: least = pitch
		else: most = pitch
	return least


## Extracts grab-rail info {"at": [x,y,z], "bar": [dx,dy,dz]} from a passenger sheet, or {}.
static func _grab_rail(sheet: Dictionary) -> Dictionary:
	var raw: Variant = sheet.get("rail", sheet.get("grab", null))
	if raw is Dictionary and raw.has("at"):
		return {"at": raw.at, "bar": raw.get("bar", sheet.get("rail_bar", sheet.get("bar", [0, 0, 1])))}
	if raw is Array and raw.size() >= 3:
		return {"at": raw, "bar": sheet.get("rail_bar", sheet.get("bar", [0, 0, 1]))}
	return {}


## Road-level basis for a flat shoe facing along `road`'s forward (-Z) on real ground slope.
static func _flat_shoe(road: Transform3D, ground_at: Vector3, floor_at: Callable, leg_side: float) -> Basis:
	var fwd := (-road.basis.z * Vector3(1, 0, 1))
	fwd = fwd.normalized() if fwd.length_squared() > 1e-6 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	var up := Vector3.UP
	if floor_at.is_valid():
		var y0 := _ground_y(floor_at, ground_at, ground_at.y)
		var yf := _ground_y(floor_at, ground_at + fwd * 0.14, y0)
		var yr := _ground_y(floor_at, ground_at + right * 0.08, y0)
		var pitch := clampf(atan2(yf - y0, 0.14), -0.45, 0.45)
		var roll := clampf(atan2(yr - y0, 0.08), -0.30, 0.30)
		up = (Basis(right, pitch) * Basis(fwd, -roll) * Vector3.UP).normalized()
	var shoe_z := fwd.slide(up).normalized()
	var shoe_x := up.cross(shoe_z).normalized()
	return Basis(shoe_x, up, shoe_z) * Basis(Vector3.UP, leg_side * 0.12)


static func _is_step_through(sheet: Dictionary, opts: Dictionary) -> bool:
	if opts.has("step_through"): return bool(opts.step_through)
	if sheet.has("step_through"): return bool(sheet.step_through)
	# Default scooter sheets have a low forward footboard ahead of the seat.
	return float(sheet.feet[1]) < 0.45 and float(sheet.feet[2]) < -0.02


## Seated two-wheel rider or passenger pose.
## `opts` keys (all optional, overriding sheet's `stand` dictionary):
##   pillion (bool): force passenger mode (auto-detected when sheet lacks `grips` or has `rail`/`grab`)
##   foot_down (float 0..1): share of the road-foot lowered to the ground
##   foot_side (float -1/+1): which foot goes to the road (-1 left default, +1 right)
##   foot_out (Vector2/[x,z]): lateral distance outward and longitudinal offset in bike road frame
##   foot_lift (float): arc clearance in metres while lifting/lowering
##   road (Transform3D): un-sprung road frame of the bike (defaults to `at`)
##   floor_at (Callable): func(world: Vector3) -> float returning real ground Y
##   sole_height (float): vertical offset from ankle bone to sole bottom + Feet.AIR
##   leg (Feet.Leg): leg geometry for tiptoeing on the ball of the foot when short legs cannot reach flat
##   hip_offset (Vector3): rest offset from Hips bone to UpperLeg bone in +Z figure space
static func pose(sheet: Dictionary, at: Transform3D, bars := Transform3D.IDENTITY, opts := {}) -> Dictionary:
	if sheet.is_empty(): return {}
	var body := at.basis.orthonormalized()
	var yaw := body.get_euler().y
	var lean := deg_to_rad(sheet.get("lean", 0.0)) + 0.05
	var knees: float = sheet.get("knees", 0.18)
	var hip: Array = sheet.hip
	var foot: Array = sheet.feet
	var rail := _grab_rail(sheet)
	var is_passenger: bool = bool(opts.get("pillion", false)) or not sheet.has("grips") or not rail.is_empty()
	var has_rail := is_passenger and (not rail.is_empty() or sheet.has("grips"))
	var hand: Array = rail.at if not rail.is_empty() else sheet.get("hands", sheet.get("grips"))
	# Fitted offsets from the seated pose. The sheet gives the right side.
	var out := {"hip": at * Vector3(hip[0], hip[1] + 0.02, hip[2]), "ahead": yaw,
		"slope": Basis(Vector3.UP, -yaw) * body, "turn": 0.0, "lean": lean, "twist": 0.0,
		"nod": -lean * 0.8, "w": 1.0, "leg_bend": [SEATED_LEG_BEND, SEATED_LEG_BEND],
		"palms": [], "grips": [], "passenger": is_passenger,
		"hand_shape": "grip" if (not is_passenger or has_rail) else "cup"}
	for side: float in [-1.0, 1.0]:
		var key := "L" if side < 0 else "R"
		var wrist := Vector3(side * hand[0], hand[1], hand[2])
		out[key] = at * (wrist if is_passenger else bars * wrist)
		out[key.to_lower() + "f"] = at * Vector3(side * foot[0], foot[1], foot[2])
		# Bend directions in the +Z figure, as for any other seat.
		out[key.to_lower() + "e"] = Vector3(-side * 0.55, -1, -0.30)
		out[key.to_lower() + "k"] = Basis(Vector3.UP, -side * knees) * Vector3.BACK
		if is_passenger and not has_rail:
			out.grips.append(out[key])
			out.palms.append([body * Vector3(-side, -0.1, 0), body * Vector3(-side * 0.25, 0.05, -1)])
			continue
		if has_rail:
			var r_at: Array = rail.at if not rail.is_empty() else sheet.grips
			var r_bar: Array = rail.bar if not rail.is_empty() else sheet.get("bar", [0, 0, 1])
			var along := Vector3(side * float(r_bar[0]), float(r_bar[1]), float(r_bar[2])).normalized()
			var palm_local: Vector3
			var thumb_dir: Vector3
			if absf(along.x) > absf(along.z):
				# Transverse grab rail across the tail.
				palm_local = Vector3(0.0, -0.82, -0.57).slide(along).normalized()
				thumb_dir = -along
			else:
				# Side grab rails running fore-aft beside the passenger's hips.
				palm_local = Vector3(-side * 0.35, -0.92, 0.0).slide(along).normalized()
				thumb_dir = along if along.z <= 0.0 else -along
			var fingers := Wrists.fingers_of("left" if side < 0 else "right", palm_local, thumb_dir)
			out.grips.append(at * Vector3(side * float(r_at[0]), float(r_at[1]), float(r_at[2])))
			out.palms.append([body * palm_local, body * fingers])
			out[key.to_lower() + "e"] = Vector3(-side * 0.65, -1.0, 0.35)
			continue
		var grip: Array = sheet.grips
		var bar: Array = sheet.get("bar", [1, 0, 0])
		var along := (bars.basis * Vector3(side * bar[0], bar[1], bar[2])).normalized()
		var palm := (bars.basis * Vector3(0, -0.8, -0.6)).slide(along).normalized()
		var fingers := Wrists.fingers_of("left" if side < 0 else "right", palm, -along)
		out.grips.append(at * (bars * Vector3(side * grip[0], grip[1], grip[2])))
		out.palms.append([body * palm, body * fingers])

	# Lower one foot to the road when slow (rider only, data-driven side & offsets).
	var down_raw := clampf(float(opts.get("foot_down", 0.0)), 0.0, 1.0)
	if not is_passenger and down_raw > 0.0:
		var down := smoothstep(0.0, 1.0, down_raw)
		var stand_cfg: Dictionary = sheet.get("stand", {})
		var foot_side := -1.0 if float(opts.get("foot_side", sheet.get("foot_side", stand_cfg.get("side", -1.0)))) < 0.0 else 1.0
		var foot_out := _vec2(opts.get("foot_out", sheet.get("foot_out", stand_cfg.get("out", DEFAULT_FOOT_OUT))), DEFAULT_FOOT_OUT)
		var foot_lift := float(opts.get("foot_lift", sheet.get("foot_lift", stand_cfg.get("lift", DEFAULT_FOOT_LIFT))))
		var road: Transform3D = opts.get("road", at)
		var floor_at: Callable = opts.get("floor_at", Callable())
		var sole_h := float(opts.get("sole_height", DEFAULT_SOLE))
		var idx := 0 if foot_side < 0.0 else 1
		var fkey := "lf" if idx == 0 else "rf"
		var kkey := "lk" if idx == 0 else "rk"
		var skey := "l_shoe" if idx == 0 else "r_shoe"
		var tkey := "l_toes" if idx == 0 else "r_toes"
		var road_flat := Basis(Vector3.UP, road.basis.orthonormalized().get_euler().y)
		var ground_xz := road.origin + road_flat * Vector3(foot_side * absf(foot_out.x), 0.0, foot_out.y)
		var gy := _ground_y(floor_at, ground_xz, road.origin.y)
		var ground_ankle := Vector3(ground_xz.x, gy + sole_h, ground_xz.z)
		var leg_side := 1.0 if idx == 0 else -1.0
		var bike_shoe := (body * Basis(Vector3.UP, PI)) * Basis(Vector3.UP, leg_side * 0.12)
		var road_toes := _flat_shoe(road, Vector3(ground_xz.x, gy, ground_xz.z), floor_at, leg_side)
		var road_foot := road_toes
		# Short legs do not reach flat-footed from a tall saddle to the road: stand on the ball of the foot.
		var leg_ref: RefCounted = opts.get("leg", null)
		if leg_ref != null:
			var fig_basis := body * Basis(Vector3.UP, PI)
			var hip_off: Vector3 = opts.get("hip_offset", Vector3(leg_side * 0.10, 0.0, 0.0))
			var hip_joint: Vector3 = (out.hip as Vector3) + fig_basis * hip_off
			var lack := lacks(hip_joint - ground_ankle, float(leg_ref.upper) + float(leg_ref.lower))
			if lack > 0.0:
				ground_ankle.y += lack
				road_foot = road_toes * Basis(Vector3.RIGHT, tiptoe(leg_ref, lack) * down)
		var peg_ankle: Vector3 = out[fkey]
		out[fkey] = peg_ankle.lerp(ground_ankle, down) + Vector3.UP * (sin(down * PI) * foot_lift)
		out[skey] = Basis(bike_shoe.get_rotation_quaternion().slerp(road_foot.get_rotation_quaternion(), down))
		out[tkey] = Basis(bike_shoe.get_rotation_quaternion().slerp(road_toes.get_rotation_quaternion(), down))
		out.leg_bend[idx] = SEATED_LEG_BEND.lerp(STAND_LEG_BEND, down)
		var out_knee := maxf(knees, 0.28)
		out[kkey] = Basis(Vector3.UP, -foot_side * lerpf(knees, out_knee, down)) * Vector3.BACK
	return out


## Mounting / dismounting pose for a two-wheeler: `k` 0 standing beside the bike to 1 seated,
## from `way` (-1 left, +1 right). Seamlessly matches `pose(..., opts)` at k == 1.0.
static func climb(sheet: Dictionary, at: Transform3D, road: Transform3D, way: float, k: float, bars := Transform3D.IDENTITY, opts := {}) -> Dictionary:
	k = clampf(k, 0.0, 1.0)
	var end := pose(sheet, at, bars, opts)
	if end.is_empty() or k >= 1.0: return end
	var near := -1.0 if way < 0.0 else 1.0
	var road_b := road.basis.orthonormalized()
	var yaw := road_b.get_euler().y
	var flat := Basis(Vector3.UP, yaw)
	var floor_at: Callable = opts.get("floor_at", Callable())
	var sole_h := float(opts.get("sole_height", DEFAULT_SOLE))
	var stand_out := float(opts.get("stand_out", 0.54))
	var stand_z := float(sheet.hip[2]) + 0.04
	var stand_xz := road.origin + flat * Vector3(near * stand_out, 0.0, stand_z)
	var gy := _ground_y(floor_at, stand_xz, road.origin.y)
	var hip_h := float(opts.get("hip_height", 0.87))
	var start_hip := Vector3(stand_xz.x, gy + hip_h, stand_xz.z)
	var is_passenger: bool = bool(end.get("passenger", false))
	var step_through := not is_passenger and _is_step_through(sheet, opts)

	# Standing feet beside the bike on the real ground.
	var near_stand_xz := stand_xz + flat * Vector3(-near * 0.04, 0.0, -0.06)
	var far_stand_xz := stand_xz + flat * Vector3(near * 0.08, 0.0, 0.08)
	var near_gy := _ground_y(floor_at, near_stand_xz, gy)
	var far_gy := _ground_y(floor_at, far_stand_xz, gy)
	var near_start := Vector3(near_stand_xz.x, near_gy + sole_h, near_stand_xz.z)
	var far_start := Vector3(far_stand_xz.x, far_gy + sole_h, far_stand_xz.z)

	var near_idx := 0 if near < 0.0 else 1
	var far_idx := 1 - near_idx
	var near_fk := "lf" if near_idx == 0 else "rf"
	var far_fk := "rf" if near_idx == 0 else "lf"
	var near_sk := "l_shoe" if near_idx == 0 else "r_shoe"
	var far_sk := "r_shoe" if near_idx == 0 else "l_shoe"
	var near_tk := "l_toes" if near_idx == 0 else "r_toes"
	var far_tk := "r_toes" if near_idx == 0 else "l_toes"
	var far_kk := "rk" if near_idx == 0 else "lk"

	var u_hip := smoothstep(0.15, 0.90, k)
	var u_turn := smoothstep(0.10, 0.85, k)
	var u_near := smoothstep(0.35, 1.0, k)
	var u_far := smoothstep(0.16, 0.88, k)
	var u_hand := smoothstep(0.0, 0.45, k)

	var out := end.duplicate(true)
	var lift_hip := (0.04 if step_through else 0.10) * sin(PI * u_hip)
	out.hip = start_hip.lerp(end.hip, u_hip) + Vector3.UP * lift_hip
	out.slope = Basis(Quaternion.IDENTITY.slerp((end.slope as Basis).get_rotation_quaternion(), u_hip))
	out.turn = lerpf(0.75 * near, 0.0, u_turn)
	out.lean = lerpf(0.04, float(end.lean), u_hip) + (0.12 if step_through else 0.34) * sin(PI * u_far)
	out.nod = -float(out.lean) * 0.7
	out.w = smoothstep(0.0, Boarding.BLEND, k)

	# Near foot stays on ground until hips settle, then blends smoothly into its seated target.
	out[near_fk] = near_start.lerp(end[near_fk], u_near) + Vector3.UP * (0.03 * sin(PI * u_near))
	# Far foot: step through the low floorboard gap on a scooter, or swing behind/over the saddle on a motorcycle.
	var far_base: Vector3 = far_start.lerp(end[far_fk], u_far)
	var swing := sin(PI * u_far)
	if step_through:
		var pass_y := maxf(far_base.y, gy + float(sheet.feet[1]) + 0.14)
		far_base.y = lerpf(far_base.y, pass_y, swing)
		far_base += flat * Vector3(0.0, 0.0, -0.06 * swing)
	else:
		# Swing cleanly behind the hips and just over the rear of the saddle (never up through the torso).
		var over_y := gy + float(sheet.hip[1]) + 0.06
		far_base.y = lerpf(far_base.y, over_y, swing)
		far_base += flat * Vector3(0.0, 0.0, 0.54 * swing)
		out[far_kk] = Vector3(0.35 * near, -0.1, 1.0)
	out[far_fk] = far_base

	# Keep shoe orientation flat on the road while standing, smoothly blending to seated shoe basis.
	var near_flat := _flat_shoe(road, near_stand_xz, floor_at, 1.0 if near_idx == 0 else -1.0)
	var far_flat := _flat_shoe(road, far_stand_xz, floor_at, 1.0 if far_idx == 0 else -1.0)
	var def_near := (at.basis.orthonormalized() * Basis(Vector3.UP, PI)) * Basis(Vector3.UP, (1.0 if near_idx == 0 else -1.0) * 0.12)
	var def_far := (at.basis.orthonormalized() * Basis(Vector3.UP, PI)) * Basis(Vector3.UP, (1.0 if far_idx == 0 else -1.0) * 0.12)
	var end_near_shoe: Basis = end.get(near_sk, def_near)
	var end_far_shoe: Basis = end.get(far_sk, def_far)
	var end_near_toes: Basis = end.get(near_tk, end_near_shoe)
	var end_far_toes: Basis = end.get(far_tk, end_far_shoe)
	out[near_sk] = Basis(near_flat.get_rotation_quaternion().slerp(end_near_shoe.get_rotation_quaternion(), u_near))
	out[far_sk] = Basis(far_flat.get_rotation_quaternion().slerp(end_far_shoe.get_rotation_quaternion(), u_far))
	out[near_tk] = Basis(near_flat.get_rotation_quaternion().slerp(end_near_toes.get_rotation_quaternion(), u_near))
	out[far_tk] = Basis(far_flat.get_rotation_quaternion().slerp(end_far_toes.get_rotation_quaternion(), u_far))

	# Relax leg_bend while standing so knees don't fold awkwardly at k near 0.
	out.leg_bend = [
		STAND_LEG_BEND.lerp(end.leg_bend[0], u_near if near_idx == 0 else u_far),
		STAND_LEG_BEND.lerp(end.leg_bend[1], u_near if near_idx == 1 else u_far),
	]

	# Hands reach smoothly from standing sides onto the grips / grab rail / rider hips.
	var hand_start_l := start_hip + flat * Vector3(0.08 * near - 0.18, -0.05, -0.08)
	var hand_start_r := start_hip + flat * Vector3(0.08 * near + 0.18, -0.05, -0.08)
	var starts := [hand_start_l, hand_start_r]
	for i in 2:
		var h_u := smoothstep(0.0, 0.35, k) if i == near_idx else u_hand
		out.grips[i] = (starts[i] as Vector3).lerp(end.grips[i], h_u)
		out["L" if i == 0 else "R"] = out.grips[i]
	return out

extends RefCounted
## Several riders going together along a road polyline, or riding beside a
## player-controlled lead mount. Outputs plain numeric (go, turn, spur) inputs
## into each follower's `Mount.drive()`, dropping from abreast into single file
## where the road narrows and keeping separation between horses.
##
##   var troop := Troop.new(road_points)
##   troop.add(lead_mount, true)          # leader (player-driven or road-driven)
##   troop.add(companion_mount)           # follows abreast / single file
##   troop.step(dt)                       # drives non-player mounts along the road

## Minimum horizontal clearance between two horses' centres.
const CLEARANCE := 2.0
## Lateral offset when riding abreast beside the leader.
const ABREAST := 2.6
## Trailing gap when dropping into single file in a narrow passage.
const FILE_GAP := 3.4

var road := PackedVector3Array()
var cruise := 4.5
var members: Array[Dictionary] = []


func _init(waypoints := PackedVector3Array(), pace := 4.5) -> void:
	road = waypoints
	cruise = pace


## Adds a mount to the company. Set `player_driven = true` on a leader that
## the caller drives itself; `side` (-1 left, +1 right) picks the abreast slot.
func add(mount: Node3D, player_driven := false, side_slot := 0.0) -> void:
	var idx := members.size()
	var s := side_slot
	if s == 0.0: s = -1.0 if (idx % 2) == 1 else 1.0
	members.append({
		"mount": mount,
		"player": player_driven,
		"side": s,
		"rank": idx,
		"leg": 1,
	})


func remove(mount: Node3D) -> void:
	members = members.filter(func(r: Dictionary) -> bool: return r.mount != mount)


## Advances all non-player mounts by one frame of numeric riding input.
func step(dt: float) -> void:
	if dt <= 0.0 or members.is_empty(): return
	members = members.filter(func(r: Dictionary) -> bool: return is_instance_valid(r.mount))
	if members.is_empty(): return
	var lead: Node3D = members[0].mount
	for i in members.size():
		var row := members[i]
		var m: Node3D = row.mount
		if row.player:
			_advance_leg(row)
			continue
		var inp: Vector3
		if i == 0:
			inp = _steer_road(row)
		else:
			inp = _steer_follow(row, lead, i)
		m.drive(dt, inp.x, inp.y, inp.z, inp.x > 0.05 and inp.x < 0.5)


func arrived(mount: Node3D = null) -> bool:
	if road.size() < 2: return true
	var end := road[-1]
	if mount != null:
		return Vector2(mount.global_position.x - end.x, mount.global_position.z - end.z).length() < 3.0
	for row in members:
		var m: Node3D = row.mount
		if is_instance_valid(m) and Vector2(m.global_position.x - end.x, m.global_position.z - end.z).length() >= 3.5:
			return false
	return true


func _advance_leg(row: Dictionary) -> void:
	if road.size() < 2: return
	var m: Node3D = row.mount
	var leg: int = row.leg
	while leg < road.size() - 1:
		var p := road[leg]
		var d := Vector2(p.x - m.global_position.x, p.z - m.global_position.z).length()
		if d < 2.2 + float(m.speed) * 0.25: leg += 1
		else: break
	row.leg = leg


func _steer_road(row: Dictionary) -> Vector3:
	if road.size() < 2: return Vector3.ZERO
	_advance_leg(row)
	var m: Node3D = row.mount
	var leg: int = mini(int(row.leg), road.size() - 1)
	var goal := road[leg]
	var to := Vector3(goal.x - m.global_position.x, 0.0, goal.z - m.global_position.z)
	var rem := to.length()
	for j in range(leg + 1, road.size()): rem += road[j].distance_to(road[j - 1])
	if rem < 1.8: return Vector3.ZERO
	return _to_inputs(m, goal, minf(cruise, sqrt(maxf(0.0, rem - 0.8) * 6.0)))


func _steer_follow(row: Dictionary, lead: Node3D, index: int) -> Vector3:
	var m: Node3D = row.mount
	var l_fwd: Vector3 = lead.forward()
	var l_right: Vector3 = lead.side()
	var l_speed := maxf(0.0, float(lead.speed))
	var tier := int((index - 1) / 2)
	var s: float = float(row.side)
	# Preferred abreast slot; falls back to single file if blocked by wall or cliff.
	var ahead_look := clampf(l_speed * 0.65, 0.0, 5.5)
	var abreast_slot := lead.global_position + l_right * s * ABREAST - l_fwd * (float(tier) * FILE_GAP) + l_fwd * ahead_look
	var file_slot := lead.global_position - l_fwd * (FILE_GAP * float(index)) + l_fwd * minf(ahead_look, 2.5)
	var aim := abreast_slot if _slot_clear(m, abreast_slot) else file_slot
	# Separation nudge and longitudinal yielding away from any other mount in the troop.
	var yield_cap := float(m.top())
	var m_fwd: Vector3 = m.forward()
	for other_row in members:
		var o: Node3D = other_row.mount
		if o == m or not is_instance_valid(o): continue
		var diff := Vector3(m.global_position.x - o.global_position.x, 0.0, m.global_position.z - o.global_position.z)
		var dist := diff.length()
		if dist > 0.01 and dist < CLEARANCE * 1.25:
			aim += diff.normalized() * (CLEARANCE * 1.25 - dist) * 2.4
		var ahead := (-diff).dot(m_fwd)
		if ahead > 0.4 and dist < 3.0 and (other_row.rank < row.rank or dist < CLEARANCE):
			yield_cap = minf(yield_cap, maxf(0.0, float(o.speed) * clampf((dist - 1.5) / 1.5, 0.0, 1.0)))
	var delta := Vector3(aim.x - m.global_position.x, 0.0, aim.z - m.global_position.z)
	var dist_to_aim := delta.length()
	if l_speed < 0.4 and dist_to_aim < 1.6:
		return Vector3.ZERO
	var lag := (lead.global_position - m.global_position).dot(l_fwd)
	var want_v := l_speed + clampf(lag * 1.2 + maxf(0.0, dist_to_aim - 2.2) * 0.6, -3.5, 5.0)
	if dist_to_aim < 1.5 and lag < -0.5: want_v = minf(want_v, l_speed * 0.5)
	want_v = clampf(want_v, 0.0, yield_cap)
	return _to_inputs(m, aim, want_v)


func _slot_clear(m: Node3D, at: Vector3) -> bool:
	if m.has_method("_floor"):
		var y: float = m._floor(at, m.global_position.y)
		if is_nan(y) or absf(y - m.global_position.y) > m.DROPS: return false
	if m.has_method("_fits"):
		if not m._fits(Vector3(at.x, m.global_position.y, at.z), float(m.yaw)): return false
	return true


func _to_inputs(m: Node3D, target: Vector3, want_v: float) -> Vector3:
	var to := Vector3(target.x - m.global_position.x, 0.0, target.z - m.global_position.z)
	if to.length() < 0.25 or want_v < 0.15:
		return Vector3.ZERO
	var err := wrapf(atan2(-to.x, -to.z) - float(m.yaw), -PI, PI)
	var v := want_v
	if absf(err) > 0.9: v = minf(v, 1.8)
	var go_in := clampf(v / 4.0, 0.2, 1.0)
	var spur_in := clampf((v - 7.0) / maxf(float(m.top()) - 7.0, 0.1), 0.0, 1.0) if v > 7.0 else 0.0
	var turn_in := clampf(err * 2.2, -1.0, 1.0)
	return Vector3(go_in, turn_in, spur_in)

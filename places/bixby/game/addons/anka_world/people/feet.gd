extends RefCounted
## Puts the shoes of an animated humanoid on the ground that is there, for any character controller. A shoe that carries weight stays where
## it is, and nobody sinks, floats or skates. The rules are those of people/player.gd: a foot is anchored while it carries, its sole keeps a
## few millimetres of air, and the hips come down only as far as the longer leg needs. That one knows two rigs of its own; this one takes any skeleton with
## Godot's humanoid names, finds out by itself when a walk carries which foot, and looks ahead to where a foot will land.
##
##   var feet := Feet.new(skeleton)
##   var gait := Feet.gait(animation, skeleton)                       when each foot carries, once for a walk
##   feet.step(dt, figure.global_transform, floor_at, velocity)       standing, fighting, any gesture: it steps after the body
##   feet.step(dt, figure.global_transform, floor_at, velocity, {"gait": gait, "phase": 0.3, "stretch": 0.9})
##
## Call it after the animation has written its pose and before the skeleton is drawn. The front of the figure is +Z. It changes the hips and both legs.

## What stays between a sole and the ground, in metres.
const AIR := 0.003
## A leg is never pulled quite straight, or the knee snaps.
const STRAIGHT := 0.996
## Metres the hips may come down for a foot, and up or down that a foot may be from the body.
const DROP := 0.24
const STEP_MOST := 0.55
## Two heights under one shoe that differ by more than this are an edge, and by less a slope.
const EDGE := 0.055
## Metres a second that a foot comes down at most in a walk.
const DOWN := 2.6

## The bones that a shoe hangs on.
const SHOES: Array[String] = ["LeftFoot", "LeftToes", "RightFoot", "RightToes"]

static var _soles := {}
static var _gaits := {}

var rig: Skeleton3D
var hips := -1
var legs: Array[Leg] = []
## Metres that the hips are lower than the clip has them.
var drop := 0.0
## Down to what the hips may go. A blow keeps its height, so fighters set it lower.
var drop_most := DROP
## Metres that a clip has its soles under its own floor, as clips do that were recorded on another body. The hips go up by that, and the legs keep their shape.
var sunk := 0.0
## The most of that. 0 keeps the hips where the clip has them, and only the feet come up: a blow has to stay as high as it was made.
var sunk_most := 0.06
var _lag := 0.0
var _at := Vector3.INF
var _still := 0.0
var _heads := 0.0
var _spins := 0.0


class Leg:
	var hip: int
	var shin: int
	var foot: int
	var toe: int
	var side := 1.0
	## From the ankle to the heel, the ball and the outside of the ball, and from the toe joint to the tip, on the ground and as at rest.
	var points: Array[Vector3] = []
	## The real sole, read from the drawn shoe: the points that can touch a floor however the shoe is tilted, as ankle and toe joint see them, and lowest
	## places on a grid under it for a floor with an edge in it.
	var sole_foot := PackedVector3Array()
	var sole_toes := PackedVector3Array()
	var grid_foot := PackedVector3Array()
	var grid_toes := PackedVector3Array()
	var tip := Vector3.ZERO
	var joint := Vector3.ZERO
	var rests := []
	var upper := 0.4
	var lower := 0.4
	## Whether it carries weight, on which of its points, and where in the world that point is.
	var down := false
	var on := 0
	var anchor := Vector3.INF
	## Which point of the real sole that is, or -1, and where all of them were in the last picture and how high over the ground.
	var holds := -1
	var prints := PackedVector3Array()
	var airs := PackedFloat32Array()
	var last := Vector3.INF
	## What the ground was like round the ball of the shoe when it was last asked: where that was, the height there, which way was ahead, how much higher it is
	## on one side than on the other, and under the tip.
	var felt := Vector3.INF
	var felt_way := Vector3.ZERO
	var felt_beside := 0.0
	var felt_tip := 0.0
	## How far the toes have gone flat on the ground, from 0 to 1.
	var spread := 0.0
	## The way the shoe points in the world while it is down.
	var yaw := 0.0
	## From where the clip has the ankle to where it is, level, and how far the shoe is turned from the clip.
	var offset := Vector3.ZERO
	var turn := 0.0
	## Height of the sole over the ground.
	var gap := 0.0
	## How far through its swing the clip was when this foot left the ground. The first step of a walk begins in the middle of one.
	var began := 0.0
	var falls := 0.0
	var over := 0.0
	var ease_y := 0.0
	## A step on the spot from 0 to 1, or -1.
	var going := -1.0
	var lifts := 0.0
	var from := Vector3.ZERO
	var from_turn := 0.0
	var ground := 0.0
	var left_ground := 0.0
	var land := Vector3.INF
	var shift := 0.0
	var aside := Vector3.ZERO
	## What was worked out this frame.
	var ankle := Vector3.ZERO
	var sole := []


func _init(on: Skeleton3D) -> void:
	rig = on
	hips = rig.find_bone("Hips")
	var under := _sole_of(rig)
	for side in ["Left", "Right"]:
		var leg := Leg.new()
		leg.side = 1.0 if side == "Left" else -1.0
		leg.hip = rig.find_bone(side + "UpperLeg")
		leg.shin = rig.find_bone(side + "LowerLeg")
		leg.foot = rig.find_bone(side + "Foot")
		leg.toe = rig.find_bone(side + "Toes")
		var rests := [leg.hip, leg.shin, leg.foot, leg.toe].map(func(b): return rig.get_bone_global_rest(b))
		leg.rests = rests.map(func(r): return r.basis.orthonormalized().inverse())
		var ankle: Vector3 = rests[2].origin
		var toes: Vector3 = rests[3].origin
		leg.upper = rests[0].origin.distance_to(rests[1].origin)
		leg.lower = rests[1].origin.distance_to(ankle)
		leg.joint = toes - ankle
		var low: float = under.low
		leg.points.assign([Vector3(ankle.x, low, under.heel) - ankle, Vector3(toes.x, low, toes.z) - ankle])
		leg.tip = Vector3(toes.x, low, under.tip) - toes
		if under.has(side):
			leg.sole_foot = under[side][0]
			leg.sole_toes = under[side][1]
			leg.grid_foot = under[side][2]
			leg.grid_toes = under[side][3]
		else:
			for x: float in [-0.04, 0.04]:
				for share: float in [0.0, 0.33, 0.67, 1.0]: leg.grid_foot.append(leg.points[0].lerp(leg.points[1], share) + Vector3(x, 0, 0))
				for share: float in [0.4, 1.0]: leg.grid_toes.append(leg.tip * Vector3(1, 1, share) + Vector3(x, 0, 0))
			leg.sole_foot = leg.grid_foot
			leg.sole_toes = leg.grid_toes
		legs.append(leg)


# Where the shoes end, read from the drawn body: the lowest point, the back of the heel and the front of the toes. Once for each body.
static func _sole_of(on: Skeleton3D) -> Dictionary:
	var ankle := on.get_bone_global_rest(on.find_bone("LeftFoot")).origin
	var toes := on.get_bone_global_rest(on.find_bone("LeftToes")).origin
	var out := {"low": 0.0, "heel": ankle.z - 0.06, "tip": toes.z + 0.065}
	for who: MeshInstance3D in on.find_children("*", "MeshInstance3D", true, false):
		if not who.mesh or not who.skin: continue
		var key := who.mesh.get_instance_id()
		# Who made the mesh may have looked already and stored "soles" meta on it.
		if not _soles.has(key): _soles[key] = who.mesh.get_meta("soles") if who.mesh.has_meta("soles") else _scan(who, on)
		var seen: Dictionary = _soles[key]
		if seen: return seen
	return out


static func _scan(who: MeshInstance3D, on: Skeleton3D) -> Dictionary:
	var sets := []
	for s in who.mesh.get_surface_count():
		var binds := {}
		for i in who.skin.get_bind_count():
			var bone := who.skin.get_bind_bone(i)
			if bone < 0: bone = on.find_bone(who.skin.get_bind_name(i))
			if bone < 0 or on.get_bone_name(bone) not in SHOES: continue
			var rest := on.get_bone_global_rest(bone)
			binds[i] = [on.get_bone_name(bone), rest * who.skin.get_bind_pose(i), rest.origin]
		sets.append([who.mesh.surface_get_arrays(s), binds, who.has_meta("garment")])
	return read(sets)


## The soles in the corners of a body, each set as [arrays of a surface, what hangs on a shoe as {index: [bone, from the corners as drawn to rest, the joint]},
## whether the colours say what is shoe]. It may run beside the game, several at once, so every line of it knows its types.
static func read(sets: Array) -> Dictionary:
	var box := AABB()
	var any := false
	# Every shoe as its two bones see it at rest: bone -> points, and triangles that lie wholly on one of them.
	var shoes := {}
	var faces := {}
	for bone: String in SHOES:
		shoes[bone] = PackedVector3Array()
		faces[bone] = PackedVector3Array()
	for one: Array in sets:
		var arrays: Array = one[0]
		var binds: Dictionary = one[1]
		var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_BONES] is not PackedInt32Array or binds.is_empty(): continue
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		@warning_ignore("integer_division")
		var each: int = bones.size() / places.size()
		# Garments that tag parts in vertex colour blue say what is shoe and sole. A trouser hem that hangs behind the heel is neither.
		var parts := PackedColorArray()
		var told: bool = one[2]
		if told and arrays[Mesh.ARRAY_COLOR] is PackedColorArray: parts = arrays[Mesh.ARRAY_COLOR]
		# Which bone has most of a point, and where that is.
		var whose := PackedStringArray()
		var where := PackedVector3Array()
		whose.resize(places.size())
		where.resize(places.size())
		for v: int in places.size():
			if not parts.is_empty():
				var part: int = roundi(parts[v].b * 10.0)
				if part != 2 and part != 7: continue
			var best: int = v * each
			for k: int in range(v * each + 1, v * each + each): if weights[k] > weights[best]: best = k
			if not binds.has(bones[best]): continue
			var bind: Array = binds[bones[best]]
			var bone: String = bind[0]
			var turn: Transform3D = bind[1]
			var joint: Vector3 = bind[2]
			var at: Vector3 = turn * places[v]
			whose[v] = bone
			where[v] = at - joint
			if at.y < 0.06: shoes[bone].append(at - joint)
			if weights[best] < 0.5 or not bone.begins_with("Left"): continue
			box = box.expand(at) if any else AABB(at, Vector3.ZERO)
			any = true
		if arrays[Mesh.ARRAY_INDEX] is not PackedInt32Array: continue
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for t: int in range(0, index.size(), 3):
			var bone: String = whose[index[t]]
			if bone == "" or whose[index[t + 1]] != bone or whose[index[t + 2]] != bone: continue
			for k: int in 3: faces[bone].append(where[index[t + k]])
	if not any or box.size.z < 0.12: return {}
	var out := {"low": box.position.y, "heel": box.position.z + 0.003, "tip": box.end.z - 0.006}
	for side: String in ["Left", "Right"]:
		var foot := _touches(shoes[side + "Foot"])
		var toes := _touches(shoes[side + "Toes"])
		if foot.is_empty() or toes.is_empty(): continue
		out[side] = [foot, toes, _under(faces[side + "Foot"], foot) + _thin_heel(faces[side + "Foot"]), _under(faces[side + "Toes"], toes)]
	return out


# The few points of a shoe that a level floor can meet when the shoe is pitched or tipped by up to 60 degrees any way.
static func _touches(of: PackedVector3Array) -> PackedVector3Array:
	var best := {}
	for tilt: float in [0.0, 5.0, 14.0, 32.0, 60.0]:
		for turn: int in (1 if tilt == 0.0 else 10):
			var down := Basis(Vector3.UP, turn * TAU / 10.0) * Vector3(sin(deg_to_rad(tilt)), -cos(deg_to_rad(tilt)), 0.0)
			var most := -INF
			var which := -1
			for i: int in of.size():
				var far := down.dot(of[i])
				if far > most:
					most = far
					which = i
			if which >= 0: best[of[which]] = true
	return PackedVector3Array(best.keys())


# How low a shoe is at places 1.6 cm apart along it and at a quarter, half and three quarters of its breadth, arch and all. An edge can lie under any of them.
static func _under(faces: PackedVector3Array, rim: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array(rim)
	if faces.is_empty(): return out
	var box := AABB(faces[0], Vector3.ZERO)
	for p: Vector3 in faces: box = box.expand(p)
	var long := maxi(2, ceili(box.size.z / 0.016))
	var lows := {}
	for t: int in range(0, faces.size(), 3):
		var a := Vector2(faces[t].x, faces[t].z)
		var b := Vector2(faces[t + 1].x, faces[t + 1].z) - a
		var c := Vector2(faces[t + 2].x, faces[t + 2].z) - a
		var area := b.cross(c)
		if absf(area) < 1e-9: continue
		var from := ceili((a.y + minf(0.0, minf(b.y, c.y)) - box.position.z) / box.size.z * long)
		var to := floori((a.y + maxf(0.0, maxf(b.y, c.y)) - box.position.z) / box.size.z * long)
		for n: int in range(from, to + 1):
			for lane: int in 3:
				var p := Vector2(box.position.x + box.size.x * (0.25 + 0.25 * lane), box.position.z + box.size.z * n / long) - a
				var u := p.cross(c) / area
				var v := b.cross(p) / area
				if u < -0.001 or v < -0.001 or u + v > 1.001: continue
				var y := faces[t].y * (1.0 - u - v) + faces[t + 1].y * u + faces[t + 2].y * v
				var low: Vector3 = lows.get([n, lane], Vector3.INF)
				if low.y > y: lows[[n, lane]] = Vector3(p.x + a.x, y, p.y + a.y)
	for p: Vector3 in lows.values(): out.append(p)
	return out


# A heel of less than two centimetres slips between those places, and on a stair its front edge would be in the edge. So its rim counts as well. Flat shoes have none.
static func _thin_heel(faces: PackedVector3Array) -> PackedVector3Array:
	if faces.is_empty(): return PackedVector3Array()
	var box := AABB(faces[0], Vector3.ZERO)
	for p: Vector3 in faces: box = box.expand(p)
	var rim := {}
	for p: Vector3 in faces: if p.y < box.position.y + 0.006 and p.z < box.position.z + 0.04: rim[p] = true
	var out := PackedVector3Array(rim.keys())
	var tip := AABB(out[0], Vector3.ZERO) if out else AABB(Vector3.ZERO, Vector3.ONE)
	for p: Vector3 in out: tip = tip.expand(p)
	return out if tip.size.z < 0.02 and tip.size.x < 0.03 else PackedVector3Array()


## Forgets where the shoes stood: after a jump in place, a car, a chair.
func reset() -> void:
	_at = Vector3.INF
	_lag = 0.0
	drop = 0.0
	sunk = 0.0
	for leg in legs:
		leg.down = false
		leg.going = -1.0
		leg.offset = Vector3.ZERO
		leg.turn = 0.0
		leg.ease_y = 0.0
		_aside(leg, Vector3.ZERO, 0.0)
		leg.gap = 0.0
		leg.falls = 0.0
		leg.lifts = 0.0
		leg.over = 0.0
		leg.began = 0.0
		leg.holds = -1
		leg.prints.clear()
		leg.last = Vector3.INF
		leg.felt = Vector3.INF
		leg.spread = 0.0


# --- what a walk does

static func _key(clip: Animation, on: Skeleton3D) -> String: return "%d %s" % [clip.get_instance_id(), on.get_bone_global_rest(on.find_bone("LeftFoot"))]


## Whether gait() has looked at this clip on these legs already. It takes some milliseconds the first time.
static func knows(clip: Animation, on: Skeleton3D) -> bool: return _gaits.has(_key(clip, on))


## When each foot carries weight in a clip that walks on the spot, where it lands and how fast the body should go: {"speed", "stride", "legs": [{"from", "to",
## "land"}]}. Shares of the clip, `to` may be over 1.
static func gait(clip: Animation, on: Skeleton3D) -> Dictionary:
	var key := _key(clip, on)
	if _gaits.has(key): return _gaits[key]
	var feet = new(on)
	const N := 96
	var tracks := {}
	for t in clip.get_track_count(): tracks[[String(clip.track_get_path(t).get_concatenated_subnames()), clip.track_get_type(t)]] = t
	var lows := [[], []]
	var ankles := [[], []]
	for n in N:
		var time := clip.length * n / N
		for i in 2:
			var leg: Leg = feet.legs[i]
			var at := Transform3D.IDENTITY
			for bone in [feet.hips, leg.hip, leg.shin, leg.foot, leg.toe]:
				var local := on.get_bone_rest(bone)
				var name := on.get_bone_name(bone)
				if tracks.has([name, Animation.TYPE_ROTATION_3D]): local.basis = Basis(clip.rotation_track_interpolate(tracks[[name, Animation.TYPE_ROTATION_3D]], time))
				if tracks.has([name, Animation.TYPE_POSITION_3D]): local.origin = clip.position_track_interpolate(tracks[[name, Animation.TYPE_POSITION_3D]], time) * on.motion_scale
				at = at * local
				if bone == leg.foot:
					ankles[i].append(at)
			var foot: Transform3D = ankles[i][n]
			var turn: Basis = foot.basis.orthonormalized() * leg.rests[2]
			var low := [foot.origin + turn * leg.points[0], foot.origin + turn * leg.points[1], at.origin + at.basis.orthonormalized() * leg.rests[3] * leg.tip]
			lows[i].append(low)
	var speed: float = clip.get_meta("speed", 1.4)
	var out := {"speed": speed, "stride": speed * clip.length, "legs": []}
	for i in 2:
		var least := INF
		for low in lows[i]: least = minf(least, minf(low[0].y, minf(low[1].y, low[2].y)))
		var holds := []
		for n in N:
			var k := 0
			for j in 3: if lows[i][n][j].y < lows[i][n][k].y: k = j
			var goes: Vector3 = (lows[i][(n + 1) % N][k] - lows[i][(n + N - 1) % N][k]) * N / (2.0 * clip.length)
			holds.append(lows[i][n][k].y < least + 0.05 and absf(goes.z + speed) < 0.6 * speed)
		# The longest stretch, over gaps of a picture or two.
		var best := [0, 0]
		for n in N:
			if not holds[n] or holds[(n + N - 1) % N]: continue
			var long := 0
			while long < N and (holds[(n + long) % N] or holds[(n + long + 1) % N] or holds[(n + long + 2) % N]): long += 1
			if long > best[1]: best = [n, long]
		var from: int = best[0]
		# A shoe that comes down heel first lies farther ahead once it is flat.
		var first: Array = lows[i][from]
		var k := 0 if first[0].y < first[1].y else 1
		var rolls: float = first[k].z - feet.legs[i].points[k].z - ankles[i][from].origin.z
		out.legs.append({"from": float(from) / N, "to": float(from + best[1]) / N, "land": ankles[i][from].origin, "low": least, "rolls": rolls})
	_gaits[key] = out
	return out


## Where a clip has both ankles at its start, in the space of the figure, for step()'s `stand`.
static func standing(clip: Animation, on: Skeleton3D) -> Array:
	var key := "stand %d %s" % [clip.get_instance_id(), on.get_bone_global_rest(on.find_bone("LeftFoot"))]
	if _gaits.has(key): return _gaits[key]
	var out := []
	for side in ["Left", "Right"]:
		var at := Transform3D.IDENTITY
		for bone in ["Hips", side + "UpperLeg", side + "LowerLeg", side + "Foot"]:
			var local := on.get_bone_rest(on.find_bone(bone))
			for t in clip.get_track_count():
				if String(clip.track_get_path(t).get_concatenated_subnames()) != bone: continue
				if clip.track_get_type(t) == Animation.TYPE_ROTATION_3D: local.basis = Basis(clip.rotation_track_interpolate(t, 0.0))
				if clip.track_get_type(t) == Animation.TYPE_POSITION_3D: local.origin = clip.position_track_interpolate(t, 0.0) * on.motion_scale
			at = at * local
		out.append(at.origin)
	_gaits[key] = out
	return out


## Whether a leg carries at that share of the clip, and how far it is through the swing if not.
static func carries(row: Dictionary, phase: float) -> float:
	var u := fposmod(phase - row.from, 1.0)
	var long: float = row.to - row.from
	return -1.0 if u < long else (u - long) / (1.0 - long)


# --- one frame

## `at` is where the figure stands, unscaled, `velocity` is that of the body in the world. `how` may hold
##   gait, phase, stretch   a walk, the share of its clip shown now and how long its steps are drawn, 1 as recorded
##   way                    radians from the front to where it goes, for a walk to the side
##   stand                  two ankles in the space of the figure, level, in place of those of the clip
##   raised                 metres by which the hips were moved up from where the clip has them, which is no lifting of a foot
##   air                    true for somebody who jumps, hangs or flies: the feet are the clip's
##   joining                remaining share of the distant clip, 1 on the first picture after changing over
func step(dt: float, at: Transform3D, floor_at := Callable(), velocity := Vector3.ZERO, how := {}) -> void:
	if dt <= 0.0 or legs.is_empty() or legs[0].toe < 0: return
	var to_world := rig.global_transform
	var to_rig := to_world.affine_inverse()
	var walks: Dictionary = how.get("gait", {})
	velocity.y = 0.0
	var far := ((at.origin - _at) * Vector3(1, 0, 1)).length() if _at.is_finite() else INF
	var fresh := far > maxf(0.8, velocity.length() * dt * 1.5 + 0.1)
	if fresh: reset()
	else:
		# The ground under the body has a step in it. The hips follow it in a moment and not at once.
		var jump := at.origin.y - _at.y
		if absf(jump) > far * 0.7 + 0.012 and absf(jump) < 0.5: _lag -= jump
		_lag *= exp(-11.0 * dt)
	var heads := _yaw(at.basis)
	_spins = 0.0 if fresh else lerpf(_spins, wrapf(heads - _heads, -PI, PI) / dt, 1.0 - exp(-20.0 * dt))
	_heads = heads
	_at = at.origin
	_still = 0.0 if velocity.length() > 0.08 or absf(_spins) > 0.1 else _still + dt
	var above := rig.get_bone_global_pose(hips)
	var stretch: float = how.get("stretch", 1.0)
	var way := Basis(Vector3.UP, how.get("way", 0.0))
	var worlds := []
	for i in 2:
		var leg := legs[i]
		var foot := rig.get_bone_global_pose(leg.foot)
		var toe := rig.get_bone_global_pose(leg.toe)
		leg.ankle = foot.origin
		if walks:
			var under := rig.get_bone_global_pose(leg.hip).origin
			leg.ankle = _drawn(foot.origin, under, stretch, way)
		elif how.has("stand") and how.stand[i] != null:
			leg.ankle = Vector3(how.stand[i].x, foot.origin.y if how.stand[i].y < 0.0 else how.stand[i].y, how.stand[i].z)
		worlds.append([(to_world.basis * foot.basis).orthonormalized() * leg.rests[2], (to_world.basis * toe.basis).orthonormalized() * leg.rests[3]])
	var shows := []
	var hangs := false
	var lowest := INF
	for i in 2:
		var leg := legs[i]
		var goal := to_world * leg.ankle - Vector3(0, how.get("raised", 0.0), 0)
		var turned: Basis = worlds[i][0]
		var height := goal.y - at.origin.y
		# How high the clip has the sole over its own floor.
		var low := INF
		for p in leg.points: low = minf(low, height + (turned * p).y)
		lowest = minf(lowest, low)
		if how.get("air", false):
			leg.down = false
			leg.going = -1.0
			leg.offset = Vector3.ZERO
			leg.turn = 0.0
			leg.gap = low
			leg.holds = -1
			leg.prints.clear()
			leg.last = goal
			hangs = true
			shows.append([goal, turned, worlds[i][1]])
			continue
		var flat := _flat(leg, goal, turned, floor_at, at.origin.y)
		turned = flat * turned
		if walks: _walk(leg, legs[1 - i], dt, at, to_world, goal, turned, low, floor_at, velocity, walks.legs[i], how, stretch, way)
		else: _stand(leg, legs[1 - i], dt, goal, turned, low, at, floor_at, velocity)
		shows.append(_place(leg, dt, goal, turned, flat * (worlds[i][1] as Basis), low, at, floor_at, how.phase if walks else -1.0, walks.legs[i] if walks else {}))
	var deep := clampf(-lowest, 0.0, sunk_most)
	sunk = deep if fresh else sunk + (deep - sunk) * (1.0 - exp(-(9.0 if deep > sunk else 0.8) * dt))
	# The hips come down for whichever leg would be too short, and go up again slowly.
	var need := 0.0
	for i in (0 if hangs else 2):
		# They begin to before that foot is down, or they would fall by half a stair in one picture.
		var share := 1.0 if legs[i].down else maxf(1.0 - smoothstep(0.02, 0.16, legs[i].gap), smoothstep(0.55, 0.95, carries(walks.legs[i], how.phase)) if walks else 0.0)
		if share <= 0.0: continue
		var from := to_world * rig.get_bone_global_pose(legs[i].hip).origin + Vector3.UP * (_lag + sunk)
		var d: Vector3 = from - shows[i][0]
		var reach := (legs[i].upper + legs[i].lower) * STRAIGHT
		need = maxf(need, share * (d.y - sqrt(maxf(0.0, reach * reach - d.x * d.x - d.z * d.z))))
	drop = clampf(need, maxf(0.0, drop - dt * 0.9), drop_most) if not fresh else clampf(need, 0.0, drop_most)
	var moved := to_rig.basis * Vector3.UP * (_lag + sunk - drop)
	# Ease only heights. Keep the planted shoe fixed in XZ, and clear the
	# ground normally as soon as a foot starts to swing.
	if how.has("joining"):
		moved *= 1.0 - how.joining
		for i in 2:
			if not legs[i].down and how.joining < 1.0: continue
			var clip := to_world * legs[i].ankle
			shows[i][0].y = lerpf(shows[i][0].y, clip.y, how.joining)
	var parent := rig.get_bone_parent(hips)
	var up := rig.get_bone_global_pose(parent).basis.inverse() * moved if parent >= 0 else moved
	rig.set_bone_pose_position(hips, rig.get_bone_pose_position(hips) + up)
	above.origin += moved
	for i in 2: _bend(legs[i], above, to_rig, to_world, shows[i])


# A walk drawn out or shortened, and turned to where it goes: the foot keeps its beat and its height.
static func _drawn(ankle: Vector3, under: Vector3, stretch: float, way: Basis) -> Vector3:
	var from := Vector3(0, 0, ankle.z - under.z) * stretch
	from = way * from
	return Vector3(ankle.x + from.x, ankle.y, under.z + from.z)


static func _height(floor_at: Callable, p: Vector3, usual: float) -> float:
	if not floor_at.is_valid(): return usual
	var y: float = floor_at.call(p)
	return usual if not is_finite(y) or absf(y - usual) > STEP_MOST else y


static func _yaw(of: Basis) -> float: return atan2(of.z.x, of.z.z)


# While a walk carries a foot, that foot is held where it came down.
func _walk(leg: Leg, other: Leg, dt: float, at: Transform3D, to_world: Transform3D, goal: Vector3, turned: Basis, low: float, floor_at: Callable, velocity: Vector3, row: Dictionary, how: Dictionary, stretch: float, way: Basis) -> void:
	var swing := carries(row, how.phase)
	leg.going = -1.0
	leg.aside = Vector3.ZERO
	# On stairs a foot may have to look for its place a moment longer. Whoever walks waits for it on the other one.
	if leg.down and swing >= 0.0 and swing < 0.13 and not other.down and row.to - row.from > 0.5: swing = -1.0
	# It has come down as soon as it touches, even if the clip would carry it a little farther.
	# Half a shoe on a stair is no stand: such a foot stays up for a moment more and goes to where all of it has room.
	var late := swing < 0.0 and not leg.down and low < 0.05 and fposmod(how.phase - row.from, 1.0) < 0.35 and not _level(leg, goal, turned, floor_at, at.origin.y)
	# A foot that was still in the air when the walk began has to come down first.
	if swing < 0.0 and not late and (leg.down or low < 0.05 and leg.gap < 0.03) or swing > 0.82 and (leg.down or leg.gap + leg.falls < 0.010 and _level(leg, goal, turned, floor_at, at.origin.y)):
		if not leg.down: _set_down(leg, turned)
		_hold(leg, goal, turned)
		return
	if leg.down:
		leg.down = false
		leg.left_ground = leg.ground
		leg.shift = 0.0
		leg.land = Vector3.INF
		leg.began = minf(maxf(0.0, swing), 0.8)
	if swing < 0.0: swing = 1.0
	# Where it will come down, and how high the ground is there. A shoe goes wholly up onto a kerb or stays wholly below it.
	var ahead := velocity.normalized()
	var under := rig.get_bone_global_pose(leg.hip).origin
	var spot: Vector3 = goal if late else to_world * _drawn(row.land, under, stretch, way) + ahead * (1.0 - swing) * (1.0 - (row.to - row.from)) * how.gait.stride * stretch
	leg.land = spot
	if late: leg.shift = leg.offset.dot(ahead)
	# The body will be over this ground then, and the next foot goes one stair down and not two.
	var least := _height(floor_at, at.origin + ahead * (1.0 - swing) * (1.0 - (row.to - row.from)) * how.gait.stride * stretch, at.origin.y) - 0.24
	leg.shift = _whole(leg, spot + ahead * (_lies(leg, turned) if late else float(row.rolls)), turned, ahead, floor_at, at.origin.y, leg.shift, leg.shift if late else 0.0, least)
	var there := _height(floor_at, spot + ahead * leg.shift, at.origin.y)
	var rises := there > leg.left_ground
	var done := clampf((swing - leg.began) / (1.0 - leg.began), 0.0, 1.0)
	leg.ground = lerpf(leg.left_ground, there, smoothstep(0.0, 0.55, done) if rises else smoothstep(0.35, 1.0, done))
	if absf(there - leg.left_ground) > 0.05: leg.ground += 0.045 * sin(PI * done)
	var want := ahead * leg.shift * smoothstep(0.0, 0.8, done)
	var quick := 9.0 if absf(there - leg.left_ground) < EDGE else 28.0
	if there < leg.left_ground - EDGE and not late:
		# Down a stair the shoe is out over its place before it comes down, or the heel would still be over the edge.
		want += ahead * (spot - goal).dot(ahead) * smoothstep(0.25, 0.72, done)
	# As long as it still brushes the ground it does not slip sideways to where the clip has it.
	var clear := smoothstep(0.0, 0.10, done)
	leg.offset = want + (leg.offset - want) * exp(-quick * clear * dt)
	leg.offset = leg.offset.move_toward(want, dt * (1.4 if late else 0.25) * clear)
	leg.turn = move_toward(leg.turn * exp(-9.0 * clear * dt), 0.0, dt * 0.3 * clear)


# With an edge under it a shoe comes down flat and not heel first, or the middle of it would be in the edge.
func _flat(leg: Leg, goal: Vector3, turned: Basis, floor_at: Callable, usual: float) -> Basis:
	var along := turned * (leg.points[1] - leg.points[0])
	if not floor_at.is_valid() or along.y <= 0.0 or leg.gap > 0.12: return Basis.IDENTITY
	var spun := Basis(Vector3.UP, leg.turn)
	var ankle := goal + leg.offset
	var over := absf(_height(floor_at, ankle + spun * turned * leg.points[0], usual) - _height(floor_at, ankle + spun * turned * leg.points[1], usual)) > EDGE
	leg.over = move_toward(leg.over, float(over), 0.2) if not leg.down else leg.over
	return Basis(Quaternion.IDENTITY.slerp(Quaternion(along.normalized(), (along * Vector3(1, 0, 1)).normalized()), leg.over * (1.0 - smoothstep(0.02, 0.12, leg.gap))))


# How far ahead of where it is now an ankle will be once the shoe has gone flat over the part that touches first.
static func _lies(leg: Leg, turned: Basis) -> float:
	var k := 0 if (turned * leg.points[0]).y < (turned * leg.points[1]).y else 1
	return (turned * leg.points[k] * Vector3(1, 0, 1)).dot((turned.z * Vector3(1, 0, 1)).normalized()) - leg.points[k].z


# Whether all of a shoe would stand on one height there.
func _level(leg: Leg, goal: Vector3, turned: Basis, floor_at: Callable, usual: float) -> bool:
	return not floor_at.is_valid() or _fits(leg, goal + leg.offset + (Basis(Vector3.UP, leg.turn) * turned.z * Vector3(1, 0, 1)).normalized() * _lies(leg, turned), Basis(Vector3.UP, leg.turn + _yaw(turned)), floor_at, usual, 0.014)


# The arch and the ball of a shoe have to be on the highest of what is under it. A heel over the edge of a stair is how people climb, and toes over it how they come
# down, but no part may be in the next one. `room` is left before and behind.
static func _fits(leg: Leg, ankle: Vector3, flat: Basis, floor_at: Callable, usual: float, room: float) -> bool:
	var mid := EDGE + minf(_height(floor_at, ankle + flat * leg.points[0].lerp(leg.points[1], 0.45), usual), _height(floor_at, ankle + flat * leg.points[0].lerp(leg.points[1], 1.07), usual))
	return _height(floor_at, ankle + flat * (leg.points[0] - Vector3(0, 0, room + 0.015)), usual) < mid and _height(floor_at, ankle + flat * (leg.joint + Vector3(0, 0, leg.tip.z + room)), usual) < mid


# How far along `ahead` a shoe has to land beside `spot` to have one height under all of it, no lower than `least`.
func _whole(leg: Leg, spot: Vector3, turned: Basis, ahead: Vector3, floor_at: Callable, usual: float, last: float, near := 0.0, least := -INF) -> float:
	if not floor_at.is_valid() or ahead == Vector3.ZERO: return 0.0
	var flat := Basis(Vector3.UP, _yaw(turned))
	var good := func(by: float, room: float) -> bool: return _height(floor_at, spot + ahead * by, usual) > least and _fits(leg, spot + ahead * by, flat, floor_at, usual, room)
	if good.call(last, 0.018): return last
	for n in 18:
		for by: float in [near + n * 0.018, near - n * 0.018]:
			if good.call(by, 0.024): return by
	return last


static func _aside(leg: Leg, ahead: Vector3, by: float) -> void:
	leg.shift = by
	leg.aside = ahead * Vector3(1, 0, 1) * by


# Standing, the feet stay where they are until the body is no longer over them. Then the worse one goes after it, one at a time.
func _stand(leg: Leg, other: Leg, dt: float, goal: Vector3, turned: Basis, low: float, at: Transform3D, floor_at: Callable, velocity: Vector3) -> void:
	var fast := velocity.length()
	if leg.going >= 0.0:
		var long := lerpf(0.30, 0.17, maxf(smoothstep(0.3, 3.0, fast), smoothstep(0.8, 4.0, absf(_spins))))
		# The other one is being left behind.
		if other.down: long *= 1.0 - 0.35 * smoothstep(0.2, 0.4, other.offset.length())
		leg.going = minf(1.0, leg.going + dt / long)
		var lead := velocity * long * (1.0 - leg.going + 0.55)
		var ahead := lead.normalized() if fast > 0.1 else at.basis.z
		var spot := goal + lead
		_aside(leg, ahead, _whole(leg, spot, turned, ahead, floor_at, at.origin.y, leg.shift))
		var to := spot + ahead * leg.shift
		var share := smoothstep(0.0, 1.0, leg.going)
		var now := leg.from.lerp(to, share)
		leg.offset = (now - goal) * Vector3(1, 0, 1)
		leg.turn = lerpf(wrapf(leg.from_turn - _yaw(turned), -PI, PI), clampf(_spins * long * 0.6, -0.5, 0.5), share)
		var there := _height(floor_at, to, at.origin.y)
		leg.ground = lerpf(leg.left_ground, there, smoothstep(0.0, 0.6, leg.going) if there > leg.left_ground else smoothstep(0.3, 1.0, leg.going))
		var big := clampf(((to - leg.from) * Vector3(1, 0, 1)).length() / 0.22, 0.45, 1.0)
		leg.lifts = (0.055 * big + (0.05 if absf(there - leg.left_ground) > 0.05 else 0.0)) * sin(PI * pow(leg.going, 0.7))
		leg.ground += leg.lifts
		if leg.going < 1.0: return
		leg.going = -1.0
		_set_down(leg, turned)
		return
	# A knee or a kick, or a leap that no step could follow: the clip has the foot.
	if low > (0.05 if leg.down else 0.03) or fast > 4.6:
		if leg.down: leg.left_ground = leg.ground
		leg.down = false
		leg.ground = move_toward(leg.ground, _height(floor_at, goal + leg.offset, at.origin.y), dt * 1.5)
		leg.offset *= exp(-10.0 * dt)
		leg.turn *= exp(-10.0 * dt)
		return
	if not leg.down:
		# Nobody stands with half a shoe on a kerb.
		if not leg.last.is_finite(): _aside(leg, at.basis.z, _whole(leg, goal, turned, at.basis.z, floor_at, at.origin.y, 0.0))
		leg.offset += leg.aside if not leg.last.is_finite() else Vector3.ZERO
		_set_down(leg, turned)
	_hold(leg, goal, turned)
	# Beside its place because of an edge it is where it should be.
	var off := (leg.offset - leg.aside).length()
	var twist := absf(leg.turn)
	var calm := smoothstep(0.15, 0.5, _still)
	var bad := maxf(off / lerpf(0.11, 0.035, calm), twist / lerpf(0.5, 0.16, calm))
	var worse := maxf((other.offset - other.aside).length() / 0.11, absf(other.turn) / 0.5)
	if bad > 1.0 and (other.going < 0.0 or bad > 3.0 and other.going > 0.88) and (other.down or bad > 3.0 and fast > 2.0) and (off / 0.11 + twist / 0.5 >= worse * 0.98):
		leg.going = 0.0
		leg.down = false
		leg.from = goal + leg.offset
		leg.from_turn = _yaw(turned) + leg.turn
		leg.left_ground = leg.ground
		leg.shift = 0.0
		# After a sudden stop the foot is so far behind that the leg pulls it along. Its toes are off the ground at once.
		leg.lifts = 0.02 * smoothstep(0.5, 0.62, off)


func _set_down(leg: Leg, turned: Basis) -> void:
	leg.down = true
	leg.yaw = _yaw(turned) + leg.turn
	leg.holds = -1


# The shoe stays as it was turned and about where it was. _place() then holds the very point of the sole that touches.
func _hold(leg: Leg, goal: Vector3, turned: Basis) -> void:
	leg.turn = clampf(wrapf(leg.yaw - _yaw(turned), -PI, PI), -1.15, 1.15)
	if leg.holds >= 0: leg.offset = (leg.last - goal) * Vector3(1, 0, 1)


# Height and tilt: [ankle, turn of the shoe, turn of the toes], all in the world.
func _place(leg: Leg, dt: float, goal: Vector3, turned: Basis, toes: Basis, low: float, at: Transform3D, floor_at: Callable, phase: float, row: Dictionary) -> Array:
	var spun := Basis(Vector3.UP, leg.turn)
	var foot := spun * turned
	toes = spun * toes
	var ankle := goal + leg.offset
	var usual := at.origin.y
	var heel := _height(floor_at, ankle + foot * (leg.points[0] - Vector3(0, 0, 0.012)), usual)
	var ball_at := ankle + foot * leg.points[1]
	var ball := _height(floor_at, ball_at, usual)
	# The back of a shoe is behind its heel while the toes are up.
	if not leg.down: heel = maxf(heel, _height(floor_at, ankle + foot * (leg.points[0] + Vector3(0, 0.05, -0.015)), usual))
	var step_ := absf(ball - heel) > EDGE
	# There may be one under the toes alone.
	var ahead_ := (foot * (leg.points[1] - leg.points[0])) * Vector3(1, 0, 1)
	var long := maxf(ahead_.length(), 0.05)
	ahead_ = ahead_.normalized() if ahead_.length() > 0.001 else at.basis.z
	var side := ahead_.cross(Vector3.UP)
	# A shoe that stands has the same ground under it as in the last picture.
	if floor_at.is_valid() and not (leg.down and ahead_.dot(leg.felt_way) > 0.9999 and Vector3(ball_at.x, ball, ball_at.z).distance_squared_to(leg.felt) < 1e-6):
		leg.felt = Vector3(ball_at.x, ball, ball_at.z)
		leg.felt_way = ahead_
		leg.felt_tip = _height(floor_at, ball_at + toes * (leg.tip + Vector3(0, 0, 0.018)), usual)
		leg.felt_beside = _height(floor_at, ball_at + side * 0.06, usual) - _height(floor_at, ball_at - side * 0.06, usual)
	var edge := step_ or floor_at.is_valid() and absf(leg.felt_tip - ball) > EDGE
	# A slope turns the shoe, as far as it is near the ground. An edge does not: the shoe lies on the higher part.
	var near := 1.0 - smoothstep(0.02, 0.12, leg.gap)
	# Metres that the ground rises for each metre along x and z.
	var rises := Vector3.ZERO
	var up := Vector3.UP
	if floor_at.is_valid():
		var beside := leg.felt_beside
		var pitch := atan((ball - heel) / long) if absf(ball - heel) < EDGE + long * 0.35 and absf(ball - heel) < 0.09 else 0.0
		var roll := atan(beside / 0.12) if absf(beside) < 0.06 else 0.0
		pitch = clampf(pitch, -0.5, 0.5)
		roll = clampf(roll, -0.35, 0.35)
		if pitch != 0.0 or roll != 0.0:
			var lean := Basis(side, pitch * near) * Basis(ahead_, -roll * near)
			foot = lean * foot
			toes = lean * toes
			up = Basis(side, pitch) * Basis(ahead_, -roll) * Vector3.UP
		if not step_: rises = ahead_ * tan(pitch) + side * tan(roll)
	# The clip tips a shoe onto its side as it was recorded, on another shoe. Whoever puts weight on it lays it flat across.
	foot = Basis(Quaternion.IDENTITY.slerp(Quaternion(foot.x, foot.x.slide(up).normalized()), near)) * foot
	toes = Basis(Quaternion.IDENTITY.slerp(Quaternion(toes.x, toes.x.slide(up).normalized()), near)) * toes
	# Toes lie on the ground while the heel comes up.
	leg.spread = move_toward(leg.spread, 1.0 if leg.down and leg.on == 1 else 0.0, dt * 12.0)
	toes = Basis(Quaternion.IDENTITY.slerp(Quaternion(toes.z, toes.z.slide(up).normalized()), leg.spread)) * toes
	# How high the ankle has to be for the sole to be on the ground.
	var least := -INF
	for p in Transform3D(foot, Vector3.ZERO) * (leg.grid_foot if edge else leg.sole_foot):
		least = maxf(least, AIR - p.y + (_height(floor_at, ankle + p, usual) if edge else ball + rises.dot(ankle + p - ball_at)))
	if edge: for p in Transform3D(toes, foot * leg.joint) * leg.grid_toes: least = maxf(least, AIR - p.y + _height(floor_at, ankle + p, usual))
	var want: float
	var was := leg.gap
	if leg.down:
		leg.gap = move_toward(leg.gap, 0.0, dt * 1.4)
		want = least + leg.gap
		leg.ground = maxf(heel, ball)
		leg.ease_y = 0.0
	else:
		var free := leg.ground + goal.y - usual + sunk
		var tip_at := ankle + foot * leg.joint + toes * leg.tip
		var before := _height(floor_at, tip_at, usual)
		if row:
			# A swing leaves the ground and comes back to it, however the clip carries the shoe over its own floor, and never scrapes along.
			var swing := maxf(0.0, carries(row, phase))
			var lifts := free - least
			free = least + maxf(lifts, (0.036 if step_ else 0.020) * smoothstep(0.0, 0.12, swing)) * (1.0 - smoothstep(0.74, 1.0, swing))
			free = maxf(free, before + AIR - (tip_at.y - ankle.y) + 0.014 * smoothstep(-0.03, 0.03, swing) * (1.0 - smoothstep(0.7, 0.85, swing)))
		# The toes clear an edge before they come to it.
		var ahead := ((foot * Vector3.BACK) * Vector3(1, 0, 1)).normalized()
		for d: float in [0.0, 0.03, 0.07, 0.13]:
			var there := before if d == 0.0 else _height(floor_at, tip_at + ahead * d, usual)
			if there > leg.left_ground + EDGE and there > maxf(heel, ball): free = maxf(free, lerpf(leg.left_ground, there, 1.0 - maxf(0.0, d - 0.03) / 0.17) + 0.02 - (tip_at.y - ankle.y))
		if edge and before > ball + EDGE: free = maxf(free, least + 0.012)
		free = maxf(free, least + (0.004 + 0.7 * leg.lifts if leg.going >= 0.0 else 0.0))
		if leg.going >= 0.0: free = maxf(free, before + AIR + 0.5 * leg.lifts - (tip_at.y - ankle.y))
		if row and free < least + 0.0065 and not _level(leg, goal, turned, floor_at, usual): free = least + 0.0065
		# Once the heel is past the edge of a stair the next one is far below. A leg lets a foot down, it does not drop it.
		if row and leg.last.is_finite(): free = maxf(free, leg.last.y - DOWN * dt)
		want = free
		leg.gap = want - least
	leg.falls = minf(0.0, leg.gap - was)
	ankle.y = want
	# The toes never go into the ground: they bend up, and if that is not enough the shoe comes up.
	var joint := ankle + foot * leg.joint
	var under := 0.0
	for n in 4:
		under = 0.0
		# Of what lies in front of the joint. Bending lifts nothing else.
		var ahead := 0.0
		var far := 0.05
		for p in Transform3D(toes, joint) * leg.sole_toes:
			var floor_ := ball + rises.dot(p - ball_at)
			if edge or not leg.down:
				# The floor is asked only about what could be in it: this is most of the work of a shoe in the air.
				if p.y >= AIR + maxf(floor_, ball + EDGE): continue
				var there := _height(floor_at, p, usual)
				if absf(there - ball) <= EDGE: floor_ = there
			var lacks := floor_ + AIR - p.y
			if lacks <= 0.0: continue
			under = maxf(under, lacks)
			var off := (p - joint).dot(toes.z)
			if off > 0.02 and lacks > ahead:
				ahead = lacks
				far = off
		if ahead < 0.0003 or n == 3: break
		var across := toes.x.slide(Vector3.UP).normalized()
		toes = Basis(across, -minf(ahead / far, 0.35)) * toes
	if under > 0.0003: ankle.y += under
	leg.last = ankle
	if not leg.down and leg.going != 0.0 and leg.gap > 0.03:
		# Nothing of it touches, and nothing will in the next picture that touched in this one.
		leg.prints.clear()
		return [ankle, foot, toes]
	# The point of the sole that carries stays where it is.
	var spots := Transform3D(foot, Vector3.ZERO) * leg.sole_foot
	var first := spots.size()
	spots.append_array(Transform3D(toes, foot * leg.joint) * leg.sole_toes)
	var airs := PackedFloat32Array()
	var lowest := 0
	for i in spots.size():
		var p := ankle + spots[i]
		airs.append(p.y - (_height(floor_at, p, usual) if edge else ball + rises.dot(p - ball_at)))
		if airs[i] < airs[lowest]: lowest = i
	# In the picture in which a step begins the toes still brush the ground, so they are held once more.
	if leg.down or leg.going == 0.0:
		if leg.holds < 0 or airs[leg.holds] > airs[lowest] + 0.002:
			# Where that point touched already in the last picture it stays, and else where it is now.
			var touched := leg.prints.size() == spots.size() and leg.airs[lowest] < 0.0065
			leg.anchor = leg.prints[lowest] if touched else (leg.anchor - spots[leg.holds] + spots[lowest] if leg.holds >= 0 else ankle + spots[lowest])
			leg.holds = lowest
			leg.on = 1 if lowest >= first or (leg.sole_foot[lowest].z > lerpf(leg.points[0].z, leg.points[1].z, 0.6)) else 0
		var off := (leg.anchor - ankle - spots[leg.holds]) * Vector3(1, 0, 1)
		ankle += off + Vector3.UP * rises.dot(off)
		if edge and off.length() > 0.0005:
			# Going back to its place it may have come over an edge again. It stays on top of that.
			var lacks := 0.0
			for p in spots: lacks = maxf(lacks, _height(floor_at, ankle + p, usual) + AIR - ankle.y - p.y)
			ankle.y += lacks
		leg.offset = (ankle - goal) * Vector3(1, 0, 1)
		if leg.going == 0.0: leg.from = ankle
	leg.last = ankle
	leg.airs = airs
	leg.prints = Transform3D(Basis.IDENTITY, ankle) * spots
	return [ankle, foot, toes]


# Two links from the hip to the ankle, the knee where the clip has it unless the seat gives a pole.
func _bend(leg: Leg, above: Transform3D, to_rig: Transform3D, _to_world: Transform3D, show: Array, knee_side := Vector3.ZERO) -> void:
	var thigh := above * rig.get_bone_pose(leg.hip)
	var shin := thigh * rig.get_bone_pose(leg.shin)
	var foot := shin * rig.get_bone_pose(leg.foot)
	var goal: Vector3 = to_rig * (show[0] as Vector3)
	var a := thigh.origin
	var way := goal - a
	var dist := clampf(way.length(), absf(leg.upper - leg.lower) + 0.01, (leg.upper + leg.lower) * 0.9995)
	way = way.normalized()
	var along := (leg.upper * leg.upper + dist * dist - leg.lower * leg.lower) / (2.0 * dist)
	var turned: Basis = to_rig.basis.orthonormalized() * (show[1] as Basis)
	var pole := (shin.origin - a).slide((foot.origin - a).normalized())
	var front := (Vector3.BACK * 0.02 + turned.z * 0.01) * (1.0 + clampf(0.03 - pole.length(), 0.0, 0.03) * 60.0)
	pole = (pole + front if knee_side == Vector3.ZERO else knee_side).slide(way).normalized()
	var knee := a + way * along + pole * sqrt(maxf(0.0, leg.upper * leg.upper - along * along))
	var end := a + way * dist
	var up := Basis(Quaternion((shin.origin - a).normalized(), (knee - a).normalized())) * thigh.basis
	var low := up * rig.get_bone_pose(leg.shin).basis
	var hangs := (low * rig.get_bone_pose_position(leg.foot)).normalized()
	low = Basis(Quaternion(hangs, (end - knee).normalized())) * low
	var shoe: Basis = turned * (leg.rests[2] as Basis).inverse()
	var tip: Basis = to_rig.basis.orthonormalized() * (show[2] as Basis) * (leg.rests[3] as Basis).inverse()
	rig.set_bone_pose_rotation(leg.hip, (above.basis.inverse() * up).get_rotation_quaternion())
	rig.set_bone_pose_rotation(leg.shin, (up.inverse() * low).get_rotation_quaternion())
	rig.set_bone_pose_rotation(leg.foot, (low.inverse() * shoe).get_rotation_quaternion())
	rig.set_bone_pose_rotation(leg.toe, (shoe.inverse() * tip).get_rotation_quaternion())


## Heel, ball and tip of a shoe in the world as it is drawn now, for tests and shadows. 0 is the left one.
func sole(i: int) -> Array[Vector3]:
	var leg := legs[i]
	var foot := rig.global_transform * rig.get_bone_global_pose(leg.foot)
	var toe := rig.global_transform * rig.get_bone_global_pose(leg.toe)
	var turned: Basis = foot.basis.orthonormalized() * leg.rests[2]
	return [foot.origin + turned * leg.points[0], foot.origin + turned * leg.points[1], toe.origin + toe.basis.orthonormalized() * leg.rests[3] * leg.tip]

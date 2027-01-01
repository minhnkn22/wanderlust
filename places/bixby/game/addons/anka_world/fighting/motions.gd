extends RefCounted
## Bake the hand-authored targets in +Z model space, once per rest skeleton.
const Book := preload("book.gd")
const STAND := {"hip": Vector3(0, -0.07, 0), "turn": -0.55, "lean": 0.10, "twist": 0.10, "L": Vector3(0.10, 1.40, 0.36), "R": Vector3(-0.12, 1.36, 0.22), "le": Vector3(0.5, -1, -0.1), "re": Vector3(-0.6, -1, -0.2),
	"lf": Vector3(0.13, 0.10, 0.25), "rf": Vector3(-0.19, 0.10, -0.25), "fist": 1.0, "nod": 0.0, "tilt": 0.0, "lt": 0.0, "rt": 0.0, "lr": 0.0, "rr": 0.0}
const CORE := ["Pelvis", "Spine", "Spine1", "Spine2", "Neck", "Head"]
const LIMBS := ["Clavicle", "UpperArm", "Forearm", "Hand", "Thigh", "Calf", "Foot"]

var rest := {}
var local := {}
var axes := {}
var paths := {}
var palms := {}
var height := 1.0
var mirror := false
var legs_on_spine := false
var arms_on_neck := false


static func humanoid() -> Dictionary:
	var names := {}
	for i in CORE.size(): names[CORE[i]] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"][i]
	for s in ["L", "R"]:
		var side := "Left" if s == "L" else "Right"
		for i in LIMBS.size():
			names[s + " " + LIMBS[i]] = side + ["Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot"][i]
		for f in 5:
			var finger: String = ["Thumb", "Index", "Middle", "Ring", "Little"][f]
			var joints := ["Metacarpal", "Proximal", "Distal"] if f == 0 else ["Proximal", "Intermediate", "Distal"]
			for j in 3:
				names["%s Finger%d%s" % [s, f, ["", "1", "2"][j]]] = side + finger + joints[j]
	return names


static func rocketbox() -> Dictionary:
	var names := humanoid()
	for key in names: names[key] = "Bip01_" + key.replace(" ", "_")
	return names


static func teach(library: AnimationLibrary, skeleton: Skeleton3D, hands := {}, bone_names := {}, book = null, root: Node = null) -> bool:
	var solver = new()
	if not solver._bind(skeleton, hands, bone_names, root): return false
	if book == null: book = Book.new()
	solver.mirror = book.mirrored
	for id in book.moves:
		var clip: Animation = solver._make(book.moves[id], 60.0, book.contact.get(id, -1.0))
		if book.blend_s.has(id): clip.set_meta("blend_s", book.blend_s[id])
		if library.has_animation(id): library.remove_animation(id)
		library.add_animation(id, clip)
	return true


func _bind(bones: Skeleton3D, hands: Dictionary, names: Dictionary, root: Node) -> bool:
	var required := CORE.duplicate()
	for s in ["L", "R"]:
		for limb in LIMBS: required.append(s + " " + limb)
	var map := names.duplicate()
	for key in required:
		if not map.has(key): map[key] = key
	var path := str(root.get_path_to(bones)) if root else str(bones.name)
	var model := Transform3D.IDENTITY
	var node: Node = bones
	while node and node != root and node is Node3D:
		model = node.transform * model
		if not root: break
		node = node.get_parent()
	if not model.basis.get_scale().is_equal_approx(Vector3.ONE): return false
	for key in map:
		var i := bones.find_bone(map[key])
		if i < 0:
			if key in required: return false
			continue
		var parent := bones.get_bone_parent(i)
		var base := bones.get_bone_global_rest(parent) if parent >= 0 else Transform3D.IDENTITY
		base = model * base
		var bind := bones.get_bone_rest(i)
		local[key] = bind
		axes[key] = base.basis.orthonormalized()
		rest[key] = base.basis * bind.origin
		paths[key] = NodePath(path + ":" + map[key])
	rest.Pelvis = model * bones.get_bone_global_rest(bones.find_bone(map.Pelvis)).origin
	legs_on_spine = bones.get_bone_parent(bones.find_bone(map["L Thigh"])) == bones.find_bone(map.Spine)
	arms_on_neck = bones.get_bone_parent(bones.find_bone(map["L Clavicle"])) == bones.find_bone(map.Neck)
	# The original figures have roughly 0.90 m hips. Scale targets with the rig.
	height = rest.Pelvis.y / 0.90
	if height <= 0.0: return false
	for s in ["L", "R"]:
		for limb in ["Forearm", "Hand", "Calf", "Foot"]:
			if rest[s + " " + limb].length() < 0.02: return false
		if hands.has(s): palms[s] = hands[s].palm
		elif rest.has(s + " Finger1") and rest.has(s + " Finger4"):
			var palm: Vector3 = rest[s + " Finger1"].cross(rest[s + " Finger4"])
			if palm.length_squared() > 1e-10: palms[s] = palm.normalized() * (-1 if s == "L" else 1)
	return true


func _make(move: Array, rate: float, contact: float) -> Animation:
	var a := Animation.new()
	a.length = move[0]
	a.step = 1.0 / rate
	a.loop_mode = Animation.LOOP_LINEAR if move[1] else Animation.LOOP_NONE
	var hips := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(hips, paths.Pelvis)
	var turns := {}
	var frames := ceili(a.length * rate)
	var times := []
	for f in frames + 1: times.append(minf(f / rate, a.length))
	if contact > 0.0: times.insert(times.bsearch(contact), contact)
	for t in times:
		var p := _between(move, t)
		if mirror:
			for pair in [["L", "R"], ["lf", "rf"], ["le", "re"], ["lt", "rt"], ["lr", "rr"]]:
				var swap = p[pair[0]]
				p[pair[0]] = p[pair[1]]
				p[pair[1]] = swap
			for key in ["tilt", "turn", "twist"]: p[key] *= -1.0
			for key in ["hip", "L", "R", "lf", "rf", "le", "re"]: p[key].x *= -1.0
		for key in ["hip", "L", "R", "lf", "rf"]: p[key] *= height
		var out := _solve(p, rest)
		a.position_track_insert_key(hips, t, local.Pelvis.origin + axes.Pelvis.inverse() * p.hip)
		for n in out:
			if not paths.has(n): continue
			if not turns.has(n):
				turns[n] = a.add_track(Animation.TYPE_ROTATION_3D)
				a.track_set_path(turns[n], paths[n])
			# Conjugate the delta through the parent's rest axes before applying the local bind.
			var basis: Basis = axes[n]
			var turn: Basis = basis.transposed() * Basis(out[n]) * basis * local[n].basis
			a.rotation_track_insert_key(turns[n], t, turn.get_rotation_quaternion())
	return a


## Shape-preserving tangents keep the limb moving through intermediate
## keys, but settle to zero at a reversal (for example a fully extended fist).
static func _slope(a: float, b: float) -> float:
	return 2.0 * a * b / (a + b) if a * b > 0.0 else 0.0


static func _tangent(a: Variant, b: Variant) -> Variant:
	if a is Vector3:
		return Vector3(_slope(a.x, b.x), _slope(a.y, b.y), _slope(a.z, b.z))
	return _slope(a, b)


static func _between(move: Array, t: float) -> Dictionary:
	var i := 2
	while i < move.size() - 2 and t > move[i + 1][0]: i += 1
	var a: Array = move[i]
	var b: Array = move[i + 1]
	var prev: Array = move[maxi(2, i - 1)]
	var next: Array = move[mini(move.size() - 1, i + 2)]
	var span: float = b[0] - a[0]
	var u := clampf((t - a[0]) / span, 0.0, 1.0)
	var out := {}
	for key: String in STAND:
		var x: Variant = a[1].get(key, STAND[key])
		var y: Variant = b[1].get(key, STAND[key])
		if x == y:
			out[key] = x
			continue
		var slope: Variant = (y - x) / span
		var left: Variant = (x - prev[1].get(key, STAND[key])) / maxf(0.001, a[0] - prev[0])
		var right: Variant = (next[1].get(key, STAND[key]) - y) / maxf(0.001, next[0] - b[0])
		var carry: Variant = _tangent(left, slope) * (1.0 - u) - _tangent(slope, right) * u
		out[key] = lerp(x, y, smoothstep(0.0, 1.0, u)) + carry * (span * u * (1.0 - u))
	return out


## A frame with y along the limb and the joint's bend towards `pole`.
static func _frame(along: Vector3, pole: Vector3) -> Basis:
	var y := along.normalized()
	var x := y.cross(pole).normalized()
	if x.is_zero_approx(): x = y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized()
	return Basis(x, y, x.cross(y))


## Two bones from `from` to `to`, bent towards the pole: the turns of both.
static func _limb(from: Vector3, to: Vector3, one: Vector3, two: Vector3, pole: Vector3, rest_pole: Vector3) -> Array:
	var a := one.length()
	var b := two.length()
	var d := to - from
	var far := clampf(d.length(), absf(a - b) + 0.01, a + b - 0.004)
	var dir := d.normalized() if not d.is_zero_approx() else Vector3.DOWN
	var side := (pole - dir * pole.dot(dir)).normalized()
	if side.is_zero_approx(): side = _frame(dir, pole).z
	var along := (a * a - b * b + far * far) / (2.0 * far)
	var knee := from + dir * along + side * sqrt(maxf(a * a - along * along, 0.0))
	var end := from + dir * far
	return [_frame(knee - from, side) * _frame(one, rest_pole).transposed(), _frame(end - knee, side) * _frame(two, rest_pole).transposed()]


func _solve(p: Dictionary, rest: Dictionary) -> Dictionary:
	var out := {}
	var pelvis := Basis(Vector3.UP, p.turn) * Basis(Vector3.RIGHT, p.lean * 0.35)
	var hip: Vector3 = rest.Pelvis + p.hip
	out.Pelvis = pelvis.get_rotation_quaternion()
	# The chest turns and bends a third at each joint. The lean is forward whichever way the hips look.
	var ahead := (pelvis.inverse() * Vector3.RIGHT).normalized()
	var bend := Basis(Vector3.UP, p.twist / 3.0) * Basis(ahead, p.lean * 0.65 / 3.0)
	var at := hip
	var b := pelvis
	for n: String in ["Spine", "Spine1", "Spine2"]:
		at += b * (rest[n] as Vector3)
		b = b * bend
		out[n] = bend.get_rotation_quaternion()
	var chest := b
	# The face stays on whoever is fought.
	var look := Basis(Vector3.RIGHT, p.lean * 0.25 + p.nod) * Basis(Vector3.BACK, p.tilt)
	var neck := Basis(chest.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), 0.5))
	out.Neck = (chest.inverse() * neck).get_rotation_quaternion()
	out.Head = (neck.inverse() * look).get_rotation_quaternion()
	# How far he stands side on, as a fighter does, and how far he has spun beyond that.
	var stance := -1.0 if mirror else 1.0
	var aside := clampf(-wrapf(p.turn * stance, -PI, PI) / 0.55, 0.0, 1.0)
	var along_with: float = (p.turn + 0.55 * stance) * smoothstep(0.7, 1.3, absf(p.turn + 0.55 * stance))
	for s: String in ["L", "R"]:
		var mine := 1.0 if s == "L" else -1.0
		var collar := neck if arms_on_neck else chest
		var base: Vector3 = at + chest * rest.Neck if arms_on_neck else at
		var clav: Vector3 = base + collar * (rest[s + " Clavicle"] as Vector3)
		var shoulder: Vector3 = clav + collar * (rest[s + " UpperArm"] as Vector3)
		var upper: Vector3 = rest[s + " Forearm"]
		var lower: Vector3 = rest[s + " Hand"]
		var pole := upper.slide((upper + lower).normalized())
		var arm := _limb(shoulder, p[s], upper, lower, p[s.to_lower() + "e"], pole if pole.length() > 0.001 else Vector3.FORWARD)
		# In model space the elbow hinge points into a neutral left palm.
		# Roll the forearm about its length, keeping the middle knuckle in line.
		var fore: Vector3 = (arm[1] * lower).normalized()
		var hinge: Vector3 = (arm[0] * upper).cross(fore).normalized()
		var roll: float = -mine * p[s.to_lower() + "r"]
		var hand: Basis = Basis(fore, roll) * arm[1]
		if palms.has(s) and rest.has(s + " Finger2"):
			var target := _frame(fore, (hinge * mine).rotated(fore, roll))
			arm[1] = target * _frame(lower, palms[s]).transposed()
			hand = target * _frame(rest[s + " Finger2"], palms[s]).transposed()
		else: arm[1] = hand
		out[s + " UpperArm"] = (collar.inverse() * (arm[0] as Basis)).get_rotation_quaternion()
		out[s + " Forearm"] = ((arm[0] as Basis).inverse() * (arm[1] as Basis)).get_rotation_quaternion()
		out[s + " Hand"] = ((arm[1] as Basis).inverse() * hand).get_rotation_quaternion()
		var hang := Quaternion.IDENTITY.slerp((arm[1] as Basis).get_rotation_quaternion().inverse(), 0.75)
		out["Sleeve " + s] = hang
		out["Cuff " + s] = Quaternion.IDENTITY.slerp(hang, 0.5)
		# Fingers bend towards the palm, wherever this hand has it.
		if palms.has(s) and rest.has(s + " Finger2"):
			var along := (rest[s + " Finger2"] as Vector3).normalized()
			var into: Vector3 = palms[s] - along * (palms[s] as Vector3).dot(along)
			var fold := along.cross(into).normalized()
			for f in range(1, 5):
				for j in 3: out["%s Finger%d%s" % [s, f, ["", "1", "2"][j]]] = Quaternion(fold, [1.18, 1.36, 0.73][j] * p.fist)
			out[s + " Finger0"] = Quaternion(fold, 0.35 * p.fist)
			out[s + " Finger01"] = Quaternion(fold, 0.55 * p.fist)
			out[s + " Finger02"] = Quaternion(fold, 0.65 * p.fist)
		var leg_root := pelvis * bend if legs_on_spine else pelvis
		var waist: Vector3 = hip + pelvis * rest.Spine if legs_on_spine else hip
		var thigh: Vector3 = waist + leg_root * (rest[s + " Thigh"] as Vector3)
		var foot: Vector3 = p[s.to_lower() + "f"]
		# The knee looks where the hips look, and up as the leg comes up: it bends as
		# a knee can, whether he stands, kneels or kicks.
		var knee: Vector3 = Basis(Vector3.UP, along_with) * (Vector3(0.18 * mine, 0, 1) if mine == stance else Vector3(lerpf(0.18, 0.45, aside) * mine, 0, 1))
		var down := (foot - thigh).normalized()
		knee = Quaternion(Vector3.DOWN, down) * knee
		# A leg held out level has its knee on top, however he is turned.
		knee = knee.normalized().lerp(Vector3.UP, smoothstep(0.6, 0.9, Vector2(down.x, down.z).length()))
		var leg := _limb(thigh, p[s.to_lower() + "f"], rest[s + " Calf"], rest[s + " Foot"], knee, Vector3(0, 0, 1))
		var up := (leg_root.inverse() * (leg[0] as Basis)).get_rotation_quaternion()
		var low := ((leg[0] as Basis).inverse() * (leg[1] as Basis)).get_rotation_quaternion()
		out[s + " Thigh"] = up
		out[s + " Calf"] = low
		var toe := Basis(Vector3.UP, along_with + (0.10 * mine if mine == stance else lerpf(0.12, 0.75, aside) * mine)) * Basis(Vector3.RIGHT, p[s.to_lower() + "t"])
		# In the air the foot goes with the shin, unless something carries it.
		var high := smoothstep(0.14, 0.4, (p[s.to_lower() + "f"] as Vector3).y)
		var flat := toe.get_rotation_quaternion().slerp(((leg[1] as Basis) * Basis(Vector3.RIGHT, -0.5)).get_rotation_quaternion(), high)
		out[s + " Foot"] = (leg[1] as Basis).get_rotation_quaternion().inverse() * flat
		# Cloth over the legs goes most of the way with them.
		for row: Array in [["F", 0.92], ["B", 0.45]]:
			out["Skirt " + s + row[0]] = Quaternion.IDENTITY.slerp(up, row[1])
			out["Hem " + s + row[0]] = Quaternion.IDENTITY.slerp(low, float(row[1]) * 0.8)
	return out

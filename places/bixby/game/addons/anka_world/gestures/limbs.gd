extends RefCounted
## What an arm does over whatever the rest of the body does: turns of its bones out of tools/people/gestures.py, laid on a skeleton
## that something else has just posed.
##
##   var limbs := Limbs.new()
##   limbs.open("res://assets/people/players/pf")     # its gestures.bin
##   var turns := limbs.at("sill", 0.0, 0.5)          # row and column, each from 0 to 1
##   limbs.lay(rig, "sill", turns, 1.0)

var clips := {}
var _bones: Array = []
var _turns: PackedFloat32Array
# Skeleton -> the places of `_bones` in it.
var _found := {}


func open(folder: String) -> bool:
	clips = {}
	_found = {}
	var file := folder.path_join("gestures.bin")
	if not FileAccess.file_exists(file): return false
	var bytes := FileAccess.get_file_as_bytes(file)
	if bytes.size() < 8: return false
	var long := bytes.decode_u32(0)
	if long > bytes.size() - 4: return false
	var head = JSON.parse_string(bytes.slice(4, 4 + long).get_string_from_utf8())
	if not head is Dictionary or head.get("version") != 1: return false
	var count := (bytes.size() - 4 - long) / 2
	_turns.resize(count)
	for i in count: _turns[i] = bytes.decode_s16(4 + long + i * 2) / 32767.0
	for name in head.clips:
		var row: Dictionary = head.clips[name]
		if (int(row.at) / 2 + int(row.rows) * int(row.columns) * row.bones.size() * 4) > count: return false
	_bones = head.bones
	clips = head.clips
	return true


func has(clip: String) -> bool: return clips.has(clip)


## The turns of a clip between its four nearest samples, one Vector4 for each of its bones, not of length 1.
func at(clip: String, row := 0.0, column := 0.0) -> PackedVector4Array:
	var of: Dictionary = clips[clip]
	var wide: int = of.columns
	var high: int = of.rows
	var many: int = of.bones.size()
	var x := clampf(column, 0.0, 1.0) * (wide - 1)
	var y := clampf(row, 0.0, 1.0) * (high - 1)
	var i := mini(floori(x), maxi(wide - 2, 0))
	var j := mini(floori(y), maxi(high - 2, 0))
	var out := PackedVector4Array()
	out.resize(many)
	for corner: Array in [[j, i, (1.0 - y + j) * (1.0 - x + i)], [j, i + 1, (1.0 - y + j) * (x - i)], [j + 1, i, (y - j) * (1.0 - x + i)], [j + 1, i + 1, (y - j) * (x - i)]]:
		if corner[2] <= 0.0: continue
		var from: int = int(of.at) / 2 + (corner[0] * wide + corner[1]) * many * 4
		for b in many:
			var q := Vector4(_turns[from + b * 4], _turns[from + b * 4 + 1], _turns[from + b * 4 + 2], _turns[from + b * 4 + 3])
			out[b] += near(q, out[b]) * corner[2]
	return out


## The bones of a clip as this skeleton numbers them.
func bones(rig: Skeleton3D, clip: String) -> PackedInt32Array:
	var key := "%d %s" % [rig.get_instance_id(), clip]
	if not _found.has(key):
		var out := PackedInt32Array()
		for b in clips[clip].bones: out.append(rig.find_bone(_bones[int(b)]))
		_found[key] = out
	return _found[key]


## What those bones do now.
func now(rig: Skeleton3D, clip: String) -> PackedVector4Array:
	var out := PackedVector4Array()
	for bone in bones(rig, clip):
		var q := rig.get_bone_pose_rotation(bone)
		out.append(Vector4(q.x, q.y, q.z, q.w))
	return out


func lay(rig: Skeleton3D, clip: String, turns: PackedVector4Array, weight := 1.0) -> void:
	var own := bones(rig, clip)
	for k in own.size():
		var t := turns[k].normalized()
		var q := Quaternion(t.x, t.y, t.z, t.w)
		rig.set_bone_pose_rotation(own[k], q if weight >= 1.0 else rig.get_bone_pose_rotation(own[k]).slerp(q, weight))


## The same turn told so that a mean with `to` goes the short way.
static func near(q: Vector4, to: Vector4) -> Vector4: return -q if q.dot(to) < 0.0 else q


## A way through poses that never turns a corner: from `a` to `b`, leaving along `out` and coming in along `into`, both per unit of `u`.
static func ease(a: Vector4, b: Vector4, out: Vector4, into: Vector4, u: float) -> Vector4:
	var v := u * u
	var w := v * u
	return a * (2.0 * w - 3.0 * v + 1.0) + out * (w - 2.0 * v + u) + b * (3.0 * v - 2.0 * w) + into * (w - v)

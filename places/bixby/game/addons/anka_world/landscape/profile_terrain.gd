extends RefCounted
## The companion of tools/landscape/profile_land.py. Keep a frame's work short in a browser.
const Survey := preload("profile.gd")
const Surface := preload("profile_surface.gd")
const Bits := preload("../display/bits.gd")
const HEADER := 68
const VERTICES := 96
const FACES := 64

var ground := Surface.new()
var half := PackedFloat32Array()
var cover := PackedByteArray()
var bed := PackedByteArray()
var frame := Rect2()
var shape := Vector2i.ZERO
var level := 0.0
var valid := false
var _raw := PackedByteArray()
var _first := 0
var _at := 0
var _n := 0
var _m := 0
var _position := Vector3i.ZERO
var _triangle := 0
var green := {}


func load_bytes(profile: Survey, data: PackedByteArray, bits: Bits) -> bool:
	if data.size() <= 40 or data.size() > Survey.LIMIT + 65536 or data.slice(0, 4).get_string_from_ascii() != "AWL1":
		return false
	var size := data.decode_u32(36)
	if size < HEADER or size > Survey.LIMIT: return false
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data.slice(36))
	if hash.finish() != data.slice(4, 36): return false
	_raw = data.slice(40).decompress(size, FileAccess.COMPRESSION_DEFLATE)
	if _raw.size() != size or _raw.slice(0, 32) != profile.digest: return false
	_n = _raw.decode_u32(32)
	_m = _raw.decode_u32(36)
	var count := _raw.decode_u32(40)
	shape = Vector2i(_raw.decode_u16(44), _raw.decode_u16(46))
	frame = Rect2(_raw.decode_float(48), _raw.decode_float(52), _raw.decode_float(56), _raw.decode_float(60))
	level = _raw.decode_float(64)
	if _n < 3 or _n > 65535 or not _m or count != profile.points.size(): return false
	_first = HEADER + 4 * count
	_at = _first + 14 * _n
	if _at + 6 * _m + 2 * shape.x * shape.y != size: return false
	half = _raw.slice(HEADER, _first).to_float32_array()
	cover = _raw.slice(_first + 11 * _n, _first + 12 * _n)
	bed = _raw.slice(_at + 6 * _m)
	ground.points.resize(_n)
	ground.normals.resize(_n)
	ground.colors.resize(_n)
	valid = true
	for row in range(0, _n, VERTICES): bits.add(_vertices.bind(row))
	for row in range(0, _m, FACES): bits.add(_faces.bind(row))
	bits.add(_release)
	return true


func _release() -> void:
	_raw = PackedByteArray()


# Deltas in 1/32 m, significance planes separate for compression. The most significant byte is signed.
func _step(i: int) -> int:
	return _raw[i] + (_raw[i + 3 * _n] << 8) + (_raw.decode_s8(i + 6 * _n) << 16)


func _vertices(start: int) -> void:
	for row in range(start, mini(_n, start + VERTICES)):
		var i := _first + row
		_position += Vector3i(_step(i), _step(i + _n), _step(i + 2 * _n))
		ground.points[row] = Vector3(_position) / 32.0
		var rgb := _raw[i + 9 * _n] | (_raw[i + 10 * _n] << 8)
		var fraction: float = green.get(cover[row], 0.0)
		ground.colors[row] = Color((rgb >> 11) / 31.0, ((rgb >> 5) & 63) / 63.0, (rgb & 31) / 31.0, fraction).srgb_to_linear()
		var x := _raw.decode_s8(i + 12 * _n)
		var z := _raw.decode_s8(i + 13 * _n)
		ground.normals[row] = Vector3(x, maxi(1, 127 - absi(x) - absi(z)), z).normalized()


func _faces(start: int) -> void:
	if not valid: return
	for row in range(start, mini(_m, start + FACES)):
		var i := _at + row
		_triangle += _raw[i] + (_raw[i + 3 * _m] << 8)
		var b := _triangle + _raw[i + _m] + (_raw[i + 4 * _m] << 8)
		var c := _triangle + _raw[i + 2 * _m] + (_raw[i + 5 * _m] << 8)
		if b >= _n or c >= _n or not ground.add(_triangle, b, c):
			valid = false
			return

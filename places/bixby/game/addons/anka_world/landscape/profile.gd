extends RefCounted
## A section of measured terrain and the road across it. See tools/landscape/profile.py.
## The consumer owns these arrays and decides how many adjacent sections to keep.
const LIMIT := 8 * 1024 * 1024
const HEADER := 28

var id := ""
var digest := PackedByteArray()  # ties optional terrain to the exact survey used to build it
var base_x := 0.0  # east, metres
var base_z := 0.0  # south, metres
var offsets := PackedFloat32Array()  # positive to the right

# One entry per station. Points are local to (base_x, 0, base_z).
var s := PackedFloat64Array()
var lon := PackedFloat64Array()
var lat := PackedFloat64Array()
var points := PackedVector3Array()
var bearing := PackedFloat32Array()
var width := PackedFloat32Array()
var shoulder := PackedFloat32Array()
var shore := PackedFloat32Array()  # NaN if absent
var flags := PackedByteArray()
var lanes := PackedByteArray()

# One entry per sample, station first, then offset.
var heights := PackedFloat32Array()
var colors := PackedInt32Array()
var cover := PackedByteArray()

# Six floats each (local x, local z, length, width, bearing, height), then two doubles each.
var buildings := PackedFloat32Array()
var building_lonlat := PackedFloat64Array()


class Reader:
	var data: PackedByteArray
	var at := HEADER

	func take(count: int) -> PackedByteArray:
		var start := at
		at += count
		return data.slice(start, at)


func open(path: String) -> bool:
	if not FileAccess.file_exists(path): return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > LIMIT + 65536: return false
	return decode(file.get_buffer(file.get_length()))


## Read one complete AWP1 download. Leave the previous section intact on failure.
func decode(data: PackedByteArray) -> bool:
	if data.size() <= 40 or data.size() > LIMIT + 65536 or data.slice(0, 4).get_string_from_ascii() != "AWP1":
		return false
	var size := data.decode_u32(36)
	if size < HEADER or size > LIMIT: return false
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data.slice(36))
	if hash.finish() != data.slice(4, 36): return false
	var raw := data.slice(40).decompress(size, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != size: return false
	var n := raw.decode_u32(0)
	var m := raw.decode_u16(4)
	var length := raw.decode_u16(6)
	var b := raw.decode_u32(8)
	if n < 2 or m == 0 or length < 1 or length > 64: return false
	if size != HEADER + length + 4 * m + n * (54 + 9 * m) + b * 40: return false
	var input := Reader.new()
	input.data = raw
	var name := input.take(length).get_string_from_ascii()
	var cross := input.take(4 * m).to_float32_array()
	var stations := input.take(8 * n).to_float64_array()
	for i in n:
		if not is_finite(stations[i]) or (i and stations[i] <= stations[i - 1]): return false

	id = name
	digest = data.slice(4, 36)
	base_x = raw.decode_double(12)
	base_z = raw.decode_double(20)
	offsets = cross
	s = stations
	lon = input.take(8 * n).to_float64_array()
	lat = input.take(8 * n).to_float64_array()
	points = input.take(12 * n).to_vector3_array()
	bearing = input.take(4 * n).to_float32_array()
	width = input.take(4 * n).to_float32_array()
	shoulder = input.take(4 * n).to_float32_array()
	shore = input.take(4 * n).to_float32_array()
	heights = input.take(4 * n * m).to_float32_array()
	colors = input.take(4 * n * m).to_int32_array()
	buildings = input.take(24 * b).to_float32_array()
	building_lonlat = input.take(16 * b).to_float64_array()
	flags = input.take(n)
	lanes = input.take(n)
	cover = input.take(n * m)
	return true


## Lower row to interpolate from. Ends clamp to the first or last valid span.
func interval(distance_m: float) -> int:
	if s.is_empty(): return -1
	return clampi(s.bsearch(distance_m, false) - 1, 0, s.size() - 2)


func forward(i: int) -> Vector3:
	var angle := deg_to_rad(bearing[i])
	return Vector3(sin(angle), 0.0, -cos(angle))

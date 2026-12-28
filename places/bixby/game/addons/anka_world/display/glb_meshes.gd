extends RefCounted
## The meshes of a .glb.bin that tools/kerbside/mesh.py wrote, one at a time. Godot's own reader takes such a file only as a whole, which holds up a browser for a tenth of a second, and
## copies it several times on the way.
##
##   var file := Glb.open("res://data/street/street.glb.bin")          # null if it is not one of those
##   for i in file.count: for part in file.surfaces(i): mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part[1])       # part[0] is the name of its finish

const TYPE := {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
const FLOAT := 5126.0
const BYTE := 5121.0
const LONG := 5125.0

var count := 0
var _told := {}
var _file: FileAccess
var _from := 0


static func open(path: String) -> RefCounted:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return null
	var total := file.get_length()
	if total < 28: return null
	var head := file.get_buffer(20)
	if head.size() < 20 or head.decode_u32(0) != 0x46546C67 or head.decode_u32(4) != 2: return null
	var long := head.decode_u32(12)
	if 20 + long + 8 > total: return null
	var told = JSON.parse_string(file.get_buffer(long).get_string_from_utf8())
	if not told is Dictionary or not _plain(told): return null
	var out := new()
	out._told = told
	out._file = file
	out._from = 28 + long
	out.count = told.meshes.size()
	return out


# Nothing turned or moved, no corner shared between views, nothing packed: what is not so belongs to Godot's reader.
static func _plain(told: Dictionary) -> bool:
	if told.has("extensionsRequired") or not told.has("meshes") or told.get("nodes", []).any(func(node): return ["matrix", "translation", "rotation", "scale"].any(func(key): return node.has(key))): return false
	if told.bufferViews.any(func(view): return view.has("byteStride")): return false
	for one in told.meshes:
		for part in one.primitives:
			if not part.has("indices") or not part.has("material") or part.get("mode", 4.0) != 4.0 or told.accessors[part.indices].componentType != LONG: return false
			for key in part.attributes:
				if told.accessors[part.attributes[key]].componentType != (BYTE if key == "COLOR_0" else FLOAT): return false
	return true


func name_of(i: int) -> String: return _told.meshes[i].get("name", "")


## [[finish, arrays for add_surface_from_arrays], ...] of one mesh.
func surfaces(i: int) -> Array:
	return _told.meshes[i].primitives.map(func(part):
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _raw(part.attributes.POSITION).to_vector3_array()
		if part.attributes.has("NORMAL"): arrays[Mesh.ARRAY_NORMAL] = _raw(part.attributes.NORMAL).to_vector3_array()
		if part.attributes.has("TEXCOORD_0"): arrays[Mesh.ARRAY_TEX_UV] = _raw(part.attributes.TEXCOORD_0).to_vector2_array()
		if part.attributes.has("TEXCOORD_1"): arrays[Mesh.ARRAY_TEX_UV2] = _raw(part.attributes.TEXCOORD_1).to_vector2_array()
		if part.attributes.has("COLOR_0"): arrays[Mesh.ARRAY_COLOR] = _colours(_raw(part.attributes.COLOR_0))
		# The format winds its triangles the other way. Read from the end, they all turn round.
		var index := _raw(part.indices).to_int32_array()
		index.reverse()
		arrays[Mesh.ARRAY_INDEX] = index
		return [_told.materials[part.material].get("name", ""), arrays])


func _raw(accessor: int) -> PackedByteArray:
	var one: Dictionary = _told.accessors[accessor]
	var view: Dictionary = _told.bufferViews[one.bufferView]
	var at := _from + int(view.get("byteOffset", 0)) + int(one.get("byteOffset", 0))
	var length: int = int(one.count) * int(TYPE[one.type]) * (1 if one.componentType == BYTE else 4)
	_file.seek(at)
	return _file.get_buffer(length)


# Four bytes a corner become four numbers of 0 to 1, as a picture of one row does it at once.
static func _colours(raw: PackedByteArray) -> PackedColorArray:
	var image := Image.create_from_data(raw.size() / 4, 1, false, Image.FORMAT_RGBA8, raw)
	image.convert(Image.FORMAT_RGBAF)
	return image.get_data().to_color_array()

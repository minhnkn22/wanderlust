extends Node3D
## A bank or a bluff beside the streets of a town that tools/streets/bank.py drew out of a survey, where the town itself has a hole.
##
##   var bank := Bank.new()
##   add_child(bank)
##   bank.open("res://data/town_bank", town.footing, {"grain": grit})      # the footing is told of its walls. Pictures as bank.gdshader names them
##   bank.height_at(x, z)                                                   # NAN beside it. Heights.read(folder) with `beside` tells planting/growth.gd of both

const Look := preload("bank.gdshader")
const Bits := preload("../display/bits.gd")
const Glb := preload("../display/glb_meshes.gd")

## Metres from which on a square is not drawn.
var reach := 1400.0
var _heights: Heights


func open(folder: String, footing: Object = null, looks := {}) -> bool:
	var bits := Bits.new()
	var fine := begin(folder, footing, looks, bits)
	bits.all()
	return fine


## The same a bit at a time, a square of the town in each. `heights`, if somebody has read them already.
func begin(folder: String, footing: Object, looks: Dictionary, bits: Bits, heights: Heights = null) -> bool:
	_heights = heights if heights else Heights.read(folder)
	if _heights == null: return false
	var file := Glb.open(folder.path_join("bank.glb.bin"))
	if file == null:
		push_error("Unreadable: " + folder.path_join("bank.glb.bin"))
		return false
	var earth := ShaderMaterial.new()
	earth.shader = Look
	for key in looks: earth.set_shader_parameter(key, looks[key])
	var stone: ShaderMaterial = earth.duplicate()
	stone.set_shader_parameter("wall", 1.0)
	for i in file.count: bits.add(func():
		var mesh := ArrayMesh.new()
		for part in file.surfaces(i):
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part[1])
			mesh.surface_set_material(mesh.get_surface_count() - 1, stone if part[0] == "bank.wall" else earth)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.visibility_range_end = reach + mesh.get_aabb().size.length() * .5
		add_child(node))
	if footing: bits.each(_heights.walls, 120, footing.add_walls)
	return true


func height_at(x: float, z: float) -> float: return _heights.height_at(x, z) if _heights else NAN


## Its heights without the node, for other threads, and before anything of it is drawn.
class Heights extends RefCounted:
	var walls := []
	## What tells of the ground beside it, anything with height_at(x, z), or null.
	var beside: Object
	var _at := Vector2.ZERO
	var _step := 1.0
	var _columns := 0
	var _rows := 0
	var _low := 0.0
	var _raw := PackedByteArray()

	static func read(folder: String) -> Heights:
		var told = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("bank.json")))
		if not told is Dictionary or told.get("version") != 1.0:
			push_error("No bank of version 1 in " + folder)
			return null
		var out := Heights.new()
		out._raw = FileAccess.get_file_as_bytes(folder.path_join("bank.bin")).decompress(int(told.bytes), FileAccess.COMPRESSION_DEFLATE)
		if out._raw.size() != int(told.columns) * int(told.rows) * 2:
			push_error("bank.bin is not what bank.json says in " + folder)
			return null
		out._at = Vector2(told.at[0], told.at[1])
		out._step = told.step
		out._columns = int(told.columns)
		out._rows = int(told.rows)
		out._low = told.low
		out.walls = told.walls
		return out

	func _cell(i: int, j: int) -> int: return _raw.decode_u16((j * _columns + i) * 2)

	func height_at(x: float, z: float) -> float:
		var u := (x - _at.x) / _step
		var v := (z - _at.y) / _step
		var i := floori(u)
		var j := floori(v)
		if i >= 0 and j >= 0 and i < _columns - 1 and j < _rows - 1:
			var a := _cell(i, j)
			var b := _cell(i + 1, j)
			var c := _cell(i, j + 1)
			var d := _cell(i + 1, j + 1)
			if a and b and c and d: return _low + lerpf(lerpf(a, b, u - i), lerpf(c, d, u - i), v - j) * .01
			# At the rim the nearest cell will do.
			var near := _cell(clampi(roundi(u), 0, _columns - 1), clampi(roundi(v), 0, _rows - 1))
			if near: return _low + near * .01
		return beside.height_at(x, z) if beside else NAN

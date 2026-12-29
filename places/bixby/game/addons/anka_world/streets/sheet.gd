extends RefCounted
## The ground of a town in one surface for each section, with the colours that an aerial photograph has of it: tools/streets with `"sheet": true`, then tools/streets/coloured.py.
##
##   var sheet := Sheet.new()
##   sheet.dress(town, {"grain": asphalt, "relief": asphalt_n, "slab": concrete, "cracks": cracks})       # before or after town.open()
##
## Each section brings its colours along and takes them away again. Without colours.json everything has the plain ones of `TINTS`. What tools/streets/carry.py put into the file of a section itself is read from there.

const SHADER := preload("sheet.gdshader")
## By finish: what sheet.gdshader makes of it, and its colour in linear light.
## line_yellow is the yellow of American pavement markings by numbers: daytime chromaticity x 0.433, y 0.451 (CIE 1931, D65), inside the box of
## 23 CFR 655, appendix to subpart F, table 5 (0.560 0.440, 0.490 0.510, 0.420 0.440, 0.460 0.400), at the box's yellow edge, where a line photographed
## on a Californian highway lies beside its white one; 0.37 of all light, over the table's 25 %. tests/anka_sheet.gd holds it there.
const TINTS := {
	"road": [0, Color(0.13, 0.127, 0.12)], "concrete_road": [6, Color(0.33, 0.31, 0.27)], "dirt": [3, Color(0.25, 0.19, 0.13)], "pavement": [1, Color(0.36, 0.34, 0.29)], "path": [1, Color(0.34, 0.31, 0.26)],
	"kerb": [2, Color(0.40, 0.38, 0.34)], "ground": [3, Color(0.21, 0.18, 0.125)], "grass": [3, Color(0.10, 0.13, 0.045)], "wood": [3, Color(0.07, 0.09, 0.035)], "sand": [3, Color(0.48, 0.39, 0.25)],
	"line_centre": [4, Color(0.70, 0.68, 0.62)], "line_lane": [4, Color(0.70, 0.68, 0.62)], "line_edge": [4, Color(0.70, 0.68, 0.62)], "line_stop": [4, Color(0.70, 0.68, 0.62)], "zebra": [4, Color(0.70, 0.68, 0.62)],
	"line_white": [4, Color(0.70, 0.68, 0.62)], "line_yellow": [4, Color(0.541, 0.358, 0.045)], "zebra_yellow": [4, Color(0.60, 0.36, 0.05)], "bike_green": [4, Color(0.085, 0.24, 0.11)], "rail": [5, Color(0.28, 0.25, 0.22)]}

## Other colours or kinds than those above, by finish.
var tints := {}
## Of the photograph's colours: how bright they are to be, for one that was taken in thin or strong light.
var bright := 1.0
## A folder with yards.bin and yards.json of tools/streets/gardens.py: lawns, beds, drives and paths on the open ground. Set it before dress().
var gardens := ""
var _town
var _yards := {}
var _yard_pixels: FileAccess
var _rows := {}
var _pixels: FileAccess
var _pixels_bytes := PackedByteArray()
var _told_light := {}
var _external := false
var _folder := ""
# What the sections that are there have carried here themselves, by their ids.
var _brought := {}
var _looks := {}
var _base: ShaderMaterial


## Supplies colours.json text and colours.bin bytes directly (avoids keeping colours.bin in browser MEMFS).
func set_colours(colours_json_text: String, colours_bytes: PackedByteArray) -> void:
	_external = true
	_pixels = null
	_pixels_bytes = colours_bytes
	_rows = {}
	_told_light = {}
	var told = JSON.parse_string(colours_json_text)
	if told is Dictionary:
		_rows = told.get("sections", {})
		_told_light = told.get("light", {})
	_base = null


func dress(town, looks := {}) -> void:
	_town = town
	_looks = looks
	if not town.came.is_connected(_came): town.came.connect(_came)
	if not town.left.is_connected(_went): town.left.connect(_went)
	for id in town.shown: _came(id, town.shown[id])


func _open() -> void:
	if _folder == _town.folder and _base: return
	_folder = _town.folder
	var light_map := _told_light
	if not _external:
		_rows = {}
		_pixels = null
		_pixels_bytes = PackedByteArray()
		var told = JSON.parse_string(FileAccess.get_file_as_string(_folder.path_join("colours.json"))) if FileAccess.file_exists(_folder.path_join("colours.json")) else null
		if told is Dictionary:
			_rows = told.sections
			_pixels = FileAccess.open(_folder.path_join("colours.bin"), FileAccess.READ)
			light_map = told.get("light", {})
	_yards = {}
	if gardens != "" and FileAccess.file_exists(gardens.path_join("yards.json")):
		var laid = JSON.parse_string(FileAccess.get_file_as_string(gardens.path_join("yards.json")))
		if laid is Dictionary and laid.get("version") == 1.0 and laid.section == _town.plan.section:
			_yards = laid.sections
			_yard_pixels = FileAccess.open(gardens.path_join("yards.bin"), FileAccess.READ)
			_looks["yard_reach"] = laid.reach
	_base = ShaderMaterial.new()
	_base.shader = SHADER
	for key in _looks: _base.set_shader_parameter(key, _looks[key])
	var kinds := PackedInt32Array()
	var colours := PackedVector3Array()
	var light := PackedVector3Array()
	light.resize(32)
	light.fill(Vector3.ONE * bright)
	kinds.resize(32)
	colours.resize(32)
	var i := 0
	for finish: String in _town.plan.get("sheet", []):
		var one: Array = tints.get(finish, TINTS.get(finish, [3, Color(0.2, 0.2, 0.2)]))
		kinds[i] = one[0]
		colours[i] = Vector3(one[1].r, one[1].g, one[1].b)
		if not light_map.is_empty():
			var much = light_map.get("road" if one[0] == 4 else finish, 1.0)
			light[i] = bright * (Vector3(much[0], much[1], much[2]) if much is Array else Vector3.ONE * float(much))
		i += 1
	_base.set_shader_parameter("kinds", kinds)
	_base.set_shader_parameter("tints", colours)
	_base.set_shader_parameter("light", light)


## The colours of a section as a picture, or null.
func picture(id: String) -> Image: return _read(_pixels, _rows, id, "COLR", _pixels_bytes)


## Its lawns, beds and paved ground, or null.
func yard(id: String) -> Image: return _read(_yard_pixels, _yards, id, "YARD")


func _read(file: FileAccess, rows: Dictionary, id: String, name: String, bytes := PackedByteArray()) -> Image:
	if not rows.has(id): return null
	var data: PackedByteArray
	if int(rows[id][1]) == 0: data = _brought.get(id, {}).get(name, data)
	elif file:
		file.seek(int(rows[id][0]))
		data = file.get_buffer(int(rows[id][1]))
	else: data = bytes.slice(int(rows[id][0]), int(rows[id][0]) + int(rows[id][1]))
	if data.is_empty(): return null
	var image := Image.new()
	if image.load_webp_from_buffer(data) != OK: return null
	return image


func _went(id: String) -> void: _brought.erase(id)


func _came(id: String, node: Node3D) -> void:
	_open()
	if node.has_meta("carried"): _brought[id] = node.get_meta("carried")
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(i).resource_name != "sheet": continue
			var mat: ShaderMaterial = _base.duplicate()
			var image := picture(id)
			if image:
				image.generate_mipmaps()
				var row: Array = _rows[id]
				var size: float = _town.plan.section
				var at := id.split("_")
				mat.set_shader_parameter("colours", ImageTexture.create_from_image(image))
				mat.set_shader_parameter("photographed", true)
				mat.set_shader_parameter("place", Vector3(int(at[1]) * size, int(at[2]) * size, size))
				mat.set_shader_parameter("along", Vector2(cos(deg_to_rad(row[2])), -sin(deg_to_rad(row[2]))))
			var laid := yard(id)
			if laid:
				laid.generate_mipmaps()
				mat.set_shader_parameter("yards", ImageTexture.create_from_image(laid))
				mat.set_shader_parameter("gardened", true)
				if image == null: mat.set_shader_parameter("place", Vector3(int(id.split("_")[1]) * _town.plan.section, int(id.split("_")[2]) * _town.plan.section, _town.plan.section))
			mesh.set_surface_override_material(i, mat)

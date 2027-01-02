extends Node3D
## Square stone-bordered earth tree pits around street trees that stand on paving,
## oriented along the street bearing from `land.bin` and checked against `lies.bin` and optional `lawns.bin`.
##
##   var pits := Pits.new()
##   add_child(pits)
##   pits.setup(finish.grove, finish.paving, finish.book.maps.town, finish_dir.path_join("lies.bin"), finish_dir.path_join("land.bin"), lawns_path)

const Spread := preload("spread.gd")
const Paving := preload("../paving/paving.gd")

const ROAD := 1
const PAVEMENT := 2
const GROUND := 5
const HALF := 0.55
const STONE := 0.11
const HIGH := 0.035
const WORN := 0.025
const SEEN := 90.0

var many := 0
var _trees := {}
var _grove: Node


func setup(grove: Node, paving: RefCounted, town_frame: Array, lies_path: String, land_path: String, lawns_path := "") -> bool:
	if grove == null or paving == null or town_frame.size() < 4:
		return false
	if not FileAccess.file_exists(lies_path) or not FileAccess.file_exists(land_path):
		return false
	_grove = grove
	_trees.clear()
	for kind: Dictionary in grove._kinds.values():
		for v in kind.variants.size():
			if kind.variants[v].height >= grove.TREE:
				_trees[kind.number * 256 + v] = true
	var lies := Image.new()
	if lies.load_webp_from_buffer(FileAccess.get_file_as_bytes(lies_path)) != OK:
		return false
	var land_tex := Paving.map(land_path)
	if land_tex == null:
		return false
	var land: Image = land_tex.get_image()
	var lawns: Image = null
	if not lawns_path.is_empty() and FileAccess.file_exists(lawns_path):
		var lt := Paving.map(lawns_path)
		if lt != null: lawns = lt.get_image()
	var poses: Array[Transform3D] = []
	for cell: Array in grove._cells.values():
		for i in cell[0].size():
			if not _trees.has(cell[1][i]): continue
			var at: Vector3 = cell[0][i]
			var uv := Vector2((at.x - float(town_frame[0])) / float(town_frame[2]), (at.z - float(town_frame[1])) / float(town_frame[3]))
			if uv.x < 0.01 or uv.y < 0.01 or uv.x > 0.99 or uv.y > 0.99: continue
			if not _paved(lies, lawns, uv): continue
			var along := land.get_pixelv(Vector2i(uv * Vector2(land.get_size()))).g * PI
			poses.append(Transform3D(Basis(Vector3.UP, -along), at))
	many = poses.size()
	if many == 0:
		return true
	var kerb_mat: Material = paving.material("kerb") if "kerb" in paving.names else paving.materials()[0]
	var soil_mat: Material = paving.material("soil") if "soil" in paving.names else kerb_mat
	Spread.lay(self, _border(), poses, kerb_mat, SEEN, false, [], "tree pits")
	Spread.lay(self, _earth(), poses, soil_mat, SEEN, false, [], "earth in tree pits")
	return true


static func _paved(lies: Image, lawns: Image, uv: Vector2) -> bool:
	var spot := Vector2i(uv * Vector2(lies.get_size()))
	var what := roundi(lies.get_pixelv(spot).r * 255.0)
	if what == PAVEMENT: return true
	if what == GROUND:
		return lawns != null and lawns.get_pixelv(Vector2i(uv * Vector2(lawns.get_size()))).r < 0.25
	if what != ROAD: return false
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var p: Vector2i = spot + side
		if p.x >= 0 and p.y >= 0 and p.x < lies.get_width() and p.y < lies.get_height():
			if roundi(lies.get_pixelv(p).r * 255.0) == PAVEMENT: return true
	return false


## Fraction [0, 1] of camera view covered by a low street-tree crown beside `eye`.
func covered(eye: Vector3) -> float:
	if _grove == null or _trees.is_empty(): return 0.0
	var here := Vector2(eye.x, eye.z)
	var size: float = _grove.profile.cell
	var low := ((here - Vector2.ONE * 3.0) / size).floor()
	var high := ((here + Vector2.ONE * 3.0) / size).floor()
	var amount := 0.0
	for x in range(int(low.x), int(high.x) + 1):
		for z in range(int(low.y), int(high.y) + 1):
			var cell: Array = _grove._cells.get(Vector2i(x, z), [])
			if not cell: continue
			for i in cell[0].size():
				var at: Vector3 = cell[0][i]
				var high_up := eye.y - at.y
				if high_up < 1.35 or high_up > 6.5: continue
				var gap := here.distance_squared_to(Vector2(at.x, at.z))
				if gap > 9.0 or not _trees.has(cell[1][i]): continue
				var level := smoothstep(1.35, 1.8, high_up) * (1.0 - smoothstep(5.8, 6.5, high_up))
				amount = maxf(amount, level * (1.0 - smoothstep(1.7, 3.0, sqrt(gap))))
	return amount


static func _border() -> ArrayMesh:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := HALF - STONE
	var b := HALF - WORN
	var c := a + WORN
	var foot := HIGH - WORN
	for k in 4:
		var turn := Basis(Vector3.UP, k * PI * 0.5)
		_face(out, turn, [Vector3(-b, HIGH, b), Vector3(b, HIGH, b), Vector3(c, HIGH, c), Vector3(-c, HIGH, c)], Vector3.UP)
		_face(out, turn, [Vector3(-HALF, foot, HALF), Vector3(HALF, foot, HALF), Vector3(b, HIGH, b), Vector3(-b, HIGH, b)], Vector3(0, 1, 1).normalized())
		_face(out, turn, [Vector3(a, foot, a), Vector3(-a, foot, a), Vector3(-c, HIGH, c), Vector3(c, HIGH, c)], Vector3(0, 1, -1).normalized())
		_face(out, turn, [Vector3(-HALF, -0.1, HALF), Vector3(HALF, -0.1, HALF), Vector3(HALF, foot, HALF), Vector3(-HALF, foot, HALF)], Vector3.BACK)
	return out.commit()


static func _earth() -> ArrayMesh:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := HALF - STONE
	_face(out, Basis(), [Vector3(-a, 0.012, a), Vector3(a, 0.012, a), Vector3(a, 0.012, -a), Vector3(-a, 0.012, -a)], Vector3.UP)
	return out.commit()


static func _face(out: SurfaceTool, turn: Basis, c: Array, n: Vector3) -> void:
	for i in [0, 2, 1, 0, 3, 2]:
		out.set_normal(turn * n)
		out.set_uv(Vector2(c[i].x, c[i].y))
		out.add_vertex(turn * c[i])

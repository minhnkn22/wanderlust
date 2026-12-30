extends SceneTree
## Run headless from game with --script /absolute/path/to/tests/technopark.gd.
## Compare the former unbroken glow to the same primitives with the new keys omitted.

const Landmarks := preload("res://place/landmarks.gd")
const Shapes := preload("res://addons/anka_world/props/shapes.gd")

class Site:
	extends Node
	var parts := {"finish": {"show": ""}}

var failed := false


func check(ok: bool, why: String) -> void:
	if ok: return
	failed = true
	print("FAIL ", why)


func same(a: Shapes, b: Shapes) -> bool:
	return a.points == b.points and a.indices == b.indices and a.normals == b.normals and a.colors == b.colors and a.uvs == b.uvs


func frontage(signs: Landmarks, lamp_triangles: int) -> void:
	var rows := {}
	for row in JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json")).rows:
		if row.id.begins_with("techno "): rows[row.id] = row
	var light := Shapes.new()
	signs.bars(rows["techno fins avenue"], Shapes.new(), light)
	# 31 fins. The first is too short for a second length below the rail.
	check(light.triangles() == 61 * lamp_triangles, "avenue lamp count")
	var roof: Dictionary = rows["techno canopy entry"]
	var down := Shapes.new()
	signs.canopy(roof, Shapes.new(), down)
	check(down.triangles() == 7 * lamp_triangles, "entry canopy lamp count")
	signs.letters(rows["techno letters"], Shapes.new(), Shapes.new())
	check(signs.get_child_count() == 1, "missing entrance name")
	if signs.get_child_count() != 1: return
	var nameplate := signs.get_child(0) as MeshInstance3D
	var letters := nameplate.mesh as TextMesh
	check(letters.text == "TECHNOPARK TOWER", "entrance lettering")
	var wall := signs.wall(roof)
	var frame: Transform3D = wall[0]
	var box: AABB = (frame.affine_inverse() * nameplate.transform) * letters.get_aabb()
	check(box.size.x > 8.0 and box.position.x > 0 and box.end.x < wall[1], "entrance name overhangs")
	check(absf(box.position.y - (roof.at + roof.thick / 2)) < 0.001, "letters float over canopy")
	check(box.position.z > 0 and box.end.z < roof.deep, "letters off canopy")


func _initialize() -> void:
	var signs := Landmarks.new()
	var site := Site.new()
	signs.main = site
	var bars := {"from": [0, 0], "to": [4, 0], "out": 1.0, "wide": 0.30, "deep": 0.5, "every": 2.0,
		"low": [[0, 5.0], [4, 5.0]], "top": [[0, 8.0], [4, 8.0]], "light": "e6e4ff", "bright": 7.0}
	var body := Shapes.new()
	var strip := Shapes.new()
	signs.bars(bars, body, strip)
	var saved := Shapes.new()
	var frame: Transform3D = signs.wall(bars)[0]
	for x in [0, 2, 4]:
		saved.bar(Transform3D(frame.basis * Basis(Vector3.BACK, PI / 2), frame * Vector3(x, 6.5, 0.265)), Vector3(2.9, 0.165, 0.03), Color.WHITE, 0.0)
	check(same(saved, strip), "ordinary fin lights changed")
	bars.joint = {"line": [[0, 6.0], [4, 7.0]], "gap": 0.4}
	var cut := Shapes.new()
	var metal := Shapes.new()
	signs.bars(bars, metal, cut)
	check(same(body, metal), "a light joint cut the metal as well")
	check(cut.triangles() == 2 * strip.triangles(), "upper or lower lamp missing")
	for p in cut.points:
		var y := 6.0 + roundf(p.x / 2.0) * 0.5
		check(absf(p.y - y) > 0.199, "a lamp crosses its dark joint")
	var roof := {"from": [0, 0], "to": [6, 0], "at": 5.0, "thick": 0.4, "deep": 2.0, "light": "fff2dc"}
	var edge := Shapes.new()
	signs.canopy(roof, Shapes.new(), edge)
	var line := Shapes.new()
	line.bar(Transform3D(Basis(), Vector3(3, 5, 2.02)), Vector3(6, 0.09, 0.03), Color.WHITE, 0.0)
	check(same(line, edge), "ordinary canopy light changed")
	roof.downlights = {"first": 1.0, "every": 2.0, "wide": 0.2, "inset": 0.4}
	roof.edge = false
	var lamps := Shapes.new()
	signs.canopy(roof, Shapes.new(), lamps)
	check(lamps.triangles() == 3 * edge.triangles(), "count of downlights")
	for p in lamps.points:
		check(p.y < 4.81 and p.y > 4.77 and is_equal_approx(absf(p.z - 1.6), 0.1), "lamp outside the soffit")
	var normal := signs.glow(bars)
	bars.light_by_show = {"holiday": "ff0614"}
	check(normal.emission == signs.glow(bars).emission, "holiday colours shown every night")
	site.parts.finish.show = "holiday"
	var colour := signs.glow(bars)
	check(colour.emission == Color("ff0614") and colour.get_meta("full") == 7.0, "holiday fin colour")
	bars.erase("light_by_show")
	check(normal.emission == signs.glow(bars).emission, "ordinary colour changed on a holiday")
	frontage(signs, edge.triangles())
	site.free()
	signs.free()
	if not failed: print("TECHNOPARK LIGHTS OK")
	quit(1 if failed else 0)

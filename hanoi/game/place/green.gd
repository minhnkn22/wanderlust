extends Node3D
## Trees, palms, hedges and lawns of Ocean Park: plants of assets/plants set where tools/green.py says.

const Grove := preload("res://addons/anka_world/planting/grove.gd")
const Paving := preload("res://addons/anka_world/paving/paving.gd")
const Lawn := preload("res://addons/anka_world/planting/lawn.gd")
const DATA := "res://data/ground/"
var grove := Grove.new()
var lawn := Lawn.new()


func setup(main) -> void:
	add_child(grove)
	if not grove.open("res://assets/plants"): return
	for name in {"bark_smooth": 0, "bark_palm": 0}:
		var scan := ImageTexture.create_from_image(Paving.scan("res://assets/scans/%s.scan.bin" % name))
		grove.bark(name, scan, 1.0, 0.11 if name == "bark_palm" else 0.0)
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + "plants.json"))
	var rows := FileAccess.get_file_as_bytes(DATA + "plants.bin").to_float32_array()
	for kind in book.kinds:
		var part: Array = book.kinds[kind]
		grove.plant(kind, rows.slice(int(part[0]) * Grove.STRIDE, int(part[0] + part[1]) * Grove.STRIDE))
	grove.finish()
	add_child(lawn)
	var at: Array = book.town.near
	var tones: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/surfaces.json")).rows.lawn
	lawn.setup(Paving.map(DATA + "lawn.bin"), Vector4(at[0], at[1], at[2], at[3]), {"ground": main.town.plan.kerb, "low": _colour(tones.low), "high": _colour(tones.high)})


static func _colour(v: Array) -> Color:
	return Color(v[0], v[1], v[2])


func step(_dt: float, eye: Vector3) -> void:
	grove.update(eye)
	lawn.update(eye)


func fill(eye: Vector3) -> void:
	grove.update(eye)
	lawn.update(eye)

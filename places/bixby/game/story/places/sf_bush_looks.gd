extends RefCounted
## What the streets of res://data/story/sf_bush are made of, for streets/town.gd: scanned asphalt, concrete kerbs, and pavements
## of concrete scored into squares along Bush Street.
##
##   town.materials = load("res://story/places/sf_bush_looks.gd").materials()      # before town.open()
##
## The scans are Poly Haven's (CC0): assets/story/sf_bush/scans/polyhaven.json names them and their makers.
const Scanned := preload("res://addons/anka_world/environment/scanned.gd")
const SCANS := "res://assets/story/sf_bush/scans"
const SLABS := "res://addons/anka_world/kerbside/pavement.gdshader"
## Bush Street on the map: z = LINE[0] * x + LINE[1] in the town's metres (sources/streets/sf_bush/street.json), and how far
## south of that line its south kerb's pavement begins.
const LINE := [-0.15995, 23.751]
const KERB := 7.75


## How far round the eye the town is shown: Bush Street is seen from end to end, the blocks behind it are not.
const REACH := 200.0


static func materials() -> Dictionary:
	var scans := Scanned.open(SCANS)
	if scans.rows.is_empty(): return {}
	var out := {}
	# Worn asphalt in the sun is a middling grey, a third as light as the pavement beside it.
	out["road"] = scans.surface("asphalt_04", Color(0.6, 0.6, 0.62), true)
	var concrete: StandardMaterial3D = scans.surface("concrete_floor_worn_001", Color(2.7, 2.62, 2.5), true)
	out["kerb"] = scans.surface("concrete_floor_worn_001", Color(3.1, 3.0, 2.9), true)
	out["pavement"] = concrete
	if ResourceLoader.exists(SLABS):
		var slabs := ShaderMaterial.new()
		slabs.shader = load(SLABS)
		var along := Vector2(1.0, LINE[0]).normalized()
		slabs.set_shader_parameter("surface", concrete.albedo_texture)
		slabs.set_shader_parameter("relief", concrete.normal_texture)
		slabs.set_shader_parameter("metres", scans.rows["concrete_floor_worn_001"].metres[0])
		slabs.set_shader_parameter("tint", Color(2.7, 2.62, 2.5))
		slabs.set_shader_parameter("along", along)
		slabs.set_shader_parameter("kerb", LINE[1] * along.x + KERB)
		out["pavement"] = slabs
	return out

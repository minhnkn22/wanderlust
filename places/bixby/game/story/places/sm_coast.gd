extends Node3D
## What lies beyond the town where the way reaches the sea: Santa Monica Bay, the beach, the mountains to Point Dume, Palos Verdes, and the pier. Made by sources/streets/sm/sea.py. It is there while somebody is near the water.
const Sea := preload("res://addons/anka_world/water/sea.gd")
const Simple := preload("res://addons/anka_world/display/simple.gd")
const HERE := "res://data/story/sm_sea/"
## West of the first it is seen, east of the second it goes. Between them Santa Monica Boulevard runs down to the park. It is built from BEGINS on, a few milliseconds in each frame.
const COMES := -2650.0
const BEGINS := -2420.0
const GOES := -2300.0
const FAR := 60000.0
## From where on a page fetches it.
const ASKS := -2100.0
const Later := preload("res://addons/anka_world/onward/later.gd")
const Bits := preload("res://addons/anka_world/display/bits.gd")
const Glb := preload("res://addons/anka_world/display/glb_meshes.gd")

var sea: Sea
## Where it breaks, for audio/coast_sound.gd, and what stands between there and an ear. Empty until it is there.
var shore := {}
var swell := Vector2(.8, 110.0)


## The surveyed ground, bluff and all, one height every `cell` metres.
class Ground extends RefCounted:
	var high: PackedFloat32Array
	var wide: int
	var at: Vector2
	var cell: float

	func _init(told: Dictionary, bed: Image) -> void:
		var fine := bed.duplicate() as Image
		fine.convert(Image.FORMAT_RF)
		high = fine.get_data().to_float32_array()
		wide = int(told.columns)
		at = Vector2(told.at[0], told.at[1])
		cell = told.cell

	func height_at(x: float, z: float) -> float:
		var u := clampf((x - at.x) / cell - .5, 0.0, wide - 1.001)
		var v := clampf((z - at.y) / cell - .5, 0.0, high.size() / wide - 1.001)
		var k := int(v) * wide + int(u)
		u -= floorf(u)
		v -= floorf(v)
		return lerpf(lerpf(high[k], high[k + 1], u), lerpf(high[k + wide], high[k + wide + 1], u), v)


## As in sm_streets.gd.
var later: Node
var bits := Bits.new()
var _begun := false
var _was := 0.0
var _camera: Camera3D
var _asked := false


# Whoever leaves the town while a part of it is being built.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	bits.drop()
	if is_instance_valid(later): _forget()
	_see_as_before()


# Somebody turned back before they got here.
func _forget() -> void:
	if not _asked or _begun: return
	later.leave(HERE.trim_suffix("/"))
	_asked = false


# The camera is the game's: it sees on over the bay only while there is one.
func _see_as_before() -> void:
	if _was > 0.0 and is_instance_valid(_camera): _camera.far = _was
	_was = 0.0


func arrive(eye: Vector3) -> void:
	if eye.x > COMES or not _here(): return
	_begin()
	bits.all()


func _here() -> bool: return _begun or (FileAccess.file_exists(HERE + "sea.glb.bin") if later == null else Later.whole(HERE.trim_suffix("/")))


func follow(eye: Vector3, camera: Camera3D, dt: float) -> void:
	if later and eye.x < ASKS and not _asked and not _here() and (eye.x < BEGINS or not _left):
		_asked = true
		later.bring(HERE.trim_suffix("/"), func(): pass, eye.x - COMES)
	elif later and eye.x > ASKS + 150.0: _forget()
	if eye.x < BEGINS and not _begun and _here(): _begin()
	elif _begun and eye.x > GOES:
		_leave()
		return
	bits.more(3.0)
	visible = _begun and bits.empty() and eye.x < COMES + 40.0
	if not visible: return
	if camera.far < FAR:
		_was = camera.far
		_camera = camera
		camera.far = FAR
	sea.show_at(dt, camera.global_position)


# As with the stretches of the streets: what has been left is not fetched again before somebody turns back.
var _left := false


func _leave() -> void:
	for one in get_children(): one.queue_free()
	sea = null
	shore = {}
	bits.drop()
	_begun = false
	if later: Later.drop_pack(HERE.trim_suffix("/"))
	_asked = false
	_left = true
	_see_as_before()


func _begin() -> void:
	if _begun: return
	_begun = true
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HERE + "sea.json"))
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.roughness = .95
	look.metallic_specular = .15
	var paint: Material = Simple.tinted(look)
	var file := Glb.open(HERE + "sea.glb.bin")
	for i in file.count: bits.add(func():
		var mesh := ArrayMesh.new()
		for part in file.surfaces(i):
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part[1])
			mesh.surface_set_material(mesh.get_surface_count() - 1, paint)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node))
	Sea.ahead(bits)
	bits.add(func():
		var raw := FileAccess.get_file_as_bytes(HERE + "bed.bin").decompress(int(told.bytes), FileAccess.COMPRESSION_DEFLATE)
		var bed := Image.create_from_data(int(told.columns), int(told.rows), false, Image.FORMAT_RH, raw)
		sea = Sea.new()
		add_child(sea)
		sea.setup(told.level, ImageTexture.create_from_image(bed), Rect2(told.at[0], told.at[1], told.columns * told.cell, told.rows * told.cell))
		# A bay with sand and plankton in it, not the clear water off Big Sur. Chosen between that and the water below the Golden Gate.
		sea.tint({"fades": [.55, .17, .19], "deep": [.009, .031, .037], "sand": [.27, .24, .18]})
		# A morning in May: a light wind from the south-west and a long low swell.
		sea.blow(4.0, Vector2(.9, -.45), swell.x, swell.y)
		if FileAccess.file_exists(HERE + "shore.json"):
			shore = JSON.parse_string(FileAccess.get_file_as_string(HERE + "shore.json"))
			shore.ground = Ground.new(told, bed)
		if later: Later.drop_pack(HERE.trim_suffix("/")))

extends Node3D
## What lies beyond the town where the way reaches the sea: Santa Monica Bay, the beach, the mountains to Point Dume, Palos Verdes, and the pier. Made by sources/streets/sm/sea.py. It is there while somebody is near the water.
const Sea := preload("res://addons/anka_world/water/sea.gd")
const Simple := preload("res://addons/anka_world/display/simple.gd")
const HERE := "res://data/story/sm_sea/"
## West of the first it comes, east of the second it goes. Between them Santa Monica Boulevard runs down to the park.
const COMES := -2650.0
const GOES := -2300.0
const FAR := 60000.0
## From where on a page fetches it.
const ASKS := -2100.0
const Later := preload("res://addons/anka_world/onward/later.gd")

var sea: Sea
## As in sm_streets.gd.
var later: Node
var _told := {}
var _was := 0.0
var _task := -1
var _asked := false
var _read: GLTFState


func arrive(eye: Vector3) -> void:
	if sea or eye.x > COMES or not _here(): return
	_look()
	_dress()


func _here() -> bool: return FileAccess.file_exists(HERE + "sea.glb.bin") if later == null else Later.whole(HERE.trim_suffix("/"))


func follow(eye: Vector3, camera: Camera3D, dt: float) -> void:
	if later and sea == null and not _asked and eye.x < ASKS and not _here():
		_asked = true
		later.bring(HERE.trim_suffix("/"), func(): pass, eye.x - COMES)
	if sea == null and _task < 0 and eye.x < COMES and _here(): _task = WorkerThreadPool.add_task(_look)
	elif _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_dress()
	elif sea and eye.x > GOES:
		for one in get_children(): one.queue_free()
		sea = null
		if later: Later.drop_pack(HERE.trim_suffix("/"))
		_asked = false
		if _was > 0.0: camera.far = _was
		_was = 0.0
	if sea == null: return
	if camera.far < FAR:
		_was = camera.far
		camera.far = FAR
	sea.show_at(dt, camera.global_position)


func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1


func _look() -> void:
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_buffer(FileAccess.get_file_as_bytes(HERE + "sea.glb.bin"), "", state) == OK: _read = state


func _dress() -> void:
	if _read == null: return
	_told = JSON.parse_string(FileAccess.get_file_as_string(HERE + "sea.json"))
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.roughness = .95
	look.metallic_specular = .15
	var paint: Material = Simple.tinted(look)
	for one: GLTFMesh in _read.meshes:
		var mesh := ArrayMesh.new()
		for i in one.mesh.get_surface_count():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, one.mesh.get_surface_arrays(i))
			mesh.surface_set_material(i, paint)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_read = null
	var raw := FileAccess.get_file_as_bytes(HERE + "bed.bin").decompress(int(_told.bytes), FileAccess.COMPRESSION_DEFLATE)
	var bed := Image.create_from_data(int(_told.columns), int(_told.rows), false, Image.FORMAT_RH, raw)
	sea = Sea.new()
	add_child(sea)
	sea.setup(_told.level, ImageTexture.create_from_image(bed), Rect2(_told.at[0], _told.at[1], _told.columns * _told.cell, _told.rows * _told.cell))
	# A morning in May: a light wind from the south-west and a long low swell.
	sea.blow(4.0, Vector2(.9, -.45), .8, 110.0)

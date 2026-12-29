extends SceneTree
## A real print from this trip reaches one frame upstairs, including after reload.
const Hotel := preload("res://story/places/sf_golden_gate.tscn")
const Album := preload("res://story/album.gd")
const Prints := preload("res://addons/anka_world/interface/prints.gd")
var ok := true


func check(value: bool, message: String) -> void:
	if value: return
	ok = false
	push_error("ROOM PRINT FAIL " + message)


func _initialize() -> void:
	run.call_deferred()


func _picture(room) -> Texture2D:
	for node: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			if node.mesh.surface_get_material(i).resource_name == "accent.print_b":
				return node.get_active_material(i).get_shader_parameter("picture")
	return null


func run() -> void:
	var hotel = Hotel.instantiate()
	root.add_child(hotel)
	await process_frame
	var upstairs := _picture(hotel.upper)
	var lobby := _picture(hotel.lobby)
	check(upstairs != null and lobby != null, "original picture in both frames")
	if not hotel.has_method("hang_print"):
		check(false, "guest can hang a photograph")
	else:
		var prefix := OS.get_cache_dir().path_join("room-print-%d" % OS.get_process_id())
		var book := Prints.new(prefix)
		var shot := Image.create(240, 120, false, Image.FORMAT_RGB8)
		shot.fill(Color.DARK_BLUE)
		shot.fill_rect(Rect2i(72, 10, 96, 100), Color.GOLD)
		check(book.add(shot, {"title":"A cove", "stamp":"cove"}), "save the view")
		var copy := Prints.new(prefix)
		check(Album.print_for(copy, "missing") == null, "a skipped view leaves the art in place")
		var photo = Album.print_for(copy, "cove")
		check(photo != null and photo.get_width() == 192 and photo.get_height() == 120, "centre crop for the 8 by 5 opening")
		if photo:
			check(photo.get_image().get_pixel(96, 60).r > 0.7, "the middle survives")
			hotel.hang_print(photo)
			check(_picture(hotel.upper) == photo, "hang in the guest room")
			check(_picture(hotel.lobby) == lobby, "leave the painting downstairs intact")
	hotel.free()
	if ok: print("ROOM PRINT OK")
	quit(0 if ok else 1)

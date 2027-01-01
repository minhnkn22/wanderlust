extends RefCounted
## The traveller's own number plate: up to seven letters and digits, drawn once as a picture and hung on the car.
##   plate.setup(game)
##   plate.show_text("FRANK")
## The plate is our own drawing in the colours that one expects there. It copies no issued design.

const Look := preload("res://addons/anka_world/interface/look.gd")
const CarBody := preload("res://addons/anka_world/vehicles/car.gd")
const FIRST := "FRANK"
const MOST := 7
const SIZE := Vector2i(512, 256)

var text := ""
var _game: Node
var _nodes: Array[MeshInstance3D] = []
var _paint: StandardMaterial3D


class Face extends Control:
	var text := ""

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("f4f5f2"))
		draw_style_box(_rim(), Rect2(Vector2(9, 9), size - Vector2(18, 18)))
		var top := "California"
		var script := Look.LOGO
		Look.words(self, Vector2((size.x - Look.wide(top, script, 46)) * 0.5, 0), 45, top, script, 46, Color("b3202c"))
		# Pressed letters: a light edge above and a darker one below the blue.
		var points := 158.0
		while Look.wide(text, Look.NUMBER, points) > size.x - 62.0: points -= 4.0
		var at := Vector2((size.x - Look.wide(text, Look.NUMBER, points)) * 0.5, 0)
		Look.words(self, at + Vector2(-2, 0), 146.0, text, Look.NUMBER, points, Color(1, 1, 1, 0.9))
		Look.words(self, at + Vector2(2, 0), 152.0, text, Look.NUMBER, points, Color(0.05, 0.08, 0.25, 0.35))
		Look.words(self, at, 149.0, text, Look.NUMBER, points, Color("1c2f74"))
		for x in [0.2, 0.8]:
			for y in [0.1, 0.9]: draw_circle(Vector2(size.x * x, size.y * y), 7.0, Color("8d9094"), true, -1.0, true)

	func _rim() -> StyleBoxFlat:
		var box := Look.box(Color.TRANSPARENT, 22, Color("2b3a78"))
		box.set_border_width_all(3)
		return box


## Letters and digits only, in capitals. Nothing left is no plate: then the first one.
static func tidy(words: String) -> String:
	var out := ""
	for i in words.length():
		var one := words[i].to_upper()
		if one >= "A" and one <= "Z" and one.length() == 1 or one >= "0" and one <= "9": out += one
	return out.left(MOST) if out else FIRST


func setup(game: Node) -> void:
	_game = game
	if not game.ride: return
	_paint = StandardMaterial3D.new()
	_paint.roughness = 0.35
	_paint.albedo_color = Color("f4f5f2")
	for row: Dictionary in game.ride.car.sheet.get("plates", []):
		var node := CarBody.plate(row, null)
		(node.get_child(0) as MeshInstance3D).material_override = _paint
		game.ride.car._model.add_child(node)
		_nodes.append(node)
	show_text(FIRST)


func show_text(words: String) -> void:
	var next := tidy(words)
	if next == text: return
	text = next
	_draw.call_deferred(next)


# A page cannot draw letters into a picture by itself, so a small window does it once and is gone.
func _draw(words: String) -> void:
	if not _paint or DisplayServer.get_name() == "headless" or not _game.is_inside_tree(): return
	var window := SubViewport.new()
	window.size = SIZE
	window.disable_3d = true
	window.render_target_update_mode = SubViewport.UPDATE_ONCE
	var face := Face.new()
	face.size = Vector2(SIZE)
	face.text = words
	window.add_child(face)
	_game.add_child(window)
	for i in 2: await RenderingServer.frame_post_draw
	if is_instance_valid(window):
		var picture := window.get_texture().get_image()
		window.queue_free()
		if words != text or picture == null or picture.is_empty(): return
		picture.convert(Image.FORMAT_RGB8)
		picture.generate_mipmaps()
		_paint.albedo_color = Color.WHITE
		_paint.albedo_texture = ImageTexture.create_from_image(picture)

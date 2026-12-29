extends SceneTree
## Exercise the same scan release and wet paint used on arrival, without a web download.

const Sheet := preload("res://addons/anka_world/streets/sheet.gd")


func _initialize() -> void:
	var story = load("res://story.gd")
	var ground: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/place.json")).look.ground
	var ok := true
	# A smaller browser export should behave like a small checkout. A lost
	# download on the full road still has to stay on the requested stretch.
	var short := {"bixby": ["town.bin"], "point_sur": ["town.bin"]}
	var full := short.merged({"plaskett": ["town.bin"]})
	if not story._shorter_road(short, "plaskett", "point_sur", true) or story._shorter_road(full, "plaskett", "point_sur", true) or story._shorter_road({}, "plaskett", "point_sur", true) or story._shorter_road(short, "plaskett", "missing", true):
		print("Only a deliberately smaller road may use its alternative arrival on the web")
		ok = false
	var names: Array = story._ground_scans(ground)
	if names.size() != 5 or not names.all(func(value): return value is String) or ground.rock not in names:
		print("Expected five ground scans, got ", names)
		ok = false
	if story._ground_scans({"soil": "sand", "green": [1, 2, 3], "brightest": 0.5, "cliff": "sand"}) != ["sand"]:
		print("A coating is a list of scan names, each once")
		ok = false
	var ink: Color = story._centre_line().get_shader_parameter("albedo")
	if not ink.is_equal_approx(Sheet.TINTS.line_yellow[1]):
		print("Wrong centre line ", ink)
		ok = false
	var whole := Rect2(-500, -500, 1000, 1000)
	if story._inside_count(whole, Rect2(-300, -300, 600, 600), Vector2.ZERO, 300.0) or story._inside_count(whole, Rect2(450, 450, 90, 90), Vector2(500, 500), 100.0) or not story._inside_count(whole, Rect2(2, 4, 30, 40), Vector2(2, 4), 50.0):
		print("A thicket intersects the radius or the edge without being wholly inside")
		ok = false
	if ok: print("ROAD FINISHES OK")
	quit(0 if ok else 1)

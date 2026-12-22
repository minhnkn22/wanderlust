extends SceneTree
# The roadside café's room record and its Malibu adapter, without a renderer.
# Rendered light is checked upstream by anka_room_views.gd.
const Light := preload("res://station_light.gd")
var failed := false


class Place:
	func vector(a) -> Vector3:
		return Vector3(a[0], a[1], a[2])
	func texture(_file) -> ImageTexture:
		var image := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
		image.fill(Color.html("808080"))
		return ImageTexture.create_from_image(image)


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func box_of(row: Dictionary) -> AABB:
	var low := Light.Room._vector(row.low)
	return AABB(low, Light.Room._vector(row.high) - low)


func _initialize(): run.call_deferred()


func run():
	check(Light.available(PackedStringArray(), true), "Forward+ enables the room")
	for flag in ["--economy", "--no-bounce"]:
		check(not Light.available(PackedStringArray([flag]), true), flag + " keeps the original lamps")
	check(not Light.available(PackedStringArray(), false), "Device fallback")
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	check(not world.stations.is_empty(), "No station")
	# The real one, and the same recipe turned somewhere else.
	for station in [world.stations[0], {"position": [-310.0, 42.0, 77.0], "angle": -2.4}]:
		var light := Light.new()
		root.add_child(light)
		light.setup(Place.new(), [station], "res://data/roadside_cafe.json")
		var room = light.rooms[0]
		var boxes: Array = light.recipe.bounce.boxes.map(box_of)
		for i in boxes.size():
			for j in i:
				check(not boxes[i].intersects(boxes[j]), "Boxes overlap")
		var ids := {}
		for lamp in light.recipe.lamps:
			check(not ids.has(lamp.id), "Repeated lamp " + lamp.id)
			ids[lamp.id] = true
			check(boxes.any(func(b): return b.has_point(Light.Room._vector(lamp.at))), lamp.id + " hangs outside the boxes")
			check(lamp.night >= lamp.day and lamp.range > 0.0, lamp.id + " levels")

		var at := func(p: Vector3) -> Vector3: return room.transform * p
		check(room.inside(at.call(Vector3(17.9, 1.7, 0.0))) == 1.0, "Counter is indoors")
		check(room.inside(at.call(Vector3(9.0, 1.7, 0.0))) == 0.0, "Forecourt is outdoors")
		check(is_equal_approx(light.adapt(at.call(Vector3(17.9, 1.7, 0.0)), 0.0, true), light.recipe.daylight), "Eye at the counter")
		check(is_equal_approx(light.adapt(at.call(Vector3(9.0, 1.7, 0.0)), 0.0, true), 1.0), "Eye outside")

		# A board indoors is print, the same board on the façade is a lit sign.
		var board := BoxMesh.new()
		board.size = Vector3(0.02, 0.8, 3.0)
		var spec := {"kind": "solid", "unlit": true, "map": "menu", "transparent": false, "vertex": false}
		var menu: Transform3D = room.transform * Transform3D(Basis.IDENTITY, Vector3(20.9, 2.0, 0.0))
		var logo: Transform3D = room.transform * Transform3D(Basis.IDENTITY, Vector3(14.4, 3.0, 0.0))
		check(light.printed(board, menu, spec), "Menu is print")
		check(not light.printed(board, logo, spec), "Outside sign stays lit")
		var before: int = room.bounce.triangles
		light.add_mesh(board, logo, spec, StandardMaterial3D.new())
		check(room.bounce.triangles == before, "A lit sign blocks no light")
		light.add_mesh(board, menu, spec, StandardMaterial3D.new())
		check(room.bounce.triangles > before, "Print joins the room")
		var gray: Color = light._albedo(spec, StandardMaterial3D.new())
		check(absf(gray.r - 0.216) < 0.01, "Mean colour is linear")

		# Glass is noted for the lit shader and left out of the tracing.
		var pane := StandardMaterial3D.new()
		pane.resource_name = "pane"
		before = room.bounce.triangles
		light.add_mesh(board, menu, {"kind": "glass", "unlit": false, "map": "", "transparent": true, "vertex": false}, pane)
		check(light.near.has("pane") and room.bounce.triangles == before, "Glass")

		# No device here: surfaces keep the sky field.
		light.build()
		var material := ShaderMaterial.new()
		light.bind(material)
		check(material.get_shader_parameter("anka_bounce_boxes") == 0 and not light.settling(), "Fallback")
		light.free()
	if failed:
		quit(1)
		return
	print("STATION LIGHT OK")
	quit()

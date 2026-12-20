extends SceneTree
# Independent CPU projection of the actual glTF trim and both glass surfaces.
# No lighting, render passes or colour thresholds enter these masks.
const DT := 1.0 / 60
var game = preload("res://game.gd").new()
var scenery = preload("res://scenery.gd").new()
var water = preload("res://windshield.gd").new()
var trim := TriangleMesh.new()
var original := TriangleMesh.new()
var fitted := TriangleMesh.new()
var failed := false
var out: String


func _initialize():
	run.call_deferred()


func check(ok: bool, label: String):
	if not ok:
		failed = true
		push_error(label)


func setup():
	root.add_child(game)
	game.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	root.add_child(scenery)
	scenery.world = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/cabin.json"))
	scenery.world.rig.merge(data.rig)
	scenery.world.specs.merge(data.specs)
	for spec in scenery.world.specs.values(): spec.map = null
	var vehicle = scenery.model("vehicle")
	var cabin = scenery.model("cockpit")
	game.car.add_child(vehicle)
	game.car.add_child(cabin)
	var faces := PackedVector3Array()
	for part in cabin.find_children("*", "MeshInstance3D", true, false):
		if not part.get_active_material(0).transparency:
			faces.append_array(part.transform * part.mesh.get_faces())
	check(trim.create_from_faces(faces), "Cockpit triangles")
	scenery.setup_window(vehicle, cabin)
	cabin.add_child(water)
	water.setup(cabin, scenery.driver_window)
	var exterior: Mesh = scenery.panes[0].mesh
	var interior: Mesh = scenery.driver_window.mesh
	check(original.create_from_faces(exterior.get_faces()), "Exterior triangles")
	check(fitted.create_from_faces(interior.get_faces()), "Cabin triangles")
	check(exterior.get_faces().size() == 504 and interior.get_faces().size() == 540, "Door and cabin topology")
	check(interior.get_faces().slice(0, 504) == exterior.get_faces(), "Preserve the entire curved door")
	check(water.driver_rain.mesh == interior, "Shared tint and rain mesh")
	print("Exterior ", exterior.get_aabb(), " cabin ", interior.get_aabb())


func sync():
	game.refresh()
	scenery.animate(game, DT)
	water.sync(game.wipers, game.rain, game.speed)
	for part in [scenery.driver_window, water.driver_rain]:
		check(part.visible == (game.aperture < 1.0), "Open pane hidden")
		check(is_equal_approx(part.material_override.get_shader_parameter("aperture"), game.aperture), "Glass travel")


func project():
	var camera: Transform3D = game.car.transform.affine_inverse() * game.camera.transform
	var focal := 360.0 / tan(deg_to_rad(game.camera.fov * 0.5))
	var mask := Image.create(1280, 720, false, Image.FORMAT_L8)
	var half := mask.duplicate() as Image
	var raising := mask.duplicate() as Image
	var missing := 0
	var filled := 0
	var lower := 0
	var previous_bleed := 0
	var bleed := 0
	for y in 720:
		for x in range(300, 530):
			var ray := camera.basis * Vector3(x + 0.5 - 640, 360 - y - 0.5, -focal)
			if original.intersect_ray(camera.origin, ray): continue
			var hit := fitted.intersect_ray(camera.origin, ray)
			var frame := trim.intersect_ray(camera.origin, ray)
			if frame:
				if hit:
					var depth := camera.origin.distance_to(hit.position)
					var post := camera.origin.distance_to(frame.position)
					if depth * 1.22 < post: previous_bleed += 1
					var fraction := (camera.origin.x - float(hit.position.x)) / (camera.origin.x + 0.98)
					if depth / minf(fraction, 1.0 / 1.22) < post: bleed += 1
				continue
			missing += 1
			if not hit: continue
			var p: Vector3 = hit.position
			if p.y > 1.675 - 0.045 * p.z: continue
			mask.set_pixel(x, y, Color.WHITE)
			filled += 1
			if p.y <= 1.675 - 0.722 * (19.0 / 38.4) - 0.045 * p.z:
				half.set_pixel(x, y, Color.WHITE)
				lower += 1
			if p.y <= 1.675 - 0.722 * (1 - 19.0 / 38.4) - 0.045 * p.z:
				raising.set_pixel(x, y, Color.WHITE)
	print("Newly covered ", filled, "/", missing, " half ", lower, " trim depth conflicts ", previous_bleed, " -> ", bleed)
	check(missing > 50000 and filled == missing, "Uncovered rays beside B-pillar")
	check(previous_bleed > 0 and bleed == 0, "Tint over trim")
	check(lower > 15000 and lower < filled / 2, "Partial coverage")
	check(mask.save_png(out.path_join("glass-closed.png")) == OK, "Closed mask")
	check(half.save_png(out.path_join("glass-half.png")) == OK, "Half mask")
	check(raising.save_png(out.path_join("glass-raising.png")) == OK, "Raising mask")


func run():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--capture-trial" or not DirAccess.dir_exists_absolute(args[1]):
		quit(1)
		return
	out = args[1]
	setup()
	for stop in [1, 4]:
		game.preset(stop)
		game.driving = true
		game.view = 1
		game.press(KEY_V)
		game.yaw = 1.52
		game.pitch = 0.08
		sync()
		if stop == 1: project()
		for leg in [[19, 19.0 / 38.4], [19, 0.0], [39, 1.0], [39, 0.0]]:
			game.press(KEY_J)
			for i in leg[0]:
				game.step(DT)
				sync()
			check(is_equal_approx(game.aperture, leg[1]) and game.rain > 0, "Window travel")
		print("Preset ", stop, " reversal and full travel")
	quit(int(failed))

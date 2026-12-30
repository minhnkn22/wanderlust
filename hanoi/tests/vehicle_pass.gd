extends SceneTree
## Film actual traffic with a tracking camera. Keep the game and the driver's saved trip untouched.
## See tests/vehicles.md for the command. With --headless, check the same run without drawing.

class PassBy extends "res://main.gd":
	const Fleet := preload("res://addons/anka_world/streets/fleet.gd")
	const DT := 1.0 / 24.0
	const FRAMES := 60
	# Only pick among the paints carried by a vehicle.
	const COLOUR := {"vinfast_vf6": 1, "vinfast_vf8": 1, "vinfast_minio": 4,
		"hyundai_grand_i10": 4, "kia_morning": 1, "mazda_cx5": 1, "toyota_vios": 4, "honda_wave_alpha": 2}
	# Keep the same camera before and after a rebuild. Include racks, antennae and people.
	const OUTLINE := {"defender_110": 2.31, "porsche_930": 1.59, "hyundai_grand_i10": 1.61}
	var vehicle := {}
	var length := 0.0
	var angle := 0.0
	var height := 0.0
	var picture: SubViewport
	var logbook: FileAccess
	var dry := false
	var movie := false
	var side := -1.0
	var range_scale := 1.0


	func note(what):
		print("PASSBY ", Time.get_time_string_from_system()," ", what)


	func xyz(p: Vector3) -> Array: return [p.x, p.y, p.z]


	func look_out(_dt: float) -> void:
		if vehicle.is_empty(): return
		var pose := traffic.pose(vehicle)
		var bike: bool = vehicle.kind.as == "motorcycle"
		var r := maxf(length * 1.235, height * (2.39 if bike else 2.91)) * range_scale
		var aim := Vector3(0, height * (.48 if bike else .45), -.042 * length * cos(angle))
		var eye := Vector3(side * r * sin(angle), height * .76 + .095, -r * cos(angle))
		camera.look_at_from_position(pose * eye, pose * aim, Vector3.UP)
		camera.fov = 32.0 if bike else 33.5


	func warm() -> void:
		for j in 9:
			for node: Node3D in [town] + parts.values(): node.visible = j >= 7
			light()
			drops.sync(1.0/60.0, camera.global_position, rain, rig.day)
			await Capture.draw(get_tree())
		var mirror = parts.finish.finish.mirror if parts.has("finish") else null
		if mirror and mirror.has_method("whole"):
			for j in 40:
				if mirror.whole(): break
				await Capture.draw(get_tree())
		note("Ready")

	# One test instance of each actual model, including optional cars in a separate test copy.

	func select(only: PackedStringArray) -> Dictionary:
		var life = parts.life
		var models: Array = life.fleet._models.duplicate()
		var folders := {}
		for i in models.size():
			var id: String = models[i].folder.get_file()
			if not folders.has(id): folders[id] = i
		var requested := only
		if requested.is_empty():
			requested = PackedStringArray(folders.keys())
			var drive: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/driving.json"))
			if not requested.has(drive.stand_in): requested.append(drive.stand_in)
		for id in requested:
			if folders.has(id): continue
			if not id.is_valid_filename(): return {}
			var at: String = life._folder(id)
			if at == "": return {}
			var sheet := Fleet.Car.sheet_of(at)
			folders[id] = models.size()
			var extra := {"folder": at,"as":"car","share": 0.0,"paints": Fleet.paints_of(sheet)}
			var taxi := id.ends_with("_taxi")
			if taxi: extra.use = "taxi"
			extra.merge(life.data.driving.car)
			extra.merge(Fleet.plates("res://data/plates/" + ("trade" if taxi else "private")))
			models.append(extra)
		if models.size() > life.fleet.folders().size(): life.fleet.setup(traffic, models)
		var kinds := Fleet.kinds(models)
		var selection := {}
		for id in requested: selection[id] = kinds[folders[id]]
		return selection


	func stop(what: String) -> void:
		push_error(what)
		get_tree().quit(1)


	# Measure the rendered mesh independently of the spin accumulator. Transform
	# up into each rim's own frame. Yaw leaves up unchanged. On a scooter the
	# front fork tilts the up vector too, so follow the steering axis first.
	func observed(car) -> Dictionary:
		var result := {}
		var local: Basis = car.global_basis.inverse()
		for key in car._spin:
			var up := Vector3.UP
			if car.sheet.parts[key].has("on"):
				var fork: Dictionary = car._fork()
				up = Basis(vector(fork.axis).normalized(), car.bar_angle(fork)) * up
			for mesh: Node3D in car.body.parts.get(key, []):
				if not mesh.is_visible_in_tree(): continue
				var rim: Basis = local * mesh.global_basis
				var mark := rim.transposed() * up
				var turn := atan2(-mark.z, mark.y)
				if not is_finite(turn) or absf(angle_difference(turn, car._spin[key])) > 0.0001:
					return {}
				result[key] = turn
		return result


	func capture(folder: String, only: PackedStringArray) -> void:
		var args := OS.get_cmdline_user_args()
		dry = DisplayServer.get_name() == "headless"
		movie = args.has("--movie")
		var lane := int(args[args.find("--lane") + 1]) if args.has("--lane") else 804
		var s := float(args[args.find("--at") + 1]) if args.has("--at") else 39.0
		var h := float(args[args.find("--hour") + 1]) if args.has("--hour") else 9.7
		if args.has("--right"): side = 1.0
		if args.has("--scale"): range_scale = float(args[args.find("--scale")+1])
		if not parts.has("life") or ride:
			stop("Use --parts finish,ground,landmarks,furniture,life")
			return
		var quality := "bare"
		if parts.has("finish"):
			var finish = parts.finish.finish
			quality = "cheap" if finish.cheap else "middle" if finish.middle else "full"
		var fleet = parts.life.fleet
		# A long capture can restart at the previous frame. Simulate from zero in
		# the same order: even the first traffic ID affects the driver and speed.
		var finished := {}
		if not dry and args.has("--resume"):
			var last := args.find("--resume") + 1
			if last >= args.size() or not FileAccess.file_exists(args[last]):
				stop("Pass --resume the previous pass.jsonl in a separate directory")
				return
			var previous := FileAccess.open(args[last], FileAccess.READ)
			if not previous or previous.get_path_absolute().simplify_path() == folder.path_join("pass.jsonl").simplify_path():
				stop("Keep the previous log separate")
				return
			while not previous.eof_reached():
				var line := previous.get_line()
				if line.is_empty(): continue
				var row = JSON.parse_string(line)
				# Power loss can truncate the final record.
				if not row is Dictionary:
					if previous.get_position() == previous.get_length(): break
					stop("Malformed frame log")
					return
				if row.get("frame", false):
					finished["%s-%03d.png" % [row.id, row.step]] = line
			previous.close()
		var selected := select(only)
		if selected.is_empty():
			stop("Missing test model")
			return
		logbook = FileAccess.open(folder.path_join("pass.jsonl"), FileAccess.WRITE)
		if logbook == null:
			stop("Could not write capture folder")
			return
		hud.visible = false
		hands = {"move": Vector2.ZERO}
		clock.held = true
		parts.life._level = 0
		if not dry:
			picture = Capture.attach(get_window())
			remove_child(camera)
			picture.add_child(camera)
			var size := args[args.find("--size")+1] if args.has("--size") else "1280x720"
			picture.size = Vector2i(int(size.get_slice("x", 0)), int(size.get_slice("x", 1)))
			camera.current = true
		if lane < 0 or lane >= traffic.net.lanes.size() or s < 0.0:
			stop("Check --lane and --at")
			return
		var start := traffic.net.point(lane, s)
		note([traffic.net.lanes[lane].name, start, selected.size()])
		show_view({"hour": h,"at": xyz(start+Vector3(3, 1.6, -3)),"look": xyz(start+Vector3.UP)})
		var first := true
		for id in selected:
			var k: Dictionary = selected[id]
			# The Minio bumpers got shorter. Keep the original aim for both passes.
			length = 3.124 if id in ["vinfast_minio", "vinfast_minio_taxi"] else float(k.length)
			vehicle = traffic.add(k, lane, s)
			if vehicle.is_empty():
				stop("Lane unavailable for " + id)
				return
			var row: Dictionary = fleet._models[k.model]
			var sheet := Fleet.Car.sheet_of(row.folder)
			if row.get("paints"):
				var colour: int = COLOUR.get(id, 0)
				if colour >= row.paints.size():
					stop("Check paints for " + id)
					return
				fleet._painted[vehicle.id] = row.paints[colour]
			height = 1.90 if k.as == "motorcycle" else OUTLINE.get(id, float(sheet.size[2]))
			angle = deg_to_rad(41)
			look_out(0.0)
			fleet.complete(camera, {"daylight": rig.day,"rain": rain})
			if first and not dry: await warm()
			first = false
			if not fleet.cars.has(vehicle.id):
				stop("Missing detailed model at start for " + id)
				return
			var prev := {}
			var prior: Vector3 = fleet.cars[vehicle.id].global_position
			var metres := 0.0
			var peak_turn := 0.0
			for f in FRAMES:
				angle = deg_to_rad(41.0 + 92.0 * f / (FRAMES - 1))
				advance(DT)
				# The game suppresses drawing, including its wheel transforms, in headless mode.
				if dry: fleet.show_at(DT, camera, {"daylight": rig.day,"rain": rain})
				var car = fleet.cars.get(vehicle.id)
				if not car or not car.visible or car.sheet.get("id","") != id:
					stop("Missing detailed " + id + " at frame " + str(f))
					return
				var seated: bool = car.driver != null and car.driver.is_visible_in_tree()
				if k.as != "motorcycle" and not seated and not args.has("--previous"):
					stop("Driver missing in " + id)
					return
				var crew: Array = fleet._crew.get(vehicle.id, [])
				if k.as == "motorcycle" and (not crew or not fleet.riders.has(crew.front())):
					stop("Rider missing on " + id)
					return
				var wheels := observed(car)
				if wheels.size() != (2 if k.as == "motorcycle" else 4) or vehicle.v <= 0.0:
					stop("Missing, stopped or incorrectly drawn wheel on " + id + " at frame " + str(f))
					return
				# The shell can interpolate between traffic updates. Measure the distance
				# along the drawn car's forward vector independently of the speed request.
				var road: float = (car.global_position - prior).dot(-car.global_basis.z.normalized())
				prior = car.global_position
				var error := 0.0
				if prev:
					if road <= 0:
						stop("Car did not advance on " + id)
						return
					# One step is well under half a turn, even for the smallest tyre.
					# Speed is the rear-axle centre. Account for track and steering at the front.
					var slope := tan(float(car.wheel_angle))
					for key in wheels:
						var tyre: Dictionary = sheet.parts[key]
						var along: float = 1.0 + tyre.pivot[0] * slope / car.axle
						var sideway := slope if tyre.pivot[2] < 0.0 else 0.0
						var travel: float = road * Vector2(along, sideway).length()
						var roll: float = angle_difference(wheels[key], prev[key]) * tyre.radius
						error = maxf(error, absf(travel - roll))
					if error > 0.0003:
						stop("Wheel travel mismatch on %s at frame %d by %.6f m" % [id, f, error])
						return
				prev = wheels.duplicate()
				metres += road
				peak_turn = maxf(peak_turn, absf(car.wheel_angle))
				var draw := not dry and (movie or f in [0, FRAMES/2, FRAMES-1])
				var record := {"step": f,"id": id,"frame": draw,"at": xyz(car.global_position),"ahead": xyz(-car.global_basis.z),
					"quality": quality,"rain": rain,"grey": grey,
					"height": height,"seated": seated,"riders": crew.size(),"error_m": error,
					"forward_m": road,"metres_s": vehicle.v,"steer": car.wheel_angle,"spin": wheels,"roll": car.springs.roll,"pitch": car.springs.pitch,"heave": car.springs.heave,
					"street": traffic.net.lanes[vehicle.lane].name,"eye": xyz(camera.global_position),"look": xyz(-camera.global_basis.z),
					"fov": camera.fov,"paint": fleet._paint(vehicle.id, row),"hour": clock.hour}
				var saved := JSON.stringify(record)
				if not draw:
					logbook.store_line(saved)
					continue
				var filename := "%s-%03d.png" % [id, f]
				var destination := folder.path_join(filename)
				if finished.has(filename) and FileAccess.file_exists(destination):
					if finished[filename] != saved:
						stop("Refusing to mix takes. Settings or motion changed at " + filename)
						return
					logbook.store_line(saved)
					continue
				await get_tree().process_frame
				RenderingServer.force_draw(false, DT)
				var im := picture.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				if im.save_png(destination) != OK:
					stop("Cannot save " + id)
					return
				logbook.store_line(saved)
				logbook.flush()
				if f % 15 == 0: note([id, f, vehicle.v, wheels.size()])
			if args.has("--bend") and peak_turn < deg_to_rad(2.0):
				stop("Expected a turn for " + id)
				return
			note([id,"m", metres])
			logbook.flush()
			traffic.remove(vehicle)
			vehicle = {}
		logbook.close()
		note(["Done", selected.size(), FRAMES])
		print("VEHICLE PASS OK ", selected.size())
		get_tree().quit()


func _initialize() -> void:
	start.call_deferred()


func start() -> void:
	root.add_child(PassBy.new())

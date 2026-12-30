extends SceneTree
## From the wheel or alongside. Choose destinations on the dashboard and let the game drive.
## See tests/vehicles.md. No saved trips are read or changed.

class RoadCamera extends "res://main.gd":
	var shot := {}
	var mix := 0.0
	var arrived := false
	var missed := {"bumps": 0,"stuck": 0}


	func fail(message: String) -> void:
		push_error(message)
		get_tree().quit(1)


	func stamp(what):
		print("ROAD ", Time.get_time_string_from_system()," ", what)


	func look_out(dt: float) -> void:
		super.look_out(dt)
		if shot.has("seat") or not shot: return
		var pose: Transform3D = ride.car.global_transform
		var here := vector(shot.offset)
		if shot.has("end"): here = here.lerp(vector(shot.end), mix)
		camera.look_at_from_position(here if shot.get("fixed", false) else pose * here, pose * vector(shot.get("aim", [0, 0.8, 0])), Vector3.UP)
		camera.fov = lerpf(shot.get("fov", 30.5), shot.get("to", shot.get("fov", 30.5)), mix)


	func xyz(p: Vector3) -> Array: return [p.x, p.y, p.z]


	func capture(folder: String, _only: PackedStringArray) -> void:
		var args := OS.get_cmdline_user_args()
		var plan := args[args.find("--plan")+1] if args.has("--plan") else "res://tests/sapphire.json"
		if not FileAccess.file_exists(plan):
			fail("Pass --plan with the absolute path to a JSON shot list")
			return
		var job: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(plan))
		var stills := args.has("--stills")
		if stills and args.has("--movie"):
			fail("Choose --movie or --stills")
			return
		if args.has("--movie"): job.every = 1
		if args.has("--night"):
			job.hour = 19.65
		if not parts.has("life") or not ride or not job.shots or job.fps != 24 or int(job.get("every", 1)) < 1:
			fail("Expected driving, traffic and a 24 fps shot list")
			return
		var target: SubViewport
		var dry := DisplayServer.get_name() == "headless"
		hud.visible = false
		hands = {"move": Vector2.ZERO}
		clock.held = true
		if not dry:
			target = Capture.attach(get_window())
			remove_child(camera)
			target.add_child(camera)
			target.size = Vector2i(job.size[0], job.size[1])
			camera.current = true
		stamp("Town")
		show_view({"car": [-450.0, 48.1], "way": [0.855, 0.519], "seat":"behind", "hour": job.hour})
		var car = ride.car
		var d = ride.driver
		var c = parts.driving
		d.bumped.connect(func(_a, _b): missed.bumps += 1)
		d.stuck.connect(func(): missed.stuck += 1)
		var itinerary: Array = job.get("stops", ["lagoon"])
		var stops := []
		for place in itinerary:
			var choice: int = c.data.destinations.find_custom(func(row): return row.id == place)
			if choice < 0:
				fail("No such stop on the dash: " + place)
				return
			stops.append(choice)
		if not stops or car.sheet.get("id","") != "vinfast_vf7":
			fail("Need the VF 7 and a destination")
			return
		var leg := 0
		d.arrived.connect(func(): arrived = true)
		c.go(stops[leg])
		stamp([car.sheet.get("id",""), d.driving_itself(), c.street(.5), car._spin, car.global_position])
		if not dry:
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
		var logbook := FileAccess.open(folder.path_join("drive.jsonl"), FileAccess.WRITE)
		if not logbook:
			fail("Need a writable capture folder")
			return
		var fps := float(job.fps)
		var dt := 1.0 / fps
		var count := 0
		var distance := 0.0
		var top := 0.0
		var corner := 0.0
		var from: Vector3 = car.global_position
		for f in roundi(job.get("limit", job.shots.back().until)*fps):
			var t := f/fps
			var next := {}
			for row in job.shots:
				if t >= row.start and t < row.until:
					next = row
					break
			var cut: bool = shot != next
			shot = next
			if cut:
				c.sit(shot.get("seat","behind"))
				stamp([t, shot.get("name","-")])
			if shot: mix = clampf((t - shot.start) / maxf(dt, shot.until - shot.start - dt), 0.0, 1.0)
			advance(dt)
			var pos: Vector3 = car.global_position
			if pos.distance_to(from) > 2.0:
				fail("Jump at frame %d" % f)
				return
			distance += from.distance_to(pos)
			from = pos
			top = maxf(top, d.speed())
			corner = maxf(corner, absf(d.wheel_angle))
			var seated: bool = car.driver != null and car.driver.is_visible_in_tree()
			var inside: bool = c.seat() == "seat"
			var beam: bool = car.lights and car.lights.beam and car.lights.beam.visible
			if (not d.driving_itself() and not arrived) or missed.bumps or missed.stuck or car._spin.size() != 4:
				fail("Drive interrupted at frame %d" % f)
				return
			if seated == inside or (job.hour == 19.65 and not beam) or (job.hour == 9.7 and beam):
				fail("Check driver or lamps at frame %d, seat %s" % [f, c.seat()])
				return
			var save: bool = not dry and shot and (cut or (not stills and (f % int(job.get("every", 1)) == 0 or t+dt >= shot.until)))
			var book := {"step": f,"time": (f+1)*dt,"shot": shot.get("name",""),"frame": count if save else -1,"id": car.sheet.get("id",""),
				"at": xyz(pos),"ahead": xyz(-car.global_basis.z),"metres_s": d.speed(),"steer": d.wheel_angle,"spin": car._spin,
				"roll": car.springs.roll,"pitch": car.springs.pitch,"heave": car.springs.heave,"street": c.street(0.0),"lamps": beam,
				"occupant": seated,"seat": c.seat(),"hour": clock.hour,"fov": camera.fov,
				"metres": distance,"stop": itinerary[leg], "arrived": arrived, "driving": d.driving_itself(),"bumps": missed.bumps,"stuck": missed.stuck,"eye": xyz(camera.global_position),"look": xyz(-camera.global_basis.z)}
			logbook.store_line(JSON.stringify(book))
			if f % int(fps) == 0: stamp([t, pos, d.speed(), d.wheel_angle, missed])
			if save:
				await get_tree().process_frame
				RenderingServer.force_draw(false, dt)
				var im := target.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				var err := im.save_png(folder.path_join("%05d.png" % count))
				if err != OK:
					push_error("Frame %d failed with %s" % [count, error_string(err)])
					get_tree().quit(1)
					return
				logbook.flush()
				stamp([count, shot.name, t, pos])
				count += 1
			if arrived:
				stamp(["Stop", itinerary[leg], pos, distance, t])
				logbook.flush()
				leg += 1
				if leg == stops.size(): break
				arrived = false
				c.go(stops[leg])
		logbook.close()
		if job.has("stops") and leg != stops.size():
			fail("Destination not reached inside the shot plan")
			return
		if distance < 65.0 or top < 6.9 or corner < 0.25:
			fail("Expected an uninterrupted drive around the bend")
			return
		stamp(["Done", count, missed, distance, top*3.6, rad_to_deg(corner)])
		print("VF 7 ROUTE OK")
		get_tree().quit()


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	root.add_child(RoadCamera.new())

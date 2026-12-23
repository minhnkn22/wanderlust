extends Node3D
const CaptureLab = preload("res://addons/anka_world/lab/capture.gd")
const DensePanel = preload("res://addons/anka_world/display/panel.gd")
var offscreen_capture := false
const FrameLab = preload("res://addons/anka_world/lab/frame.gd")
const DATA = "res://data/"
var scenery = preload("res://scenery.gd").new()
var lead = preload("res://lead.gd").new()
var game
var people
var pacific
var capture := false
var music := preload("music.gd").new()
var cabin
var windshield := preload("windshield.gd").new()
var exterior_wipers := preload("exterior_wipers.gd").new()
var vehicle_lights := preload("vehicle_lights.gd").new()
var car_model
var coachwork = preload("coachwork.gd").new()
var apartment := preload("home_view.gd").new()
# Pier benches, lamps and boats. Absent in builds without their data.
var waterfront
var tracks := preload("sand_tracks.gd").new()
var last_eye: Vector3
var panel
var traffic_mesh
var lamps := []
var blink_clock := 0.0

func _ready():
	var args = OS.get_cmdline_user_args()
	capture = args.has("--capture")
	offscreen_capture = capture and args.has("--offscreen")
	# The default filter leaves its sampling pattern on skin at the edge of
	# the sun. One step up costs 0.1 to 0.3 ms on an M2.
	if not args.has("--economy") and RenderingServer.get_current_rendering_method() == "forward_plus":
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	# Four samples keep plank gaps, wires and lane lines whole. Economy makes
	# do with two, and smooths what is left like everyone else.
	if args.has("--economy"): get_window().msaa_3d = Viewport.MSAA_2X
	# The player's window uses every pixel of a Retina panel. Captures and
	# trials keep the size they ask for, so their pictures stay comparable.
	if not capture and not args.has("--capture-trial"):
		DensePanel.fit(get_window(), Vector2i(1280, 720))
		print("Window ", get_window().size, " pixels, 3D at ", get_window().scaling_3d_scale, " with mode ", get_window().scaling_3d_mode)
	if offscreen_capture:
		# Wait until the scene tree is ready before changing viewport.
		await get_tree().process_frame
		var target := CaptureLab.attach(get_tree().root)
		reparent(target, false)
	add_child(lead)
	add_child(scenery)
	scenery.setup()
	game = load("res://game.gd").new()
	add_child(game)
	game.capture = capture
	game.setup(JSON.parse_string(FileAccess.get_file_as_string(DATA+"route.json")))
	game.camera.set_cull_mask_value(4,false)
	game.photographed.connect(take_photo)
	game.camera.far = 2200.
	game.camera.near = .035
	pacific = load("res://pacific.gd").new()
	add_child(pacific)
	pacific.data_path = DATA+"pacific.bin"
	pacific.setup()
	game.road.shelter.bind(pacific.rain_material)
	if ResourceLoader.exists("res://waterfront.gd") and load("res://waterfront.gd").available():
		waterfront = load("res://waterfront.gd").new()
		add_child(waterfront)
		waterfront.setup(scenery, game.road)
	add_child(music)
	scenery.station_lighting()
	add_child(apartment)
	apartment.setup(game.road.home)
	add_child(foley)
	foley.setup(pacific.sound,game)
	car_model = scenery.model("vehicle")
	game.car.add_child(car_model)
	exterior_wipers.setup(scenery)
	game.car.add_child(vehicle_lights)
	cabin = scenery.model("cockpit")
	game.car.add_child(cabin)
	scenery.setup_window(car_model, cabin)
	coachwork.setup(car_model, scenery)
	# After the paint has its own shader, so only lenses are left to match.
	vehicle_lights.setup_signals(car_model)
	cabin.add_child(windshield)
	windshield.setup(cabin, scenery.driver_window)
	vehicle_lights.setup_cabin(cabin, pacific.sun, scenery.motion, windshield.parts)
	for part in cabin.find_children("*","MeshInstance3D",true,false):
		part.layers = 2
	setup_mirrors()
	traffic_mesh = scenery.model("traffic")
	var fleet = ShaderMaterial.new()
	fleet.shader = preload("res://fleet.gdshader")
	for i in game.traffic.size():
		var vehicle = game.traffic[i]
		var model = traffic_mesh.duplicate()
		vehicle.add_child(model)
		var body = model.find_child("FleetBody",true,false)
		if body:
			body.material_override = fleet
			lamps.append({"node":body, "slot":i, "previous":0., "hold":0.})
	traffic_mesh.free()
	if ResourceLoader.exists("res://people.gd"):
		people = load("res://people.gd").new()
		add_child(people)
		people.landscape = scenery.landscape
		people.setup(game)
	if capture:
		await capture_all(args[args.find("--capture")+1])
	else:
		sync_world(.016,true)

func _unhandled_key_input(event):
	if capture or not event.pressed or event.echo: return
	match event.keycode:
		KEY_N:
			game.flow.density = (game.flow.density+1)%3
			game.flow.place(game)

func _process(delta):
	collect_photos()
	if not capture and game != null:
		pacific.set_muted(game.muted or game.paused)
		music.sync(game.music_track, game.music_volume, game.paused or game.music_paused, game.muted)
		if not game.paused:
			sync_world(delta,false)
		elif panel and cabin.visible:
			panel.update_panel(game, true, 0.0, false)

func sync_world(dt,instant):
	var eye = game.camera.global_position
	var cut: bool = instant or eye.distance_to(last_eye)>150.
	scenery.stream(eye,cut)
	apartment.sync(game,dt,cut)
	last_eye = eye
	# F commits the destination immediately, but the camera stays at
	# the driver's eye while the arm comes back through the window.
	var withdrawing = game.boarding != null and game.boarding.cockpit and game.reach > 0
	cabin.visible = game.driver_view or withdrawing
	car_model.visible = not cabin.visible
	# Body and cabin ride the same springs. scenery.animate keeps the wheels down.
	car_model.transform = game.chassis.body()
	cabin.transform = car_model.transform
	scenery.animate(game,dt)
	if cabin.visible: windshield.sync(game.wipers, game.rain, game.speed)
	if car_model.visible: exterior_wipers.sync(game.wipers.angle)
	update_lamps(dt)
	lead.update_lead(game)
	if panel: panel.update_panel(game, cabin.visible, dt, cut)
	pacific.sound.shelter = game.road.shelter.amount(eye)
	pacific.sound.cabin = cabin.visible
	pacific.sound.speed = abs(game.speed)
	pacific.sound.aperture = game.aperture
	pacific.sound.honking = game.honking
	pacific.sound.load = absf(game.thrust) / 4.0
	pacific.sound.night = 1.0 - pacific.daylight
	if scenery.station_light: pacific.rig.local_level = scenery.station_light.adapt(eye, dt, cut)
	pacific.update_world(game.camera,game.hour,game.rain)
	if waterfront: waterfront.sync(pacific, eye, game.rain, scenery.night, 1.0 if cut else dt)
	scenery.environment_sync(game.camera, pacific.rig, cut)
	coachwork.weather(pacific.daylight, game.rain)
	scenery.breeze(pacific.clock,game.rain)
	scenery.facade.set_shader_parameter("windowSun", pacific.sun.global_basis.z)
	scenery.facade.set_shader_parameter("night", 1.0 - pacific.daylight)
	scenery.facade.set_shader_parameter("rain", game.rain)
	mirrors.update(game, cabin.visible, dt, cut, capture, pacific.daylight)
	if cabin.visible: vehicle_lights.outside(pacific.cabin_sky, pacific.cabin_sun)
	vehicle_lights.update(game.driving or withdrawing, cabin.visible, pacific.daylight, game.rain, game.aperture, game.lamp_mode)
	if people:
		people.update_people(game,dt)
		people.indoors(cabin.visible, game.car.global_transform, pacific.cabin_sky, pacific.cabin_sun)
		# Keep the wearer's face in the mirror but out of their own view.
		var home_view: bool = game.first_person and game.road.home.close_camera(game.feet)
		people.player.body_mesh.layers=8 if home_view else 1|preload("vehicle_lights.gd").DRIVER_MASK
		for part in people.player.head:
			part.layers=8 if home_view else 1
			if home_view: part.visible=true

	# Sample the planted foot only after animation and leg adjustment.
	tracks.update(game,scenery.terrain,dt,people)
	if not capture: foley.update(game,people,apartment.door.position.x,dt)

# The player's own indicators share the traffic's beat, starting lit.
var signal_clock := 0.
var foley := preload("foley.gd").new()
var signal_lit := false

func update_signals(dt):
	var side: int = 2 if game.hazard else game.signal_side
	signal_clock = fmod(signal_clock+dt,.78) if side else 0.
	var lit := side!=0 and signal_clock<.425
	if lit!=signal_lit:
		signal_lit=lit
		if side: pacific.sound.tick(lit)
	game.blink=side if lit else 0
	vehicle_lights.signal_lamps(game.blink)

# Save what the camera sees, without the panels, where photos live.
var photo_folder := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Wanderlust")
var photos := {}

func take_photo():
	if capture or game.posing: return
	var folder := photo_folder
	DirAccess.make_dir_recursive_absolute(folder)
	game.posing=true
	game.hud.visible=false
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	game.posing=false
	game.hud.visible=true
	var stamp := Time.get_datetime_string_from_system().replace(":",".").replace("T"," at ")
	var file := folder.path_join("Wanderlust "+stamp+".png")
	var copy := 1
	while photos.has(file) or FileAccess.file_exists(file):
		copy += 1
		file = folder.path_join("Wanderlust %s (%d).png" % [stamp,copy])
	# Encoding a Retina picture takes long enough to drop frames.
	var result := {"saved":false}
	photos[file] = {"result":result, "task":WorkerThreadPool.add_task(func(): result.saved=picture.save_png(file)==OK)}

func collect_photos(wait := false):
	for file in photos.keys():
		if not wait and not WorkerThreadPool.is_task_completed(photos[file].task): continue
		WorkerThreadPool.wait_for_task_completion(photos[file].task)
		if not wait: game.notify("Photo saved · Pictures, Wanderlust" if photos[file].result.saved else "Could not save the photo")
		photos.erase(file)

# Quitting straight after a photo still finishes the file.
func _exit_tree():
	collect_photos(true)

func update_lamps(dt):
	update_signals(dt)
	blink_clock = fmod(blink_clock+dt,0.78)
	var night = 1.-smoothstep(0.,.22,sin((game.hour-6.)*PI/12.))
	var visibility = maxf(game.rain*.57,night)
	for lamp in lamps:
		var actor = game.flow.actors[lamp.slot]
		var braking = lamp.previous-actor.v > dt*1.12
		lamp.previous = actor.v
		lamp.hold = .29 if braking else maxf(0.,lamp.hold-dt)
		var direction = actor.blink if blink_clock < .425 else 0
		lamp.node.set_instance_shader_parameter("lights",Vector3(direction,float(lamp.hold>0),visibility))

func capture_all(dir):
	var views = JSON.parse_string(FileAccess.get_file_as_string(DATA+"views.json"))
	var output = {}
	var camera = game.camera
	for v in views:
		game.preset(v.preset)
		game.hour = v.hour
		game.rain = v.get("rain",0.)
		game.charging = v.get("charging",false)
		pacific.clock = v.get("time",4.)
		if v.has("car"):
			game.car.position = scenery.vector(v.car)
			game.car.rotation.y = v.heading
		if v.has("eye"):
			camera.global_position = scenery.vector(v.eye)
			if v.has("aim"): camera.look_at(scenery.vector(v.aim))
			else: camera.rotation = scenery.vector(v.angle)
			camera.fov = v.fov
		sync_world(.016,true)
		# Resolve the canopy field before reading a fixed pose.
		for i in 90:
			if not scenery.environment_settling(): break
			if offscreen_capture:
				await CaptureLab.draw(get_tree())
			else:
				await RenderingServer.frame_post_draw
			scenery.environment_sync(camera, pacific.rig)
		if scenery.environment_settling():
			push_error("Unresolved environment at "+v.id)
			get_tree().quit(1)
			return
		# The mirrors drew once on arrival, before the scenery settled.
		mirrors.update(game,cabin.visible,0.,true,true,pacific.daylight)
		for i in 5:
			if offscreen_capture:
				await CaptureLab.draw(get_tree())
			else:
				await RenderingServer.frame_post_draw
		var viewport = get_viewport()
		var image = viewport.get_texture().get_image()
		if image == null or image.is_empty():
			push_error("Missing render for "+v.id)
			get_tree().quit(1)
			return
		var file = dir.path_join(v.id+".png")
		var result = image.save_png(file)
		if result != OK:
			push_error("Cannot save "+file)
			get_tree().quit(1)
			return
		output[v.id] = {"camera":str(camera.global_position),"fov":camera.fov,"tiles":scenery.loaded.size(),"calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
		var landscape = scenery.landscape
		if RenderingServer.get_current_rendering_method() == "forward_plus":
			if not landscape or landscape.crown_count <= 0 or landscape.grounded_count <= 0 or landscape.field.count() <= 0 or landscape.field.captures <= 0:
				push_error("Missing landscape or inactive environment field at "+v.id)
				get_tree().quit(1)
				return
			output[v.id]["landscape"] = {
				"crowns": landscape.crown_count,
				"materials": landscape.grounded_count,
				"registered": landscape.field.count(),
				"captures": landscape.field.captures,
			}
		if scenery.buildings:
			output[v.id]["buildings"] = scenery.buildings.counts()
		if scenery.coast:
			output[v.id]["shore"] = scenery.coast.counts()
		if scenery.flora:
			output[v.id]["flora"] = scenery.flora.counts()
		output[v.id]["lab"] = FrameLab.camera_record(camera,image)
		output[v.id]["hour"] = game.hour
		output[v.id]["rain"] = game.rain
		print("Captured ",file," ",output[v.id])
	FileAccess.open(dir.path_join("metrics.json"),FileAccess.WRITE).store_string(JSON.stringify(output,"  "))
	get_tree().quit()

var mirrors := preload("mirrors.gd").new()
func setup_mirrors():
	for key in scenery.motion:
		var item = scenery.world.rig[key]
		if item.role == "display":
			var display = SubViewport.new()
			display.size = Vector2i(768,470)
			display.disable_3d = true
			add_child(display)
			panel = preload("res://dashboard.gd").new()
			display.add_child(panel)
			var screen = StandardMaterial3D.new()
			screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			screen.albedo_texture = display.get_texture()
			screen.cull_mode = BaseMaterial3D.CULL_DISABLED
			scenery.motion[key][0].material_override = screen
		if item.role != "mirror": continue
		var lens = item.lens
		var viewport = SubViewport.new()
		viewport.size = Vector2i(320,roundi(320.*lens.span[1]/lens.span[0]))
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		viewport.world_3d = get_world_3d()
		add_child(viewport)
		var cam = Camera3D.new()
		cam.cull_mask = 1
		cam.fov = lens.fov
		cam.far = 650
		viewport.add_child(cam)
		var mirror = scenery.motion[key][0]
		var mat = ShaderMaterial.new()
		mat.shader = preload("res://mirror.gdshader")
		mat.set_shader_parameter("rear_view", viewport.get_texture())
		mat.set_shader_parameter("curvature", 0.175 if lens.toe != 0 else 0.025)
		mirror.material_override = mat
		mirrors.add(viewport, cam, lens, mat)

extends SceneTree
# Malibu's beach on the GPU at the two ways onto the sand: the relief is
# baked and measured, deposits are counted, the ground is continuous from
# the road's edge to the last tide's line, and the dry and damp diagnostic
# is read from pictures of dry sand and of the damp face in two lights,
# with the beach pass on and off. Scenery and sea alone: no people,
# traffic, vehicle or saves. Needs a renderer and a staged project.
#   godot --path PROJECT --audio-driver Dummy --script coast_views.gd -- [OUT] -NSAppSleepDisabled YES
# OUT, where given, must exist: it receives the pictures and coast.json.
#
# Frames are forced one at a time into a viewport of the test's own, with
# the engine's render loop off, so the test also runs on a locked or
# sleeping Mac (see environment_views.gd).
const LIGHTS := [10.5, 17.3]
# Damp sand's luminance as a share of dry sand's in open sun. Photographs
# of Surfrider and Zuma give 0.5 to 0.7 (docs/godot-beach.md).
const DAMP_OVER_DRY := Vector2(0.45, 0.82)
# Dry sand in open sun: red and blue over green, linear. The same
# photographs give 1.07 to 1.22 and 0.65 to 0.86.
const DRY_R_G := Vector2(1.04, 1.3)
const DRY_B_G := Vector2(0.58, 0.9)
var failed := false


class Site extends Node3D:
	var scenery = preload("res://scenery.gd").new()


func check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)


func settle(frames: int):
	for i in frames:
		await process_frame
		RenderingServer.force_draw(false)


func _initialize():
	run.call_deferred()


func run():
	var args := OS.get_cmdline_user_args()
	var out := ""
	if not args.is_empty() and not args[0].begins_with("-"):
		out = args[0]
		if not DirAccess.dir_exists_absolute(out):
			push_error("Usage: -- [existing folder]")
			quit(1)
			return
	var Coast = load("res://coast.gd")
	var site := Site.new()
	root.add_child(site)
	var scene = site.scenery
	site.add_child(scene)
	scene.setup()
	var sea = load("res://pacific.gd").new()
	site.add_child(sea)
	sea.set_muted(true)
	sea.setup()
	var stage := SubViewport.new()
	stage.size = Vector2i(1280, 720)
	stage.msaa_3d = root.msaa_3d
	stage.positional_shadow_atlas_size = root.positional_shadow_atlas_size
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	site.add_child(stage)
	RenderingServer.render_loop_enabled = false
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.far = 2200.0
	camera.near = 0.035
	camera.fov = 58.0
	camera.make_current()
	var road = load("res://road.gd").new(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	check(scene.get("coast") != null, "the scenery has no coast")
	if scene.get("coast") == null:
		quit(1)
		return
	var coast = scene.coast
	var terrain: ShaderMaterial = scene.terrain
	var report := {"places": {}}
	var slowest := 0
	for station: float in Coast.ACCESS:
		var name := "station-%d" % station
		var frame: Transform3D = road.frame(station)
		var heights := func(x: float) -> float: return road.beach_y(station, x)
		var spots: Dictionary = Coast.probes(heights, frame)
		check(spots.size() == 3, name + " has no dry sand, tide line or damp face")
		if spots.size() != 3:
			continue
		var line: Vector3 = frame.affine_inverse() * spots.line
		# The way down: ground under every step from the road's edge of the
		# sand to the tide line, and no step a walker could not take.
		var steepest := 0.0
		var gaps := 0
		var before := NAN
		var x := -8.0
		while x >= line.x:
			var y: float = heights.call(x)
			if not is_finite(y):
				gaps += 1
			elif is_finite(before):
				steepest = maxf(steepest, absf(y - before) / 0.25)
			before = y
			x -= 0.25
		check(gaps == 0, "%s: %d gaps in the ground on the way to the tide line" % [name, gaps])
		check(steepest < 0.6, "%s: the way down is as steep as %.2f" % [name, steepest])
		var place := {"tide_line_from_road_m": -line.x, "steepest": steepest, "lights": {}}
		for hour: float in LIGHTS:
			var held := {}
			for art: float in [1.0, 0.0]:
				terrain.set_shader_parameter("shoreArt", art)
				for spot: String in ["dry", "damp"]:
					var at: Vector3 = spots[spot]
					# From standing height a step up the beach, looking down.
					camera.global_position = at + frame.basis * Vector3(1.3, 1.7, 0.0)
					camera.look_at(at)
					scene.stream(camera.position, true)
					scene.breeze(4.0, 0.0)
					sea.clock = 4.0 - sea.get_process_delta_time()
					sea.update_world(camera, hour, 0.0)
					await settle(8)
					scene.environment_sync(camera, sea.rig)
					var waited := 0
					while scene.environment_settling() and waited < 120:
						await settle(1)
						scene.environment_sync(camera, sea.rig)
						waited += 1
					slowest = maxi(slowest, waited)
					await settle(2)
					var picture := stage.get_texture().get_image()
					var tag := "%s-%s-%s-%s" % [name, spot, "low" if hour > 14.0 else "day", "art" if art > 0.5 else "plain"]
					if out != "":
						picture.save_png(out.path_join(tag + ".png"))
					var read: Dictionary = Coast.tone(picture, Rect2i(480, 280, 320, 200))
					# For the record, not a check: how uneven the sand reads at
					# the scale of a footprint. The rectangle shrunk to a tenth,
					# so grain averages away, and its luminance spread as a share
					# of its mean. The scan's own blotches score here too.
					var small := picture.get_region(Rect2i(480, 280, 320, 200))
					small.convert(Image.FORMAT_L8)
					small.resize(32, 20, Image.INTERPOLATE_LANCZOS)
					var sum := 0.0
					var squares := 0.0
					for b in small.get_data():
						sum += b
						squares += float(b) * b
					var count := 32.0 * 20.0
					read["spread"] = sqrt(maxf(squares / count - (sum / count) ** 2, 0.0)) / maxf(sum / count, 1.0)
					held["%s-%d" % [spot, int(art)]] = read
			terrain.set_shader_parameter("shoreArt", 1.0)
			var light := {
				"damp_over_dry": Coast.contrast(held["dry-1"], held["damp-1"]),
				"damp_over_dry_plain": Coast.contrast(held["dry-0"], held["damp-0"]),
				"dry": held["dry-1"], "damp": held["damp-1"], "dry_plain": held["dry-0"], "damp_plain": held["damp-0"],
			}
			place.lights["%.1f" % hour] = light
			print(name, " ", hour, " h ", light)
			check(light.damp_over_dry < light.damp_over_dry_plain, "%s at %.1f h: the pass does not darken damp sand against dry" % [name, hour])
			if hour < 14.0:
				check(light.damp_over_dry > DAMP_OVER_DRY.x and light.damp_over_dry < DAMP_OVER_DRY.y, "%s: damp over dry is %.2f" % [name, light.damp_over_dry])
				check(light.dry.r_g > DRY_R_G.x and light.dry.r_g < DRY_R_G.y and light.dry.b_g > DRY_B_G.x and light.dry.b_g < DRY_B_G.y,
						"%s: dry sand reads r/g %.2f b/g %.2f" % [name, light.dry.r_g, light.dry.b_g])
		report.places[name] = place
	var counts: Dictionary = coast.counts()
	report["coast"] = counts
	report["settle_frames"] = slowest
	print("coast ", counts)
	check(counts.baked and counts.get("tread_relief_m", 0.0) > 0.03 and counts.get("tread_relief_m", 1.0) < 0.16, "the trodden sand was not baked with relief: %s" % counts)
	check(counts.get("ripple_relief_m", 0.0) > 0.003 and counts.get("tread_steepest", 0.0) > 0.3, "the relief is flat: %s" % counts)
	check(counts.access == Coast.ACCESS.size(), "ways onto the sand: %s" % counts.access)
	check(counts.deposit_layers >= 5 and counts.deposit_slots > 1000 and counts.deposit_plates == 2 and counts.deposit_plate_texels > 0, "deposits: %s" % counts)
	check(slowest < 60, "the coast took %d frames to settle" % slowest)
	if out != "":
		FileAccess.open(out.path_join("coast.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	print("COAST VIEWS FAILED" if failed else "COAST VIEWS OK")
	site.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)

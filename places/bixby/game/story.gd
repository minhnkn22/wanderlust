extends Node3D
## The story on a model street: a journey out of data, places that are still plain blocks, Atum World's Walker and Ride and its panels, and saves of its own.

const Through := preload("res://story/through.gd")
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
const PacificLight := preload("res://story/pacific_light.gd")
const Sheet := preload("res://addons/anka_world/streets/sheet.gd")
const Dash := preload("res://addons/anka_world/streets/dash.gd")
const Hands := preload("res://story/hands.gd")
const Heard := preload("res://story/heard.gd")
const Player := preload("res://addons/anka_world/people/player.gd")
const CarBody := preload("res://addons/anka_world/vehicles/car.gd")
const Shoulder := preload("res://addons/anka_world/camera/shoulder.gd")
const Walker := preload("res://addons/anka_world/walking/walker.gd")
const Town := preload("res://addons/anka_world/streets/town.gd")
const Ride := preload("res://addons/anka_world/streets/ride.gd")
const Parking := preload("res://addons/anka_world/streets/parking.gd")
const Road := preload("res://addons/anka_world/onward/road.gd")
const Roadside := preload("res://addons/anka_world/streets/roadside.gd")
const Later := preload("res://addons/anka_world/onward/later.gd")
const Scanned := preload("res://addons/anka_world/environment/scanned.gd")
const Surface := preload("res://addons/anka_world/landscape/ground.gd")
const Wet := preload("res://addons/anka_world/weather/wet.gd")
const Keep := preload("res://addons/anka_world/interface/keep.gd")
const Panel_ := preload("res://addons/anka_world/display/panel.gd")
const Ahead := preload("res://addons/anka_world/display/ahead.gd")
const Cast := preload("res://story/cast.gd")
const Surroundings := preload("res://addons/anka_world/vehicles/surroundings.gd")
const Journey := preload("res://journey.gd")
const Older := preload("res://older.gd")
const Shell := preload("res://story/shell.gd")
const Album := preload("res://story/album.gd")
const StoryHud := preload("res://story/hud.gd")
const Words := preload("res://story/words.gd")
const Plate := preload("res://story/plate.gd")
const Wayside := preload("res://story/wayside.gd")
const Pilot := preload("res://story/pilot.gd")
const Traveller := preload("res://story/traveller.gd")
const Attraction := preload("res://story/places/attraction.gd")

const WALK := 1.4
const RUN := 3.2
# Seconds for each card of the opening, long enough to read it twice.
const SHOT := 7.5
const MPH := 0.44704
## The steps of + and -, and the most that this car does, both in miles an hour.
const CRUISE_STEP := 5
const CRUISE_MOST := 155
const ARM := 3.28
const TOWN_PATH := "res://data/story/town"
const ANCHORS := ["door", "counter", "seat", "desk", "bay"]
const CAR := "res://assets/cars/model_y"
const BUBUEYS_PARCELS := [
	"res://assets/people/lookout",
	"res://assets/story/sm_bubueys/plants",
	"res://assets/story/sm_bubueys/guests",
	"res://assets/story/sm_bubueys/scans",
	"res://data/story/sm_bubueys/room_light",
]
const CAFE_SOUNDS := "res://assets/sounds/cafe"
const PARKED_PARCEL := "res://assets/cars/sm_parked"
const ROAD_SCANS_PARCEL := "res://assets/road_scans"
const ROAD_SCANS_MANIFEST := "res://data/road_scans.json"
const FIGURES := ["pf", "pm"]
const FIGURE := "res://assets/people/players/%s"
const FOV := 62.0
const VIEW_NAMES := {"chase": "Chase view", "wide": "Wide view", "hood": "Hood view", "seat": "Driver's seat"}
const ROAD_SOON := 1200.0
const NO_LINE := 8.0
## So many surveyed stretches of 3.5 km are fetched before they are needed: about 15 MB. A detailed one counts as ten (story/through.gd), so in Big Sur it is three of those, some 20 to 50 MB each.
const KEEPS_AHEAD := 24
## Metres from the entry of a town beyond which a saved trip opens behind the curtain on a page.
const AFAR := 250.0

var saves := "user://story-preview-v1"
var legacy_malibu_saves := ""
var legacy_road_saves := ""
var journey_path := "res://data/journey.json"
## Milliseconds to wait for remote scans or stretch files before giving up and leaving the current scene playable.
var road_load_timeout_ms := 60000
# Whether all that one saw stood when the last curtain in a town lifted, for the check of the page.
var _stood := true

var rig := Rig.new()
var air := PacificLight.new()
var clock := Clock.new(34.01, 20.0, 8.1)
var _eye_level := 1.0
var _viewer := Transform3D()
var town := Town.new()
var walker := Walker.new()
var ride: Ride
var dash: Dash
var ears := Heard.new()
var hands := Hands.new()
# Asked to get out while an arm was still in the window.
var _to_leave := false
var road: Road
var later := Later.new()
var camera := Camera3D.new()
var album := Album.new()
var hud: StoryHud
var wayside := Wayside.new()
var pilot := Pilot.new()
var plate := Plate.new()
## Their name, their colours and the screen for both.
var traveller := Traveller.new()
## The menu at a counter.
var counter: Control:
	get: return hud.counter
## The stop that the player follows, or "" for the next one.
var tracked := ""
## Miles an hour that the car keeps, whoever steers. 0: as the signs say, or as the foot does.
var cruise := 0
## How near the eye is, from the wheel of the mouse: smaller is nearer.
var zoom := 1.0
var _rode := false
var _trip_rows := []
var _trip_rows_at := -9999
var keep: Keep
var journey := Journey.new()
var ahead := Ahead.new()

var shells := {}
var extra_shells := {}
var _town_attractions: Array = []
var _sat_secs := 0.0
var _surf_secs := 0.0
var yaw := PI * 0.5
var pitch := 0.0
# The view on foot: over the shoulder if there is somebody to see, else out of their eyes.
var shoulder := Shoulder.new()
var over_shoulder := true
# The player's own figure, people/player.gd, or null.
var you: Player
var _foot_speed := 0.0
var who := "pf"
var figure_fmt := FIGURE
var _saved_who := ""
var _want_who := ""
var _figure_bringing := false
var _figure_rests := 0
var _figure_tries := 0
# On the way to the car's door, and then "in" or "out" while they pass through it.
var _to_door := false
var _door_way := []
var _wished := false
var _door_time := 0.0
var _crossing := ""
# The eye goes over to somebody who has got out.
var _ease_from := Transform3D()
var _ease := 1.0
## A camera of its own films the trip, and the traveller is to be seen: tools/film.gd.
var filming := false
# The page has the keyboard: somebody writes or plays there.
var _typing := false
# Seconds since somebody last looked round by themselves.
var _looked := 0.0
var kept := {}
var _cued := {}
var _mounted_scene := ""
# How far the opening's present shot has come, from 0 to 1.
var _shot := 0.0
var _filmed := -1
# The page shows its opening film over the game: see _watch().
var _watched := false
# Warmup frames behind the initial curtain in a browser: wheel, room, out the door, then reveal.
var _warm := -1
var _restoring_road := false
var _retry_restore := Callable()
var _bringing_bubueys := false
var _bringing_scans := false
var _scans_ready := false
var _scans_loaded := {}
var _warm_ground := {}
var _road_scans: RefCounted
var _road_way := -1
var route := Through.new()
var _direction := 1
var _road_on := false
# First point on an unloaded neighbour. Only a live assisted drive may
# resume itself, and only while the driver has not touched the controls.
var _resume_at := Vector3.INF
var _looked_ahead := ""
var _travelling := false
var _road_place := {}
var _lit_hour := -99.0
var _auto_stop := {}
var _auto_need := ""
var _auto_wait := 0.0
var _auto_rest_min := 0
var _auto_pending := false
var _auto_succeeded := false
var _auto_ahead_id := ""
var _refused_stops := {}
var _aside_save := {}
const MISSING_STRETCH_NOTICE := "That save is from a part of the road this version does not have. It is kept safe. Press G to drive on, or T to choose a stop."
var _was_by_itself := false
var _debug_cruise := 0.0
var _debug_route := PackedInt32Array()
var _debug_route_stretch := ""
var _debug_route_idx := 0
var _debug_route_s := 0.0
var _debug_waited_ground := false
var _lamps := 0
var _line_turned := 0.0
var _line_walked := 0.0
var _line_drove := 0.0
var _line_last_yaw := 0.0
var _line_last_pitch := 0.0
var _line_last_pos := Vector3.INF
var _debug_near := 0.0
var _debug_near_at := Vector3.ZERO
var _debug_near_here := ""
var _debug_near_last := {}


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	ahead.enabled = OS.has_feature("web")
	if not journey.open(journey_path):
		push_error("Could not open journey data: " + journey_path)
		return
	route.open(journey)
	# A link into a drive must never replace the traveller's own trip or album.
	var drive := ""
	if OS.has_feature("web"):
		drive = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('drive') || ''"))
	if not journey.data.get("drives", {}).has(drive): drive = ""
	if not drive.is_empty(): saves += "-" + drive
	clock.hour = journey.hour
	clock.declination = float(journey.data.get("start", {}).get("declination", clock.declination))
	clock.held = true

	add_child(later)
	add_child(rig)
	rig.setup(PacificLight.profile())
	add_child(air)
	air.setup(rig)
	# Two steps over 90 m are enough for a street and halve what the shade costs.
	rig.sun.directional_shadow_max_distance = 90.0
	rig.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# Less draws fine stripes on open ground when the sun is low.
	rig.sun.shadow_bias = 0.06
	rig.sun.shadow_normal_bias = 3.0
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	add_child(world)

	_mount_scene(journey.active_scene)
	var t_scene := Time.get_ticks_msec()
	var spawn := _origin_spawn()
	walker.place(spawn)
	# One wakes looking at the door.
	var door := venue_anchor(str(journey.data.get("origin", "")), "door")
	if door.is_finite(): yaw = atan2(spawn.x - door.x, spawn.z - door.z)
	walker.facing = yaw

	_setup_car()
	you = Cast.figure()
	add_child(you)
	you.finished.connect(func(_how): _crossing = "")
	if not you.open(FIGURE % who):
		push_error("Nobody to be seen: %s" % FIGURE % who)
		you.queue_free()
		you = null
	hands.setup(self)
	if you: hands.of(FIGURE % who)
	traveller.setup(self)
	traveller.wear()
	var t_car := Time.get_ticks_msec()

	camera.fov = FOV
	camera.near = 0.05
	camera.far = 2000.0
	add_child(camera)

	rig.sun_direction = clock.sun()
	_tell_air()
	rig.update_light()
	rig.update_sky()
	get_tree().call_group("coastal_lights", "light", 1.0 - rig.day)
	for sh: Shell in shells.values(): _light_place(sh)

	Panel_.fit(get_window(), Vector2i(1280, 720))
	get_window().size_changed.connect(_fill_window)
	_fill_window()
	hud = StoryHud.new()
	add_child(hud)
	hud.setup(self)
	_setup_line()
	add_child(album)
	album.setup(self)
	add_child(wayside)
	wayside.setup(self)
	pilot.setup(self)
	plate.setup(self)

	add_child(ears)
	ears.setup(self)

	keep = Keep.new(saves, Older.VERSION, Older.upgrade)
	keep.every = 5.0 if OS.has_feature("web") else 12.0
	var like := snapshot()
	# A trip from before one could choose is to be known by that.
	like.erase("traveller")
	var saved_data := Older.read_story(keep, like)
	if keep.trouble != "":
		hud.say(keep.trouble, 7.0)
	# Keep can return a usable reserve alongside a warning about the newest file.
	if not saved_data.is_empty():
		_restore(saved_data)
		if not _restoring_road and journey.scene_spec(saved_data.journey.active_scene).has("road") and road == null:
			_set_aside_missing_save()
	elif not drive.is_empty() and not keep.has("auto"):
		traveller.skip()
		_begin_drive(journey.data.drives[drive])
	elif not keep.has("auto"):
		var m_prefix := legacy_malibu_saves
		var r_prefix := legacy_road_saves
		if m_prefix == "" and saves == "user://story-preview-v1" and DisplayServer.get_name() != "headless":
			m_prefix = Older.MALIBU_SAVE_PREFIX
		if m_prefix != "" or r_prefix != "":
			var imported := Older.import_read_only(m_prefix, r_prefix)
			if imported.get("ok", false):
				_restore(imported.data)
				hud.say("Imported trip from %s" % ("Malibu" if str(imported.source) == "malibu" else "previous road save"), 5.5)

	_sync_camera(0.0)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__storyCmds ??= []; window.storyDebug = { _q: (c) => window.__storyCmds.push(c), view: (v, a) => window.__storyCmds.push('view:' + (v ? v + ':' + a : '')), look: (x, y, z, lx, ly, lz) => window.__storyCmds.push(x === undefined ? 'look:' : 'look:' + [x, y, z, lx, ly, lz].join(':')), lookAt: (tx, tz, d, h) => window.__storyCmds.push('look_at:' + [tx, tz, d ?? 45, h ?? 18].join(':')), setHour: (h) => window.__storyCmds.push('hour:' + h), setBattery: (p) => window.__storyCmds.push('battery:' + p), setFood: (p) => window.__storyCmds.push('food:' + p), walkToAnchor: (v, a) => window.__storyCmds.push('anchor:' + v + ':' + a), jumpScene: (s) => window.__storyCmds.push('scene:' + s), goPoint: (x, z, yaw) => window.__storyCmds.push('point:' + x + ':' + z + ':' + (yaw ?? 0)), goBeforeJoin: (d) => window.__storyCmds.push('before_join:' + (d ?? 900)), cruise: (mps) => window.__storyCmds.push('cruise:' + (mps ?? 0)), goStretch: (id, x, z) => window.__storyCmds.push('stretch:' + id + ':' + x + ':' + z), saveNow: () => window.__storyCmds.push('save'), setRoadTimeout: (ms) => window.__storyCmds.push('road_timeout:' + ms) };")
		ahead.curtain(false)
		hud.curtain.visible = true
		hud.curtain.color.a = 1.0
		if not _restoring_road:
			_warm = 0
		print("STORY BOOT %d ms (scene %d, car %d)" % [Time.get_ticks_msec() - t0, t_scene - t0, t_car - t_scene])
	print("STORY READY at %s" % [walker.body])


## Opens a candidate Town without disturbing the currently mounted scene. Returns null on failure.
func _prepare_town(at: String) -> Town:
	if not FileAccess.file_exists(at.path_join("town.json")):
		push_warning("No installed street plan in " + at)
		return null
	var next := Town.new()
	if OS.has_feature("web"):
		next.later = later
	add_child(next)
	# What its streets are made of, if the scene names somebody who knows.
	for spec: Dictionary in journey.data.get("scenes", {}).values():
		if spec.get("town", "") != at or not spec.has("looks"): continue
		var looks: GDScript = load(spec.looks)
		next.materials = looks.materials()
		next.reach = looks.REACH
	if not next.open(at):
		push_error("The story's streets failed to open: " + at)
		next.free()
		return null
	return next


## The streets of a scene, named by `town` in the journey. Whoever is in the car stays in it.
func _open_town(at: String, around: Vector3, retiring_road: Road = null, prepared: Town = null) -> bool:
	if prepared == null and road == null and retiring_road == null and town.folder == at and not town.plan.is_empty():
		return true
	var next := prepared if prepared != null else _prepare_town(at)
	if next == null:
		return false
	var last := town
	var owned_by_road := (retiring_road != null and retiring_road.here != null and last == retiring_road.here.town) or (road != null and road.here != null and last == road.here.town)
	var old_net = ride.traffic.net if (ride and ride.traffic) else null
	town = next
	walker.setup(town.footing)
	if ride:
		ride.carry_over(town, Vector3.ZERO)
		_fit_dash()
	# Free retiring road (and its stretches) AFTER ride.carry_over() reads its old net/footing,
	# and BEFORE _fill_town() loads the next place's sections.
	_free_road(retiring_road)
	if old_net != null and (ride == null or ride.traffic == null or ride.traffic.net != old_net) and not owned_by_road:
		if old_net.has_method("release_memory"): old_net.release_memory()
	if not owned_by_road and last != null and last != town:
		if last.footing: last.footing.release_memory()
		last.close()
		last.free()
	# In a browser, fill only the immediate neighbourhood before the first card; town.follow() streams the rest while one wakes up.
	_fill_town(around, 160.0 if OS.has_feature("web") else INF)
	return true


func _occupied_points() -> Array:
	var pts: Array = [walker.body]
	if ride != null:
		pts.append(ride.car.position)
	return pts


func _set_aside_missing_save() -> void:
	var all_auto := keep.all(["auto"])
	if not all_auto.is_empty():
		_aside_save = all_auto[0]
		keep.aside(_aside_save)
	keep.refuse("auto", Keep.SHUT)
	hud.say(MISSING_STRETCH_NOTICE, 7.0)


func _release_aside_save() -> void:
	if not _aside_save.is_empty():
		keep.aside(_aside_save)
		_aside_save = {}


## All that stands near, before anybody sees it. The rest comes on the way.
func _fill_town(around: Vector3, limit := INF) -> void:
	# Threadless web exports can stall in WorkerThreadPool polling: here they are read in place.
	if not OS.has_feature("web") and DisplayServer.get_name() != "headless":
		town.fill(around)
		return
	var packed: bool = town.plan.get("packed", false)
	var near_limit := minf(town.reach, limit)
	for row in town.plan.get("sections", []):
		var id: String = row.id
		if town.shown.has(id) or town.distance(id, around) >= near_limit:
			continue
		var path := town.folder.path_join(id + ".glb.bin")
		if not FileAccess.file_exists(path):
			continue
		var node := Town._read(path, packed)
		if node == null:
			push_error("Unreadable section " + id)
			continue
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				mesh.set_surface_override_material(i, town.material(mesh.mesh.surface_get_material(i).resource_name))
		node.name = id
		town.shown[id] = node
		town.add_child(node)
		town.came.emit(id, node)


func _bubueys_parcels_ready() -> bool:
	for p in BUBUEYS_PARCELS:
		if not Later.whole(p):
			return false
	if OS.has_feature("web") and not Later.whole(PARKED_PARCEL, "ready") and not FileAccess.file_exists("res://assets/cars/vw_t1/far.glb.bin"):
		return false
	return true


func _bring_bubueys() -> void:
	ears.prefetch_cafe()
	if _bringing_bubueys:
		return
	_bringing_bubueys = true
	# Heard picks up the sound bank separately. A late recording must not hide the café.
	for p in BUBUEYS_PARCELS + [CAFE_SOUNDS]:
		later.bring(p, func() -> void: pass, 50.0)
	if OS.has_feature("web") and not Later.whole(PARKED_PARCEL, "ready") and not FileAccess.file_exists("res://assets/cars/vw_t1/far.glb.bin"):
		later.bring(PARKED_PARCEL, func() -> void: pass, 50.0, "ready")


func _drop_bubueys_packs() -> void:
	for p in BUBUEYS_PARCELS + [CAFE_SOUNDS]:
		later.cancel(p + ".pck")
		Later.drop_pack(p)
	_bringing_bubueys = false


static func _plain_wet(colour: Color, how := {}) -> Material:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.9
	return Wet.new().over(mat, how)


## The road's own edge, where the place's look tells of one (`roadside`): every stretch that brings a roadside.json gets its gravel, grass,
## rails and delineators as it comes. The stretch's page has to bring that file with it.
func _lay_roadside() -> void:
	var look: Dictionary = _road_place.get("look", {})
	if road == null or road is Through.Profile or not look.has("roadside") or _bare_road("roadside"): return
	var edge: Dictionary = look.roadside.duplicate(true)
	if _road_scans and _road_scans.has("gravel_road"): edge.gravel = _road_scans.picture("gravel_road", "diff")
	if edge.has("stones") and not DirAccess.dir_exists_absolute(str(edge.stones)): edge.erase("stones")
	Roadside.along(road, edge)


# The highway plan calls its double yellow line "line_centre". Town plans may mean white.
static func _centre_line() -> Material:
	return _plain_wet(Sheet.TINTS.line_yellow[1], {"level": true})


func _road_surfaces(place: Dictionary) -> Dictionary:
	if _road_scans == null:
		var scan_dir := ROAD_SCANS_PARCEL if DirAccess.dir_exists_absolute(ROAD_SCANS_PARCEL) else "res://assets/scans"
		_road_scans = Scanned.open(scan_dir)
	# Wet keeps every material it makes. Only this candidate should own its scans and finishes.
	var wet := Wet.new()
	var look: Dictionary = place.look
	return {
		"scans": _road_scans,
		"finishes": {
			"road": wet.over(_road_scans.surface("clean_asphalt"), {"level": true}),
			"dirt": wet.over(_road_scans.surface("gravel_road", _tone(look.get("dirt"), Color(1.37, 1.68, 1.81))), {"level": true}),
			"concrete_road": wet.over(_road_scans.surface("concrete_wall_008", Color(0.81, 0.82, 0.86)), {"level": true}),
			"line_centre": _centre_line(),
			"line_edge": _plain_wet(Color(0.66, 0.66, 0.63), {"level": true}),
			"pavement": _plain_wet(Color(0.42, 0.41, 0.39), {"level": true}),
			"wall": wet.over(_road_scans.surface("weathered_plank_siding"), {"puddles": 0.0}),
			"roof": _plain_wet(Color(0.2, 0.18, 0.16), {"puddles": 0.0}),
		},
		"bridges": {
			"concrete": wet.over(_road_scans.surface("concrete_wall_008", _tone(look.get("concrete"))), {"puddles": 0.0}),
			"masonry": wet.over(_road_scans.surface("rustic_stone_wall_02"), {"puddles": 0.0}),
			"pale_concrete": wet.over(_road_scans.surface("concrete_wall_008", Color(1.2, 1.24, 1.39)), {"puddles": 0.0}),
			"ashlar": wet.over(_road_scans.surface("seaworn_stone_tiles", Color(1.19, 1.28, 1.4), true, 4.0), {"puddles": 0.0}),
			"slate": wet.over(_road_scans.surface("rock_face_03", Color(0.69, 0.94, 1.11), true), {"puddles": 0.0}),
			"slate_blue": wet.over(_road_scans.surface("rock_face_03", Color(0.6, 0.81, 1.13), true), {"puddles": 0.0}),
			"slate_red": wet.over(_road_scans.surface("rock_face_03", Color(0.82, 0.81, 0.93), true), {"puddles": 0.0}),
			"sandstone": wet.over(_road_scans.surface("rock_face_03", Color(0.94, 0.98, 1.06), true), {"puddles": 0.0}),
			"cover": wet.over(_road_scans.surface("gravel_road", _tone(look.get("dirt"), Color(1.37, 1.68, 1.81)))),
			"steel": _plain_wet(Color(0.5, 0.51, 0.52), {"puddles": 0.0, "porous": 0.0}),
		},
	}


func _road_look(place: Dictionary, with_surfaces := true) -> Dictionary:
	var look: Dictionary = place.look
	var out := {
		"ground": look.ground,
		"sea": place.sea,
		"bind": rig.bind,
		"compress_land": not (OS.has_feature("web") and bool(JavaScriptBridge.eval("!!window.atumLandRaw"))),
		# The browser draws no mesh LODs: from so many metres on, land may be so many metres off, about a pixel.
		"far_land": [[420.0, 0.6], [1300.0, 2.0]] if OS.has_feature("web") and not bool(JavaScriptBridge.eval("!!window.atumLandFull")) else [],
		"reach": 1600.0 if OS.has_feature("web") else 4000.0,
	}
	if with_surfaces: out.merge(_road_surfaces(place))
	# Salt air, sun and eighty years of repairs. The scan is of new asphalt: what it lacks comes by rule (anka_world/landscape/aged.gdshaderinc).
	if not (OS.has_feature("web") and bool(JavaScriptBridge.eval("!!window.atumRoadNew"))):
		out.road_age = {"age": 1.0, "half_width": 4.3, "lines": {"line_centre": Color(0.34, 0.34, 0.33), "line_edge": Color(0.34, 0.34, 0.33)}}
	# What a place says of its own plants and of the cars that stand there, as onward/road.gd takes them.
	for more: String in ["plants", "cars"]:
		if look.has(more) and not (more == "plants" and _bare_road("plants")): out[more] = look[more]
	# In a browser every draw counts: `plants_web` is laid over `plants` there, word by word (fewer variants, broader squares, a shorter reach).
	if OS.has_feature("web") and out.has("plants") and look.has("plants_web"):
		out.plants = out.plants.duplicate(true)
		for word: String in look.plants_web:
			if look.plants_web[word] is Dictionary and out.plants.get(word) is Dictionary: out.plants[word].merge(look.plants_web[word], true)
			else: out.plants[word] = look.plants_web[word]
	return out


# For whoever measures what plants and roadside cost: a page told `window.atumBare = true` before it starts has the road without both, and told
# "plants" or "roadside" without that one.
func _bare_road(what: String) -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval("window.atumBare === true || window.atumBare === '%s'" % what))


# Three numbers of a place's data as a tint, or none.
func _tone(told, untold := Color.WHITE) -> Color:
	return Color(told[0], told[1], told[2]) if told is Array and told.size() == 3 else untold


## Detaches the active Road without clearing its stretches yet, so ride.carry_over() can still read old net/footing.
## `next`: where one goes, if it is no road. What both places share stays mounted.
## Call _free_road() on the returned Road right after carry_over() and before the next place fills.
func _detach_road(next_road := {}, next := {}) -> Road:
	if road == null:
		return null
	var old := road
	if ride and not ride.models.is_empty():
		ride.driver.release()
		ride.traffic.setup(ride.traffic.net)
		ride.models.clear()
		ride.fleet.dress([])
	if old.moved.is_connected(_on_road_moved):
		old.moved.disconnect(_on_road_moved)
	for parcel: String in journey.scene_spec(_mounted_scene).get("parcels", []):
		if parcel not in next_road.get("parcels", []) and parcel not in next.get("parcels", []): Later.drop_pack(parcel)
	road = null
	_road_on = false
	_resume_at = Vector3.INF
	_road_place = {}
	# A staged replacement shares the scan cache with this road.
	if next_road.is_empty():
		_road_scans = null
		_scans_ready = false
		_scans_loaded.clear()
		_warm_ground = {}
		Later.drop_pack(ROAD_SCANS_PARCEL)
	camera.far = 2000.0
	return old


func _free_road(old_road: Road) -> void:
	if old_road == null or not is_instance_valid(old_road):
		return
	for one in old_road.stretches.values():
		if is_instance_valid(one) and one.has_method("release_memory"):
			one.release_memory()
	old_road.free()


func _road_known_in_file(spec: Dictionary, sid: String) -> bool:
	var list_raw = JSON.parse_string(FileAccess.get_file_as_string(str(spec.get("road", ""))))
	if spec.has("profile") and list_raw is Dictionary: list_raw = list_raw.get("segments", [])
	if not list_raw is Array:
		return false
	for row in list_raw:
		if row is Dictionary and str(row.get("id", "")) == sid:
			return true
	return false


## A smaller page ships a complete, positive list of its own road packs.
## A listed pack whose fetch fails stays the player's actual destination.
static func _shorter_road(manifest: Dictionary, sid: String, fallback: String, web: bool) -> bool:
	return not web or (manifest.has(fallback) and not manifest.has(sid))


## Resolves the requested stretch against what is installed in `candidate.list`.
## Fallback to `fallback_stretch` is ONLY allowed for deliberate travel (`allow_fallback = true`),
## never for save restoration so a missing stretch never silently loads another stretch or overwrites a save.
func _resolve_stretch_in(spec: Dictionary, candidate: Road, wanted_sid: String, wanted_at: Vector3, allow_fallback := false) -> Dictionary:
	var sid := wanted_sid if not wanted_sid.is_empty() else str(spec.get("start_stretch", candidate.list[0].id))
	var at := wanted_at if wanted_at.is_finite() else _vec3(spec.get("start_at", [0.0, 0.0, 0.0]))
	if not candidate.row(sid).is_empty():
		return {"sid": sid, "at": at, "fallback": false}
	if allow_fallback and _road_known_in_file(spec, sid):
		var fb := str(spec.get("fallback_stretch", ""))
		if not fb.is_empty() and not candidate.row(fb).is_empty() and _shorter_road(candidate._manifest, sid, fb, OS.has_feature("web")):
			return {"sid": fb, "at": _vec3(spec.get("fallback_at", [0.0, 0.0, 0.0])), "fallback": true}
	return {"sid": sid, "at": at, "fallback": false}


func _is_road_local(spec: Dictionary, start_stretch := "", allow_fallback := false) -> bool:
	var stretches_dir := str(spec.get("stretches", ""))
	var sid := start_stretch if not start_stretch.is_empty() else str(spec.get("start_stretch", ""))
	if spec.has("profile"): return Through.local(spec, sid)
	if sid.is_empty():
		var list_raw = JSON.parse_string(FileAccess.get_file_as_string(str(spec.get("road", ""))))
		if list_raw is Array and not list_raw.is_empty(): sid = str(list_raw[0].id)
	if not sid.is_empty() and FileAccess.file_exists(stretches_dir.path_join(sid + "/town/town.json")):
		return true
	if allow_fallback and not OS.has_feature("web") and _road_known_in_file(spec, sid):
		var fb := str(spec.get("fallback_stretch", ""))
		if not fb.is_empty() and FileAccess.file_exists(stretches_dir.path_join(fb + "/town/town.json")):
			return true
	return false


# The ground also carries colour triples, scale factors and a brightness limit.
static func _ground_scans(ground: Dictionary) -> Array:
	var names := []
	for value in ground.values():
		if value is String and value != "" and value not in names: names.append(value)
	return names


# Layer textures once, then release the compressed buffers before decoding the next terrain.
func _warm_road_textures(ground: Dictionary) -> void:
	if not OS.has_feature("web") or _road_scans == null or ground.is_empty(): return
	var pile := Surface.warm(_road_scans, ground)
	if pile.get("tones") == null or pile.get("reliefs") == null: return
	_warm_ground = pile
	var names := _ground_scans(ground)
	_road_scans.release_raw_names(names)
	for key in _scans_loaded.keys():
		if _scans_loaded[key] and key.get_slice("/", 0) in names:
			_scans_loaded.erase(key)
			_scans_ready = false


# Profile buildings use their own finishes. Detailed roads may acquire a
# Fronts array several stretches after we have built the first ground.
static func _wants_scan(row: Dictionary, wanted: Array, detailed: bool) -> bool:
	return detailed or not row.get("keep_raw", false) or str(row.scan) in wanted


func _ensure_road_scans(timeout_ms: int, ground := {}, detailed := true) -> bool:
	var wanted := _ground_scans(ground)
	if _scans_ready and _road_scans != null and not FileAccess.file_exists(ROAD_SCANS_MANIFEST):
		return true
	if not OS.has_feature("web") or FileAccess.file_exists("res://assets/scans/clean_asphalt/clean_asphalt_diff.jpg"):
		_road_scans = Scanned.open("res://assets/scans")
		_scans_ready = true
		return true
	# Preferred browser path: stream individual ATEX scan channels directly into Scanned (zero MEMFS parcel).
	if FileAccess.file_exists(ROAD_SCANS_MANIFEST):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(ROAD_SCANS_MANIFEST))
		if not parsed is Dictionary or not parsed.get("files") is Array:
			return false
		if _road_scans == null:
			_road_scans = Scanned.open("res://assets/scans")
		var base := str(parsed.get("base", ROAD_SCANS_PARCEL))
		var missing := func(row: Dictionary) -> bool:
			var key := "%s/%s" % [str(row.scan), str(row.part)]
			return not _scans_loaded.has(key) and _wants_scan(row, wanted, detailed)
		var entries: Array = parsed.files.filter(missing)
		var pending_paths := []
		for row in entries:
			var key := "%s/%s" % [str(row.scan), str(row.part)]
			var rpath := base.path_join(str(row.file))
			pending_paths.append(rpath)
			var scan_name := str(row.scan)
			var part_name := str(row.part)
			var keep_raw := bool(row.get("keep_raw", false))
			if keep_raw:
				later.ask(rpath, func(bytes: PackedByteArray) -> bool:
					if not _road_scans.put_bytes(scan_name, part_name, bytes, true): return false
					_scans_loaded[key] = true
					return true, 0.0)
			else:
				later.ask_texture(rpath, func(tex: ImageTexture) -> bool:
					if not _road_scans.put_texture(scan_name, part_name, tex): return false
					_scans_loaded[key] = false
					return true, 0.0)
		later.hurry()
		var began := Time.get_ticks_msec()
		while entries.any(missing) and _worth_waiting(began, timeout_ms):
			await get_tree().process_frame
		if entries.any(missing):
			for rpath in pending_paths: later.cancel(rpath)
			return false
		_scans_ready = true
		return true
	# Fallback legacy parcel path (when road_scans.json is absent).
	if not DirAccess.dir_exists_absolute(ROAD_SCANS_PARCEL):
		if not _bringing_scans:
			_bringing_scans = true
			later.bring(ROAD_SCANS_PARCEL, func() -> void: _scans_ready = true, 0.0)
		var began := Time.get_ticks_msec()
		while not _scans_ready and not DirAccess.dir_exists_absolute(ROAD_SCANS_PARCEL) and _worth_waiting(began, timeout_ms):
			await get_tree().process_frame
		if not _scans_ready and not DirAccess.dir_exists_absolute(ROAD_SCANS_PARCEL):
			later.cancel(ROAD_SCANS_PARCEL + ".pck")
			_bringing_scans = false
			return false
	_road_scans = Scanned.open(ROAD_SCANS_PARCEL)
	_scans_ready = true
	return true


# A second road can need a different array of ground layers. The old GPU array cannot
# supply it, so let the next candidate request the discarded channels again.
func _release_road_buffers() -> void:
	_warm_ground = {}
	# The arrays in Fronts are weakly held. Keep the four compressed
	# facade pairs while a detailed web road can still stream houses.
	if OS.has_feature("web") and road != null and not road is Through.Profile and FileAccess.file_exists(ROAD_SCANS_MANIFEST):
		return
	if _road_scans:
		_road_scans.release_raw()
		for key in _scans_loaded.keys():
			if _scans_loaded[key]:
				_scans_loaded.erase(key)
				_scans_ready = false
	Later.drop_pack(ROAD_SCANS_PARCEL)


## Somebody waits behind the curtain. Not for a whole minute if there is no line: then nothing has come for NO_LINE seconds.
func _worth_waiting(began: int, timeout_ms: int) -> bool:
	var waited := Time.get_ticks_msec() - began
	return waited < timeout_ms and not (waited > NO_LINE * 1000.0 and later.silent() > NO_LINE)


## A city that a page fetches only when one goes there: `parcels`, folders of the game that came as one file each.
func _prepare_parcels(spec: Dictionary) -> bool:
	if not OS.has_feature("web"): return true
	# The light copies of some cars are there from the start: here one walks beside whole ones.
	var proof := func(at: String) -> String: return "body.glb.bin" if at.begins_with("res://assets/cars/") else ""
	var missing := func() -> Array: return spec.get("parcels", []).filter(func(at): return not Later.whole(at, proof.call(at)))
	for at: String in missing.call(): later.bring(at, func() -> void: pass, 0.0, proof.call(at))
	var began := Time.get_ticks_msec()
	while missing.call() and _worth_waiting(began, road_load_timeout_ms): await get_tree().process_frame
	var pending: Array = missing.call()
	for at: String in pending: later.cancel(at + ".pck")
	return pending.is_empty()


func _wait_stretch(sid: String) -> bool:
	if road == null: return false
	if not road.ready_stretch(sid):
		road.bring(sid, 0.0, _occupied_points())
		var began := Time.get_ticks_msec()
		while not road.ready_stretch(sid) and not road.failed_stretch(sid) and _worth_waiting(began, road_load_timeout_ms):
			await get_tree().process_frame
		if not road.ready_stretch(sid):
			road.cancel_bring(sid)
	return road.ready_stretch(sid)


## Prepares and starts a candidate Road without disturbing the currently mounted scene until ready.
func _stage_road_candidate(spec: Dictionary, start_stretch := "", start_at := Vector3.INF, allow_fallback := false) -> Dictionary:
	if not spec.has("road"):
		return {"ok": false, "reason": "no_road"}
	# Cap stretches across roads immediately: release the old road's non-current neighbour and pending readers
	# BEFORE downloading parcels/scans or building the candidate, keeping the occupied stretch intact if staging fails.
	if road != null:
		road.trim_to_current(_occupied_points())
	# A place beside a road of its own comes as parcels, like a city: its ground and streets lie in them.
	if not await _prepare_parcels(spec):
		return {"ok": false, "reason": "parcels"}
	# A listed road can still be offline. Only an absent entry in the catalogue
	# may set aside a saved trip. A failed download keeps that exact trip on N.
	if not FileAccess.file_exists(str(spec.road)):
		return {"ok": false, "reason": "open"}
	if not spec.has("profile") and not FileAccess.file_exists(str(spec.stretches).path_join("manifest.json")) and not _is_road_local(spec, start_stretch, allow_fallback):
		if not start_stretch.is_empty() and not _road_known_in_file(spec, start_stretch):
			return {"ok": false, "reason": "missing_stretch"}
		return {"ok": false, "reason": "stretch"}
	var place_raw = JSON.parse_string(FileAccess.get_file_as_string(str(spec.get("place", "res://data/place.json"))))
	if not place_raw is Dictionary:
		return {"ok": false, "reason": "place"}
	# A profile builds the deck as it loads. A detailed Road can stage its
	# actual files before we spend the player's bandwidth on surface scans.
	var profile := spec.has("profile")
	if profile and not await _ensure_road_scans(road_load_timeout_ms, place_raw.look.ground, false):
		return {"ok": false, "reason": "scans"}
	var look := _road_look(place_raw, profile)
	var candidate := route.make(spec, look)
	candidate.look = look
	if profile: _warm_road_textures(place_raw.look.ground)
	if OS.has_feature("web") or not _is_road_local(spec, start_stretch, allow_fallback):
		candidate.later = later
		candidate.incremental = true
		candidate.max_stretches = 2
		candidate.fetch = 2400.0
		candidate.drop = 3400.0
	add_child(candidate)
	if not candidate.open(str(spec.road), str(spec.stretches)):
		candidate.queue_free()
		return {"ok": false, "reason": "open"}
	var resolved := _resolve_stretch_in(spec, candidate, start_stretch, start_at, allow_fallback)
	var sid: String = resolved.sid
	if candidate.row(sid).is_empty():
		candidate.queue_free()
		return {"ok": false, "reason": "missing_stretch"}
	if not candidate.ready_stretch(sid):
		candidate.bring(sid, 0.0)
		var began := Time.get_ticks_msec()
		var announced := false
		while not candidate.ready_stretch(sid) and not candidate.failed_stretch(sid) and _worth_waiting(began, road_load_timeout_ms):
			if not announced and hud.curtain.busy and Time.get_ticks_msec() - began > 2000:
				hud.curtain.show_progress("Loading %s…" % str(spec.get("label", "the road")).get_slice(" · ", 0))
				announced = true
			await get_tree().process_frame
	if not candidate.ready_stretch(sid):
		candidate.cancel_bring(sid)
		candidate.queue_free()
		return {"ok": false, "reason": "stretch"}
	# A partially restored local stretch can have the town marker without
	# its lanes. Keep the occupied map until a complete one is available.
	var local_town := str(spec.stretches).path_join(sid).path_join("town")
	if not spec.has("profile") and FileAccess.file_exists(local_town.path_join("town.json")) and not FileAccess.file_exists(local_town.path_join("network.json")):
		candidate.queue_free()
		return {"ok": false, "reason": "start"}
	if not profile:
		if hud.curtain.busy and OS.has_feature("web"): hud.curtain.show_progress("Preparing road surfaces…")
		if not await _ensure_road_scans(road_load_timeout_ms, place_raw.look.ground, true):
			candidate.queue_free()
			return {"ok": false, "reason": "scans"}
		var surfaces := _road_surfaces(place_raw)
		candidate.look.merge(surfaces)
		# Materials added after Road.open also need the moving survey origin.
		for mat: ShaderMaterial in surfaces.finishes.values() + surfaces.bridges.values():
			candidate.materials.append(mat)
		_warm_road_textures(place_raw.look.ground)
	var at: Vector3 = resolved.at
	if not candidate.start(sid, at, ROAD_SOON):
		candidate.queue_free()
		return {"ok": false, "reason": "start"}
	return {"ok": true, "road": candidate, "place": place_raw, "stretch": sid, "at": at}


## What a place on a road brings of its own, such as a landmark beside it: mounted like a city's extras, on the road's ground.
func _mount_road_extras(spec: Dictionary, eye: Vector3) -> void:
	for ex in spec.get("extras", []):
		if ex.get("stretch", spec.get("start_stretch", road.list[0].id)) != road.here.id: continue
		var sh := Shell.new()
		if sh.mount(self, str(ex.id), str(ex.get("shell", "")), _vec3(ex.get("at", [0, 0, 0])), float(ex.get("yaw", 0.0))):
			sh.attach_to(town.footing)
			extra_shells[str(ex.id)] = sh
	if spec.get("extras", []): _show_places(eye)


func _remove_extras(ground) -> void:
	for sh: Shell in extra_shells.values():
		sh.detach_from(ground)
		sh.unmount()
	extra_shells.clear()
	for attr in _town_attractions:
		if is_instance_valid(attr):
			if ground != null and ground.get("places") is Array:
				ground.places = ground.places.filter(func(one): return one.get("id", "") != "attraction:" + attr.attraction_id)
			attr.queue_free()
	_town_attractions.clear()


## Tears down the previous scene and activates a pre-verified Road candidate.
func _commit_road_candidate(scene_id: String, spec: Dictionary, staged: Dictionary, place_car := true) -> void:
	var began := Time.get_ticks_msec()
	if _mounted_scene == "sm" and scene_id != "sm":
		_drop_bubueys_packs()
	wayside.reset()
	for s in shells.values():
		s.detach_from(town.footing)
		s.unmount()
	shells.clear()
	_remove_extras(town.footing)
	_cued.clear()
	var retiring := _detach_road(spec)
	_road_place = staged.place
	clock.latitude = float(spec.get("latitude", _road_place.latitude.value))
	road = staged.road
	road.moved.connect(_on_road_moved)
	_lay_roadside()
	_road_way = int(spec.get("way", -1))
	_road_on = false
	var last := town
	var owned_by_road := retiring != null and retiring.here != null and last == retiring.here.town
	var old_net = ride.traffic.net if (ride and ride.traffic) else null
	town = road.here.town
	walker.setup(road.here.town.footing)
	if ride:
		ride.carry_over(road.here.town, Vector3.ZERO, {"parked": road.here.parked.bodies() if road.here.parked else [], "net": road.here.net})
		_flow(spec)
		_fit_dash()
	_free_road(retiring)
	if old_net != null and (ride == null or ride.traffic == null or ride.traffic.net != old_net) and not owned_by_road:
		if old_net.has_method("release_memory"): old_net.release_memory()
	if last and last != town and not owned_by_road:
		if last.footing: last.footing.release_memory()
		last.close()
		last.free()
	camera.far = 300000.0
	rig.sun.shadow_enabled = bool(spec.get("shadows", true))
	road.light(rig.sky_light() + rig.sun_light() * 0.3, rig.sun_direction, 0.45 * smoothstep(0.12, -0.08, rig.sun_direction.y))
	_mounted_scene = scene_id
	ears.settle()
	_release_road_buffers()
	_mount_road_extras(spec, staged.at)
	hud.show_streets()
	if place_car:
		_place_on_road(staged.at)
	if OS.is_debug_build() or OS.has_feature("web"):
		print("SCENE %s: road %d ms" % [scene_id, Time.get_ticks_msec() - began])


func _open_road(spec: Dictionary, start_stretch := "", start_at := Vector3.INF, allow_fallback := false, retiring_out: Array = []) -> bool:
	var place_raw = JSON.parse_string(FileAccess.get_file_as_string(str(spec.get("place", "res://data/place.json"))))
	if not place_raw is Dictionary:
		return false
	if road != null:
		road.trim_to_current(_occupied_points())
	var look := _road_look(place_raw)
	var candidate := route.make(spec, look)
	candidate.look = look
	_warm_road_textures(place_raw.look.ground)
	if OS.has_feature("web"):
		candidate.later = later
		candidate.incremental = true
		candidate.max_stretches = 2
		candidate.fetch = 2400.0
		candidate.drop = 3400.0
	add_child(candidate)
	if not candidate.open(str(spec.road), str(spec.stretches)):
		candidate.queue_free()
		return false
	var resolved := _resolve_stretch_in(spec, candidate, start_stretch, start_at, allow_fallback)
	var sid: String = resolved.sid
	var at: Vector3 = resolved.at
	if not candidate.start(sid, at, ROAD_SOON):
		candidate.queue_free()
		return false
	var retiring := _detach_road(spec)
	_road_place = place_raw
	clock.latitude = float(spec.get("latitude", _road_place.latitude.value))
	road = candidate
	road.moved.connect(_on_road_moved)
	_lay_roadside()
	_road_way = int(spec.get("way", -1))
	_road_on = false
	var last := town
	var owned_by_road := retiring != null and retiring.here != null and last == retiring.here.town
	town = road.here.town
	walker.setup(road.here.town.footing)
	if ride:
		ride.carry_over(road.here.town, Vector3.ZERO, {"parked": road.here.parked.bodies() if road.here.parked else [], "net": road.here.net})
		_flow(spec)
		_fit_dash()
	if retiring != null:
		retiring_out.append(retiring)
	if last and last != town and not owned_by_road:
		if last.is_inside_tree(): last.queue_free()
		else: last.free()
	camera.far = 300000.0
	rig.sun.shadow_enabled = bool(spec.get("shadows", true))
	road.light(rig.sky_light() + rig.sun_light() * 0.3, rig.sun_direction, 0.45 * smoothstep(0.12, -0.08, rig.sun_direction.y))
	_release_road_buffers()
	return true


## A light two-way flow for the open road. Ride carries these same cars
## over changes of origin. A different map gets its own population.
func _flow(spec: Dictionary) -> void:
	var count := int(spec.get("passing", 0))
	if count <= 0: return
	for model: Dictionary in journey.data.get("traffic", []):
		if FileAccess.file_exists(str(model.folder).path_join("body.glb.bin")):
			ride.models.append(model)
	if ride.models.is_empty(): return
	ride.fleet.reach = 205.0
	ride.fleet.dress(ride.models)
	ride.traffic.fill(count, ride.fleet.kinds(ride.models))


func _place_on_road(at: Vector3) -> void:
	if road == null or road.here == null:
		return
	_let_go()
	var placed := false
	var net = road.here.net
	var best_away := INF
	var best_pose := Transform3D.IDENTITY
	var want_dir := Vector3(0, 0, -1) if _road_way < 0 else Vector3(0, 0, 1)
	if road is Through.Profile:
		var d: float = road.station(at)
		best_pose = road.pose_at(d, _road_way)
		placed = best_pose.origin.is_finite()
	elif net:
		for id in net.lanes.size():
			if net.is_turn(id): continue
			var on: Dictionary = net.project(id, at)
			var w: Vector3 = net.way(id, on.s)
			var score: float = on.away + (0.0 if w.dot(want_dir) > 0.0 else 40.0)
			if score < best_away:
				best_away = score
				# Choose the lane before allowing room to join it. A
				# nearer side street should never win because of the gap.
				var s: float = on.s
				if net.lanes[id].next.size() > 1:
					var length: float = net.length(id)
					s = minf(s, length - minf(10., length*.45))
				best_pose = Transform3D(Basis.looking_at(net.way(id,s)), net.point(id,s))
				placed = true
	if ride:
		ride.driver.release()
		ride.driver.drive.stop()
		if placed:
			ride.set_down(best_pose)
		else:
			ride.park(at)
		if ride.seated:
			walker.body = ride.car.position
			yaw = 0.0
		else:
			var door := ride.leave()
			walker.place(door if door.is_finite() else ride.car.position)
			yaw = ride.car.rotation.y
			_look_from(at)
	else:
		var stand: Vector3 = road.here.town.footing.standing(at)
		walker.place(stand if stand.is_finite() else at)


## Whoever is set down on foot at a stop that is there for its view (`look` in journey.json) stands at the stop itself and faces it.
## The car waits on the lane beside it, which at Fort Point is behind the fort's corner.
func _look_from(at: Vector3) -> void:
	for cp in journey.checkpoints:
		if not cp.has("look") or str(cp.get("scene", "")) != _mounted_scene or _vec3(cp.at).distance_to(at) > 1.0: continue
		var stand: Vector3 = road.here.town.footing.standing(at)
		if stand.is_finite() and stand.distance_to(at) < 5.0: walker.place(stand)
		var away: Vector3 = _vec3(cp.look) - walker.body - Vector3(0, 1.6, 0)
		yaw = atan2(-away.x, -away.z)
		pitch = clampf(atan2(away.y, Vector2(away.x, away.z).length()), -0.5, 0.5)
		return


func _road_target() -> Vector3:
	if road == null or road.here == null:
		return Vector3.INF
	var active_stop := str(wayside.tracked().get("id", ""))
	if _direction > 0 and active_stop != "":
		var detour := route.detour_goal(_mounted_scene, road.here.id, active_stop)
		if detour.is_finite():
			return detour
	var pin: Dictionary = journey.active_pin()
	if tracked != "": pin = journey.pin_for_stop(wayside.tracked())
	if not road is Through.Profile and _direction > 0 and not pin.is_empty() and str(pin.get("stretch", "")) == road.here.id and pin.at.is_finite():
		return pin.at
	return _road_gate()


## Where the road goes on from the stretch one is on, whatever there is to see on the way.
func _road_gate() -> Vector3:
	if road == null or road.here == null: return Vector3.INF
	if not road is Through.Profile:
		var gate := route.goal(_mounted_scene, road.here.id, _direction)
		if gate.is_finite(): return gate
	var to := road.onward(_road_way * _direction)
	if to.is_finite():
		return to
	return Vector3.INF


# Town waypoints such as the top and foot of an incline can be through
# points. Keep steering to the next one only while the player asks for it.
func _keep_driving(arrived: Dictionary) -> void:
	if not ride or not ride.driver.driving_itself() or ride.driver.parking_state() != "" or pilot.parking(): return
	var to := Vector3.INF
	if road and _road_on:
		to = _road_target()
	elif not road and arrived.get("drive_on", false):
		to = wayside.goal()
	if to.is_finite() and not to.is_equal_approx(ride.driver.goal):
		if not ride.go(to):
			_road_on = false
			hud.say("Take the wheel · G to resume", 3.)


func _on_road_moved(by: Vector3) -> void:
	if _resume_at.is_finite(): _resume_at += by
	# Extras and their solids use the owning stretch's local coordinates.
	if town != road.here.town:
		_remove_extras(town.footing)
		town = road.here.town
		_mount_road_extras(journey.scene_spec(_mounted_scene), walker.body + by)
	walker.ground = road.here.town.footing
	walker.carry_over(by)
	wayside.reset()
	camera.position += by
	if ride:
		var to := Vector3.INF
		if ride.driver.driving_itself() and _road_on:
			to = _road_target()
		ride.carry_over(road.here.town, by, {"parked": road.here.parked.bodies() if road.here.parked else [], "net": road.here.net, "to": to})
		_fit_dash()
	hud.show_streets.call_deferred()


func _mount_scene(scene_id: String, start_stretch := "", start_at := Vector3.INF, allow_fallback := false) -> void:
	if _mounted_scene == scene_id and start_stretch.is_empty():
		return
	var began := Time.get_ticks_msec()
	# Keep the old places and their ground until the first stretch has actually opened.
	var spec: Dictionary = journey.scene_spec(scene_id)
	var previous_ground := town.footing
	var retiring_roads: Array = []
	var prepared_town: Town = null
	if spec.has("road"):
		if not _open_road(spec, start_stretch, start_at, allow_fallback, retiring_roads): return
	else:
		var target_town := str(spec.get("town", TOWN_PATH))
		if not (road == null and town.folder == target_town and not town.plan.is_empty()):
			prepared_town = _prepare_town(target_town)
			if prepared_town == null:
				hud.say(_no_way(spec), 6.0)
				return
	if _mounted_scene == "sm" and scene_id != "sm":
		_drop_bubueys_packs()
	wayside.reset()
	for s in shells.values():
		s.detach_from(previous_ground)
		s.unmount()
	shells.clear()
	_remove_extras(previous_ground)
	_cued.clear()

	if spec.has("road"):
		for old_r in retiring_roads:
			_free_road(old_r)
		_mount_road_extras(spec, start_at if start_at.is_finite() else _vec3(spec.get("start_at", [0.0, 0.0, 0.0])))
		ears.settle()
		_mounted_scene = scene_id
		if OS.is_debug_build(): print("SCENE %s: road %d ms" % [scene_id, Time.get_ticks_msec() - began])
		return
	var retiring := _detach_road({}, spec)
	var entry := _vec3(spec.get("entry_car", []))
	if not entry.is_finite():
		var first := journey.scene_venues(scene_id)
		entry = _vec3(first[0].get("at", [])) if first else Vector3.ZERO
	_open_town(str(spec.get("town", TOWN_PATH)), entry if entry.is_finite() else Vector3.ZERO, retiring, prepared_town)
	var streets := Time.get_ticks_msec()
	# Plain blocks look worse with the sun's shade than without it. A real place asks for it.
	rig.sun.shadow_enabled = bool(spec.get("shadows", false))
	clock.latitude = float(spec.get("latitude", 34.01))

	for v in journey.scene_venues(scene_id):
		if str(v.get("shell", "")) == "":
			continue
		var sh := Shell.new()
		var at := _vec3(v.get("at", [0, 0, 0]))
		if sh.mount(self, str(v.id), str(v.get("shell", "")), at, float(v.get("yaw", 0.0)), str(v.get("outside", ""))):
			sh.reach = float(v.get("reach", INF))
			# A place may lie on the ground of the town, and then its own floor is only for looking at it alone.
			for without in v.get("skip_floors", []):
				sh.floors = sh.floors.filter(func(f): return not String(f.id).ends_with(":" + without))
			sh.attach_to(town.footing)
			shells[str(v.id)] = sh
			# The place itself says where its door, counter and bay are. The journey's pin reads them here.
			for named in ANCHORS:
				var there: Vector3 = sh.anchors.get(named, Vector3.INF)
				if there.is_finite():
					v[named] = [there.x, there.y, there.z]

	for ex in spec.get("extras", []):
		var sh := Shell.new()
		var at := _vec3(ex.get("at", [0, 0, 0]))
		if sh.mount(self, str(ex.id), str(ex.get("shell", "")), at, float(ex.get("yaw", 0.0))):
			sh.attach_to(town.footing)
			extra_shells[str(ex.id)] = sh

	for apath in spec.get("attractions", []):
		var acfg := Attraction.load_config(str(apath))
		if acfg.is_empty(): continue
		var attr := Attraction.new()
		if attr.setup_in_town(self, town, acfg):
			_town_attractions.append(attr)
			attr.light(1.0 - rig.day)

	_show_places(entry if entry.is_finite() else Vector3.ZERO)
	_mounted_scene = scene_id
	ears.settle()
	if OS.is_debug_build(): print("SCENE %s: streets %d ms, places %d ms" % [scene_id, streets - began, Time.get_ticks_msec() - streets])


## Draws what is near and lets go of what is far. What comes is told the hour, and how the sky is.
func _show_places(eye: Vector3, gently := false) -> void:
	for sh: Shell in shells.values() + extra_shells.values():
		if sh.venue_id == "sm/bubueys":
			var away := Vector2(eye.x - sh.frame.origin.x, eye.z - sh.frame.origin.z).length()
			if not sh.drawn():
				if away < 2000.0: _bring_bubueys()
				if not _bubueys_parcels_ready(): continue
		if sh.near(eye, gently):
			_light_place(sh)
			var frame: String = journey.venues.get(sh.venue_id, {}).get("guest_print", "")
			if frame != "" and sh.drawn(): album.furnish(sh.root, frame)
			if sh.drawn() and hands.waiting.get("venue") == sh.venue_id:
				_sit(sh.venue_id, hands.waiting.key, true)
			if sh.venue_id == "sm/bubueys" and sh.drawn() and OS.has_feature("web"):
				for p in BUBUEYS_PARCELS:
					Later.drop_pack(p)
				_bringing_bubueys = false
			if gently: return


func _light_place(sh: Shell) -> void:
	for one in [sh.root, sh.outside]:
		if one == null: continue
		if one.has_method("set_hour"): one.set_hour(clock.hour)
		if one.has_method("lit_by"): one.lit_by(rig)
		if one.has_method("daylight"): one.daylight(rig.sky_light() + rig.sun_light() * 0.3)
		if one.has_method("arrive") and one.is_inside_tree() and camera.is_inside_tree(): one.arrive()


## An eye opens in a second when it comes into shade. A place that knows its own shade says how much of the day is round it.
func _open_eye(dt: float, eye: Vector3) -> void:
	var to := 1.0
	for sh: Shell in shells.values():
		if sh.drawn() and sh.root.has_method("level"): to = minf(to, sh.root.level(eye))
	if absf(to - _eye_level) > 0.02: _eye_level = move_toward(_eye_level, to, dt)
	if absf(_eye_level - rig.local_level) < 0.005: return
	rig.local_level = _eye_level
	rig.update_light()


## The screen in the car: speed, gear and the streets round it, which are others in another scene.
func _fit_dash() -> void:
	var began := Time.get_ticks_usec()
	if dash: dash.queue_free()
	dash = Dash.new()
	dash.unit = 0.44704
	dash.unit_name = "mph"
	dash.setup(ride)
	if OS.has_feature("web") or OS.is_debug_build():
		var where := road.here.id if (road != null and road.here != null) else _mounted_scene
		print("DASH %s %.1f ms" % [where, (Time.get_ticks_usec() - began) * 0.001])


func _origin_spawn() -> Vector3:
	var origin_id := str(journey.data.get("origin", ""))
	if shells.has(origin_id):
		var sp: Vector3 = shells[origin_id].anchors.get("spawn", Vector3.INF)
		if sp.is_finite():
			return sp
	return Vector3(11.8, 0.13, 64.35)


func _setup_car() -> void:
	if not FileAccess.file_exists(CAR + "/sheet.json"):
		return
	ride = Ride.new()
	add_child(ride)
	if not ride.setup(town, {"own": CAR, "cars": 0, "models": [], "drivers": [], "with": {"probe": false, "glow_day": false}}):
		ride.free()
		ride = null
		return
	var origin_id := str(journey.data.get("origin", ""))
	var bay := venue_anchor(origin_id, "bay")
	if bay.is_finite():
		ride.set_down(Transform3D(Basis(Vector3.UP, shells[origin_id].turn("bay") if shells.has(origin_id) else 0.0), bay))
	elif not ride.park(walker.body):
		ride.free()
		ride = null
		return
	# The engine counts in metres a second; these roads and + and - count in miles an hour.
	ride.driver.cruise_step = CRUISE_STEP * MPH
	ride.driver.cruise_min = 2 * CRUISE_STEP * MPH
	ride.driver.cruise_max = CRUISE_MOST * MPH
	# It waits for a gap as long as it takes. Nobody would tell a car that had settled back into its bay to try again.
	ride.driver.gap_wait_max = 0.0
	ride.view = "chase"
	ride.arm = 2.6
	ride.rejoined.connect(_on_rejoined)
	ride.pull_in_aborted.connect(_on_pull_in_aborted)
	# In WebGL2 Compatibility mode, the wide 68-deg headlight SpotLight3D cone suffers
	# severe perspective shadow-map striping across flat ground and facades at night.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility" and ride.car != null and ride.car.get("lights") != null and ride.car.lights.get("beam") != null:
		ride.car.lights.beam.shadow_enabled = false
	_fit_dash()


func _attractions() -> Array:
	if not is_inside_tree():
		return []
	var out := []
	for node in get_tree().get_nodes_in_group("story_attractions"):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_inside_tree():
			continue
		if node._part != null and (not is_instance_valid(node._part) or node._part.is_queued_for_deletion()):
			continue
		out.append(node)
	return out


func _has_attraction_for(stop_id: String) -> bool:
	for a in _attractions():
		if a.stop_id == stop_id:
			return true
	return false


func _spot_world(spot_name: String) -> Vector3:
	for a in _attractions():
		var wp: Vector3 = a.spot_world(spot_name)
		if wp.is_finite():
			return wp
	return Vector3.INF


func _npc_world(npc_id: String) -> Vector3:
	for a in _attractions():
		var wp: Vector3 = a.npc_world(npc_id)
		if wp.is_finite():
			return wp
	return Vector3.INF


func _nearest_attraction_charger_world() -> Vector3:
	var best := Vector3.INF
	var best_d := INF
	for a in _attractions():
		var ch: Dictionary = a.nearest_charger(walker.body, 180.0)
		if ch.is_empty(): continue
		var wp: Vector3 = ch.get("world_at", Vector3.INF)
		var d := Vector2(walker.body.x - wp.x, walker.body.z - wp.z).length()
		if d < best_d:
			best_d = d
			best = wp
	return best


func venue_anchor(venue_id: String, anchor_name: String) -> Vector3:
	if shells.has(venue_id):
		var a: Vector3 = shells[venue_id].anchors.get(anchor_name, Vector3.INF)
		if a.is_finite():
			return a
	for attr in _attractions():
		if attr.venue_id == venue_id or attr.stop_id == venue_id:
			var aw: Vector3 = attr.anchor_world(anchor_name)
			if aw.is_finite():
				return aw
	var v: Dictionary = journey.venues.get(venue_id, {})
	return _vec3(v.get(anchor_name, []))


func extra_anchor(extra_id: String, anchor_name: String) -> Vector3:
	if extra_shells.has(extra_id):
		var a: Vector3 = extra_shells[extra_id].anchors.get(anchor_name, Vector3.INF)
		if a.is_finite():
			return a
	return Vector3.INF


func state() -> String:
	return "car" if ride and ride.seated else "foot"


func card_open() -> bool:
	return journey.card_open()


func credit_text() -> String:
	if road is Through.Profile: return str(road.options.credit)
	if road != null and not _road_place.is_empty():
		var credits: Array = _road_place.get("credits", [])
		if not credits.is_empty(): return str(credits[0])
	return town.credit() if not town.plan.is_empty() else "Model street (not the real place)"


func _seats(venue: String) -> Dictionary:
	var sh: Shell = shells.get(venue)
	if sh and sh.drawn() and "seats" in sh.root: return sh.root.seats
	for attr in _attractions():
		if attr.venue_id == venue or attr.stop_id == venue:
			var sw: Dictionary = attr.seats_world()
			if not sw.is_empty():
				return sw
	return {}


func _sit(venue: String, key: String, restoring := false) -> void:
	# In the browser the furniture is a separate download. The address
	# stays in the save until the room arrives, or the player moves on.
	if restoring and state() == "foot" and shells.has(venue) and not shells[venue].drawn():
		hands.waiting = {"venue": venue, "key": key}
		return
	hands.waiting = {}
	var seat: Dictionary = _seats(venue).get(key, {})
	if seat.is_empty() or state() != "foot": return
	if walker.body.distance_to(seat.seat.origin) > 2.1: return
	hands.sit(venue, key, seat, restoring)


func _nearest_interaction() -> Dictionary:
	if journey.card_open():
		return {}
	if not hands.chair.is_empty(): return {"kind": "stand", "label": "Stand up"}
	if journey.trip.is_charging():
		return {"kind": "service", "stop": {}, "label": "Unplug (%d%%)" % roundi(journey.battery)}
	var stopped := state() == "foot" or (ride != null and absf(ride.driver.speed()) < 0.8)
	if stopped:
		for attr in _attractions():
			var ch: Dictionary = attr.nearest_charger(walker.body, 8.5)
			if not ch.is_empty():
				return {"kind": "service", "stop": ch, "label": journey.service_label(ch)}
	if road != null and road.here != null:
		if stopped:
			var sv := journey.nearest_service(road.here.id, walker.body)
			if not sv.is_empty():
				if not _auto_stop.is_empty() and str(sv.get("id", "")) == str(_auto_stop.get("id", "")):
					return {}
				return {"kind": "service", "stop": sv, "label": journey.service_label(sv)}
	if state() != "foot":
		return {}
	var best := {}
	var best_d := 2.8
	var host := _host_at()
	if host.is_finite() and walker.body.distance_to(host) < 2.4:
		best_d = walker.body.distance_to(host)
		best = {"kind": "talk", "label": "Talk to your host"}
	for attr in _attractions():
		var npc: Dictionary = attr.nearest_npc(walker.body, 3.2)
		if not npc.is_empty() and float(npc.distance) < best_d + 0.5:
			best_d = float(npc.distance)
			best = {"kind": "npc", "attraction": attr, "npc": npc, "label": str(npc.label)}
		var avid: String = attr.venue_id
		if avid != "" and journey.venues.has(avid):
			var av: Dictionary = journey.venues[avid]
			var akind := str(av.get("kind", ""))
			if akind == "cafe":
				for aname in ["counter", "order"]:
					var ap: Vector3 = attr.anchor_world(aname)
					if not ap.is_finite(): continue
					var d := Vector2(walker.body.x - ap.x, walker.body.z - ap.z).length()
					if d < best_d + 0.4:
						best_d = d
						var paid := journey.paid_venues.has(avid)
						var label := "Already paid"
						if not paid:
							var bill := journey.bill(avid)
							if bill.is_empty(): continue
							label = "%s · %s" % [Words.line("counter.usual"), journey.money_text(bill.total)]
						best = {"kind": "order", "venue": avid, "label": label}
			elif akind == "hotel":
				var guest := journey.checked_in_venues.has(avid)
				var ap: Vector3 = attr.anchor_world("bedside" if guest else "checkin")
				if not ap.is_finite(): ap = attr.anchor_world("checkin")
				if ap.is_finite():
					var d := Vector2(walker.body.x - ap.x, walker.body.z - ap.z).length()
					if d < best_d + 0.6:
						best_d = d
						if guest:
							best = {"kind": "sleep", "venue": avid, "label": "Sleep (%d h)" % int(round(journey.trip.sleep_length()))}
						else:
							best = {"kind": "checkin", "venue": avid, "label": str(av.get("action_label", "Check in"))}
		var seat_owner: String = avid if avid != "" else attr.stop_id
		var aseats: Dictionary = attr.seats_world()
		for key in aseats:
			var delta: Vector3 = walker.body - aseats[key].seat.origin
			if absf(delta.y) > 1.3: continue
			var d := Vector2(delta.x, delta.z).length()
			if d < minf(best_d, 1.9):
				best_d = d
				best = {"kind": "sit", "venue": seat_owner, "key": key, "label": "Sit down"}
	for v in journey.scene_venues():
		var vid := str(v.id)
		var sh: Shell = shells.get(vid)
		if sh == null:
			continue
		if sh.has_door():
			var dpos: Dictionary = sh.door_positions()
			for dkey in dpos:
				var dp: Vector3 = dpos[dkey]
				if dp.is_finite():
					var d := Vector2(walker.body.x - dp.x, walker.body.z - dp.z).length()
					if d < best_d:
						best_d = d
						best = {"kind": "door", "venue": vid, "door_key": dkey, "label": "Close door" if sh.door_open(dkey) else "Open door"}
		var kind := str(v.get("kind", ""))
		if kind == "cafe":
			for aname in ["counter", "order"]:
				var ap: Vector3 = sh.anchors.get(aname, Vector3.INF)
				if not ap.is_finite(): continue
				var d := Vector2(walker.body.x - ap.x, walker.body.z - ap.z).length()
				if d < best_d:
					best_d = d
					var paid := journey.paid_venues.has(vid)
					var label := "Already paid"
					if not paid:
						var bill := journey.bill(vid)
						if bill.is_empty(): continue
						label = "%s · %s" % [Words.line("counter.usual"), journey.money_text(bill.total)]
					best = {"kind": "order", "venue": vid, "label": label}
			if walker.body.distance_squared_to(sh.frame.origin) < 1800.0:
				var seats := _seats(vid)
				for key in seats:
					var delta: Vector3 = walker.body - seats[key].seat.origin
					if absf(delta.y) > 1.0: continue
					var d := Vector2(delta.x, delta.z).length()
					if d < minf(best_d, 1.75):
						best_d = d
						best = {"kind": "sit", "venue": vid, "key": key, "label": "Sit at the table"}
		elif kind == "hotel":
			var guest := journey.checked_in_venues.has(vid)
			var ap: Vector3 = sh.anchors.get("bedside" if guest else "checkin", sh.anchors.get("desk", Vector3.INF))
			if ap.is_finite():
				var d := walker.body.distance_to(ap)
				if d < best_d:
					best_d = d
					if journey.checked_in_venues.has(vid):
						best = {"kind": "sleep", "venue": vid, "label": "Sleep (%d h)" % int(round(journey.trip.sleep_length()))}
					else:
						best = {"kind": "checkin", "venue": vid, "label": str(v.get("action_label", "Check in"))}
	return best


## Region captions follow the car or walker in the local survey, independently
## of which stop is pinned or how many kilometres this player has driven.
static func _area_at(areas: Array, station: float, fallback: String) -> String:
	if not is_finite(station): return fallback
	for i in range(areas.size()-1, -1, -1):
		if station >= float(areas[i][0]): return str(areas[i][1])
	return fallback


func hud_dict() -> Dictionary:
	var info := journey.hud_state()
	if road is Through.Profile and road.here:
		var areas: Array = journey.scene_spec().get("areas_m", [])
		if not areas.is_empty():
			info.area = _area_at(areas, road.station(walker.body), info.area)
	if ride and ride.seated:
		info.coast = route.cue(_mounted_scene, road, ride.car.position, _direction, str(journey.scene_spec().get("label", "")))
	var extra := []
	if _retry_restore.is_valid():
		# The retry notice must also be visible when the saved trip has its end card open.
		info.card = {}
		info.pin = {}
	elif journey.card_open():
		extra.append(["Enter", "Continue"])
	else:
		var inter := _nearest_interaction()
		if not inter.is_empty():
			if inter.kind == "order" and not journey.paid_venues.has(inter.venue):
				extra.append(["E", "See the menu"])
			extra.append(["Q" if inter.kind == "order" else "E", str(inter.label)])
		hands.hints(extra)
		if state() == "foot" and ride and ride.near(walker.body):
			extra.append(["F", "Get in"])
		if state() == "car" and ride:
			var speed := absf(ride.driver.speed())
			var wants_out: bool = wayside.task.get("act", "") == "leave" or (wayside.task.get("kind", "") == "walk" and wayside.task.get("at", Vector3.INF).is_finite() and wayside._far(wayside.task.at) < 42.0)
			var near_venue := false
			for v in journey.scene_venues():
				var vid := str(v.id)
				var bay: Vector3 = venue_anchor(vid, "bay")
				var door_at: Vector3 = venue_anchor(vid, "door")
				if (bay.is_finite() and Vector2(ride.car.position.x - bay.x, ride.car.position.z - bay.z).length() < 32.0) or (door_at.is_finite() and Vector2(ride.car.position.x - door_at.x, ride.car.position.z - door_at.z).length() < 32.0):
					near_venue = true
					break
			if speed < 0.8 and (wants_out or near_venue):
				extra.append(["F", "Get out of the car"])
			elif speed >= 0.8 and wants_out:
				extra.append(["Space", "Stop to get out"])
		if state() == "car" and journey.battery <= 0.0:
			extra.append(["R", "Roadside charge (+8%)"])
	info["extra_hints"] = extra
	info["credit"] = credit_text()
	info["through"] = _shot
	return info


func act(id: String) -> void:
	if traveller.open: return
	if album.reviewing:
		if id == "album": album.toggle()
		return
	if hud.curtain.busy or _restoring_road:
		return
	if counter.open():
		counter.close()
		if id in ["use", "order"]: return
	if _retry_restore.is_valid():
		if id in ["rescue", "skip", "advance"]:
			_restoring_road = true
			hud.curtain.visible = true
			hud.curtain.color.a = 1.0
			ahead.curtain(false)
			_retry_restore.call_deferred()
			_retry_restore = Callable()
		return
	if journey.card_open():
		_shot = 0.0
		if id == "skip":
			if journey.opening_active():
				if not journey.advance_opening() and journey.last_notice != "":
					hud.say(journey.last_notice, 5.5)
			elif journey.end_card_open:
				if journey.close_end_card():
					hud.say(journey.last_notice, 4.5)
			_save_now()
		elif id == "skip_all":
			if journey.opening_active():
				journey.skip_opening()
				if journey.last_notice != "":
					hud.say(journey.last_notice, 5.5)
			elif journey.end_card_open:
				if journey.close_end_card():
					hud.say(journey.last_notice, 4.5)
			_save_now()
		return

	match id:
		"use", "order":
			var inter := _nearest_interaction()
			if inter.is_empty() or (id == "order" and inter.kind != "order"):
				return
			match str(inter.kind):
				"sit":
					_sat_secs = 0.0
					_sit(inter.venue, inter.key)
					journey.line.set_fact("sat." + str(inter.venue), true)
					journey.line.look()
					_save_now()
				"stand":
					if _sat_secs >= 1.0:
						journey.line.set_fact("rested", true)
						var cur_sid := str(journey.line.current_stop().get("id", ""))
						if cur_sid != "": journey.line.set_fact("rested." + cur_sid, true)
						journey.line.look()
					_sat_secs = 0.0
					hands.stand()
					_save_now()
				"door":
					var sh: Shell = shells[str(inter.venue)]
					var opened := sh.toggle_door(town.footing, str(inter.get("door_key", "")))
					hud.say("Door opened" if opened else "Door closed", 2.0)
				"order":
					if id == "use" and not journey.paid_venues.has(str(inter.venue)): counter.show_menu(str(inter.venue))
					else: order(str(inter.venue))
				"talk": _host_talks()
				"npc":
					var line_txt: String = inter.attraction.next_npc_line(str(inter.npc.id))
					if line_txt != "": hud.say(line_txt, 6.5)
					journey.line.set_fact("talked." + str(inter.npc.id), true)
					journey.line.look()
					_save_now()
				"checkin":
					var res := journey.check_in(str(inter.venue))
					hud.say(traveller.with_key(str(inter.venue), str(res.get("message", ""))), 6.0)
					_save_now()
				"sleep":
					var res := journey.sleep_at_venue(str(inter.venue))
					_sync_clock_light(true)
					hud.say(str(res.get("message", "")), 5.0)
					_save_now()
				"service":
					var sv_stop: Dictionary = inter.get("stop", {})
					if not journey.trip.is_charging() and not _auto_stop.is_empty() and str(sv_stop.get("id", "")) == str(_auto_stop.get("id", "")):
						return
					var res := journey.use_service(sv_stop)
					_sync_clock_light(true)
					hud.say(str(res.get("message", "")), 4.5)
					_save_now()
		"enter":
			if ride and ride.near(walker.body):
				hands.stand()
				_door_time = 0.0
				_door_way = _way_to_door()
				_to_door = not _door_way.is_empty()
				if not _to_door: _get_in()
		"leave":
			_resume_at = Vector3.INF
			if not ride or not ride.seated:
				return
			# An arm in the window comes in first. While the car rolls nobody gets out anyway.
			_to_leave = absf(ride.driver.speed()) <= 0.6 and not hands.let_go()
			if _to_leave: return
			var at := ride.leave()
			if at == Vector3.INF:
				hud.say("Stop first" if absf(ride.driver.speed()) > 0.6 else "No room to get out", 2.5)
				return
			journey.line.did("left_car")
			walker.place(at)
			shoulder.reset()
			yaw = ride.car.rotation.y
			walker.facing = yaw
			_ease_from = camera.global_transform
			_ease = 0.0
			_crossing = "out" if _by_the_door(false, 1.0) else ""
			ride.swings_door = _crossing == ""
			pitch = 0.0
		"advance":
			if not journey.can_advance_cut(): return
			journey.line.did("skipped_stop")
			var pin := journey.active_pin()
			if pin.elsewhere or pin.stretch != "":
				_travel(pin.scene, pin.stretch, _vec3(journey.next_unearned().get("at", [])), true)
				return
			if pin.venue != "" or pin.at.is_finite():
				_jump_in_town(str(pin.venue), pin.at, func() -> String: return str(journey.advance_cut().message))
				return
			var res := journey.advance_cut()
			_sync_clock_light(true)
			hud.say(str(res.message), 5.5)
			_save_now()
		"auto":
			if state() == "foot":
				pilot.toggle()
				return
			if ride.driver.parking_state() != "" and not _auto_stop.is_empty():
				var refused_name := str(_auto_stop.get("name", "stop"))
				if not _auto_stop.is_empty():
					_refused_stops[str(_auto_stop.get("id", ""))] = true
				journey.trip.stop_charge()
				_clear_auto_service()
				ride.cancel_pull_in(_road_target())
				hud.say("Passing %s · Driving on" % refused_name, 4.0)
				return
			if pilot.on or ride.driver.driving_itself() or _resume_at.is_finite():
				_resume_at = Vector3.INF
				_road_on = false
				_clear_auto_service()
				ride.driver.release()
				pilot.stop(true)
				hud.say(Words.line("auto.off"), 2.5)
				return
			pilot.start()
			# What is to be done here comes before the road.
			if not pilot._wants_out(wayside.find()): _drive_on()
		"view":
			if ride and ride.seated: hud.say(VIEW_NAMES[ride.next_view()], 1.8)
			elif you:
				over_shoulder = not over_shoulder
				_ease = 1.0
				shoulder.reset()
				hud.say("Over the shoulder" if over_shoulder else "Through your eyes", 1.8)
			else: return
			journey.line.did("changed_view")
			if ride and ride.seated: yaw = 0.0
			pitch = 0.0
		"window", "arm", "eat", "sip": hands.act(id)
		"who":
			if you == null: return
			_switch_figure(FIGURES[(FIGURES.find(who) + 1) % FIGURES.size()])
		"rescue":
			if ride and ride.seated:
				if journey.battery <= 0.0:
					var res := journey.rescue_battery()
					_sync_clock_light(true)
					hud.say(str(res.get("message", "")), 5.0)
					_save_now()
				else:
					hud.curtain.across(_back_on_the_road)
		"lights":
			_toggle_lights()
		"faster": nudge_cruise(1)
		"slower": nudge_cruise(-1)
		"screen":
			journey.line.did("opened_screen")
			if OS.has_feature("web"): JavaScriptBridge.eval("window.wanderlustScreen && window.wanderlustScreen.toggle()")
			else: hud.say("The car's screen opens in the browser version", 2.5)
		"guidebook":
			if OS.has_feature("web"): JavaScriptBridge.eval("window.wanderlustScreen && window.wanderlustScreen.guide()")
			else: hud.say("The trip guide opens in the browser version", 2.5)
		"tips":
			journey.set_lessons_enabled(not journey.line.lessons_enabled)
			hud.say("Tips on" if journey.line.lessons_enabled else "Tips off   ·   I to show them again", 2.5)
			_save_now()
		"album":
			album.toggle()
		"film":
			album.toggle_film()
			if album.film: journey.line.did("film")
		"photo":
			var here := _photo_stop_ids()
			if album.take(here):
				journey.take_photo(here)
				_save_now()


func order(venue: String, items := [], tip := -1) -> void:
	var res := journey.pay_order(venue, items, tip)
	if res.get("ok", false):
		hands.pack()
		ears.say("till", 58.0, venue_anchor(venue, "order"))
	hud.say(str(res.get("message", "")), 5.0)
	_save_now()


## The car on its way to the stop that is followed, by itself. False if no road leads there.
func _drive_on() -> bool:
	if not ride or not ride.seated: return false
	var to := wayside.goal()
	if not to.is_finite() or not ride.go(to): return false
	_road_on = road != null and road.here != null
	_resume_at = Vector3.INF
	return true


## The nearest lane that leads to where the trip goes on. Without one, or on one that only ends, the nearest lane of all. Whoever steered goes on steering.
func _back_on_the_road() -> void:
	var drove: bool = ride.driver.driving_itself()
	var to := wayside.goal()
	if to.is_finite():
		ride.rescue(to)
		if ride.driver.driving_itself():
			if not drove:
				ride.driver.release()
				ride._rests = true
			return
	ride.rescue()


## + and -: from the speed that it has now, in steps of five. Below the last step the signs count again.
func nudge_cruise(way: int) -> void:
	if state() != "car": return
	var before := cruise
	ride.nudge_cruise(way)
	_cruise_set(before)


func set_cruise(mph: int) -> void:
	var before := cruise
	if ride: ride.driver.set_cruise(mph * MPH)
	_cruise_set(before)


func _cruise_set(before: int) -> void:
	cruise = roundi(ride.driver.cruise / MPH) if ride else 0
	if cruise > 0: journey.line.did("cruised")
	hud.say(Words.line("hud.cruise_off") if cruise == 0 else Words.line("hud.cruise_most") if cruise == CRUISE_MOST and before == cruise else Words.line("hud.cruise_set", {"mph": cruise}), 2.0)


## Follows a stop that is still to come. The same again, or "", goes back to the next one.
func track(stop_id: String) -> void:
	var stop := journey.line.stop_by_id(stop_id)
	tracked = "" if stop.is_empty() or tracked == stop_id or journey.line.is_stop_done(stop_id) else stop_id
	wayside.reset()
	var now := wayside.tracked()
	if not now.is_empty(): hud.say(Words.line("way.tracked", {"place": now.name}), 2.5)
	if ride and ride.seated and ride.driver.driving_itself() and ride.driver.parking_state() == "": _drive_on()
	_trip_rows_at = -9999
	_save_now()


# No black bars beside the picture, unless the window is so narrow that one would see nothing of the road.
func _fill_window() -> void:
	var size := Vector2(get_window().size)
	if not traveller.open: get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if size.x >= size.y * 1.2 else Window.CONTENT_SCALE_ASPECT_KEEP


func _host_at() -> Vector3:
	var sh: Shell = shells.get(str(journey.data.get("origin", "")))
	return sh.anchors.get("host", Vector3.INF) if sh and sh.drawn() else Vector3.INF


func _host_says(id: String, words := "", secs := 6.0) -> void:
	_cued["host:" + id] = true
	words = words if words else traveller.line("host." + id)
	hud.say("Your host: " + words, secs)
	# About fifteen letters in a second.
	var home: Shell = shells.get(str(journey.data.origin))
	if home and home.root and home.root.has_method("host_says"): home.root.host_says(minf(secs, words.length() / 15.0))


func _host_talks() -> void:
	var lines: Array = Words.at("host.talk")
	var n := int(_cued.get("host:talked", 0))
	_cued["host:talked"] = n + 1
	_host_says("talk", lines[n % lines.size()], 7.0)


# Somebody lives here: a word when the door opens, one on the way out, and another for whoever comes back.
func _step_host() -> void:
	var at := _host_at()
	if not at.is_finite(): return
	var home := str(journey.data.origin)
	var sh: Shell = shells[home]
	var d := walker.body.distance_to(at)
	var here := state() == "foot" and d < 9.0
	if sh.root.has_method("host_look"): sh.root.host_look(walker.body + Vector3.UP * 1.5, here and d < 6.0 and sh.door_open())
	if state() == "car": _rode = true
	if not here or not sh.door_open(): return
	if _rode and _cued.has("host:goodbye"):
		if d < 5.0 and not _cued.has("host:back"): _host_says("back")
		return
	var front: Vector3 = sh.anchors.get("front_door", Vector3.INF)
	if not _cued.has("host:greet"):
		if d < 6.5: _host_says("greet", "", 4.5)
	elif not _cued.has("host:goodbye") and front.is_finite() and walker.body.distance_to(front) < 2.6: _host_says("goodbye")


# Commit the cut only once the destination exists. Later and the curtain keep processing while play is paused.
func _travel(scene_id: String, sid := "", at := Vector3.INF, advance := false, venue_id := "", passage := {}) -> void:
	if hud.curtain.busy: return
	_let_go()
	_save_now()
	_travelling = true
	var occ := _scene_occasions(scene_id, at, venue_id, journey.hour)
	ahead.ask(occ, true)
	# The same curtain also serves deliberate jumps. Preserve U only when
	# crossing a map boundary in the car, through the last frame of the fade.
	hud.driving_across = not passage.is_empty()
	await hud.curtain.across(func() -> void:
		var spec := journey.scene_spec(scene_id)
		var arrived := true
		var staged := {}
		if scene_id == _mounted_scene and road != null and sid != "":
			var res_in := _resolve_stretch_in(spec, road, sid, at, true)
			var target_sid: String = res_in.sid
			var target_at: Vector3 = res_in.at
			if bool(res_in.fallback) and road.here != null and road.here.id == target_sid:
				arrived = true
			else:
				arrived = await _wait_stretch(target_sid) and road.start(target_sid, target_at, ROAD_SOON)
				if arrived:
					_road_on = false
					if ride: ride.driver.release()
					_on_road_moved(Vector3.ZERO)
					_place_on_road(target_at)
		elif scene_id != _mounted_scene:
			if spec.has("road"):
				staged = await _stage_road_candidate(spec, sid, at, true)
				arrived = staged.get("ok", false)
			else:
				arrived = await _prepare_parcels(spec)
			if arrived:
				while ahead.wait_curtain(occ, true):
					if ahead.curtain_elapsed_ms() > 2000:
						var prog := ahead.progress(occ)
						hud.curtain.show_progress("Preparing the picture, %d of %d" % [int(prog.done), int(prog.total)] if int(prog.total) > 0 else "Preparing the picture…")
					await get_tree().process_frame
				hud.curtain.show_progress("")
				if spec.has("road"):
					_commit_road_candidate(scene_id, spec, staged, true)
				else:
					_enter_scene(scene_id, sid, at, venue_id, true)
				arrived = _mounted_scene == scene_id
		elif venue_id != "" or at.is_finite():
			while ahead.wait_curtain(occ, true):
				if ahead.curtain_elapsed_ms() > 2000:
					var prog := ahead.progress(occ)
					hud.curtain.show_progress("Preparing the picture, %d of %d" % [int(prog.done), int(prog.total)] if int(prog.total) > 0 else "Preparing the picture…")
				await get_tree().process_frame
			hud.curtain.show_progress("")
			_place_in_town(venue_id, at)
		_travelling = false
		if not arrived:
			if not passage.is_empty():
				hud.set_hidden(false)
				ride.driver.release()
				ride.driver.drive.stop(ride.car.rotation.y)
				route.delay()
			hud.say(_no_way(spec, not passage.is_empty()), 6.0)
			return
		_arrive_by_road(passage)
		journey.trip.stop_charge()
		_release_aside_save()
		if advance:
			var res := journey.advance_cut()
			_sync_clock_light(true)
			hud.say(str(res.message), 5.5)
			_save_now()
		else:
			journey.active_scene = scene_id
			_sync_clock_light(true)
			_save_now()
		await _settled()
		if not passage.is_empty() and ride.seated:
			ride.driver.drive.speed = minf(passage.speed, passage.to.get("max_speed", 24.5))
			if passage.automatic:
				var target := _road_target() if road else journey.town_goal(journey.active_pin())
				if target.is_finite(): _road_on = ride.go(target) and road != null)
	hud.driving_across = false


func _arrive_by_road(passage: Dictionary) -> void:
	_direction = int(passage.get("step", 1))
	if passage.is_empty() or not ride or not ride.seated: return
	var entry: Dictionary = passage.to
	var at := _vec3(entry.at)
	var direction := _vec3(entry.forward) * _direction
	if road is Through.Profile:
		ride.set_down(road.pose_at(float(entry.station_m), _direction))
	else:
		var lane := ride.traffic.net.nearest(at, direction, 40.)
		if not lane.is_empty():
			var net = ride.traffic.net
			ride.set_down(Transform3D(Basis.looking_at(net.way(lane.lane,lane.s)), net.point(lane.lane,lane.s)))
	walker.body = ride.car.position
	yaw = 0.0
	_sync_camera(0.)
	if _direction > 0 and passage.from.has("passed"):
		journey.leave_behind(passage.from.passed)


func _cross_scene() -> bool:
	if not ride or not ride.seated or hud.curtain.busy or _travelling: return false
	var sid: String = road.here.id if road and road.here else ""
	var active_stop := str(wayside.tracked().get("id", ""))
	var crossing := route.detour_crossing(_mounted_scene, sid, ride.car.transform, ride.driver.speed(), active_stop) if active_stop != "" else {}
	if crossing.is_empty():
		crossing = route.crossing(_mounted_scene, sid, ride.car.transform, ride.driver.speed(), _direction)
	if crossing.is_empty(): return false
	var target: Dictionary = crossing.to
	var passage := crossing.merged({"speed":ride.driver.speed(), "automatic":ride.driver.driving_itself()})
	_travel(target.scene, target.get("stretch",""), _vec3(target.at), false, "", passage)
	return true


# A place brings its house, then its neighbours and its street, each in a picture of its own, and the first pictures of a new
# place take long whatever it is. Nobody needs to see that: the curtain stays until all is there and four pictures in a row came in time.
# What a page still has to fetch is waited for as for any other place. Then `at_most` seconds for the pictures.
func _settled(at_most := 6.0) -> void:
	if road == null:
		_sync_camera(0.0)
		# What the streets have here is built for where the eye is, and the eye follows in the next picture.
		for i in 2:
			await get_tree().process_frame
			if not is_inside_tree(): return
		for sh: Shell in extra_shells.values(): _light_place(sh)
		var began := Time.get_ticks_msec()
		while not _places_whole() and _worth_waiting(began, road_load_timeout_ms):
			# While a saved trip opens (or a test pauses _process), _process() leaves the town alone.
			if _restoring_road or not is_processing():
				town.follow(camera.global_position)
				_show_places(camera.global_position, true)
			if extra_shells.has("sm/streets") and extra_shells["sm/streets"].drawn():
				extra_shells["sm/streets"].root.step_curtain(camera.global_position)
			await get_tree().process_frame
			if not is_inside_tree(): return
		_stood = _places_whole()
		if not _stood: hud.say("Some of the streets here have not come yet. They follow as soon as there is a line.", 8.0)
	var until := Time.get_ticks_msec() + int(at_most * 1000.0)
	var calm := 0
	var last := Time.get_ticks_usec()
	while calm < 4 and Time.get_ticks_msec() < until:
		await get_tree().process_frame
		if not is_inside_tree(): return
		var now := Time.get_ticks_usec()
		calm = calm + 1 if now - last < 50000 and _places_whole() else 0
		last = now


func _places_whole() -> bool:
	if road == null and town:
		var eye := camera.global_position
		if not town.complete_near(eye, 160.0): return false
		for sh: Shell in shells.values() + extra_shells.values():
			if not sh.drawn() and Vector2(eye.x - sh.frame.origin.x, eye.z - sh.frame.origin.z).length() < sh.reach: return false
	for sh: Shell in shells.values() + extra_shells.values():
		for one in [sh.root, sh.outside]:
			if is_instance_valid(one) and one.is_inside_tree() and "around" in one and not one.around: return false
	return true


func can_choose_stop() -> bool:
	return _can_save() and not hud.curtain.busy and not card_open()


## Jumps to an earned, loadable stop from the T stop list without re-applying N mileage or stamps.
func start_at_stop(stop_id: String) -> bool:
	if not can_choose_stop():
		return false
	var chosen := {}
	for row in journey.stop_list():
		if str(row.id) == stop_id:
			chosen = row
			break
	if chosen.is_empty() or not bool(chosen.can_load):
		return false
	hud.set_stops_open(false)
	var sc := str(chosen.scene)
	var sid := str(chosen.stretch)
	var vid := str(chosen.venue)
	var at: Vector3 = chosen.at
	var spec := journey.scene_spec(sc)
	if spec.has("road") and sid == "":
		sid = str(spec.start_stretch)
		at = _vec3(spec.start_at)
	if sc == _mounted_scene and road == null:
		_jump_in_town(vid, at, func() -> String:
			journey.trip.stop_charge()
			_release_aside_save()
			return "Started at %s" % str(chosen.name))
		return true
	_travel(sc, sid, at, false, vid)
	return true


## To another place of the same town. Its streets are built behind the curtain, as after any other journey.
func _jump_in_town(venue_id: String, at: Vector3, then: Callable) -> void:
	_let_go()
	hud.curtain.across(func() -> void:
		var said: String = then.call()
		if venue_id == "" and not at.is_finite(): _enter_scene(_mounted_scene)
		else: _place_in_town(venue_id, at)
		_sync_clock_light(true)
		hud.say(said, 5.0)
		_save_now()
		await _settled())


## The way a stop on the road is passed: towards the next stop of this town, or on from the last one.
func _way_on(at: Vector3) -> Vector3:
	var before := Vector3.INF
	var here := false
	for cp in journey.checkpoints:
		if str(cp.get("scene", "")) != _mounted_scene: continue
		var spot := venue_anchor(str(cp.get("venue", "")), "bay")
		if not spot.is_finite(): spot = _vec3(cp.get("at", []))
		if not spot.is_finite(): continue
		if here: return spot - at
		here = spot.distance_to(at) < 1.0
		if not here: before = spot
	return at - before if here and before.is_finite() else Vector3.ZERO


## Into the lane nearest to a stop that has no bay of its own, facing onward.
func _move_to_lane(at: Vector3) -> bool:
	if ride == null or ride.traffic == null or ride.traffic.net == null: return false
	var net = ride.traffic.net
	var on: Dictionary = net.nearest(at, _way_on(at))
	if on.is_empty(): return false
	var pose := Basis.looking_at(net.way(on.lane, on.s))
	_move_to_point(net.point(on.lane, on.s), pose.get_euler().y)
	return true


func _place_in_town(venue_id: String, at: Vector3) -> void:
	if venue_id != "":
		var bay := venue_anchor(venue_id, "bay")
		if bay.is_finite():
			var turn: float = shells[venue_id].turn("bay") if shells.has(venue_id) else 0.0
			# The place first: its ground is what they stand on.
			_show_places(bay)
			_move_to_point(bay, turn)
			return
		var door := venue_anchor(venue_id, "door")
		if door.is_finite():
			_show_places(door)
			_move_to_point(door, 0.0)
			return
	if at.is_finite():
		if not _move_to_lane(at): _move_to_point(at + Vector3(3.2, 0.0, 6.0), 0.0)
		_show_places(at)


func _no_way(spec: Dictionary, at_crossing := false) -> String:
	var place := str(spec.get("label", "the next place")).get_slice(" · ", 0)
	if at_crossing:
		return "Could not load %s. Check the connection, then drive forward in a few seconds to retry." % place
	if _retry_restore.is_valid():
		return "Could not load %s right now. Check the connection and press R to try again." % place
	return "Could not load %s right now. Check the connection, then choose it again." % place


## Where the car stands for whoever comes into a town without a place in it to go to.
func _entry(spec: Dictionary) -> Vector3: return _vec3(spec.get("entry_car", [3.2, 0.0, 64.9]))


func _enter_scene(scene_id: String, start_stretch := "", start_at := Vector3.INF, venue_id := "", allow_fallback := false) -> void:
	_mount_scene(scene_id, start_stretch, start_at, allow_fallback)
	if _mounted_scene != scene_id: return
	hud.show_streets()
	var spec: Dictionary = journey.scene_spec(scene_id)
	if spec.has("road"):
		var at := start_at if start_at.is_finite() else _vec3(spec.get("start_at", [0.0, 0.0, 0.0]))
		_place_on_road(at)
		return
	if venue_id != "" or start_at.is_finite():
		_place_in_town(venue_id, start_at)
		return
	var entry := _entry(spec)
	var entry_yaw := float(spec.get("entry_yaw", 0.0))
	_move_to_point(entry, entry_yaw)


func _move_to_point(car_at: Vector3, car_yaw: float) -> void:
	_let_go()
	if ride:
		ride.driver.release()
		ride.driver.drive.stop()
		ride.set_down(Transform3D(Basis(Vector3.UP, car_yaw), car_at))
		if ride.seated:
			walker.body = ride.car.position
			yaw = 0.0
		else:
			var beside := car_at + Basis(Vector3.UP, car_yaw) * Vector3(1.8, 0.0, 0.0)
			var h := town.footing.floor_height_at(beside)
			if is_nan(h):
				h = 0.0
			walker.place(Vector3(beside.x, h, beside.z))
			yaw = car_yaw
	else:
		var h := town.footing.floor_height_at(car_at)
		walker.place(Vector3(car_at.x, 0.0 if is_nan(h) else h, car_at.z))
		yaw = car_yaw


func _check_venue_cues() -> void:
	if journey.card_open():
		return
	for v in journey.scene_venues():
		var vid := str(v.id)
		var door := venue_anchor(vid, "door")
		if not door.is_finite():
			continue
		var d := Vector2(walker.body.x - door.x, walker.body.z - door.z).length()
		var approach := str(v.get("approach", ""))
		if approach != "" and d < 14.0 and not _cued.has(vid + ":approach"):
			_cued[vid + ":approach"] = true
			hud.say(approach, 5.0)
		if str(v.get("kind", "")) == "cafe" and d < 4.0 and not _cued.has(vid + ":welcome"):
			_cued[vid + ":welcome"] = true
			hud.say(str(v.get("welcome", "")), 4.5)


func _unhandled_input(event: InputEvent) -> void:
	if traveller.open:
		traveller.drag(event)
		return
	# Held down and dragged, so that the pointer stays free for the panels.
	if event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		_looked = 0.0
		var turn := 0.0042 * 720.0 / maxf(get_viewport().get_visible_rect().size.y, 360.0) * zoom
		yaw += event.relative.x * turn
		pitch = clampf(pitch + event.relative.y * turn, -1.4, 1.4)
		if state() == "car" and not ride.outside:
			yaw = clampf(yaw, -2.6, 2.6)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom(0.94 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.94)
	elif event is InputEventPanGesture: _zoom(pow(1.03, event.delta.y))
	elif event is InputEventMagnifyGesture: _zoom(1.0 / maxf(event.factor, 0.1))


func _zoom(by: float) -> void:
	zoom = clampf(zoom * by, 0.5, 1.35 if state() == "car" else 1.8)
	shoulder.arm = ARM * clampf(zoom, 0.5, 1.8)


# Neighbouring stretches overlap for physics, but only the owner draws the road.
func _waiting_for_ground(at: Vector3) -> bool:
	if road == null or road.here == null or road.here.away(at) == 0.0: return false
	var next := road.whose(at)
	return next == null or not next.visible


## The car stands where its road goes on and what comes next is not there yet.
func waits_for_road() -> bool:
	if _resume_at.is_finite(): return true
	if road == null or road.here == null or ride == null: return false
	return _waiting_for_ground(ride.car.position - ride.driver.pose.basis.z * (ride._half.y + 6.0))


# For as long as it lasts, and with the reason once there is no line.
func _say_waiting() -> void:
	hud.say(Words.line("hud.road_no_line" if later.silent() > 5.0 else "hud.road_waiting"), 2.0)


# The next 80 km travel into the browser's store while nobody waits for anything, so that the road goes on without a line.
func _look_ahead() -> void:
	var here := "%s/%s/%d" % [_mounted_scene, road.here.id if road and road.here else "", _direction]
	if here == _looked_ahead: return
	_looked_ahead = here
	later.keep_ahead(route.ahead(journey, _mounted_scene, road.here.id if road and road.here else "", _direction, KEEPS_AHEAD, road, _surface_files))


# What _ensure_road_scans() will ask for when this scene opens.
func _surface_files(spec: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var of := str(spec.get("place", "res://data/place.json"))
	# A place further on tells what its ground is made of once its own files are there.
	if not FileAccess.file_exists(ROAD_SCANS_MANIFEST) or not FileAccess.file_exists(of): return out
	var sheet = JSON.parse_string(FileAccess.get_file_as_string(ROAD_SCANS_MANIFEST))
	var place = JSON.parse_string(FileAccess.get_file_as_string(of))
	if not sheet is Dictionary or not place is Dictionary: return out
	var wanted := _ground_scans(place.look.ground)
	for row: Dictionary in sheet.get("files", []):
		if _wants_scan(row, wanted, not spec.has("profile")): out.append(str(sheet.get("base", ROAD_SCANS_PARCEL)).path_join(str(row.file)))
	return out


# The front axle can leave the surveyed ground before the origin of the
# car does. Stop with all wheels supported, even when backing up. The
# driver's yaw stays level when missing ground has already tipped the car.
func _missing_deck() -> Vector3:
	if road == null or road.here == null: return Vector3.INF
	var p := ride.car.position
	if _waiting_for_ground(p): return p
	var speed := ride.driver.speed()
	if absf(speed) < .001: return Vector3.INF
	var end := p - ride.driver.pose.basis.z * (signf(speed) * ride._half.y)
	if _waiting_for_ground(end): return end
	return Vector3.INF


func _process(dt: float) -> void:
	if album.reviewing: return
	if _restoring_road or _retry_restore.is_valid():
		hud.show_now(0.0)
		if OS.has_feature("web"): _publish_web_state()
		return
	if _warm >= 0:
		_step_warm()
		return
	if OS.has_feature("web") and not hud.curtain.busy:
		_poll_web_cmd()
	if _travelling or _watched:
		if OS.has_feature("web"): _publish_web_state()
		return
	if traveller.step(dt):
		if OS.has_feature("web"): _publish_web_state()
		return
	var blocked := journey.card_open()
	if journey.opening_active():
		_shot += dt / SHOT
		if _shot >= 1.0: act("skip")
	if not blocked:
		var turn := (1.0 if Input.is_key_pressed(KEY_LEFT) else 0.0) - (1.0 if Input.is_key_pressed(KEY_RIGHT) else 0.0)
		yaw += turn * dt * 1.8
		if turn != 0.0: _looked = 0.0
	var wish := Vector2.ZERO if blocked or _typing else hud.keys.way("move", state())
	var seated := state() == "car"
	if wish != Vector2.ZERO and counter.open(): counter.close()
	var led := pilot.step(dt, wish != Vector2.ZERO or (seated and not blocked and hud.keys.held("brake", "car")))
	seated = state() == "car"
	var moved := 0.0
	var foot_speed := 0.0
	if ride:
		var brake := seated and not blocked and hud.keys.held("brake", "car")
		if _resume_at.is_finite():
			if not seated or not _road_on or not road or brake or wish != Vector2.ZERO:
				_resume_at = Vector3.INF
				_road_on = false
			elif not blocked and not _waiting_for_ground(_resume_at):
				_resume_at = Vector3.INF
				_road_on = ride.go(_road_target())
				hud.say("Driving on" if _road_on else "Take the wheel · G to resume", 2.)
			else: _say_waiting()
		var before_car := ride.car.transform
		var before_lane := _debug_route_idx
		var before_s := _debug_route_s
		if _debug_cruise > 0.0 and seated and road != null and road.here != null:
			_step_debug_cruise(minf(dt, 0.05))
		else:
			var pedals := wish if seated else Vector2.ZERO
			# Where the car has driven itself to, it stays: the speed is held for a hand on the wheel, not for nobody.
			var by_itself: bool = ride.driver.driving_itself()
			if pilot.on or _was_by_itself and not by_itself and wish == Vector2.ZERO: ride.driver.cruise_hold = false
			_was_by_itself = by_itself
			# Behind a card nobody steers: the car rolls out, and keeps its speed again afterwards.
			var holds: bool = ride.driver.cruise_hold
			if blocked: ride.driver.cruise_hold = false
			ride.step(dt, pedals, brake, 0.0, walker.body)
			if blocked: ride.driver.cruise_hold = holds
		if seated:
			var missing := _missing_deck()
			if missing.is_finite():
				_debug_waited_ground = true
				_debug_route_idx = before_lane
				_debug_route_s = before_s
				if _road_on and ride.driver.driving_itself() and not brake and wish == Vector2.ZERO:
					_resume_at = missing
				ride.set_down(before_car)
				_say_waiting()
			moved = Vector2(ride.car.position.x - before_car.origin.x, ride.car.position.z - before_car.origin.z).length()
			walker.body = ride.car.position
	_wished = wish != Vector2.ZERO
	_look_ahead()
	if seated: _to_door = false
	if not seated and not blocked:
		var before := walker.body
		if wish != Vector2.ZERO: hands.stand()
		if hands.chair.is_empty() and not (_to_door and _walk_to_door(dt, wish)) and _crossing == "":
			if led.is_empty(): walker.step(dt, wish, yaw, RUN if hud.keys.held("run", "foot") else WALK)
			else: walker.step(dt, Vector2(0, 1), atan2(-led.way.x, -led.way.z), led.pace)
		if _waiting_for_ground(walker.body): walker.place(before)
		elif dt > 0.0:
			foot_speed = Vector2(walker.body.x - before.x, walker.body.z - before.z).length() / dt
	_foot_speed = foot_speed
	if not blocked:
		var step_dt := minf(dt, 0.1)
		var speed := absf(ride.driver.speed()) if (seated and ride) else foot_speed
		if journey.trip.is_charging() and seated and speed > 0.5:
			journey.trip.stop_charge()
		var trip_res := journey.step_trip(step_dt, speed, not seated, road != null, moved if seated else 0.0)
		_sync_clock_light(false)
		# Autopilot service pull-in, charging/wait, rejoin, and empty-battery rescue (never strands anyone).
		if seated and ride and ride.driver.driving_itself():
			_step_auto_service(step_dt, trip_res.charge_done)
			if journey.battery <= 0.0 and not journey.trip.is_charging() and ride.driver.parking_state() == "":
				var resc := journey.rescue_battery()
				_sync_clock_light(true)
				hud.say(str(resc.get("message", "")), 5.0)
			elif not trip_res.notices.is_empty() and _auto_stop.is_empty():
				hud.say(str(trip_res.notices[0]), 5.0)
		else:
			if not _auto_stop.is_empty():
				_clear_auto_service()
			if not trip_res.notices.is_empty():
				hud.say(str(trip_res.notices[0]), 5.0)
	var did_cross := false
	if road != null and road.here != null:
		road.occupy(_occupied_points())
		did_cross = road.cross(walker.body)
	# Behind a car that drives, the eye comes round again by itself.
	_looked += dt
	if seated and ride and ride.outside and _looked > 1.6 and absf(ride.driver.speed()) > 2.0:
		var back := 1.0 - exp(-2.4 * dt)
		yaw = lerpf(wrapf(yaw, -PI, PI), 0.0, back)
		pitch = lerpf(pitch, 0.0, back)
	hands.step(dt, seated and _crossing == "", blocked)
	if _to_leave and (not seated or hands.let_go()):
		_to_leave = false
		if seated: act("leave")
	_sync_camera(dt)
	air.follow(dt, camera.global_position, _where())
	_show_you(dt)
	if road != null and road.here != null:
		if not did_cross:
			road.follow(dt, camera.global_position)
		road.light(rig.sky_light() + rig.sun_light() * 0.3, rig.sun_direction, 0.45 * smoothstep(0.12, -0.08, rig.sun_direction.y))
	else:
		town.follow(camera.global_position)
		_show_places(camera.global_position, OS.has_feature("web"))
	_open_eye(dt, camera.global_position)
	if ride:
		for sh: Shell in shells.values():
			if sh.outside and sh.outside.has_method("carry"): sh.outside.carry(ride.car, rig.sun)
		dash.show_now({"hour": clock.hour})
		ride.show_at(dt, camera, {"daylight": rig.day, "rain": 0.0, "page": dash.page(), "lamps": _lamps})
		ride.car.light(rig)
	ears.hear(dt)
	# Behind the curtain of a jump the car still rolls on. Where it gets to does not count: the jump goes to a stop itself.
	var arrived := {} if hud.curtain.busy else journey.check_proximity(walker.body, road.here.id if (road != null and road.here != null) else "")
	if arrived.get("ok", false):
		hud.say(str(arrived.get("message", "")), 7.0)
		_save_now()
		_keep_driving(arrived)
	if not blocked and _cross_scene(): return
	_check_venue_cues()
	_step_host()
	_step_line(dt)
	wayside.step(dt)
	_tend_figure()
	_ahead_step()
	hud.show_now(dt)
	if OS.has_feature("web"):
		_publish_web_state()
	if not blocked and _can_save() and not keep.tick(dt, snapshot):
		hud.say(keep.trouble, 3.0)


# Renders the first looks (from the wheel, inside the room, out of the door) behind the initial curtain so their
# shaders belong to the `early` boot list and their GPU buffers and mirror targets are warm before card 1 appears.
func _step_warm() -> void:
	var home := str(journey.data.get("origin", ""))
	var door := venue_anchor(home, "door")
	var bay := venue_anchor(home, "bay")
	var out := (bay - door) * Vector3(1, 0, 1)
	out = out.normalized() if out.length() > 0.1 else Vector3.LEFT
	match _warm:
		0:
			if ride:
				camera.cull_mask = 1 | Surroundings.LAYER | Surroundings.INSIDE | Surroundings.MIRROR | PacificLight.LAYER
				camera.global_transform = ride.car.global_transform * ride.car.view(0.0, 0.0)
				ride.car.show_at(0.0, camera, {"daylight": rig.day, "rain": 0.0, "inside": true, "cut": true})
				ride.car.light(rig)
		1:
			camera.cull_mask = 1 | Surroundings.LAYER | PacificLight.LAYER
			if ride:
				ride.car.show_at(0.0, camera, {"daylight": rig.day, "rain": 0.0, "inside": false})
				ride.car.light(rig)
			if you and door.is_finite():
				you.warm()
				you.step(0.0, {"how": "foot", "at": Transform3D(Basis(), door + out * 3.0)})
			if door.is_finite():
				camera.look_at_from_position(door + out * 0.35 + Vector3.UP * 0.65, bay + Vector3.UP * 0.85 if bay.is_finite() else door + out * 8.0)
		2:
			_film(2, 0.5)
		_:
			_warm = -1
			_filmed = -1
			camera.cull_mask = 0xFFFFF
			_sync_camera(0.0)
			hud.show_now(0.0)
			hud.curtain.visible = false
			hud.curtain.color.a = 0.0
			ahead.curtain(true)
			_publish_web_state()
			return
	_warm += 1
	hud.show_now(0.0)


func _scene_latitude(spec: Dictionary) -> float:
	if spec.has("latitude"):
		return float(spec.latitude)
	if spec.has("road"):
		var place_path := str(spec.road).get_base_dir().path_join("place.json")
		if FileAccess.file_exists(place_path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(place_path))
			if parsed is Dictionary and parsed.get("latitude") is Dictionary:
				return float(parsed.latitude.get("value", 34.01))
	return 34.01


func _scene_occasions(scene_id: String, at := Vector3.INF, venue_id := "", hour := NAN) -> String:
	var names := PackedStringArray()
	var spec: Dictionary = journey.scene_spec(scene_id)
	if scene_id == "sm":
		var origin_id := str(journey.data.get("origin", ""))
		var home_bay := venue_anchor(origin_id, "bay")
		var origin_pt := home_bay if home_bay.is_finite() else _entry(spec)
		var away := Vector2(at.x - origin_pt.x, at.z - origin_pt.z).length() if at.is_finite() else 0.0
		if venue_id == "sm/bubueys":
			names.append("town")
			names.append("bubueys")
		elif away > 350.0:
			names.append("town")
			var bub_at := Vector3.INF
			if shells.has("sm/bubueys"):
				bub_at = shells["sm/bubueys"].frame.origin
			else:
				for v in journey.data.get("venues", []):
					if v is Dictionary and str(v.get("id", "")) == "sm/bubueys":
						bub_at = _vec3(v.get("at", []))
						break
			if bub_at.is_finite() and Vector2(at.x - bub_at.x, at.z - bub_at.z).length() < 600.0:
				names.append("bubueys")
		else:
			names.append("drive")
	elif scene_id != "":
		names.append("coast" if spec.has("profile") else scene_id)
	var lat := _scene_latitude(spec)
	var hr := journey.hour if is_nan(hour) else hour
	var sun_y := Clock.Atmosphere.sun_direction(lat, hr, clock.declination).y
	if rad_to_deg(asin(clampf(sun_y, -1.0, 1.0))) < 10.0:
		names.append("evening")
	return " ".join(names)


func _ahead_step() -> void:
	if not ahead.enabled: return
	var tag := "drive"
	var soon := []
	var over := []
	var sun_deg := rad_to_deg(asin(clampf(clock.sun().y, -1.0, 1.0)))
	var home_bay := venue_anchor(str(journey.data.get("origin", "")), "bay")
	var from_home := Vector2(camera.global_position.x - home_bay.x, camera.global_position.z - home_bay.z).length() if home_bay.is_finite() else 0.0
	if sun_deg < 10.0:
		soon.append("evening")
	elif sun_deg > 15.0:
		over.append("evening")
	if journey.active_scene == "sf_bush":
		tag = "sf_bush"
		over.append("drive")
		over.append("town")
		over.append("bubueys")
		over.append("big_sur")
		over.append("sf")
	elif journey.active_scene == "sf":
		tag = "sf"
		over.append("drive")
		over.append("town")
		over.append("bubueys")
		over.append("big_sur")
	elif journey.active_scene == "big_sur":
		tag = "big_sur"
		over.append("drive")
		over.append("town")
		over.append("bubueys")
		over.append("sf_bush")
	elif road is Through.Profile:
		tag = "coast"
	elif shells.has("sm/bubueys") and shells["sm/bubueys"].drawn():
		tag = "bubueys"
	elif from_home > 350.0:
		tag = "town"
	if sun_deg < 0.0 and tag in ["drive", "town", "big_sur"]:
		tag = "evening"
	if journey.active_scene == "sm":
		over.append("sf")
		over.append("sf_bush")
		if from_home <= 350.0:
			soon.append("drive")
		if state() == "car" or from_home > 80.0:
			soon.append("town")
		if shells.has("sm/bubueys"):
			var b_at: Vector3 = shells["sm/bubueys"].frame.origin
			var away := Vector2(camera.global_position.x - b_at.x, camera.global_position.z - b_at.z).length()
			if away < 2000.0:
				soon.append("bubueys")
	if journey.active_scene == "sm" and state() == "car":
		soon.append("coast")
	if journey.active_scene == "sm" and journey.earned_preview_count() >= 5:
		soon.append("big_sur")
	if journey.active_scene == "big_sur":
		soon.append("sf")
	if journey.active_scene == "sf":
		soon.append("sf_bush")
	ahead.predict(tag, soon, over)


func _sync_camera(dt: float) -> void:
	if _viewer != Transform3D():
		camera.global_transform = _viewer
		return
	if traveller.open:
		traveller.film(camera)
		return
	if journey.opening_active() and _film(journey.card_index, _shot): return
	if _filmed != -1: _cut_to(-1)
	if state() == "car" and ride:
		camera.global_transform = ride.eye(dt, yaw, pitch)
		camera.fov = clampf((FOV + ride.widens()) * minf(zoom, 1.35), 28.0, 92.0)
		return
	camera.fov = FOV
	if not hands.chair.is_empty():
		var eye: Vector3 = hands.chair.seat.origin + Vector3.UP * 0.72
		var glance: float = hands.chair.get("glance", 0.0)
		var side := 0.42 if glance == 0.0 else 0.42 * signf(glance)
		var offset := Vector3(side, 0.22, 1.28) if over_shoulder else Vector3(0, 0.0, -0.13)
		camera.rotation = Vector3(pitch, yaw, 0.0)
		camera.position = eye + camera.basis * offset
		return
	if you and over_shoulder:
		var to := shoulder.eye(walker, yaw, pitch, dt)
		_ease = minf(1.0, _ease + dt / 0.8)
		camera.global_transform = _ease_from.interpolate_with(to, smoothstep(0.0, 1.0, _ease)) if _ease < 1.0 else to
	else:
		camera.position = walker.eye(yaw)
		camera.rotation = Vector3(pitch, yaw, 0.0)


func _figure_folder(one: String) -> String: return figure_fmt % one


# Another figure. The one there was stays if it cannot be read.
func _be(one: String) -> bool:
	if you == null: return false
	if one == who: return true
	you.cut()
	if you.open(_figure_folder(one)):
		who = one
		hands.of(_figure_folder(one))
		traveller.wear()
		return true
	return false


func _figure_ready(one: String) -> bool:
	var folder := _figure_folder(one)
	return FileAccess.file_exists(folder.path_join("player.json")) and Later.whole(folder, "player.json")


func _try_open_figure(one: String, announce := false) -> bool:
	if not _figure_ready(one): return false
	var folder := _figure_folder(one)
	var ok := _be(one)
	if one != FIGURES[0] and (OS.has_feature("web") or Later._packs.has(folder)):
		Later.drop_pack(folder)
	if ok:
		_saved_who = ""
		_want_who = ""
		_figure_tries = 0
		_figure_rests = 0
		if announce:
			hud.say("Someone else takes the trip", 1.8)
			_save_now()
		return true
	_figure_tries += 1
	_figure_rests = Time.get_ticks_msec() + mini(2000 << mini(_figure_tries, 4), 30000)
	return false


func _tend_figure() -> void:
	if Engine.get_process_frames() % 30 == 0: Cast.tend(later, shells.values().filter(func(sh): return sh.drawn()).map(func(sh): return sh.root), traveller.face)
	var target := _want_who if _want_who != "" else _saved_who
	if target == "" or target == who or you == null: return
	if _figure_bringing or Time.get_ticks_msec() < _figure_rests: return
	var announce := _want_who == target
	if _figure_ready(target):
		_try_open_figure(target, announce)
		return
	if later == null or (not OS.has_feature("web") and later.from.is_empty()): return
	_figure_bringing = true
	var folder := _figure_folder(target)
	later.bring(folder, func() -> void:
		_figure_bringing = false
		var now_target := _want_who if _want_who != "" else _saved_who
		if now_target != target: return
		_try_open_figure(target, _want_who == target), 0.0, "player.json")


func _switch_figure(one: String) -> void:
	if you == null or one == who: return
	if one == FIGURES[0]:
		if _be(one):
			_saved_who = ""
			_want_who = ""
			hud.say("Someone else takes the trip", 1.8)
			_save_now()
		else:
			hud.say("The other traveller has not come yet", 2.5)
		return
	if _figure_ready(one):
		if not _try_open_figure(one, true):
			hud.say("The other traveller has not come yet", 2.5)
		return
	_want_who = one
	_figure_rests = 0
	hud.say("The other traveller has not come yet", 2.5)
	_tend_figure()


func _prepare_figure(one: String) -> bool:
	if _figure_ready(one): return true
	if later == null or (not OS.has_feature("web") and later.from.is_empty()): return false
	var folder := _figure_folder(one)
	later.bring(folder, func() -> void: pass, 0.0, "player.json")
	var began := Time.get_ticks_msec()
	while not _figure_ready(one) and _worth_waiting(began, road_load_timeout_ms):
		await get_tree().process_frame
	if not _figure_ready(one):
		later.cancel(folder + ".pck")
		return false
	return true


# Whoever plays, where they are, and as much of them as this view can show.
# Whether they stand on the driver's side, no farther than this from where one gets in or has got out.
func _by_the_door(entering: bool, far: float) -> bool:
	if you == null: return false
	var spot := you.beside(ride.car.global_transform, entering)
	var there := ride.car.global_transform.affine_inverse()
	return walker.body.distance_to(spot) < far and (there * walker.body).x * (there * spot).x > 0.5


# Straight to the driver's door, or round the car by the shorter end that is free. Empty if no way leads there.
func _way_to_door() -> Array:
	if you == null: return []
	var spot := you.beside(ride.car.global_transform)
	var ways := [[spot]]
	var half := Vector2(ride.car.sheet.size[1], ride.car.sheet.size[0]) * 0.5 + Vector2(0.55, 0.45)
	var side := signf((ride.car.global_transform.affine_inverse() * walker.body).x)
	for end in [-1.0, 1.0]:
		var near_: Vector3 = ride.car.global_transform * Vector3(side * half.x, 0, end * half.y)
		var far: Vector3 = ride.car.global_transform * Vector3(-side * half.x, 0, end * half.y)
		ways.append([near_, far, spot])
	var best := []
	var least := 12.0
	for way in ways:
		var from := walker.body
		var long := 0.0
		for to: Vector3 in way:
			var on := walker.ground.floor_height_at(Vector3(to.x, from.y, to.z)) as float
			to = Vector3(to.x, on, to.z)
			if is_nan(on) or not walker.opens(from, to):
				long = INF
				break
			long += from.distance_to(to)
			from = to
		if long < least:
			least = long
			best = way
	return best


## Whoever is set down somewhere else is not on their way to a door any more, nor half through one, and the eye goes with them.
func _let_go() -> void:
	_resume_at = Vector3.INF
	hands.clear()
	wayside.reset()
	_to_door = false
	_to_leave = false
	_door_way = []
	if you: you.cut()
	_crossing = ""
	if ride: ride.swings_door = true
	_ease = 1.0
	shoulder.reset()


func _get_in() -> void:
	hands.clear()
	_to_door = false
	_crossing = "in" if _by_the_door(true, 1.0) else ""
	ride.swings_door = _crossing == ""
	ride.enter(camera)
	yaw = 0.0
	pitch = 0.0


# Three steps to the door by themselves. Any key gives the feet back.
func _walk_to_door(dt: float, wish: Vector2) -> bool:
	_door_time += dt
	if wish != Vector2.ZERO or ride == null or not ride.near(walker.body):
		_to_door = false
		return false
	var way: Vector3 = _door_way[0] - walker.body
	way.y = 0.0
	if way.length() < (0.12 if _door_way.size() == 1 else 0.3):
		_door_way.pop_front()
		if _door_way.is_empty(): _get_in()
		return true
	if _door_time > 6.0:
		_get_in()
		return true
	walker.step(dt, Vector2(0, 1), atan2(-way.x, -way.z), 3.4 if _door_way.size() > 1 else clampf(way.length() / 0.4, 0.3, 1.0) * 2.4)
	return true


func _show_you(dt: float) -> void:
	if you == null: return
	you.visible = not journey.opening_active() and (_viewer == Transform3D() or filming)
	if not you.visible:
		hands.hide()
		return
	# Whoever steers or walks off is through the door at once, and so is whoever is somewhere else by now.
	if _crossing != "" and ((_crossing == "in") != (state() == "car") or _wished or absf(ride.driver.speed()) > 0.5):
		you.cut()
		_crossing = ""
	if _crossing != "":
		hands.hide()
		you.step(dt, {"how": _crossing, "at": ride.car.global_transform, "car": ride.car, "wheel": CarBody.rim_angle(ride.car.wheel_angle), "floor": walker.ground.floor_height_at,
			"landing": Transform3D(Basis(Vector3.UP, walker.facing), walker.body), "seen": "all" if (ride.outside if _crossing == "in" else over_shoulder) else "shadow"})
		return
	if state() == "car":
		you.step(dt, {"how": "car", "at": ride.car.global_transform, "car": ride.car, "wheel": CarBody.rim_angle(ride.car.wheel_angle), "seen": "all" if ride.outside else "headless"})
		hands.lay()
		return
	if not hands.chair.is_empty():
		you.step(dt, {"how": "seat", "at": hands.chair.seat, "seen": "all" if over_shoulder else "headless"})
		hands.lay("seat")
		return
	var seen := "all"
	# Nobody looks down their own collar.
	if not over_shoulder or shoulder.close(): seen = "shadow"
	# Out of their own eyes the body faces with the look.
	if not over_shoulder: walker.facing = yaw
	var feet := walker.body - Vector3.UP * (walker.lift + walker.rise)
	you.step(dt, {"how": "foot", "at": Transform3D(Basis(Vector3.UP, walker.facing), feet), "speed": _foot_speed, "running": walker.stride.jogging, "lift": walker.lift, "load": walker.stride.load, "floor": walker.ground.floor_height_at, "seen": seen})
	hands.lay("foot")


# The eye is used to the light at once after a cut.
func _cut_to(shot: int) -> void:
	_filmed = shot
	shoulder.reset()
	_ease = 1.0
	for sh: Shell in shells.values():
		if sh.drawn() and sh.root.has_method("arrive"): sh.root.arrive()


# The older game's three shots, from the place itself: down to the house from across the street, round the car, and up from the bed.
func _film(shot: int, u: float) -> bool:
	if shot != _filmed: _cut_to.call_deferred(shot)
	var home := str(journey.data.get("origin", ""))
	var door := venue_anchor(home, "door")
	var bay := venue_anchor(home, "bay")
	if not door.is_finite() or not bay.is_finite(): return false
	var out := (bay - door) * Vector3(1, 0, 1)
	out = out.normalized() if out.length() > 0.1 else Vector3.LEFT
	if shot == 0:
		var from := door + out * (23.0 - 7.0 * u) + out.cross(Vector3.UP) * (22.0 - 4.0 * u)
		camera.look_at_from_position(Vector3(from.x, door.y + 11.0 - 4.0 * u, from.z), door + out * 5.0 + Vector3.UP * 0.5)
	elif shot == 1 and ride:
		var car := ride.car.global_transform
		camera.look_at_from_position(car * Vector3(-3.0 + 2.0 * u, 1.32 - 0.43 * u, -5.65 + 0.9 * u), car * Vector3(0.32, 0.87, -1.0))
	else:
		# Sitting up in bed, and a look round to the door.
		var ease := smoothstep(0.0, 1.0, u)
		var bed := venue_anchor(home, "bed")
		if bed.is_finite():
			var eye := bed + Vector3.UP * lerpf(0.35, 0.62, ease)
			var ahead := atan2(eye.x - door.x, eye.z - door.z)
			camera.position = eye
			camera.rotation = Vector3(-0.1, ahead - 0.5 * (1.0 - ease), 0.0)
		else:
			camera.position = walker.eye(yaw) - Vector3.UP * 0.55 * (1.0 - ease)
			camera.rotation = Vector3(lerpf(-0.12, pitch, ease), yaw + 0.6 * (1.0 - ease), 0.0)
	return true


## Pictures of the page itself: `view:VENUE:ID` stands at one of the place's own views (place.json), `view:` gives the eye back.
func _view(parts: PackedStringArray) -> void:
	_viewer = Transform3D()
	if parts.size() < 3 or not shells.has(parts[1]) or not shells[parts[1]].drawn(): return
	var root: Node = shells[parts[1]].root
	for one: Dictionary in (root.place.get("views", []) if "place" in root else []):
		if one.id == parts[2]:
			_viewer = Transform3D(Basis(), root.at(_vec3(one.at))).looking_at(root.at(_vec3(one.look)))


func _poll_web_cmd() -> void:
	while true:
		var cmd := str(JavaScriptBridge.eval("(() => (window.__storyCmds && window.__storyCmds.length) ? String(window.__storyCmds.shift()) : '')()"))
		if cmd.is_empty(): return
		_run_web_cmd(cmd)


# What the car's screen on the page asks for: see web/README.md.
func _run_page_cmd(cmd: String) -> bool:
	var asked := cmd.get_slice(":", 0)
	var what := cmd.substr(asked.length() + 1)
	match asked:
		"act": act(what)
		"did": journey.line.did(what)
		"cruise":
			if not what.begins_with("set:"): return false
			set_cruise(int(what.substr(4)))
		"plate":
			plate.show_text(what)
			hud.say(Words.line("plate.done", {"plate": plate.text}), 2.5)
			_save_now()
		"track": track(what)
		"start_at": start_at_stop(what)
		"music": ears.step_back(what == "duck:1")
		"focus": _typing = what == "1"
		"film": _watch(what)
		"reading": hud.reading = what == "1"
		"screen": hud.screen = what == "1"
		"traveller": traveller.run(what)
		_: return false
	return true


# The page's own opening film. Under it the game stands still and is silent. After a first time it begins in the room, without its own title cards.
func _watch(what: String) -> void:
	_watched = what == "on"
	AudioServer.set_bus_mute(0, _watched)
	if what == "seen" and journey.opening_active(): act("skip_all")


func _run_web_cmd(cmd: String) -> void:
	if _run_page_cmd(cmd): return
	if cmd.begins_with("view:"): _view(cmd.split(":"))
	elif cmd.begins_with("look:"):
		var parts := cmd.split(":")
		if parts.size() >= 7:
			_viewer = Transform3D(Basis(), Vector3(float(parts[1]), float(parts[2]), float(parts[3]))).looking_at(Vector3(float(parts[4]), float(parts[5]), float(parts[6])))
		else:
			_viewer = Transform3D()
	elif cmd.begins_with("look_at:"):
		var parts := cmd.split(":")
		if parts.size() >= 5:
			var tx := float(parts[1])
			var tz := float(parts[2])
			var dist := float(parts[3])
			var h_off := float(parts[4])
			var ty := road.height_at(tx, tz) if road != null else town.footing.base(tx, tz)
			if not is_finite(ty): ty = walker.body.y
			var target := Vector3(tx, ty + 3.0, tz)
			var ex := tx + dist * 0.7
			var ez := tz + dist * 0.7
			var ey_g := road.height_at(ex, ez) if road != null else ty
			var ey := maxf(ty, ey_g if is_finite(ey_g) else ty) + h_off
			_viewer = Transform3D(Basis(), Vector3(ex, ey, ez)).looking_at(target)
	elif cmd.begins_with("hour:"):
		journey.hour = float(cmd.substr(5))
		_sync_clock_light(true)
	elif cmd.begins_with("battery:"):
		journey.battery = clampf(float(cmd.substr(8)), 0.0, 100.0)
	elif cmd.begins_with("food:"):
		journey.food = clampf(float(cmd.substr(5)), 0.0, 100.0)
	elif cmd == "save":
		_save_now()
	elif cmd.begins_with("road_timeout:"):
		road_load_timeout_ms = maxi(100, int(cmd.substr(13)))
	elif cmd.begins_with("anchor:"):
		var parts := cmd.split(":")
		if parts.size() >= 3:
			if parts[1] == "sm/bubueys" and not (shells.has("sm/bubueys") and shells["sm/bubueys"].drawn()): _bring_bubueys()
			var target := venue_anchor(parts[1], parts[2])
			# The window marker can be at eye height, outside the glass.
			# Approach from this room, retaining its floor on an upper storey.
			if parts[2] == "window" and target.is_finite():
				var room := venue_anchor(parts[1], "room")
				if room.is_finite():
					target = Vector3(target.x, room.y, target.z).move_toward(room, 1.25)
			if target.is_finite() and parts[2] == "bay" and state() == "car":
				ride.set_down(Transform3D(Basis(Vector3.UP, shells[parts[1]].turn("bay")), target))
			elif target.is_finite():
				var h := town.footing.floor_height_at(target)
				walker.place(Vector3(target.x, target.y if is_nan(h) else h, target.z))
	elif cmd.begins_with("scene:"):
		var next_scene := cmd.substr(6)
		var next_spec: Dictionary = journey.scene_spec(next_scene)
		if not next_spec.is_empty():
			if journey.opening_active(): journey.skip_opening()
			_travel(next_scene)
	elif cmd.begins_with("point:"):
		var parts := cmd.split(":")
		if parts.size() >= 3 and road != null and road.here != null:
			var pt := Vector3(float(parts[1]), 0.0, float(parts[2]))
			pt.y = road.height_at(pt.x, pt.z)
			_place_on_road(pt)
	elif cmd.begins_with("before_join:"):
		_place_before_join(maxf(50.0, float(cmd.substr(12))))
	elif cmd.begins_with("cruise:"):
		_debug_cruise = maxf(0.0, float(cmd.substr(7)))
		if _debug_cruise <= 0.0:
			_debug_route = PackedInt32Array()
			_debug_route_stretch = ""
		_debug_waited_ground = false
		if _debug_cruise > 0.0 and ride:
			ride.driver.release()
			ride.driver.drive.stop()
	elif cmd.begins_with("hide:"):
		# What a part of the road's life costs in draws: "hide:trees", "hide:scrub", "hide:under", "hide:roadside", and "hide:" shows all again.
		var what := cmd.substr(5)
		if road != null:
			for name: String in ["trees", "scrub", "under"]:
				if road.get(name) != null: road.get(name).visible = what != name
			for one in road.stretches.values():
				if one.has_node("Roadside"): one.get_node("Roadside").visible = what != "roadside"
	elif cmd.begins_with("ray:"):
		# Who draws what stands at a spot of the picture: "ray:0.4:0.3" (from the left, from the top) lists every visible piece whose box the ray meets.
		var parts := cmd.split(":")
		if parts.size() >= 3: _ray_pieces(float(parts[1]), float(parts[2]))
	elif cmd.begins_with("near:"):
		# What stands of the road's edge and of plants within so many metres of where the car is now, told with every state from now on
		# ("near:300", "near:0" ends it): for whoever measures how long after a join both are there.
		_debug_near = float(cmd.substr(5))
		_debug_near_at = Vector3(ride.car.global_position.x, 0.0, ride.car.global_position.z) if ride else Vector3.ZERO
		_debug_near_here = road.here.id if road != null and road.here != null else ""
		_debug_near_last = {}
	elif cmd.begins_with("off:"):
		# "off:/root/..." hides one piece of that list, "on:/root/..." shows it again.
		var piece := get_node_or_null(NodePath(cmd.substr(4)))
		if piece is Node3D: piece.visible = false
	elif cmd.begins_with("on:"):
		var piece := get_node_or_null(NodePath(cmd.substr(3)))
		if piece is Node3D: piece.visible = true
	elif cmd.begins_with("plain:"):
		# Pictures for comparing with photographs: without the game's panels over them.
		hud.visible = cmd.substr(6) != "1"
	elif cmd.begins_with("stretch:"):
		var parts := cmd.split(":")
		if parts.size() >= 4 and road != null:
			var sid := parts[1]
			var pt := Vector3(float(parts[2]), 0.0, float(parts[3]))
			_travel(_mounted_scene, sid, pt)


# Only a patch wholly inside the new stretch and the requested circle may be counted as one.
static func _inside_count(own: Rect2, patch: Rect2, centre: Vector2, within: float) -> bool:
	if not own.encloses(patch): return false
	var far := (patch.get_center() - centre).abs() + patch.size * 0.5
	return far.length_squared() <= within * within


# Edge pieces in view, and nearby trunks on the stretch where the probe was requested.
func _near_counts() -> Dictionary:
	var out := {"edge": 0, "edgeBits": false, "plants": {}}
	if road == null or road.here == null or road.here.id != _debug_near_here: return out
	var own: Rect2 = road.here.box()
	var centre := Vector2(_debug_near_at.x, _debug_near_at.z)
	var range2 := _debug_near * _debug_near
	var count := func(under: Node, what: String) -> int:
		var sum := 0
		var todo: Array[Node] = [under]
		while not todo.is_empty():
			var one: Node = todo.pop_back()
			todo.append_array(one.get_children())
			if not (one is GeometryInstance3D) or not one.is_visible_in_tree(): continue
			var box: AABB = one.global_transform * one.get_aabb()
			var p := Vector3(clampf(_debug_near_at.x, box.position.x, box.end.x), 0.0, clampf(_debug_near_at.z, box.position.z, box.end.z))
			if p.distance_to(_debug_near_at) > _debug_near: continue
			if what == "plants" and one is MultiMeshInstance3D and one.multimesh:
				# A thicket covers both stretches. At their common edge count trunks on this side only.
				var mm: MultiMesh = one.multimesh
				var n := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
				var patch := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
				if _inside_count(own, patch, centre, _debug_near):
					sum += n
				elif own.intersects(patch, true):
					var frame: Transform3D = one.global_transform
					for i in n:
						var base: Vector3 = frame * mm.get_instance_transform(i).origin
						var trunk := Vector2(base.x, base.z)
						if own.has_point(trunk) and trunk.distance_squared_to(centre) <= range2: sum += 1
			elif what == "edge": sum += 1
		return sum
	if road.here.has_node("Roadside"):
		out.edge = count.call(road.here.get_node("Roadside"), "edge")
		out.edgeBits = road.here.get_node("Roadside").more_left() if road.here.get_node("Roadside").has_method("more_left") else false
	for name: String in ["trees", "scrub", "under"]:
		if road.get(name) != null: out.plants[name] = count.call(road.get(name), "plants")
	return out


# Counted every sixth frame: the count itself is not to be what is measured.
func _near_now() -> Dictionary:
	if _debug_near <= 0.0: return {}
	if Engine.get_process_frames() % 6 == 0 or _debug_near_last.is_empty():
		_debug_near_last = _near_counts()
		_debug_near_last.ms = Time.get_ticks_msec()
	return _debug_near_last


func _ray_pieces(u: float, v: float) -> void:
	var size := get_viewport().get_visible_rect().size
	var spot := Vector2(u * size.x, v * size.y)
	var from := camera.project_ray_origin(spot)
	var way := camera.project_ray_normal(spot)
	var found := []
	var todo: Array[Node] = [get_tree().root]
	while not todo.is_empty():
		var one: Node = todo.pop_back()
		todo.append_array(one.get_children())
		if not (one is VisualInstance3D) or not one.is_visible_in_tree(): continue
		var box: AABB = one.global_transform * one.get_aabb()
		if box.size.length() < 0.01: continue
		var hit = box.intersects_ray(from, way)
		if hit == null and not box.has_point(from): continue
		found.append({
			"path": str(one.get_path()), "kind": one.get_class(),
			"at": [snappedf(box.position.x, 1.0), snappedf(box.position.y, 1.0), snappedf(box.position.z, 1.0)],
			"size": [snappedf(box.size.x, 1.0), snappedf(box.size.y, 1.0), snappedf(box.size.z, 1.0)],
			"far": snappedf(from.distance_to(hit), 1.0) if hit != null else 0.0,
		})
	JavaScriptBridge.eval("window.storyRay = " + JSON.stringify({"eye": [from.x, from.y, from.z], "way": [way.x, way.y, way.z], "pieces": found}) + ";")


func _publish_web_state() -> void:
	var origin_id := str(journey.data.get("origin", ""))
	var d_open: bool = shells.has(origin_id) and shells[origin_id].door_open()
	var payload := {
		"ready": not _restoring_road,
		"changing": hud.curtain.busy or _restoring_road,
		"wordsHidden": hud.hidden,
		"stood": _stood,
		"x": walker.body.x,
		"z": walker.body.z,
		"seated": state() == "car",
		"besideCar": ride != null and not ride.seated and ride.near(walker.body),
		"view": (ride.view if state() == "car" else "shoulder" if you and over_shoulder else "eyes") if ride else "",
		"who": who if you else "",
		"traveller": traveller.for_page(),
		"hands": hands.words(),
		"crossing": _crossing,
		"itself": ride != null and (ride.driver.driving_itself() or _resume_at.is_finite()),
		"insides": (camera.cull_mask & Surroundings.INSIDE) != 0,
		"drawn": shells.keys().filter(func(id): return shells[id].drawn()),
		"beside": extra_shells.keys().filter(func(id): return extra_shells[id].drawn()),
		"speed": absf(ride.driver.speed()) if ride else 0.0,
		"station": road.station(walker.body) if road is Through.Profile and road.here else -1.0,
		"direction": _direction,
		"doorOpen": d_open,
		"cardIndex": journey.card_index,
		"endCardOpen": journey.end_card_open,
		"freeRoam": journey.free_roam,
		"activeScene": journey.active_scene,
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"stretch": road.here.id if (road != null and road.here != null) else "",
		"stretches": road.stretches.keys() if road != null else [],
		"visibleStretches": road.stretches.keys().filter(func(id): return road.stretches[id].visible) if road != null else [],
		"waitedGround": _debug_waited_ground,
		"coming": str(road._coming.get("id", "")) if road != null and (road._reader != null or road._task >= 0) else "",
		"near": _near_now(),
		"earsPlaces": ears.places.size(),
		"earsRooms": ears.acoustics._room_sets.size(),
		"notice": hud._notice if hud._notice_left > 0.0 else "",
		"laterWaiting": later.waiting(),
		"laterArrived": later.arrived,
		"cashCents": journey.cash_cents,
		"drivenMetres": journey.driven_metres,
		"battery": journey.battery,
		"food": journey.food,
		"charging": journey.trip.is_charging(),
		"parkingState": ride.driver.parking_state() if ride else "",
		"hour": journey.hour,
		"previewCount": journey.earned_preview_count(),
		"productionCount": journey.earned_production_count(),
		"albumSize": album.count(), "film": album.film, "showTips": journey.line.lessons_enabled,
		"nextStop": str(journey.line.current_stop().get("id", "")),
		"nextStep": journey.line.current_step_key(),
		"cruiseMph": cruise,
		"cruiseMost": CRUISE_MOST,
		"plate": plate.text,
		"hudTabs": hud.tuck.away().size() == hud.PANELS.size(),
		"tucked": hud.tuck.away(),
		"clock": journey.clock_text(),
		"area": hud.area,
		"street": hud.street,
		"autopilot": pilot.on,
		"cardOpen": card_open(),
		"lights": _lamps == 1,
		"windowOpen": hands.answers("window_open"),
		"gauges": journey.trip.gauges(),
		"trip": _trip_for_page(),
		"place": _place_for_page(),
		"task": {"kind": wayside.task.get("kind", ""), "act": wayside.task.get("act", ""), "step": wayside.task.get("step", "")},
		"wayLeft": wayside.way.size(),
		"routeOnMap": wayside._drive.size(),
	}
	var spot := _where()
	if spot.is_finite(): payload.merge({"lat": spot.x, "lon": spot.y})
	JavaScriptBridge.eval("window.storyState = " + JSON.stringify(payload) + ";")


func _trip_for_page() -> Array:
	if Time.get_ticks_msec() - _trip_rows_at < 1000: return _trip_rows
	_trip_rows_at = Time.get_ticks_msec()
	var now := str(wayside.tracked().get("id", ""))
	var start := {}
	for row in journey.stop_list(): start[str(row.id)] = bool(row.can_load)
	_trip_rows = journey.line.stops.map(func(stop): return {"id": stop.id, "name": stop.name, "stamped": journey.line.is_stop_done(str(stop.id)),
		"canStart": start.get(str(stop.get("checkpoint", stop.id)), false), "tracked": str(stop.id) == now})
	return _trip_rows


func _place_for_page() -> Dictionary:
	var stop := wayside.tracked()
	return {} if stop.is_empty() else {"id": stop.id, "name": stop.name, "metres": roundi(wayside.metres())}


func _can_save() -> bool:
	return keep != null and not _travelling and not _restoring_road and not _retry_restore.is_valid()


func _save_now() -> void:
	if _can_save():
		ahead.prefer(_scene_occasions(journey.active_scene, walker.body, "", journey.hour))
		keep.write("auto", snapshot())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: _save_now()


func snapshot() -> Dictionary:
	var door_states := {}
	for vid in shells:
		if shells[vid].has_door():
			# The first door goes by the name of its place, as it did when each place had one.
			for key: String in shells[vid].doors: door_states[key.trim_suffix(":Door")] = shells[vid].doors[key]
	var out := kept.merged({
		"at": walker.body,
		"yaw": yaw,
		"doors": door_states,
		"ride": ride.state() if ride else kept.get("ride", {}),
		"over_shoulder": over_shoulder,
		"direction": _direction,
		"who": _saved_who if _saved_who in FIGURES else who,
		"journey": journey.snapshot(),
		"hands": hands.state(),
		"tracked": tracked,
		"plate": plate.text,
		"traveller": traveller.snapshot(),
		"cruise": cruise,
		"tucked": hud.tuck.away() if hud else [],
	}, true)
	if road != null and road.here != null:
		out["stretch"] = road.here.id
	else:
		out.erase("stretch")
	return out


func _restore(from: Dictionary) -> void:
	_let_go()
	if from.is_empty():
		return
	kept = from
	tracked = str(from.get("tracked", ""))
	plate.show_text(str(from.get("plate", Plate.FIRST)))
	if from.get("tucked") is Array: hud.tuck.put(from.tucked)
	cruise = clampi(int(from.get("cruise", 0)), 0, CRUISE_MOST)
	if ride: ride.driver.cruise = cruise * MPH
	# From before there were four views.
	if from.get("ride") is Dictionary and not from.ride.has("view"): from.ride.view = "chase"
	over_shoulder = bool(from.get("over_shoulder", true))
	var wanted_who := str(from.get("who", ""))
	var need_fig := wanted_who in FIGURES and wanted_who != who
	if need_fig:
		_saved_who = wanted_who
		if _figure_ready(wanted_who) and _try_open_figure(wanted_who, false):
			need_fig = false
	else:
		_saved_who = ""
	if from.get("journey") is Dictionary:
		journey.restore(from.journey)
	traveller.restore(from.get("traveller"))
	_direction = -1 if int(from.get("direction", 1)) < 0 else 1
	hands.restore(from.get("hands"))
	var saved_stretch := str(from.get("stretch", ""))
	var saved_at: Vector3 = from.get("at", Vector3.INF) if from.get("at") is Vector3 else Vector3.INF
	var spec: Dictionary = journey.scene_spec(journey.active_scene)
	var restore_occ := _scene_occasions(journey.active_scene, saved_at, "", journey.hour)
	var need_occ := ahead.enabled and ahead.pending(restore_occ) > 0
	if spec.has("road"):
		if saved_stretch == "":
			# A former town has no position in the new road's frame.
			saved_stretch = str(spec.get("start_stretch", ""))
			saved_at = _vec3(spec.get("start_at", []))
		if OS.has_feature("web") or need_occ:
			# Defer remote road restore behind the initial curtain so scans, stretch, and shaders finish staging before road.start().
			_restoring_road = true
			_restore_road_async.call_deferred(from, journey.active_scene, saved_stretch, saved_at)
			return
		if not _is_road_local(spec, saved_stretch, false):
			journey.active_scene = _mounted_scene
			return
	else:
		saved_stretch = ""
		# A page has the first streets of a town from the start. What stands further on still has to come, as does a city with parcels or evening shaders.
		var afar := saved_at.is_finite() and saved_at.distance_to(_entry(spec)) > AFAR
		if (OS.has_feature("web") and (spec.has("parcels") or afar or need_fig)) or need_occ:
			_restoring_road = true
			_restore_road_async.call_deferred(from, journey.active_scene, "", saved_at)
			return
	_mount_scene(journey.active_scene, saved_stretch, saved_at)
	if _mounted_scene != journey.active_scene:
		journey.active_scene = _mounted_scene
		if spec.has("road"):
			hud.say("Could not load Highway 1 right now. Check the connection and reload the page to go on from there.", 6.0)
		return
	hud.show_streets()
	_apply_saved_pose(from)


## A new highlight enters by the same loading path as a returning trip.
## Retire earlier lessons without awarding photos or changing money or distance.
func _begin_drive(start: Dictionary) -> void:
	journey.skip_opening()
	for cp: Dictionary in journey.checkpoints:
		if cp.id == start.next: break
		journey.preview_stamps[cp.id] = true
		journey.line.complete_stop(cp.id, false)
	journey._complete_dormant_before(str(start.next))
	journey.hour = float(start.hour)
	var spec := journey.scene_spec(start.scene)
	var at := _vec3(start.get("at", spec.get("start_at", [])))
	var sid := str(start.get("stretch", spec.get("start_stretch", "")))
	for cp: Dictionary in journey.checkpoints:
		if cp.id == start.get("from", ""):
			at = _vec3(cp.at)
			break
	_restoring_road = true
	_restore_road_async.call_deferred({"start_view":start.view}, start.scene, sid, at)


func _apply_saved_pose(from: Dictionary) -> void:
	_sync_clock_light(true)
	if road != null and str(from.get("stretch", "")).is_empty():
		if ride and from.get("ride") is Dictionary:
			ride.seated = from.ride.get("seated", false)
			ride.view = str(from.ride.view)
		_place_on_road(_vec3(journey.scene_spec(_mounted_scene).start_at))
		return
	var saved_doors = from.get("doors", {})
	if saved_doors is Dictionary:
		for vid in saved_doors:
			var place := str(vid).get_slice(":", 0)
			var key := str(vid) if ":" in str(vid) else place + ":Door"
			if shells.has(place) and shells[place].doors.has(key): shells[place].set_doors_open(town.footing, bool(saved_doors[vid]), key)
	if ride and from.get("ride") is Dictionary:
		# There is one car here, with its plate, its screen and its window. It is moved and not opened anew, which would take them away.
		var stood: Dictionary = from.ride.duplicate()
		stood.erase("folder")
		ride.restore(stood, from.get("at", walker.body), road.clear if road else Callable())
	var at = from.get("at")
	if at is Vector3 and at.is_finite() and not is_nan(town.footing.floor_height_at(at)):
		walker.place(at)
		if road == null:
			_fill_town(at)
			_show_places(at)
	if from.get("yaw") is float and is_finite(from.yaw):
		yaw = from.yaw
	walker.facing = yaw
	if from.get("hands") is Dictionary and from.hands.get("chair") is Dictionary:
		var chair: Dictionary = from.hands.chair
		_sit(str(chair.get("venue", "")), str(chair.get("key", "")), true)


func _restore_road_async(from: Dictionary, scene_id: String, saved_stretch: String, saved_at: Vector3) -> void:
	var wanted_who := str(from.get("who", ""))
	if wanted_who in FIGURES and wanted_who != who:
		_saved_who = wanted_who
		if await _prepare_figure(wanted_who):
			_try_open_figure(wanted_who, false)
	var spec: Dictionary = journey.scene_spec(scene_id)
	var occ := _scene_occasions(scene_id, saved_at, "", journey.hour)
	ahead.ask(occ, true)
	var staged: Dictionary = await _stage_road_candidate(spec, saved_stretch, saved_at) if spec.has("road") else {"ok": await _prepare_parcels(spec)}
	if staged.get("ok", false):
		while ahead.wait_curtain(occ, true):
			if ahead.curtain_elapsed_ms() > 2000:
				var prog := ahead.progress(occ)
				hud.curtain.show_progress("Preparing the picture, %d of %d" % [int(prog.done), int(prog.total)] if int(prog.total) > 0 else "Preparing the picture…")
			await get_tree().process_frame
		hud.curtain.show_progress("")
		if spec.has("road"):
			_commit_road_candidate(scene_id, spec, staged, false)
		else:
			if scene_id != _mounted_scene:
				_mount_scene(scene_id)
			hud.show_streets()
		journey.active_scene = scene_id
		if from.has("start_view"):
			ride.enter()
			ride.view = str(from.start_view)
			if road:
				_place_on_road(saved_at)
			else:
				_fill_town(saved_at)
				_place_in_town("", saved_at)
			_sync_clock_light(true)
		else:
			_apply_saved_pose(from)
		hud.say("")
	else:
		journey.active_scene = _mounted_scene
		if str(staged.get("reason", "")) == "missing_stretch":
			_set_aside_missing_save()
		else:
			# The opening town is only a backdrop. Retry this save, even if the trip has no next cut.
			_retry_restore = _restore_road_async.bind(from, scene_id, saved_stretch, saved_at)
			hud.say(_no_way(spec), 6.0)
	camera.cull_mask = 0xFFFFF
	_sync_camera(0.0)
	hud.show_now(0.0)
	await _settled()
	hud.curtain.visible = false
	hud.curtain.color.a = 0.0
	ahead.curtain(true)
	_restoring_road = false
	if OS.has_feature("web"):
		_publish_web_state()


## The survey can run either way. Look ahead in the direction of this trip.
func _ahead_stretch_offsets(max_ahead := 2) -> Array:
	if road == null or road.here == null:
		return []
	var here_idx := -1
	for i in road.list.size():
		if str(road.list[i].id) == road.here.id:
			here_idx = i
			break
	if here_idx < 0:
		return []
	var here_at := road.here.at
	var out := []
	for step in range(1, max_ahead + 1):
		var idx := here_idx + _road_way * _direction * step
		if idx < 0 or idx >= road.list.size():
			break
		var r: Dictionary = road.list[idx]
		var rat: Array = r.get("at", [0, 0])
		out.append({"id": str(r.id), "offset": Vector2(float(rat[0]) - float(here_at.x), float(rat[1]) - float(here_at.y))})
	return out


func _step_auto_service(dt: float, charge_done := false) -> void:
	if road == null or road.here == null or ride == null:
		return
	var pstate: String = ride.driver.parking_state()
	if pstate == "":
		var urgent: Array = journey.trip.urgent_needs()
		if urgent.is_empty():
			_auto_ahead_id = ""
			return
		var offsets := _ahead_stretch_offsets(1)
		var chosen_need := ""
		var cand := {}
		for need in urgent:
			var try_cand := journey.pick_service_stop(road.here.id, ride.car.position, -ride.car.basis.z, need, _refused_stops, offsets)
			if try_cand.is_empty():
				continue
			if str(try_cand.get("stretch", "")) == road.here.id and not journey.can_afford_service(try_cand, need):
				_refused_stops[str(try_cand.id)] = true
				hud.say("Not enough cash for %s (%s) · Driving on" % [str(try_cand.name), journey.money_text(journey.service_cost(try_cand, need))], 5.0)
				continue
			chosen_need = need
			cand = try_cand
			break
		if cand.is_empty():
			return
		# If the chosen service stop lies in an upcoming stretch (e.g. Nepenthe charger while still in Partington),
		# keep driving north across the join and pull in once that stretch becomes active.
		if str(cand.get("stretch", "")) != road.here.id:
			var cid := str(cand.get("id", ""))
			if _auto_ahead_id != cid:
				_auto_ahead_id = cid
				hud.say("Heading for %s ahead (%s)" % [str(cand.name), journey.service_reason_text(chosen_need)], 5.0)
			return
		_auto_ahead_id = ""
		var sx := float(cand.at[0])
		var sz := float(cand.at[1])
		var sy: float = road.height_at(sx, sz)
		var pt := Vector3(sx, sy if is_finite(sy) else ride.car.position.y, sz)
		# The closest lane can be a loop inside a campground. Only ask for
		# a bay with an exit on the assisted route through this stretch.
		var goal := _road_target()
		var res := ride.pull_in(pt, {"continue_to": goal, "search_radius": float(cand.get("radius", 28.0)),
			"on_route": ride.driver.route_to(goal)})
		if res.get("ok", false):
			_auto_stop = cand
			_auto_need = chosen_need
			_auto_wait = 0.0
			_auto_pending = true
			_auto_succeeded = false
			hud.say("Pulling in at %s (%s) · G to pass" % [str(cand.name), journey.service_reason_text(chosen_need)], 5.0)
		else:
			_refused_stops[str(cand.id)] = true
			hud.say("No clear shoulder at %s · Driving on" % str(cand.name), 4.5)
	elif pstate == "parked" and not _auto_stop.is_empty():
		# Ride emits pulled_in during its last moving step. Wait for the trip
		# to count those metres first, or it will unplug a brand new charge.
		if _auto_pending:
			_auto_pending = false
			_serve_parked_car()
			return
		if journey.trip.is_charging():
			return
		# Only a completed assisted charge can start a planned break.
		# G rejoins with the full battery and clears the pending rest.
		if charge_done and _auto_succeeded:
			_auto_rest_min = int(_auto_stop.get("rest_after_charge_min", 0))
			if _auto_rest_min > 0:
				_auto_wait = 8.0
				hud.say("Charged · %d min break in 8 seconds · G to leave now" % _auto_rest_min, _auto_wait)
				_save_now()
				return
		_auto_wait = maxf(0.0, _auto_wait - dt)
		if _auto_wait > 0.0: return
		if _auto_rest_min > 0:
			var rest := journey.rest_in_car(_auto_rest_min)
			_auto_rest_min = 0
			_sync_clock_light(true)
			hud.say(rest.message, 3.0)
			_save_now()
		ride.rejoin(_road_target())


func _serve_parked_car() -> void:
	if _auto_stop.is_empty():
		return
	# The lane projection might be within reach but its nearest *clear*
	# bay can be further down the road. Use the same reach as a manual stop.
	var point := Vector2(_auto_stop.at[0], _auto_stop.at[1])
	var pos := ride.car.position
	if point.distance_to(Vector2(pos.x, pos.z)) > float(_auto_stop.get("radius", 28.0)):
		_refused_stops[str(_auto_stop.id)] = true
		hud.say("No space near %s · Driving on" % str(_auto_stop.name), 4.5)
		return
	if pilot.visit(_auto_stop, _auto_need): return
	var res := journey.use_service(_auto_stop, _auto_need)
	_auto_succeeded = bool(res.get("ok", false)) and (journey.trip.is_charging() or bool(res.get("gained", false)))
	_sync_clock_light(true)
	if str(res.get("message", "")) != "":
		hud.say(str(res.message), 4.5)
	_auto_wait = 0.0 if journey.trip.is_charging() else 1.0
	_save_now()


func _clear_auto_service() -> void:
	_auto_stop = {}
	_auto_need = ""
	_auto_wait = 0.0
	_auto_rest_min = 0
	_auto_succeeded = false
	_auto_pending = false


func _on_rejoined() -> void:
	if not _auto_stop.is_empty() and _auto_succeeded:
		_refused_stops[str(_auto_stop.get("id", ""))] = true
	_clear_auto_service()
	var resumed := ride.driver.driving_itself()
	if road != null:
		_road_on = resumed
	hud.say("Back on the road" if resumed else "Take the wheel · G to resume", 3.5)


func _on_pull_in_aborted(reason: String) -> void:
	var name_txt := str(_auto_stop.get("name", "stop"))
	if not _auto_stop.is_empty():
		_refused_stops[str(_auto_stop.get("id", ""))] = true
	_clear_auto_service()
	# The player has taken the wheel, and nothing drives on by itself.
	if reason == "player": return
	hud.say("Passing %s · Driving on" % name_txt, 4.5)


func _tell_air() -> void:
	# The low sun can put the shadow of a distant bluff across the whole
	# lane. One map keeps that shadow continuous right up to the bonnet.
	# Use the detailed two-split map in town and under a higher sun.
	var low := 1.0 - smoothstep(.15, .42, rig.sun_direction.y) if road != null else 0.0
	var mode := DirectionalLight3D.SHADOW_ORTHOGONAL if low > .5 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if rig.sun.directional_shadow_mode != mode: rig.sun.directional_shadow_mode = mode
	rig.sun.directional_shadow_pancake_size = lerpf(20.0, 360.0, low)
	air.tell(_where(), clock.hour, camera.global_position.y if camera.is_inside_tree() else 0.0, journey.day, clock.declination)


## Latitude and longitude of the eye.
func _where() -> Vector2:
	var eye := camera.global_position if camera.is_inside_tree() else Vector3.ZERO
	if road is Through.Profile and road.here != null:
		# The moving origin carries an exact WGS84 sample in this section.
		var survey = road.here.profile
		var middle: int = survey.s.size() / 2
		return PacificLight.place({"latitude": survey.lat[middle], "longitude": survey.lon[middle]}, eye - road.here.position - survey.points[middle])
	if road != null and road.here != null:
		for row: Dictionary in road.list:
			if row.id == road.here.id: return PacificLight.place(row, eye - road.here.position)
	return PacificLight.place(town.plan, eye) if town else Vector2.INF


func _sync_clock_light(force := false) -> void:
	clock.hour = journey.hour
	if not force and absf(clock.hour - _lit_hour) < 0.02:
		return
	_lit_hour = clock.hour
	# A road crosses latitudes as the origin moves. Towns keep the fixed
	# clock of their baked lighting, including the first frame after a load.
	if road != null:
		var location := _where()
		if location.is_finite(): clock.latitude = location.x
	rig.sun_direction = clock.sun()
	if force: air.settle()
	_tell_air()
	rig.update_light()
	rig.update_sky()
	get_tree().call_group("coastal_lights", "light", 1.0 - rig.day)
	for sh: Shell in shells.values():
		for one in [sh.root, sh.outside]:
			if one != null and one.has_method("set_hour"):
				one.set_hour(clock.hour)
			if one != null and one.has_method("daylight"):
				one.daylight(rig.sky_light() + rig.sun_light() * 0.3)


static func _vec3(arr) -> Vector3:
	if arr is Array and arr.size() >= 3:
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.INF


# Place the car on the actual Highway 1 lane `dist_m` metres inside `road.here.own` before the next join (`road.onward`).
func _place_before_join(dist_m: float) -> void:
	if road == null or road.here == null or road.here.net == null or ride == null:
		return
	var net = road.here.net
	var goal := road.onward(_road_way)
	if not goal.is_finite():
		return
	var run := Parking.approach_before(net, road.here.own, goal, dist_m)
	if run.is_empty(): return
	ride.driver.release()
	ride.driver.drive.stop()
	ride.set_down(Transform3D(Basis.looking_at(run.way), run.at))
	if ride.seated:
		walker.body = ride.car.position
		yaw = 0.0
	_debug_route = run.route
	_debug_route_stretch = road.here.id
	_debug_route_idx = 0
	_debug_route_s = run.s
	_debug_waited_ground = false


# Test-harness constant-speed cruise along the highway lane graph (e.g. 55 mph or 110 mph) exercising full physics/streaming/crossing.
func _step_debug_cruise(dt: float) -> void:
	var net = road.here.net
	if net == null: return
	if _debug_route_stretch != road.here.id or _debug_route.is_empty():
		var goal := road.onward(_road_way)
		if not goal.is_finite():
			_debug_cruise = 0.0
			return
		var from_on: Dictionary = net.nearest(ride.car.position, -ride.car.basis.z, 80.0)
		if from_on.is_empty(): from_on = net.nearest(ride.car.position, Vector3.ZERO, 120.0)
		var to_on: Dictionary = net.nearest(goal, Vector3.ZERO, 120.0)
		if from_on.is_empty() or to_on.is_empty(): return
		_debug_route = net.route(int(from_on.lane), int(to_on.lane))
		if _debug_route.is_empty():
			_debug_route = PackedInt32Array([int(from_on.lane)])
		_debug_route_stretch = road.here.id
		_debug_route_idx = 0
		_debug_route_s = float(from_on.s)
	var adv := _debug_cruise * dt
	while adv > 0.0 and _debug_route_idx < _debug_route.size():
		var lid := _debug_route[_debug_route_idx]
		var llen: float = net.length(lid)
		if _debug_route_s + adv <= llen:
			_debug_route_s += adv
			adv = 0.0
		else:
			adv -= maxf(0.0, llen - _debug_route_s)
			if _debug_route_idx + 1 < _debug_route.size():
				_debug_route_idx += 1
				_debug_route_s = 0.0
			else:
				# Continue slightly past the last lane into the next stretch so road.cross() triggers cleanly.
				var end_pt: Vector3 = net.point(lid, llen)
				var end_way: Vector3 = net.way(lid, llen)
				var next_pt := ride.car.position + end_way * adv
				next_pt.y = road.height_at(next_pt.x, next_pt.z)
				ride.set_down(Transform3D(Basis.looking_at(end_way), next_pt))
				return
	var lid := _debug_route[_debug_route_idx]
	var pt: Vector3 = net.point(lid, _debug_route_s)
	var way: Vector3 = net.way(lid, _debug_route_s)
	ride.set_down(Transform3D(Basis.looking_at(way), pt))


# ------------------------------------------------------------ Next stop line

func _setup_line() -> void:
	journey.world_ask = _ask_line
	if not journey.line.noted.is_connected(_on_line_note):
		journey.line.noted.connect(_on_line_note)
	_line_last_yaw = yaw
	_line_last_pitch = pitch
	_line_last_pos = walker.body


func _on_line_note(text: String) -> void:
	hud.say(text, 4.5)


func _toggle_lights() -> void:
	if not ride or not ride.seated:
		return
	_lamps = 1 if _lamps != 1 else 2
	journey.line.did("lights")
	if _lamps == 1:
		journey.line.did("lights_on")
	hud.say("Headlights on" if _lamps == 1 else "Headlights off", 2.0)


func _photo_stop_ids() -> Array:
	# A flag from an earlier visit says where we have been. Only the
	# current position can tell us where this picture was taken.
	var out := []
	# near_stop checks the checkpoint's registered scene AND local frame.
	# A through stop can have a working location before its activities open.
	for stop: Dictionary in journey.line.stops:
		var cp := str(stop.get("checkpoint", stop.id))
		if _ask_line(PackedStringArray(["near_stop", cp])):
			out.append(str(stop.id))
	if road is Through.Profile and road.here:
		for site in road.here.get_children():
			if not site.has_method("photo_at"): continue
			var id := str(site.photo_at(walker.body - road.here.position))
			if not id.is_empty() and id not in out and not journey.line.stop_by_id(id).is_empty():
				out.append(id)
	for attr in _attractions():
		var aid := str(attr.photo_at(walker.body))
		if not aid.is_empty() and aid not in out and not journey.line.stop_by_id(aid).is_empty():
			out.append(aid)
	return out


func _step_line(dt: float) -> void:
	if journey.ending_waits_for_photo and not album.pending():
		journey.finish_stay()
		_save_now()
	if journey.card_open() or hud.curtain.busy:
		_line_last_yaw = yaw
		_line_last_pitch = pitch
		_line_last_pos = walker.body
		return
	_line_turned += absf(wrapf(yaw - _line_last_yaw, -PI, PI)) + absf(pitch - _line_last_pitch)
	if _line_last_pos.is_finite():
		var moved := Vector2(walker.body.x - _line_last_pos.x, walker.body.z - _line_last_pos.z).length()
		if moved < 8.0:
			if state() == "car":
				_line_drove += moved
			else:
				_line_walked += moved
	_line_last_yaw = yaw
	_line_last_pitch = pitch
	_line_last_pos = walker.body
	if not hands.chair.is_empty():
		_sat_secs += minf(dt, 0.1)
		if _sat_secs >= 2.0 and not journey.line.has_fact("rested." + str(journey.line.current_stop().get("id", ""))):
			journey.line.set_fact("rested", true)
			var cur_sid := str(journey.line.current_stop().get("id", ""))
			if cur_sid != "": journey.line.set_fact("rested." + cur_sid, true)
	else:
		_sat_secs = 0.0
	var pspot := _spot_world("pismo_surf")
	if pspot.is_finite() and Vector2(walker.body.x - pspot.x, walker.body.z - pspot.z).length() <= 14.0:
		_surf_secs += minf(dt, 0.1)
		if _surf_secs >= 1.5:
			journey.line.set_fact("sunset_watched", true)
	else:
		_surf_secs = 0.0
	_leave_behind()
	_come_to_tracked()
	journey.step_line(minf(dt, 0.1))


# Breakfast that was taken along is eaten on the road. Whoever has paid and drives off is not sent back to the table.
func _leave_behind() -> void:
	if state() != "car" or Engine.get_process_frames() % 30 != 0: return
	var stop := journey.line.current_stop()
	var venue := str(stop.get("venue", ""))
	if venue == "" or not journey.paid_venues.has(venue): return
	var at := venue_anchor(venue, "door")
	if at.is_finite() and walker.body.distance_to(at) > 400.0 and not journey.line.is_stop_done(str(stop.id)): journey.line.leave_open(str(stop.id))


# Whoever follows a later stop and gets there has left out what lies before it. From here on it is the next one, with all that there is to do.
func _come_to_tracked() -> void:
	if tracked == "" or Engine.get_process_frames() % 30 != 0 or _travelling: return
	var stop := journey.line.stop_by_id(tracked)
	if stop.is_empty() or journey.line.is_stop_done(tracked):
		tracked = ""
		return
	var pin: Dictionary = journey.pin_for_stop(stop)
	if pin.elsewhere or not pin.at.is_finite() or str(pin.stretch) != "" and (road == null or road.here == null or str(pin.stretch) != road.here.id): return
	if Vector2(walker.body.x - pin.at.x, walker.body.z - pin.at.z).length() > maxf(pin.radius, 45.0): return
	for one: Dictionary in journey.line.stops:
		if str(one.id) == tracked: break
		if not journey.line.is_stop_done(str(one.id)): journey.line.leave_open(str(one.id))
	tracked = ""
	wayside.reset()
	_trip_rows_at = -9999
	_save_now()


func _ask_line(words: PackedStringArray) -> bool:
	if words.is_empty():
		return false
	match words[0]:
		"looked": return _line_turned > 0.3
		"walked": return _line_walked > 1.5
		"drove": return _line_drove > 8.0
		"in_car": return state() == "car"
		"on_foot": return state() == "foot"
		"near_car": return ride != null and ride.near(walker.body)
		"lights_on": return _lamps == 1
		"autopilot": return ride != null and ride.driver.driving_itself()
		"door_open":
			return words.size() >= 2 and shells.has(words[1]) and shells[words[1]].door_open()
		"outside":
			if words.size() < 2 or not shells.has(words[1]):
				return false
			var vid := words[1]
			if ears != null and ears.acoustics.has_rooms():
				return ears.room(walker.body).get("owner", "") != vid
			var sp := venue_anchor(vid, "spawn")
			return shells[vid].door_open() and sp.is_finite() and walker.body.distance_to(sp) > 3.2
		"near":
			if words.size() < 4:
				return false
			var anchor := venue_anchor(words[1], words[2])
			return anchor.is_finite() and walker.body.distance_to(anchor) <= float(words[3])
		"near_spot":
			if words.size() < 2:
				return false
			var sp := _spot_world(words[1])
			var rad := float(words[2]) if words.size() >= 3 else 12.0
			return sp.is_finite() and Vector2(walker.body.x - sp.x, walker.body.z - sp.z).length() <= rad
		"at_sunset":
			return journey.hour >= 16.5 or journey.hour <= 6.5 or journey.line.has_fact("sunset_watched")
		"near_stop":
			if words.size() < 2:
				return false
			for cp in journey.checkpoints:
				if str(cp.id) != words[1]:
					continue
				if str(cp.get("scene", journey.active_scene)) != journey.active_scene:
					return false
				if cp.has("stretch") and str(cp.stretch) != "" and (road == null or road.here == null or road.here.id != str(cp.stretch)):
					return false
				var pt := _vec3(cp.get("at", []))
				if not pt.is_finite():
					for attr in _attractions():
						if attr.stop_id == words[1]:
							return Vector2(walker.body.x - attr.global_position.x, walker.body.z - attr.global_position.z).length() <= float(cp.get("radius", 65.0))
					return false
				return Vector2(walker.body.x - pt.x, walker.body.z - pt.z).length() <= float(cp.get("radius", 60.0))
			for attr in _attractions():
				if attr.stop_id == words[1]:
					return Vector2(walker.body.x - attr.global_position.x, walker.body.z - attr.global_position.z).length() <= 65.0
			return false
		"at_stretch":
			return words.size() >= 2 and road != null and road.here != null and road.here.id == words[1]
		"can":
			return words.size() >= 2 and words[1] in ["window", "arm", "sip", "eat", "sit"]
		"window_down": return state() == "car" and hands.answers("window_open")
		"arm_out": return state() == "car" and hands.answers("arm_out")
		"sat": return hands.answers("seated_at_table") and (words.size() < 2 or hands.chair.venue == words[1])
		"ate", "sipped":
			if words.size() < 2: return hands.answers(words[0])
			return journey.line.has_fact(words[0] + "." + words[1])
	return false

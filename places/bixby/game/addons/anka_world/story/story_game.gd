extends Node3D
## Shared host for a data-driven story game: loads manifest and JSON tables, wires
## line + step host + regard + schedule + clock, cast and staged conversations,
## journal, touch buttons, menus, settings, keys, subtitles and versioned saves.
##
## A game extends this node (or adds it as a child) and keeps only its own data,
## place, custom step kinds, custom player or extra screens/settings.

signal world_stepped(dt: float)

const Rig := preload("../lighting/light_rig.gd")
const Clock := preload("../lighting/clock.gd")
const Ground := preload("../walking/ground.gd")
const Walker := preload("../walking/walker.gd")
const People := preload("../people/people.gd")
const Person := preload("../people/controller.gd")
const View := preload("../camera/view.gd")
const Sight := preload("../camera/sight.gd")
const Cinema := preload("../staging/cinema.gd")
const Line := preload("../journey/line.gd")
const StepHost := preload("../journey/step_host.gd")
const Regard := preload("../regard/regard.gd")
const Schedule := preload("../regard/schedule.gd")
const Voices := preload("../audio/voices.gd")
const Bank := preload("../audio/bank.gd")
const Acoustics := preload("../audio/acoustics.gd")
const Loc := preload("../interface/loc.gd")
const Keys := preload("../interface/keys.gd")
const Settings := preload("../interface/settings.gd")
const SettingsScreen := preload("../interface/settings_screen.gd")
const Menu := preload("../interface/menu.gd")
const Choice := preload("../interface/choice.gd")
const StoryCard := preload("../interface/story_card.gd")
const Paper := preload("../interface/paper.gd")
const Journal := preload("../interface/journal.gd")
const Touch := preload("../interface/touch.gd")
const Presenting := preload("../interface/presenting.gd")
const Spots := preload("../interface/spots.gd")
const Marks := preload("../interface/marks.gd")
const LessonCard := preload("../interface/lesson_card.gd")
const Legend := preload("../interface/legend.gd")
const Keep := preload("../interface/keep.gd")
const Screen := preload("../interface/screen.gd")
const Panel_ := preload("../display/panel.gd")
const CastHost := preload("cast.gd")
const Screens := preload("screens.gd")
const Saves := preload("saves.gd")

const WALK := 1.45
const RUN := 3.1
const BUILTIN_MECHANICS := ["climb", "drive", "horse", "fight", "stealth"]

var data_dir := "res://data"
var saves := "user://story"
var save_version := Saves.FORMAT_VERSION
var auto_start := false
var defer_start := false
var window_size := Vector2i(1280, 720)
var walk_speed := WALK
var run_speed := RUN

var manifest := {}
var place := {}
var people_data := {}
var dialogues := {}
var choices := {}
var missions := {}
var regard_rules := {}
var schedule_data := {}

var rig := Rig.new()
var clock: Clock
var ground := Ground.new()
var mounted: Node3D         # place/mounted.gd, loaded only when place.json names a mounted "place"
var walker := Walker.new()
var view := View.new()
var sight: Sight
var camera := Camera3D.new()
var voices := Voices.new()
var acoustics: Acoustics

var cast_host := CastHost.new()
var ui := Screens.new()
var save_host := Saves.new()

var book: People
var player: Person
var cast_nodes := {}
var cinema: Cinema
var line: Line
var host: StepHost
var regard_state := {}
var regard
var schedule: Schedule

var loc: Loc
var keys: Keys
var settings: Settings
var keep: Keep
var _settings_keep: Keep
var spots: Spots
var marks: Marks
var hint: Legend
var lesson_card: LessonCard
var clock_label: Label
var notice_label: Label
var subtitle_box: Control
var menu: Menu
var choice: Choice
var card: StoryCard
var paper: Paper
var journal: Journal
var touch: Touch
var settings_page: SettingsScreen
var presenting: Presenting

var on_ask: Callable
var on_perform: Callable
var started := false
var moved := false
var finished := false

var _data_root := ""
var _sky := 0.0
var _active_choice := ""
var _met := {}
var _shown_notices := {}
var _custom_steps := {}
var _custom_book: People
var _mechanics := {}          # name -> adapter (loaded only when named in data or registered)
var _mechanic_order := []     # insertion order
var _active_mechanic = null   # single mechanic currently owning player movement, or null for walker
var _last_safe_pos := Vector3.INF
var buildings := {}           # id -> interior/rooms.gd node (loaded only when place.json declares "buildings")
var _building_order := []
var _initial_buildings := {}
var _place_sounds := []       # audio/place_sound.gd nodes for building "heard" tables (only when declared)


func _ready() -> void:
	spots = ui.spots
	load_data()
	build_place()
	_setup_cast_and_player()
	build_camera()
	build_audio()
	_setup_mechanics()
	_setup_story()
	before_ui()
	_setup_ui()
	if defer_start: return
	Panel_.fit(get_window(), window_size)
	if auto_start: start_new()
	else: menu.open("title")


func _exit_tree() -> void:
	release_player("leave")
	for mname in _mechanic_order:
		var m = _mechanics.get(mname)
		if m != null and m.has_method("dispose"): m.dispose()
	_mechanics.clear()
	_mechanic_order.clear()
	if mounted != null: mounted.teardown()
	if acoustics: acoustics.dispose()
	if host: host.dispose()
	cast_host.dispose()
	if line: line.pending.clear()
	ui.dispose()
	presenting = null
	line = null
	regard = null
	schedule = null
	settings = null


static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return got if got is Dictionary else {}


static func vec3(v: Variant, fallback := Vector3.ZERO) -> Vector3:
	if v is Vector3: return v
	if v is Array and v.size() >= 3: return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return fallback


func _data_path(rel: String) -> String:
	if rel.begins_with("res://") or rel.begins_with("/") or rel.begins_with("user://"): return rel
	return _data_root.path_join(rel)


func _file_from(key: String, fallback: String) -> String:
	var files: Variant = manifest.get("files", {})
	if files is Dictionary and files.has(key):
		var raw: Variant = files[key]
		if raw is String and raw != "": return _data_path(raw)
		if raw is Array and not raw.is_empty(): return _data_path(str(raw[0]))
	return _data_path(fallback)


## Loads manifest.json and all story JSON files. Override to supply data in memory or from another layout.
func load_data() -> void:
	manifest = read_json(data_dir.path_join("manifest.json"))
	var root_rel := str(manifest.get("root", "."))
	_data_root = data_dir if root_rel in ["", "."] else (root_rel if root_rel.begins_with("res://") else data_dir.path_join(root_rel))
	place = read_json(_file_from("place", "place.json"))
	people_data = read_json(_file_from("people", "people.json"))
	dialogues = _load_dialogues()
	choices = read_json(_file_from("choices", "choices.json"))
	missions = read_json(_file_from("stops", "missions.json"))
	regard_rules = read_json(_file_from("regard", "regard.json"))
	schedule_data = read_json(_file_from("schedules", "schedules.json"))


func _load_dialogues() -> Dictionary:
	var files: Variant = manifest.get("files", {})
	var spec: Variant = files.get("dialogues", "dialogues.json") if files is Dictionary else "dialogues.json"
	var paths: Array = spec if spec is Array else [str(spec)]
	var merged := {}
	for p in paths:
		var doc := read_json(_data_path(str(p)))
		var scenes: Variant = doc.get("scenes", doc)
		if scenes is Dictionary:
			for k in scenes: merged[k] = scenes[k]
	return merged


## Builds clock, sun/sky and simple ground boxes from place.json. When `place.json` names
## `"place": "ID"`, stands that mounted place package via `place/mounted.gd`. Override for a custom place.
func build_place() -> void:
	var mounted_id := str(place.get("place", ""))
	if not mounted_id.is_empty():
		# By its name put together here, so that a game without one need not carry it (tools/play/engine.py knows).
		mounted = (load(_addon_dir().path_join("place").path_join("mounted" + ".gd")) as GDScript).new()
		add_child(mounted)
		var opts := {"camera": camera, "quality": "auto", "immediate": true}
		var extra_opts: Variant = place.get("mounted", {})
		if extra_opts is Dictionary: opts.merge(extra_opts, true)
		var over_facts: Variant = place.get("facts", {})
		if over_facts is Dictionary and not over_facts.is_empty(): opts["facts"] = over_facts
		if mounted.stand(mounted_id, opts):
			if rig != null and rig.get_parent() == null: rig.free()
			rig = mounted.rig
			clock = mounted.clock
			ground = mounted.ground()
			sync_light(true)
			_setup_buildings()
			return
		mounted.queue_free()
		mounted = null
	var lat := float(_num_field(place.get("latitude", 0.0), 0.0))
	var decl := float(_num_field(place.get("declination", 0.0), 0.0))
	var start_hour := float(place.get("hour", 12.0))
	clock = Clock.new(lat, decl, start_hour)
	if rig == null: rig = Rig.new()
	add_child(rig)
	var aero := float(_num_field(place.get("aerosol_depth", 0.14), 0.14))
	rig.setup({"distance": 1.0, "even_sky": true, "atmosphere": {"aerosol_depth": aero}})
	rig.sun.shadow_enabled = true
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	add_child(world)
	ground.indoor = bool(place.get("indoor", false))
	ground.floors = place.get("floors", [])
	for f in ground.floors:
		if not f is Dictionary: continue
		var fbox := make_box(Vector3((float(f.min_x) + float(f.max_x)) * 0.5, float(f.y) - 0.1, (float(f.min_z) + float(f.max_z)) * 0.5),
			Vector3(float(f.max_x) - float(f.min_x), 0.2, float(f.max_z) - float(f.min_z)), Color(str(f.get("color", "#8b8579"))))
		if f.has("rotation"): fbox.rotation.y = float(f.rotation)
	var blocks: Dictionary = place.get("blocks", {})
	for id in blocks:
		var b: Dictionary = blocks[id]
		var entry := {"at": vec3(b.at), "size": vec3(b.size)}
		if b.has("low") and b.has("high"):
			entry["low"] = float(b.low)
			entry["high"] = float(b.high)
		if b.has("rotation"): entry["rotation"] = float(b.rotation)
		if b.has("kind"): entry["kind"] = str(b.kind)
		ground.blocks[id] = entry
		var bbox := make_box(entry.at, entry.size, Color(str(b.get("color", "#b8a890"))))
		if entry.has("rotation"): bbox.rotation.y = float(entry.rotation)
	sync_light(true)
	_setup_buildings()


func _addon_dir() -> String:
	return (save_host.get_script() as Script).resource_path.get_base_dir().get_base_dir()


## Mounts data-driven buildings declared in `place.json` `"buildings"` (loaded lazily: zero cost when omitted).
func _setup_buildings() -> void:
	var raw_list: Variant = place.get("buildings", [])
	if not raw_list is Array or raw_list.is_empty():
		return
	var rpath := _addon_dir().path_join("interior").path_join("rooms" + ".gd")
	var rscript: Variant = ResourceLoader.load(rpath)
	if not rscript is GDScript:
		push_error("StoryGame: could not load building loader at %s" % rpath)
		return
	if not place.has("places") or not place.places is Dictionary:
		place["places"] = {}
	for i in raw_list.size():
		var item: Variant = raw_list[i]
		if not item is Dictionary:
			continue
		var b: Node3D = rscript.new()
		var opts := {"base_dir": _data_root}
		if item.has("id"): opts["id"] = str(item.id)
		if item.has("at"): opts["at"] = item.at
		if item.has("yaw"): opts["yaw"] = float(item.yaw)
		if item.has("reach"): opts["reach"] = float(item.reach)
		var spec_arg: Variant = _data_path(str(item.path)) if item.has("path") else (_data_path(str(item.data)) if item.has("data") and item.data is String else item)
		add_child(b)
		if not b.open(spec_arg, opts):
			b.queue_free()
			continue
		b.attach_to(ground)
		var bid := str(b.venue_id)
		buildings[bid] = b
		_building_order.append(bid)
		_initial_buildings[bid] = b.snapshot()
		for aname in b.anchors:
			var pt: Vector3 = b.anchors[aname]
			var yaw: float = b.anchor_yaw(str(aname))
			var rec := {"at": [pt.x, pt.y, pt.z], "yaw": yaw}
			place.places["%s/%s" % [bid, str(aname)]] = rec
			if not place.places.has(str(aname)):
				place.places[str(aname)] = rec
		if rig != null: b.sync_light(rig.sun_direction.y, rig.sun.visible)


func _toggle_building_door(bid: String, did: String) -> void:
	if not buildings.has(bid):
		return
	var b = buildings[bid]
	if not is_instance_valid(b): return
	b.scene_running = cinema.playing()
	if not b.doors.has(did):
		return
	var want := not bool(b.doors[did].open)
	if not b.set_door_open(did, want, ground, false, player_position()):
		if bool(b.doors[did].get("locked", false)):
			notice(ui.say("hud.door_locked"))


func _sync_buildings(dt: float) -> void:
	if _building_order.is_empty():
		return
	var in_scene := cinema.playing()
	var blocked_ui := in_scene or line.blocked()
	var eye := camera.global_position if camera.is_inside_tree() else player_eyes()
	var actor := player_position()
	var day_val := rig.day if rig != null else 1.0
	if blocked_ui:
		spots.clear("building.door.")
	for bid in _building_order:
		var b = buildings[bid]
		if not is_instance_valid(b):
			continue
		b.scene_running = in_scene
		b.step(dt, eye, actor, day_val)
		if blocked_ui:
			continue
		for did in b.doors:
			var d: Dictionary = b.doors[did]
			if bool(d.get("auto", false)):
				continue
			var skey := "building.door.%s.%s" % [bid, str(did)]
			var lbl := str(d.get("label", ""))
			if lbl == "":
				lbl = "spot.close_door" if bool(d.open) else "spot.open_door"
			spots.offer(skey, d.world_at, float(d.get("radius", 2.0)), lbl, _toggle_building_door.bind(bid, str(did)), {}, {"action": "use"})


static func _num_field(raw: Variant, fallback: float) -> float:
	if raw is Dictionary: return float(raw.get("value", fallback))
	if raw is int or raw is float: return float(raw)
	return fallback


func make_box(at: Vector3, extent: Vector3, colour: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = extent
	node.mesh = mesh
	node.position = at
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.88
	node.material_override = mat
	add_child(node)
	return node


## Override to supply a custom People library, or call set_people_library() before _ready().
func build_people() -> People: return _custom_book


func set_people_library(lib: People) -> void: _custom_book = lib


func _setup_cast_and_player() -> void:
	cast_host.setup(self, people_data, ground_height_at, build_people(), _on_cinema_done)
	cast_host.speaker_met.connect(mark_met)
	book = cast_host.book
	cinema = cast_host.cinema
	cast_host.spawn_world_cast()
	cast_nodes = cast_host.cast_nodes
	build_player()


## Override the player_* methods to replace the walking player (e.g. a driver or rider).
func build_player() -> void:
	walker.setup(ground)
	var start_at := _start_position()
	walker.place(start_at)
	player = cast_host.make_person("player", self)
	if player != null:
		player.position = walker.body
		player.rotation.y = _start_yaw()


func reset_player(at: Vector3, yaw: float) -> void:
	release_player("reset")
	for mname in _mechanic_order:
		var m = _mechanics[mname]
		if m.has_method("let_go"): m.let_go("reset")
	walker.place(at)
	_last_safe_pos = walker.body
	if player != null:
		player.position = walker.body
		player.rotation.y = yaw
		player.visible = true
		player.reset()


func step_player(dt: float) -> void:
	view.turn_from_keys(keys, "look", "play", dt)
	var wish := keys.way("move", "play")
	if wish.length_squared() > 0.01: moved = true
	var before := walker.body
	walker.step(dt, wish, view.yaw, run_speed if keys.held("run", "play") else walk_speed)
	var delta_xz := walker.body - before
	if player != null:
		if delta_xz.length_squared() > 1e-6:
			player.rotation.y = lerp_angle(player.rotation.y, atan2(-delta_xz.x, -delta_xz.z), minf(1.0, dt * 12.0))
		player.position = walker.body
		player.step(dt)


func player_position() -> Vector3:
	return _active_mechanic.player_position() if _active_mechanic != null else walker.body


func player_eyes() -> Vector3:
	if _active_mechanic != null and _active_mechanic.has_method("player_eyes"):
		return _active_mechanic.player_eyes()
	return player.eyes() if player != null else player_position() + Vector3.UP * 1.5


func player_velocity() -> Vector3:
	return _active_mechanic.player_velocity() if _active_mechanic != null else walker.stride.velocity


func player_yaw() -> float:
	if _active_mechanic != null: return _active_mechanic.player_yaw()
	return player.rotation.y if player != null else view.yaw


func player_subject() -> Node3D:
	if _active_mechanic != null:
		var s: Node3D = _active_mechanic.player_subject()
		if is_instance_valid(s): return s
	return player


func player_seated() -> bool:
	return _active_mechanic.player_seated() if _active_mechanic != null else false


func snapshot_player() -> Dictionary:
	var at := player_position()
	return {"at": [at.x, at.y, at.z], "yaw": player_yaw()}


func restore_player(data: Dictionary) -> void:
	var at := vec3(data.get("at"), _start_position())
	var yaw := float(data.get("yaw", _start_yaw()))
	reset_player(at, yaw)


func ground_height_at(at: Vector3) -> float:
	if ground == null: return 0.0
	var y := ground.floor_height_at(at)
	return y if is_finite(y) else 0.0


func build_camera() -> void:
	camera.fov = 60.0
	camera.near = 0.05
	camera.far = maxf(camera.far, 2000.0) if mounted != null else 2000.0
	add_child(camera)
	camera.make_current()
	view.set_mode("walk")


func step_camera(dt: float) -> void:
	var pos := player_position()
	sight = Sight.about(ground, pos + Vector3.UP * 1.4, 5.0, sight, dt)
	var subj := player_subject()
	if subj != null:
		var picture := get_viewport().get_visible_rect().size
		var cam_state := {"subject": subj, "aspect": picture.x / maxf(1.0, picture.y), "velocity": player_velocity(), "clear": sight,
			"ground_y": ground_height_at(pos), "cinema": cinema if cinema.playing() else null}
		if _active_mechanic != null and _active_mechanic.has_method("camera_state"):
			var extra_cam: Dictionary = _active_mechanic.camera_state()
			if not extra_cam.is_empty(): cam_state.merge(extra_cam, true)
		view.step(dt, cam_state)
	if not cinema.playing(): view.apply(camera)
	var close_now := not cinema.playing() and view.close()
	if subj != null and is_instance_valid(subj) and "visible_only_as_shadow" in subj:
		subj.visible_only_as_shadow = close_now
	if player != null and is_instance_valid(player) and player != subj:
		player.visible_only_as_shadow = false


func build_audio() -> void:
	add_child(voices)
	var sound_base := str(place.get("sound_bank", "res://assets/sounds/story"))
	if FileAccess.file_exists(sound_base + ".json") and FileAccess.file_exists(sound_base + ".bin"):
		voices.bank = Bank.open(sound_base + ".json", sound_base + ".bin")
	var need_rooms := false
	for bid in _building_order:
		var b = buildings[bid]
		if is_instance_valid(b) and not b.rooms.is_empty():
			need_rooms = true
			break
	if bool(place.get("acoustics", false)) or need_rooms:
		acoustics = Acoustics.new()
		if bool(place.get("acoustics", false)):
			acoustics.ray = func(a: Vector3, b: Vector3) -> bool:
				return sight != null and sight.reach(a, (b - a).normalized(), a.distance_to(b)) < a.distance_to(b) - 0.05
		else:
			acoustics.probe_reverb = false
		acoustics.setup()
		voices.acoustics = acoustics
		for bid in _building_order:
			var b = buildings[bid]
			if is_instance_valid(b) and not b.rooms.is_empty():
				acoustics.add_building(b)
				b.tree_exiting.connect(acoustics.remove_rooms.bind(bid))
	if voices.bank != null:
		var ps_script: GDScript = null
		for bid in _building_order:
			var b = buildings[bid]
			if not is_instance_valid(b) or not b.data.has("heard"):
				continue
			if ps_script == null:
				ps_script = ResourceLoader.load(_addon_dir().path_join("audio").path_join("place_sound" + ".gd")) as GDScript
			if ps_script == null:
				break
			var ps: Node3D = ps_script.new()
			add_child(ps)
			ps.setup_venue(b.data, b.frame, b.anchors, voices.bank, voices)
			_place_sounds.append(ps)


## Reads the `mechanics` table from manifest.json / place.json and loads ONLY named adapters.
## Games naming no mechanics load zero files from `story/mechanics/`.
func _collect_mechanic_table() -> Dictionary:
	var out := {}
	for src in [manifest.get("mechanics"), place.get("mechanics")]:
		_merge_mechanics_spec(out, src)
	var files: Variant = manifest.get("files", {})
	if files is Dictionary and files.has("mechanics"):
		var paths: Array = files.mechanics if files.mechanics is Array else [files.mechanics]
		for name in paths:
			var path := _data_path(str(name))
			if not FileAccess.file_exists(path): continue
			var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			_merge_mechanics_spec(out, doc.get("mechanics", doc) if doc is Dictionary else doc)
	return out


static func _merge_mechanics_spec(into: Dictionary, spec: Variant) -> void:
	if spec is Array:
		for item in spec:
			if item is String and item != "" and not into.has(item):
				into[item] = {}
	elif spec is Dictionary:
		for k in spec:
			var name := str(k)
			var val: Variant = spec[k]
			if val is bool:
				if val:
					if not into.has(name): into[name] = {}
				else:
					into.erase(name)
			elif val is Dictionary:
				var prev: Dictionary = into.get(name, {})
				into[name] = prev.merged(val, true)


func _setup_mechanics() -> void:
	var table := _collect_mechanic_table()
	if not table.is_empty():
		var story_dir: String = (save_host.get_script() as Script).resource_path.get_base_dir()
		for mname in table:
			if _mechanics.has(mname): continue
			if not BUILTIN_MECHANICS.has(mname):
				push_error("StoryGame: unknown mechanic '%s'" % mname)
				continue
			var mpath := story_dir.path_join("mechanics").path_join(mname + ".gd")
			var script: Variant = ResourceLoader.load(mpath)
			if not script is GDScript:
				push_error("StoryGame: could not load mechanic '%s' at %s" % [mname, mpath])
				continue
			var adapter = script.new()
			adapter.id = mname
			_mechanics[mname] = adapter
			_mechanic_order.append(mname)
	build_mechanics()
	for mname in _mechanic_order:
		var adapter = _mechanics[mname]
		var cfg: Dictionary = table.get(mname, {}) if table.get(mname) is Dictionary else {}
		adapter.setup(self, cfg, place)


## Override to register custom game mechanics via `register_mechanic(name, adapter)`.
func build_mechanics() -> void: pass


## Registers a custom mechanic adapter (following `story/mechanics/mechanic.gd`).
func register_mechanic(mname: String, adapter) -> void:
	if mname == "" or adapter == null: return
	adapter.id = mname
	if not _mechanics.has(mname): _mechanic_order.append(mname)
	_mechanics[mname] = adapter


func mechanic(mname: String):
	return _mechanics.get(mname, null)


func active_mechanic():
	return _active_mechanic


## Single ownership handover: claims player movement for `mech`, smoothly releasing any prior owner.
func claim_player(mech) -> bool:
	if mech == null or cinema.playing(): return false
	if _active_mechanic == mech: return true
	if _active_mechanic != null:
		release_player("handover")
		if _active_mechanic != null: return false
	_active_mechanic = mech
	var mode_name: String = str(mech.camera_mode()) if mech.has_method("camera_mode") else "walk"
	if view.has_mode(mode_name): view.set_mode(mode_name)
	return true


## Single ownership handover back to walking: zero gap frames, no camera jump, guaranteed footing.
func release_player(reason := "leave", snap_pos := Vector3.INF, snap_yaw := NAN) -> void:
	if _active_mechanic == null: return
	var prev = _active_mechanic
	var pos: Vector3 = snap_pos if snap_pos.is_finite() else prev.player_position()
	var yaw: float = snap_yaw if is_finite(snap_yaw) else prev.player_yaw()
	_active_mechanic = null
	if prev.has_method("let_go"): prev.let_go(reason)
	if not pos.is_finite() or pos.y < -40.0:
		pos = _last_safe_pos if _last_safe_pos.is_finite() else _start_position()
	walker.place(pos)
	_last_safe_pos = walker.body
	if player != null and is_instance_valid(player):
		player.position = walker.body
		player.rotation.y = yaw
		player.visible = true
	if view.has_mode("walk"): view.set_mode("walk")


func _setup_story() -> void:
	line = Line.new(missions)
	line.clock = clock.total_hours
	regard = Regard.circle(regard_rules, regard_state)
	regard.bind_line(line)
	schedule = Schedule.new(schedule_data)
	schedule.bind_line(line)
	line.ask = func(w: PackedStringArray) -> bool:
		if w.size() == 1 and w[0] == "moved": return moved
		if w.size() == 1 and w[0] == "closed": return not line.is_open()
		if regard.ask(w) or schedule.ask(w): return true
		for mname in _mechanic_order:
			if _mechanics[mname].ask(w): return true
		if on_ask.is_valid() and bool(on_ask.call(w)): return true
		return ask_extra(w)
	line.perform = func(w: PackedStringArray) -> void:
		if regard.perform(w):
			if w.size() >= 2: mark_met(str(w[1]))
			return
		if schedule.perform(w): return
		for mname in _mechanic_order:
			if _mechanics[mname].perform(w): return
		if on_perform.is_valid() and bool(on_perform.call(w)): return
		perform_extra(w)
	host = StepHost.new(line, {
		"spots": ui.spots,
		"position": player_position,
		"resolve_point": place_point,
	})
	host.register("kind:talk", _run_spot)
	host.register("kind:use", _run_spot)
	host.register("kind:choice", _run_choice)
	for mname in _mechanic_order:
		var msteps: Dictionary = _mechanics[mname].steps()
		for skey in msteps: host.register(str(skey), msteps[skey])
	for key in _custom_steps: host.register(key, _custom_steps[key])
	register_steps()
	sync_cast(0.0)


func register_step(key: String, handler: Callable) -> void:
	_custom_steps[key] = handler
	if host != null: host.register(key, handler)


## Extension hooks for games.
func register_steps() -> void: pass
func ask_extra(_words: PackedStringArray) -> bool: return false
func perform_extra(_words: PackedStringArray) -> bool: return false
func before_ui() -> void: pass
func extra_keys() -> Array: return []
func extra_settings() -> Array: return []
func extra_menu_pages() -> Dictionary: return {}
func customize_menu(_pages: Dictionary) -> void: pass
func on_menu_action(_page: String, _id: String) -> bool: return false
func on_action(_action: String) -> bool: return false
func action_available(action: String) -> bool:
	if action == "wait":
		return started and not line.blocked() and not line.current_stop().is_empty() and not line.is_open() and line.opens_in() > 0.0
	for mname in _mechanic_order:
		if not _mechanics[mname].action_available(action): return false
	return true
func action_calls() -> Array:
	var out := []
	for mname in _mechanic_order:
		for c in _mechanics[mname].action_calls():
			if not out.has(c): out.append(c)
	return out
func action_shows() -> Dictionary:
	var out := {}
	for mname in _mechanic_order:
		out.merge(_mechanics[mname].action_shows(), true)
	return out
func can_save() -> bool:
	if not started or cinema.playing(): return false
	for mname in _mechanic_order:
		if not _mechanics[mname].can_save(): return false
	return true
func save_extra() -> Dictionary: return {}
func restore_extra(_data: Dictionary) -> void: pass
func upgrade_save(_from_version: int, data: Dictionary) -> Dictionary: return data
func register_save_steps() -> void: pass
func register_save_step(to_version: int, fn: Callable) -> void: save_host.register_step(to_version, fn)
func step_extra(_dt: float) -> void: pass


func _setup_ui() -> void:
	register_save_steps()
	save_host.setup(saves, save_version, upgrade_save)
	keep = save_host.keep
	_settings_keep = Keep.new(saves, save_host.version)
	var all_extra_keys: Array = []
	var shared_states := {}
	var mech_words := {}
	if not _building_order.is_empty():
		var first_b = buildings[_building_order[0]]
		if is_instance_valid(first_b) and first_b.get_script().has_method("words"):
			mech_words.merge(first_b.get_script().words(), true)
	for mname in _mechanic_order:
		var m = _mechanics[mname]
		all_extra_keys.append_array(m.keys())
		var ss: Dictionary = m.shared_key_states()
		for kid in ss:
			if not shared_states.has(kid): shared_states[kid] = []
			for st in ss[kid]:
				if not shared_states[kid].has(st): shared_states[kid].append(st)
		mech_words.merge(m.words(), true)
	all_extra_keys.append_array(extra_keys())
	ui.build(self, {
		"manifest": manifest,
		"data_root": _data_root,
		"keep": keep,
		"settings_keep": _settings_keep,
		"line": line,
		"extra_keys": all_extra_keys,
		"shared_key_states": shared_states,
		"extra_words": mech_words,
		"extra_settings": extra_settings(),
		"extra_menu_pages": extra_menu_pages(),
		"customize_menu": customize_menu,
		"map": map_config(),
		"journal_people": _journal_people,
		"card_prepare": _prepare_card_data,
		"can_save": can_save,
		"is_started": func() -> bool: return started,
		"sync_layers": _sync_layers,
		"present_ways": {
			"scene": _present_scene,
			"paper": ui.paper.present,
			"card": _present_card,
			"reward": func(_e: Dictionary, d: Callable) -> void: d.call(),
		},
	})
	loc = ui.loc
	keys = ui.keys
	settings = ui.settings
	spots = ui.spots
	marks = ui.marks
	hint = ui.hint
	lesson_card = ui.lesson_card
	clock_label = ui.clock_label
	notice_label = ui.notice_label
	subtitle_box = ui.subtitle_box
	menu = ui.menu
	choice = ui.choice
	card = ui.card
	paper = ui.paper
	journal = ui.journal
	touch = ui.touch
	settings_page = ui.settings_page
	presenting = ui.presenting

	settings.changed.connect(_on_setting_changed)
	loc.changed.connect(_on_language_changed)
	lesson_card.dismissed.connect(func() -> void: line.set_lessons_enabled(false))
	choice.chosen.connect(_on_choice_picked)
	card.dismissed.connect(_on_card_dismissed)
	menu.picked.connect(_on_menu_picked)
	touch.looked.connect(_on_touch_look)
	_apply_camera_settings()


func _on_touch_look(by: Vector2) -> void:
	view.turn_touch(by)


func place_point(id: Variant) -> Vector3:
	if id is Vector3: return id
	var places: Dictionary = place.get("places", {})
	var row: Dictionary = places.get(str(id), {})
	if row.has("at"): return vec3(row.at, Vector3.INF)
	if mounted != null:
		var mrow: Dictionary = mounted.place_at(str(id))
		if mrow.has("at"): return vec3(mrow.at, Vector3.INF)
	return Vector3.INF


func place_frame(id: String) -> Transform3D:
	var pt := place_point(id)
	if not pt.is_finite(): pt = player_position()
	return Transform3D(Basis.IDENTITY, pt)


## Builds journal.map when place.json declares a "map" block. Override for a real town/terrain map.
func map_config() -> Dictionary:
	var spec: Variant = place.get("map")
	if not spec is Dictionary or spec.is_empty(): return {}
	var ground_spec: Variant = spec.get("ground")
	if not ground_spec is Dictionary:
		var green: Array = []
		for f in place.get("floors", []):
			if not f is Dictionary: continue
			green.append(PackedVector2Array([
				Vector2(float(f.min_x), float(f.min_z)), Vector2(float(f.max_x), float(f.min_z)),
				Vector2(float(f.max_x), float(f.max_z)), Vector2(float(f.min_x), float(f.max_z)),
			]))
		var blocks_poly: Array = []
		var blocks_map: Dictionary = place.get("blocks", {})
		for bid in blocks_map:
			var b: Dictionary = blocks_map[bid]
			var at := vec3(b.at)
			var half := vec3(b.size) * 0.5
			blocks_poly.append(PackedVector2Array([
				Vector2(at.x - half.x, at.z - half.z), Vector2(at.x + half.x, at.z - half.z),
				Vector2(at.x + half.x, at.z + half.z), Vector2(at.x - half.x, at.z + half.z),
			]))
		ground_spec = {"green": green, "blocks": blocks_poly}
	var raw_pins: Array = spec.get("pins", [])
	var pins_fn := func() -> Array:
		var out := []
		for raw in raw_pins:
			if not raw is Dictionary: continue
			var pin: Dictionary = raw.duplicate(true)
			if pin.has("place") and not pin.has("at"):
				var pt := place_point(str(pin.place))
				if not pt.is_finite(): continue
				pin["at"] = Vector2(pt.x, pt.z)
			elif pin.get("at") is Array and pin.at.size() >= 2:
				pin["at"] = Vector2(float(pin.at[0]), float(pin.at[1]))
			if pin.has("colour") and pin.colour is String: pin["colour"] = Color(pin.colour)
			out.append(pin)
		return out
	var out := {
		"ground": ground_spec,
		"at": func() -> Dictionary:
			var p := player_position()
			return {"at": Vector2(p.x, p.z), "yaw": player_yaw()},
		"pins": pins_fn,
	}
	for k in ["credit", "zoom", "day"]:
		if spec.has(k): out[k] = spec[k]
	return out


func mark_met(who: String) -> void:
	if who != "" and who != "player": _met[who] = true


func _journal_people() -> Array:
	var out := []
	var cast_map: Dictionary = people_data.get("cast", {})
	for cid in cast_map:
		var key := str(cid)
		var info: Dictionary = cast_map[cid]
		if not info.has("when") and not bool(info.get("known_at_start", false)) and not _met.has(key):
			continue
		var entry := {"id": key, "name": info.get("name", key)}
		if info.has("note"): entry["note"] = info.note
		if info.has("when"): entry["when"] = info.when
		if info.has("knows"): entry["knows"] = info.knows
		if regard_rules.has(key):
			var prefix := str(info.get("standing_prefix", "standing."))
			entry["stands"] = prefix + str(regard.person(key).step_id())
		out.append(entry)
	return out


func start_new() -> void:
	_clear_overlays()
	clock.day = 0
	clock.hour = float(place.get("hour", 12.0))
	_restore_buildings({})
	reset_player(_start_position(), _start_yaw())
	for mname in _mechanic_order:
		_mechanics[mname].restore({})
	moved = false
	finished = false
	_met.clear()
	_shown_notices.clear()
	regard_state.clear()
	regard = Regard.circle(regard_rules, regard_state)
	regard.bind_line(line)
	schedule.restore({})
	line.reset()
	journal.restore({})
	started = true
	menu.shut()
	sync_light(true)
	sync_cast(0.0)
	step_world(0.016)
	presenting.go_on()


func _clear_overlays() -> void:
	if presenting: presenting.cancel()
	if host: host.clear()
	spots.clear()
	_active_choice = ""
	cast_host.abort_scene()
	ui.clear_screens()


func _state() -> String:
	if cinema.playing(): return "scene"
	if _active_mechanic != null and _active_mechanic.has_method("input_state"):
		return str(_active_mechanic.input_state())
	return "play"


func _open_hour_text() -> String:
	var w := line.open_window()
	return "%02d:00" % int(round(w.from)) if w.has_window else ""


func wait_to_open() -> bool:
	if not started or line.blocked() or line.is_open(): return false
	var wait_h := line.opens_in()
	if wait_h <= 0.0: return false
	clock.advance_hours(wait_h + 0.02)
	sync_light(true)
	sync_cast(0.0)
	regard.advance()
	line.tick(0.0)
	return true


func _run_spot(run: int) -> void:
	var step := host.current_step()
	var mark: Dictionary = step.get("mark", {})
	var target: Variant = cast_nodes[mark.who] if mark.has("who") and cast_nodes.has(mark.who) else place_point(mark.get("place", ""))
	var radius := float(step.get("radius", 2.5))
	var more := {"car": str(step.get("car", "also"))}
	while host.is_live(run):
		if not await host.press(run, str(step.id), target, radius, str(step.get("label", "key.use")), {}, more): return
		if not line.is_open():
			notice(ui.say("hud.closed", {"hour": _open_hour_text()}))
			continue
		if mark.has("who"): mark_met(str(mark.who))
		var fact_id := str(step.get("fact", ""))
		if fact_id != "": line.set_fact(fact_id)
		line.tick(0.0)
		save_slot("auto")
		return


func _run_choice(run: int) -> void:
	var step := host.current_step()
	var cid := str(step.get("choice", ""))
	if cid == "" or not choices.has(cid): return
	var mark: Dictionary = step.get("mark", {})
	var more := {"car": str(step.get("car", "also"))}
	while host.is_live(run):
		_active_choice = cid
		if not choice.ask(choices[cid]): return
		while host.is_live(run) and _active_choice == cid:
			if not await host.later(run): return
		# Somebody who went away without an answer finds the question again where it was asked.
		if not host.is_live(run) or not await host.later(run): return
		var target: Variant = cast_nodes[mark.who] if mark.has("who") and cast_nodes.has(mark.who) else place_point(mark.place) if mark.has("place") else player_position()
		if not await host.press(run, str(step.id), target, float(step.get("radius", 2.5)), str(step.get("label", "key.use")), {}, more): return


func _on_choice_picked(id: String, by: String) -> void:
	var cid := _active_choice
	_active_choice = ""
	if cid == "" or not choices.has(cid): return
	if id == "":
		var out: Variant = choices[cid].get("way_out")
		line.apply(choices[cid].get("late", []) if by == "time" else out.get("then", []) if out is Dictionary else [])
		line.tick(0.0)
		return
	for opt in choices[cid].options:
		if str(opt.id) == id:
			line.apply(opt.get("then", []))
			line.tick(0.0)
			save_slot("auto")
			return


func _present_scene(entry: Dictionary, done: Callable) -> void:
	release_player("scene")
	for mname in _mechanic_order:
		if _mechanics[mname].has_method("let_go"): _mechanics[mname].let_go("scene")
	var rows: Variant = dialogues.get(str(entry.get("id", "")), [])
	if not rows is Array or rows.is_empty():
		done.call()
		return
	var step := line.current_step()
	var fallback_place := str(step.get("mark", {}).get("place", ""))
	if fallback_place == "" and rows[0] is Dictionary and schedule != null:
		fallback_place = str(schedule.where(str(rows[0].get("who", ""))).get("place", ""))
	var hide_map := {}
	var subj := player_subject()
	if subj != null: hide_map["player"] = subj
	for cid in cast_nodes: hide_map[cid] = cast_nodes[cid]
	cast_host.play_dialogue(rows, fallback_place, place_frame, func(tok: Variant) -> String: return ui.say(tok), sight, hide_map, done)


func _on_cinema_done(_skipped: bool) -> void:
	ui.clear_subtitle()
	camera.make_current()


func _prepare_card_data(raw: Dictionary) -> Dictionary:
	var data := raw.duplicate(true)
	if data.has("rows"):
		data.rows = ui.eval_card_rows(data.rows, line, regard)
	# The cards that follow it have rows of the same kind.
	if data.get("then") is Dictionary: data.then = _prepare_card_data(data.then)
	elif data.get("then") is Array: data.then = data.then.map(_prepare_card_data)
	return data


func _present_card(entry: Dictionary, done: Callable) -> void:
	var data := _prepare_card_data(entry.get("data", {}))
	data.id = str(entry.get("id", ""))
	if bool(data.get("short", false)):
		card.show_card(data)
		done.call()
	else:
		if bool(card.showing().get("short", false)): card.dismiss()
		card.present({"id": data.id, "data": data}, done)


func _on_card_dismissed(shown: Dictionary) -> void:
	if bool(shown.get("ends", false)) or (line != null and _all_playable_stops_done()):
		finished = true


func _all_playable_stops_done() -> bool:
	var any_playable := false
	for s in line.stops:
		if not bool(s.get("playable", true)): continue
		any_playable = true
		if not line.is_stop_done(str(s.id)): return false
	return any_playable


func _on_menu_picked(page: String, id: String) -> void:
	if on_menu_action(page, id): return
	match page:
		"title":
			if id == "new": start_new()
			elif id == "continue": load_slot("auto")
			elif id == "quit": get_tree().quit()
		"pause":
			if id == "to_title":
				_clear_overlays()
				started = false
				menu.open("title")
			elif id == "quit":
				if can_save(): save_slot("auto")
				get_tree().quit()
		"save":
			if save_slot(id): menu.back()
		"load": load_slot(id)


func _on_setting_changed(_id: String, _value: Variant) -> void:
	_settings_keep.write("settings", settings.snapshot())
	_apply_camera_settings()
	ui.clear_subtitle()


func _on_language_changed(_lang: String) -> void:
	if cinema.playing(): cinema.refresh()
	ui.clear_subtitle()


func _apply_camera_settings() -> void:
	view.apply_settings({"sensitivity": float(settings.of("sensitivity")), "invert_y": bool(settings.of("invert")), "shake": float(settings.of("shake"))})


func _sync_layers() -> void:
	ui.sync_layers(started, cinema.playing())


func notice(msg: String) -> void: ui.notice(msg)


func _unhandled_input(event: InputEvent) -> void:
	keys.notice(event)
	if Screen.any_open(): return
	if not cinema.playing():
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: view.handle_input(event)
		elif event is InputEventMouseButton and event.pressed and DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var action := keys.pressed(event, _state())
	match action:
		"pause": menu.open("pause")
		"use": spots.use(player_position(), player_seated())
		"wait": wait_to_open()
		"journal": journal.open()
		"tips": line.set_lessons_enabled(not line.lessons_enabled)
		"hurry": cinema.hurry()
		"skip":
			if cinema.asks(): cinema.skip()
			else: cinema.request_skip()
		_:
			if action != "":
				var handled := false
				if _active_mechanic != null:
					handled = _active_mechanic.on_action(action)
				if not handled:
					for mname in _mechanic_order:
						var m = _mechanics[mname]
						if m == _active_mechanic: continue
						if m.on_action(action):
							handled = true
							break
				if not handled: on_action(action)


func _process(dt: float) -> void:
	if not Screen.any_open(): step_world(dt)


func step_world(dt: float) -> void:
	if not started:
		if mounted != null: mounted.step(0.0, camera.global_position)
		sync_light(false)
		step_camera(dt)
		return
	if mounted != null:
		mounted.step(dt, camera.global_position)
	else:
		clock.step(dt)
		_sky += dt
		if rig.is_inside_tree():
			rig.time += dt
			rig.toward = -camera.global_basis.z
			sync_light(_sky > 0.25)
		if _sky > 0.25: _sky = 0.0
	if cinema.playing():
		if _active_mechanic != null: release_player("scene")
		cast_host.step_cinema(dt)
	else:
		if not cast_host._cinema_actors.is_empty(): cast_host.step_cinema(0.0)
		if _active_mechanic != null:
			var owner = _active_mechanic
			owner.step(dt)
			if _active_mechanic == owner and not owner.has_player():
				release_player("leave", owner.player_position(), owner.player_yaw())
			for mname in _mechanic_order:
				var m = _mechanics[mname]
				if m != owner: m.step(dt)
		else:
			step_player(dt)
			if walker.body.is_finite() and walker.body.y > -35.0:
				_last_safe_pos = walker.body
			for mname in _mechanic_order:
				_mechanics[mname].step(dt)
		var live_pos := player_position()
		if not live_pos.is_finite() or live_pos.y < -40.0:
			reset_player(_last_safe_pos if _last_safe_pos.is_finite() else _start_position(), _start_yaw())
	sync_cast(dt)
	step_camera(dt)
	voices.listener = camera.global_position
	if acoustics: acoustics.sync(dt, camera.global_position)
	for ps in _place_sounds:
		if is_instance_valid(ps): ps.sync(dt, camera.global_position)
	regard.advance()
	line.tick(dt)
	host.tick(dt)
	_check_notices()
	_sync_wait_spot()
	_sync_buildings(dt)
	for mname in _mechanic_order:
		_mechanics[mname].sync_spots()
	step_extra(dt)
	world_stepped.emit(dt)
	_sync_hud(dt)


func sync_light(sky: bool) -> void:
	if mounted != null:
		mounted.light(sky)
		if rig == null: return
	else:
		if not rig.is_inside_tree() or clock == null: return
		rig.sun_direction = clock.sun()
		rig.update_light()
		if sky: rig.update_sky()
	for bid in _building_order:
		var b = buildings[bid]
		if is_instance_valid(b):
			b.sync_light(rig.sun_direction.y, rig.sun.visible)


func sync_cast(dt: float) -> void:
	cast_host.sync_cast(dt, schedule, place.get("places", {}), player_eyes())


func _check_notices() -> void:
	var rows: Variant = missions.get("notices", [])
	if not rows is Array: return
	for i in rows.size():
		var row: Variant = rows[i]
		if not row is Dictionary: continue
		var nid := str(row.get("id", row.get("fact", "notice_%d" % i)))
		if _shown_notices.has(nid): continue
		var fired := false
		if row.has("fact"): fired = line.has_fact(str(row.fact))
		elif row.has("when"):
			var conds: Array = row.when if row.when is Array else [row.when]
			fired = line.holds(conds)
		if fired:
			_shown_notices[nid] = true
			notice(ui.say(row.get("text", "")))


func _wait_spec() -> Dictionary:
	var w: Variant = place.get("wait")
	return w if w is Dictionary and w.has("place") else {}


func _sync_wait_spot() -> void:
	var w := _wait_spec()
	if w.is_empty(): return
	var need_wait := started and not line.blocked() and not line.current_stop().is_empty() and not line.is_open()
	if need_wait:
		spots.offer("story.wait", place_point(str(w.place)), float(w.get("radius", 2.5)),
			str(w.get("label", "key.wait")), wait_to_open, {"hour": _open_hour_text()}, {"action": "use", "car": "also"})
	else:
		spots.drop("story.wait")


func _resolve_mark_target(mk: Dictionary) -> Vector3:
	if mk.has("who") and cast_nodes.has(mk.who):
		return cast_nodes[mk.who].global_position + Vector3.UP * 1.85
	if mk.has("place"):
		var pt := place_point(mk.get("place", ""))
		return pt + Vector3.UP * 1.5 if pt.is_finite() else Vector3.INF
	if mk.has("at"):
		return vec3(mk.at, Vector3.INF) + Vector3.UP * 1.5
	return Vector3.INF


func _step_goal_mark(step: Dictionary) -> Dictionary:
	for mname in _mechanic_order:
		var mm: Dictionary = _mechanics[mname].goal_mark(step)
		if not mm.is_empty():
			return {} if bool(mm.get("hide", false)) else mm
	var raw_way: Variant = step.get("way", step.get("via"))
	var ways: Array = raw_way if raw_way is Array else ([raw_way] if raw_way is Dictionary else [])
	for wp in ways:
		if not wp is Dictionary: continue
		if wp.has("when"):
			var wc: Array = wp.when if wp.when is Array else [wp.when]
			if not line.holds(wc): continue
		if wp.has("until"):
			var uc: Array = wp.until if wp.until is Array else [wp.until]
			if line.holds(uc): continue
		var wt := _resolve_mark_target(wp)
		if not wt.is_finite(): continue
		if not wp.has("when") and not wp.has("until"):
			var r := float(wp.get("radius", 2.0))
			if (Vector2(player_position().x - wt.x, player_position().z - wt.z)).length() <= r: continue
		var wact := str(wp.get("action", step.get("action", "use")))
		return {
			"at": wt,
			"key": "" if wact in ["", "none"] else keys.cap(wact),
			"label": ui.say(wp.get("label", step.get("label", step.get("text", "")))),
			"near": 1.0 if player_position().distance_to(wt) < 12.0 else 0.5,
		}
	if step.has("mark") and step.mark is Dictionary:
		var mk: Dictionary = step.mark
		var at := _resolve_mark_target(mk)
		if at.is_finite():
			var act := str(mk.get("action", step.get("action", "use")))
			return {
				"at": at,
				"key": "" if act in ["", "none"] else keys.cap(act),
				"label": ui.say(mk.get("label", step.get("label", step.get("text", "")))),
				"near": 1.0 if player_position().distance_to(at) < 12.0 else 0.5,
			}
	return {}


func _sync_hud(dt: float) -> void:
	var goal_marks := []
	var step := line.current_step()
	var can_wait := action_available("wait")
	if not cinema.playing() and not line.blocked() and not step.is_empty():
		var w := _wait_spec()
		if not line.is_open() and not w.is_empty():
			var wt := place_point(str(w.place))
			if wt.is_finite():
				goal_marks.append({"at": wt + Vector3.UP * 1.4, "key": keys.cap("use"),
					"label": ui.say(w.get("label", "key.wait"), {"hour": _open_hour_text()}), "near": 1.0})
		else:
			var gm := _step_goal_mark(step)
			if not gm.is_empty(): goal_marks.append(gm)
	ui.sync_hud(dt, {
		"started": started,
		"in_scene": cinema.playing(),
		"clock_text": clock.words() if clock != null else "",
		"camera": camera,
		"player_pos": player_position(),
		"seated": player_seated(),
		"speaker": cinema.speaker,
		"words": cinema.words,
		"lower_bar": cinema.lower_bar(),
		"asks_skip": cinema.asks(),
		"lesson": line.current_lesson(),
		"can_wait": can_wait,
		"hide_empty_use": _active_mechanic != null,
		"touch_state": _state(),
		"action_available": action_available,
		"calls": action_calls(),
		"shows": action_shows(),
		"hint_items": _active_hint_items(),
		"goal_marks": goal_marks,
	})


func _active_hint_items() -> Array:
	if _active_mechanic == null: return []
	var st := _state()
	var shows: Dictionary = action_shows()
	var out := []
	for row in _active_mechanic.keys():
		if not row is Dictionary: continue
		var rid := str(row.get("id", ""))
		if rid == "": continue
		var states: Array = row.get("in", [])
		if not states.is_empty() and not states.has(st): continue
		if not action_available(rid): continue
		var lbl_key := str(shows.get(rid, {}).get("short", row.get("short", row.get("says", rid))))
		out.append([keys.cap(rid), ui.say(lbl_key), 0.9])
		if out.size() >= 4: break
	return out


func _start_position() -> Vector3:
	if place.get("start") is Dictionary and place.start.has("at"):
		return vec3(place.start.at, Vector3.ZERO)
	if mounted != null:
		return mounted.start_pose().at
	return Vector3.ZERO


func _start_yaw() -> float:
	if place.get("start") is Dictionary and place.start.has("yaw"):
		return float(place.start.yaw)
	if mounted != null:
		return float(mounted.start_pose().yaw)
	return 0.0


func snapshot() -> Dictionary:
	var cur := line.current_stop()
	var fallback_stop := str(manifest.get("end_title", manifest.get("title", "game.title")))
	var mech_snap := {}
	for mname in _mechanic_order:
		var ms: Dictionary = _mechanics[mname].snapshot()
		if not ms.is_empty(): mech_snap[mname] = ms
	var snap := {
		"version": save_version,
		"line": line.snapshot(),
		"regard": regard_state.duplicate(true),
		"schedule": schedule.snapshot(),
		"journal": journal.snapshot(),
		"clock": {"day": clock.day, "hour": clock.hour},
		"clock_text": clock.words(),
		"stop_name": str(cur.get("name", fallback_stop)),
		"player": snapshot_player(),
		"moved": moved,
		"finished": finished,
		"met": _met.keys(),
		"notices": _shown_notices.keys(),
		"mechanics": mech_snap,
		"extra": save_extra(),
	}
	if not _building_order.is_empty():
		var bsnap := {}
		for bid in _building_order:
			var b = buildings[bid]
			if is_instance_valid(b):
				bsnap[bid] = b.snapshot()
		snap["buildings"] = bsnap
	return snap


func _restore_buildings(saved: Variant) -> void:
	for bid in _building_order:
		var b = buildings[bid]
		if not is_instance_valid(b): continue
		var state: Variant = saved.get(bid) if saved is Dictionary else null
		b.restore(state if state is Dictionary else _initial_buildings[bid], ground)


func restore(data: Dictionary) -> void:
	if data.is_empty(): return
	_clear_overlays()
	var hpd := float(manifest.get("hours_per_day", 24.0))
	var default_hour := float(place.get("hour", 12.0))
	var def_player := {"at": [_start_position().x, _start_position().y, _start_position().z], "yaw": _start_yaw()}
	var clean := Saves.sanitize(data, hpd, default_hour, def_player)
	clock.day = int(clean.clock.day)
	clock.hour = float(clean.clock.hour)
	_restore_buildings(data.get("buildings"))
	restore_player(clean.player)
	moved = bool(clean.moved)
	finished = bool(clean.finished)
	_met.clear()
	for m in clean.met: _met[str(m)] = true
	_shown_notices.clear()
	for n in clean.notices: _shown_notices[str(n)] = true
	regard_state.clear()
	regard_state.merge(clean.regard.duplicate(true), true)
	regard = Regard.circle(regard_rules, regard_state)
	regard.bind_line(line)
	schedule.restore(clean.schedule)
	line.restore(clean.line)
	journal.restore(clean.journal)
	if bool(data.get("_legacy_journal", false)): journal.see_all()
	var mech_data: Dictionary = clean.get("mechanics", {})
	for mname in _mechanic_order:
		var md: Variant = mech_data.get(mname, {})
		_mechanics[mname].restore(md if md is Dictionary else {})
	restore_extra(clean.extra)
	started = true
	sync_light(true)
	sync_cast(0.0)
	presenting.go_on(true)
	step_world(0.016)


func save_slot(slot: String) -> bool:
	var ok := save_host.write_slot(slot, can_save(), snapshot)
	if ok:
		notice(ui.say("hud.saved"))
	else:
		var msg := ui.say(save_host.last_trouble) if save_host.last_trouble == "hud.cant_save" else loc.saving(save_host.last_trouble)
		notice(msg)
	return ok


func load_slot(slot: String) -> bool:
	var default_hour := float(place.get("hour", 12.0))
	var def_player := {"at": [_start_position().x, _start_position().y, _start_position().z], "yaw": _start_yaw()}
	var like := Saves.template(default_hour, def_player, str(manifest.get("title", "game.title")))
	var data := save_host.read_slot(slot, like)
	if data.is_empty(): return false
	var line_data: Variant = data.get("line")
	var player_data: Variant = data.get("player")
	var raw_at: Variant = player_data.get("at") if player_data is Dictionary else null
	if not (line_data is Dictionary) or line_data.is_empty() or not Saves.valid_vec3(raw_at):
		keep.refuse(slot, Keep.SHUT)
		notice(loc.saving(keep.trouble))
		return false
	restore(data)
	notice(ui.say("hud.loaded"))
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and can_save() and keep != null:
		save_slot("auto")

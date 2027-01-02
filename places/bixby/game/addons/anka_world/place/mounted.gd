extends Node3D
## Stand a mounted place package (`res://places/<id>/`, pinned by `tools/play/place.py`)
## from its own data in one call, without any place names, coordinates or tuning in the engine.
##
##   var world := Mounted.new()
##   add_child(world)
##   world.stand("my_place", {"camera": camera, "rig": rig})
##   world.step(dt, eye)
##
## Each part that has data in the package stands automatically; absent parts stand nothing.
## A game may switch off (`{"parts": {"lamps": false}}`), configure (`{"parts": {"finish": {...}}}`),
## or replace (`{"parts": {"landmarks": my_node}}`) any part, and layer its own JSON facts over
## the package's `data/place.json` (`"facts"` / `"overlay"`) or other data files (`"overlays"`).
## Two `Mounted` instances can stand side by side under different positions, sharing one rig/camera.

const Place := preload("../place.gd")
const Threads := preload("../threads.gd")
const Surroundings := preload("../surroundings.gd")
const Rig := preload("../lighting/light_rig.gd")
const Clock := preload("../lighting/clock.gd")
const Wet := preload("../weather/wet.gd")
const Ground := preload("../walking/ground.gd")
const Town := preload("../streets/town.gd")
const Finish := preload("../finish/finish.gd")
const Paving := preload("../paving/paving.gd")
const Lagoon := preload("../lagoon/lagoon.gd")
const Mirror := preload("../environment/mirror.gd")
const Skyline := preload("../environment/skyline.gd")
const Canyon := preload("../environment/canyon.gd")
const SandRelief := preload("../shore/sand_relief.gd")
const BeachShader := preload("../shore/beach.gdshader")
const Lawn := preload("../planting/lawn.gd")
const Tufts := preload("../planting/tufts.gd")
const Pits := preload("../roadside/pits.gd")
const StreetFurniture := preload("../streets/furniture.gd")
const Fences := preload("../streets/fences.gd")
const Landmarks := preload("../architecture/landmarks.gd")
const Boards := preload("../fronts/boards.gd")
const FarCountry := preload("../landscape/far_country.gd")
const Corridor := preload("corridor.gd")
const Road := preload("../onward/road.gd")
const Scanned := preload("../environment/scanned.gd")

const KNOWN_PARTS := [
	"rig", "town", "finish", "ground", "plants",
	"water", "shore", "mirror", "skyline", "canyon", "lawn", "pits",
	"furniture", "lamps", "signs", "shopfronts", "fences",
	"landmarks", "porches", "far_country",
	"road", "corridor", "coast",
]

## Mounted package id (empty until stand() succeeds).
var id := ""
## Parsed `place.package.json` manifest.
var manifest := {}
## Merged `data/place.json` facts (package + game overlay).
var facts := {}
## Effective options passed to stand().
var options := {}
## Quality tier: "full", "middle" or "cheap".
var quality := "full"

## Primary exposed nodes/objects handed out to games.
var rig: Rig
var clock: Clock
var wet: Wet
var camera: Camera3D
var town: Town
var finish: Finish
var fallback_ground: Ground
var lakes: Lagoon
var mirror: Mirror
var skyline: Skyline
var canyon: Canyon
var relief: SandRelief
var beach: ShaderMaterial
var tufts: Tufts
var pits: Pits
var furniture: StreetFurniture
var fences: Fences
var landmarks: Landmarks
var far_country: FarCountry
var corridor: Corridor
var road: Road

var _owns_rig := false
var _owns_world_env := false
var _owns_wet := false
var _world_env: WorldEnvironment
var _saved_cam_far := 0.0
var _parts := {}          # part_name -> Node or RefCounted (or custom replacement)
var _disabled := {}       # part_name -> true
var _part_opts := {}      # part_name -> Dictionary
var _replacements := {}   # part_name -> Node or Callable
var _assets := "res://assets"
var _finish_assets := "res://assets/finish"
var _layout := {}
var _surfaces := {}
var _ground_dir := ""
var _finish_dir := ""
var _town_dir := ""
var _relief_connected := false
var _lawn_img := Image.new()
var _lawn_bounds := Rect2()
var _sward_tex: ImageTexture
var _views: Array = []
var _named_places := {}
var _rain := 0.0
var _sky_accum := 0.0
var _stood := false
var _stages_total := 1
var _stages_done := 0
var _stage_label := "idle"
var _pending_eye := Vector3.INF
var _last_eye := Vector3.INF
var _last_hour := -1.0


func _exit_tree() -> void:
	teardown()


## Stand the mounted place `place_id`. Returns false with a clear `push_error()` if the package
## is missing, malformed, or options are invalid. Safe to call again after `teardown()`.
func stand(place_id: String, opts: Dictionary = {}) -> bool:
	teardown()
	if not Place.has(place_id):
		push_error("mounted.gd: place '%s' is not mounted under res://places/%s/ (missing place.package.json)" % [place_id, place_id])
		return false
	var pkg := Place.manifest(place_id)
	if pkg.is_empty() or int(pkg.get("format", 0)) != 1:
		push_error("mounted.gd: invalid place.package.json in '%s' (expected format 1)" % place_id)
		return false
	if str(pkg.get("id", "")) != place_id:
		push_error("mounted.gd: manifest id '%s' does not match folder '%s'" % [str(pkg.get("id", "")), place_id])
		return false
	if not _parse_options(opts):
		return false

	id = place_id
	manifest = pkg
	options = opts.duplicate(false)
	_stage_label = "facts"
	_stages_done = 0
	_stages_total = 4

	var base_place: Variant = _load_place_json("data/place.json")
	if base_place == null:
		# A minimal package may omit data/place.json only if it supplies a town or road directly;
		# malformed JSON in an existing data/place.json is refused loudly.
		if Place.exists(id, "data/place.json"):
			push_error("mounted.gd: malformed data/place.json in '%s'" % id)
			teardown()
			return false
		base_place = {}
	if not base_place is Dictionary:
		push_error("mounted.gd: data/place.json in '%s' must be a JSON object" % id)
		teardown()
		return false

	facts = base_place.duplicate(true)
	var overlay_opt = opts.get("overlay", "")
	if overlay_opt is String and not overlay_opt.is_empty():
		var ov = Place.read_json(overlay_opt)
		if ov == null:
			push_error("mounted.gd: unreadable overlay '%s' for '%s'" % [overlay_opt, id])
			teardown()
			return false
		facts = Place.merge(facts, ov)
	elif overlay_opt is Dictionary:
		facts = Place.merge(facts, overlay_opt)
	if opts.has("facts"):
		if not opts.facts is Dictionary:
			push_error("mounted.gd: options.facts must be a Dictionary")
			teardown()
			return false
		facts = Place.merge(facts, opts.facts)

	_layout = facts.get("layout", {}) if facts.get("layout") is Dictionary else {}
	if opts.has("offset") and opts.offset is Vector3:
		position = opts.offset

	var shared: Variant = pkg.get("shared")
	if shared == null: shared = []
	if not shared is Array or not shared.all(func(at): return at is String and at.begins_with("assets/")):
		push_error("mounted.gd: invalid shared folders in '%s'" % id)
		teardown()
		return false
	var lacks: Array = shared.filter(
			func(at: String) -> bool: return not DirAccess.dir_exists_absolute(_assets.path_join(at.trim_prefix("assets/"))))
	if not lacks.is_empty():
		push_error("mounted.gd: '%s' draws with folders of Atum World that this game lacks: python3 engine.py add ENGINE %s" % [id, " ".join(lacks)])
		teardown()
		return false
	_setup_env(opts)
	_stages_done = 1

	_stage_label = "finish"
	_stages_total = 10
	var surf_raw: Variant = _load_place_json("data/surfaces.json", "surfaces")
	_surfaces = surf_raw if surf_raw is Dictionary else {}
	_ground_dir = _resolve_dir("ground", ["built/ground", "data/ground"])
	if not _setup_finish_and_town():
		teardown()
		return false
	_stages_done = 2

	_stage_label = "water"
	_setup_water_and_ground()
	_stages_done = 3

	_stage_label = "canyon_lawn"
	_setup_canyon_lawn_pits()
	_stages_done = 4

	_stage_label = "furniture"
	_setup_furniture_and_fences()
	_stages_done = 5

	_stage_label = "landmarks"
	_setup_landmarks()
	_stages_done = 6

	_stage_label = "far_country"
	_setup_far_country()
	_stages_done = 7

	_stage_label = "corridor"
	_setup_corridor()
	_stages_done = 8

	_stage_label = "places"
	_load_places_catalog()
	_stages_done = 9

	_stage_label = "fill"
	var start := start_pose()
	var initial_eye: Vector3 = opts.get("at", start.at) if opts.get("at") is Vector3 else start.at
	_pending_eye = initial_eye
	if opts.get("immediate", false):
		fill(initial_eye)
	else:
		if town:
			town.ahead(to_local(initial_eye))
		_stages_done = _stages_total
		_stage_label = "ready"
	_stood = true
	light(true)
	return true


func _parse_options(opts: Dictionary) -> bool:
	_disabled.clear()
	_part_opts.clear()
	_replacements.clear()
	var q: Variant = opts.get("quality", "full")
	if q == "auto":
		var args := OS.get_cmdline_user_args()
		quality = "cheap" if args.has("--cheap") else "middle" if args.has("--middle") else "full"
	elif q in ["full", "middle", "cheap"]:
		quality = str(q)
	else:
		push_error("mounted.gd: unknown quality '%s' (expected full, middle, cheap or auto)" % str(q))
		return false
	_assets = str(opts.get("assets", "res://assets")).trim_suffix("/")
	_finish_assets = str(opts.get("finish_assets", _assets.path_join("finish"))).trim_suffix("/")
	var parts_cfg = opts.get("parts", {})
	if not parts_cfg is Dictionary:
		push_error("mounted.gd: options.parts must be a Dictionary")
		return false
	for k in parts_cfg:
		var pname := str(k)
		if pname not in KNOWN_PARTS:
			push_error("mounted.gd: unknown part '%s' in options.parts" % pname)
			return false
		var val = parts_cfg[k]
		if val is bool:
			if not val: _disabled[pname] = true
		elif val is Dictionary:
			_part_opts[pname] = val.duplicate(true)
		elif val is Node or val is Callable:
			_replacements[pname] = val
		else:
			push_error("mounted.gd: options.parts['%s'] must be bool, Dictionary, Node or Callable" % pname)
			return false
	return true


func _part_enabled(pname: String) -> bool:
	return not _disabled.has(pname)


func _load_place_json(rel: String, overlay_key := "") -> Variant:
	var over = null
	var overlays = options.get("overlays", {})
	if not overlay_key.is_empty() and overlays is Dictionary and overlays.has(overlay_key):
		var spec = overlays[overlay_key]
		if spec is String and not spec.is_empty():
			over = Place.read_json(spec)
		elif spec is Dictionary:
			over = spec
	var base = Place.read_json(Place.path(id, rel)) if Place.exists(id, rel) else null
	if base == null: return over.duplicate(true) if (over is Dictionary or over is Array) else over
	if over == null: return base
	return Place.merge(base, over)


func _resolve_dir(key: String, candidates: Array) -> String:
	if _layout.has(key):
		var p := Place.ref(id, str(_layout[key]))
		if not p.is_empty() and (DirAccess.dir_exists_absolute(p) or FileAccess.file_exists(p)):
			return p
	for rel in candidates:
		var p := Place.path(id, str(rel))
		if DirAccess.dir_exists_absolute(p) or FileAccess.file_exists(p):
			return p
	return ""


func _setup_env(opts: Dictionary) -> void:
	if opts.get("camera") is Camera3D:
		camera = opts.camera
	if opts.get("wet") is Wet:
		wet = opts.wet
		_owns_wet = false
	else:
		wet = Wet.new()
		_owns_wet = true

	var lat := float(_num_field(facts.get("latitude", 0.0), 0.0))
	var decl := float(_num_field(facts.get("declination", 0.0), 0.0))
	var start_hour := float(opts.get("hour", facts.get("hour", 12.0)))
	clock = Clock.new(lat, decl, start_hour)

	if opts.get("rig") is Rig:
		rig = opts.rig
		_owns_rig = false
	elif _part_enabled("rig") and opts.get("rig", true) != false:
		rig = Rig.new()
		_owns_rig = true
		add_child(rig)
		var profile := _rig_profile()
		rig.setup(profile)
		rig.sun.shadow_enabled = true
		if opts.get("world_environment", true):
			_world_env = WorldEnvironment.new()
			_world_env.environment = rig.environment
			add_child(_world_env)
			_owns_world_env = true
		_parts["rig"] = rig


func _rig_profile() -> Dictionary:
	var profile := {"distance": 1.0, "even_sky": true, "atmosphere": {}}
	var air = facts.get("air", {})
	if air is Dictionary and not air.is_empty():
		var atmo := {"scattering": 2}
		if air.has("depth"): atmo["aerosol_depth"] = float(_num_field(air.depth, 0.2))
		if air.has("angstrom"): atmo["aerosol_angstrom"] = float(_num_field(air.angstrom, 1.3))
		if air.has("albedo"): atmo["aerosol_albedo"] = float(_num_field(air.albedo, 0.93))
		if air.has("asymmetry"): atmo["mie_anisotropy"] = float(_num_field(air.asymmetry, 0.65))
		if air.has("height"): atmo["mie_height"] = float(_num_field(air.height, 1.0))
		if air.has("land"):
			var lv = _vec3_field(air.land, Vector3(0.21, 0.19, 0.16))
			atmo["ground"] = lv
			profile["land"] = lv
		profile["atmosphere"] = atmo
		if air.has("glow"):
			var gv := _vec3_field(air.glow, Vector3(0.002, 0.002, 0.003))
			profile["night_glow"] = Color(gv.x, gv.y, gv.z)
	elif facts.has("aerosol_depth"):
		profile["atmosphere"] = {"aerosol_depth": float(_num_field(facts.aerosol_depth, 0.14))}
	var look_data = _load_place_json("data/look.json", "look")
	if look_data is Dictionary and not look_data.is_empty():
		if look_data.has("by_sun") and look_data.by_sun is Array:
			profile["grade"] = look_data.by_sun
		if look_data.has("air") and look_data.air is Dictionary:
			profile["air_fog"] = look_data.air
		if look_data.has("rig") and look_data.rig is Dictionary:
			var rc: Dictionary = look_data.rig
			if rc.has("adaptation"): profile["adaptation"] = float(rc.adaptation)
			if rc.has("moon"): profile["moon_energy"] = float(rc.moon)
			if rc.has("moon_tone") and rc.moon_tone is Array and rc.moon_tone.size() >= 3:
				profile["moon_color"] = Color(float(rc.moon_tone[0]), float(rc.moon_tone[1]), float(rc.moon_tone[2]))
	return profile


func _setup_finish_and_town() -> bool:
	_town_dir = _resolve_dir("town", ["built/town", "data/town"])
	_finish_dir = _resolve_dir("finish", ["built/finish", "data/finish"])
	var has_town := not _town_dir.is_empty() and FileAccess.file_exists(_town_dir.path_join("town.json"))
	var has_finish := not _finish_dir.is_empty() and FileAccess.file_exists(_finish_dir.path_join("finish.json"))

	if _replacements.has("finish"):
		_mount_replacement("finish")
	elif has_finish and _part_enabled("finish"):
		finish = Finish.new()
		add_child(finish)
		finish.cheap = quality == "cheap"
		finish.middle = quality == "middle"
		finish.rich = bool(_part_opts.get("finish", {}).get("rich", true))
		finish.litter_last = bool(_part_opts.get("finish", {}).get("litter_last", true))
		finish.place_root = Place.root(id)
		if quality == "full": finish.depth = "both"
		if camera != null: finish.fronts.watched = camera
		var beside := _resolve_dir("beside", ["built/beside.bin", "data/beside.bin"])
		if not beside.is_empty(): finish.beside_path = beside
		var lawns_f := _resolve_dir("lawns", ["built/lawns.bin", "data/lawns.bin"])
		if not lawns_f.is_empty(): finish.lawns_path = lawns_f
		var sward_f := _resolve_dir("sward", ["built/sward.bin", "data/sward.bin"])
		if not sward_f.is_empty():
			finish.sward_path = sward_f
			var sw := Image.new()
			if sw.load_webp_from_buffer(FileAccess.get_file_as_bytes(sward_f)) == OK:
				_sward_tex = Paving.pack_sward_sheet(sw)
		if not finish.open(_finish_dir, _finish_assets):
			finish.queue_free()
			finish = null
		else:
			var finish_over: Variant = _load_place_json("data/finish.json", "finish")
			if finish_over is Dictionary and finish_over.has("over") and finish_over.over is Dictionary:
				var apply_signs := not bool(options.get("invented_signs", false)) and _part_enabled("signs")
				finish.apply_over(finish_over.over, apply_signs)
				if options.has("signs") and options.signs is Array:
					finish.how.walls.signs = options.signs.duplicate(true)
			if not _part_enabled("plants"):
				finish.book.plants_at = {}
			if _part_enabled("shopfronts"):
				var sf_raw: Variant = _load_place_json("data/shopfronts.json", "shopfronts")
				if sf_raw is Dictionary and not sf_raw.is_empty():
					finish.shopfronts_cfg = sf_raw
					var sf_bin := _resolve_dir("shopfronts_bin", ["built/shopfronts.bin", "data/shopfronts.bin"])
					if not sf_bin.is_empty(): finish.shopfronts_bin = sf_bin
			_parts["finish"] = finish

	if _replacements.has("road"):
		_mount_replacement("road")
	elif not has_town and _part_enabled("road") and Place.exists(id, "data/road.json"):
		if _setup_road():
			return true
	if _replacements.has("town"):
		_mount_replacement("town")
	elif has_town and _part_enabled("town"):
		town = Town.new()
		add_child(town)
		var has_lagoon := _part_enabled("water") and _surfaces.has("water") and not _shores_path().is_empty()
		if has_lagoon and not town.without.has("water"):
			town.without.append("water")
		if finish != null:
			finish.dress(town)
			var finish_over: Variant = _load_place_json("data/finish.json", "finish")
			if finish_over is Dictionary and finish_over.has("shows") and finish_over.shows is Dictionary:
				finish.apply_show(finish_over.shows, str(options.get("show", "")))
		else:
			town.materials = _plain_town_materials()
		_setup_beach_sand_before_open()
		if not town.open(_town_dir):
			push_error("mounted.gd: failed to open town in '%s'" % _town_dir)
			return false
		if finish != null:
			finish.furnish(town.footing)
			if rig != null and _owns_rig:
				finish.sky(rig, _assets.path_join("skies/decks"))
				if not facts.has("air"):
					rig.profile.land = finish.land()
		_parts["town"] = town
	else:
		# Fallback flat ground for places without a town (or with town switched off).
		fallback_ground = Ground.new()
		fallback_ground.floors = facts.get("floors", []).duplicate(true)
		var blocks: Dictionary = facts.get("blocks", {})
		for bname in blocks:
			var b: Dictionary = blocks[bname]
			fallback_ground.blocks[bname] = {"at": _vec3(b.at), "size": _vec3(b.size)}
		_parts["ground"] = fallback_ground

	# Apply any non-stand-in explicit floors/blocks from place.json on top of ground().
	var g := ground()
	if g != null and g != fallback_ground:
		for f in facts.get("floors", []):
			if f is Dictionary and str(f.get("from", "")) != "stand-in":
				g.floors.append(f)
		var blocks: Dictionary = facts.get("blocks", {})
		for bname in blocks:
			var b: Dictionary = blocks[bname]
			if b is Dictionary and str(b.get("from", "")) != "stand-in":
				g.blocks[bname] = {"at": _vec3(b.at), "size": _vec3(b.size)}
	return true


func _shores_path() -> String:
	return _resolve_dir("shores", ["built/ground/shores.glb.bin", "data/ground/shores.glb.bin", "data/shores.glb.bin"])


func _scans_dir() -> String:
	var p := _resolve_dir("scans", ["built/scans", "assets/scans"])
	if not p.is_empty(): return p
	var fallback := _assets.path_join("scans")
	return fallback if DirAccess.dir_exists_absolute(fallback) else ""


func _sand_pack_dir() -> String:
	var p := _resolve_dir("sand_pack", ["assets/sand/beach"])
	if not p.is_empty(): return p
	var shared := _assets.path_join("sand/beach")
	return shared if DirAccess.dir_exists_absolute(shared) else ""


func _setup_beach_sand_before_open() -> void:
	if not _part_enabled("shore") or town == null or finish == null: return
	if not (_surfaces.get("rows") is Dictionary and _surfaces.rows.has("sand")): return
	var sand_dir := _sand_pack_dir()
	if sand_dir.is_empty(): return
	relief = SandRelief.new()
	add_child(relief)
	relief.setup(SandRelief.scanned(sand_dir, PackedVector2Array([Vector2.ZERO, Vector2.RIGHT]), 1024 if quality == "cheap" else 2048))
	if relief.settling() and not _relief_connected:
		RenderingServer.frame_post_draw.connect(_settle_relief)
		_relief_connected = true
	beach = ShaderMaterial.new()
	beach.shader = BeachShader
	beach.set_shader_parameter("sand_low", Paving.linear(_surfaces.rows.sand.low))
	beach.set_shader_parameter("sand_high", Paving.linear(_surfaces.rows.sand.high))
	var grass_row: Dictionary = finish.how.ground.rows.get("grass", {})
	if grass_row.has("low"): beach.set_shader_parameter("grass_low", Paving.linear(grass_row.low))
	if grass_row.has("high"): beach.set_shader_parameter("grass_high", Paving.linear(grass_row.high))
	if not _ground_dir.is_empty() and FileAccess.file_exists(_ground_dir.path_join("lawn.bin")) and FileAccess.file_exists(_ground_dir.path_join("plants.json")):
		var pjson: Variant = JSON.parse_string(FileAccess.get_file_as_string(_ground_dir.path_join("plants.json")))
		if pjson is Dictionary and pjson.get("town") is Dictionary and pjson.town.has("near"):
			var at: Array = pjson.town.near
			_lawn_bounds = Rect2(float(at[0]), float(at[1]), float(at[2]), float(at[3]))
			if _lawn_img.load_webp_from_buffer(FileAccess.get_file_as_bytes(_ground_dir.path_join("lawn.bin"))) == OK:
				beach.set_shader_parameter("lawn", ImageTexture.create_from_image(_lawn_img))
				_lawn_img.convert(Image.FORMAT_R8)
				beach.set_shader_parameter("lawn_town", Vector4(float(at[0]), float(at[1]), float(at[2]), float(at[3])))
	relief.bind(beach)
	finish.still.bind(beach)
	if quality != "cheap" and _sward_tex != null:
		beach.set_shader_parameter("anka_sward", _sward_tex)
		beach.set_shader_parameter("anka_sward_strength", 1.0)
	if town.together.has("marks"):
		town.together.marks.erase("sand")
	town.materials["sand"] = beach
	_parts["shore"] = relief


func _settle_relief() -> void:
	if relief == null or not is_instance_valid(relief):
		if _relief_connected and RenderingServer.frame_post_draw.is_connected(_settle_relief):
			RenderingServer.frame_post_draw.disconnect(_settle_relief)
		_relief_connected = false
		return
	relief.update()
	if not relief.settling():
		if _relief_connected and RenderingServer.frame_post_draw.is_connected(_settle_relief):
			RenderingServer.frame_post_draw.disconnect(_settle_relief)
		_relief_connected = false


func _setup_water_and_ground() -> void:
	if _replacements.has("water"):
		_mount_replacement("water")
	elif _part_enabled("water") and _surfaces.get("water") is Dictionary and not _surfaces.water.is_empty():
		var shores := _shores_path()
		var scans := _scans_dir()
		if not shores.is_empty() and not scans.is_empty():
			lakes = Lagoon.new()
			lakes.reflections = true
			lakes.detailed_shore = _part_enabled("shore")
			add_child(lakes)
			if not lakes.open(shores, _surfaces.water, scans):
				lakes.queue_free()
				lakes = null
			else:
				_parts["water"] = lakes
				if rig != null: lakes.bind_rig(rig)
				if _part_enabled("skyline") and not _town_dir.is_empty() and FileAccess.file_exists(_town_dir.path_join("buildings.json")):
					skyline = Skyline.new()
					skyline.open(_town_dir.path_join("buildings.json"))
					lakes.bind_skyline(skyline)
					_parts["skyline"] = skyline
				if relief != null and _surfaces.get("rows") is Dictionary and _surfaces.rows.has("sand"):
					var sl: Array = _surfaces.rows.sand.low
					var sh: Array = _surfaces.rows.sand.high
					lakes.bind_sand(relief, Color(float(sl[0]), float(sl[1]), float(sl[2])), Color(float(sh[0]), float(sh[1]), float(sh[2])))
				if quality == "full" and _part_enabled("mirror") and camera != null and rig != null:
					lakes.set_water_layer(Mirror.SELF)
					if rig.moon != null:
						rig.moon.shadow_enabled = true
						rig.moon.layers = Surroundings.SMALL
					mirror = Mirror.new()
					add_child(mirror)
					mirror.setup(camera, rig.environment, lakes.water_places())
					if skyline != null:
						mirror.sight = func(eye: Vector3, way: Vector2, far: float) -> float: return skyline.sight(to_local(eye), way, far)
					if finish != null: mirror.street(finish.paving.materials())
					_parts["mirror"] = mirror
				elif skyline != null and finish != null:
					skyline.streets = wet != null and wet.amount > 0.01
					finish.paving.street_lamps(skyline.over_streets, Vector3.ZERO, 1.0 if skyline.streets else 0.0)
	_setup_crossings_and_parking_floors()


func _setup_crossings_and_parking_floors() -> void:
	if finish == null or not _part_enabled("ground"): return
	var cross_path := _ground_dir.path_join("crossings.json") if not _ground_dir.is_empty() else ""
	if not cross_path.is_empty() and FileAccess.file_exists(cross_path) and _surfaces.has("zebra") and _surfaces.get("paint") is Dictionary and _surfaces.paint.has("zebra"):
		var plan: Variant = JSON.parse_string(FileAccess.get_file_as_string(cross_path))
		if plan is Dictionary and plan.get("rows") is Array:
			var how: Dictionary = _surfaces.zebra
			var step_m := float(how.stripe) + float(how.gap)
			var blocks := {}
			for row in plan.rows:
				var many := floori((float(row[3]) - 0.5) / step_m)
				var pose := Transform3D(Basis(Vector3.UP, float(row[2])), Vector3(float(row[0]), 0.012, float(row[1])))
				for k in many:
					var sp := pose * Transform3D(Basis(), Vector3(0.0, 0.0, (k - (many - 1) * 0.5) * step_m))
					var key := Vector2i(floori(sp.origin.x / 300.0), floori(sp.origin.z / 300.0))
					if not blocks.has(key): blocks[key] = PackedVector3Array()
					var c := []
					for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
						c.append(sp * Vector3(q[0] * float(how.depth) * 0.5, 0.0, q[1] * float(how.stripe) * 0.5))
					blocks[key].append_array([c[0], c[1], c[2], c[0], c[2], c[3]])
			var tone_row: Dictionary = _surfaces.paint.zebra
			var look := finish.paving.material("road", Color(float(tone_row.tone[0]), float(tone_row.tone[1]), float(tone_row.tone[2])), float(tone_row.left))
			finish.still.bind(look)
			var holder := Node3D.new()
			holder.name = "crossings"
			add_child(holder)
			for corners: PackedVector3Array in blocks.values():
				var data := []
				data.resize(Mesh.ARRAY_MAX)
				data[Mesh.ARRAY_VERTEX] = corners
				var up := PackedVector3Array()
				up.resize(corners.size())
				up.fill(Vector3.UP)
				data[Mesh.ARRAY_NORMAL] = up
				var mesh := ArrayMesh.new()
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
				var node := MeshInstance3D.new()
				node.mesh = mesh
				node.material_override = look
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.visibility_range_end = 700.0
				holder.add_child(node)
			_parts["crossings"] = holder
	var bld_path := _town_dir.path_join("buildings.json") if not _town_dir.is_empty() else ""
	if not bld_path.is_empty() and FileAccess.file_exists(bld_path) and "concrete" in finish.paving.names:
		var blds: Variant = JSON.parse_string(FileAccess.get_file_as_string(bld_path))
		if blds is Array:
			var slab_holder := Node3D.new()
			slab_holder.name = "parking_floors"
			var conc_mat := finish.paving.material("concrete")
			finish.still.bind(conc_mat)
			for row in blds:
				if not (row is Dictionary) or str(row.get("use", "")) != "parking" or float(row.get("top", 0.0)) < 10.0: continue
				var ring := PackedVector2Array()
				for edge: Array in row.get("fronts", []):
					for pt in [Vector2(float(edge[0]), float(edge[1])), Vector2(float(edge[2]), float(edge[3]))]:
						if ring.is_empty() or ring[-1].distance_to(pt) > 0.05: ring.append(pt)
				if ring.size() > 1 and ring[0].distance_to(ring[-1]) < 0.05: ring.remove_at(ring.size() - 1)
				var order := Geometry2D.triangulate_polygon(ring)
				if order.is_empty(): continue
				var corners := PackedVector3Array()
				var normals := PackedVector3Array()
				for i in range(0, order.size(), 3):
					var tri := [ring[order[i]], ring[order[i + 1]], ring[order[i + 2]]]
					if (tri[1] - tri[0]).cross(tri[2] - tri[0]) < 0.0: tri.reverse()
					for pt: Vector2 in tri:
						corners.append(Vector3(pt.x, 0.02, pt.y))
						normals.append(Vector3.UP)
				var data := []
				data.resize(Mesh.ARRAY_MAX)
				data[Mesh.ARRAY_VERTEX] = corners
				data[Mesh.ARRAY_NORMAL] = normals
				var mesh := ArrayMesh.new()
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
				var node := MeshInstance3D.new()
				node.mesh = mesh
				node.material_override = conc_mat
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.visibility_range_end = 500.0
				slab_holder.add_child(node)
			if slab_holder.get_child_count() > 0:
				add_child(slab_holder)
				_parts["parking_floors"] = slab_holder
			else:
				slab_holder.free()


func _setup_canyon_lawn_pits() -> void:
	if finish == null: return
	if _replacements.has("canyon"):
		_mount_replacement("canyon")
	elif _part_enabled("canyon") and finish.still != null:
		canyon = Canyon.new()
		add_child(canyon)
		if canyon.setup(finish.still):
			var mats: Array = finish.fronts.materials() + finish.paving.materials() + finish.grove.materials() + [finish.ware, finish.fallen]
			if beach != null: mats.append(beach)
			canyon.bind(mats)
			_parts["canyon"] = canyon
		else:
			canyon.queue_free()
			canyon = null

	if _part_enabled("lawn") and quality != "cheap" and not _ground_dir.is_empty() and FileAccess.file_exists(_ground_dir.path_join("lawn.bin")) and FileAccess.file_exists(_ground_dir.path_join("plants.json")):
		var pjson: Variant = JSON.parse_string(FileAccess.get_file_as_string(_ground_dir.path_join("plants.json")))
		if pjson is Dictionary and pjson.get("town") is Dictionary and pjson.town.has("near"):
			var at: Array = pjson.town.near
			var lawn_tex := Paving.map(_ground_dir.path_join("lawn.bin"))
			if lawn_tex != null:
				var lawn_img := lawn_tex.get_image()
				if not finish.lawns_path.is_empty() and FileAccess.file_exists(finish.lawns_path):
					var mask_tex := Paving.map(finish.lawns_path)
					if mask_tex != null: Lawn.clear_mask(lawn_img, mask_tex.get_image())
				_clear_courts_on_lawn(lawn_img, at)
				var lm_raw: Variant = _load_place_json("data/landmarks.json", "landmarks")
				if lm_raw is Dictionary and lm_raw.get("rows") is Array:
					Landmarks.bare_colonnades(lm_raw.rows, lawn_img, at)
				var grass_row: Dictionary = finish.how.ground.rows.get("grass", {"low": [0.17, 0.25, 0.08], "high": [0.38, 0.45, 0.17]})
				var lawn_opts := {
					"ground": float(town.plan.get("kerb", 0.125)) if town != null else 0.125,
					"low": Finish.colour(grass_row.low),
					"high": Finish.colour(grass_row.high),
					"drift": Paving.drift_of(grass_row),
					"radius": 9.0 if quality == "middle" else 12.0,
					"lush": true,
				}.merged(finish.drifting())
				var turf_dir := _assets.path_join("plants/street")
				if FileAccess.file_exists(turf_dir.path_join("turf.json")):
					lawn_opts["turf"] = turf_dir
				if finish.lawn.get_parent() == null:
					finish.add_child(finish.lawn)
				finish.lawn.setup(ImageTexture.create_from_image(lawn_img), Vector4(float(at[0]), float(at[1]), float(at[2]), float(at[3])), lawn_opts)
				tufts = Tufts.new()
				add_child(tufts)
				if tufts.setup(finish.lawn.material):
					for look in tufts.looks:
						if finish.still: finish.still.bind(look)
					_parts["lawn"] = tufts
				else:
					tufts.queue_free()
					tufts = null

	if _part_enabled("pits") and not _finish_dir.is_empty() and finish.book.get("maps") is Dictionary and finish.book.maps.has("town"):
		pits = Pits.new()
		add_child(pits)
		if pits.setup(finish.grove, finish.paving, finish.book.maps.town, _finish_dir.path_join("lies.bin"), _finish_dir.path_join("land.bin"), finish.lawns_path) and pits.many > 0:
			_parts["pits"] = pits
		else:
			pits.queue_free()
			pits = null


func _setup_furniture_and_fences() -> void:
	if _replacements.has("fences"):
		_mount_replacement("fences")
	elif _part_enabled("fences") and not _finish_dir.is_empty() and FileAccess.file_exists(_finish_dir.path_join("grounds.json")):
		fences = Fences.new(ground(), _finish_dir.path_join("grounds.json"))
		if fences.count() > 0:
			_parts["fences"] = fences
		else:
			fences = null

	if _replacements.has("furniture"):
		_mount_replacement("furniture")
	elif _part_enabled("furniture"):
		var set_path := _ground_dir.path_join("set.json") if not _ground_dir.is_empty() else ""
		var furn_book: Variant = _load_place_json("data/furniture.json", "furniture")
		var furn_dir := _resolve_dir("furniture", ["built/furniture", "data/furniture"])
		if not set_path.is_empty() and FileAccess.file_exists(set_path) and furn_book is Dictionary and not furn_book.is_empty():
			furniture = StreetFurniture.new()
			add_child(furniture)
			var lamps_extra: Variant = _load_place_json("data/lamps.json", "lamps") if _part_enabled("lamps") else {}
			var solids_path := _resolve_dir("furniture_solids", ["built/furniture_solids.json", "data/furniture_solids.json"])
			var reach_mats := []
			if finish != null:
				reach_mats.append_array(finish.fronts.materials())
				reach_mats.append_array(finish.grove.materials())
			if beach != null: reach_mats.append(beach)
			var lamp_lights := 5 if quality == "cheap" else 10 if quality == "middle" else 16
			if furniture.open_set(set_path, furn_book, {
				"footing": ground(),
				"signs_bin": _ground_dir.path_join("signs.bin"),
				"lamps_extra": lamps_extra if lamps_extra is Dictionary else {},
				"solids_path": solids_path,
				"lamps_enabled": _part_enabled("lamps"),
				"signs_enabled": _part_enabled("signs"),
				"worn": 1.0,
				"reach_materials": reach_mats,
				"lamp_lights": lamp_lights,
			}):
				if finish != null and finish.still != null:
					finish.still.bind(furniture.ware)
				if canyon != null:
					canyon.bind_material(furniture.ware)
				_parts["furniture"] = furniture
				if _part_enabled("lamps") and not furniture.lamps.heads().is_empty():
					_parts["lamps"] = furniture.lamps
			else:
				furniture.queue_free()
				furniture = null
		elif not furn_dir.is_empty() and FileAccess.file_exists(furn_dir.path_join("furniture.json")):
			furniture = StreetFurniture.new()
			add_child(furniture)
			if furniture.open(furn_dir, ground()):
				if finish != null and finish.still != null:
					finish.still.bind(furniture.ware)
				_parts["furniture"] = furniture
				if _part_enabled("lamps") and not furniture.lamps.heads().is_empty():
					_parts["lamps"] = furniture.lamps
			else:
				furniture.queue_free()
				furniture = null
	# The map of houses is the mirror's too, so it comes whether or not lamps stand.
	if skyline != null and not _finish_dir.is_empty() and finish != null and finish.book.get("maps") is Dictionary and finish.book.maps.has("town"):
		skyline.hang(furniture.lamps.heads() if _parts.has("lamps") else PackedVector3Array(), _finish_dir.path_join("lies.bin"), finish.book.maps.town)
	if _replacements.has("lamps"):
		_mount_replacement("lamps")
	if finish != null and finish.shopfronts != null:
		_parts["shopfronts"] = finish.shopfronts


func _setup_landmarks() -> void:
	if _replacements.has("landmarks"):
		_mount_replacement("landmarks")
		return
	if not _part_enabled("landmarks"): return
	var lm_raw: Variant = _load_place_json("data/landmarks.json", "landmarks")
	var rows: Array = []
	if lm_raw is Dictionary and lm_raw.get("rows") is Array:
		rows = lm_raw.rows
	elif lm_raw is Array:
		rows = lm_raw
	var porches_raw: Variant = _load_place_json("data/porches.json", "porches") if _part_enabled("porches") else {}
	var porches_cfg: Dictionary = porches_raw if porches_raw is Dictionary else {}
	if rows.is_empty() and not (porches_cfg.get("rows") is Array and not porches_cfg.rows.is_empty()):
		return
	landmarks = Landmarks.new()
	add_child(landmarks)
	var points_path := _finish_dir.path_join("points.json") if not _finish_dir.is_empty() else ""
	var lm_opts := {
		"footing": ground(),
		"fonts": Boards.fonts(_finish_assets.path_join("common/fonts")),
		"points_path": points_path,
		"porches": porches_cfg,
		"show": finish.show if finish != null else str(options.get("show", "")),
		"cheap": quality == "cheap" or not _part_enabled("porches"),
	}.merged(_part_opts.get("landmarks", {}), true)
	landmarks.setup(rows, lm_opts)
	if finish != null and finish.still != null:
		for mat in landmarks.materials(): finish.still.bind(mat)
	if canyon != null:
		canyon.bind(landmarks.materials())
	if furniture != null and _part_enabled("lamps") and not furniture.lamps.heads().is_empty():
		furniture.lamps.reach(landmarks.materials())
	_parts["landmarks"] = landmarks
	if _part_enabled("porches") and landmarks.porch.light_count() > 0:
		_parts["porches"] = landmarks.porch


func _setup_far_country() -> void:
	if _replacements.has("far_country"):
		_mount_replacement("far_country")
		return
	if not _part_enabled("far_country"): return
	var cfg := {}
	if facts.get("far_country") is Dictionary and not facts.far_country.is_empty():
		cfg = facts.far_country.duplicate(true)
	elif finish != null and _surfaces.get("villages") is Dictionary and not _ground_dir.is_empty() and FileAccess.file_exists(_ground_dir.path_join("land.bin")):
		var t_arr: Array = finish.book.get("maps", {}).get("town", [-1600.0, -1200.0, 3200.0, 2400.0])
		var town_rect := Rect2(float(t_arr[0]) - 24.0, float(t_arr[1]) - 24.0, float(t_arr[2]) + 48.0, float(t_arr[3]) + 48.0)
		var half_max := maxf(float(t_arr[2]), float(t_arr[3])) * 0.5
		var v: Dictionary = _surfaces.villages
		var villages_cfg := {
			"seed": int(v.get("seed", 11)),
			"count": int(v.get("count", 46)),
			"density": float(v.get("houses", 0.55)),
			"inner_radius": maxf(half_max + 220.0, 1200.0),
			"outer_radius": maxf(half_max * 4.3, 6000.0),
			"srgb_tones": true,
			"avoid_water": true,
		}
		if v.has("kinds") and v.kinds is Array: villages_cfg["kinds"] = v.kinds
		elif v.has("tones") and v.tones is Array: villages_cfg["wall_tones"] = v.tones
		cfg = {
			"ground_y": -0.04,
			"extent": 40000.0,
			"exclude": [town_rect],
			"depth_safe": true,
			"graded_air": true,
			"wet": true,
			"still": finish.still,
			"canyon": canyon,
			"town": {
				"finish": finish,
				"land": _ground_dir.path_join("land.bin"),
				"row_of": ["grass", "road", "pavement", "path", "kerb", "yard", "grass", "leaves", "sand", "grass", "concrete"],
				"water": "discard",
				"blend": 140.0,
			},
			"fields": {"block": [330.0, 250.0], "widths": [0.5, 6.0, 3.0], "detail": true, "furrows": 0.55},
			"villages": villages_cfg,
			"trees": {"varied": true, "along_fields": 28, "spacing": 16.0},
			"rim": {"radius": 19000.0, "graded": true},
		}
	else:
		return
	var extra_fc: Dictionary = _part_opts.get("far_country", {})
	if not extra_fc.is_empty(): cfg = Place.merge(cfg, extra_fc)
	far_country = FarCountry.new()
	add_child(far_country)
	far_country.setup(rig, cfg)
	if wet != null and cfg.get("wet", false):
		far_country.adopt_wet(wet)
	if camera != null and camera.far < 20000.0:
		_saved_cam_far = camera.far
		camera.far = 20000.0
	_parts["far_country"] = far_country


func _clear_courts_on_lawn(image: Image, town_rect: Array) -> void:
	var set_path := _ground_dir.path_join("set.json") if not _ground_dir.is_empty() else ""
	if set_path.is_empty() or not FileAccess.file_exists(set_path): return
	var set_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(set_path))
	if not (set_raw is Dictionary) or not (set_raw.get("courts") is Array): return
	var metres := Vector2(float(town_rect[2]), float(town_rect[3])) / Vector2(image.get_size())
	var whole := Rect2i(Vector2i.ZERO, image.get_size())
	var bare := Color(0, 0, 0, 1)
	for row: Dictionary in set_raw.courts:
		var middle := Vector2(float(row.at[0]), float(row.at[2]))
		var half := Vector2(float(row.size[0]), float(row.size[1])) * 0.5 + metres * 0.5
		var reach := Vector2.ONE * half.length()
		var from := Vector2i((middle - reach - Vector2(float(town_rect[0]), float(town_rect[1]))) / metres)
		var box := Rect2i(from, Vector2i(reach * 2.0 / metres) + Vector2i.ONE).intersection(whole)
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				var p := (Vector2(float(town_rect[0]), float(town_rect[1])) + (Vector2(x, y) + Vector2.ONE * 0.5) * metres - middle).rotated(float(row.turn)).abs()
				if p.x < half.x and p.y < half.y: image.set_pixel(x, y, bare)


func _setup_corridor() -> void:
	if _replacements.has("corridor"):
		_mount_replacement("corridor")
		return
	if not _part_enabled("corridor") or town == null: return
	var ccfg: Variant = facts.get("corridor", {})
	if not (ccfg is Dictionary) or ccfg.is_empty(): return
	corridor = Corridor.new()
	add_child(corridor)
	var copts := {
		"plants": _part_enabled("plants"),
		"coast": _part_enabled("coast") and _part_enabled("water"),
		"cheap": quality == "cheap",
	}.merged(_part_opts.get("corridor", {}), true)
	if corridor.setup(id, town, ccfg, copts):
		_parts["corridor"] = corridor
		if corridor.sea != null or (ccfg.get("coast") is Dictionary and _part_enabled("coast")):
			_parts["coast"] = corridor
	else:
		corridor.queue_free()
		corridor = null


func _setup_road() -> bool:
	var road_json := Place.path(id, "data/road.json")
	var stretches_dir := _resolve_dir("stretches", ["data/stretches", "built/stretches"])
	if road_json.is_empty() or stretches_dir.is_empty():
		return false
	var scans_dir := _scans_dir()
	var scans := Scanned.open(scans_dir) if not scans_dir.is_empty() else null
	var raw_look: Dictionary = facts.get("look", {}) if facts.get("look") is Dictionary else {}
	var look_cfg := {}
	if scans != null: look_cfg["scans"] = scans
	if raw_look.get("ground") is Dictionary: look_cfg["ground"] = raw_look.ground.duplicate(true)
	if _part_enabled("water") and facts.get("sea") is Dictionary and not facts.sea.is_empty():
		look_cfg["sea"] = facts.sea.duplicate(true)
	if _part_enabled("plants") and raw_look.get("plants") is Dictionary and raw_look.plants.has("folder"):
		var pdir := Place.ref(id, str(raw_look.plants.folder))
		if not pdir.is_empty() and DirAccess.dir_exists_absolute(pdir):
			var pcfg: Dictionary = raw_look.plants.duplicate(true)
			pcfg["folder"] = pdir
			look_cfg["plants"] = pcfg
	if raw_look.get("hills") is Array:
		var hills_out := []
		for row in raw_look.hills:
			if row is Dictionary and row.has("file"):
				var fpath := Place.ref(id, str(row.file))
				if not fpath.is_empty() and FileAccess.file_exists(fpath + ".json"):
					var h: Dictionary = row.duplicate(true)
					h["file"] = fpath
					hills_out.append(h)
		if not hills_out.is_empty(): look_cfg["hills"] = hills_out
	if rig != null:
		look_cfg["bind"] = rig.bind
	var finishes := {}
	var bridges := {}
	if scans != null:
		var conc_tint := _color_field(raw_look.get("concrete"), Color.WHITE)
		var dirt_tint := _color_field(raw_look.get("dirt"), Color.WHITE)
		if scans.rows.has("clean_asphalt"): finishes["road"] = scans.surface("clean_asphalt")
		if scans.rows.has("concrete_wall_008"):
			var cm: Material = scans.surface("concrete_wall_008", conc_tint)
			finishes["concrete"] = cm
			bridges["concrete"] = cm
		if scans.rows.has("gravel_road"): finishes["dirt"] = scans.surface("gravel_road", dirt_tint)
		if scans.rows.has("weathered_brown_planks"): bridges["wood"] = scans.surface("weathered_brown_planks")
		if scans.rows.has("rustic_stone_wall_02"): bridges["stone"] = scans.surface("rustic_stone_wall_02")
	look_cfg["finishes"] = finishes
	look_cfg["bridges"] = bridges
	var extra_r: Dictionary = _part_opts.get("road", {})
	if not extra_r.is_empty(): look_cfg = Place.merge(look_cfg, extra_r)

	road = Road.new()
	road.look = look_cfg
	add_child(road)
	if not road.open(road_json, stretches_dir):
		road.queue_free()
		road = null
		return false
	var start_raw: Dictionary = facts.get("start", {}) if facts.get("start") is Dictionary else {}
	var stretch_id := str(options.get("stretch", start_raw.get("stretch", "")))
	if stretch_id.is_empty() or road.row(stretch_id).is_empty():
		stretch_id = str(road.list[0].id)
	var at_vec := _vec3(options.get("at", start_raw.get("at", [0, 0, 0])))
	var reach_m := 600.0 if quality == "cheap" else 1200.0
	if not road.start(stretch_id, at_vec, reach_m):
		road.queue_free()
		road = null
		return false
	_parts["road"] = road
	return true


func _mount_replacement(pname: String) -> void:
	var rep = _replacements[pname]
	if rep is Callable:
		rep = rep.call(self)
	if rep is Node and rep.get_parent() == null:
		add_child(rep)
	if rep != null:
		_parts[pname] = rep


func _plain_town_materials() -> Dictionary:
	var make_plain := func(col: Color, how: Dictionary) -> Material:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.9
		return wet.over(mat, how) if wet != null else mat
	return {
		"road": make_plain.call(Color(0.2, 0.2, 0.21), {"level": true}),
		"pavement": make_plain.call(Color(0.42, 0.41, 0.39), {"level": true}),
		"wall": make_plain.call(Color(0.66, 0.6, 0.5), {"puddles": 0.0}),
	}


func _load_places_catalog() -> void:
	_views.clear()
	_named_places.clear()
	var views_raw = _load_place_json("data/views.json", "views")
	if views_raw is Array:
		_views = views_raw
	elif views_raw is Dictionary and views_raw.get("views") is Array:
		_views = views_raw.views
	for v in _views:
		if v is Dictionary and v.has("id") and v.has("at"):
			_named_places[str(v.id)] = {"kind": "view", "at": _vec3(v.at), "raw": v}
	var stops_raw = _load_place_json("data/stops.json", "stops")
	if stops_raw is Dictionary and stops_raw.get("stops") is Array:
		for s in stops_raw.stops:
			if s is Dictionary and s.has("at"):
				var key := str(s.get("id", s.get("name", "stop_%d" % _named_places.size())))
				_named_places[key] = {"kind": "stop", "at": _vec2_or_3(s.at), "raw": s}
	var bays_raw = _load_place_json("data/bays.json", "bays")
	if bays_raw is Dictionary and bays_raw.get("bays") is Array:
		for b in bays_raw.bays:
			if b is Dictionary and b.has("at"):
				var key := str(b.get("id", b.get("name", "bay_%d" % _named_places.size())))
				_named_places[key] = {"kind": "bay", "at": _vec2_or_3(b.at), "raw": b}
	var services_raw = _load_place_json("data/services.json", "services")
	if services_raw is Array:
		for s in services_raw:
			if s is Dictionary and s.has("id") and s.has("at"):
				_named_places[str(s.id)] = {"kind": "service", "at": _vec2_or_3(s.at), "raw": s}
	if facts.has("start") and facts.start is Dictionary and facts.start.has("at"):
		_named_places["start"] = {"kind": "start", "at": _vec3(facts.start.at), "yaw": float(facts.start.get("yaw", 0.0)), "raw": facts.start}


## Advance streaming, weather, lighting and staged work for one frame at world position `eye`.
func step(dt: float, eye: Vector3) -> void:
	if not _stood: return
	var local_eye := to_local(eye)
	if clock != null and (_owns_rig or rig == null):
		clock.step(dt)
	if rig != null and _owns_rig:
		rig.time += dt
		if camera != null: rig.toward = -camera.global_basis.z
		_sky_accum += dt
		var redraw := _sky_accum > 0.25
		if redraw: _sky_accum = 0.0
		light(redraw)
	if wet != null and _owns_wet:
		wet.step(dt, _rain)
	if town != null:
		town.follow(eye)
	if finish != null:
		finish.follow(local_eye)
		if wet != null: finish.weather(wet)
	if tufts != null:
		tufts.update(local_eye)
	if furniture != null:
		furniture.step(dt, local_eye)
	if far_country != null:
		far_country.follow(local_eye)
	if skyline != null:
		if mirror == null: skyline.streets = wet != null and wet.amount > 0.01
		skyline.step(local_eye)
	if corridor != null:
		corridor.step(dt, local_eye, camera)
	if road != null:
		road.follow(dt, local_eye)
	if mirror != null:
		mirror.step(wet.amount if wet != null else 0.0)
	_last_eye = eye


## Synchronously load and settle all visible parts around `eye` (for captures, cuts and tests).
func fill(eye: Vector3) -> void:
	if not _stood and id.is_empty(): return
	var local_eye := to_local(eye)
	if town != null:
		town.fill(eye)
	if finish != null:
		finish.fill(local_eye)
		if wet != null: finish.weather(wet)
	if tufts != null:
		tufts.update(local_eye)
	if furniture != null:
		furniture.fill(local_eye)
	if far_country != null:
		far_country.follow(local_eye)
	if skyline != null:
		if mirror == null: skyline.streets = wet != null and wet.amount > 0.01
		skyline.step(local_eye, true)
	if corridor != null:
		corridor.fill(local_eye, camera)
	if road != null and road.here != null:
		road.here.fill(local_eye)
	if mirror != null:
		mirror.step(wet.amount if wet != null else 0.0, true)
	_stages_done = _stages_total
	_stage_label = "ready"
	_last_eye = eye


## Update sun, sky and all active place parts for the current hour (or `force_hour` if >= 0).
func light(redraw_sky := false, force_hour := -1.0) -> void:
	if clock != null and force_hour >= 0.0:
		clock.hour = force_hour
	var cur_hour := clock.hour if clock != null else 12.0
	if rig != null:
		var wet_amt := wet.amount if wet != null else 0.0
		if _owns_rig and clock != null:
			rig.sun_direction = clock.sun()
			rig.cover = minf(_rain * 2.0, 1.0)
			if furniture != null and _part_enabled("lamps") and not furniture.lamps.heads().is_empty():
				var eye_pos := camera.global_position if camera != null and camera.is_inside_tree() else (_last_eye if _last_eye.is_finite() else Vector3.ZERO)
				rig.opens = furniture.lamps.exposure_open(to_local(eye_pos), -1.0, redraw_sky)
			rig.update_light()
			if redraw_sky:
				rig.update_sky()
		var night_share := smoothstep(0.03, -0.06, rig.sun_direction.y)
		var show_share := night_share
		var trading_share := Finish.between(Finish.TRADING, cur_hour)
		if finish != null and not finish.how.is_empty():
			finish.light(rig, cur_hour)
			finish.set_trading(cur_hour, rig)
			finish.paving.set_lamplit(night_share)
			if finish.lawn.is_inside_tree(): finish.lawn.set_lamplit(night_share)
			if finish.how.get("night") is Dictionary and finish.how.night.has("show"):
				show_share = Finish.between(finish.how.night.show, cur_hour)
			if mirror == null and skyline != null and furniture != null and _part_enabled("lamps"):
				var wet_share := smoothstep(0.01, 0.12, wet_amt)
				var lamp_col := Color(str(furniture.lamps.profile.get("tone", "ffd9a8"))).srgb_to_linear() * night_share * wet_share
				finish.paving.street_lamps(skyline.over_streets, Vector3(lamp_col.r, lamp_col.g, lamp_col.b), 1.0 if wet_amt > 0.01 else 0.0)
		if tufts != null:
			tufts.set_lamplit(night_share)
		if furniture != null:
			furniture.lit(rig.sun_direction.y, wet_amt, _rain)
		if landmarks != null:
			landmarks.lit(rig.sun_direction.y, show_share, trading_share, wet_amt)
		if canyon != null:
			canyon.light(rig)
		if far_country != null:
			far_country.sync_light(rig)
		if beach != null:
			beach.set_shader_parameter("sun", rig.sun_direction)
			beach.set_shader_parameter("wet", wet_amt)
		if lakes != null:
			var evening_wind := float(_surfaces.get("evening", {}).get("wind", 1.0)) if _surfaces.get("evening") is Dictionary else 1.0
			lakes.light(rig, Vector3(0.34, 0.33, 0.30), Vector3(0.085, 0.06, 0.04), evening_wind)
		if corridor != null:
			corridor.light(rig)
		if road != null:
			road.light(rig.sky_light() + rig.sun_light() * 0.3, rig.sun_direction, night_share)
	_last_hour = cur_hour


## Set rain intensity (0..1) and optional immediate surface wetness when `Mounted` owns `wet`.
func set_weather(rain_amount: float, wet_amount := -1.0) -> void:
	_rain = clampf(rain_amount, 0.0, 1.0)
	if wet != null and wet_amount >= 0.0:
		wet.step(1.0, clampf(wet_amount, 0.0, 1.0), true)


## Progress in [0.0, 1.0] for loading curtains.
func progress() -> float:
	if not _stood:
		return float(_stages_done) / float(maxi(_stages_total, 1))
	return 1.0


## Short human-readable stage name during setup/streaming.
func stage() -> String:
	return _stage_label


## True once all required initial stages are standing.
func ready_to_show() -> bool:
	return _stood and progress() >= 1.0


## Ground / footing object for walkers and vehicles.
func ground() -> Ground:
	if town != null and town.footing != null:
		return town.footing
	if road != null and road.here != null and road.here.town != null and road.here.town.footing != null:
		return road.here.town.footing
	return fallback_ground


## Static obstacle summary (`boxes`, `rounds`, `walls`, `blocks`) for bodies and collision builders.
func hulls() -> Dictionary:
	var g := ground()
	if g == null:
		return {"blocks": {}, "floors": [], "walls": [], "landmarks": {}}
	var out := {
		"blocks": g.blocks,
		"floors": g.floors,
		"walls": fences.rows() if fences != null else [],
		"landmarks": landmarks.solids if landmarks != null else {},
	}
	if "outlines" in g: out["outlines"] = g.outlines
	return out


## Named places (views, stops, bays, services, start) in local/world coordinates.
func places() -> Dictionary:
	return _named_places


## Lookup one named place by id, or {} if unknown.
func place_at(place_name: String) -> Dictionary:
	return _named_places.get(place_name, {})


## Fixed camera views from `data/views.json`.
func views() -> Array:
	return _views


## Starting pose (`{"at": Vector3, "yaw": float}`), snapped to ground when standing in a town.
func start_pose() -> Dictionary:
	var raw: Dictionary = facts.get("start", {}) if facts.get("start") is Dictionary else {}
	var at := _vec3(raw.get("at", [0, 0, 0]))
	var yaw := float(raw.get("yaw", 0.0))
	if town != null and town.footing != null:
		var snapped: Vector3 = town.footing.standing(at)
		if snapped.is_finite():
			at = snapped
	return {"at": at + position, "yaw": yaw}


## Retrieve a live part node/object by name, or null if absent/disabled.
func part(pname: String) -> Variant:
	return _parts.get(pname, null)


## Names of all parts that are currently standing.
func active_parts() -> PackedStringArray:
	var names := PackedStringArray()
	for k in _parts:
		names.append(str(k))
	names.sort()
	return names


## Tear down every owned node, thread task and reference cleanly without leaks.
func teardown() -> void:
	Threads.settle()
	if _relief_connected and RenderingServer.frame_post_draw.is_connected(_settle_relief):
		RenderingServer.frame_post_draw.disconnect(_settle_relief)
	_relief_connected = false
	if skyline != null:
		skyline.close()
		skyline = null
	_stood = false
	_stage_label = "idle"
	_stages_done = 0
	if town != null:
		town.close()
	if corridor != null:
		corridor.teardown()
	for pname in _parts.keys():
		var item = _parts[pname]
		if is_instance_valid(item) and item is Node and item.get_parent() == self:
			if item == rig and not _owns_rig:
				continue
			remove_child(item)
			item.free()
	if _owns_world_env and is_instance_valid(_world_env):
		if _world_env.get_parent() == self:
			remove_child(_world_env)
		_world_env.free()
	_world_env = null
	_owns_world_env = false
	if _owns_rig and is_instance_valid(rig):
		if rig.get_parent() == self:
			remove_child(rig)
		rig.free()
	rig = null
	_owns_rig = false
	if _owns_wet:
		wet = null
	_owns_wet = false
	town = null
	finish = null
	fallback_ground = null
	lakes = null
	mirror = null
	canyon = null
	relief = null
	beach = null
	if _saved_cam_far > 0.0 and is_instance_valid(camera):
		camera.far = _saved_cam_far
	_saved_cam_far = 0.0
	tufts = null
	pits = null
	furniture = null
	fences = null
	landmarks = null
	far_country = null
	corridor = null
	road = null
	clock = null
	camera = null
	_parts.clear()
	_surfaces.clear()
	_ground_dir = ""
	_finish_dir = ""
	_town_dir = ""
	_sward_tex = null
	_views.clear()
	_named_places.clear()
	facts.clear()
	manifest.clear()
	_layout.clear()
	id = ""


static func _num_field(raw: Variant, fallback: float) -> float:
	if raw is Dictionary: return float(raw.get("value", fallback))
	if raw is int or raw is float: return float(raw)
	return fallback


static func _vec3(raw: Variant, fallback := Vector3.ZERO) -> Vector3:
	if raw is Vector3: return raw
	if raw is Array and raw.size() >= 3: return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	return fallback


static func _vec2_or_3(raw: Variant, fallback := Vector3.ZERO) -> Vector3:
	if raw is Vector3: return raw
	if raw is Array:
		if raw.size() >= 3: return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
		if raw.size() == 2: return Vector3(float(raw[0]), 0.0, float(raw[1]))
	return fallback


static func _vec3_field(raw: Variant, fallback := Vector3.ZERO) -> Vector3:
	if raw is Dictionary and raw.has("value"): return _vec3(raw.value, fallback)
	return _vec3(raw, fallback)


static func _color_field(raw: Variant, fallback := Color.WHITE) -> Color:
	if raw is Color: return raw
	if raw is Array and raw.size() >= 3: return Color(float(raw[0]), float(raw[1]), float(raw[2]))
	return fallback

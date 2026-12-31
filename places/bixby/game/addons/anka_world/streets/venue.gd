extends Node3D
## A surveyed foreground. The place supplies the map, measurements, materials and cast.
## Call open() after adding to the scene, then follow() with the eye in local metres.
## A seat faces local -Z. Cup and food origins are on the top of the table in the same metres.

const Land := preload("../landscape/land.gd")
const Ground := preload("./venue_ground.gd")
const GroundLook := preload("../landscape/ground.gd")
const Sea := preload("../water/sea.gd")
const Bench := preload("../props/bench.gd")
const Bulkhead := preload("../props/bulkhead.gd")
const StreetLamp := preload("../props/street_lamp.gd")
const Beach := preload("../props/beach.gd")
const Sloop := preload("../props/sloop.gd")
const FloatOn := preload("../water/float.gd")
const Grove := preload("../planting/grove.gd")

var ground: Ground
var land: Land
var sea: Sea
var seats := {}
var doors := {}
var grove: Grove
var _eye := Vector3.ZERO
var _boats: Array = []
var _swell := {}
var _benches := {}
var _cast := ShaderMaterial.new()
var _paint := ShaderMaterial.new()
var _glass := ShaderMaterial.new()
var _hull := ShaderMaterial.new()
var _cloth := ShaderMaterial.new()


## The third argument accepts the same scans, finishes, ground, sea and bind entries as an onward stretch.
## Set water to false if another scene already owns the sea. A grove can draw the measured trees from
## the folder named in plants. Remove this node to release its meshes, ground and cast-independent props.
func open(folder: String, survey: Dictionary, materials: Dictionary = {}) -> bool:
	var file := folder.path_join("venue.json")
	var data := folder.path_join("venue.bin")
	if not FileAccess.file_exists(file) or not FileAccess.file_exists(data): return false
	return open_from_bytes(FileAccess.get_file_as_string(file), FileAccess.get_file_as_bytes(data), survey, materials)


# Binary hashes do not cover the JSON header. Reject missing or unbounded height
# dimensions before asking Heights to allocate or step its decoder.
static func _header(plan: Dictionary, bytes: int) -> bool:
	if plan.get("bytes") != bytes or not plan.get("land") is Dictionary: return false
	if not plan.has("water") or not plan.get("sha256") is String: return false
	if plan.water != null and (not plan.water is float or not is_finite(plan.water)): return false
	for key in ["posts", "walls"]:
		if not plan.get(key) is Array: return false
	for key in ["seats", "doors", "trees", "trunks"]:
		if not plan.get(key, {}) is Dictionary: return false
	if not plan.has("seats"): return false
	var spec: Dictionary = plan.land
	for key in ["cell", "x", "z", "columns", "rows", "unit", "first"]:
		if not spec.get(key) is float or not is_finite(spec[key]): return false
	if spec.unit <= 0 or spec.cell <= 0: return false
	for count: float in [spec.columns, spec.rows]:
		if count < 2 or count != floorf(count): return false
	if spec.columns * spec.rows > 4194304: return false
	var next := 0
	for span in [spec.get("range"), plan.get("tone"), plan.get("model")]:
		if not span is Array or span.size() != 2 or not span[0] is float or not span[1] is float: return false
		if span[0] != next or span[1] != floorf(span[1]) or span[1] <= 0 or span[1] > bytes - next: return false
		next += int(span[1])
	return next == bytes


## A web loader can pass an already fetched pack with no extra copy in the virtual filesystem.
func open_from_bytes(manifest: String, blob: PackedByteArray, survey: Dictionary, materials: Dictionary = {}) -> bool:
	if ground != null or blob.is_empty(): return false
	var result = JSON.parse_string(manifest)
	if not result is Dictionary or result.get("version") != 1 or not survey.has("id") or result.get("id") != survey.id: return false
	var plan: Dictionary = result
	if not _header(plan, blob.size()): return false
	var hash_ := HashingContext.new()
	hash_.start(HashingContext.HASH_SHA256)
	hash_.update(blob)
	if hash_.finish().hex_encode() != plan.sha256: return false
	var field := Land.Heights.read_bytes(plan.land, _part(blob, plan.land.range))
	if field.is_empty(): return false
	var model := _geometry(_part(blob, plan.model), materials)
	if model == null: return false
	land = Land.new()
	land.name = "Land"
	add_child(land)
	land.take(field)
	if plan.water != null: land.water = plan.water
	land.compress_vertices = materials.get("compress_land", false)
	ground = Ground.new()
	ground.setup(land, plan)
	add_child(model)
	_surface(materials, _part(blob, plan.tone), plan.water != null)
	_finishes(materials)
	_furniture(plan)
	if plan.has("trees"): _trees(plan.trees, plan.get("trunks", {}), materials)
	for key in plan.get("doors", {}):
		var door: Dictionary = plan.doors[key]
		doors[key] = Transform3D(Basis.looking_at(_direction(door.face)), _at(door.at))
	if sea:
		for boat in plan.get("boats", []): _moor(boat)
	return true


func follow(eye: Vector3) -> void:
	_eye = eye
	if land: land.follow(to_global(eye))
	if grove: grove.update(eye)


static func _part(data: PackedByteArray, span: Array) -> PackedByteArray:
	return data.slice(int(span[0]), int(span[0] + span[1]))


static func _at(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])


static func _direction(d: Array) -> Vector3:
	return Vector3(d[0], 0.0, d[1]).normalized()


static func _simple(tone: String, colour := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tone)
	mat.roughness = .82
	if colour:
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
	return mat


static func _geometry(data: PackedByteArray, look: Dictionary) -> Node3D:
	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	var raw := data.decompress_dynamic(96 * 1024 * 1024, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty() or gltf.append_from_buffer(raw, "", state) != OK: return null
	var model := gltf.generate_scene(state) as Node3D
	if model == null: return null
	var finishes: Dictionary = look.get("finishes", {}).duplicate()
	var tones := {"road": "535352", "pavement": "a6a49c", "dirt": "a58d6b", "roof": "71645b", "wall": "e3d4ba", "timber": "aa8460", "plain": "ffffff"}
	if not finishes.has("timber") and look.get("scans") != null:
		var scans = look.scans
		var timber: String = look.get("timber_scan", "weathered_plank_siding")
		if scans.has(timber):
			finishes.timber = scans.surface(timber, Color(.97, .76, .57), true)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var key: String = part.mesh.surface_get_material(i).resource_name
			if not finishes.has(key): finishes[key] = _simple(tones.get(key, "ffffff"), key == "plain")
			part.set_surface_override_material(i, finishes[key])
	return model


# The landscape shader reads the green share from alpha. Here the map is an
# RGB palette with no infrared survey. Estimate that share only where green
# beats blue and is close to or brighter than red. Keep neutral soil bare.
static func _ground_picture(width: int, height: int, pixels: PackedByteArray) -> Image:
	if pixels.size() != width * height * 3: return null
	var picture := Image.create_from_data(width, height, false, Image.FORMAT_RGB8, pixels)
	picture.convert(Image.FORMAT_RGBA8)
	var rgba := picture.get_data()
	for i in range(0, rgba.size(), 4):
		var green: int = rgba[i + 1]
		rgba[i + 3] = clampi(15 * mini(green - rgba[i] + 6, green - rgba[i + 2]), 0, 255)
	picture.set_data(width, height, false, Image.FORMAT_RGBA8, rgba)
	picture.generate_mipmaps()
	return picture


func _surface(look: Dictionary, tone: PackedByteArray, ocean: bool) -> void:
	var frame := land.frame()
	var origin := global_position if is_inside_tree() else position
	frame.position += Vector2(origin.x, origin.z)
	var scans = look.get("scans")
	var names: Dictionary = look.get("ground", {})
	var complete := scans != null
	var need := ["plants", "soil", "rock", "cliff"]
	if names.has("litter"): need.append("litter")
	for key in need:
		if not names.has(key) or scans == null or not scans.has(names[key]): complete = false
	if complete:
		var width := land.columns
		var height := land.rows
		var pixels := tone.decompress(width * height * 3, FileAccess.COMPRESSION_DEFLATE)
		var picture := _ground_picture(width, height, pixels)
		if picture != null:
			land.material = GroundLook.surface(scans, ImageTexture.create_from_image(picture), frame, names)
			if ocean: land.material.set_shader_parameter("water", land.water)
			_bind(land.material, look)
	if land.material == null:
		land.material = look.get("finishes", {}).get("ground", _simple("9c8d69"))
	if not ocean or not look.get("water", true): return
	_swell = look.get("sea", {})
	sea = Sea.new()
	sea.name = "Water"
	add_child(sea)
	sea.setup(land.water, land.picture(), frame)
	var way: Array = _swell.get("way", [1.0, 0.0])
	sea.blow(_swell.get("wind", 6.0), Vector2(way[0], way[1]), _swell.get("swell", 1.2), _swell.get("length", 95.0))
	sea.tint(_swell)
	_bind(sea.water, look)


static func _bind(mat: ShaderMaterial, look: Dictionary) -> void:
	if look.has("bind"): look.bind.call(mat)
	mat.set_shader_parameter("anka_air_share", 1.0)


func _finishes(look: Dictionary) -> void:
	_cast.shader = preload("../props/finish.gdshader")
	_paint.shader = _cast.shader
	_cast.set_shader_parameter("rough", .58)
	_paint.set_shader_parameter("wear", .24)
	_glass.shader = preload("../props/lamp_glass.gdshader")
	_hull.shader = preload("../props/gelcoat.gdshader")
	_cloth.shader = preload("../props/sailcloth.gdshader")
	var scans = look.get("scans")
	var grain: String = look.get("timber_scan", "weathered_plank_siding")
	if scans != null and scans.has(grain):
		var span: Array = scans.rows[grain].metres
		_paint.set_shader_parameter("grain_scale", Vector2(1.0 / span[0], 1.0 / span[1]))
		_paint.set_shader_parameter("relief", scans.picture(grain, "nor_gl"))
		_paint.set_shader_parameter("relief_depth", .16)


func _furniture(plan: Dictionary) -> void:
	for key in plan.seats:
		var row: Dictionary = plan.seats[key]
		var basis_ := Basis.looking_at(_direction(row.face))
		var seat := Transform3D(basis_, _at(row.at) + Vector3.UP * Bench.seat(row.style).y)
		var support := Transform3D(Basis.looking_at(-_direction(row.face)), Vector3.ZERO)
		support.origin = seat.origin - support.basis * Bench.seat(row.style)
		var id := hash(row.style)
		if not _benches.has(id): _benches[id] = Bench.build(row.style, _cast, _paint)
		var instance := MeshInstance3D.new()
		instance.mesh = _benches[id]
		instance.transform = support
		instance.name = "Bench"
		add_child(instance, true)
		var info := {"seat": seat, "approach": _at(row.approach)}
		if row.table:
			info.top = _at(row.top)
			for name_ in ["cup", "food"]:
				info[name_] = _at(row[name_])
				info[name_ + "_rest"] = Transform3D(basis_, info[name_] + Vector3.UP * row[name_ + "_height"])
		seats[key] = info
	for sign: Dictionary in plan.get("signs", []):
		if sign.get("letters"):
			_letters(sign)
			continue
		var label := Label3D.new()
		label.text = sign.text
		label.font_size = 60
		label.outline_size = 0
		label.modulate = Color("efe8d5")
		label.pixel_size = minf(sign.height * .72 / 60.0, sign.width * .89 / (label.text.length() * 44.0))
		label.transform = Transform3D(Basis.looking_at(-_direction(sign.face)), _at(sign.at))
		label.visibility_range_end = 135.0
		add_child(label)
	if plan.has("beach"):
		Beach.lay(self, plan.beach, func(p: Vector2) -> float: return ground.floor_at(p.x, p.y))
	if plan.has("lamps") and not plan.lamps.is_empty():
		_lights(plan.lamps, Bulkhead.build({}, _cast, _glass, 14), -1.)
	if plan.has("street_lamps"):
		var opt: Dictionary = plan.street_lamps
		_lights(opt.at, StreetLamp.build(opt.style, _cast, _glass), 1.)


func _letters(sign: Dictionary) -> void:
	var text := TextMesh.new()
	text.text = sign.text
	text.font_size = 80
	text.pixel_size = .016
	text.depth = sign.depth
	var bounds := text.get_aabb()
	if bounds.size.x <= .001: return
	text.pixel_size *= sign.width / bounds.size.x
	var word := MeshInstance3D.new()
	word.mesh = text
	word.material_override = _simple(sign.tone)
	word.transform = Transform3D(Basis.looking_at(-_direction(sign.face)), _at(sign.at) - Vector3.UP*text.get_aabb().position.y)
	add_child(word)


func _lights(rows: Array, mesh: Mesh, along: float) -> void:
	var lamps := MultiMeshInstance3D.new()
	lamps.multimesh = MultiMesh.new()
	lamps.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	lamps.multimesh.mesh = mesh
	lamps.multimesh.instance_count = rows.size()
	for i in rows.size():
		var row: Array = rows[i]
		var normal := Vector3(row[3], 0, row[4]) * along
		lamps.multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(normal), _at(row)))
	add_child(lamps)


func _trees(rows: Dictionary, trunks: Dictionary, look: Dictionary) -> void:
	var plants = look.get("plants", {})
	var folder: String = plants.get("folder", "") if plants is Dictionary else str(plants)
	if folder.is_empty() or not FileAccess.file_exists(folder.path_join("planting.json")): return
	grove = Grove.new()
	add_child(grove)
	if not grove.open(folder, {"near": 35.0, "mid": 190.0, "band": 7.0, "step": 1.5, "mid_shadows": false}):
		grove.free()
		return
	for name_: String in rows:
		if not grove.book.plants.has(name_): continue
		grove.plant(name_, PackedFloat32Array(rows[name_]))
		if trunks.has(name_): ground.add_posts(trunks[name_])
	grove.finish()
	for mat in grove.materials(): _bind(mat, look)
	grove.light(Vector3(.5,.55,.6))


## Daylight on a horizontal surface, in the light rig's display units.
func light(day: Vector3) -> void:
	if grove: grove.light(day)
	_glass.set_shader_parameter("night", 1.0 - smoothstep(.045, .20, day.dot(Vector3(.21, .72, .07))))


func _moor(boat: Dictionary) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = Sloop.build(boat.get("style", {}), _hull, _cloth)
	add_child(mesh)
	var p := Vector2(boat.at[0], boat.at[1])
	_boats.append({"model": mesh, "at": p, "yaw": boat.get("yaw", 0.0), "ride": FloatOn.new()})
	mesh.position = Vector3(p.x, land.water, p.y)


# The three long waves in sea.gdshader. The hull filters out small wind ripples.
func _wave(x: float, z: float, seconds: float) -> float:
	var way: Array = _swell.get("way", [1.0, 0.0])
	var t := Vector2(way[0], way[1]).normalized()
	var h := 0.0
	for i in 3:
		var axis := t if i == 0 else t.rotated((i - 1.5) * .76)
		var k: float = TAU / (_swell.get("length", 95.0) * (1.0 - .27 * i))
		var phase := k * axis.dot(Vector2(x, z)) - sqrt(9.81 * k) * seconds + i * 1.7
		h += sin(phase) * (.62 if i == 0 else .26)
	return h * _swell.get("swell", 1.2) * .5 * smoothstep(0.0, 3.0, land.water - land.height_at(x,z))


func _process(dt: float) -> void:
	if not land: return
	if not land.complete(): land.follow(to_global(_eye))
	if not sea: return
	sea.show_at(dt, to_global(_eye))
	for boat: Dictionary in _boats:
		boat.model.transform = boat.ride.ride(_wave, boat.at, boat.yaw, 0.0, land.water, sea.clock, dt)

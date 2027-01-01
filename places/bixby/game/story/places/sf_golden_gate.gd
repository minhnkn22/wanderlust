extends Node3D
## The Golden Gate Hotel, 775 Bush Street, San Francisco: the end of the trip. Its front as the laser survey, the city's outline and
## the hotel's own picture have it, a lobby with a desk and a fire, a stair, and one room with a bay over the street.
##
## The scene beside this is written by sources/venues/sf_golden_gate/make.py and carries what the story reads: `Floors`, `Solids`
## and `Anchors`, in the house's own metres: x east along Bush Street from its west wall, z south into the house from the face of
## its front, y up from the floor of the lobby. Mount it in the town res://data/story/sf_bush at `mount.at`, turned by `mount.yaw`,
## of data/story/sf_golden_gate/place.json. Everything hangs on the scene's own position.
##
## Floors and solids carry `storey` ([low, high], metres in the house): the room lies over the lobby, and a walker must be told
## which of the two is underfoot. Atum World's walking/ground.gd knows them from the copy that has `STOREYS`.
##
## The windows and the lamps come on by themselves when the sun is low. `lit(true)` or `lit(false)` holds them.
const Furnished := preload("res://addons/anka_world/interior/furnished.gd")
const Pictures := preload("res://addons/anka_world/pictures.gd")
## Paint and glass of row houses came to Atum World with this place. An engine without them shows the fronts plain.
const PAINTED := "res://addons/anka_world/architecture/painted.gd"
const Scanned := preload("res://addons/anka_world/environment/scanned.gd")
const SCANS := "res://assets/story/sf_bush/scans"
const DATA := "res://data/story/sf_golden_gate"
const WARM := Color(1.0, 0.8, 0.52)
## What each finish of the front is: colour, roughness, metal. I, from the hotel's picture of its front; the iron is white there.
const LOOKS := {
	"wall": [Color(0.86, 0.8, 0.62), 0.9, 0.0], "wall.side": [Color(0.74, 0.71, 0.64), 0.95, 0.0], "wall.inside": [Color(0.9, 0.82, 0.56), 0.9, 0.0],
	"trim": [Color(0.93, 0.89, 0.76), 0.8, 0.0], "band": [Color(0.07, 0.07, 0.08), 0.6, 0.0], "floor.inside": [Color(0.13, 0.15, 0.18), 0.95, 0.0],
	"window.frame": [Color(0.09, 0.09, 0.1), 0.5, 0.0], "window.room": [Color(0.06, 0.055, 0.05), 1.0, 0.0], "window.curtain": [Color(0.84, 0.81, 0.73), 0.95, 0.0],
	"door": [Color(0.16, 0.1, 0.07), 0.5, 0.0], "trim.dark": [Color(0.1, 0.07, 0.05), 0.5, 0.0], "brass": [Color(0.8, 0.62, 0.3), 0.3, 1.0],
	"porch": [Color(0.08, 0.08, 0.09), 0.55, 0.0], "porch.board": [Color(0.05, 0.05, 0.06), 0.6, 0.0], "roof.bay": [Color(0.1, 0.12, 0.17), 0.55, 0.0],
	"roof.flat": [Color(0.3, 0.3, 0.3), 0.95, 0.0], "iron": [Color(0.9, 0.88, 0.8), 0.6, 0.3], "iron.grate": [Color(0.82, 0.8, 0.73), 0.7, 0.3],
	"garage": [Color(0.3, 0.3, 0.32), 0.6, 0.0], "shop.frame": [Color(0.1, 0.1, 0.1), 0.5, 0.0],
	"pipe": [Color(0.36, 0.37, 0.37), 0.6, 0.5], "step": [Color(0.46, 0.44, 0.4), 0.7, 0.0],
	"pit.soil": [Color(0.16, 0.12, 0.09), 1.0, 0.0], "lamp.steel": [Color(0.42, 0.44, 0.45), 0.5, 0.6], "post.foot": [Color(0.2, 0.2, 0.2), 0.7, 0.3],
}

## Finishes whose colour is a picture that the models come without, as one tone each.
const TONES := {"joinery.dark": Color(0.3, 0.18, 0.11), "joinery.deep": Color(0.19, 0.115, 0.075), "timber.frame": Color(0.42, 0.27, 0.17), "accent.marble": Color(0.6, 0.36, 0.31),
	"accent.log": Color(0.33, 0.23, 0.15)}

## The pictures of this house, drawn by sources/venues/sf_golden_gate/art.py: finish, picture, and its tint. Without a tint the finish
## keeps its tone and the picture is only its figure.
const PICTURES := {"accent.carpet": ["carpet", Color.WHITE], "accent.wicker": ["cane", Color(0.93, 0.9, 0.84)], "accent.marble": ["marble", Color.WHITE],
	"textile.toile": ["toile", Color.WHITE], "joinery.dark": ["grain"], "joinery.deep": ["grain"], "timber.frame": ["grain"],
	"accent.print_a": ["print_a", Color.WHITE], "accent.print_b": ["print_b", Color.WHITE], "accent.print_c": ["print_c", Color.WHITE]}

## Which colour of a palette a finish takes: wall, trim, band, bay roof.
const PAINT := ["wall", "trim", "band", "roof.bay"]

const Grove := preload("res://addons/anka_world/planting/grove.gd")
const Parked := preload("res://addons/anka_world/streets/lot_cars.gd")
const PLANTS := "res://assets/story/sf_bush/plants"
const CARS := "res://assets/cars"
## Basis.looking_at turns -Z to where the nose should look. These models look along +Z: -1.
const NOSE := -1.0

var _looks := {}
## Paint and glass of the hotel and of the houses one walks up to: architecture/painted.gd.
var painted: RefCounted
var scans: RefCounted
var town: Node3D
## True once the neighbours' fronts and the street's trees, lamps and cars are there.
var around := false
## How long each of the two took, in milliseconds: for whoever measures.
var timing := {}
var grove: Node3D
var parked: Node3D
var _bulb: StandardMaterial3D
var _street_lamps: Array[OmniLight3D] = []
var _day_held := false
@onready var house := Node3D.new()
var place := {}
var plan := {}
var lobby: Node3D
var upper: Node3D
var _glass: StandardMaterial3D
var _lit: StandardMaterial3D
var _lamps: Array[OmniLight3D] = []
# What reaches somebody behind the desk on the sides that face +x, -x, +y, -y, +z and -z, for each unit of sky and of lamps: read off the baked light of the
# wall with the keys, the west wall, the top of the desk and what is under it. Their back has the light that the wall gives back.
const BY_THE_DESK := [
	[Vector3(0.017, 0.0136, 0.0085), Vector3(0.012, 0.0102, 0.0072), Vector3(0.014, 0.0119, 0.0084), Vector3(0.006, 0.0047, 0.0028), Vector3(0.007, 0.0055, 0.0032), Vector3(0.016, 0.0136, 0.0096)],
	[Vector3(0.080, 0.0650, 0.0420), Vector3(0.045, 0.0370, 0.0250), Vector3(0.150, 0.1290, 0.0980), Vector3(0.040, 0.0310, 0.0180), Vector3(0.022, 0.0165, 0.0095), Vector3(0.052, 0.0440, 0.0310)]]
# Who receives, in a build that has somebody for it (CAST.md). Otherwise the desk is as it was: a name and a key.
var staff: Node3D
var _met := 0.0
var _held := -1
var _on := false


func _ready() -> void:
	place = JSON.parse_string(FileAccess.get_file_as_string(DATA.path_join("place.json")))
	plan = place.plan
	house.name = "House"
	add_child(house)
	scans = Scanned.open(SCANS)
	painted = load(PAINTED).new() if ResourceLoader.exists(PAINTED) else null
	var stucco: Dictionary = scans.rows.get("white_stucco_02", {})
	var mean: Array = stucco.get("mean", [0.8, 0.8, 0.8])
	if painted: painted.setup(_picture(place.get("row", "") + ".png"), scans.surface("white_stucco_02", Color.WHITE, true) if not stucco.is_empty() else null, stucco.get("metres", [1.8])[0], Color(mean[0], mean[1], mean[2]), 0.8)
	lobby = _furnished("lobby", 0.0)
	upper = _furnished("upper", place.upper)
	_front()
	_words()
	get_tree().process_frame.connect(_around, CONNECT_ONE_SHOT)
	_lamp(Vector3(plan.front.door.x, 2.6, -0.5), 6.0, 1.2, 1)
	_lamp(Vector3(3.5, 2.9, 3.8), 7.0, 0.9, 2)
	_lamp(Vector3(1.9, 2.2, 6.0), 4.0, 0.7, 2)
	_lamp(Vector3(4.4, 2.6, 12.0), 6.0, 0.6, 2)
	_lamp(Vector3(4.8, place.upper + 2.4, 3.4), 6.0, 0.8, 2)
	_light(false)


func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if staff and camera: _mind_staff(_dt, camera.global_position)
	if grove and camera: grove.update(town.global_transform.affine_inverse() * camera.global_position)
	if parked and camera: parked.sync(town.global_transform.affine_inverse() * camera.global_position)
	if town and camera:
		# On the stair there is a wall on every side: the street is not drawn for an eye there.
		var eye: Vector3 = house.global_transform.affine_inverse() * camera.global_position
		var well: Array = plan.ground.stair
		var on_stair: bool = eye.x > well[0][0] and eye.x < well[1][0] and eye.z > well[0][1] + 0.3 and eye.z < well[1][1] and eye.y > -0.5 and eye.y < 8.0
		town.visible = not on_stair
		# From the street nobody sees into the room upstairs: its bay is glass that shows a room of its own. And from that room
		# nobody sees the lobby, nor from 60 m down the street. Each is some forty draws.
		var indoors: bool = eye.x > 0.0 and eye.x < plan.lot.width and eye.z > 0.0 and eye.z < plan.lot.depth
		var upstairs: bool = eye.y > float(place.upper) - 0.6
		if upper: upper.visible = on_stair or upstairs or (indoors and eye.z > well[0][1] - 2.0)
		if lobby: lobby.visible = on_stair or (not upstairs and Vector2(eye.x - plan.lot.width * 0.5, eye.z).length() < 60.0)
		# One whole car beside whoever walks by; from indoors the light copies do.
		if parked: parked.whole = 0 if indoors else 1
	var sun := _sun()
	if sun == null: return
	if grove and not _day_held: grove.light(Vector3(0.22, 0.27, 0.36) * smoothstep(-0.1, 0.25, sun.global_basis.z.y) + Vector3(sun.light_color.r, sun.light_color.g, sun.light_color.b) * sun.light_energy * 0.3 * float(sun.visible))
	var high := sun.global_basis.z.y
	var want := high < 0.12 or not sun.visible or sun.light_energy <= 0.0
	if _held >= 0: want = _held == 1
	if want != _on: _light(want)
	# The rooms' light is baked: the day through their windows, and their lamps, which burn all day in a house this deep.
	var day := smoothstep(-0.08, 0.3, high) * (1.0 if sun.visible else 0.0)
	if painted: painted.light(Color(0.16, 0.3, 0.62) * (0.02 + day), Color(0.66, 0.76, 0.9) * (0.02 + day), day, 0.9 if _on else 0.0)
	# After dark an eye opens to the lamps: they count for more.
	var sky := Color(0.95, 0.97, 1.0) * (0.08 + 4.2 * day)
	var lamps := Color(1.0, 0.93, 0.82) * lerpf(4.0, 1.7, day)
	for room in [lobby, upper]:
		if room: room.light(sky, lamps)
	if staff: staff.lit(Vector3(sky.r, sky.g, sky.b), Vector3(lamps.r, lamps.g, lamps.b))


## Who may come here: see story/cast.gd.
func close_ups() -> Dictionary: return {"hotel_staff": _receive}


# Behind the desk, with the face to the door, in the baked light of the lobby. The recording that looks round belongs to a busier place.
func _receive(one: Node3D) -> void:
	house.add_child(one)
	one.position = Vector3(place.anchors.staff[0], place.anchors.staff[1], place.anchors.staff[2])
	one.shadows(false)
	one.stands_in(BY_THE_DESK[0], BY_THE_DESK[1])
	one.habits = {"stand": 1}
	one.doing = "stand"   # instead of whatever had begun
	one.since = 0.0
	staff = one


# They greet who comes to the desk, and look after them for as long as they stand there.
func _mind_staff(dt: float, eye: Vector3) -> void:
	staff.visible = lobby == null or lobby.visible
	if not staff.visible: return
	var away := eye.distance_to(staff.global_position + Vector3.UP * 1.5)
	_met = _met + dt if away < 5.0 and staff.sees(eye) else 0.0
	staff.look(eye if _met > 0.25 else null)
	staff.mood = "friendly" if _met > 0.25 else "neutral"
	staff.speaking = 1.0 if away < 2.8 and _met < 3.0 and _met > 0.4 else 0.0
	staff.step(dt)


## Windows and lamps on or off, whatever the hour.
func lit(on: bool) -> void:
	_held = 1 if on else 0


## They follow the sun again.
func lit_by_sun() -> void:
	_held = -1


## A point of the house in the world.
func at(p: Vector3) -> Vector3:
	return house.global_transform * p


## The share of open daylight round a point of the world, for `rig.local_level`: the eye opens indoors.
func level(eye: Vector3) -> float:
	var p: Vector3 = house.global_transform.affine_inverse() * eye
	for box in place.inside:
		if p.x > box[0] and p.x < box[2] and p.z > box[1] and p.z < box[3]:
			# Just inside the door and at the windows there is more day than at the back.
			return lerpf(0.34, 0.16, clampf(p.z / 6.0, 0.0, 1.0))
	return 1.0


## The sun, also when it is down and the rig has hidden it: then it is the first such light there is.
func _sun() -> DirectionalLight3D:
	var first: DirectionalLight3D = null
	for node: DirectionalLight3D in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		if node.visible and node.light_energy > 0.0: return node
		if first == null: first = node
	return first


func _light(on: bool) -> void:
	_on = on
	for lamp in _lamps: lamp.visible = on or lamp.light_cull_mask == 2
	for lamp in _street_lamps: lamp.visible = on
	if _bulb: _bulb.emission_energy_multiplier = 3.0 if on else 0.0
	if _lit:
		# By day a window with a lamp behind it is a pane like the others.
		_lit.emission_energy_multiplier = 1.25 if on else 0.0
		_lit.albedo_color = Color(0.9, 0.78, 0.5) if on else Color(0.16, 0.19, 0.22)
		_lit.metallic = 0.0 if on else 0.6
		_lit.roughness = 0.2 if on else 0.06


func _lamp(p: Vector3, reach: float, energy: float, layer: int) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = p
	lamp.omni_range = reach
	lamp.light_energy = energy
	lamp.light_color = WARM
	lamp.shadow_enabled = false
	lamp.light_cull_mask = layer
	house.add_child(lamp)
	_lamps.append(lamp)


## The gilt frame over the bed holds the guest's print. The lobby has a
## second copy of the original painting and keeps it.
func hang_print(photo: Texture2D) -> bool:
	if not upper or not photo: return false
	for node: MeshInstance3D in upper.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			if node.mesh.surface_get_material(i).resource_name != "accent.print_b": continue
			var material := node.get_active_material(i) as ShaderMaterial
			if not material: continue
			material.set_shader_parameter("picture", photo)
			return true
	return false


func _furnished(name: String, up: float) -> Node3D:
	var made: Node3D = Furnished.new()
	made.name = name.capitalize()
	made.position.y = up
	house.add_child(made)
	if not made.open(DATA.path_join(name + ".json")):
		made.queue_free()
		return null
	for node: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		# The stair's room has no ceiling and the well over it no floor: the flight goes up through both.
		var kept := ArrayMesh.new()
		var over := []
		for i in node.mesh.get_surface_count():
			var plain: Material = node.mesh.surface_get_material(i)
			if plain.resource_name == "accent.void": continue
			kept.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, node.mesh.surface_get_arrays(i))
			kept.surface_set_material(kept.get_surface_count() - 1, plain)
			over.append(node.get_surface_override_material(i))
		if kept.get_surface_count() < node.mesh.get_surface_count():
			node.mesh = kept
			for i in over.size(): node.set_surface_override_material(i, over[i])
		# Wood and stone come without their colour: here it is as one tone.
		for i in node.mesh.get_surface_count():
			var finish: String = node.mesh.surface_get_material(i).resource_name
			var m: Material = node.get_active_material(i)
			if TONES.has(finish):
				if m is ShaderMaterial: m.set_shader_parameter("tint", TONES[finish])
				elif m is BaseMaterial3D: m.albedo_color = TONES[finish]
			var wood: Dictionary = scans.rows.get("walnut_veneer", {})
			if TONES.has(finish) and PICTURES.get(finish, [""])[0] == "grain" and m is ShaderMaterial and not wood.is_empty():
				# Wood is a scanned veneer under its own tone: the tone divided by the scan's mean colour.
				var tone: Color = TONES[finish].srgb_to_linear()
				m.set_shader_parameter("picture", scans.picture("walnut_veneer", "diff"))
				m.set_shader_parameter("tint", Color(tone.r / wood.mean[0], tone.g / wood.mean[1], tone.b / wood.mean[2]).linear_to_srgb())
				continue
			if PICTURES.has(finish) and m is ShaderMaterial:
				var drawn: Array = PICTURES[finish]
				var picture := _picture(DATA.path_join("pictures/%s.png" % drawn[0]))
				if picture == null: continue
				m.set_shader_parameter("picture", picture)
				if drawn.size() > 1: m.set_shader_parameter("tint", drawn[1])
		node.layers = 2
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made


## The street front, the sides and the roof: one mesh by finish, from tools/houses/terrace.py.
func _front() -> void:
	var scene := _model(FileAccess.get_file_as_bytes(DATA.path_join("front.glb.bin")), "Front")
	if scene == null: return
	house.add_child(scene)
	_dress(scene, {})
	if painted: painted.dress(scene, {"paint": painted.wall, "window": painted.glass})


## The neighbours' fronts along the street, from tools/houses/row.py: written in the town's metres, so they are set back by where this
## scene stands in the town. `colours` are wall, trim, band and bay roof of each palette.
func _row() -> void:
	var path: String = place.get("row", "")
	if path == "" or not FileAccess.file_exists(path + ".glb.gz.bin"): return
	var scene := _model(FileAccess.get_file_as_bytes(path + ".glb.gz.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP), "Row")
	if scene == null: return
	_town().add_child(scene)
	# Everything painted is one finish that points into a small picture of the palettes.
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = _picture(path + ".png")
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	paint.roughness = 0.88
	_looks["paint"] = paint
	_dress(scene, {})
	# The houses one walks up to are another mesh: their paint knows stucco from boards, and there are rooms behind their glass.
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if node.name == "near" and painted: painted.dress(node, {"paint": painted.wall, "window": painted.glass})
		elif node.name != "near": node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The neighbours and the street come one picture after the house and one after the other, so that no picture waits for all three.
func _around() -> void:
	var began := Time.get_ticks_msec()
	_row()
	timing["row_ms"] = Time.get_ticks_msec() - began
	get_tree().process_frame.connect(_finish_around, CONNECT_ONE_SHOT)


func _finish_around() -> void:
	var began := Time.get_ticks_msec()
	_street()
	timing["street_ms"] = Time.get_ticks_msec() - began
	_light(_on)
	around = true


## A node in which the town's own metres hold, wherever the story has set this scene down.
func _town() -> Node3D:
	if town == null:
		town = Node3D.new()
		town.name = "Town"
		var at: Array = place.mount.at
		town.transform = Transform3D(Basis(Vector3.UP, place.mount.yaw), Vector3(at[0], at[1], at[2])).affine_inverse()
		add_child(town)
	return town


## What stands in the street, from sources/streets/sf_bush/dress.py: the city's trees in their pits, lamps on masts, cars along both kerbs.
func _street() -> void:
	var path: String = place.get("town", "").path_join("dress")
	if not FileAccess.file_exists(path + ".json"): return
	var dress: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	var scene := _model(FileAccess.get_file_as_bytes(path + ".glb.gz.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP), "Dress")
	if scene:
		_town().add_child(scene)
		_bulb = StandardMaterial3D.new()
		_bulb.albedo_color = Color(0.8, 0.8, 0.78)
		_bulb.emission_enabled = true
		_bulb.emission = Color(1.0, 0.9, 0.72)
		_bulb.emission_energy_multiplier = 3.0 if _on else 0.0
		_looks["lamp.glass"] = _bulb
		# Mended asphalt and driveways lie on scans, under the tone their points carry.
		for row: Array in [["asphalt", "asphalt_04", Color(0.6, 0.6, 0.62)], ["concrete", "concrete_floor_worn_001", Color(2.9, 2.8, 2.7)]]:
			var laid: StandardMaterial3D = scans.surface(row[1], row[2], false).duplicate() if scans.rows.has(row[1]) else StandardMaterial3D.new()
			laid.vertex_color_use_as_albedo = true
			laid.vertex_color_is_srgb = true
			_looks[row[0]] = laid
		_dress(scene, {})
		for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false): node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A light under each lamp near the house: further ones are seen as their glass alone.
	var here := Vector3(place.mount.at[0], place.mount.at[1], place.mount.at[2])
	for at: Array in dress.get("lamps", []):
		var p := Vector3(at[0], at[1], at[2])
		if p.distance_to(here) > 75.0: continue
		var lamp := OmniLight3D.new()
		lamp.position = p - Vector3(0, 0.4, 0)
		lamp.omni_range = 26.0
		lamp.omni_attenuation = 1.0
		lamp.light_energy = 4.5
		lamp.light_color = Color(1.0, 0.86, 0.66)
		lamp.shadow_enabled = false
		lamp.light_cull_mask = 1
		_town().add_child(lamp)
		_street_lamps.append(lamp)
	if FileAccess.file_exists(PLANTS.path_join("planting.json")):
		grove = Grove.new()
		grove.name = "Trees"
		_town().add_child(grove)
		if grove.open(PLANTS, {"near": 45.0, "mid": 400.0, "band": 8.0, "step": 1.5, "breeze": 0.05, "mid_shadows": false}):
			var rows := {}
			for row: Array in dress.get("trees", []):
				if not rows.has(row[0]): rows[row[0]] = PackedFloat32Array()
				rows[row[0]].append_array([row[1], row[2], row[3], row[4], row[5]])
			for kind: String in rows: grove.plant(kind, rows[kind])
			grove.finish()
			grove.light(Vector3(0.5, 0.55, 0.6))
		else:
			grove.queue_free()
			grove = null
	var cars: Array = dress.get("cars", [])
	if cars.is_empty(): return
	# Whole cars beside whoever walks by, light copies further off: streets/lot_cars.gd.
	parked = Parked.new()
	parked.name = "Parked"
	parked.near = 14.0
	parked.whole = 1
	# With a tenth of its triangles the Porsche loses its glass and wheels, which one still sees at 40 m.
	parked.plain = 90.0
	_town().add_child(parked)
	var rows := []
	var kinds := []
	for row: Dictionary in cars:
		var folder := CARS.path_join(row.car)
		if not FileAccess.file_exists(folder.path_join("sheet.json")): continue
		# The car's nose looks along the street and rises with it.
		var nose := Vector3(row.heading[0], row.slope, row.heading[1]).normalized()
		rows.append({"at": Transform3D(Basis.looking_at(nose * NOSE, Vector3.UP), Vector3(row.at[0], row.at[1], row.at[2])), "model": kinds.size()})
		kinds.append({"folder": folder, "paint": row.paint})
	parked.setup(rows, kinds)


## The light on level ground, as lighting/light_rig.gd has it. Without it the trees read it off the sun.
func daylight(day: Vector3) -> void:
	_day_held = true
	if grove: grove.light(day)


func _picture(path: String) -> Texture2D:
	if ResourceLoader.exists(path): return load(path)
	return Pictures.load_texture(path, false)


func _model(bytes: PackedByteArray, name: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if bytes.is_empty() or doc.append_from_buffer(bytes, "", state) != OK:
		push_error("%s cannot be read" % name)
		return null
	var scene := doc.generate_scene(state)
	scene.name = name
	return scene


## Every finish of a front gets its look. One that is named after a palette ("wall@rose") takes its colour from there.
func _dress(scene: Node3D, colours: Dictionary) -> void:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.1, 0.13, 0.16)
		_glass.roughness = 0.06
		_glass.metallic = 0.6
		_lit = StandardMaterial3D.new()
		_lit.roughness = 0.2
		_lit.emission_enabled = true
		_lit.emission = WARM
		_lit.emission_energy_multiplier = 1.25 if _on else 0.0
		for k in ["window.pane", "window.lit", "door.glass"]: _looks[k] = _glass if k != "window.lit" else _lit
	if not _looks.has("plain"):
		# Everything of one plain colour is one surface whose points carry it.
		var flat := StandardMaterial3D.new()
		flat.vertex_color_use_as_albedo = true
		flat.vertex_color_is_srgb = true
		flat.roughness = 0.7
		_looks["plain"] = flat
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null: continue
		for i in node.mesh.get_surface_count():
			var finish: String = node.mesh.surface_get_material(i).resource_name
			if not _looks.has(finish):
				var part := finish.get_slice("@", 0)
				var look: Array = LOOKS.get(part, [Color(0.7, 0.7, 0.7), 0.8, 0.0])
				var m := StandardMaterial3D.new()
				m.albedo_color = look[0]
				m.roughness = look[1]
				m.metallic = look[2]
				var tones: Array = colours.get(finish.get_slice("@", 1), [])
				var k := PAINT.find(part)
				if k >= 0 and tones.size() == 4: m.albedo_color = Color.html(tones[k])
				if part == "window.curtain" or part.begins_with("iron"): m.cull_mode = BaseMaterial3D.CULL_DISABLED
				_looks[finish] = m
			node.set_surface_override_material(i, _looks[finish])


## The name over the door and down the corner: our own lettering, no mark of the house's.
func _words() -> void:
	var marks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA.path_join("front.json")))
	var board: Array = marks.get("porch", [plan.front.door.x, 3.06, -1.0])
	_label("GOLDEN GATE HOTEL", Vector3(board[0], board[1], board[2] - 0.012), PI, 0.13, Color(0.93, 0.8, 0.45))
	_label("775", Vector3(board[0], board[1] + 0.42, board[2] - 0.05), PI, 0.16, Color(0.93, 0.8, 0.45))
	# A blade down the east corner, read from up and down the street.
	var x: float = plan.lot.width - 0.08
	var blade := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.1, 4.2, 0.62)
	blade.mesh = box
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.06, 0.07, 0.09)
	dark.roughness = 0.5
	blade.material_override = dark
	blade.position = Vector3(x, 7.6, -0.6)
	house.add_child(blade)
	var letters := "HOTEL"
	for i in letters.length():
		for side in [-1.0, 1.0]:
			_label(letters[i], Vector3(x + side * 0.052, 9.1 - i * 0.74, -0.6), side * PI / 2.0, 0.5, Color(0.95, 0.84, 0.5))


func _label(text: String, p: Vector3, turn: float, size: float, colour: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = size / 96.0
	label.outline_size = 0
	label.modulate = colour
	label.shaded = false
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.position = p
	label.rotation.y = turn
	house.add_child(label)

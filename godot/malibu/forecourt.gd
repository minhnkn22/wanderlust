extends Node3D
# The pumps and charging posts of every station, all Atum World's. What stands where is godot/regions/malibu_forecourt/forecourt.json.
const Fixture := preload("res://addons/anka_world/props/fixture.gd")
const DATA := "res://data/forecourt/"
var things: Array = []
# Half of one charger's plinth and its height, as godot/export.mjs has it.
var plinth := Vector3(0.59, 0.21, 0.31)
var _night := -1.0
var _rain := -1.0


## `scenery` tells the light and the ground about them, so this comes before the first scenery.stream.
func setup(scenery, stations: Array) -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + "forecourt.json"))
	var pictures := {}
	for id in plan.pictures: pictures[id] = _pictures(DATA + id)
	for station in stations:
		var place := Transform3D(Basis(Vector3.UP, station.angle), scenery.vector(station.position))
		for row in plan.things:
			var thing := Fixture.new()
			thing.name = row.id
			thing.set_meta("kind_of", row.kind)
			add_child(thing)
			thing.transform = place * Transform3D(Basis(Vector3.UP, deg_to_rad(row.turn)), scenery.vector(row.at))
			thing.open(DATA + row.kind, {"without": row.get("without", []), "pictures": pictures.get(row.get("pictures"), {})})
			things.append(thing)
			var low: Vector3 = scenery.vector(thing.sheet.solid[0])
			scenery.stand(AABB(low, scenery.vector(thing.sheet.solid[1]) - low), thing.transform, Color(0.45, 0.43, 0.4))


func _pictures(folder: String) -> Dictionary:
	var out := {}
	for finish in ["face", "crown", "panel"]:
		var image := Image.new()
		var error := image.load_webp_from_buffer(FileAccess.get_file_as_bytes(folder.path_join(finish + ".webp.bin")))
		assert(error == OK, "No picture in " + folder)
		image.generate_mipmaps()
		out[finish] = ImageTexture.create_from_image(image)
	return out


## The charging post nearest to a point.
func post(near: Vector3) -> Fixture:
	var best: Fixture = null
	for thing in things:
		if thing.get_meta("kind_of") != "charging_post": continue
		if best == null or thing.position.distance_squared_to(near) < best.position.distance_squared_to(near): best = thing
	return best


## How high the ground is under a point near a charging post, for cable.gd: its plinth, the lining of its opening, or the paving.
func ground(near: Fixture) -> Callable:
	var into := near.transform.affine_inverse()
	var top := near.position.y
	var sill: Vector3 = near.spot("sill")
	return func(p: Vector3) -> float:
		var q := (into * p).abs()
		if q.x < 0.25 and q.z < -sill.z: return top + sill.y
		return top if q.x < plinth.x and q.z < plinth.z else top - plinth.y


## `busy` is the post whose cable is at the car, drawn by lead.gd.
func sync(night: float, rain: float, busy) -> void:
	var dusk := absf(night - _night) > 0.004
	var wetter := absf(rain - _rain) > 0.004
	for thing in things:
		if thing.get_meta("kind_of") == "charging_post":
			for part in ["lead", "plug"]: thing.part(part, thing != busy)
		if wetter: thing.body.weather(rain)
		if dusk: thing.light(night)
	if dusk: _night = night
	if wetter: _rain = rain

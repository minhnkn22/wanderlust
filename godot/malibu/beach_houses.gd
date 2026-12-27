extends Node3D
# The houses on one side of the highway, by the beach or up the hill: Atum World's fronts, on bodies that a laser survey measured. What is measured and what is
# guessed about them is in regions/malibu_fronts and regions/malibu_hillside, docs/godot-beach-houses.md and docs/godot-hillside.md. road.gd has their walls. Absent records leave it empty.
const Fronts := preload("res://addons/anka_world/fronts/fronts.gd")
const Glow := preload("res://addons/anka_world/fronts/glow.gd")
const EntryLights := preload("res://addons/anka_world/architecture/entry_lights.gd")
const Pictures := preload("res://addons/anka_world/pictures.gd")

# The scans as godot/fixtures/walls keeps them.
class Scans extends RefCounted:
	var folder := ""
	func file(name: String, part: String) -> String: return "%s/%s/%s_%s.bin" % [folder, name, name, part]
	func has(name: String) -> bool: return FileAccess.file_exists(file(name, "diff")) and FileAccess.file_exists(file(name, "nor_gl"))
	func image(name: String, part: String) -> Image: return Pictures.load_image(file(name, part))
	func _picture(name: String, part: String) -> Texture2D: return Pictures.load_texture(file(name, part))

# Where its records are.
var data := "res://data/fronts"
var fronts: Fronts
var glow: Glow
var houses := 0
var lamps := []
var _fitting: ShaderMaterial
var _dusk := [0.25, 0.7]
var _light := Vector4(-1, -1, -1, -1)
var _wet := -1.0


func setup(landscape, lights: Dictionary, economy := false) -> bool:
	if not FileAccess.file_exists(data + "/index.json"): return false
	var styles = JSON.parse_string(FileAccess.get_file_as_string(data + "/styles.json"))
	var said = JSON.parse_string(FileAccess.get_file_as_string(data + "/houses.json"))
	if not styles is Dictionary or not said is Dictionary: return false
	fronts = Fronts.new()
	fronts.name = "Fronts"
	fronts.near = 45.0 if economy else 90.0
	fronts.shade = 25.0 if economy else 60.0
	fronts.together = true
	add_child(fronts)
	var scans := Scans.new()
	scans.folder = "res://data/walls"
	if not fronts.setup(styles, data, scans if DisplayServer.get_name() != "headless" else null): return false
	fronts.boxes()
	fronts.rooms(1.0, Vector3(0.72, 0.24, 0.04), 0.0, 1.0)
	houses = said.houses.size()
	if not economy:
		glow = Glow.new()
		add_child(glow)
		# A shop's window is a hundred times as bright as the road by night. Drawn so it would be a white hole, so it is drawn darker than what it throws.
		glow.strength = 6.0
		glow.setup(fronts)
	# Names over the shops, all of them invented: regions/malibu_shops.
	if styles.get("signs"): fronts.signs(styles.signs, Fronts.Boards.fonts("res://data/shops"))
	if lights: _lamps(lights)
	if landscape:
		for mat in fronts.materials(): landscape.bind(mat)
		_stand(said, landscape)
	return true


# A light over the doors at the street, as the houses across it have.
func _lamps(style: Dictionary) -> void:
	var by := {}
	for door in JSON.parse_string(FileAccess.get_file_as_string(data + "/doors.json")):
		var key := floori(door.at[0] / 96.0)
		if not by.has(key): by[key] = []
		by[key].append(door)
	var fitting := ShaderMaterial.new()
	fitting.shader = load("res://addons/anka_world/architecture/fitting.gdshader")
	fitting.set_shader_parameter("glow", Color.html(style.color))
	fitting.set_shader_parameter("power", style.glow)
	_fitting = fitting
	_dusk = style.dusk
	for key in by:
		var lights := EntryLights.new()
		add_child(lights)
		lights.setup(by[key], style, fitting)
		lamps.append(lights)


# What shades the ground around it: a plain box for every part of a house, thirty-two metres of the row at a time.
func _stand(said: Dictionary, landscape) -> void:
	var by := {}
	for one in said.houses:
		var at := Transform3D(Basis(Vector3.UP, one.yaw), Vector3(one.at[0], one.get("base", 0.0), one.at[1]))
		var key := floori(one.at[0] / 32.0)
		if not by.has(key): by[key] = SurfaceTool.new(); by[key].begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in one.parts:
			var box := BoxMesh.new()
			var b: Array = part.box
			var high: float = part.eave + part.rise * 0.5
			# A step inside the walls. The field is a raster, and a wall that stands askew to it would read its own house in steps, as dark streaks.
			var foot: float = 0.6 + one.get("deep", 0.0)
			box.size = Vector3(maxf(b[2] - b[0] - 0.8, 0.5), high + foot, maxf(b[3] - b[1] - 0.8, 0.5))
			by[key].append_from(box, 0, at.translated_local(Vector3((b[0] + b[2]) * 0.5, (high - foot) * 0.5, (b[1] + b[3]) * 0.5)))
	for key in by: landscape.add_mesh(by[key].commit(), Transform3D.IDENTITY, landscape.STRUCTURE)


# Each frame. `night` from 0 by day to 1.
func sync(eye: Vector3, rig, night: float, rain: float, cut := false) -> void:
	if cut: fronts.fill(eye)
	else: fronts.follow(eye)
	var outside: Vector3 = rig.sky_light() + rig.sun_light() * 0.25
	var now := Vector4(snappedf(outside.x + outside.y + outside.z, 0.01), snappedf(rig.sun_direction.x, 0.004), snappedf(rig.sun_direction.y, 0.004), snappedf(night, 0.01))
	if now != _light:
		_light = now
		fronts.light(outside, rig.sun_direction, 0.55 * night, smoothstep(0.4, 0.9, night))
		if _fitting: _fitting.set_shader_parameter("night", smoothstep(_dusk[0], _dusk[1], _light.w))
		for row in lamps: row.set_night(_light.w)
	if glow: glow.follow(eye, cut)
	if not is_equal_approx(rain, _wet):
		_wet = rain
		fronts.tell("anka_front_wet", rain)


func counts() -> Dictionary:
	return fronts.counted.merged({"houses": houses, "sections": fronts.index.get("sections", []).size()})

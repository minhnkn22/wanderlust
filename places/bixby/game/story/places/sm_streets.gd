extends Node3D
## The streets of Santa Monica between Dewey Street and Berkeley Street: what is drawn on the town that tools/streets built, beyond its plain colours. The scene mounts it like any other place ("extras" in journey.json), and it finds the
## town beside it. Nothing here is walked on or run into: that stays with the town, whose outlines are those of the houses.
const Sheet := preload("res://addons/anka_world/streets/sheet.gd")
const Fronts := preload("res://addons/anka_world/fronts/fronts.gd")
const DEWEY := "res://data/story/sm_dewey/"
const HERE := "res://data/story/sm_streets/"
const HOUSES := "res://data/story/sm_houses"

var sheet: Sheet
var houses: Fronts
var _rig: Node
var _lit := Vector3.INF
var _hour := 9.0
var _rehearsed := false


## What fronts.gd asks for the pictures of roofs: those that the guest room's block brings anyway.
class Scans extends RefCounted:
	const FILES := {"shingle": ["shingle.jpg", "shingle_n.png"]}

	func has(name: String) -> bool: return FILES.has(name)

	func image(name: String, part: String) -> Image:
		var texture: Texture2D = load(DEWEY + FILES[name][0 if part == "diff" else 1])
		return texture.get_image()


func _ready() -> void:
	var story := get_parent()
	if "town" in story and story.town: dress(story.town)


## For anybody who has a town and no story.
func dress(town) -> void:
	sheet = Sheet.new()
	# Between two directions the line is yellow in this country.
	sheet.tints = {"line_centre": Sheet.TINTS.line_yellow}
	# The scans are those of the block round the guest room, so that nobody sees where one ground ends and the other begins.
	sheet.dress(town, {"grain": load(DEWEY + "grit.jpg"), "relief": load(DEWEY + "grit_n.png"), "slab": load(DEWEY + "walk.jpg"), "cracks": load(HERE + "cracks.png"), "means": Vector3(.176, .295, .5)})
	if not FileAccess.file_exists(HOUSES + "/index.json"): return
	houses = Fronts.new()
	houses.together = true
	houses.near = 60.0
	houses.shade = 45.0
	houses.plain = true
	add_child(houses)
	if not houses.setup(JSON.parse_string(FileAccess.get_file_as_string(HOUSES + "/styles.json")), HOUSES, Scans.new() if DisplayServer.get_name() != "headless" else null):
		houses.queue_free()
		houses = null
		return
	houses.boxes()
	houses.lie()


func set_hour(h: float) -> void:
	_hour = h
	_lit = Vector3.INF


func lit_by(rig: Node) -> void:
	_rig = rig
	_lit = Vector3.INF


## Everything near, before anybody sees it.
func arrive() -> void:
	var camera := get_viewport().get_camera_3d()
	if houses == null or camera == null: return
	houses.fill(to_local(camera.global_position))
	if not _rehearsed: houses.rehearse(to_local(camera.global_position))
	_rehearsed = true


func _process(_dt: float) -> void:
	if houses == null: return
	var camera := get_viewport().get_camera_3d()
	if camera: houses.follow(to_local(camera.global_position))
	if _rig and _lit.distance_squared_to(_rig.sun_direction) > .00002:
		_lit = _rig.sun_direction
		houses.light(_rig.sky_light() + _rig.sun_light() * .25, _lit, .55 * (1.0 - smoothstep(-.06, .12, _lit.y)) + .04, 1.0 - smoothstep(-.06, .04, _lit.y))

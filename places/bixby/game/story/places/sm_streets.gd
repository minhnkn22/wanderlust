extends Node3D
## The streets of Santa Monica between Dewey Street and Berkeley Street: what is drawn on the town that tools/streets built, beyond its plain colours. The scene mounts it like any other place ("extras" in journey.json), and it finds the
## town beside it. Nothing here is walked on or run into: that stays with the town.
const Sheet := preload("res://addons/anka_world/streets/sheet.gd")
const DEWEY := "res://data/story/sm_dewey/"
const HERE := "res://data/story/sm_streets/"

var sheet: Sheet


func _ready() -> void:
	var story := get_parent()
	if "town" in story and story.town: dress(story.town)


## For anybody who has a town and no story.
func dress(town) -> void:
	sheet = Sheet.new()
	# The scans are those of the block round the guest room, so that nobody sees where one ground ends and the other begins.
	sheet.dress(town, {"grain": load(DEWEY + "grit.jpg"), "relief": load(DEWEY + "grit_n.png"), "slab": load(DEWEY + "walk.jpg"), "cracks": load(HERE + "cracks.png"), "means": Vector3(.176, .295, .5)})

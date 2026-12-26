extends "lot.gd"
# The yards and car parks between the highway and its shops on the hill side, and who stands in them. Their measures are godot/regions/malibu_yards.
# How far behind its own edge the pavement stops a walker: see road.gd.
const SEAM := 0.15


func _init():
	data = "res://data/yards.json"
	side = 1.0
	# By eye off the photograph, on a Thursday in May about noon: every second or third place is taken.
	full = 0.42
	dice = 23
	reach = 700.0


# Light and colour against the lanes of the road, off the photograph of 12 May 2022: the middle of what lies in the sun, without cars, paint and trees. yards.json says how each yard differs from them.
const SHARES := {"asphalt": Color(1.12, 1.11, 1.13), "concrete": Color(1.75, 1.66, 1.63), "paving": Color(1.8, 1.65, 1.57), "pavers": Color(1.59, 1.38, 1.3), "gravel": Color(1.91, 1.76, 1.69), "wall": Color(1.75, 1.66, 1.63)}


func _finishes(tar: Dictionary, slab: Dictionary, _shade: Callable) -> Dictionary:
	var made := {}
	for finish in SHARES:
		var soft: bool = finish in ["asphalt", "gravel"]
		made[finish] = {"colour": shaded(SHARES[finish]), "scan": tar if soft else slab, "strength": 0.8}
	made.concrete.joints = Vector2(4.5, 4.5)
	made.paving.joints = Vector2(1.5, 1.5)
	made.pavers.joints = Vector2(0.6, 0.6)
	return made


# Where a way in goes over the pavement kerb.gd has drawn it already, lowered.
func draw() -> void:
	super.draw()
	for node in _drawn.filter(func(one): return String(one.name).begins_with("ground_apron")):
		_drawn.erase(node)
		remove_child(node)
		node.queue_free()


func setup(scenery, traffic: Array, plates: Dictionary) -> void:
	super.setup(scenery, traffic, plates)
	standing.reach = 320.0
	standing.plain = 60.0
	for node in get_children():
		if String(node.name).begins_with("face"): node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func allows(at: Vector3, r: float, along: Transform3D, previous := Vector3.INF) -> int:
	if r > 0.5: return super.allows(at, r, along, previous)
	var u := (at * along).x
	# The pavement ends a little before the first yard begins, for the road knows nothing of what is behind it.
	var stands := at
	if u < edge + SEAM and u > edge - r - SEAM: stands += along.basis.x * (edge + SEAM - u)
	if not walks(stands.x, stands.z): return UNKNOWN
	if standing and standing.blocked(at, r, previous): return CLOSED
	# Off the houses, the low walls and the trees.
	for i in 12:
		var rim := at + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 12.0) * r
		if (rim * along).x > edge + SEAM and not walks(rim.x, rim.z): return CLOSED
	return OPEN

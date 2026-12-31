extends SceneTree
## Malibu Pier on the drawn section it belongs to: who gets it, what one stands on, what stops feet and wheels, and that it goes with its stretch.
##     godot --headless --path game --script ../tests/malibu_landing.gd
## sources/through/malibu_landing/check.py asks much of this without an engine.
const Road := preload("res://addons/anka_world/onward/profile_road.gd")
const Landing := preload("res://story/places/malibu_landing.gd")
const SOUTH := "res://data/through/south"
const STEP := 0.2
const RADIUS := 0.184
var failed := 0
var checks := 0


func need(ok: bool, what: String) -> void:
	checks += 1
	if ok: return
	failed += 1
	push_error(what)


func _initialize() -> void: run.call_deferred()


func bring(road: Node3D, id: String, at: Vector3) -> Node3D:
	need(road.start(id, at, 0.0), "Cannot open " + id)
	return road.here


func run() -> void:
	var told := Landing.place()
	var road := Road.new()
	road.options = {"side": "right", "speed": 24.6, "water": "O"}
	root.add_child(road)
	need(road.open(SOUTH.path_join("index.json"), SOUTH), "No southern road")
	var other := bring(road, "south_003", Vector3.ZERO)
	need(not Landing.stands_on(other), "A neighbour claims the pier")
	var refused := Landing.new()
	need(not refused.setup(other), "A pier on the wrong stretch")
	var part := bring(road, told.stretch, Vector3.ZERO)
	need(Landing.stands_on(part), "The pier does not know its stretch")
	var pier := Landing.new()
	if not pier.setup(part):
		need(false, "No pier")
		road.free()
		quit(1)
		return
	need(pier.get_parent() == part and not Landing.stands_on(part), "It could be hung twice")
	var second := Landing.new()
	need(not second.setup(part), "Two piers")
	pier.all()
	await process_frame
	await process_frame
	need(pier.whole and not is_instance_valid(second) and not is_instance_valid(refused), "Piers that were refused are still there")
	for id: String in part.scene.blocks:
		need(not pier._in(told.clear, part.scene.blocks[id].at), "Duplicate building " + id)
	for name in ["landing", "landing_far", "span", "span_far", "head", "head_far", "Forecourt", "Palms_fan", "Palms_date"]:
		need(pier.get_node_or_null(name) != null, "No " + name)
	var footing: RefCounted = part.town.footing
	var frame := Landing.frame(part)
	var at := func(u: float, v: float) -> Vector3:
		var p: Vector3 = frame * Vector3(u, 0.0, v)
		var y: float = footing.floor_height_at(p)
		return Vector3(p.x, y, p.z)
	# From the highway, between the posts, to the end.
	var from: Vector3 = at.call(0.0, -14.0)
	var v := -14.0
	while v < 221.0:
		v = minf(v + 0.35, 221.0)
		var to: Vector3 = at.call(0.0, v)
		need(is_finite(to.y) and footing.opens(from, to, RADIUS, STEP), "The way ends at %.1f, %s to %s" % [v, from, to])
		from = to
	need(absf(from.y - told.deck) < 0.001, "Not on the planks at the end")
	# The drawn forecourt is the one underfoot.
	for u in [-15.0, -7.5, 0.4, 9.0, 15.0]:
		var p: Vector3 = at.call(u, -8.4)
		need(is_finite(p.y) and absf(p.y - told.deck) < 0.4, "Forecourt %s" % p)
	# Rails, houses and posts.
	for row in [[5.0, 100.0, 7.0, 100.0], [-5.0, 60.5, -7.0, 60.5], [0.0, 221.0, 0.0, 223.5], [15.2, 10.0, 17.2, 10.0], [-3.0, 8.0, -9.0, 8.0], [0.8, -9.0, 0.8, -5.6]]:
		var a: Vector3 = at.call(row[0], row[1])
		var b: Vector3 = frame * Vector3(row[2], 0.0, row[3])
		need(is_finite(a.y) and not footing.opens(a, Vector3(b.x, a.y, b.z), RADIUS, STEP), "Nothing stops %s" % [row])
	# Under the walk one stands on the sand.
	var sand: Vector3 = frame * Vector3(0.0, 0.0, 34.0)
	sand.y = part.scene.terrain_height(sand.x, sand.z)
	need(absf(footing.floor_height_at(sand) - sand.y) < 0.01, "The sand under the planks is at %s, not %s" % [footing.floor_height_at(sand), sand.y])
	# A car may stop on the forecourt's edge and never drives out to sea.
	for u in range(-14, 15):
		var way := frame.basis * Basis(Vector3.UP, PI)
		var p: Vector3 = at.call(float(u), -6.0)
		need(not footing.body_clear(Transform3D(way, p), Vector2(0.95, 2.2)), "A car stands on the planks at %d" % u)
	pier.light(1.0)
	need(pier.get_children().filter(func(n): return n is OmniLight3D and n.visible).size() == 3, "Its lamps stay dark")
	pier.light(0.0)
	need(pier.get_children().filter(func(n): return n is OmniLight3D and n.visible).is_empty(), "Its lamps burn by day")
	# It goes with its stretch, and the next copy gets another.
	bring(road, "south_008", Vector3.ZERO)
	await process_frame
	await process_frame
	need(not is_instance_valid(pier), "The pier outlives its stretch")
	part = bring(road, told.stretch, Vector3.ZERO)
	need(Landing.stands_on(part), "No second pier after the first")
	need(Landing.new().setup(part), "No second pier")
	# Left before it is built.
	bring(road, "south_008", Vector3.ZERO)
	await process_frame
	await process_frame
	road.queue_free()
	await process_frame
	print("MALIBU LANDING OK %d checks" % checks if failed == 0 else "MALIBU LANDING FAILED %d of %d" % [failed, checks])
	quit(mini(failed, 1))

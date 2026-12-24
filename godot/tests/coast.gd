extends SceneTree
const Relief := preload("res://addons/anka_world/shore/sand_relief.gd")
# Malibu's adapter for the Atum World shore without a GPU: its levels agree
# with the sea the ground shader draws, the ways onto the sand come out of
# a route wherever it runs, its probes find dry and damp sand on a beach
# profile moved and steepened, its layers are valid and sorted by height,
# and the dry and damp diagnostic measures what it says.
#   godot --headless --path <project> --script coast.gd
const Strand := preload("res://addons/anka_world/shore/strand.gd")
var failed := false


func check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)


# A beach: flat at `back` above still water to `crest` metres from the
# road, then falling `slope` in one to the sea.
func profile(crest: float, back: float, slope: float, x: float) -> float:
	if x > -4.0 or x < crest - 40.0:
		return INF
	return back - maxf(0.0, crest - x) * slope


func _initialize():
	# The suite copies adapters to the project root; a staged project has
	# them there already.
	var Coast = load("res://coast.gd") if ResourceLoader.exists("res://coast.gd") else load("res://malibu/coast.gd")
	check(Coast != null, "coast.gd is missing")
	if Coast == null:
		quit(1)
		return

	# Levels: in order, and measured from the sea the ground shader draws.
	check(Coast.TIDE_LINE - Coast.TIDE_WANDER > 1.25, "the last tide's line stays above the swash")
	check(Coast.TIDE_LINE + Coast.TIDE_WANDER + 0.3 < Coast.BERM, "the berm stands clear of the tide line")
	var seen := 0
	for path in ["res://ground.gdshader", "res://malibu/ground.gdshader"]:
		if not FileAccess.file_exists(path):
			continue
		var text := FileAccess.get_file_as_string(path)
		check(text.contains("shoreLevels") and text.contains("shoreAccess") and text.contains("anka_sand("), path + " draws the beach pass")
		# Compiled only: the template leaves the sea to godot/pacific.mjs.
		if text.contains("coastDrop"):
			check(text.contains("-.32-coastDrop") or text.contains("-0.32-coastDrop"), path + " no longer puts still water at -0.32 less the coast drop")
			check(text.contains("return %.4f*smoothstep(" % (-0.32 - Coast.SEA_LEVEL)), path + " draws another sea level than %.2f" % Coast.SEA_LEVEL)
			check(text.count("=shoalWave(safeSurge(") == 2, path + " lets the wet sand follow other waves than the water")
			seen += 1
	check(seen > 0, "run this on a built game: no compiled ground shader here")
	var wind: Vector2 = Coast.breeze()
	check(is_equal_approx(wind.length(), 1.0) and wind.x > 0.8 and wind.y < 0.0, "the sea breeze blows east and a little north: %s" % wind)

	# Ways onto the sand: on the road, pointing at the sea, wherever the
	# route runs. Route +X is inland, so the sea is the other side.
	for place in [
		{"start": 100.0, "at": Vector2(0.0, 0.0), "yaw": 0.0},
		{"start": 9000.0, "at": Vector2(-4000.0, 2500.0), "yaw": 2.2},
	]:
		var samples := []
		var forward := -Basis(Vector3.UP, place.yaw).z
		for i in 60:
			samples.append([place.at.x + forward.x * i, place.at.y + forward.z * i, place.yaw, 30.0, 30.0, 0])
		var found: PackedVector4Array = Coast.ways([place.start + 10.0, place.start + 40.5], {"start": place.start, "samples": samples})
		check(found.size() == 2, "two ways, found %d" % found.size())
		for n in found.size():
			var way := found[n]
			var along := 10.0 if n == 0 else 40.5
			var expect := Vector2(place.at.x + forward.x * along, place.at.y + forward.z * along)
			var inland := Basis(Vector3.UP, place.yaw).x
			check(Vector2(way.x, way.y).distance_to(expect) < 0.01, "way %d starts on the road" % n)
			check(Vector2(way.z, way.w).distance_to(-Vector2(inland.x, inland.z)) < 0.001, "way %d points at the sea" % n)
	check(Coast.ways([5.0], {}).is_empty(), "no route, no ways")
	check(Coast.ACCESS == [15339.0, 17865.0], "the dune trail and the rail opening stay the ways onto the sand")
	if FileAccess.file_exists("res://data/route.json"):
		var route = JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json"))
		check(Coast.ways(Coast.ACCESS, route).size() == 2, "both ways are on the route")
		if ResourceLoader.exists("res://road.gd") and FileAccess.file_exists("res://data/beaches.json"):
			var road = load("res://road.gd").new(route)
			for station in Coast.ACCESS:
				var spots: Dictionary = Coast.probes(road.beach_y.bind(station) if false else func(x): return road.beach_y(station, x), road.frame(station))
				check(spots.size() == 3, "station %d has dry sand, a tide line and a damp face" % station)

	# Probes on a made beach, then the same beach moved, turned and steeper.
	for place in [
		{"crest": -30.0, "slope": 0.18, "frame": Transform3D.IDENTITY},
		{"crest": -52.0, "slope": 0.3, "frame": Transform3D(Basis(Vector3.UP, 1.9), Vector3(-2500.0, 0.0, 800.0))},
	]:
		var back: float = Coast.SEA_LEVEL + Coast.BERM + 0.09
		var heights := func(x: float) -> float: return profile(place.crest, back, place.slope, x)
		var spots: Dictionary = Coast.probes(heights, place.frame)
		check(spots.size() == 3, "a beach has all three probes")
		if spots.size() != 3:
			continue
		var frame: Transform3D = place.frame
		var dry: Vector3 = frame.affine_inverse() * spots.dry
		var line: Vector3 = frame.affine_inverse() * spots.line
		var damp: Vector3 = frame.affine_inverse() * spots.damp
		check(dry.x > place.crest and absf(dry.y - back) < 0.001, "dry sand is behind the crest: %s" % dry)
		check(absf(line.y - Coast.SEA_LEVEL - Coast.TIDE_LINE) < place.slope * 0.26, "the line probe is on the line: %s" % line)
		check(damp.x < line.x and damp.y - Coast.SEA_LEVEL > 1.25 and damp.y - Coast.SEA_LEVEL < Coast.TIDE_LINE - 0.1, "damp sand is below the line and above the swash: %s" % damp)
		check(absf(dry.z) < 0.001 and absf(damp.z) < 0.001, "probes stay at their station")
	check(Coast.probes(func(_x): return INF, Transform3D.IDENTITY).is_empty(), "no beach, no probes")

	# Layers: every one valid for the strand, in a band between the swash
	# and the back of the beach, cheap enough to draw by the thousand.
	var strand := Strand.new()
	root.add_child(strand)
	strand.setup(Coast.STRAND)
	var tangle := strand.add_plate({})
	var scatter := strand.add_plate({})
	var ids := {}
	for layer in Coast.layers(null, tangle, scatter):
		check(not ids.has(layer.id), "layer %s is listed twice" % layer.id)
		ids[layer.id] = true
		var band: Vector2 = layer.params.band
		check(band.x - band.y > 0.2 and band.x + band.y < Coast.BERM + 0.2, "%s lies between the swash and the back beach: %s" % [layer.id, band])
		check(layer.params.size.x > 0.0 and layer.params.size.y >= layer.params.size.x and layer.params.density > 0.0 and layer.params.density <= 1.0, "%s has a size and a density" % layer.id)
		strand.add_layer(layer)
	check(ids.has("wrack") and ids.has("fines") and ids.has("pebbles"), "the tide line has wrack, fines and pebbles")
	var counts := strand.counts()
	check(counts.layers == ids.size() and counts.slot_triangles < 220000, "the standard profile draws %d slot triangles" % counts.slot_triangles)
	strand.queue_free()
	var small := Strand.new()
	root.add_child(small)
	small.setup(Coast.STRAND_ECONOMY)
	for layer in Coast.layers(null, small.add_plate({}), small.add_plate({})):
		small.add_layer(layer)
	check(small.counts().slot_triangles < counts.slot_triangles / 3 and not Coast.STRAND_ECONOMY.shadows
			and Coast.RELIEF_ECONOMY.detail == 0.0 and Coast.TEXELS_ECONOMY < Coast.TEXELS, "economy is the smaller profile")
	small.queue_free()

	# The diagnostic: linear luminance, so a display value of 0.5 is about
	# a fifth of white, and damp over dry is their ratio.
	var frame := Image.create(8, 4, false, Image.FORMAT_RGB8)
	frame.fill_rect(Rect2i(0, 0, 4, 4), Color(0.8, 0.7, 0.6))
	frame.fill_rect(Rect2i(4, 0, 4, 4), Color(0.5, 0.5, 0.5))
	var dry_tone: Dictionary = Coast.tone(frame, Rect2i(0, 0, 4, 4))
	var damp_tone: Dictionary = Coast.tone(frame, Rect2i(4, 0, 4, 4))
	check(absf(damp_tone.luminance - 0.214) < 0.004 and absf(damp_tone.r_g - 1.0) < 0.001, "grey reads as grey: %s" % damp_tone)
	check(dry_tone.r_g > 1.3 and dry_tone.b_g < 0.75, "warm sand reads warm: %s" % dry_tone)
	check(absf(Coast.contrast(dry_tone, damp_tone) - damp_tone.luminance / dry_tone.luminance) < 1.0e-6 and Coast.contrast(dry_tone, damp_tone) < 0.5, "damp over dry")

	# A coast set up without a graphics card is ready at once and reports.
	if ResourceLoader.exists("res://scenery.gd") and FileAccess.file_exists("res://data/route.json"):
		var coast = Coast.new()
		root.add_child(coast)
		var stand_in := StandIn.new()
		coast.setup(stand_in, stand_in)
		check(not coast.settling(), "a headless coast is ready at once")
		var report: Dictionary = coast.counts()
		check(report.baked and report.access == 2 and report.deposit_layers == ids.size() and report.deposit_slots > 0
				and report.tide_line_m == Coast.TIDE_LINE and report.has("tread_size"), "counts %s" % report)
		check(stand_in.terrain.get_shader_parameter("shoreArt") == 1.0 and stand_in.terrain.get_shader_parameter("shoreAccessCount") == 2
				and stand_in.bound == ids.size(), "the terrain and every layer are bound")
		# Scanned sand, laid along the shore: across it lies the way to the sea.
		check(coast.relief.profile.tread_heights != null and coast.relief.profile.ripple_heights != null, "the sand is drawn, not scanned")
		var span: float = coast.relief.profile.height_range
		check(coast.relief.profile.tread_span <= span and coast.relief.profile.ripple_span <= span, "a scan is deeper than what the ground shader holds")
		var shore: Dictionary = coast.relief._shore
		for way in coast.access:
			var on: Vector2 = Relief.line(shore, Relief.facing(shore, Vector2(way.x, way.y)).x)[1]
			check(absf(on.dot(Vector2(way.z, way.w))) < 0.1, "ruts run into the sea at %s" % way)
		# From stretch to stretch along the whole road a rut goes on in its place, 15 to 45 m toward the sea.
		var route = JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json"))
		var worst := 0.0
		for i in range(0, route.samples.size(), 10):
			var way: Vector4 = Coast.ways([route.start + i], route)[0]
			for out in [15.0, 30.0, 45.0]:
				var at: Vector2 = Vector2(way.x, way.y) + Vector2(way.z, way.w) * out
				var faced := Relief.facing(shore, at)
				check(absf(absf(faced.y) - out) < 1.0, "%d m from the road lies %.1f m from the shore's line" % [out, faced.y])
				var a := Relief.line(shore, faced.x - coast.relief.profile.trade / 2.0)
				var b := Relief.line(shore, faced.x + coast.relief.profile.trade / 2.0)
				worst = maxf(worst, absf(a[1].cross(at - a[0]) - b[1].cross(at - b[0])))
		print("ruts jump by %.3f m at most" % worst)
		check(worst < 0.05, "ruts jump by %.3f m between stretches" % worst)
		coast.weather(2.0, 0.3)
		coast.queue_free()
	# The plants of the dunes: all of them on dry sand, some of each kind, the same ones every time, and fewer of them drawn in economy.
	if ResourceLoader.exists("res://scenery.gd") and FileAccess.file_exists("res://data/route.json"):
		var places: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/sand_plants.json"))
		var held := []
		for economy in [false, true, false]:
			var flora = load("res://flora.gd").new()
			root.add_child(flora)
			flora._landscape = StandIn.new()
			flora._dunes(economy)
			check(places.size() > 50 and flora.counts().dune_plants == places.size(), "%d plants of %d" % [flora.counts().dune_plants, places.size()])
			var kinds := {}
			for cell in flora.dunes._pending.values(): kinds.merge(cell)
			check(kinds.has(&"beach_bur") and kinds.has(&"sea_rocket"), "the dunes lack a kind: %s" % [kinds.keys()])
			held.append(flora.dunes.profile.radius)
			flora.queue_free()
		check(held[1] < held[0] and held[2] == held[0], "economy draws dune plants as far as the full profile")
		for row in places: check(row[1] > Coast.SEA_LEVEL + Coast.BERM, "a plant stands in the sea at %s" % [row])
	if failed:
		print("COAST FAILED")
	else:
		print("COAST OK")
	quit(1 if failed else 0)


# What coast.gd asks of the scenery and of the landscape.
class StandIn:
	var terrain := ShaderMaterial.new()
	var bound := 0

	func texture(_file: String) -> ImageTexture:
		return null

	func bind(_material: ShaderMaterial) -> void:
		bound += 1

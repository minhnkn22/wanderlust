extends Node
# Malibu's adapter and data for the Atum World shore: where this region's
# sand is loose, where its last tide stopped, which way its wind blows,
# where people get onto it and what the sea leaves on it. The reusable part
# is addons/anka_world/shore and reads nothing from here.
# See docs/godot-beach.md.
const Relief := preload("res://addons/anka_world/shore/sand_relief.gd")
const Strand := preload("res://addons/anka_world/shore/strand.gd")
const Flotsam := preload("res://addons/anka_world/shore/flotsam.gd")
const Debris := preload("res://addons/anka_world/vegetation/debris.gd")

const SEA_LEVEL: float = preload("sea.gd").LEVEL
# Metres above still water. The swash and its wet sheen reach about 1.2.
# The last tide stopped near 1.6 and its line wanders 0.16 either way.
# Loose dry sand begins at the berm, 2.2. The flat behind it is at 2.29.
# Read off the baked beach heights; the tide line itself is invented.
const TIDE_LINE := 1.6
const TIDE_WANDER := 0.16
# Metres along the shore over which the tide line wanders. The ground
# shader's line and every layer below share it (strand.gdshader `wander`).
const TIDE_SCALLOP := 8.5
const BERM := 2.2
# Compass bearing the prevailing sea breeze comes from, degrees. West by
# south on this coast most afternoons. World +X is east and -Z is north.
const BREEZE_FROM := 250.0
# Stations where people get onto the sand: the dune trail and the opening
# in the rail by the pier (route.json destinations.dunes, coast_access.gd).
const ACCESS := [15339.0, 17865.0]

# Footprints, truck tracks and ripples as scans have them.
const SAND := "res://data/sand"
const RELIEF := {"height_range": 0.16}
const TEXELS := 2048
const TEXELS_ECONOMY := 1024
const RELIEF_ECONOMY := {"detail": 0.0}
const STRAND := {"datum": SEA_LEVEL}
const STRAND_ECONOMY := {"datum": SEA_LEVEL, "reach": 0.5, "shadows": false}

var relief: Relief
var strand: Strand
var access := PackedVector4Array()
var enabled_deposits := true
var _eye := Vector3.ZERO
var _measured := {}


## scenery supplies the terrain material and decoded textures. landscape is
## the environment adapter every layer here also reads.
func setup(scenery, landscape, economy := false) -> void:
	var args := OS.get_cmdline_user_args()
	enabled_deposits = not args.has("--no-deposits")
	relief = Relief.new()
	add_child(relief)
	var route = JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")) if FileAccess.file_exists("res://data/route.json") else null
	access = ways(ACCESS, route if route is Dictionary else {})
	# People and trucks go along the shore, and that runs with the road.
	var line := PackedVector2Array()
	if route is Dictionary:
		for i in range(0, route.get("samples", []).size(), 20): line.append(Vector2(route.samples[i][0], route.samples[i][1]))
	if line.size() < 2: line = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT])
	var measured := Relief.scanned(SAND, line, TEXELS_ECONOMY if economy else TEXELS)
	relief.setup(measured.merged(RELIEF_ECONOMY if economy else RELIEF))
	var terrain: ShaderMaterial = scenery.terrain
	relief.bind(terrain)
	var points := access.duplicate()
	points.resize(4)
	terrain.set_shader_parameter("shoreAccess", points)
	terrain.set_shader_parameter("shoreAccessCount", access.size())
	terrain.set_shader_parameter("shoreLevels", Vector3(TIDE_LINE, TIDE_WANDER, BERM))
	terrain.set_shader_parameter("shoreBreeze", breeze())
	terrain.set_shader_parameter("shoreArt", 1.0)
	if enabled_deposits:
		strand = Strand.new()
		add_child(strand)
		strand.setup(STRAND_ECONOMY if economy else STRAND)
		# Two pictures: a heap of tangled grass and kelp, and its scattered
		# pieces. Drawn once on the graphics card (strand.gd add_plate).
		var tangle := strand.add_plate({"seed": 11})
		var scatter := strand.add_plate({"seed": 5, "strands": 34, "blades": 0, "bits": 120, "lay": 0.3,
			"core": 0.3, "scatter": 0.42, "strand_length": Vector2(0.03, 0.11), "strand_width": 0.0022,
			"bit_length": Vector2(0.01, 0.035), "bit_width": 0.005, "chips": 0.1})
		for layer in layers(scenery.texture("aerial_rocks_02.webp"), tangle, scatter):
			landscape.bind(strand.add_layer(layer))


## Unit vector the prevailing wind blows toward, on the ground plane.
static func breeze() -> Vector2:
	var toward := deg_to_rad(BREEZE_FROM + 180.0)
	return Vector2(sin(toward), -cos(toward))


## A point on the road and the unit direction from it to the sea, for each
## station, as the ground shader takes them. route is the parsed route
## (start, samples of x, z, heading). Route +X is the inland side.
static func ways(stations: Array, route: Dictionary) -> PackedVector4Array:
	var out := PackedVector4Array()
	if not route.has("samples") or route.samples.size() < 2:
		return out
	for station in stations:
		var x := clampf(station - route.start, 0.0, route.samples.size() - 1)
		var i := mini(floori(x), route.samples.size() - 2)
		var a: Array = route.samples[i]
		var b: Array = route.samples[i + 1]
		var at := Vector2(a[0], a[1]).lerp(Vector2(b[0], b[1]), x - i)
		var inland := Basis(Vector3.UP, lerp_angle(a[2], b[2], x - i)).x
		var sea := -Vector2(inland.x, inland.z).normalized()
		out.append(Vector4(at.x, at.y, sea.x, sea.y))
	return out


## Places on the ground at a station for a harness to look at: loose dry
## sand behind the berm, the last tide's line, and the damp face below it.
## heights maps metres from the road (negative toward the sea) to ground
## height, INF where there is no beach: the game's road.beach_y bound to
## the station. frame is the road's frame there. Empty without a beach.
static func probes(heights: Callable, frame: Transform3D) -> Dictionary:
	var crest := NAN
	var line := NAN
	var damp := NAN
	var last := NAN
	var x := -6.0
	while x > -90.0:
		var y: float = heights.call(x)
		if is_finite(y):
			var rise := y - SEA_LEVEL
			if rise >= BERM:
				crest = x
			if is_finite(last):
				if is_nan(line) and rise <= TIDE_LINE and last > TIDE_LINE:
					line = x
				if is_nan(damp) and rise <= TIDE_LINE - 0.2 and last > TIDE_LINE - 0.2:
					damp = x
			last = rise
		x -= 0.25
	if is_nan(crest) or is_nan(line) or is_nan(damp):
		return {}
	var out := {}
	for item in [["dry", crest + 5.0], ["line", line], ["damp", damp]]:
		var height: float = heights.call(item[1])
		out[item[0]] = frame * Vector3(item[1], height, 0.0)
	return out


## Mean linear tone of a rectangle of a captured frame: luminance, red over
## green and blue over green. The frame holds display values.
static func tone(image: Image, rect: Rect2i) -> Dictionary:
	var sum := Vector3.ZERO
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := image.get_pixel(x, y).srgb_to_linear()
			sum += Vector3(c.r, c.g, c.b)
	sum /= maxi(rect.get_area(), 1)
	return {"luminance": 0.2126 * sum.x + 0.7152 * sum.y + 0.0722 * sum.z,
		"r_g": sum.x / maxf(sum.y, 1.0e-6), "b_g": sum.z / maxf(sum.y, 1.0e-6)}


## The dry and damp diagnostic: damp sand's luminance as a share of dry
## sand's, from two tone() readings in the same light. Photographs of
## Malibu's beaches in open sun give 0.5 to 0.7 (docs/godot-beach.md).
static func contrast(dry: Dictionary, damp: Dictionary) -> float:
	return damp.luminance / maxf(dry.luminance, 1.0e-6)


# What the last tides left. Heights are metres above still water. Sizes in
# metres. Tones multiply the mesh's own colours or the scan. All invented by
# eye from photographs of Malibu's beaches; see the document for sources.
static func layers(rock: Texture2D, tangle: int, scatter: int) -> Array:
	var line := Vector2(TIDE_WANDER, TIDE_SCALLOP)
	return [
		# Surfgrass and kelp torn from the reef, left in heaps where the last
		# tide stopped.
		{"id": "wrack", "mesh": Flotsam.wrack({"seed": 4}), "plate": tangle,
			"spacing": 2.3, "radius": 34.0,
			"params": {"band": Vector2(TIDE_LINE + 0.02, 0.13), "wander": line, "density": 0.6,
				"patch_scale": 11.0, "patchiness": 0.8, "size": Vector2(0.7, 2.6), "size_bias": 1.8,
				"shape": Vector2(0.5, 0.4), "sink": 0.0, "align": 1.0, "comb": 0.85,
				"tone_a": Vector3(1.0, 1.0, 1.0), "tone_b": Vector3(0.7, 0.68, 0.64),
				"wet_line": Vector2(TIDE_LINE - 0.1, 0.25), "wet_tone": Vector3(0.62, 0.6, 0.57),
				"rough": Vector2(0.95, 0.72), "sway": 0.5}},
		# Older heaps thrown to the berm by a higher sea: dry, grey, half buried.
		{"id": "old_wrack", "mesh": Flotsam.wrack({"seed": 9, "sheets": 2, "pile": 0.05}), "plate": tangle,
			"spacing": 2.6, "radius": 30.0,
			"params": {"band": Vector2(BERM - 0.06, 0.1), "wander": Vector2(0.03, 6.0), "density": 0.4,
				"patch_scale": 13.0, "patchiness": 0.8, "size": Vector2(0.5, 1.5), "size_bias": 1.8,
				"shape": Vector2(0.5, 0.4), "sink": 0.02, "comb": 0.6, "cutoff": 0.55,
				"tone_a": Vector3(1.1, 1.05, 1.0), "tone_b": Vector3(1.9, 1.8, 1.65), "rough": Vector2(0.95, 0.6)}},
		# Their broken pieces and chips of shell along the line itself.
		{"id": "fines", "mesh": Flotsam.wrack({"seed": 6, "sheets": 1, "grid": 2, "pile": 0.0}), "plate": scatter,
			"spacing": 0.6, "radius": 11.0,
			"params": {"band": Vector2(TIDE_LINE + 0.02, 0.055), "wander": line, "density": 0.85,
				"patch_scale": 2.5, "patchiness": 0.5, "size": Vector2(0.4, 1.15), "size_bias": 1.3,
				"shape": Vector2(0.6, 0.0), "sink": 0.0, "align": 1.0, "comb": 0.5,
				"wet_line": Vector2(TIDE_LINE - 0.12, 0.2), "wet_tone": Vector3(0.7, 0.68, 0.64)}},
		# Dark beach pebbles in drifts on the firm face, wet lower down.
		{"id": "pebbles", "mesh": Debris.stone({"seed": 12, "detail": 0, "rough": 0.25, "flat": 0.55}),
			"spacing": 0.3, "radius": 7.5,
			"params": {"map": rock, "map_shift": 1.0, "band": Vector2(1.1, 0.7), "wander": Vector2(0.1, 5.0),
				"density": 0.6, "patch_scale": 4.5, "patchiness": 0.95, "size": Vector2(0.015, 0.07), "size_bias": 2.2,
				"shape": Vector2(0.5, 0.4), "sink": 0.18, "align": 1.0,
				"tone_a": Vector3(0.3, 0.3, 0.31), "tone_b": Vector3(0.62, 0.57, 0.5),
				"wet_line": Vector2(1.2, 0.3), "wet_tone": Vector3(0.5, 0.5, 0.52), "rough": Vector2(0.85, 0.22)}},
		{"id": "cobbles", "mesh": Debris.stone({"seed": 14, "detail": 1, "rough": 0.3, "flat": 0.6}),
			"spacing": 1.5, "radius": 24.0,
			"params": {"map": rock, "map_shift": 1.0, "band": Vector2(0.95, 0.7), "wander": Vector2(0.12, 7.0),
				"density": 0.4, "patch_scale": 8.0, "patchiness": 0.95, "size": Vector2(0.06, 0.22), "size_bias": 2.6,
				"shape": Vector2(0.6, 0.4), "sink": 0.3, "align": 1.0,
				"tone_a": Vector3(0.3, 0.3, 0.3), "tone_b": Vector3(0.55, 0.5, 0.45),
				"wet_line": Vector2(1.2, 0.3), "wet_tone": Vector3(0.5, 0.5, 0.52), "rough": Vector2(0.85, 0.22)}},
		# Half shells bleaching on the drying sand above the line.
		{"id": "shells", "mesh": Flotsam.shell({"seed": 3}),
			"spacing": 0.9, "radius": 8.0,
			"params": {"band": Vector2(TIDE_LINE + 0.2, 0.35), "wander": Vector2(0.1, 6.0), "density": 0.16,
				"patch_scale": 3.0, "patchiness": 0.7, "size": Vector2(0.025, 0.065), "size_bias": 1.5,
				"shape": Vector2(0.3, 0.3), "sink": 0.12, "align": 1.0, "rough": Vector2(0.6, 0.35)}},
		# Driftwood the winter left near the top of the face.
		{"id": "driftwood", "mesh": Flotsam.driftwood({"seed": 5}),
			"spacing": 5.0, "radius": 40.0, "shadows": true,
			"params": {"band": Vector2(BERM - 0.2, 0.22), "wander": Vector2(0.08, 11.0), "density": 0.35,
				"patch_scale": 14.0, "patchiness": 0.6, "size": Vector2(0.4, 1.6), "size_bias": 1.6,
				"shape": Vector2(0.3, 0.5), "sink": 0.25, "align": 1.0, "comb": 0.9,
				"tone_a": Vector3(1.0, 1.0, 1.0), "tone_b": Vector3(0.75, 0.72, 0.68), "rough": Vector2(0.9, 0.6)}},
	]


## Wind for loose ends and rain that wets what lies on the sand.
func weather(seconds: float, storm: float) -> void:
	if strand != null:
		strand.weather(seconds, storm, storm)


## Every frame, beside the environment field.
func sync(camera: Camera3D) -> void:
	_eye = camera.global_position
	relief.update()
	if strand != null:
		strand.update(_eye)


## True until the sand's relief has been drawn and read back.
func settling() -> bool:
	return relief.settling() or (strand != null and strand.settling())


## Counts for evidence: what was baked and what may be drawn.
func counts() -> Dictionary:
	# Read GPU textures for the lab only, never during ordinary play.
	if relief.baked and _measured.is_empty():
		_measured = {"tread": relief.measure(relief.tread, 128), "ripple": relief.measure(relief.ripple, 128)}
	var out := relief.stats()
	out["access"] = access.size()
	out["tide_line_m"] = TIDE_LINE
	out["berm_m"] = BERM
	if not _measured.is_empty():
		out["tread_relief_m"] = _measured.tread.relief
		out["tread_steepest"] = _measured.tread.steepest
		out["tread_mean_slope"] = _measured.tread.slope
		out["ripple_relief_m"] = _measured.ripple.relief
	out["deposit_layers"] = 0
	out["deposit_slots"] = 0
	if strand != null:
		var held := strand.counts()
		out["deposit_layers"] = held.layers
		out["deposit_slots"] = held.slots
		out["deposit_slot_triangles"] = held.slot_triangles
		out["deposit_each"] = held.each
		out["deposit_plates"] = held.plates
		out["deposit_plate_texels"] = held.plate_texels
	return out

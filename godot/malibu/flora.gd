extends Node
# Malibu's adapter and data for Atum World vegetation. It says which of this
# region's baked card plants become kits near the eye, what those kits are
# cut from, what lies scattered on the ground between them and where that
# may stand. The reusable part is addons/anka_world/vegetation and reads
# nothing from here. See docs/godot-vegetation.md.
const Kit := preload("res://addons/anka_world/vegetation/kit.gd")
const Stand := preload("res://addons/anka_world/vegetation/stand.gd")
const Cover := preload("res://addons/anka_world/vegetation/cover.gd")
const Shelf := preload("res://addons/anka_world/vegetation/shelf.gd")
const Debris := preload("res://addons/anka_world/vegetation/debris.gd")

# The shrub fan and the grass on the chaparral atlas, as scenery.gd samples
# it: three plates across, two down, these two on the lower row.
const SHRUB_PLATE := [0.3333, 0.5, 0.6667, 1.0]
const GRASS_PLATE := [0.6667, 0.5, 1.0, 1.0]
const SHRUB := 4
const GRASS := 5

# Cuts of the shrub plate, plate coordinates, x right and y down: the whole
# plant, its crown above the bare wood, the two low sprays and two upper
# ones. Read off the plate.
const SHRUB_SPRIGS := [
	{"root": [0.50, 0.995], "tip": [0.50, 0.02], "width": 0.98},
	{"root": [0.50, 0.70], "tip": [0.52, 0.04], "width": 0.74},
	{"root": [0.44, 0.60], "tip": [0.05, 0.64], "width": 0.36},
	{"root": [0.60, 0.60], "tip": [0.96, 0.56], "width": 0.36},
	{"root": [0.57, 0.45], "tip": [0.70, 0.04], "width": 0.30},
	{"root": [0.46, 0.50], "tip": [0.27, 0.21], "width": 0.28},
]
# The whole grass patch, its left and right halves, then three of its
# flowering stems cut above the leaves.
const GRASS_SPRIGS := [
	{"root": [0.50, 0.99], "tip": [0.50, 0.02], "width": 0.98},
	{"root": [0.30, 0.99], "tip": [0.28, 0.10], "width": 0.56},
	{"root": [0.70, 0.99], "tip": [0.72, 0.04], "width": 0.56},
	{"root": [0.60, 0.58], "tip": [0.57, 0.02], "width": 0.2},
	{"root": [0.70, 0.62], "tip": [0.84, 0.12], "width": 0.2},
	{"root": [0.30, 0.62], "tip": [0.16, 0.14], "width": 0.2},
]

# Coastal sage scrub grows as a mound of many stems, dense to the ground.
# The far form is the plate on crossed cards. The kit keeps those through
# the axis, so the plant has the same outline at the ring's edge, and adds
# what crossed cards lack: smaller stems standing round them and leaning
# out, crown laid over the top for an eye above and a low skirt. Every
# card keeps the plate's own scale or draws it smaller, so nothing is
# coarser than the far form. Invented by eye from the plate and from
# photographs of the Santa Monica Mountains; not surveyed.
const SHRUB_KIT := {
	"plate": SHRUB_PLATE, "sprigs": SHRUB_SPRIGS,
	"layers": [
		{"sprigs": [0], "count": 3, "pitch": [84, 90], "start": [0.0, 0.05], "lift": [0.0, 0.0], "size": [0.94, 1.0], "width": 2.0, "roll": 10, "taper": 1.0, "flat": 0.5},
		{"sprigs": [0], "count": 7, "pitch": [60, 80], "start": [0.22, 0.52], "lift": [0.0, 0.0], "size": [0.48, 0.78], "width": 2.0, "roll": 40, "droop": 0.05, "taper": 1.0},
		{"sprigs": [1], "count": 4, "pitch": [26, 52], "start": [0.0, 0.2], "lift": [0.3, 0.5], "size": [0.44, 0.6], "width": 1.9, "roll": 30, "droop": 0.08, "taper": 0.45},
		{"sprigs": [4, 5], "count": 4, "pitch": [34, 64], "start": [0.15, 0.4], "lift": [0.3, 0.55], "size": [0.4, 0.54], "width": 1.5, "roll": 60, "droop": 0.08, "taper": 0.5},
		{"sprigs": [2, 3], "count": 5, "pitch": [2, 22], "start": [0.2, 0.42], "lift": [0.08, 0.2], "size": [0.55, 0.76], "width": 0.55, "roll": 40, "droop": 0.12, "taper": 0.5},
	],
}
# A grass card is a patch about twice as wide as it is tall. The kit stands
# smaller patches across it, upright in the middle and leaning out at the
# rim, round the two the far form has.
const GRASS_KIT := {
	"plate": GRASS_PLATE, "sprigs": GRASS_SPRIGS,
	"layers": [
		{"sprigs": [0], "count": 2, "pitch": [84, 90], "start": [0.0, 0.05], "lift": [0.0, 0.0], "size": [0.92, 1.0], "width": 2.0, "roll": 8, "taper": 1.0, "flat": 0.5},
		{"sprigs": [0, 1, 2], "count": 5, "pitch": [74, 90], "start": [0.1, 0.45], "lift": [0.0, 0.0], "size": [0.6, 0.9], "width": 1.9, "roll": 90, "scatter": true, "taper": 0.9, "flat": 0.5},
		{"sprigs": [1, 2], "count": 6, "pitch": [52, 76], "start": [0.3, 0.7], "lift": [0.0, 0.0], "size": [0.45, 0.75], "width": 1.9, "roll": 60, "droop": 0.08, "taper": 0.85, "flat": 0.5},
	],
}
# Cover between the plants. One small tuft, a seedling of the shrub and a
# few dry flowering stems, each about a unit tall and wide.
const TUFT_KIT := {
	"plate": GRASS_PLATE, "sprigs": GRASS_SPRIGS, "seed": 11,
	"layers": [
		{"sprigs": [0, 1, 2], "count": 3, "pitch": [80, 90], "start": [0.0, 0.08], "lift": [0.0, 0.0], "size": [0.85, 1.0], "width": 1.0, "roll": 20, "taper": 0.9, "flat": 0.5, "rows": 1},
		{"sprigs": [1, 2], "count": 3, "pitch": [56, 74], "start": [0.1, 0.25], "lift": [0.0, 0.0], "size": [0.6, 0.85], "width": 1.0, "roll": 60, "taper": 0.85, "flat": 0.5, "rows": 1},
	],
}
const SEEDLING_KIT := {
	"plate": SHRUB_PLATE, "sprigs": SHRUB_SPRIGS, "seed": 23,
	"layers": [
		{"sprigs": [0], "count": 3, "pitch": [82, 90], "start": [0.0, 0.05], "lift": [0.0, 0.0], "size": [0.9, 1.0], "width": 1.0, "roll": 12, "taper": 1.0, "rows": 1},
		{"sprigs": [0, 1], "count": 3, "pitch": [50, 70], "start": [0.08, 0.2], "lift": [0.0, 0.1], "size": [0.55, 0.75], "width": 1.0, "roll": 50, "taper": 0.8, "rows": 1},
	],
}
const STALK_KIT := {
	"plate": GRASS_PLATE, "sprigs": GRASS_SPRIGS, "seed": 37,
	"layers": [
		{"sprigs": [3, 4, 5], "count": 4, "pitch": [70, 89], "start": [0.0, 0.07], "lift": [0.0, 0.0], "reach": [0.75, 1.02], "roll": 90, "scatter": true, "width": 0.9, "flat": 0.6, "rows": 1, "taper": 0.3},
	],
}

# How far the rings reach. Economy keeps kits for the plants a walker can
# touch and cover for the ground at their feet.
const STAND := {"radius": 64.0, "band": 10.0, "cell": 32.0}
const STAND_ECONOMY := {"radius": 30.0, "band": 8.0, "cell": 32.0}
# On the dunes, where nothing stands in for a plant further off.
const DUNES := {"radius": 130.0, "band": 25.0, "cell": 48.0}
const DUNES_ECONOMY := {"radius": 70.0, "band": 15.0, "cell": 48.0, "shadows": false}
const COVER := {"extent": 160.0, "size": 1024, "snap": 20.0, "floor": -32.0}
const COVER_ECONOMY := {"extent": 80.0, "size": 512, "snap": 20.0, "floor": -32.0, "reach": 0.5, "shadows": false}

# The region's terrain mesh carries metres from the road in UV.x, inland
# positive. Sand and swash hold no cover; the graded shoulder is worn.
const TERRAIN_MASK := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
varying float steep;
varying float height;
void vertex() {
	steep = 1.0 - abs(normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	float beach = (1.0 - smoothstep(-18.0, -13.5, UV.x)) * (1.0 - smoothstep(0.5, 4.0, height));
	float worn = 1.0 - smoothstep(8.7, 17.0, abs(UV.x));
	ALBEDO = vec3(1.0 - beach, worn, steep);
}
"""

var stand: Stand
var cover: Cover
var dunes: Stand
var plant_ms := 0.0
var enabled_kits := true
var enabled_cover := true
var _landscape
var _terrain := ShaderMaterial.new()
var _eye := Vector3.ZERO
var _kit_materials: Array[ShaderMaterial] = []


## scenery supplies the baked specs and decoded textures. landscape is the
## environment adapter every material here also reads.
func setup(scenery, landscape, economy := false) -> void:
	_landscape = landscape
	var args := OS.get_cmdline_user_args()
	enabled_kits = not args.has("--no-kits")
	enabled_cover = not args.has("--no-cover")
	var atlas_file := ""
	for key in scenery.world.specs:
		if scenery.world.specs[key].kind == "canopy":
			atlas_file = scenery.world.specs[key].map
	if atlas_file.is_empty():
		enabled_kits = false
		enabled_cover = false
		return
	var atlas: Texture2D = scenery.texture(atlas_file, false, true)
	if enabled_kits:
		stand = Stand.new()
		add_child(stand)
		stand.setup(STAND_ECONOMY if economy else STAND)
		# The same leaf colour as the cards these kits replace (scenery.gd).
		stand.add_kit(&"shrub", _variants(SHRUB_KIT, [3, 5, 8]), _leaves(atlas, {
			"leaf_power": 1.22, "leaf_filter": Vector3(0.9, 0.94, 0.82), "cured_filter": Vector3(0.9, 0.94, 0.82),
			"leaf_tone": Vector2(0.95, 1.15), "core_light": Vector2(0.6, 0.68),
		}), Vector2(1.0, 1.0))
		stand.add_kit(&"grass", _variants(GRASS_KIT, [2, 7]), _leaves(atlas, {
			"leaf_power": 1.0, "leaf_filter": Vector3(1.08, 1.0, 0.8), "cured_filter": Vector3(1.08, 1.0, 0.8),
			"leaf_tone": Vector2(0.9, 1.06), "core_light": Vector2(0.62, 0.72), "sway": 0.08,
		}), Vector2(1.0, 1.0))
		_dunes(economy)
	if enabled_cover:
		cover = Cover.new()
		add_child(cover)
		cover.setup(COVER_ECONOMY if economy else COVER)
		_terrain.shader = Shader.new()
		_terrain.shader.code = TERRAIN_MASK
		for layer in _layers(atlas, scenery.texture("aerial_rocks_02.webp")):
			landscape.bind(cover.add_layer(layer))
		# Kits fold away from walls and paving the same mask records.
		for material in _kit_materials:
			cover.bind(material)


# Beach bur and sea rocket: what people have found and photographed on the sand between Zuma and Santa Monica. Nobody has reported a tall
# dune grass within six kilometres. Where they stand is the game's own dunes, one bank after another.
func _dunes(economy: bool) -> void:
	var places = JSON.parse_string(FileAccess.get_file_as_string("res://data/sand_plants.json")) if FileAccess.file_exists("res://data/sand_plants.json") else null
	if not places is Array: return
	var shelf := Shelf.new("res://data/beach_plants")
	if shelf.kinds.is_empty(): return
	dunes = Stand.new()
	add_child(dunes)
	dunes.setup(DUNES_ECONOMY if economy else DUNES)
	var material := shelf.material()
	_landscape.bind(material)
	_kit_materials.append(material)
	for id in shelf.kinds: dunes.add_kit(id, shelf.meshes(id), material)
	for row in places:
		var at := Vector3(row[0], row[1], row[2])
		var mark := absi(hash(Vector2i(roundi(at.x * 16.0), roundi(at.z * 16.0))))
		# Beach bur spreads into mats that others keep out of. Sea rocket is a year old at most and comes up singly.
		dunes.add_plants(&"beach_bur" if mark % 5 < 3 else &"sea_rocket", shelf.plant(&"beach_bur" if mark % 5 < 3 else &"sea_rocket", at, mark))


func _variants(recipe: Dictionary, seeds: Array) -> Array:
	var out := []
	for s in seeds:
		var one := recipe.duplicate()
		one["seed"] = s
		out.append(Kit.build(one))
	return out


func _leaves(atlas: Texture2D, params: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://addons/anka_world/vegetation/plant.gdshader")
	material.set_shader_parameter("atlas", atlas)
	material.set_shader_parameter("cutoff", 0.245)
	for key in params:
		material.set_shader_parameter(key, params[key])
	_landscape.bind(material)
	_kit_materials.append(material)
	return material


# What lies between the plants. Sizes in metres. Habitat: worn ground,
# shade, steep ground, each from avoids (-1) to needs (1). Tones multiply
# the scan or plate. All invented by eye; see the document for sources.
func _layers(atlas: Texture2D, rock: Texture2D) -> Array:
	# Card grass is tinted far above one (src/habitatShape.js); so is this.
	var straw_a := Vector3(2.1, 1.62, 0.86)
	var straw_b := Vector3(1.55, 1.5, 0.82)
	return [
		{"id": "pebbles", "mesh": Debris.stone({"seed": 5, "detail": 0, "rough": 0.5, "flat": 0.7}),
			"spacing": 0.3, "radius": 7.0,
			"params": {"map": rock, "map_shift": 1.0, "density": 0.9, "patch_scale": 3.5, "patchiness": 0.8,
				"habitat": Vector3(0.4, -0.2, 0.2), "size": Vector2(0.014, 0.065), "size_bias": 2.2,
				"shape": Vector2(0.5, 0.4), "sink": 0.05, "tone_a": Vector3(0.62, 0.52, 0.4), "tone_b": Vector3(0.4, 0.36, 0.3)}},
		{"id": "stones", "mesh": Debris.stone({"seed": 9, "detail": 1, "rough": 0.55, "flat": 0.62}),
			"spacing": 1.3, "radius": 30.0, "shadows": true,
			"params": {"map": rock, "map_shift": 1.0, "density": 0.85, "patch_scale": 7.0, "patchiness": 0.75,
				"habitat": Vector3(0.3, 0.0, 0.45), "size": Vector2(0.06, 0.34), "size_bias": 2.6,
				"shape": Vector2(0.5, 0.5), "sink": 0.07, "tone_a": Vector3(0.6, 0.5, 0.38), "tone_b": Vector3(0.38, 0.34, 0.29)}},
		{"id": "litter", "mesh": Debris.litter({"seed": 4, "leaves": 18, "twigs": 3, "leaf": 0.055,
				"tones": [Color(0.46, 0.36, 0.24), Color(0.36, 0.29, 0.21), Color(0.52, 0.47, 0.38), Color(0.3, 0.27, 0.22)]}),
			"spacing": 0.6, "radius": 12.0,
			"params": {"density": 1.0, "patch_scale": 4.0, "patchiness": 0.3, "habitat": Vector3(-0.2, 0.96, 0.0),
				"size": Vector2(0.4, 0.9), "size_bias": 1.0, "sink": 0.0, "ground_normal": 1.0}},
		{"id": "tufts", "mesh": Kit.build(TUFT_KIT), "spacing": 1.0, "radius": 42.0,
			"params": {"map": atlas, "cutoff": 0.245, "density": 0.9, "patch_scale": 11.0, "patchiness": 0.85,
				"habitat": Vector3(-0.45, -0.55, 0.0), "size": Vector2(0.16, 0.5), "size_bias": 1.4,
				"shape": Vector2(0.4, 0.4), "sink": 0.04, "align": 0.3, "ground_normal": 0.6,
				"tone_a": straw_a, "tone_b": straw_b, "tone_rise": Vector2(0.8, 1.06),
				"backlight": Vector3(0.29, 0.34, 0.13), "sway": 0.06}},
		{"id": "seedlings", "mesh": Kit.build(SEEDLING_KIT), "spacing": 2.2, "radius": 60.0,
			"params": {"map": atlas, "cutoff": 0.245, "density": 0.8, "patch_scale": 14.0, "patchiness": 0.8,
				"habitat": Vector3(-0.6, -0.35, 0.15), "size": Vector2(0.22, 0.7), "size_bias": 1.6,
				"shape": Vector2(0.5, 0.4), "sink": 0.05, "align": 0.2, "ground_normal": 0.2, "leaf_power": 1.22,
				"tone_a": Vector3(1.0, 1.2, 0.86), "tone_b": Vector3(1.3, 1.22, 0.8), "tone_rise": Vector2(0.86, 1.2),
				"backlight": Vector3(0.29, 0.34, 0.13), "sway": 0.04}},
		{"id": "stalks", "mesh": Kit.build(STALK_KIT), "spacing": 1.8, "radius": 36.0,
			"params": {"map": atlas, "cutoff": 0.245, "density": 0.7, "patch_scale": 8.0, "patchiness": 0.9,
				"habitat": Vector3(0.15, -0.6, 0.0), "size": Vector2(0.45, 1.15), "size_bias": 1.5,
				"shape": Vector2(0.4, 0.3), "sink": 0.02, "align": 0.15, "ground_normal": 0.5,
				"tone_a": Vector3(2.5, 1.85, 0.92), "tone_b": Vector3(2.0, 1.65, 0.9), "tone_rise": Vector2(0.85, 1.1),
				"backlight": Vector3(0.29, 0.34, 0.13), "sway": 0.1}},
	]


## Plants on the shrub and grass plates in one baked mesh, as Stand
## records: [shrubs, grasses]. Each plant is two or three crossed cards and
## a card is a strip of vertex pairs from root to tip (src/chaparral.js,
## src/habitatShape.js). Colours carry their multiplier in alpha.
static func plants(points: PackedVector3Array, uvs: PackedVector2Array, colors: PackedColorArray,
		indices: PackedInt32Array) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	var quads := indices.size() / 6
	var q := 0
	var last := Vector3(INF, INF, INF)
	var last_radius := 0.0
	while q < quads:
		var first := indices[q * 6]
		var end := first + 3
		q += 1
		while q < quads and indices[q * 6] == end - 1:
			end += 2
			q += 1
		var uv := uvs[first]
		# The glTF import flips atlas V, so the lower row is V above a half.
		if uv.y < 0.5 or uv.x < 0.3334:
			continue
		var plate := GRASS if uv.x > 0.6667 else SHRUB
		var a := points[first]
		var b := points[first + 1]
		var c := points[end - 1]
		var d := points[end]
		var foot := minf(a.y, b.y)
		var height := maxf(c.y, d.y) - foot
		var across := Vector2(b.x - a.x, b.z - a.z)
		var radius := 0.5 * maxf(across.length(), Vector2(c.x - d.x, c.z - d.z).length())
		var root := (a + b) * 0.5
		# The other cards of the same plant are the same plant.
		if absf(foot - last.y) < 0.6 and Vector2(root.x - last.x, root.z - last.z).length() < 0.4 * maxf(radius, last_radius):
			continue
		last = Vector3(root.x, foot, root.z)
		last_radius = radius
		if height < 0.04 or radius < 0.02:
			continue
		var tint := Color(0, 0, 0)
		for i in [first, first + 1, end - 1, end]:
			var k := colors[i]
			var gain := roundf(1.0 / maxf(k.a, 0.01)) * 0.25
			tint += Color(k.r * gain, k.g * gain, k.b * gain)
		out[plate - SHRUB].append_array(PackedFloat32Array([
			root.x, foot, root.z, height, radius, atan2(across.y, across.x), tint.r, tint.g, tint.b, 0.0,
		]))
	return out


## Derive this mesh's plants while the importer still holds its arrays.
func add_cards(arrays: Array) -> void:
	if stand == null:
		return
	var began := Time.get_ticks_usec()
	var found := plants(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_TEX_UV], arrays[Mesh.ARRAY_COLOR], arrays[Mesh.ARRAY_INDEX])
	stand.add_plants(&"shrub", found[0])
	stand.add_plants(&"grass", found[1])
	plant_ms += (Time.get_ticks_usec() - began) / 1000.0


## Where cover may stand: on terrain, and nowhere anything else lies on it.
## kind is landscape.gd's role for the same mesh.
func add_mesh(mesh: Mesh, transform: Transform3D, kind: int, terrain: bool) -> void:
	if cover == null:
		return
	if kind == _landscape.GROUND and terrain:
		cover.add_ground(mesh, transform, _terrain)
	elif kind == _landscape.STRUCTURE:
		cover.add_blocker(mesh, transform, Cover.SOLID)
	elif kind == _landscape.GROUND or kind == _landscape.OBJECT:
		cover.add_blocker(mesh, transform, Cover.OPEN)


## A card material that must give way to kits inside the ring.
func bind_far(material: ShaderMaterial) -> void:
	if stand != null:
		stand.bind(material)


func wind(seconds: float, storm: float) -> void:
	if stand != null:
		stand.wind(seconds, storm)
	if dunes != null:
		dunes.wind(seconds, storm)
	if cover != null:
		cover.wind(seconds, storm)


## Every frame, beside the environment field.
func sync(camera: Camera3D) -> void:
	_eye = camera.global_position
	if stand != null:
		stand.update(_eye)
	if dunes != null:
		dunes.update(_eye)
	if cover != null:
		cover.update(_eye)


func settling() -> bool:
	return (stand != null and stand.settling()) or (dunes != null and dunes.settling()) or (cover != null and cover.settling(_eye))


## Counts for evidence: what was registered and what is drawn.
func counts() -> Dictionary:
	return {
		"plants": stand.plants if stand else 0,
		"dune_plants": dunes.plants if dunes else 0,
		"plant_cells": stand.cells_built if stand else 0,
		"plant_draws": stand.draws if stand else 0,
		"plant_ms": plant_ms,
		"cover_layers": cover.layers.size() if cover else 0,
		"cover_slots": cover.slots if cover else 0,
		"mask_surfaces": cover.count() if cover else 0,
		"mask_captures": cover.captures if cover else 0,
	}

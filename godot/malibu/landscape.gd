extends Node
# Malibu's adapter for the Atum World environment field. It decides what in
# this region's baked sections is ground, what stands on it and where the
# crowns of its card vegetation are, and hands those to the reusable field.
# Nothing here is read by the addon. See docs/godot-environment-art.md.
const Field := preload("res://addons/anka_world/environment/field.gd")
const Grounding := preload("res://addons/anka_world/environment/grounding.gd")

enum { SKIP, GROUND, STRUCTURE, OBJECT, CROWNS }

# Sea level is zero here and the survey tops out near 180 m.
const PROFILE := {
	"floor": -32.0,
	# Pale dry ground returns a good deal of the midday sun under cover.
	"visibility_floor": 0.2,
	# The same share M2 gives screen-space occlusion (ssao_light_affect).
	"contact": 0.24,
}
# Half the texels, with the near level still fine enough for canopy shade.
const ECONOMY := {
	"levels": [
		{"extent": 128.0, "size": 512, "snap": 16.0},
		{"extent": 768.0, "size": 256, "snap": 96.0},
	],
	"resolve_budget": 90000,
}
# The near level is centred this far ahead of the eye.
const LOOKAHEAD := 24.0
const EYE_HEIGHT := 1.6

# The six plates of the chaparral atlas, in src/habitatShape.js order: three
# broad trees, a cypress, a shrub fan and grass. Where each plate's foliage
# starts as a share of the card's height, and how much of the card's width
# it fills. Read off the plates, not surveyed.
const CROWN_START := [0.36, 0.36, 0.36, 0.52, 0.0, 0.0]
const CROWN_FILL := [0.43, 0.43, 0.43, 0.4, 0.4, 0.3]
# Plates end a little short of the card's top edge.
const CROWN_TOP := 0.95
# Cards shorter than this leave no pool of shade worth drawing.
const CROWN_LEAST := 0.35

var field: Field
var station_light
var crown_count := 0
var crown_ms := 0.0
var grounded_count := 0
var _focus := Vector3.ZERO
var _shaders := {}


func setup(economy := false) -> void:
	field = Field.new()
	add_child(field)
	field.setup(PROFILE.merged(ECONOMY) if economy else PROFILE)


## What a baked material is to the field. Only data the bake records.
static func role(spec: Dictionary, canopy: bool) -> int:
	if canopy:
		return CROWNS
	match spec.kind:
		"terrain", "road", "stripe", "apron":
			return GROUND
		"wall":
			return STRUCTURE
		"glass":
			return SKIP
	# Decals, light pools and painted contact patches have no height.
	if spec.unlit or spec.transparent:
		return SKIP
	return OBJECT


## Crowns of the card plants in one baked mesh, for Field.add_canopy().
## Each plant is two or three crossed cards, and a card is a strip of
## vertex pairs from root to tip whose quads share a pair. Atlas V has been
## flipped by the glTF import, so the top row of plates is V below one half.
static func crowns(points: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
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
		var a := points[first]
		var b := points[first + 1]
		var c := points[end - 1]
		var d := points[end]
		var base := minf(a.y, b.y)
		var height := maxf(c.y, d.y) - base
		if height < CROWN_LEAST:
			continue
		var uv := uvs[first]
		var plate := clampi(floori(uv.x * 3.0), 0, 2) + (0 if uv.y < 0.5 else 3)
		var width := maxf(Vector2(a.x - b.x, a.z - b.z).length(), Vector2(c.x - d.x, c.z - d.z).length())
		var radius: float = width * CROWN_FILL[plate]
		var centre := (a + b + c + d) * 0.25
		# The other cards of the same plant add nothing to its footprint.
		if absf(base - last.y) < 0.6 and Vector2(centre.x - last.x, centre.z - last.z).length() < 0.4 * maxf(radius, last_radius):
			continue
		last = Vector3(centre.x, base, centre.z)
		last_radius = radius
		out.append(centre.x)
		out.append(base + height * CROWN_START[plate])
		out.append(centre.z)
		out.append(base + height * CROWN_TOP)
		out.append(radius)
	return out


## Derive crowns while the importer still holds the arrays in memory.
func add_cards(arrays: Array) -> void:
	var began := Time.get_ticks_usec()
	var found := crowns(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_TEX_UV], arrays[Mesh.ARRAY_INDEX])
	crown_ms += (Time.get_ticks_usec() - began) / 1000.0
	crown_count += found.size() / Field.CANOPY_STRIDE
	field.add_canopy(found)


func add_mesh(mesh: Mesh, transform: Transform3D, kind: int) -> void:
	match kind:
		GROUND:
			field.add_ground(mesh, transform)
		STRUCTURE:
			field.add_occluder(mesh, transform, Field.SOLID)
		OBJECT:
			field.add_occluder(mesh, transform, Field.OPEN)


func bind(material: ShaderMaterial) -> void:
	field.bind(material)
	if station_light: station_light.bind(material)


## The same standard material reading the field, or the material itself
## where it uses something the shared surface shader does not cover.
## Headless runs keep every standard material, which is what they inspect.
func grounded(material: BaseMaterial3D) -> Material:
	if DisplayServer.get_name() == "headless":
		return material
	var out := Grounding.convert(material, _shaders)
	if out == null:
		return material
	grounded_count += 1
	bind(out)
	return out


## Every frame. sun points at the sun in world space. clear is the share
## of direct sun the weather lets through.
func sync(camera: Camera3D, sun: Vector3, clear := 1.0) -> void:
	var eye := camera.global_position
	var ahead := -camera.global_basis.z
	ahead.y = 0.0
	if ahead.length() > 0.01:
		ahead = ahead.normalized()
	_focus = eye + ahead * LOOKAHEAD - Vector3(0.0, EYE_HEIGHT, 0.0)
	field.update(_focus, sun, clear)


func settling() -> bool:
	return field.settling(_focus)

extends Node3D
## A level planar mirror: the scene drawn a second time from below a horizontal plane, for lakes, canals and wet streets.
## One mirror level is active at a time: the nearest water surface in view, or the street level when wet.
##
##   var mirror := Mirror.new()
##   add_child(mirror)
##   mirror.setup(camera, rig.environment, places)   # places: [{"faces": PackedVector3Array, "level": -0.1, "look": ShaderMaterial}, ...]
##   mirror.sight = skyline.sight                    # optional: water behind houses claims nothing
##   mirror.street(paving.materials())               # wet street materials (paving.mirror = true)
##   mirror.step(wet.amount)                         # each drawn frame
##
## Materials sampling this texture include environment/mirror.gdshaderinc (`anka_mirror_picture`, `anka_mirror_on`, `anka_mirror_turn`).
## Water meshes belong on layer `SELF` (Surroundings.MIRROR) so water never mirrors itself; `cull_mask` also omits SMALL and INSIDE by default.

const Surroundings := preload("../surroundings.gd")
const SELF := Surroundings.MIRROR

## False turns off mirror rendering and sets `anka_mirror_on` to 0 on every bound material.
var on := true
## Resolution scale relative to the main viewport's 3D render size.
var fine := 0.5
## Maximum ground distance (m) at which a water surface claims the mirror.
var reach := 60.0
## (eye: Vector3, way: Vector2, far: float) -> float: how far one sees from `eye` along `way` before a house stands there.
## Water that lies wholly behind claims no mirror. Empty: all water in the frustum counts as seen.
var sight := Callable()
## Directions around the eye in which `sight` is asked, and only those that water lies in.
var ways := 256
## Grid cell size (m) for spatial lookup of water triangles.
var cell := 8.0
## Far clip plane of the mirror camera (m).
var max_far := 2500.0
## Minimum street wetness (0..1) to activate wet street mirroring.
var wet_threshold := 0.12
## Within this distance (m) of a water surface, water keeps the mirror over wet streets.
var water_priority := 6.0
## Above this camera height (m), wet streets do not claim the mirror.
var max_street_height := 25.0
## Frames between spatial water scans unless the camera moves more than 2 m or turns past ~14 deg.
var check_every := 8
## Mesh LOD threshold on the mirror SubViewport.
var lod_threshold := 8.0
## Layers rendered into the mirror camera.
var cull_mask: int = 0xFFFFF & ~(SELF | Surroundings.SMALL | Surroundings.INSIDE)

var _watched: Node3D
var _source_env: Environment
var _places: Array = []
var _plan := {}
var _turn := 0
var _stood := Vector3.INF
var _faced := Vector3.ZERO
var _found := {}
var _least := 60.0
var _streets: Array[WeakRef] = []
var _view := SubViewport.new()
var _eye := Camera3D.new()
var _air: Environment
var _water: ShaderMaterial
var _wet := false
var _active_level := 0.0
var _ready_done := false


## Prepare the mirror viewport for `camera_node` (Camera3D or any Node3D in its viewport), `env` (scene Environment)
## and `places` ([{"faces": PackedVector3Array, "level": float, "look": ShaderMaterial}, ...]).
func setup(camera_node: Node3D, env: Environment, places: Array = []) -> void:
	_stop()
	_streets.clear()
	_found = {}
	sight = Callable()
	_turn = 0
	_air = null
	_eye.environment = null
	_watched = camera_node
	_source_env = env
	_places = places
	_plan.clear()
	_least = reach
	for i in places.size():
		_lay(places[i].faces, i)
	if not _ready_done:
		_ready_done = true
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_view.use_hdr_2d = RenderingServer.get_current_rendering_method() != "gl_compatibility"
		_view.msaa_3d = Viewport.MSAA_DISABLED
		_view.mesh_lod_threshold = lod_threshold
		_view.positional_shadow_atlas_size = 0
		_view.size = Vector2i(64, 64)
		add_child(_view)
		_view.add_child(_eye)
	else:
		_view.mesh_lod_threshold = lod_threshold
	_eye.cull_mask = cull_mask
	if env:
		_air = env.duplicate()
		# Linear scene radiance, not tonemapped twice.
		_air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		_air.tonemap_exposure = 1.0
		_air.tonemap_white = 1.0
		_air.adjustment_enabled = false
		for what in ["glow", "ssr", "ssao", "ssil", "volumetric_fog"]:
			_air.set(what + "_enabled", false)
		_eye.environment = _air
	for row in _places:
		bind(row.look)


## Bind this mirror's texture to a ShaderMaterial that includes mirror.gdshaderinc.
func bind(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("anka_mirror_picture", _view.get_texture())
	mat.set_shader_parameter("anka_mirror_on", 0.0)


## Register wet street materials (e.g. from paving.materials() with paving.mirror = true) to receive the street mirror.
func street(materials: Array) -> void:
	var live := _live_streets()
	for mat in materials:
		if not mat is ShaderMaterial or mat in live:
			continue
		bind(mat)
		if _wet: mat.set_shader_parameter("anka_mirror_on", 1.0)
		_streets.append(weakref(mat))
		live.append(mat)


func _live_streets() -> Array[ShaderMaterial]:
	var live: Array[ShaderMaterial] = []
	for ref in _streets:
		var mat: ShaderMaterial = ref.get_ref()
		if mat == null: continue
		_streets[live.size()] = ref
		live.append(mat)
	_streets.resize(live.size())
	return live


func _select(water: ShaderMaterial, roads: bool) -> void:
	if _water != water:
		if _water: _water.set_shader_parameter("anka_mirror_on", 0.0)
		_water = water
		if _water: _water.set_shader_parameter("anka_mirror_on", 1.0)
	if roads != _wet:
		_wet = roads
		for mat in _live_streets(): mat.set_shader_parameter("anka_mirror_on", float(roads))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active() else SubViewport.UPDATE_DISABLED


func _stop() -> void:
	_select(null, false)
	_active_level = 0.0


## Update mirror camera and active materials for the current frame. Pass `now = true` after a camera cut or for captures.
func step(wet := 0.0, now := false) -> void:
	if not on or not is_instance_valid(_watched) or not _watched.is_inside_tree():
		_stop()
		return
	var seen: Camera3D = _watched as Camera3D if _watched is Camera3D else _watched.get_viewport().get_camera_3d()
	if seen == null:
		_stop()
		return
	var at := seen.global_position
	if now or _turn % maxi(check_every, 1) == 0 or at.distance_to(_stood) > 2.0 or _faced.dot(seen.global_basis.z) < 0.97:
		if not _streets.is_empty(): _live_streets()
		_look(seen, at)
		_stood = at
		_faced = seen.global_basis.z
	_turn += 1
	var roads := wet > wet_threshold and _least > water_priority and at.y < max_street_height and not _streets.is_empty()
	_select(null if roads else _found.get("look"), roads)
	var level := float(_found.level) if _water else 0.0
	_active_level = level
	if not active():
		return
	var port := seen.get_viewport()
	var base_size: Vector2 = Vector2(port.get_visible_rect().size) if port is SubViewport else Vector2((port as Window).size)
	var size := base_size * port.scaling_3d_scale * fine
	var whole := Vector2i(size.ceil()).max(Vector2i(16, 16))
	if _view.size != whole:
		_view.size = whole
	_eye.cull_mask = cull_mask
	_eye.fov = seen.fov
	_eye.near = seen.near
	_eye.far = minf(seen.far, max_far)
	_eye.keep_aspect = seen.keep_aspect
	# Reflect across y = level, then flip X so the basis stays right-handed (not inside-out).
	var b := seen.global_basis
	var flip_y := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	_eye.global_transform = Transform3D(Basis(-flip_y.call(b.x), flip_y.call(b.y), flip_y.call(b.z)), Vector3(at.x, 2.0 * level - at.y, at.z))
	if _source_env and _air:
		for what in ["ambient_light_color", "ambient_light_energy", "ambient_light_sky_contribution", "fog_light_color", "fog_density"]:
			_air.set(what, _source_env.get(what))


## Texture rendered by the mirror SubViewport.
func texture() -> Texture2D:
	return _view.get_texture()


## True when the mirror viewport is actively rendering for water or wet streets.
func active() -> bool:
	return _wet or _water != null


## World Y height of the currently active mirror plane.
func active_level() -> float:
	return _active_level


## Current SubViewport pixel dimensions.
func viewport_size() -> Vector2i:
	return _view.size


## Extract world-space triangle vertices of one surface of a Mesh (in local space; multiply by node.global_transform).
static func surface_faces(mesh: Mesh, surface: int) -> PackedVector3Array:
	var data := mesh.surface_get_arrays(surface)
	var corners: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	if data[Mesh.ARRAY_INDEX] == null:
		return corners
	var out := PackedVector3Array()
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	out.resize(indices.size())
	for i in indices.size():
		out[i] = corners[indices[i]]
	return out


func _exit_tree() -> void:
	_stop()


func _look(seen: Camera3D, at: Vector3) -> void:
	_found = {}
	_least = reach
	if _places.is_empty():
		return
	var planes := seen.get_frustum()
	var free := {}
	var around := ceili(reach / cell)
	var here := Vector2i((Vector2(at.x, at.z) / cell).floor())
	for x in range(-around, around + 1):
		for z in range(-around, around + 1):
			var row: int = _plan.get(here + Vector2i(x, z), -1)
			if row < 0:
				continue
			var middle := Vector3((here.x + x + 0.5) * cell, float(_places[row].level), (here.y + z + 0.5) * cell)
			var away := maxf(Vector2(middle.x - at.x, middle.z - at.z).length() - cell * 0.7, 0.0)
			if away >= _least or planes.any(func(plane: Plane): return plane.distance_to(middle) > cell * 0.75):
				continue
			if sight.is_valid() and not _seen_from(at, middle, free):
				continue
			_least = away
			_found = _places[row]


## Whether any corner or the middle of a cell of water can be seen past the houses. `free` keeps what was asked in this look.
func _seen_from(at: Vector3, middle: Vector3, free: Dictionary) -> bool:
	for corner: Vector2 in [Vector2.ZERO, Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		var to := Vector2(middle.x - at.x, middle.z - at.z) + corner * cell
		var way := floori(to.angle() / TAU * ways)
		# One direction to either side as well, so that it is there just before it comes around a corner.
		for beside in [way, way - 1, way + 1]:
			if not free.has(beside): free[beside] = sight.call(at, Vector2.from_angle((beside + 0.5) / ways * TAU), reach + cell)
			if free[beside] >= to.length(): return true
	return false


func _lay(faces: PackedVector3Array, row: int) -> void:
	for i in range(0, faces.size() - 2, 3):
		var a := Vector2(faces[i].x, faces[i].z) / cell
		var b := Vector2(faces[i + 1].x, faces[i + 1].z) / cell
		var c := Vector2(faces[i + 2].x, faces[i + 2].z) / cell
		for corner in [a, b, c]:
			_plan[Vector2i(corner.floor())] = row
		var from := Vector2i(a.min(b).min(c).floor())
		var to := Vector2i(a.max(b).max(c).floor())
		if to - from == Vector2i.ZERO:
			continue
		for x in range(from.x, to.x + 1):
			for z in range(from.y, to.y + 1):
				if Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, z + 0.5), a, b, c):
					_plan[Vector2i(x, z)] = row

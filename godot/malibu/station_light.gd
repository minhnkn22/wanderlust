extends Node
# Malibu's adapter for Atum World rooms. It stands the roadside café recipe
# at each station, hands over the baked meshes around it with their real
# colours and tells the room about the sun. The recipe is plain data in the
# station's frame (godot/regions/roadside_cafe.json).
const Room := preload("res://addons/anka_world/environment/room.gd")

var rooms: Array[Room] = []
var recipe: Dictionary
var night := 0.0
## Names of materials with a surface inside a room.
var near := {}
var _means := {}
var _scenery


static func available(args := OS.get_cmdline_user_args(), device := Room.Bounce.available()) -> bool:
	return device and not args.has("--economy") and not args.has("--no-bounce") and ResourceLoader.exists("res://landscape.gd")


func setup(scenery, stations: Array, path: String) -> void:
	_scenery = scenery
	recipe = JSON.parse_string(FileAccess.get_file_as_string(path))
	for station in stations:
		var room := Room.new()
		add_child(room)
		room.setup(Transform3D(Basis(Vector3.UP, station.angle), scenery.vector(station.position)), recipe)
		rooms.append(room)


# Linear diffuse colour of a baked material, on average.
func _albedo(spec: Dictionary, material: Material) -> Color:
	if recipe.albedo.has(spec.kind):
		var c: Array = recipe.albedo[spec.kind]
		return Color(c[0], c[1], c[2])
	var out := Color.WHITE
	if material is BaseMaterial3D: out = material.albedo_color.srgb_to_linear()
	if spec.map:
		if not _means.has(spec.map):
			var image: Image = _scenery.texture(spec.map).get_image()
			if image.is_compressed(): image.decompress()
			image.clear_mipmaps()
			image.convert(Image.FORMAT_RGBA8)
			image.resize(16, 16, Image.INTERPOLATE_TRILINEAR)
			var sum := Color(0, 0, 0, 0)
			for y in 16:
				for x in 16: sum += image.get_pixel(x, y).srgb_to_linear()
			_means[spec.map] = sum / 256.0
		out *= _means[spec.map]
	return out


func add_mesh(mesh: Mesh, at: Transform3D, spec: Dictionary, material: Material) -> void:
	if spec.transparent and _within(mesh, at): near[material.resource_name] = true
	if spec.transparent or spec.kind in ["canopy", "glass"]: return
	# Bulbs, screens and lit signs glow by themselves. Printed boards indoors
	# are ordinary paint.
	if spec.unlit and not printed(mesh, at, spec): return
	var tinted: bool = spec.vertex and not recipe.albedo.has(spec.kind)
	for room in rooms: room.add_mesh(mesh, at, _albedo(spec, material), tinted)


## Something that stands there and is not part of the baked scenery, as a plain box.
func add_box(box: BoxMesh, at: Transform3D, albedo: Color) -> void:
	for room in rooms: room.add_mesh(box, at, albedo)


## The browser game draws every sign unlit, because it has no light indoors.
## Inside a room that has some, a printed board or mural is lit like a wall.
func printed(mesh: Mesh, at: Transform3D, spec: Dictionary) -> bool:
	return spec.unlit and spec.map and _within(mesh, at)


# The exact extent in the station's own axes. A box around a box, turned,
# would put a sign on the wall outside it.
func _within(mesh: Mesh, at: Transform3D) -> bool:
	var low := Room._vector(recipe.inside.low)
	var high := Room._vector(recipe.inside.high)
	var space := AABB(low, high - low).grow(0.1)
	for room in rooms:
		var local: Transform3D = room.transform.affine_inverse() * at
		if not space.intersects(local * mesh.get_aabb()): continue
		var inside := true
		for i in mesh.get_surface_count():
			for p in local * (mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				if not space.has_point(p):
					inside = false
					break
			if not inside: break
		if inside: return true
	return false


func build() -> void:
	for room in rooms: room.build()


func bind(material: ShaderMaterial) -> void:
	# One café stands in this corridor. A second needs its own materials or
	# a volume that moves between them.
	if not rooms.is_empty(): rooms[0].bind(material)


## Before the sky and exposure are set for this frame.
func adapt(eye: Vector3, dt: float, cut: bool) -> float:
	var level := 1.0
	for room in rooms: level = minf(level, room.adapt(eye, dt, cut))
	return level


func sync(eye: Vector3, rig, hurry: bool) -> void:
	for room in rooms: room.update(eye, night, rig.sun_direction, rig.sun_light(), rig.sky_light(), hurry)


func settling() -> bool:
	return rooms.any(func(room): return room.settling())

extends Node3D
## The bend of Dewey Street round the guest room, in the same frame as sm_dewey.tscn: put both at the same place. sources/venues/sm_dewey says
## what of it is measured.
##
##   var block := preload("res://story/places/sm_dewey_block.gd").new()
##   add_child(block)
##   rig.sun_direction = clock.sun().rotated(Vector3.UP, block.north())      # the house does not stand on the compass
##   block.set_hour(8.1); block.lit_by(rig)
##   block.attach_to(town.footing)                                            # walls of the houses, as story/shell.gd does it
##   block.carry(ride.car, rig.sun)                                           # its shadow, and whether it stands in one
##   block.height(x, z)                                                       # ground under feet and wheels, in this node's metres
const HERE := "res://data/story/sm_dewey/"
const Grove := preload("res://addons/anka_world/planting/grove.gd")
const Distant := preload("res://addons/anka_world/vehicles/distant.gd")
const Homes := preload("res://addons/anka_world/architecture/homes.gd")
const SHADED := 1 << 9
const SHELF := "res://assets/cars"

var told := {}
var grove := Grove.new()
var parked := Distant.new()
var homes := Homes.new()   # the houses round it. My own is in the block, whose openings are those of its rooms
var hour := 8.1
var _worn: Array[ShaderMaterial] = []
var _lamps: Array[Light3D] = []
var _feet := PackedByteArray()
var _side := 0
var _shade: Image
var _when := Vector3(1, 0, 0)
var _under: Array[ShaderMaterial] = []   # what the car can throw its shadow on


## How far the sun of clock.gd, which knows only north, has to be turned about Y for this frame.
func north() -> float:
	if told.is_empty(): _read()
	return -atan2(-told.east[1], told.east[0])


func _read() -> void:
	told = JSON.parse_string(FileAccess.get_file_as_string(HERE + "block.json"))
	_feet = FileAccess.get_file_as_bytes(HERE + "ground.bin")
	_side = roundi(sqrt(_feet.size()/2.0))


func _ready() -> void:
	if told.is_empty(): _read()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var block_bytes := FileAccess.get_file_as_bytes(HERE + "block.glb.bin")
	var ok := doc.append_from_buffer(block_bytes, "", state) == OK
	block_bytes.clear()
	if not ok:
		push_error("The block cannot be read")
		return
	var scene := doc.generate_scene(state)
	state = null
	doc = null
	add_child(scene)
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for i in node.mesh.get_surface_count(): node.set_surface_override_material(i, _material(node.mesh.surface_get_material(i).resource_name))
	_mend_leaves()
	add_child(grove)
	if grove.open(HERE + "plants", {"near": 16.0, "mid": 66.0, "breeze": .07, "scene_fog": true, "mid_shadows": false}):
		for kind: String in told.plants: grove.plant(kind, PackedFloat32Array(told.plants[kind]))
		grove.finish()
	homes.reach = 400.0
	homes.fine = 40.0
	homes.stucco(load("res://story/places/sm_dewey/stucco.jpg"), load("res://story/places/sm_dewey/stucco_n.png"), 1.7, Color(.934, .934, .934))
	add_child(homes)
	homes.open(HERE.trim_suffix("/"))
	_park()
	for l: Array in told.lights:
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(l[0], l[2], l[1])
		lamp.rotation.x = -PI/2.0
		lamp.spot_range = 26.0
		lamp.spot_angle = 68.0
		lamp.light_color = Color(1.0, .82, .60)
		lamp.light_energy = 5.0
		lamp.visible = false
		add_child(lamp)
		_lamps.append(lamp)
	for l: Array in told.get("porch", []):
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(l[0], l[2], l[1])
		lamp.omni_range = 5.5
		lamp.light_color = Color(1.0, .74, .46)
		lamp.set_meta("power", 1.1)
		lamp.visible = false
		add_child(lamp)
		_lamps.append(lamp)
	set_hour(hour)


# The engine pinned here (da9b3ff7) asks its leaves for textureQueryLod, which a browser has not got, and they would be white. Its main has ANKA_SMALLER
# for it, copied here, and tools that turn colours for the simple renderer. TODO: gone with the next pin, together with the line that calls it.
func _mend_leaves() -> void:
	if RenderingServer.get_current_rendering_method() != "gl_compatibility": return
	if not "textureQueryLod" in (load("res://addons/anka_world/planting/leaf.gdshader") as Shader).code: return
	for id in ["leaf", "far", "stem"]:
		var shader: Shader = load("res://addons/anka_world/planting/%s.gdshader" % id)
		var code := shader.code.replace("textureQueryLod(map, UV).x", "anka_steps(vec2(textureSize(map, 0)), UV)")
		code = code.replace("vec4 leaf = texture(map, UV);", "vec4 leaf = texture(map, UV); leaf.rgb = to_linear(leaf.rgb);").replace("vec3 colour = tone *", "vec3 colour = to_linear(tone) *")
		# A pixel given up before the pictures are read spoils the size its neighbours read: a rectangle of dots round a tree that trades places.
		var gives_up := "	if (!anka_mine(share, FRAGCOORD.xy)) discard;\n"
		code = code.replace(gives_up, "")
		var end := code.rfind("}")
		code = code.substr(0, end) + gives_up + "	ALBEDO = to_srgb(ALBEDO);\n	EMISSION = to_srgb(EMISSION);\n}\n"
		shader.code = code.replace("void vertex() {", """#include "res://addons/anka_world/roomlight/roomlight.gdshaderinc"
float anka_steps(vec2 pixels, vec2 uv) {
	vec2 a = dFdx(uv)*pixels, b = dFdy(uv)*pixels;
	float p = dot(a, a), q = dot(b, b);
	return .5*log2(max(max(min(p, q), max(p, q)/16.), 1e-8));
}

void vertex() {""")


# They stand further off than one gets near on foot in this part of the story, so their light copies are enough.
func _park() -> void:
	add_child(parked)
	parked.begin()
	for car: Dictionary in told.cars:
		var folder := SHELF.path_join(car.car)
		if parked.add(folder): parked.put(folder, Transform3D(Basis(Vector3.UP, car.yaw-PI/2.0), Vector3(car.at[0], car.y, car.at[1])), Color(car.paint), 0)
	parked.finish()


func _vector(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])


func _material(finish: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	_worn.append(m)
	m.set_shader_parameter("shade", load(HERE + "shade.png"))
	m.set_shader_parameter("half_size", told.half)
	for id in ["zero", "east", "south"]: m.set_shader_parameter(id, Vector2(told[id][0], told[id][1]))
	var level := finish == "ground" or finish == "soil" or finish.begins_with("paint") or finish.begins_with("concrete")
	if level: _under.append(m)
	if finish == "ground":
		m.shader = preload("sm_dewey/ground.gdshader")
		m.set_shader_parameter("land", load(HERE + "land.jpg"))
		m.set_shader_parameter("kinds", load(HERE + "kinds.png"))
		m.set_shader_parameter("grit", load(HERE + "grit.jpg"))
		m.set_shader_parameter("grit_relief", load(HERE + "grit_n.png"))
		m.set_shader_parameter("grit_mean", told.finishes.soil.mean[0])
		return m
	if finish == "things" or finish == "blades":
		m.shader = preload("sm_dewey_block/things.gdshader") if finish == "things" else preload("sm_dewey_block/blades.gdshader")
		m.set_shader_parameter("sheet", load(HERE + "things.png"))
		return m
	var look: Dictionary = told.finishes[finish]
	if finish == "link":
		m.shader = preload("sm_dewey_block/link.gdshader")
		m.set_shader_parameter("tint", _vector(look.rgb))
		return m
	m.shader = preload("sm_dewey/block.gdshader")
	m.set_shader_parameter("tint", _vector(look.rgb))
	m.set_shader_parameter("roughness", look.rough)
	m.set_shader_parameter("shine", look.get("shine", .4))
	m.set_shader_parameter("metres", look.get("metres", 1.0))
	m.set_shader_parameter("flat_ground", level)
	m.set_shader_parameter("windows", finish.begins_with("pane."))
	if finish.begins_with("paint"): m.set_shader_parameter("lift", .0004)
	if finish == "wire": m.set_shader_parameter("least", .00048)
	if look.has("worn"):
		m.set_shader_parameter("worn", look.worn)
		m.set_shader_parameter("land", load(HERE + "land.jpg"))
		m.set_shader_parameter("grit", load(HERE + "grit.jpg"))
	if look.has("glow"): m.set_shader_parameter("glow", _vector(look.glow))
	if look.has("map"):
		m.set_shader_parameter("picture", load(look.map))
		m.set_shader_parameter("mean", _vector(look.mean))
	if look.has("relief"):
		m.set_shader_parameter("relief", load(look.relief))
		m.set_shader_parameter("rough_relief", true)
	return m


func set_hour(h: float) -> void:
	hour = fposmod(h, 24.0)
	var a: Array = told.hours
	var when := Vector3.ZERO
	if hour <= a[0]: when.x = smoothstep(a[0]-1.9, a[0]-.2, hour)
	elif hour <= a[1]: when = Vector3(1, 0, 0).lerp(Vector3(0, 1, 0), inverse_lerp(a[0], a[1], hour))
	elif hour <= a[2]: when = Vector3(0, 1, 0).lerp(Vector3(0, 0, 1), inverse_lerp(a[1], a[2], hour))
	else: when.z = 1.0-smoothstep(a[2]+.2, a[2]+1.4, hour)
	_when = when
	var night := maxf(1.0-smoothstep(5.9, 6.6, hour), smoothstep(17.7, 18.4, hour))
	for m in _worn:
		m.set_shader_parameter("when", when)
		m.set_shader_parameter("night", night)
	for lamp in _lamps:
		lamp.visible = night > .05
		lamp.light_energy = lamp.get_meta("power", 5.0)*night


## After the rig's update_light(): leaves let some of the light through.
func lit_by(rig: Node) -> void:
	for m in _worn: m.set_shader_parameter("sky_tone", rig.sky_light())
	var way: Vector3 = (global_basis.inverse()*rig.sun_direction).normalized()
	for m in _worn: m.set_shader_parameter("sun_way", way)
	# As sm_streets.gd lights the houses of the town.
	var high: float = rig.sun_direction.y
	var day := smoothstep(-.06, .12, high)
	var above: Vector3 = rig.sky_light()
	var level: Vector3 = above.lerp(rig.sun_light(), .3)
	homes.light(Color(above.x, above.y, above.z)*1.15, Color(level.x, level.y, level.z), day, 1.0-day)
	grove.light(rig.sun_light()*maxf(rig.sun_direction.y, 0.0)+rig.sky_light())


## Whether the sun reaches the ground there now, 0 to 1.
func sunlit(x: float, z: float) -> float:
	if _shade == null:
		_shade = load(HERE + "shade.png").get_image()
		if _shade.is_compressed(): _shade.decompress()
		_shade.resize(512, 512, Image.INTERPOLATE_BILINEAR)
	var g := Vector2(told.zero[0], told.zero[1])+Vector2(told.east[0], told.east[1])*x+Vector2(told.south[0], told.south[1])*z
	var p := (g/(2.0*float(told.half))+Vector2.ONE*.5)*512.0
	if p.x < 0.0 or p.y < 0.0 or p.x >= 512.0 or p.y >= 512.0: return 1.0
	var c := _shade.get_pixelv(Vector2i(p))
	return clampf(c.r*_when.x+c.g*_when.y+c.b*_when.z, 0.0, 1.0)


## The one car that moves, every frame or whenever it has: it throws its shadow, and stands in that of houses and trees. `sun` is the rig's light.
## Its meshes go to a render layer of their own while they are in the shade, which the sun leaves out.
func carry(car: Node3D, sun: DirectionalLight3D) -> void:
	var at := to_local(car.global_position)
	var yaw := (global_basis.inverse()*car.global_basis).get_euler().y
	for m in _under: m.set_shader_parameter("car", Vector4(at.x, at.z, sin(yaw), cos(yaw)))
	var layer := 1 if sunlit(at.x, at.z) > .5 else SHADED
	if car.get_meta("layer", 1) == layer: return
	car.set_meta("layer", layer)
	sun.light_cull_mask &= ~SHADED
	for node in car.find_children("*", "GeometryInstance3D", true, false): node.layers = layer


## How a car stands there whose front looks along -z turned by `yaw`: on the slope under its four wheels, 2.9 m by 1.6 m apart.
func stand(x: float, z: float, yaw: float) -> Transform3D:
	var turn := Basis(Vector3.UP, yaw)
	var touch: Array = [Vector3(-.8, 0, -1.45), Vector3(.8, 0, -1.45), Vector3(-.8, 0, 1.45), Vector3(.8, 0, 1.45)].map(func(w):
		var p: Vector3 = turn*w+Vector3(x, 0, z)
		return Vector3(p.x, height(p.x, p.z), p.z))
	var ahead: Vector3 = touch[0]+touch[1]-touch[2]-touch[3]
	var right: Vector3 = touch[1]+touch[3]-touch[0]-touch[2]
	var up := right.cross(ahead).normalized()
	return Transform3D(Basis(right.normalized(), up, right.normalized().cross(up)), (touch[0]+touch[1]+touch[2]+touch[3])/4.0)


func height(x: float, z: float) -> float:
	var g := Vector2(told.zero[0], told.zero[1])+Vector2(told.east[0], told.east[1])*x+Vector2(told.south[0], told.south[1])*z
	var p := ((g+Vector2.ONE*float(told.half))/(2.0*float(told.half))*_side).clamp(Vector2.ZERO, Vector2.ONE*(_side-1.001))
	var i := int(p.x)
	var j := int(p.y)
	var read := func(a: int, b: int) -> float: return _feet.decode_s16((b*_side+a)*2)/1000.0
	return lerpf(lerpf(read.call(i, j), read.call(i+1, j), p.x-i), lerpf(read.call(i, j+1), read.call(i+1, j+1), p.x-i), p.y-j)


## Walls of the houses round about, for footing.gd. My own house's are in sm_dewey.tscn as far as its rooms go.
func attach_to(ground) -> void:
	for k in told.solids.size():
		var s: Dictionary = told.solids[k]
		if s.get("walked", false): continue
		var r: Array = s.ring.map(func(p): return Vector2(p[0], p[1]))
		var middle: Vector2 = (r[0]+r[2])*.5
		var along: Vector2 = r[1]-r[0]
		ground.blocks["sm_dewey_block:%d" % k] = {"at": global_transform*Vector3(middle.x, (s.low+s.high)*.5, middle.y),
			"size": Vector3(along.length(), s.high-s.low, r[0].distance_to(r[3])), "rotation": global_basis.get_euler().y-along.angle(), "kind": "wall"}


## The square it covers, along the compass and counted from the room's zero, for story/shell.gd.
func square() -> Rect2:
	var half: float = told.half
	return Rect2(-half-told.zero[0], -half-told.zero[1], 2.0*half, 2.0*half)


func detach_from(ground) -> void:
	for k in told.solids.size(): ground.blocks.erase("sm_dewey_block:%d" % k)


func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	var eye := to_local(camera.global_position)
	grove.update(eye)

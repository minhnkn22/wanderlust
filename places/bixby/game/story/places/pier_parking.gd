extends "res://addons/anka_world/streets/lot.gd"
## Malibu's native lot, in the local frame and vertical datum of this drive.
const Landing := preload("malibu_landing.gd")
const Parked := preload("res://addons/anka_world/streets/lot_cars.gd")
const StreetLamp := preload("res://addons/anka_world/props/street_lamp.gd")
const Bench := preload("res://addons/anka_world/props/bench.gd")
const LampGlass := preload("res://addons/anka_world/props/lamp_glass.gdshader")
const DATA := "res://data/story/malibu_parking/lot.json"
const NAME := &"PierParking"
var standing: Parked
var _lamps: Array[SpotLight3D] = []
var _glass := ShaderMaterial.new()
var _part: Node3D
var _draw_cars := false


static func stands_on(part: Node3D) -> bool:
	return part.id == Landing.place().stretch and not part.has_node(NodePath(NAME))


func setup(part: Node3D) -> bool:
	if not stands_on(part) or not read(DATA):
		queue_free()
		return false
	_part = part
	name = NAME
	part.add_child(self)
	add_to_group("coastal_lights")
	var look: Dictionary = part.get_parent().look
	var scans = look.get("scans")
	if scans:
		for key: String in ["asphalt","road","paving","kerb","concrete"]:
			var tar := key == "asphalt" or key == "road"
			var surface := "clean_asphalt" if tar else "concrete_wall_008"
			finishes[key] = PLAIN[key].merged({"scan":{"grain":scans.picture(surface,"diff"),
				"relief":scans.picture(surface,"nor_gl"), "metres":float(scans.rows[surface].metres[0])},
				"strength":.73 if tar else .45})
	draw()
	for mat in materials:
		part.materials.append(mat)
		if look.has("bind"): look.bind.call(mat)
		mat.set_shader_parameter("anka_origin",Vector2(part.at)-Vector2(part.position.x,part.position.z))
	part.town.footing.places.append({"at":self,"height":height})
	var boxes := []
	_furnish(boxes)
	_cars(look.get("parking",[]))
	part.town.footing.add_boxes(boxes)
	_meshes.clear()
	return true


func has_point(point: Vector2) -> bool:
	if point.x < bounds.position.x or point.x > bounds.end.x or point.y < bounds.position.z or point.y > bounds.end.z:
		return false
	return is_finite(height(point.x, point.y)) and not is_finite(_part.scene.road_height(point.x,point.y))


func photo_at(local_at: Vector3) -> String:
	return Landing.place().photo_stop if has_point(Vector2(local_at.x,local_at.z)) else ""


func _furnish(boxes: Array) -> void:
	_glass.shader = LampGlass
	var steel := StandardMaterial3D.new()
	steel.metallic = .54
	steel.roughness = .43
	steel.vertex_color_use_as_albedo = true
	var trim := StandardMaterial3D.new()
	trim.vertex_color_use_as_albedo = true
	var cedar := StandardMaterial3D.new()
	cedar.albedo_color = Color("596966")
	for thing: Dictionary in things:
		var body := MeshInstance3D.new()
		var at := place(thing)
		var solid := Vector3(.27,2.,.27)
		var centre := Vector3.UP
		match thing.kind:
			"lamp":
				var style := {"height":thing.height,"arm":thing.arm}
				body.mesh = StreetLamp.build(style,steel,_glass)
				var beam := SpotLight3D.new()
				beam.transform = at * StreetLamp.lens(style)
				beam.light_color = Color("ffe2bd")
				beam.spot_range = 21.
				beam.spot_angle = 54.
				beam.distance_fade_enabled = true
				beam.distance_fade_begin = 85.
				beam.distance_fade_length = 32.
				_lamps.append(beam)
				add_child(beam)
			"bench":
				body.mesh = Bench.build({},steel,trim)
				at = at.rotated_local(Vector3.UP,PI)
				solid = Vector3(Bench.length({}),.81,.7)
				centre = Vector3.UP*.4
			"wall":
				var end := Vector3(thing.end[0],thing.end[1],thing.end[2])
				var way := end-at.origin
				var wall := BoxMesh.new()
				solid = Vector3(.2,thing.height+.6,way.length())
				wall.size = solid
				at = Transform3D(Basis.looking_at(way),(at.origin+end)*.5+Vector3.UP*(thing.height*.5-.3))
				centre = Vector3.ZERO
				body.mesh = wall
				body.material_override = trim
			"bin":
				var bin := CylinderMesh.new()
				bin.top_radius = .29
				bin.bottom_radius = .28
				bin.height = 1.03
				bin.radial_segments = 12
				at.origin.y += .515
				body.mesh = bin
				body.material_override = cedar
				solid = Vector3(.57,1.03,.57)
				centre = Vector3.ZERO
			_:
				body.free()
				continue
		body.transform = at
		body.visibility_range_end = 540. if thing.kind == "lamp" else 164.
		add_child(body)
		boxes.append({"at":at*centre,"size":solid,"rotation":body.rotation.y})
	light(0.)


func _cars(specs: Array) -> void:
	var models := []
	for model: Dictionary in specs:
		if not FileAccess.file_exists(model.folder.path_join("far.glb.bin")): continue
		for paint in model.paints:
			models.append({"folder":model.folder,"paint":paint})
	if models.is_empty(): return
	standing = Parked.new()
	add_child(standing)
	standing.near = 15.
	standing.whole = 2
	standing.plain = 72.
	standing.reach = 390.
	standing.cast = 55.
	standing.place(parked(11,.34,models),models)
	for car in standing.cars:
		var high := float(car.sheet.size[2])
		_part.town.footing.blocks[str(NAME) + str(car.stall)] = {"at":car.at.origin+Vector3.UP*high*.5,
			"size":Vector3(2.*car.half.x,high,2.*car.half.y),"rotation":car.at.basis.get_euler().y}
	_draw_cars = true


func all() -> void:
	if _draw_cars:
		standing.draw()
		_draw_cars = false


func _process(_dt: float) -> void:
	if not standing or not _part.scene: return
	var eye := get_viewport().get_camera_3d()
	if eye:
		var p := to_local(eye.global_position)
		if _draw_cars and bounds.get_center().distance_to(p) < 590.: all()
		if not _draw_cars: standing.sync(p)


func light(night: float) -> void:
	_glass.set_shader_parameter("night",night)
	for beam in _lamps:
		beam.visible = night > .02
		beam.light_energy = 52.*night

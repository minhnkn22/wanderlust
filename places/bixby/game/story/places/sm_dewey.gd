extends Node3D
## The guest room on Dewey Street. The scene beside this script carries what story/shell.gd reads: floors, solids,
## the door and the anchors. None of those boxes is drawn. This script puts the furnished room in their place,
## gives it its baked light, and moves what moves: the door, the blinds, the lamps, the clock.
##
## It needs no autoload and no other node. A story may call `set_hour`, `toggle_blinds`, `toggle_lamps`
## and `ring`; without them the room stands at 8:06 with its lamps on.
const HERE := "res://story/places/sm_dewey/"
## Light at hours of a clear day: sky and lamps in the units of the bake.
const DAY := [
	[0.0, Vector3(.012, .016, .030)], [5.6, Vector3(.012, .016, .030)], [6.6, Vector3(1.5, 1.7, 2.3)],
	[8.1, Vector3(15.0, 14.6, 14.2)], [12.0, Vector3(18.0, 17.4, 16.4)], [16.5, Vector3(13.0, 11.8, 10.2)],
	[17.4, Vector3(2.6, 2.0, 1.9)], [18.0, Vector3(.30, .32, .52)], [18.8, Vector3(.012, .016, .030)], [24.0, Vector3(.012, .016, .030)],
]
const ROOMS := {"bedroom": "a", "bath": "b"}
const LAMP := 8.5
const OPEN_ANGLE := -1.75
## An eye that has got used to the street finds a room dim, and the porch belongs to the street: shares of the light indoors.
const FROM_OUTSIDE := .09
const PORCH := .065
const TILT := {"open": .2443, "shut": 1.22}

var hour := 8.1
var lamps := true
var blinds_open := true
var ringing := false

var _worn: Array[ShaderMaterial] = []
var _porch: Array[ShaderMaterial] = []
var _used_to := 1.0
var _slats: ShaderMaterial
var _clock: ShaderMaterial
var _lamp_glass: Array[ShaderMaterial] = []
var _leaf: Node3D
var _door: MeshInstance3D
var _pages := {}
var _told := {}
var _lamp_now := 1.0
var _blind_now := 0.0


func _ready() -> void:
	for group in ["Floors", "Solids"]:
		for box: MeshInstance3D in get_node(group).get_children():
			box.layers = 0
			box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if box.get_meta(&"door", false): _door = box
	_told = JSON.parse_string(FileAccess.get_file_as_string(HERE + "room.json"))
	var model: Node3D = load(HERE + "room.glb").instantiate()
	model.name = "Room"
	add_child(model)
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var page: int = _told.pages.get(String(node.name).trim_suffix("0"), 0)
		for i in node.mesh.get_surface_count():
			node.set_surface_override_material(i, _material(node.mesh.surface_get_material(i).resource_name, page, String(node.name).begins_with("Slats"), String(node.name).begins_with("Porch")))
	_hang_door(model)
	_door.visibility_changed.connect(_swing)
	_show_light()


func _texture(file: String) -> Texture2D:
	return load(HERE + file)


func _vector(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _material(finish: String, page: int, slat: bool, porch: bool) -> ShaderMaterial:
	var key := "%s/%d/%s/%s" % [finish, page, slat, porch]
	if _pages.has(key): return _pages[key]
	var look: Dictionary = _told.finishes[finish]
	var m := ShaderMaterial.new()
	_pages[key] = m
	m.set_shader_parameter("tint", _vector(look.tint))
	if look.glow > 0.0:
		m.shader = preload("sm_dewey/glow.gdshader")
		m.set_shader_parameter("kind", {"screen": 1, "digits": 2}.get(finish, 0))
		if finish == "screen": m.set_shader_parameter("picture", _texture("screen.jpg"))
		if finish == "digits": _clock = m
		m.set_shader_parameter("power", {"screen": 1.0, "digits": 1.4}.get(finish, 5.0))
		if not finish in ["screen", "digits"]: _lamp_glass.append(m)
		return m
	m.shader = preload("sm_dewey/room.gdshader")
	if look.opacity < 1.0:
		m.shader = preload("sm_dewey/glass.gdshader")
		m.set_shader_parameter("glare", .10)
	if slat:
		m.shader = preload("sm_dewey/slats.gdshader")
		_slats = m
		for id in _told.slats: m.set_shader_parameter(id, _told.slats[id])
		m.set_shader_parameter("turn", TILT.open)
	m.set_shader_parameter("roughness", look.rough)
	m.set_shader_parameter("metal", look.metal)
	m.set_shader_parameter("scale", look.scale)
	if look.map: m.set_shader_parameter("picture", _texture(look.map + ".jpg"))
	if look.relief:
		m.set_shader_parameter("relief", _texture(look.relief + "_n.png"))
		m.set_shader_parameter("relief_scale", look.relief_scale)
		m.set_shader_parameter("relief_depth", 1.0)
	m.set_shader_parameter("light_page", _texture("light%d.png" % page))
	m.set_shader_parameter("tint_page", _texture("tint%d.png" % page))
	m.set_shader_parameter("light_scale", _vector(_told.scales[page]))
	m.set_shader_parameter("reach", _told.reach)
	for room: String in ROOMS:
		var to: String = ROOMS[room]
		m.set_shader_parameter(room + "_sky", _texture(room + "_sky.png"))
		m.set_shader_parameter(room + "_lamp", _texture(room + "_lamp.png"))
		for id in ["low", "high", "eye"]: m.set_shader_parameter("%s_%s" % [id, to], _vector(_told.rooms[room][id]))
	(_porch if porch else _worn).append(m)
	return m


## The leaf turns about its own hinge: a pivot stands there and the leaf hangs in it.
func _hang_door(model: Node3D) -> void:
	_leaf = Node3D.new()
	_leaf.position = _vector(_told.hinge)
	model.add_child(_leaf)
	var leaf: MeshInstance3D = model.find_child("Entrance*", true, false)
	leaf.reparent(_leaf, false)
	leaf.position = -_leaf.position


func _swing() -> void:
	if not is_inside_tree(): return
	var to := 0.0 if _door.visible else OPEN_ANGLE
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(_leaf, "rotation:y", to, .85)


func _sky_light() -> Vector3:
	for i in range(1, DAY.size()):
		if hour <= DAY[i][0]:
			return DAY[i-1][1].lerp(DAY[i][1], inverse_lerp(DAY[i-1][0], DAY[i][0], hour))
	return DAY[0][1]


func _show_light() -> void:
	# With the lamps off by night the eye opens: it finds its way by the screen and by what comes through the window.
	var dark := (1.0-_lamp_now)*(1.0-smoothstep(.1, 1.5, _sky_light().y))
	# Shut slats keep out four fifths of the day.
	var day := _sky_light()*lerpf(1.0, .2, _blind_now)*(1.0+9.0*dark)
	# By night the lantern beside it lights the porch.
	var lantern := Vector3(1.0, .62, .30)*.34*maxf(1.0-smoothstep(5.9, 6.6, hour), smoothstep(17.7, 18.4, hour))
	for m in _porch:
		m.set_shader_parameter("dewey_sky", _sky_light()*PORCH+lantern)
		m.set_shader_parameter("dewey_lamp", Vector3.ONE*LAMP*_lamp_now*PORCH)
	for m in _worn:
		m.set_shader_parameter("dewey_sky", day*_used_to)
		m.set_shader_parameter("dewey_lamp", Vector3.ONE*LAMP*_lamp_now*_used_to)
		m.set_shader_parameter("dewey_screen", Vector3(.40, .51, .56)*dark)
	for m in _lamp_glass: m.set_shader_parameter("power", lerpf(.01+.24*clampf(_sky_light().y/14.0, 0.0, 1.0), 5.0, _lamp_now))
	if _slats: _slats.set_shader_parameter("turn", lerpf(TILT.open, TILT.shut, _blind_now))
	if _clock: _clock.set_shader_parameter("minutes", floorf(hour*60.0+.01))


## Hours of the day, 0 to 24.
func set_hour(h: float) -> void:
	hour = fposmod(h, 24.0)
	_show_light()


func toggle_lamps() -> bool:
	lamps = not lamps
	create_tween().tween_method(func(v: float): _lamp_now = v; _show_light(), _lamp_now, float(lamps), .09)
	return lamps


func toggle_blinds() -> bool:
	blinds_open = not blinds_open
	create_tween().set_trans(Tween.TRANS_SINE).tween_method(func(v: float): _blind_now = v; _show_light(), _blind_now, float(not blinds_open), .7)
	return blinds_open


## The clock blinks while the alarm rings. The sound is the story's.
func ring(on := true) -> void:
	ringing = on


## The eye is used to where it is at once, after a cut.
func arrive() -> void:
	_process(9.0)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		# By night the street is no brighter than the room.
		var p := to_local(camera.global_position)
		var outside := smoothstep(0.0, 1.0, maxf(-.2-p.x, -p.z)/.9)*smoothstep(1.0, 6.0, _sky_light().y)
		var to := lerpf(1.0, FROM_OUTSIDE, outside)
		if absf(to-_used_to) > .004:
			_used_to = move_toward(_used_to, to, delta*1.6)
			_show_light()
	if ringing: _clock.set_shader_parameter("power", 1.6 if fmod(Time.get_ticks_msec()/1000.0, 1.0) < .55 else .1)

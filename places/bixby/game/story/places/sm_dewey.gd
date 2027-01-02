extends Node3D
## The house on Dewey Street: the guest room, and the shared area behind its door with the kitchen on the left and the living room on the right.
## The scene beside this script carries what story/shell.gd reads: floors, solids, the door and the anchors. None of those boxes is drawn. This
## script puts the furnished rooms in their place, gives them their baked light, and moves what moves: the doors, the blinds, the lamps, the clock
## and the host at his desk.
##
## It needs no autoload and no other node. A story may call `set_hour`, `toggle_blinds`, `toggle_lamps`, `ring` and `host_look`; without them it is
## 8:06 with the lamps on. The bedroom's door is the story's (the box "Door"). The front door opens by itself to whoever comes near and has no box:
## near is `who`, or the camera if nobody was named.
const HERE := "res://story/places/sm_dewey/"
const HALL := HERE+"hall/"
const Standing := preload("res://addons/anka_world/people/standing.gd")
## Light at hours of a clear day: sky and lamps in the units of the bake.
const DAY := [
	[0.0, Vector3(.012, .016, .030)], [5.6, Vector3(.012, .016, .030)], [6.6, Vector3(1.5, 1.7, 2.3)],
	[8.1, Vector3(15.0, 14.6, 14.2)], [12.0, Vector3(18.0, 17.4, 16.4)], [16.5, Vector3(13.0, 11.8, 10.2)],
	[17.4, Vector3(2.6, 2.0, 1.9)], [18.0, Vector3(.30, .32, .52)], [18.8, Vector3(.012, .016, .030)], [24.0, Vector3(.012, .016, .030)],
]
const ROOMS := {"bedroom": "a", "bath": "b", "kitchen": "a", "living": "b"}
const LAMP := 8.5
const OPEN_ANGLE := -1.75
const FRONT_ANGLE := -1.62
## The front door opens to who is this near, and shuts behind who is a little farther.
const COMES := 1.6
## The shared area has more windows than the bedroom, and by day its lamps are only for cosiness: shares of sky and lamps.
const HALL_SKY := .9
const HALL_LAMP := .5
## An eye that has got used to the street finds a room dim, and the porch belongs to the street: shares of the light indoors.
const FROM_OUTSIDE := .09
const PORCH := .065
const TILT := {"open": .2443, "shut": 1.22}

var hour := 8.1
var lamps := true
var blinds_open := true
var ringing := false

## Who opens the front door and is looked at, if that is not the camera.
var who: Node3D
## The front door begins to open (true) or to shut, for a sound.
signal front_moved(opening: bool)

var _worn: Array[ShaderMaterial] = []
var _shared: Array[ShaderMaterial] = []
var _porch: Array[ShaderMaterial] = []
var _used_to := 1.0
var _slats: ShaderMaterial
var _clock: ShaderMaterial
var _lamp_glass: Array[ShaderMaterial] = []
var _room: Node3D
var _hall: Node3D
var _leaf: Node3D
var _leaves: Array[Node3D] = []   # the bedroom's door in the light of the bedroom, and in that of the shared area
var _leaf_turn: Tween
var _cracks: MeshInstance3D
var _front: Node3D
var _front_open := false
var _front_turn: Tween
var _door: MeshInstance3D
var _front_door: MeshInstance3D
var _host: Node3D
# The same man for whoever has his pack (CAST.md): his face may be looked at. Null for everybody else.
var _close: Node3D
var _saying := 0.0
var _asked := Vector3.INF
var _gaze := Vector2(0, -.42)
var _met := 0.0
var _pages := {}
var _told := {}
var _lamp_now := 1.0
var _blind_now := 0.0


func _ready() -> void:
	for group in ["Floors", "Solids"]:
		for box: MeshInstance3D in get_node(group).get_children():
			box.layers = 0
			box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if box.get_meta(&"door", false):
				if String(box.name) == "FrontDoor": _front_door = box
				else: _door = box
	_told[HERE] = JSON.parse_string(FileAccess.get_file_as_string(HERE + "room.json"))
	_told[HALL] = JSON.parse_string(FileAccess.get_file_as_string(HALL + "room.json"))
	_room = _furnish(HERE, "Room")
	_hall = _furnish(HALL, "Hall")
	_leaf = _hang(_told[HERE].hinge)
	for from: Array in [[_room, "Entrance*"], [_hall, "RoomDoor*"]]: _leaves.append(_onto(_leaf, from[0], from[1]))
	_front = _hang(_told[HALL].hinge)
	for part in ["FrontDoor*", "FrontOut*"]: _onto(_front, _hall, part)
	_seal()
	_seat_host()
	_door.visibility_changed.connect(_swing)
	if _front_door: _front_door.visibility_changed.connect(_swing_front)
	_show_light()


func _furnish(folder: String, title: String) -> Node3D:
	var told: Dictionary = _told[folder]
	var model: Node3D = load(folder + "room.glb").instantiate()
	model.name = title
	add_child(model)
	# The step that was baked with the bedroom: the shared area stands there.
	if folder == HERE: model.find_child("Porch*", true, false).free()
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var page: int = told.pages.get(String(node.name).trim_suffix("0"), 0)
		var part := "slats" if String(node.name).begins_with("Slats") else "out" if "Out" in String(node.name) else ""
		for i in node.mesh.get_surface_count():
			node.set_surface_override_material(i, _material(folder, node.mesh.surface_get_material(i).resource_name, page, part))
	return model


## The shared area keeps only the pictures that the bedroom has not got.
func _texture(folder: String, file: String) -> Texture2D:
	return load(folder + file if ResourceLoader.exists(folder + file) else HERE + file)


func _vector(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _material(folder: String, finish: String, page: int, part: String) -> ShaderMaterial:
	var key := "%s%s/%d/%s" % [folder, finish, page, part]
	if _pages.has(key): return _pages[key]
	var told: Dictionary = _told[folder]
	var hall := folder == HALL
	var look: Dictionary = told.finishes[finish]
	var m := ShaderMaterial.new()
	_pages[key] = m
	m.set_shader_parameter("tint", _vector(look.tint))
	if look.glow > 0.0:
		m.shader = preload("sm_dewey/glow.gdshader")
		m.set_shader_parameter("kind", {"screen": 1, "laptop": 1, "digits": 2}.get(finish, 0))
		if finish in ["screen", "laptop"]: m.set_shader_parameter("picture", _texture(folder, finish + ".jpg"))
		if finish == "digits": _clock = m
		m.set_shader_parameter("power", {"screen": 1.0, "laptop": .8, "digits": 1.4}.get(finish, 5.0))
		if not finish in ["screen", "laptop", "digits"]: _lamp_glass.append(m)
		return m
	m.shader = preload("sm_dewey/hall.gdshader") if hall else preload("sm_dewey/room.gdshader")
	if look.opacity < 1.0:
		m.shader = preload("sm_dewey/hall_glass.gdshader") if hall else preload("sm_dewey/glass.gdshader")
		m.set_shader_parameter("glare", .10)
	if part == "slats":
		m.shader = preload("sm_dewey/slats.gdshader")
		_slats = m
		for id in told.slats: m.set_shader_parameter(id, told.slats[id])
		m.set_shader_parameter("turn", TILT.open)
	m.set_shader_parameter("roughness", look.rough)
	m.set_shader_parameter("metal", look.metal)
	m.set_shader_parameter("scale", look.scale)
	if look.map: m.set_shader_parameter("picture", _texture(folder, look.map + ".jpg"))
	if look.relief:
		m.set_shader_parameter("relief", _texture(folder, look.relief + "_n.png"))
		m.set_shader_parameter("relief_scale", look.relief_scale)
		m.set_shader_parameter("relief_depth", 1.0)
	m.set_shader_parameter("light_page", _texture(folder, "light%d.png" % page))
	m.set_shader_parameter("tint_page", _texture(folder, "tint%d.png" % page))
	m.set_shader_parameter("light_scale", _vector(told.scales[page]))
	m.set_shader_parameter("reach", told.reach)
	for room: String in told.rooms:
		var to: String = ROOMS[room]
		m.set_shader_parameter("sky_" + to, _texture(folder, room + "_sky.png"))
		m.set_shader_parameter("lamp_" + to, _texture(folder, room + "_lamp.png"))
		for id in ["low", "high", "eye"]: m.set_shader_parameter("%s_%s" % [id, to], _vector(told.rooms[room][id]))
	(_porch if part == "out" else _shared if hall else _worn).append(m)
	return m


## A leaf turns about its own hinge: a pivot stands there and the leaf hangs in it.
func _hang(hinge: Array) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = _vector(hinge)
	add_child(pivot)
	return pivot


func _onto(pivot: Node3D, model: Node3D, part: String) -> Node3D:
	var leaf: MeshInstance3D = model.find_child(part, true, false)
	leaf.reparent(pivot, false)
	leaf.position = -pivot.position
	return leaf


## The dark of the cracks round the bedroom's shut door. What lies beyond is not drawn then, and the sky would look through.
func _seal() -> void:
	var b := SurfaceTool.new()
	b.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: Array in [[3.145, 0.0, 3.172, 2.02], [3.868, 0.0, 3.895, 2.02], [3.145, 2.0, 3.895, 2.022], [3.145, .001, 3.895, .018]]:
		for c: Array in [[0, 1], [2, 1], [2, 3], [0, 1], [2, 3], [0, 3]]: b.add_vertex(Vector3(-.314, r[c[1]], r[c[0]]))
	_cracks = MeshInstance3D.new()
	_cracks.mesh = b.commit()
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	dark.disable_fog = true
	dark.albedo_color = Color(.10, .085, .07)
	_cracks.material_override = dark
	_cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cracks)


func _swing() -> void:
	if not is_inside_tree(): return
	var to := 0.0 if _door.visible else OPEN_ANGLE
	if _leaf_turn: _leaf_turn.kill()
	_leaf_turn = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_leaf_turn.tween_property(_leaf, "rotation:y", to, .85)


func _swing_front() -> void:
	if not is_inside_tree() or _front_door == null: return
	var opening := not _front_door.visible
	_front_open = opening
	front_moved.emit(opening)
	if _front_turn: _front_turn.kill()
	_front_turn = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_front_turn.tween_property(_front, "rotation:y", FRONT_ANGLE if opening else 0.0, .75)


## Whether the front door stands open or is about to.
func front_open() -> bool:
	return (not _front_door.visible) if is_instance_valid(_front_door) else _front_open


func _mind_front(at: Vector3, at_once := false) -> void:
	if is_instance_valid(_front_door):
		_front_open = not _front_door.visible
		if at_once:
			if _front_turn: _front_turn.kill()
			_front.rotation.y = FRONT_ANGLE if _front_open else 0.0
		return
	var middle := Vector2(-7.62, 4.8)
	var near := Vector2(at.x, at.z).distance_to(middle) < COMES*(1.25 if _front_open else 1.0) and absf(at.y-1.0) < 2.5
	# Nor for who walks by on the other side of the fence.
	if at.x < -9.5: near = false
	if near != _front_open:
		_front_open = near
		front_moved.emit(near)
		if _front_turn: _front_turn.kill()
		_front_turn = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_front_turn.tween_property(_front, "rotation:y", FRONT_ANGLE if near else 0.0, .7 if near else 1.1)
	if at_once:
		if _front_turn: _front_turn.kill()
		_front.rotation.y = FRONT_ANGLE if _front_open else 0.0


func _seat_host() -> void:
	_host = Standing.new()
	_host.name = "Host"
	add_child(_host)
	if not _host.open("res://data/story/sm_dewey/host", 7):
		_host.queue_free()
		_host = null
		return
	_host.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_host.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_host.transform = (get_node("Anchors/host") as Node3D).transform
	var was: ShaderMaterial = _host.material_override
	var skin := ShaderMaterial.new()
	skin.shader = preload("sm_dewey/host.gdshader")
	for id in ["map", "motion", "hair"]: skin.set_shader_parameter(id, was.get_shader_parameter(id))
	skin.set_shader_parameter("neck", _vector(_host.sheet.neck))
	for kind in ["sky", "lamp"]: skin.set_shader_parameter(kind + "_from", PackedVector3Array(_told[HALL].host[kind].map(_vector)))
	_host.material_override = skin
	# The number of its frame is an ordinary one here, in either renderer.
	_host.set_meta(&"own_look", skin.get_instance_id())
	_shared.append(skin)
	var under := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.orientation = PlaneMesh.FACE_Y
	sheet.size = Vector2(.95, .72)
	under.mesh = sheet
	under.position = Vector3(0, .021, -.03)   # over the mat he stands on
	var dark := ShaderMaterial.new()
	dark.shader = preload("sm_dewey/under.gdshader")
	under.material_override = dark
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_host.add_child(under)


## Who may come in the place of somebody here: see story/cast.gd.
func close_ups() -> Dictionary: return {"dewey_host": _relieve_host}


# He takes over where the other one stood, in the light that was reckoned for him.
func _relieve_host(one: Node3D) -> void:
	_close = one
	add_child(one)
	one.transform = (get_node("Anchors/host") as Node3D).transform
	one.shadows(false)
	one.stands_in(_told[HALL].host.sky.map(_vector), _told[HALL].host.lamp.map(_vector))
	if _host:
		_shared.erase(_host.material_override)
		_host.get_child(0).reparent(one, false)
		_host.queue_free()
	_host = one
	_host.visible = _hall.visible
	_show_light()


## He looks up at `at`, a place in the world, for as long as `on`. Left alone he looks up by himself at who comes in or comes near.
func host_look(at: Vector3, on: bool) -> void:
	_asked = at if on else Vector3.INF


## His mouth moves for so long, if he has one that can.
func host_says(seconds: float) -> void:
	_saying = seconds


func _mind_host(at: Vector3, delta: float) -> void:
	if _host == null or not _hall.visible: return
	if _close == null:
		_host.since += delta
		while _host.since >= _host.seconds("type"): _host.since -= _host.seconds("type")
		(_host.material_override as ShaderMaterial).set_shader_parameter("row", minf(_host.since*12.0, 95.999))
	var eyes := _host.position+Vector3(0, 1.66, 0)
	var inside := _in_hall(at)
	var away := at.distance_to(eyes)
	_met = _met+delta if inside and away < 6.5 else 0.0
	var to := Vector3.INF
	if _asked != Vector3.INF: to = to_local(_asked)
	elif inside and (away < 2.4 or (_met > .15 and _met < 5.0)): to = at
	var want := Vector2(0, -.42)   # down at the laptop
	if to != Vector3.INF:
		var d := _host.basis.inverse()*(to-eyes)
		want = Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		# Nobody turns his head behind him: from there on he goes on with his work.
		if absf(want.x) > 1.45: want = Vector2(0, -.42)
		else: want = Vector2(clampf(want.x, -1.05, 1.05), clampf(want.y, -.5, .35))
	if _close:
		var meets := to != Vector3.INF and want != Vector2(0, -.42)
		_close.look(want)
		_close.mood = "friendly" if meets else "busy"
		_saying = maxf(0.0, _saying-delta)
		_close.speaking = 1.0 if _saying > 0.0 else 0.0
		_close.step(delta)
		return
	_gaze = _gaze.lerp(want, 1.0-exp(-delta*5.5))
	(_host.material_override as ShaderMaterial).set_shader_parameter("gaze", _gaze)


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
		m.set_shader_parameter("dewey_lamp", Vector3.ZERO)
	for m in _worn:
		m.set_shader_parameter("dewey_sky", day*_used_to)
		m.set_shader_parameter("dewey_lamp", Vector3.ONE*LAMP*_lamp_now*_used_to)
		m.set_shader_parameter("dewey_pool", Vector3.ONE*LAMP*_lamp_now*_used_to)
		m.set_shader_parameter("dewey_screen", Vector3(.40, .51, .56)*dark)
	# No blinds there. By night its lamps are all there is.
	var share := lerpf(1.0, HALL_LAMP, clampf(_sky_light().y/10.0, 0.0, 1.0))
	var sky := _sky_light()*HALL_SKY*(1.0+9.0*dark)*_used_to
	for m in _shared:
		m.set_shader_parameter("dewey_sky", sky)
		m.set_shader_parameter("dewey_lamp", Vector3.ONE*LAMP*share*_lamp_now*_used_to)
		m.set_shader_parameter("dewey_pool", Vector3.ZERO)
	if _close: _close.lit(sky, Vector3.ONE*LAMP*share*_lamp_now*_used_to)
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


## After a cut: the eye is used to where it is at once, and the doors stand as they are meant to.
func arrive() -> void:
	if _leaf_turn: _leaf_turn.kill()
	_leaf.rotation.y = 0.0 if _door.visible else OPEN_ANGLE
	_process(0.0)
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	var at := to_local((who if is_instance_valid(who) else camera).global_position)
	_mind_front(at, true)
	_used_to = _eye(to_local(camera.global_position))
	_show_light()
	_mind_host(at, 1.0)


## What share of the light indoors an eye at `p` sees. By night the street is no brighter than the rooms.
func _eye(p: Vector3) -> float:
	var out := maxf(maxf(-7.6-p.x, p.x-5.2), maxf(-.1-p.z, p.z-9.7))
	return lerpf(1.0, FROM_OUTSIDE, smoothstep(0.0, 1.0, out/.9)*smoothstep(1.0, 6.0, _sky_light().y))


func _in_hall(p: Vector3) -> bool:
	return p.x > -7.6 and p.x < -.3 and p.z > -.1 and p.z < 9.7 and (p.z > 3.05 or p.x < -1.9)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		var p := to_local(camera.global_position)
		var to := _eye(p)
		if absf(to-_used_to) > .004:
			_used_to = move_toward(_used_to, to, delta*1.6)
			_show_light()
		# Behind a shut door nothing need be drawn.
		var shut := _door.visible and absf(_leaf.rotation.y) < .01
		var in_hall := _in_hall(p)
		var in_room := p.x > -1.9 and p.x < 3.6 and p.z > -.1 and p.z < 3.96 and not in_hall
		_hall.visible = not (shut and in_room)
		_front.visible = _hall.visible
		_cracks.visible = shut and (in_room or in_hall)
		if _host: _host.visible = _hall.visible
		_room.visible = not (shut and (in_hall or (p.x < -1.93 and p.z > -.18)))
		# The door is there twice, in the light of either side: the side one sees is the one to show.
		var behind := (_leaf.transform.affine_inverse()*p).x < -.02
		_leaves[0].visible = not behind and _room.visible
		_leaves[1].visible = behind and _hall.visible
		var at := to_local(who.global_position) if is_instance_valid(who) else p
		if delta > 0.0:
			_mind_front(at)
			_mind_host(at, delta)
	if ringing: _clock.set_shader_parameter("power", 1.6 if fmod(Time.get_ticks_msec()/1000.0, 1.0) < .55 else .1)

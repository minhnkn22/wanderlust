extends Node3D
## The same lamp mesh, star and nearest real lights used in town. Only
## continuous built frontage or the mapped entrances get fixtures on the coast.
## Pole positions are inferred from the verges. They are not street inventory.
const Lamps := preload("res://addons/anka_world/roadside/lamps.gd")
const Arm := preload("res://addons/anka_world/props/street_lamp.gd")
const Glass := preload("res://addons/anka_world/props/lamp_glass.gdshader")

var rows: Array[Transform3D] = []
var _beam: Lamps
var _glass := ShaderMaterial.new()
var _poles: MultiMeshInstance3D


static func add_to(part: Node3D, rule: Dictionary) -> void:
	if part.has_node("StreetLights"): return
	var lights = new()
	lights.name = "StreetLights"
	lights._find(part, rule)
	if lights.rows.is_empty():
		lights.free()
		return
	part.add_child(lights)
	lights._build(part, rule)


func _find(part: Node3D, rule: Dictionary) -> void:
	var data = part.profile
	var gap := float(rule.spacing)
	var cities := bool(rule.get("city",false))
	var urban: int = str(rule.cover).unicode_at(0)
	var last := -INF
	# Choose the sample nearest each post from station, independent of
	# section order. Skip bridges, driveways, cliffs and buildings.
	var width: int = data.offsets.size()
	for i in range(1,data.s.size()-1):
		var s: float = data.s[i]
		var tick := floori(s/gap)
		if tick == floori(data.s[i-1]/gap) or s-last < .68*gap or (data.flags[i] & 3): continue
		var right := 1 if tick%2 else -1
		var urban_side := 0
		for side in [right,-right]:
			var key: int = width*i+width/2
			if cities or (data.cover[key+side*3] == urban and data.cover[key+side*5] == urban):
				urban_side = side
				break
		if urban_side == 0: continue
		var f: Vector3 = data.forward(i)
		var away := f.cross(Vector3.UP)*urban_side
		var origin: Vector3 = data.points[i]
		var p: Vector3 = origin + away*(part.scene.half_at(s)+float(rule.out))
		var kind: String = part.scene.kind_at(p.x,p.z)
		if kind in ["road","lot","O","S",""]: continue
		p.y = part.scene.terrain_height(p.x,p.z)
		if not is_finite(p.y) or absf(p.y-origin.y) > .65: continue
		if not part.scene.body_clear(Transform3D(Basis.IDENTITY,p),Vector2.ONE*.6): continue
		var column := Transform3D(Basis.looking_at(-away),p)
		rows.append(column)
		last = s


func _build(part: Node3D, rule: Dictionary) -> void:
	var metal := StandardMaterial3D.new()
	metal.metallic = .38
	metal.roughness = .53
	metal.vertex_color_use_as_albedo = true
	_glass.shader = Glass
	_glass.set_shader_parameter("glow",Color(rule.tone))
	var style := {"height":rule.height,"arm":rule.arm}
	var lamp := Arm.build(style,metal,_glass)
	var lens := Arm.lens(style)
	var heads := []
	var solids := []
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = lamp
	many.instance_count = rows.size()
	for i in rows.size():
		var pose := rows[i]
		many.set_instance_transform(i,pose)
		heads.append([(pose*lens).origin,rule.height])
		var p := pose.origin
		solids.append([p.x,p.z,.23,p.y+rule.height,p.y-.2])
	part.town.footing.add_posts(solids)
	_poles = MultiMeshInstance3D.new()
	_poles.multimesh = many
	_poles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_poles)
	_beam = Lamps.new()
	add_child(_beam)
	# Far ground pools assume a horizontal city. Use distant lamp heads
	# and nearby spotlights on these rising and falling streets.
	_beam.setup(heads,{"tone":rule.tone,"energy":rule.energy,"lights":mini(rows.size(),5),
		"pool":0.,"cell":24.,"far":840.,"head":32.})
	add_to_group("coastal_lights")
	light(0.)


func light(night: float) -> void:
	_glass.set_shader_parameter("night",night)
	_beam.night = night
	set_process(night > .001)


func _process(_dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye: _beam.update(to_local(eye.global_position))

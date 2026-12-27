extends Node3D
# Rocketbox faces +Z. The gameplay heading and car face -Z.
# Set before setup() where surfaces read the environment field.
var landscape
var data_path := "res://data/people-"
const Person := preload("res://addons/anka_world/people/person.gd")
const Pictures := preload("res://addons/anka_world/pictures.gd")
# Economy keeps the plain materials and the painted apron.
var plain := OS.get_cmdline_user_args().has("--economy") or RenderingServer.get_current_rendering_method() != "forward_plus"
var catalog: Dictionary
var actors := {}
var textures := {}
var _scenes := {}
var crew: Array[Dictionary] = []
var player: Dictionary
var avatar_key: String
var last_feet: Vector3
var elapsed := 0.0
var session

func setup(game):
	session = game
	catalog = JSON.parse_string(FileAccess.get_file_as_string(data_path + "cast.json"))
	assert(catalog.version == 1)
	for id in catalog.frames:
		var frame = catalog.frames[id]
		var node := Node3D.new()
		node.name = id
		add_child(node)
		node.transform = Transform3D(Basis(Vector3.UP, frame.yaw), _point(frame.origin))
	for spec in catalog.crew:
		var actor := _spawn(spec.key, get_node(spec.frame), spec)
		actor.root.name = spec.name
		actor.root.position = _point(spec.position)
		actor.root.rotation.y = spec.yaw
		actor.root.scale *= spec.get("scale", 1.0)
		actor.wait = 0.0
		actor.chat = 0.0
		actor.spec = spec
		crew.append(actor)
		if "residents" in game: game.residents.append(actor.root)
	last_feet = game.feet
	select_avatar(game.get("character") if "character" in game else catalog.player)
	_scenes.clear()
	update_people(game, 0.0)

func _unhandled_key_input(event: InputEvent):
	if not session or not event.is_pressed() or event.is_echo() or session.get("paused") == true or session.get("capture") == true or session.get("waiting") == true:
		return
	if event.keycode == KEY_F6:
		select_avatar(catalog.players[(catalog.players.find(avatar_key) + 1) % catalog.players.size()])
		get_viewport().set_input_as_handled()
	# Leave seats and shop interactions to the game.
	elif event.keycode == KEY_E and not session.get("boarding") and not session.driving and session.has_method("interaction") and session.interaction().is_empty():
		var nearby := nearest_local(session.feet)
		if nearby and session.has_method("notify"):
			nearby.chat = elapsed + 4.5
			session.notify(nearby.spec.name + " · " + nearby.spec.tip)
			get_viewport().set_input_as_handled()

func nearest_local(point: Vector3) -> Dictionary:
	var best := 2.25
	var nearby := {}
	for actor in crew:
		if actor.spec.has("tip"):
			var distance := point.distance_to(actor.root.global_position)
			if distance < best:
				nearby = actor
				best = distance
	return nearby

func select_avatar(key: String):
	if not key in catalog.players or key == avatar_key:
		return
	if player:
		# Hidden bodies are kept for later, so put this one back as it was.
		if aside: _shadow_only(false)
		player.root.visible = false
	avatar_key = key
	if "character" in session: session.character = key
	if not actors.has(key):
		actors[key] = _spawn(key, self, {})
	player = actors[key]

# In the driver's seat the wearer's own arms take light through the glass,
# as the trim around them does.
# The car's panes, from its sheet.
var fittings

func indoors(seated: bool, car: Transform3D, skylight: Vector3, sunlight: Vector3) -> void:
	for look: ShaderMaterial in player.looks:
		if not seated:
			look.set_shader_parameter("anka_windows", 0)
			continue
		fittings.glaze(look)
		look.set_shader_parameter("cabin", Projection(car.affine_inverse()))
		look.set_shader_parameter("cabin_sky", skylight)
		look.set_shader_parameter("cabin_fill", skylight * 0.13 + sunlight * 0.045 + fittings.spill)


func _point(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _texture(file: String) -> Texture2D:
	if not textures.has(file):
		var tex := Pictures.load_texture(data_path + file)
		assert(tex != null, file)
		textures[file] = tex
	return textures[file]

# Bind fallback textures only when they will actually be drawn. The cost
# lab also calls this when it switches back to the standard material.
func plain_textures(material: StandardMaterial3D, info: Dictionary) -> void:
	var maps: Dictionary = info.materials[material.resource_name.get_slice("_", 1)]
	material.albedo_texture = _texture(maps.map)
	if maps.has("normalMap"):
		material.normal_enabled = true
		material.normal_texture = _texture(maps.normalMap)


# The baked light of a character, or nothing where the plain look is kept.
func _shade(key: String, info: Dictionary, root: Node3D, spec: Dictionary) -> Dictionary:
	var path := data_path + key + ".shade.bin"
	if plain or not info.has("maps") or not FileAccess.file_exists(path): return {}
	var file := FileAccess.open(path, FileAccess.READ)
	var shade = file.get_var() if file else null
	if not shade is Dictionary or shade.get("version") != 2 or not shade.get("parts") is Dictionary or not shade.get("iris") is Vector4:
		push_warning("Missing or outdated character shade for " + key)
		return {}
	if spec.has("apron") and not shade.has("garment"): return {}
	# Check the entire actor before replacing any mesh. A stale head or
	# body also invalidates the iris, scalp normals and fitted garment.
	var prepared := {}
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		if not mesh.skin: continue
		var part: String = mesh.mesh.surface_get_material(0).resource_name.get_slice("_", 1)
		if not shade.parts.get(part) is Dictionary or not info.maps.has(part): return {}
		for map in info.maps[part].values():
			if not FileAccess.file_exists(data_path + map): return {}
		var shaded := Person.shaded(mesh.mesh, shade.parts[part])
		if shaded == mesh.mesh: return {}
		prepared[mesh] = shaded
	for mesh in prepared: mesh.mesh = prepared[mesh]
	return shade


# Skin, hair, eyes and cloth from Atum World, in the light of this place.
func _dress(root: Node3D, info: Dictionary, shade: Dictionary, spec: Dictionary) -> void:
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		if not mesh.skin: continue
		var part: String = mesh.mesh.surface_get_material(0).resource_name.get_slice("_", 1)
		var maps := {}
		for map in info.maps[part]: maps[map] = _texture(info.maps[part][map])
		var material := Person.material(part == "opacity", maps, shade.iris if part == "head" else Vector4.ZERO)
		material.resource_name = mesh.mesh.surface_get_material(0).resource_name
		# Some guests share a staff mesh. Only tuck the shirt under a real apron.
		if part == "body" and not spec.has("apron"): material.set_shader_parameter("tuck", 0.0)
		mesh.set_surface_override_material(0, material)
		var looks := [material, material.next_pass]
		if part == "body" and spec.has("apron") and shade.has("garment"):
			looks.append(Person.dress(mesh, shade.garment, Color.html(spec.color)).mesh.surface_get_material(0))
		if landscape:
			for look in looks:
				if look: landscape.bind(look)


func _template(key: String) -> PackedScene:
	if not _scenes.has(key):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		# Without this flag the importer invents tangents, and every normal map
		# on a person leans the wrong way.
		var error := doc.append_from_buffer(FileAccess.get_file_as_bytes(data_path + key + ".bin"), "", state, GLTFDocument.IMPORT_FLAG_GENERATE_TANGENT_ARRAYS)
		assert(error == OK, key)
		# Keep constant tracks. A straight wheel and cup in its holder need to
		# restore their local transforms after another pose has changed them.
		var root := doc.generate_scene(state, 30, false, false) as Node3D
		for child in root.find_children("*", "", true, false): child.owner = root
		var packed := PackedScene.new()
		packed.pack(root)
		root.free()
		_scenes[key] = packed
	return _scenes[key]


func _spawn(key: String, parent: Node3D, spec: Dictionary) -> Dictionary:
	var root := _template(key).instantiate() as Node3D
	root.name = key
	parent.add_child(root)
	var info: Dictionary = catalog.actors[key]
	root.scale = Vector3.ONE * info.scale
	var head: Array[MeshInstance3D] = []
	var body_mesh: MeshInstance3D
	var shade := _shade(key, info, root, spec)
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		if not mesh.skin:
			continue
		var material: StandardMaterial3D = mesh.mesh.surface_get_material(0).duplicate()
		var part := material.resource_name.get_slice("_", 1)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if not shade: plain_textures(material, info)
		if part == "head":
			material.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
			material.roughness = .57
			material.normal_scale = .68
			material.metallic_specular = .28
		if part == "body":
			material.roughness = .81
			material.metallic_specular = .27
		if part == "opacity":
			material.roughness = .72
			material.metallic_specular = .24
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			material.alpha_scissor_threshold = 0.35
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		if part != "body":
			head.append(mesh)
		elif parent == self:
			body_mesh=mesh
		elif spec.has("apron") and not shade.has("garment"):
			var tint := Image.create(1, 1, false, Image.FORMAT_RGB8)
			tint.fill(Color.html(spec.color))
			material.detail_enabled = true
			material.detail_mask = _texture(spec.apron)
			material.detail_albedo = ImageTexture.create_from_image(tint)
		mesh.set_surface_override_material(0, material)
	if shade:
		_dress(root, info, shade, spec)
	elif landscape:
		# Skin and cloth stand in the same sky, shade and room light as the
		# place around them.
		for mesh in root.find_children("*", "MeshInstance3D", true, false):
			if mesh.skin: mesh.set_surface_override_material(0, landscape.grounded(mesh.get_surface_override_material(0)))
	assert(head.size() == 2)
	var anim := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for action in anim.get_animation_list():
		if (
			action not in ["Serve", "Pickup"]
			and not action.begins_with("Board")
			and not action.begins_with("Drive")
			and not action.ends_with("Sip")
		):
			anim.get_animation(action).loop_mode = Animation.LOOP_LINEAR
	var cup := root.find_child("Coffee", true, false) as Node3D
	if cup:
		cup.visible = false
	var looks: Array[ShaderMaterial] = []
	if shade and parent == self:
		for mesh in root.find_children("*", "MeshInstance3D", true, false):
			var look := mesh.get_surface_override_material(0) as ShaderMaterial
			while look:
				looks.append(look)
				look = look.next_pass as ShaderMaterial
	var face = preload("res://expression.gd").new(root,spec.get("name",key))
	return {"looks": looks, "body_mesh":body_mesh,"face": face, "root": root, "anim": anim, "head": head, "cup": cup, "info": info}

# Normal loops advance in seconds. Gaits use the actual travelled metres,
# and steering and sips seek directly to the gameplay sample.
func _play(actor: Dictionary, action: String, dt: float, distance := 0.0, fraction := -1.0):
	var anim: AnimationPlayer = actor.anim
	if anim.current_animation != action:
		var cut: bool = dt == 0 or fraction >= 0 or anim.current_animation.begins_with("Drive") or anim.current_animation.begins_with("Board") or session.get("capture") == true
		# A change of gait needs longer than settling into or out of a stand.
		var gaits: bool = action.begins_with("Run") or anim.current_animation.begins_with("Run")
		var blend := 0.0 if cut else (.065 if action.begins_with("Idle") else (.18 if gaits else .12))
		anim.play(action, blend)
		if actor.has("spec") and action == "Idle":
			anim.seek(fmod(elapsed + actor.root.get_index() * 1.7, anim.current_animation_length))
	if fraction >= 0:
		# Stay just inside the final sample so a held steering lock does
		# not fire animation_finished and restart on every frame.
		anim.seek(anim.current_animation_length * clampf(fraction, 0, 0.9999), true)
	else:
		var stride: float = actor.info.stride.get(action.trim_suffix("Cup"), 0.0)
		if stride > 0:
			dt = anim.current_animation_length * distance / stride
		anim.advance(dt)

# Squeezed against a wall the camera ends up in the player's back. Leave only
# their shadow until there is room again.
var aside := false


func _step_aside(game, outside: bool) -> void:
	var arm: float = game.boom.length if outside and not game.seated and "boom" in game else INF
	var close := arm < (0.85 if aside else 0.7)
	if close == aside: return
	_shadow_only(close)


func _shadow_only(close: bool) -> void:
	aside = close
	for part in player.root.find_children("*", "GeometryInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if close else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# The held thing hangs on the cup's own track, so the hand that was fitted
# to the cup closes on it. A bottle is taller, and sits lower in the hand.
const Carry := preload("res://addons/anka_world/props/carry.gd")
var held := {}


func _hold(actor: Dictionary, kind: String, game) -> void:
	var cup: Node3D = actor.cup
	if kind != "coffee" and not held.has(kind):
		var thing := MeshInstance3D.new()
		thing.name = "Held_" + kind
		thing.mesh = Carry.bottle(0.8) if kind == "water" else Carry.pouch()
		held[kind] = thing
	for id in held:
		var thing: MeshInstance3D = held[id]
		if thing.get_parent() != cup:
			if thing.get_parent(): thing.get_parent().remove_child(thing)
			cup.add_child(thing)
			thing.position.y = -0.024 if id == "water" else 0.014
		thing.visible = id == kind
		thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if aside and actor == player else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for part in cup.get_children():
		if not part in held.values(): part.visible = kind == "coffee"


# Lift something to the mouth while the legs carry on. The arm, neck and head
# come from the drinking clip. Everything else keeps the clip that is playing.
func _lift_pose(actor: Dictionary, clip: String, fraction: float, empty: bool) -> void:
	var rig: Skeleton3D = actor.face.rig
	var anim: Animation = actor.anim.get_animation(clip)
	var cup: Node3D = actor.cup
	if not actor.has("arm"):
		actor.arm = {}
		for i in rig.get_bone_count():
			var bone := rig.get_bone_name(i)
			if ("_R_" in bone and not bone.ends_with("Thigh") and not bone.ends_with("Calf") and not bone.ends_with("Foot") and not "Toe" in bone) or bone in ["Bip01_Neck", "Bip01_Head"]:
				actor.arm[bone] = i
	var weight := smoothstep(0.0, 0.1, fraction) * (1.0 - smoothstep(0.9, 1.0, fraction))
	var at := anim.length * clampf(fraction, 0.0, 0.9999)
	var hand := rig.find_bone("Bip01_R_Hand")
	var wrist := Transform3D.IDENTITY
	var cup_there := Transform3D.IDENTITY
	# The clip's own hand and cup, from its own trunk.
	var whole := {}
	var hips := actor.root.find_child("Bip01", true, false) as Node3D
	var stance := hips.transform
	for t in anim.get_track_count():
		var path := anim.track_get_path(t)
		var bone := String(path.get_concatenated_subnames())
		var kind := anim.track_get_type(t)
		if bone:
			var i := rig.find_bone(bone)
			if i < 0: continue
			if not whole.has(i): whole[i] = rig.get_bone_pose(i)
			if kind == Animation.TYPE_ROTATION_3D:
				whole[i].basis = Basis(anim.rotation_track_interpolate(t, at)).scaled(whole[i].basis.get_scale())
			elif kind == Animation.TYPE_POSITION_3D:
				whole[i].origin = anim.position_track_interpolate(t, at)
		elif String(path).ends_with("Bip01"):
			if kind == Animation.TYPE_ROTATION_3D: stance.basis = Basis(anim.rotation_track_interpolate(t, at)).scaled(stance.basis.get_scale())
			elif kind == Animation.TYPE_POSITION_3D: stance.origin = anim.position_track_interpolate(t, at)
		elif String(path).ends_with(cup.name):
			if kind == Animation.TYPE_ROTATION_3D: cup_there.basis = Basis(anim.rotation_track_interpolate(t, at))
			elif kind == Animation.TYPE_POSITION_3D: cup_there.origin = anim.position_track_interpolate(t, at)
	var i := hand
	while i >= 0:
		wrist = (whole[i] if whole.has(i) else rig.get_bone_pose(i)) * wrist
		i = rig.get_bone_parent(i)
	for bone in actor.arm:
		i = actor.arm[bone]
		if whole.has(i): rig.set_bone_pose(i, rig.get_bone_pose(i).interpolate_with(whole[i], weight))
	# Skeleton to the cup's parent, then the grip carried to the live hand.
	var space: Transform3D = (cup.get_parent() as Node3D).global_transform.affine_inverse() * rig.global_transform
	var trunk := (cup.get_parent() as Node3D).global_transform.affine_inverse() * (hips.get_parent() as Node3D).global_transform
	var posed := trunk * stance * hips.global_transform.affine_inverse() * rig.global_transform
	var grip := (posed * wrist).affine_inverse() * cup_there
	cup.transform = (space * rig.get_bone_global_pose(hand)) * grip
	if empty: cup.visible = weight > 0.45


# Adjacent clips are sampled at the same live wheel angle. Blend in
# skeleton space only while moving between grips. The holder stays fixed.
const GRIPS := ["Drive", "DriveLift", "DriveSill", "DriveReach", "DriveLean"]


func _window_pose(fraction: float, progress: float):
	var index := floori(progress)
	_play(player, GRIPS[index], 0, 0, fraction)
	var weight := progress - index
	if weight <= 0:
		return
	var rig := player.root.find_child("Skeleton3D", true, false) as Skeleton3D
	var hips := player.root.find_child("Bip01", true, false) as Node3D
	var prior := hips.transform
	var before: Array[Transform3D] = []
	for i in rig.get_bone_count():
		before.append(rig.get_bone_pose(i))
	_play(player, GRIPS[index+1], 0, 0, fraction)
	hips.transform = prior.interpolate_with(hips.transform, weight)
	for i in before.size():
		rig.set_bone_pose(i, before[i].interpolate_with(rig.get_bone_pose(i), weight))


# Knees, hips and trunk for the take-off crouch, the tuck and the landing.
# Rotations are applied in actor space after the clip, so any rig whose
# thigh, calf and foot bones are named in `legs` gets the same motion.
const LEGS := [["Bip01_L_Thigh", "Bip01_L_Calf", "Bip01_L_Foot"], ["Bip01_R_Thigh", "Bip01_R_Calf", "Bip01_R_Foot"]]


func _leap_pose(actor: Dictionary, stride):
	var bend: float = 0.42 * minf(1.3, stride.load) + 0.4 * stride.tuck
	if bend < 0.002:
		return
	var rig := actor.root.find_child("Skeleton3D", true, false) as Skeleton3D
	var body: Node3D = actor.root
	# Actor +X is its lateral axis and +Z its front, in skeleton space here.
	var frame := (rig.global_basis.orthonormalized().inverse() * body.global_basis.orthonormalized())
	var lateral := frame.x.normalized()
	var drop := 0.0
	for names in LEGS:
		var thigh := rig.find_bone(names[0])
		var calf := rig.find_bone(names[1])
		var sole := rig.find_bone(names[2])
		if thigh < 0 or calf < 0 or sole < 0:
			return
		var upper := rig.get_bone_global_rest(calf).origin.distance_to(rig.get_bone_global_rest(thigh).origin)
		var lower := rig.get_bone_global_rest(sole).origin.distance_to(rig.get_bone_global_rest(calf).origin)
		drop = (upper + lower) * (1.0 - cos(bend)) * rig.global_basis.get_scale().y
		for turn in [[thigh, -bend], [calf, 2.0 * bend], [sole, -bend]]:
			var pose := rig.get_bone_global_pose(turn[0])
			pose.basis = Basis(lateral, turn[1]) * pose.basis
			rig.set_bone_global_pose(turn[0], pose)
	var spine := rig.find_bone("Bip01_Spine")
	if spine >= 0:
		var lean := rig.get_bone_global_pose(spine)
		lean.basis = Basis(lateral, 0.3 * minf(1.3, stride.load) + 0.12 * stride.tuck) * lean.basis
		rig.set_bone_global_pose(spine, lean)
	# Bent knees shorten the leg. On the ground the hips come down to keep
	# both soles planted. In the air the feet come up instead.
	body.global_position.y -= drop * (1.0 - stride.tuck) * float(not stride.air)


func update_people(game, delta: float):
	if game.get("paused") == true:
		return
	if "character" in game and game.character != avatar_key: select_avatar(game.character)
	elapsed += delta
	var motion = game.get("boarding")
	var reach: float = game.get("reach") if "reach" in game and (game.driving or motion) else 0.0
	var feet: Vector3 = motion.point if motion else game.feet
	var distance := Vector2(feet.x - last_feet.x, feet.z - last_feet.z).length()
	last_feet = feet
	var body: Node3D = player.root
	var driving: bool = game.driving
	var first: bool = game.driver_view if driving else game.get("first_person") == true
	if motion and motion.first and motion.elapsed < 0.13:
		first = true
	var drinking: bool = "sip_time" in game and game.sip_time > 0
	var collecting: bool = game.get("taking_cup") == true
	var coffee: bool = (game.sips > 0 or drinking) and not game.get("pickup_time")
	var lifting: String = game.get("serving") if drinking and "serving" in game else "coffee"
	var sip := -1.0
	player.cup.visible = coffee or collecting or drinking
	_hold(player, lifting if not collecting else "coffee", game)
	body.visible = true
	for mesh in player.head:
		mesh.visible = not first
	var action: String
	var fraction := -1.0
	if motion and reach == 0:
		var scale_at_pose := lerpf(1,player.info.scale,motion.stand)
		var basis := Basis(Vector3.UP, game.car.rotation.y + PI + motion.yaw)
		body.global_transform = Transform3D(basis.scaled(Vector3.ONE * scale_at_pose), motion.point)
		action = "BoardIn" if motion.enter else "BoardOut"
		fraction = motion.fraction
		if motion.approaching:
			# Blend both ends of the measured gait. The alignment phase
			# that follows starts at the same idle pose as the clip.
			action = "Walk" if motion.span - motion.elapsed > 0.18 and motion.length > 0.12 else "Idle"
			fraction = -1
		if coffee:
			action += "Cup"
	elif driving or reach > 0:
		var sprung: Transform3D = game.chassis.body() if "chassis" in game else Transform3D.IDENTITY
		body.global_transform = game.car.global_transform * sprung * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		action = "Drive"
		var turn: float = game.wheel_turn() if game.has_method("wheel_turn") else 0.75 * game.steer if "steer" in game else 0.0
		fraction = 0.5 + clampf(turn, -0.75, 0.75) / 1.5
	else:
		body.global_transform = Transform3D(Basis(Vector3.UP, game.facing + PI).scaled(Vector3.ONE * player.info.scale), feet)
		action = "Sit" if game.seated else "Idle"
		var stride = game.get("foot")
		if game.walking and not game.seated and distance < 2.0:
			if stride:
				# The controller decides the gait once, with hysteresis. Measuring
				# it again from one drawn frame flipped clips on every long frame.
				action = "Run" if stride.jogging else "Walk"
				if stride.air: distance = 0.0
			else:
				action = "Run" if delta > 0 and distance / delta > 2.65 else "Walk"
				if distance < 0.0001 and player.anim.current_animation.begins_with("Run"):
					action = "Run"
		if coffee and (not drinking or lifting == "coffee"):
			action += "Cup"
	if collecting:
		action = "Pickup"
		fraction = 1.0 - game.pickup_time / game.counter.pickup
	elif drinking and reach == 0:
		sip = 1.0 - game.sip_time / catalog.sipSeconds
		if driving:
			action = "DriveSip"
			fraction = sip
	if reach > 0:
		var phase: float = smoothstep(0, 1, reach) + game.lean
		_window_pose(fraction, 2.0 * phase)
	else:
		_play(player, action, delta, distance, fraction)
	if sip >= 0 and not driving:
		_lift_pose(player, "SitSip" if game.seated else "IdleSip", sip, lifting != "coffee")
	if motion and not motion.approaching and reach==0:
		transfer_pose(player,motion)
	if "foot" in game and not driving and not motion and not game.seated:
		_leap_pose(player, game.foot)
		if not game.foot.air and not game.traversal.roof and not game.traversal.active:
			preload("plant_feet.gd").apply(player,game,LEGS,delta)
		else:
			player.erase("supports")
	else:
		player.erase("supports")
	player.face.sample(body,elapsed,delta,not first and not motion and not driving,feet,false,false)
	_step_aside(game, not first and not driving and not motion)
	for actor in crew:
		_update_crew(actor, game.camera.global_position, feet, delta)

func _update_crew(actor: Dictionary, eye: Vector3, feet: Vector3, dt: float):
	var node: Node3D = actor.root
	var spec: Dictionary = actor.spec
	var walk: Dictionary = catalog.walk
	node.visible = node.global_position.distance_to(eye) < walk.range
	if spec.has("lane"):
		var local := (node.get_parent() as Node3D).to_local(feet)
		var before := node.position
		actor.wait = maxf(0, actor.wait - dt)
		var angle: float = 0 if before.z > 90 else signf(before.x) * 1.44
		var talking: bool = elapsed < actor.chat and before.distance_to(local) < 3.0
		if talking:
			angle = atan2(local.x - before.x, local.z - before.z)
		elif actor.wait <= 0 and dt > 0:
			var radius:float=session.SPACE_RADIUS if "residents" in session else .63
			var lane:float=spec.lane*spec.dir
			var nearby:Array[Vector3]=[]
			if absf(local.y-before.y)<1.55 and absf(local.z-before.z)<3.:
				nearby.append(Vector3(local.x,before.y,local.z))
			for other in crew:
				if other.root==node or other.root.get_parent()!=node.get_parent(): continue
				var pos:Vector3=other.root.position
				if absf(before.z-pos.z)<3.: nearby.append(pos)
			var pace:float=spec.pace*dt
			var closest:=INF
			for pos in nearby:
				var gap:float=absf(pos.z-before.z)
				if gap>=closest or minf(absf(pos.x-lane),absf(pos.x-before.x))>.9: continue
				closest=gap
				var side:=signf(before.x-pos.x)
				if side==0.: side=spec.dir
				lane=lerpf(spec.lane*spec.dir,pos.x+side*(radius+.19),1.-smoothstep(.8,2.8,gap))
			var limit:float=walk.get("halfWidth",3.42)
			var dx:=clampf(clampf(lane,-limit,limit)-before.x,-pace*.86,pace*.86)
			var dz:float=spec.dir*sqrt(maxf(0,pace*pace-dx*dx))
			var next:=before+Vector3(dx,0,dz)
			next.z=clampf(next.z,walk.min,walk.max)
			if not clear_step(next,nearby,radius):
				# Never accept a sidestep without checking the entire group.
				var side:=signf(dx) if dx!=0 else float(spec.dir)
				next=before
				for sign_x in [side,-side]:
					var detour:=before+Vector3(sign_x*pace,0,0)
					if absf(detour.x)<=limit and clear_step(detour,nearby,radius):
						next=detour
						break
			node.position=next
			angle=node.rotation.y if next==before else atan2(next.x-before.x,next.z-before.z)
			if (before.z<walk.max and next.z>=walk.max) or (before.z>walk.min and next.z<=walk.min):
				spec.dir *= -1
				actor.wait = spec.pause
		node.rotation.y = lerp_angle(node.rotation.y, angle, 1 - exp(-6 * dt))
		if node.visible:
			_play(actor, "Idle" if talking or actor.wait > 0 or (dt>0 and node.position==before) else "Walk", dt, before.distance_to(node.position) / spec.scale)
	elif node.visible:
		if spec.get("serve", false) and "counter" in session:
			actor.cup.visible = session.order == "paid" or (
				session.pickup_time > 0 and not session.taking_cup
			)
			if session.serve_time > 0:
				_play(actor, "Serve", dt, 0, 1.0 - session.serve_time / session.counter.serve)
			else:
				_play(actor, "Idle", dt)
				# Stay put even on a fresh load with no previous animation.
				if actor.cup.visible:
					var rest := Transform3D(
						Basis(Vector3.UP, session.counter.yaw), _point(session.counter.rest)
					)
					actor.cup.global_transform = session.road.shop * rest
		elif spec.has("period"):
			actor.cup.visible = true
			var pct: float = fmod(elapsed + 1.4, spec.period) / catalog.sipSeconds
			if pct < 1:
				_play(actor, "SitSip", dt, 0, pct)
			else:
				_play(actor, "SitCup", dt)
		else:
			_play(actor, "Idle", dt)

	if node.visible:
		var nearby := node.global_position.distance_squared_to(eye)<144.
		var chatting: bool = not session.driving and actor.chat>elapsed and node.global_position.distance_to(feet)<3.
		var greeting: bool = spec.has("apron") and node.global_position.distance_to(feet)<3.6 and not session.driving
		var available: bool = actor.anim.current_animation=="Idle"
		var engage := available and (chatting or greeting)
		var target: Vector3 = player.face.eye_center() if nearby and engage else feet
		actor.face.sample(node,elapsed,dt,nearby,target,engage,chatting)

func clear_step(point: Vector3, neighbours: Array[Vector3], radius: float) -> bool:
	for other in neighbours:
		if point.distance_squared_to(other)<radius*radius: return false
	return true

# The gaze is part of the captured clip. During the final alignment step lift the trailing foot instead of turning both shoes flat on the spot.
func transfer_pose(actor: Dictionary,motion):
	var rig: Skeleton3D=actor.face.rig
	motion.settle(rig,actor.root,LEGS)
	if motion.pivot_phase<=0. or motion.pivot_phase>=1.: return
	var frame: Basis=rig.global_basis.orthonormalized().inverse()*actor.root.global_basis.orthonormalized()
	var weight:=smoothstep(.16,1.18,absf(motion.pivot_angle))
	for i in 2:
		var first:bool=(motion.pivot_angle>0)==(i==0)
		var u:=clampf((motion.pivot_phase-(0. if first else .41))/.59,0.,1.)
		var names: Array=LEGS[i]
		var chain: Array=[rig.find_bone(names[0]),rig.find_bone(names[1]),rig.find_bone(names[2]),frame.z]
		preload("plant_feet.gd").plant(rig,chain,.068*weight*pow(sin(PI*u),2))


# Return the supporting shoe's centre on the ground plane and its side.
# A zero side means a swing phase with no unambiguous contact.
func planted_shoe(feet: Vector3) -> Vector4:
	var rig: Skeleton3D = player.face.rig
	var soles: Array[Vector3] = []
	for leg in LEGS:
		var ankle := rig.get_bone_global_pose(rig.find_bone(leg[2])).origin
		var toe := rig.get_bone_global_pose(rig.find_bone(leg[2].replace("Foot","Toe0"))).origin
		soles.append(rig.to_global(ankle.lerp(toe,.45)))
	var lower := 0 if soles[0].y < soles[1].y else 1
	var sole := soles[lower]
	if sole.y > feet.y + .085 or absf(soles[0].y-soles[1].y)<.012:
		return Vector4.ZERO
	return Vector4(sole.x,feet.y,sole.z,-1. if lower==0 else 1.)

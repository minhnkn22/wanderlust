extends Node3D
## Somebody at arm's length: a pictured face that blinks, looks at things and speaks, hair of single strips, and clothes. Skin, hair and cloth each know how they
## take light, in either renderer. Everything is moved by one small picture of recorded bones, without a skeleton. See PERFORMER.md.
##
##   var host := Performer.new()
##   add_child(host)
##   if not host.open("/folder/of/packs", {"who": "somebody", "wears": "m_shirt", "moves": "typing"}): ...    # nobody there: put somebody else
##   host.step(delta)                    # every drawn frame
##   host.look(camera)                   # a node, a point of the world, or nobody: eyes first, then the head, as in actor.gd
##   host.speaking = 1.0                 # syllables of no language, until it is 0
##   host.follow(skeleton)               # instead of a recording: the bones of a skeleton with Rocketbox's or humanoid names
##   host.stands_in(sky, lamp)           # six sides of light that was worked out beforehand, then host.lit(sky, lamp) for now
##
## Made with tools/people/performer.py. No head comes with the engine.

const Pictures := preload("../pictures.gd")
const SKIN := preload("performer_skin.gdshader")
const HAIR := preload("performer_hair.gdshader")
const LASH := preload("performer_lash.gdshader")
const CLOTH := preload("performer_cloth.gdshader")
const MAGIC := "ATP1"
## Metres beyond which nobody sees a lash, and a lid that shuts.
const NEAR := 7.0
const MOODS := {"neutral": {}, "friendly": {"smile_l": 0.42, "smile_r": 0.38, "squint": 0.16, "inner": 0.10}, "smile": {"smile_l": 0.9, "smile_r": 0.82, "squint": 0.38, "inner": 0.2, "outer_l": 0.2, "outer_r": 0.2},
	"busy": {"frown": 0.16, "press": 0.10, "lid_half": 0.12}}
const VOWELS := [{"open": 0.34}, {"open": 0.22, "eh": 0.4}, {"oh": 0.75}, {"eh": 0.8}, {"open": 0.14, "oh": 0.5}, {"open": 0.42, "eh": 0.2}]
const CONSONANTS := [{"shut": 0.9}, {"ff": 0.7}, {"eh": 0.25}, {"shut": 0.4, "oh": 0.2}, {"eh": 0.35, "open": 0.05}, {}]
## How stuffs are woven: one over metres a tile, roughness, fuzz, strength of relief.
const STUFFS := {"plain": Vector4(31.25, 0.80, 0.22, 0.75), "oxford": Vector4(27.8, 0.82, 0.28, 0.8), "twill": Vector4(27.8, 0.80, 0.25, 0.8), "denim": Vector4(27.8, 0.86, 0.30, 0.9),
	"fleece": Vector4(25.0, 0.92, 0.75, 0.9), "jersey": Vector4(27.8, 0.86, 0.45, 0.8), "cord": Vector4(31.25, 0.80, 0.12, 0.9), "wool": Vector4(22.2, 0.88, 0.65, 0.9), "canvas": Vector4(33.3, 0.84, 0.25, 0.9)}

## What a swatch of skin on a screen is beside the same skin in daylight without its shine.
const FLESH := 0.8

# Path -> weakref. What nobody wears any more is released.
static var _kept := {}
static var _dots: ImageTexture

var sheet := {}
var moves := {}
## The motion that runs, and for how long already.
var doing := ""
var since := 0.0
## Motion -> how often it comes, against the others. Empty: all alike.
var habits := {}
## Above 0 they speak, and how loud.
var speaking := 0.0
var mood := "neutral"
var casts := true
var body: MeshInstance3D
var head: MeshInstance3D
var hair: MeshInstance3D
var brows: MeshInstance3D
var _paints: Array[ShaderMaterial] = []
var _dice := RandomNumberGenerator.new()
var _motion: ImageTexture
var _own: PackedFloat32Array
var _bones := PackedInt32Array()
var _rests: Array[Transform3D] = []
var _leads: Skeleton3D
var _at: Variant = null
var _aim := Vector2.ZERO
var _gaze := Vector2.ZERO
var _eyes := Vector2.ZERO
var _dart := Vector2.ZERO
var _turn := 0.0
var _now := 0.0
var _sky_from := PackedVector3Array()
var _lamp_from := PackedVector3Array()
var _blink := 1.5
var _next := 0.0
var _vowel := false
var _left := 0
var _mouth := {}
var _shown := PackedFloat32Array()
var _told := PackedVector2Array()
# What was read for this one. Others who wear the same share it, and it goes with the last of them.
var _holds := []


## What somebody needs, each a folder of its own, so that a game can fetch them one by one and nobody's clothes twice: path -> a file in it that proves it is there.
static func folders(folder: String, plan: Dictionary) -> Dictionary:
	var out := {folder.path_join(plan.who): "head.bin"}
	if plan.get("wears"): out[folder.path_join("clothes").path_join(plan.wears)] = "body.bin"
	if plan.get("moves"): out[folder.path_join("motions").path_join(plan.moves)] = "motion.json"
	out[folder.path_join("weaves")] = "skin.webp.bin"
	return out


## True if `folder` holds all that somebody needs.
static func there(folder: String, plan: Dictionary) -> bool:
	return files(folder, plan).all(func(path): return FileAccess.file_exists(path))


static func files(folder: String, plan: Dictionary) -> Array:
	var out := [folder.path_join("weaves/skin.webp.bin")]
	for name in ["head.bin", "face.webp.bin", "relief.webp.bin"]: out.append(folder.path_join(plan.who).path_join(name))
	if plan.get("wears"):
		for name in ["body.bin", "picture.webp.bin", "relief.webp.bin"]: out.append(folder.path_join("clothes").path_join(plan.wears).path_join(name))
		for slot in ["top", "legs"]: out.append(folder.path_join("weaves/%s.webp.bin" % _stuff(plan, slot)))
	if plan.get("moves"):
		for name in ["motion.bin", "motion.json"]: out.append(folder.path_join("motions").path_join(plan.moves).path_join(name))
	return out


static func _stuff(plan: Dictionary, slot: String) -> String: return plan.get("stuffs", {}).get(slot, "fleece" if slot == "top" else "twill")


## Reads the large files one in a frame, so that a game does not stop for as long as open() would take alone: `var held = await Performer.prepare(...)`. Keep what
## it returns until open() is done.
static func prepare(folder: String, plan: Dictionary) -> Array:
	var held := []
	for path: String in files(folder, plan):
		if path.ends_with(".webp.bin"): held.append(_picture(path))
		elif path.ends_with("head.bin") or path.ends_with("body.bin"): held.append(_read(path))
		else: continue
		await (Engine.get_main_loop() as SceneTree).process_frame
	return held


## `plan`: who, wears, moves, and `dyes` {top, legs, shoes, trim, shirt, hair: Color}, `stuffs` {top, legs: one of STUFFS}. False if something is missing.
func open(folder: String, plan: Dictionary, number := 1) -> bool:
	if not there(folder, plan): return false
	var who: String = folder.path_join(plan.who)
	var keeper := _read(who.path_join("head.bin"))
	if keeper == null: return false
	var read: Dictionary = keeper.what
	for part in get_children(): part.queue_free()
	_paints.clear()
	_holds = [keeper]
	hair = null
	body = null
	sheet = read.facts
	_dice.seed = hash(number)
	_shown.resize(sheet.acts.size())
	_shown.fill(0.0)
	_told.resize(8)
	_told.fill(Vector2.ONE)
	head = _part("Head", read.head, SKIN)
	var skin: ShaderMaterial = head.material_override
	skin.set_shader_parameter("picture", _picture(who.path_join("face.webp.bin")))
	skin.set_shader_parameter("relief", _picture(who.path_join("relief.webp.bin")))
	skin.set_shader_parameter("pores", _picture(folder.path_join("weaves/skin.webp.bin")))
	for key in ["roots", "flesh", "dye", "sheet"]: skin.set_shader_parameter(key, _vector(sheet.paint[key]))
	skin.set_shader_parameter("bald", 0.0 if read.has("hair") else 1.0)
	skin.set_shader_parameter("eyes", PackedVector3Array(sheet.eyes.map(_vector)))
	_shapes(skin, read.head_shapes, sheet.rows, sheet.moving)
	brows = _part("Brows", read.brow, LASH)
	brows.visibility_range_end = NEAR
	brows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shapes(brows.material_override, read.brow_shapes, sheet.brow_rows, sheet.brow_moving)
	if read.has("hair"):
		hair = _part("Hair", read.hair, HAIR)
		var gain: Array = sheet.gain
		hair.material_override.set_shader_parameter("gain", Vector2(gain[0] if gain.size() > 0 else 1.0, gain[1] if gain.size() > 1 else 1.0))
	if plan.get("wears"):
		var wardrobe := folder.path_join("clothes").path_join(plan.wears)
		var clothes := _read(wardrobe.path_join("body.bin"))
		if clothes == null: return false
		_holds.append(clothes)
		body = _part("Body", clothes.what.body, CLOTH)
		var cloth: ShaderMaterial = body.material_override
		cloth.set_shader_parameter("picture", _picture(wardrobe.path_join("picture.webp.bin")))
		cloth.set_shader_parameter("relief", _picture(wardrobe.path_join("relief.webp.bin")))
		cloth.set_shader_parameter("skin", _vector(sheet.paint.flesh))
		for slot in ["top", "legs"]:
			var stuff := _stuff(plan, slot)
			cloth.set_shader_parameter("weave_" + slot, _picture(folder.path_join("weaves/%s.webp.bin" % stuff)))
			cloth.set_shader_parameter("stuff_" + slot, STUFFS[stuff])
	dye(plan.get("dyes", {}))
	for paint in _paints:
		paint.set_shader_parameter("neck_at", _vector(sheet.neck))
		paint.set_shader_parameter("head_at", _vector(sheet.head))
		paint.set_shader_parameter("seed", _dice.randf() * 10.0)
	moves = {}
	doing = ""
	since = 0.0
	if plan.get("moves"):
		moves = _recording(folder.path_join("motions").path_join(plan.moves).path_join("motion"))
		if moves.is_empty(): return false
		_tell("motion", moves.picture)
		step(0.0)
		step(_dice.randf() * seconds(doing))
	else:
		_still()
	return true


## Other colours, as a screen shows them: top, legs, shoes, trim, shirt, tie, leather, sole, sock, skin, hair. Trim that nobody names goes with the top.
func dye(colours: Dictionary) -> void:
	if colours.has("top") and not colours.has("trim"):
		colours = colours.duplicate()
		var top := Color(colours.top)
		colours.trim = top.lerp(Color(0.86, 0.84, 0.79) if top.get_luminance() < 0.6 else Color(0.35, 0.35, 0.36), 0.55)
	for slot: String in colours:
		if slot == "hair": hair_as(Color(colours.hair))
		elif body:
			var c := Color(colours[slot]).srgb_to_linear()
			body.material_override.set_shader_parameter(slot, Vector3(c.r, c.g, c.b))


## Hair of another colour, or null for their own. Light and dark strands stay what they are to each other.
func hair_as(colour: Variant) -> void:
	var was: Vector3 = _vector(sheet.hair).max(Vector3.ONE * 0.002)
	var to := was
	if colour is Color:
		var c: Color = colour.srgb_to_linear()
		to = Vector3(c.r, c.g, c.b)
	if hair: hair.material_override.set_shader_parameter("dyed", to / was)
	# Brows follow half the way, and the scalp shows roots and not skin.
	if brows: brows.material_override.set_shader_parameter("dyed", (to / was).lerp(Vector3.ONE, 0.5))
	head.material_override.set_shader_parameter("roots", _vector(sheet.paint.roots) * to / was)


## Another skin, as a screen shows it, or null for their own. It is reckoned from the skin that they have, not from what anybody calls it.
func tint(to: Variant) -> void:
	var share := Vector3.ONE
	if to is Color:
		var c: Color = to.srgb_to_linear()
		share = Vector3(c.r, c.g, c.b) * FLESH / _vector(sheet.paint.flesh).max(Vector3.ONE * 0.01)
	_tell("tint", share)


## Whether they cast shadows. Somebody in baked light alone need not. Brows and lashes never do. Hair is half of all their faces, and each map of a sun's
## shadow draws it again: without `locks` the head and the body alone stand in the light, which nobody sees on a pavement.
func shadows(on: bool, locks := true) -> void:
	casts = on
	for part: MeshInstance3D in [head, body, hair]:
		if part: part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on and (locks or part != hair) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Light from one side: how much, and where it comes from in the world. Black ends it.
func glow(light: Vector3, from := Vector3.BACK) -> void:
	_tell("glow", light)
	_tell("glow_from", from.normalized())


func seconds(motion: String) -> float: return maxf((moves.motions[motion].frames - 1) / float(moves.motions[motion].rate), 0.04)


## Whom they look at: a Node3D that may move, a point of the world, or null for what the recording shows. A Vector2 is an angle aside (left is positive) and up, radians.
func look(at: Variant) -> void: _at = at


## Nobody looks over their own back: then they go on as if nobody was there.
func sees(point: Vector3) -> bool: return absf(_toward(point).x) < 1.5


func _toward(point: Vector3) -> Vector2:
	var t := _bone(5)
	var d := t.basis.inverse() * (global_transform.affine_inverse() * point - eye_point())
	return Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))


## Between the eyes, in this node's space, where the recording has them now.
func eye_point() -> Vector3:
	var at: Vector3 = (_vector(sheet.eyes[0]) + _vector(sheet.eyes[1])) * 0.5
	return _bone(5) * at


## Light that was worked out beforehand for where they stand: what reaches surfaces that look along their own +x, -x, +y, -y, +z and -z, for each unit of sky
## and of lamps (tools/roomlight). Then the lights of the engine leave them alone.
func stands_in(sky: Array, lamp: Array) -> void:
	_sky_from = PackedVector3Array(sky)
	_lamp_from = PackedVector3Array(lamp)
	_tell("baked", 1.0)
	_tell("sky_from", _sky_from)
	_tell("lamp_from", _lamp_from)


## How much sky and lamps there are now.
func lit(sky: Vector3, lamp: Vector3) -> void:
	_tell("sky_light", sky)
	_tell("lamp_light", lamp)
	if _sky_from.is_empty(): return
	var key := Vector3.ZERO
	for i in 3: key[i] = ((_sky_from[i * 2] - _sky_from[i * 2 + 1]) * sky + (_lamp_from[i * 2] - _lamp_from[i * 2 + 1]) * lamp).dot(Vector3(0.3, 0.59, 0.11))
	key = key.normalized()
	var much := Vector3.ZERO
	for i in 3: much += ((_sky_from[i * 2] - _sky_from[i * 2 + 1]) * sky + (_lamp_from[i * 2] - _lamp_from[i * 2 + 1]) * lamp) * key[i] * absf(key[i])
	_tell("key", key)
	_tell("key_light", much.max(Vector3.ZERO))


## Time goes on.
func step(dt: float) -> void:
	if sheet.is_empty(): return
	_now += dt
	if not moves.is_empty():
		since += dt
		while doing == "" or since >= seconds(doing):
			if doing != "": since -= seconds(doing)
			doing = _choose()
		var r: Dictionary = moves.motions[doing]
		_tell("row", r.first + minf(since * r.rate, r.frames - 1.001))
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	_live(dt, camera == null or camera.global_position.distance_squared_to(global_position + Vector3.UP * 1.4) < NEAR * NEAR)


## The bones of a skeleton move this one from now on: call it each frame after the skeleton has its pose. Names are Rocketbox's ("Bip01_L_Forearm") or humanoid.
## `home` is the skeleton's own space as seen from here. If its own body was not bound in its rest, `skin` says how it was, and `laid` how it lay then: from
## this node's space to that of its mesh.
func follow(rig: Skeleton3D, home := Transform3D.IDENTITY, skin: Skin = null, laid: Variant = null) -> void:
	if _leads != rig:
		_leads = rig
		_bones.clear()
		_rests.clear()
		var bound := {}
		if skin: for i in skin.get_bind_count(): bound[rig.find_bone(skin.get_bind_name(i)) if skin.get_bind_name(i) else skin.get_bind_bone(i)] = skin.get_bind_pose(i)
		for name: String in sheet.bones:
			var i := rig.find_bone(name)
			if i < 0: i = rig.find_bone(_rocketbox(name))
			_bones.append(i)
			_rests.append(bound[i] if bound.has(i) else rig.get_bone_global_rest(i).affine_inverse() if i >= 0 else Transform3D.IDENTITY)
	var back: Transform3D = laid if laid is Transform3D else home.affine_inverse()
	var last := Transform3D.IDENTITY
	for k in _bones.size():
		if _bones[k] >= 0: last = home * rig.get_bone_global_pose(_bones[k]) * _rests[k] * back
		_write(k, last)
	_send()


func _still() -> void:
	_leads = null
	_own.resize(sheet.bones.size() * 8)
	_motion = null
	for k in sheet.bones.size(): _write(k, Transform3D.IDENTITY)
	_send()


func _write(k: int, t: Transform3D) -> void:
	var q := t.basis.get_rotation_quaternion()
	var i := k * 8
	_own[i] = q.x
	_own[i + 1] = q.y
	_own[i + 2] = q.z
	_own[i + 3] = q.w
	_own[i + 4] = t.origin.x
	_own[i + 5] = t.origin.y
	_own[i + 6] = t.origin.z


func _send() -> void:
	var image := Image.create_from_data(sheet.bones.size() * 2, 1, false, Image.FORMAT_RGBAF, _own.to_byte_array())
	if _motion == null:
		_motion = ImageTexture.create_from_image(image)
		_tell("motion", _motion)
		_tell("row", 0.0)
	else: _motion.update(image)


# Where a bone takes what hangs on it, now.
func _bone(k: int) -> Transform3D:
	if moves.is_empty(): return Transform3D(Basis(Quaternion(_own[k * 8], _own[k * 8 + 1], _own[k * 8 + 2], _own[k * 8 + 3])), Vector3(_own[k * 8 + 4], _own[k * 8 + 5], _own[k * 8 + 6]))
	var r: Dictionary = moves.motions[doing]
	var at: int = (int(r.first + minf(since * r.rate, r.frames - 1.001)) * int(moves.bones) * 2 + k * 2) * 8
	var raw: PackedByteArray = moves.raw
	var f := func(i: int) -> float: return raw.decode_half(at + i * 2)
	return Transform3D(Basis(Quaternion(f.call(0), f.call(1), f.call(2), f.call(3)).normalized()), Vector3(f.call(4), f.call(5), f.call(6)))


func _live(dt: float, near: bool) -> void:
	_aim = Vector2.ZERO
	if _at is Vector2: _aim = _at
	elif _at is Vector3 or (is_instance_valid(_at) and _at is Node3D):
		var to := _toward(_at if _at is Vector3 else _at.global_position)
		if absf(to.x) < 1.5: _aim = Vector2(clampf(to.x, -1.15, 1.15), clampf(to.y, -0.6, 0.45))
	# The eyes are there first. The head follows and takes most of the way.
	_gaze = _gaze.lerp(_aim * 0.8, 1.0 - exp(-dt * 5.0))
	_eyes = _eyes.lerp((_aim - _gaze).clampf(-0.5, 0.5) + _dart, 1.0 - exp(-dt * 30.0))
	_tell("gaze", _gaze)
	if not near: return
	if _now > _turn:
		_turn = _now + _dice.randf_range(0.4, 2.2)
		_dart = Vector2(_dice.randfn(0.0, 0.035), _dice.randfn(0.0, 0.018)).clampf(-0.1, 0.1)
	head.material_override.set_shader_parameter("eye_look", _eyes)
	# Down in 0.07 s and up in 0.15 s, every few seconds.
	var t := _now - _blink
	var lid := 0.0
	if t > 0.0:
		lid = smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(0.09, 0.24, t))
		if t > 0.26: _blink = _now + (0.06 if _dice.randf() < 0.1 else _dice.randf_range(1.8, 5.5))
	# An eye that looks down takes the upper lid with it.
	lid = clampf(lid - (_eyes.y + _gaze.y * 0.25) * 0.9, 0.0, 1.0)
	_speak()
	var wants: Dictionary = MOODS.get(mood, {})
	var soft := 1.0 - exp(-dt * 6.5)
	var quick := 1.0 - exp(-dt * 24.0)
	var told := PackedVector2Array()
	for i in sheet.acts.size():
		var act: String = sheet.acts[i]
		var want: float = wants.get(act, 0.0)
		if act == "lid": _shown[i] = maxf(lid * 2.0 - 1.0, 0.0)
		elif act == "lid_half": _shown[i] = maxf(1.0 - absf(lid * 2.0 - 1.0), want * (1.0 - lid))
		else:
			if speaking > 0.0 and (act.begins_with("smile") or act == "press"): want *= 0.6
			_shown[i] = lerpf(_shown[i], want + _mouth.get(act, 0.0), quick if act in ["open", "oh", "eh", "ff", "shut"] else soft)
		if _shown[i] > 0.01: told.append(Vector2(i, _shown[i]))
	# The card takes eight. What shows least stays away.
	if told.size() > 8:
		var all := Array(told)
		all.sort_custom(func(a, b): return a.y > b.y)
		told = PackedVector2Array(all.slice(0, 8))
	told.resize(8)
	if told == _told: return
	_told = told
	head.material_override.set_shader_parameter("doing", told)
	brows.material_override.set_shader_parameter("doing", told)


# Vowels and what is between them take turns, about five syllables in a second, with a breath after some.
func _speak() -> void:
	if speaking <= 0.0:
		_mouth = {}
		_left = 0
		return
	if _now < _next: return
	_mouth = {}
	if _left <= 0:
		_left = _dice.randi_range(4, 11)
		_next = _now + _dice.randf_range(0.14, 0.34)
		_vowel = false
		return
	_vowel = not _vowel
	var loud := _dice.randf_range(0.55, 1.15)
	var from: Array = VOWELS if _vowel else CONSONANTS
	var some: Dictionary = from[_dice.randi() % from.size()]
	for act: String in some: _mouth[act] = some[act] * loud * speaking
	_next = _now + (_dice.randf_range(0.09, 0.19) if _vowel else _dice.randf_range(0.05, 0.09))
	if _vowel: _left -= 1


func _choose() -> String:
	var known := {}
	for name in moves.motions:
		var often: float = habits.get(name, 0.0) if habits else 1.0
		if often > 0.0: known[name] = often
	if known.is_empty(): return moves.motions.keys()[0]
	var left: float = _dice.randf() * known.values().reduce(func(a, b): return a + b, 0.0)
	for name in known:
		left -= known[name]
		if left <= 0.0: return name
	return known.keys()[-1]


func _tell(key: StringName, value: Variant) -> void:
	for paint in _paints: paint.set_shader_parameter(key, value)


func _part(name_: String, shape: Mesh, shader: Shader) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = name_
	out.mesh = shape
	# The bones are not the engine's, so it has to be told how far somebody reaches.
	out.custom_aabb = AABB(Vector3(-0.95, -0.1, -0.95), Vector3(1.9, 2.2, 1.9))
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter("dots", _chance())
	out.material_override = paint
	_paints.append(paint)
	add_child(out)
	return out


func _shapes(paint: ShaderMaterial, picture: Texture2D, rows: int, points: int) -> void:
	paint.set_shader_parameter("shapes", picture)
	paint.set_shader_parameter("shape_rows", rows)
	paint.set_shader_parameter("shape_points", points)


static func _vector(from: Array) -> Vector3: return Vector3(from[0], from[1], from[2])


static func _rocketbox(name: String) -> String:
	const PLAIN := {"Hips": "Pelvis", "Spine": "Spine", "Chest": "Spine1", "UpperChest": "Spine2", "Neck": "Neck", "Head": "Head"}
	const LIMB := {"Shoulder": "Clavicle", "UpperArm": "UpperArm", "LowerArm": "Forearm", "Hand": "Hand", "UpperLeg": "Thigh", "LowerLeg": "Calf", "Foot": "Foot", "Toes": "Toe0"}
	if PLAIN.has(name): return "Bip01_" + PLAIN[name]
	var side := "L" if name.begins_with("Left") else "R"
	var rest := name.trim_prefix("Left").trim_prefix("Right")
	if LIMB.has(rest): return "Bip01_%s_%s" % [side, LIMB[rest]]
	var fingers := ["Thumb", "Index", "Middle", "Ring", "Little"]
	for i in 5:
		if rest.begins_with(fingers[i]):
			var joint: int = (["Metacarpal", "Proximal", "Distal"] if i == 0 else ["Proximal", "Intermediate", "Distal"]).find(rest.trim_prefix(fingers[i]))
			return "Bip01_%s_Finger%d%s" % [side, i, str(joint) if joint else ""]
	return ""


static func _chance() -> Texture2D:
	if _dots == null:
		var dice := RandomNumberGenerator.new()
		dice.seed = 11
		var all := PackedByteArray()
		all.resize(65536)
		for i in range(0, 65536, 4): all.encode_u32(i, dice.randi())
		_dots = ImageTexture.create_from_image(Image.create_from_data(256, 256, false, Image.FORMAT_R8, all))
	return _dots


static func _picture(path: String) -> Texture2D:
	var was: Texture2D = _kept[path].get_ref() if _kept.has(path) else null
	if was: return was
	if not FileAccess.file_exists(path): return null
	var out := Pictures.load_texture(path)
	if path.get_file() == "picture.webp.bin" and out:
		# Clothes say two things, and half of 22 MB on the card would be for nothing.
		var two := out.get_image()
		if not two.is_compressed():
			two.convert(Image.FORMAT_RG8)
			out = ImageTexture.create_from_image(two)
	_kept[path] = weakref(out)
	return out


static func _recording(path: String) -> Dictionary:
	var about = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	if not about is Dictionary or about.get("version") != 1: return {}
	var raw := FileAccess.get_file_as_bytes(path + ".bin")
	var wide := int(about.bones) * 2
	if raw.is_empty() or raw.size() % (wide * 8) != 0: return {}
	about.raw = raw
	about.picture = ImageTexture.create_from_image(Image.create_from_data(wide, raw.size() / (wide * 8), false, Image.FORMAT_RGBAH, raw))
	return about


## Meshes, pictures of shapes and the header of a file, or nothing.
static func _read(path: String) -> Keeper:
	var was: Keeper = _kept[path].get_ref() if _kept.has(path) else null
	if was: return was
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_buffer(4).get_string_from_ascii() != MAGIC: return null
	var long := file.get_32()
	var size := file.get_32()
	var facts = JSON.parse_string(file.get_buffer(long).get_string_from_utf8())
	var blob := file.get_buffer(file.get_length() - file.get_position()).decompress(size, FileAccess.COMPRESSION_ZSTD)
	if not facts is Dictionary or blob.size() != size: return null
	var part := func(what: String) -> PackedByteArray: return blob.slice(int(facts.parts[what][0]), int(facts.parts[what][0]) + int(facts.parts[what][1]))
	var out := {"facts": facts}
	for kind in ["head", "hair", "brow", "body"]:
		if not facts.parts.has(kind + "_at"): continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = part.call(kind + "_at").to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = part.call(kind + "_normal").to_vector3_array()
		a[Mesh.ARRAY_TANGENT] = part.call(kind + "_tangent").to_float32_array()
		a[Mesh.ARRAY_TEX_UV] = part.call(kind + "_uv").to_vector2_array()
		if facts.parts.has(kind + "_uv2"): a[Mesh.ARRAY_TEX_UV2] = part.call(kind + "_uv2").to_vector2_array()
		a[Mesh.ARRAY_COLOR] = _colours(part.call(kind + "_color"))
		a[Mesh.ARRAY_CUSTOM0] = part.call(kind + "_own").to_float32_array()
		a[Mesh.ARRAY_INDEX] = part.call(kind + "_index").to_int32_array()
		var coarse := {}
		var edges: Array = facts.edges.get(kind, [])
		for k in edges.size():
			if facts.parts.has("%s_lod%d" % [kind, k]): coarse[float(edges[k])] = part.call("%s_lod%d" % [kind, k]).to_int32_array()
		var shape := ArrayMesh.new()
		shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], coarse, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		out[kind] = shape
		if facts.parts.has(kind + "_shapes"):
			var raw: PackedByteArray = part.call(kind + "_shapes")
			out[kind + "_shapes"] = ImageTexture.create_from_image(Image.create_from_data(1024, raw.size() / 8192, false, Image.FORMAT_RGBAH, raw))
	var keeper := Keeper.new()
	keeper.what = out
	_kept[path] = weakref(keeper)
	return keeper


class Keeper:
	extends RefCounted
	var what := {}


# Bytes as an image are colours, and the engine turns those into what a mesh wants without a loop here.
static func _colours(raw: PackedByteArray) -> PackedColorArray:
	var count := raw.size() / 4
	var image := Image.create_from_data(count, 1, false, Image.FORMAT_RGBA8, raw) if count <= 16384 else null
	if image:
		image.convert(Image.FORMAT_RGBAF)
		return image.get_data().to_color_array()
	var out := PackedColorArray()
	for from in range(0, count, 16384): out.append_array(_colours(raw.slice(from * 4, mini(count, from + 16384) * 4)))
	return out

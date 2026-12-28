extends Node3D
## One close, articulated figure. Give step() the world frame at the soles, seat
## surface or car origin, facing -Z. See PLAYER.md for the controls and limits.

signal finished(how: String)

const Pictures := preload("../pictures.gd")
const HALF_TURN := Basis(Vector3.UP, PI)
const ONLY := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
const ON := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
var rig: Skeleton3D
var _actor: Node3D
var _anim: AnimationPlayer
var _parts: Array[MeshInstance3D] = []
var _body: MeshInstance3D
var _shade: MeshInstance3D
var _sheet: Dictionary
var _legs: Array[Leg] = []
var _lids := []
var _time := 0.0
var _how := ""
var _last: Transform3D
var _phase := 0.0
var _pivot := 0.0
var _settling := 0.0
var _stance := 0


class Leg:
	var hip: int
	var shin: int
	var foot: int
	var toe: int
	var anchor := Vector3.INF
	var offset := Vector3.ZERO

	func _init(skeleton: Skeleton3D, prefix: String):
		hip = skeleton.find_bone(prefix + "_Thigh")
		shin = skeleton.find_bone(prefix + "_Calf")
		foot = skeleton.find_bone(prefix + "_Foot")
		toe = skeleton.find_bone(prefix + "_Toe0")


## A failed change of clothes leaves the previous figure alone.
func open(folder: String) -> bool:
	var file := folder.path_join("player.json")
	if not FileAccess.file_exists(file): return false
	var sheet = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not sheet is Dictionary or sheet.get("version") != 1: return false
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var bytes := FileAccess.get_file_as_bytes(folder.path_join("rig.glb.bin"))
	if bytes.is_empty() or doc.append_from_buffer(bytes, "", state, GLTFDocument.IMPORT_FLAG_GENERATE_TANGENT_ARRAYS) != OK:
		return false
	# The wrist must go back to its original pose even when a track is constant.
	var actor := doc.generate_scene(state, 30, false, false) as Node3D
	if not actor: return false
	var animator := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var skeleton := actor.find_child("Skeleton3D", true, false) as Skeleton3D
	var parts: Array[MeshInstance3D] = []
	var body: MeshInstance3D
	for part: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		var mat := part.mesh.surface_get_material(0) as StandardMaterial3D
		var kind := mat.resource_name.get_slice("_", 1)
		mat.albedo_texture = Pictures.load_texture(folder.path_join(kind + "_map.webp.bin"))
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.metallic_specular = 0.24
		mat.roughness = 0.79
		if kind == "opacity":
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.35
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		else:
			mat.normal_enabled = true
			mat.normal_texture = Pictures.load_texture(folder.path_join(kind + "_normalMap.webp.bin"))
			if kind == "body": body = part
			if kind == "head":
				mat.roughness = 0.61
				mat.normal_scale = 0.68
		if not mat.albedo_texture or (mat.normal_enabled and not mat.normal_texture):
			actor.free()
			return false
		parts.append(part)
	if not body or parts.size() != 3 or not skeleton or not animator:
		actor.free()
		return false
	for clip in ["Idle", "Walk", "Run", "Sit", "Drive", "BoardIn", "BoardOut"]:
		if not animator.has_animation(clip):
			actor.free()
			return false
		if clip in ["Idle", "Walk", "Run", "Sit"]:
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	if _actor: _actor.free()
	if not _shade: _shade = _contact()
	_sheet = sheet
	_actor = actor
	_parts = parts
	_body = body
	_anim = animator
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	rig = skeleton
	add_child(_actor)
	_legs.clear()
	_lids.clear()
	for side in ["L", "R"]:
		var prefix := "Bip01_" + str(side)
		_legs.append(Leg.new(rig, prefix))
		var lid := rig.find_bone(prefix + "EyeBlinkTop")
		_lids.append([lid, rig.get_bone_rest(lid).origin])
	_how = ""
	return true


# The sun casts the moving silhouette. A short diffuse shadow stays under
# the soles indoors too, where there may be no shadow map.
func _contact() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.86, 1.04)
	var fall := GradientTexture2D.new()
	fall.fill = GradientTexture2D.FILL_RADIAL
	fall.fill_from = Vector2(0.5, 0.5)
	fall.fill_to = Vector2(1, 0.5)
	fall.gradient = Gradient.new()
	fall.gradient.colors = PackedColorArray([Color(0,0,0,0.33), Color(0,0,0,0)])
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = fall
	plane.material = mat
	node.mesh = plane
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func warm() -> Array[MeshInstance3D]:
	var all := _parts.duplicate()
	if _actor:
		_show("all")
		_shade.visible = true
		all.append(_shade)
	return all


func _show(seen: String) -> void:
	for part in _parts:
		part.cast_shadow = ONLY if seen == "shadow" or (seen == "headless" and part != _body) else ON


func step(dt: float, now: Dictionary) -> void:
	if not _actor: return
	var how: String = now.how
	var at: Transform3D = now.at
	var car = now.get("car")
	_time += dt
	_show(now.get("seen", "all"))
	_shade.visible = how == "foot"
	match how:
		"car":
			if car: at *= car.springs.body()
			_actor.global_transform = at * Transform3D(HALF_TURN, Vector3.ZERO)
			_sample("Drive", 0.5 + clampf(now.get("wheel", 0.0), -0.75, 0.75) / 1.5)
		"seat":
			_actor.global_transform = at * Transform3D(HALF_TURN.scaled(Vector3.ONE * _sheet.scale), Vector3.DOWN * _sheet.seat)
			if _how != how: _anim.play("Sit")
			_anim.advance(dt)
		"foot":
			_walk(dt, at, now)
	_how = how
	_last = at
	# Eyelids from the Rocketbox expression rig, in bind space.
	var t := fmod(_time, 7.1)
	var lid := lerpf(1.0, 0.2, smoothstep(0.018, 0.113, minf(absf(t - 1.03), absf(t - 4.83))))
	for pair in _lids:
		rig.set_bone_pose_position(pair[0], pair[1] + Vector3(-0.014, 0.002, 0) * lid)


func _sample(clip: String, fraction: float) -> void:
	if _anim.current_animation != clip: _anim.play(clip)
	_anim.seek(_anim.current_animation_length * fraction, true)


func _walk(dt: float, at: Transform3D, now: Dictionary) -> void:
	var distance := ((at.origin - _last.origin) * Vector3(1, 0, 1)).length()
	var reset := _how != "foot" or distance > 0.6
	if reset:
		distance = 0.0
		_phase = 0.0
		_pivot = 0.0
		_settling = 0.0
		for leg in _legs:
			leg.anchor = Vector3.INF
			leg.offset = Vector3.ZERO
	var lift: float = now.get("lift", 0.0)
	var bend := clampf(now.get("load", 0.0), 0, 1)
	var speed: float = now.get("speed", 0.0)
	var action := "Idle"
	if speed > 0.001:
		action = "Run" if now.get("running", false) else "Walk"
		_phase = fposmod(_phase + distance / _sheet.stride[action], 1.0)
	var changed := _anim.current_animation != action
	if changed:
		_settling = 0.0
		if action == "Idle" and not reset:
			# Finish the swinging step first. Transfer weight to that shoe,
			# then bring the other one back underneath the hips.
			_stance = 0 if _legs[0].anchor.is_finite() else 1
			_settling = 0.36
		_anim.play(action, 0.0 if reset else 0.16)
	if action != "Idle":
		var length := _anim.current_animation_length
		_anim.seek(fposmod(_phase * length - dt, length))
	_anim.advance(dt)
	_actor.global_transform = at * Transform3D(HALF_TURN.scaled(Vector3.ONE * _sheet.scale), Vector3.UP * (lift - 0.078 * bend))
	_shade.global_transform = at.translated_local(Vector3.UP * 0.012)
	var angle := 0.0 if reset else absf(_last.basis.z.signed_angle_to(at.basis.z, Vector3.UP))
	if action == "Idle" and (angle > 0.001 or fmod(_pivot, 1.0) > 0.0):
		var end := floorf(_pivot) + 1.0
		_pivot = minf(end, _pivot + maxf(angle / 0.52, dt * 4.0))
	var floor_at: Callable = now.get("floor", Callable())
	var drop := 0.0
	for i in 2:
		var leg := _legs[i]
		var toe := rig.to_global(rig.get_bone_global_pose(leg.toe).origin)
		var u := fposmod(_phase + i * 0.5, 1.0)
		var support := action == "Idle" or (u >= 0.30 and u < 0.78 if action == "Walk" else u >= 0.34 and u < 0.55)
		var up := 0.0
		if action == "Idle":
			if _settling > 0.0:
				var swing := _settling / 0.18 - (0.0 if i == _stance else 1.0)
				if swing > 0.0 and swing <= 1.0:
					support = false
					up = 0.055 * sin(PI * swing)
			elif int(_pivot) % 2 == i:
				up = 0.067 * pow(sin(PI * _pivot), 2)
		if support and up < 0.001 and lift <= 0.0:
			if not leg.anchor.is_finite(): leg.anchor = toe + leg.offset * Vector3(1,0,1)
			leg.offset = (leg.anchor - toe) * Vector3(1, 0, 1)
		else:
			leg.anchor = Vector3.INF
			leg.offset.y = 0
			leg.offset = leg.offset.move_toward(Vector3.ZERO, dt * 2.4)
		if floor_at.is_valid() and lift <= 0.0:
			var height: float = floor_at.call(toe + leg.offset)
			if is_finite(height): up += clampf(height - at.origin.y, -0.22, 0.22)
		leg.offset.y = up + 0.078 * bend
		if leg.anchor.is_finite():
			# Keep the toe on the floor through the blend too. Lower the
			# pelvis just enough for the longest reach of the two legs.
			leg.offset.y = up + at.origin.y + 0.004 - toe.y
			var a := rig.to_global(rig.get_bone_global_pose(leg.hip).origin)
			var b := rig.to_global(rig.get_bone_global_pose(leg.shin).origin)
			var c := rig.to_global(rig.get_bone_global_pose(leg.foot).origin)
			var reach := a.distance_to(b) + b.distance_to(c) - 0.0005
			var d := a - c - leg.offset
			drop = maxf(drop, d.y - sqrt(maxf(0, reach * reach - d.x * d.x - d.z * d.z)))
	_settling = maxf(0, _settling - dt)
	drop = minf(drop, 0.13)
	_actor.global_position.y -= drop
	for leg in _legs:
		var delta := leg.offset + Vector3.UP * drop
		if delta.length_squared() > 0.0000001:
			_plant(leg, delta, -at.basis.z)


# Two-link solve in skeleton space. Keep the captured ankle orientation so
# the heel can rise around the planted toe.
func _plant(leg: Leg, delta: Vector3, ahead: Vector3) -> void:
	var thigh := rig.get_bone_global_pose(leg.hip)
	var shin := rig.get_bone_global_pose(leg.shin)
	var shoe := rig.get_bone_global_pose(leg.foot)
	var a := thigh.origin
	var b := shin.origin
	var c := shoe.origin
	var inverse := rig.global_basis.inverse()
	var goal := c + inverse * delta
	var axis := (goal - a).normalized()
	var upper := a.distance_to(b)
	var lower := b.distance_to(c)
	var dist := clampf(a.distance_to(goal), absf(upper - lower) + 0.0001, upper + lower - 0.0001)
	var along := (upper * upper + dist * dist - lower * lower) / (2.0 * dist)
	var pole := (b - a).slide((c - a).normalized())
	var forward := inverse * ahead
	if pole.dot(forward) < 0.008: pole = forward
	var knee := a + axis * along + pole.slide(axis).normalized() * sqrt(maxf(0, upper * upper - along * along))
	thigh.basis = Basis(Quaternion((b - a).normalized(), (knee - a).normalized())) * thigh.basis
	rig.set_bone_global_pose(leg.hip, thigh)
	shin = rig.get_bone_global_pose(leg.shin)
	var moved := rig.get_bone_global_pose(leg.foot).origin
	shin.basis = Basis(Quaternion((moved - shin.origin).normalized(), (goal - shin.origin).normalized())) * shin.basis
	rig.set_bone_global_pose(leg.shin, shin)
	shoe.origin = rig.get_bone_global_pose(leg.foot).origin
	rig.set_bone_global_pose(leg.foot, shoe)

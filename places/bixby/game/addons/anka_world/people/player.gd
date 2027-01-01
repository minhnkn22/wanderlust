extends Node3D
## One close, articulated figure. Give step() the world frame at the soles, seat
## surface or car origin, facing -Z. See PLAYER.md for the controls and limits.

signal finished(how: String)

const Pictures := preload("../pictures.gd")
const Worn := preload("looks.gdshader")
const Strands := preload("looks_strands.gdshader")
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
var _upper := PackedInt32Array()
var _time := 0.0
var _how := ""
var _last: Transform3D
var _phase := 0.0
var _pivot := 0.0
var _settling := 0.0
var _stance := 0
var _lowering := 0.0

const CROSSING := 1.56
var _crossed := 0.0
var _transfer := {}
var _door := ""
var _outside: Transform3D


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
	if not sheet.has_all(["scale", "seat", "stride", "phase", "clock", "boarding"]): return false
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var bytes := FileAccess.get_file_as_bytes(folder.path_join("rig.glb.bin"))
	var ok := not bytes.is_empty() and doc.append_from_buffer(bytes, "", state, GLTFDocument.IMPORT_FLAG_GENERATE_TANGENT_ARRAYS) == OK
	bytes.clear()
	if not ok: return false
	# The wrist must go back to its original pose even when a track is constant.
	var actor := doc.generate_scene(state, 30, false, false) as Node3D
	state = null
	doc = null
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
	if _actor:
		_close()
		_actor.free()
	if not _shade: _shade = _contact()
	_sheet = sheet
	_actor = actor
	_parts = parts
	_body = body
	_anim = animator
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	rig = skeleton
	_upper = PackedInt32Array([rig.find_bone("Bip01_Spine")])
	var index := 0
	while index < _upper.size():
		_upper.append_array(rig.get_bone_children(_upper[index]))
		index += 1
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


## Other colours for the figure that is open now; another figure has to be dressed again. `sheet` tells of each picture (body, head, opacity) which part
## a spot of it belongs to: {"parts": Texture2D with a part in each channel, "of": ["skin", "top", ...], "mean": [[r, g, b], ...] in light,
## "folds": [stops from its darkest folds to its brightest seams, ...]}.
## `colours` has a Color for each part that is to change. The rest stays as it was scanned. `feel` may say of a part how it takes a colour:
## {"hues": 1 if the picture's own hues count, "folds": the deepest wanted, "bright": its brightest spot as a share of the colour}.
## The shaders are the same with and without colours, so that a change never waits for one.
func dress(sheet: Dictionary, colours := {}, feel := {}) -> bool:
	for part in _parts:
		if not sheet.get(_kind(part), {}).get("parts") is Texture2D: return false
	for part in _parts:
		var kind := _kind(part)
		var told: Dictionary = sheet[kind]
		var mat := part.get_surface_override_material(0) as ShaderMaterial
		if mat == null:
			var was := part.mesh.surface_get_material(0) as StandardMaterial3D
			mat = ShaderMaterial.new()
			mat.shader = Strands if kind == "opacity" else Worn
			mat.set_shader_parameter("picture", was.albedo_texture)
			mat.set_shader_parameter("roughness", was.roughness)
			mat.set_shader_parameter("specular", was.metallic_specular)
			if was.normal_enabled:
				mat.set_shader_parameter("relief", was.normal_texture)
				mat.set_shader_parameter("relief_depth", was.normal_scale)
			part.set_surface_override_material(0, mat)
		mat.set_shader_parameter("parts", told.parts)
		var paint := PackedVector4Array()
		var middle := PackedVector4Array()
		var depth := PackedVector2Array()
		for i in 4:
			var id: String = told.of[i] if i < told.of.size() else ""
			var way: Dictionary = feel.get(id, {})
			var mean: Array = told.mean[i] if i < told.mean.size() else [1, 1, 1]
			var to: Color = colours[id].srgb_to_linear() if colours.get(id) is Color else Color(0, 0, 0, 0)
			paint.append(Vector4(to.r, to.g, to.b, to.a))
			middle.append(Vector4(mean[0], mean[1], mean[2], way.get("hues", 0.0)))
			# Cloth that was scanned with black folds takes a light colour badly: no deeper than wanted, in stops.
			var folds: float = told.get("folds", [])[i] if i < told.get("folds", []).size() else 0.0
			depth.append(Vector2(minf(1.0, way.folds / folds) if way.has("folds") and folds > 0.0 else 1.0, way.get("bright", 4.0)))
		mat.set_shader_parameter("paint", paint)
		mat.set_shader_parameter("middle", middle)
		mat.set_shader_parameter("depth", depth)
	return true


## Light from one side for a figure that is dressed, where a lamp would cost new shaders: how much, and where it comes from in the world. Black ends it.
func glow(light: Vector3, from := Vector3.BACK) -> void:
	for part in _parts:
		var mat := part.get_surface_override_material(0) as ShaderMaterial
		if mat == null: continue
		mat.set_shader_parameter("glow", light)
		mat.set_shader_parameter("glow_from", from.normalized())


func _kind(part: MeshInstance3D) -> String:
	return part.mesh.surface_get_material(0).resource_name.get_slice("_", 1)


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
	if _how != how and not _transfer.is_empty(): _close()
	_time += dt
	_show(now.get("seen", "all"))
	_shade.visible = how == "foot"
	match how:
		"astride":
			var pillion: bool = now.get("pillion", false)
			var seat: Dictionary = car.sheet.get("pillion" if pillion else "rider", {}) if car else now.get("rider", {})
			if seat:
				var bars := Transform3D.IDENTITY
				if car:
					at *= car.springs.body()
					var fork: Dictionary = car._fork()
					if fork and not pillion: bars = car.about(_point(fork.pivot), _point(fork.axis), car.bar_angle(fork))
				_astride(at, seat, bars)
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
			# Turned to be looked at, as on a plate: no steps, and the soles stay where they are to each other.
			if now.has("spin"): _actor.global_transform = at * Transform3D(Basis(Vector3.UP, now.spin)) * at.affine_inverse() * _actor.global_transform
		"in", "out":
			if _how != how:
				_crossed = 0.0
				_begin(now)
			if _crossed < CROSSING:
				_transfer = now.duplicate()
				_crossed = minf(CROSSING, _crossed + dt)
				_board(now, _crossed / CROSSING)
	_how = how
	_last = at
	# Eyelids from the Rocketbox expression rig, in bind space.
	var t := fmod(_time, 7.1)
	var lid := lerpf(1.0, 0.2, smoothstep(0.018, 0.113, minf(absf(t - 1.03), absf(t - 4.83))))
	for pair in _lids:
		rig.set_bone_pose_position(pair[0], pair[1] + Vector3(-0.014, 0.002, 0) * lid)

	if not _transfer.is_empty() and _crossed >= CROSSING:
		_close()
		finished.emit(how)


static func _point(p: Array, side := 1.0) -> Vector3:
	return Vector3(side * p[0], p[1], p[2])


# Sheet coordinates face -Z. Fit in skeleton space so a bank, a sloping
# road and the player's scale move all four contacts and the seat together.
func _astride(at: Transform3D, seat: Dictionary, bars: Transform3D) -> void:
	rig.reset_bone_poses()
	_actor.global_transform = at * Transform3D(HALF_TURN.scaled(Vector3.ONE * _sheet.scale), Vector3.ZERO)
	var pelvis := rig.find_bone("Bip01_Pelvis")
	_actor.global_position += at * _point(seat.hip) - rig.to_global(rig.get_bone_global_pose(pelvis).origin)
	var local := rig.global_transform.affine_inverse() * at
	var spine := rig.find_bone("Bip01_Spine")
	var pitch := Basis(local.basis.x.normalized(), -deg_to_rad(seat.get("lean", 0.0)))
	var neck := rig.find_bone("Bip01_Neck")
	var upright := rig.get_bone_global_pose(neck).basis
	_rotate(spine, pitch * rig.get_bone_global_pose(spine).basis)
	_rotate(neck, upright)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var prefix := "Bip01_L_" if i == 0 else "Bip01_R_"
		var leg := _legs[i]
		var knee := Vector3(side * seat.get("knees", 0.18), 0.8, -1)
		_reach(leg.hip, leg.shin, leg.foot, local * _point(seat.feet, side), local.basis * knee)
		var upper := rig.find_bone(prefix + "UpperArm")
		var arm := rig.find_bone(prefix + "Forearm")
		var hand := rig.find_bone(prefix + "Hand")
		var elbow := local.basis * Vector3(side * 0.55, -1, 0.25)
		if not seat.has("grips"):
			_reach(upper, arm, hand, local * _point(seat.hands, side), elbow)
			continue
		# As in tools/people/crowd.py hold(): the bar runs toward the
		# thumb, just under the knuckles. Use this hand's measured span.
		var a := rig.get_bone_rest(rig.find_bone(prefix + "Finger1")).origin
		var b := rig.get_bone_rest(rig.find_bone(prefix + "Finger4")).origin
		var span := (a + b) * 0.5
		var grip := local * bars
		var along := -(grip.basis * _point(seat.get("bar", [1, 0, 0]), side)).normalized()
		var out := (grip.basis * Vector3(0, 0.98, 0.20)).slide(along).normalized()
		var over := along.cross(out) * side
		var wrist: Vector3 = grip * _point(seat.grips, side) + out * ((seat.get("tube", 0.017) + 0.017) * grip.basis.y.length()) - over * span.length() * 0.82
		_reach(upper, arm, hand, wrist, elbow)
		var axes := Basis(span, a - b, span.cross(a - b)).orthonormalized()
		var target := Basis(over, along, over.cross(along)) * axes.transposed()
		# Share the twist about the forearm with the wrist without moving
		# the grip. Project the swing-twist quaternion onto the elbow axis.
		var elbow_pose := rig.get_bone_global_pose(arm)
		var wrist_pose := rig.get_bone_global_pose(hand)
		var axis := (wrist_pose.origin - elbow_pose.origin).normalized()
		var delta := (target * wrist_pose.basis.inverse()).get_rotation_quaternion()
		var angle := 2.0 * atan2(Vector3(delta.x, delta.y, delta.z).dot(axis), delta.w)
		_rotate(arm, Basis(axis, wrapf(angle, -PI, PI) * 0.5) * elbow_pose.basis)
		_rotate(hand, target)
		var fold := over.cross(-out).normalized()
		for finger in range(1, 5):
			for joint in 3:
				var bone := rig.find_bone(prefix + "Finger%d%s" % [finger, ["", "1", "2"][joint]])
				_rotate(bone, Basis(fold, deg_to_rad([48, 62, 42][joint])) * rig.get_bone_global_pose(bone).basis)


## Complete the current crossing immediately, even if the caller stops stepping.
func cut() -> void:
	if _transfer.is_empty(): return
	_crossed = CROSSING
	_board(_transfer, 1.0)
	_close()
	finished.emit(_how)


## Where they stand before they get into a car that stands `at`, or after they got out. The clip starts and ends there: walk them to it.
func beside(at: Transform3D, entering := true) -> Vector3:
	var row: Array = _sheet.boarding.enter[0] if entering else _sheet.boarding.exit[-1]
	return at * Vector3(row[0], 0, row[1])


func _begin(now: Dictionary) -> void:
	var car = now.get("car")
	if car:
		for name in car.sheet.parts:
			var part: Dictionary = car.sheet.parts[name]
			if part.role == "door" and signf(part.pivot[0]) == signf(car.sheet.cabin.eye[0]):
				_door = name
				break
	var entering: bool = now.how == "in"
	var row: Array = _sheet.boarding.enter[0] if entering else _sheet.boarding.exit[-1]
	var endpoint: Transform3D = now.at * Transform3D(Basis(Vector3.UP, row[2]), Vector3(row[0], 0, row[1]))
	_outside = _last if entering and _how == "foot" else now.get("landing", endpoint)
	# The path to a distant door, and finding a safe place to stand, are
	# the caller's job. Never drag the body across the cabin to a fallback.
	if _outside.origin.distance_to(endpoint.origin) > 1.0: _outside = endpoint


func _swing(car, amount: float) -> void:
	if _door.is_empty() or not is_instance_valid(car): return
	car.doors[_door] = amount
	# The ride already advanced this frame. Show the new hinge without
	# advancing its springs, tyres or wipers a second time.
	car.move(0.0, car.speed, car.wheel_angle)


func _close() -> void:
	_swing(_transfer.get("car"), 0.0)
	_door = ""
	_transfer.clear()


func _board(now: Dictionary, t: float) -> void:
	var entering: bool = now.how == "in"
	var car = now.get("car")
	var rows: Array = _sheet.boarding.enter if entering else _sheet.boarding.exit
	# Spend more of the short crossing on clearing the sill and reaching
	# the handle. These knots follow the peaks measured by anka_player.
	var clock: Array = _sheet.clock.enter if entering else _sheet.clock.exit
	for k in range(1, clock.size()):
		if t <= clock[k][0]:
			var start: Array = clock[k - 1]
			var end: Array = clock[k]
			t = remap(t, start[0], end[0], start[1], end[1])
			break
	var sample := t * (rows.size() - 1)
	var i := mini(floori(sample), rows.size() - 2)
	var a: Array = rows[i]
	var b: Array = rows[i + 1]
	var f := sample - i
	var pos := Vector3(lerpf(a[0], b[0], f), 0, lerpf(a[1], b[1], f))
	var yaw := lerpf(a[2], b[2], f)
	var stand := lerpf(a[3], b[3], f)
	_swing(car, lerpf(a[4], b[4], f))
	var at: Transform3D = now.at
	if car: at *= Transform3D.IDENTITY.interpolate_with(car.springs.body(), 1.0 - stand)
	var frame := at * Transform3D(Basis(Vector3.UP, yaw), pos)
	var floor_at: Callable = now.get("floor", Callable())
	if floor_at.is_valid() and stand > 0:
		var ground: float = floor_at.call(frame.origin)
		if is_finite(ground): frame.origin.y += stand * clampf(ground - frame.origin.y, -0.22, 0.22)
	var outside := 1.0 - smoothstep(0.0, 0.2, t if entering else 1.0 - t)
	frame = frame.interpolate_with(_outside, outside)
	_actor.global_transform = frame * Transform3D(HALF_TURN.scaled(Vector3.ONE * lerpf(1, _sheet.scale, stand)), Vector3.ZERO)
	# The recorded wheel was straight. Lead into the current grip over the
	# last part of entry and release it in reverse on leaving the seat.
	var wheel: float = now.get("wheel", 0.0)
	var hold := smoothstep(0.88, 1.0, t if entering else 1.0 - t)
	var grip: Array[Quaternion] = []
	if absf(wheel) > 0.001 and hold > 0:
		_sample("Drive", 0.5 + clampf(wheel, -0.75, 0.75) / 1.5)
		for bone in _upper: grip.append(rig.get_bone_pose_rotation(bone))
	_sample("BoardIn" if entering else "BoardOut", t)
	for k in grip.size():
		var bone := _upper[k]
		rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(grip[k], hold))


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
		_lowering = 0.0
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
		_anim.seek(fposmod((_phase + _sheet.phase[action]) * length - dt, length))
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
					support = swing > 0.9 and leg.anchor.is_finite()
					up = 0.055 * sin(PI * swing)
			elif int(_pivot) % 2 == i:
				up = 0.067 * pow(sin(PI * _pivot), 2)
		# A cross-fade can be in flight even after the new clip has landed.
		if action != "Idle" and not leg.anchor.is_finite() and toe.y > at.origin.y + 0.04:
			support = false
		if support and up < 0.012 and lift <= 0.0:
			if not leg.anchor.is_finite(): leg.anchor = toe + leg.offset * Vector3(1,0,1)
			leg.offset = (leg.anchor - toe) * Vector3(1, 0, 1)
		else:
			leg.anchor = Vector3.INF
			leg.offset.y = 0
			leg.offset = leg.offset.move_toward(Vector3.ZERO, dt * 2.4)
		if floor_at.is_valid() and lift <= 0.0:
			var height: float = floor_at.call(toe + leg.offset)
			if is_finite(height): up += clampf(height - at.origin.y, -0.22, 0.22)
		leg.offset.y = maxf(up + 0.078 * bend, up + at.origin.y + 0.004 - toe.y)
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
	# After toe-off, release the reach correction over several frames.
	drop = clampf(drop, maxf(0, _lowering - dt * 1.1), 0.13)
	_lowering = drop
	_actor.global_position.y -= drop
	for leg in _legs:
		var delta := leg.offset + Vector3.UP * drop
		if delta.length_squared() > 0.0000001:
			_plant(leg, delta, -at.basis.z)


# Two-link solve in skeleton space. Keep the captured ankle orientation so
# the heel can rise around the planted toe.
func _plant(leg: Leg, delta: Vector3, ahead: Vector3) -> void:
	var inverse := rig.global_basis.inverse()
	_reach(leg.hip, leg.shin, leg.foot, rig.get_bone_global_pose(leg.foot).origin + inverse * delta, inverse * ahead, true)


func _reach(first: int, middle: int, end: int, goal: Vector3, forward: Vector3, captured := false) -> void:
	var thigh := rig.get_bone_global_pose(first)
	var shin := rig.get_bone_global_pose(middle)
	var shoe := rig.get_bone_global_pose(end)
	var a := thigh.origin
	var b := shin.origin
	var c := shoe.origin
	var axis := (goal - a).normalized()
	var upper := a.distance_to(b)
	var lower := b.distance_to(c)
	var dist := clampf(a.distance_to(goal), absf(upper - lower) + 0.0001, upper + lower - 0.0001)
	var along := (upper * upper + dist * dist - lower * lower) / (2.0 * dist)
	var pole := (b - a).slide((c - a).normalized())
	if not captured or pole.dot(forward) < 0.008: pole = forward
	var knee := a + axis * along + pole.slide(axis).normalized() * sqrt(maxf(0, upper * upper - along * along))
	thigh.basis = Basis(Quaternion((b - a).normalized(), (knee - a).normalized())) * thigh.basis
	_rotate(first, thigh.basis)
	shin = rig.get_bone_global_pose(middle)
	var moved := rig.get_bone_global_pose(end).origin
	shin.basis = Basis(Quaternion((moved - shin.origin).normalized(), (goal - shin.origin).normalized())) * shin.basis
	_rotate(middle, shin.basis)
	_rotate(end, shoe.basis)


func _rotate(bone: int, target: Basis) -> void:
	# Scale has no animation track to restore it. Repeatedly decomposing
	# a whole global pose magnifies rounding error until the shoe deforms.
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis
	rig.set_bone_pose_rotation(bone, (parent.inverse() * target).get_rotation_quaternion())

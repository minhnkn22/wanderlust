extends "boarding.gd"
## Somebody on two wheels (rider or pillion): uses `people/controller.gd` (or a bare
## `people/actor.gd`) with `people/seat.gd` contacts and the shared `people/boarding.gd`
## mount/dismount/ejection state machine.
##
## Works with:
## - a whole `vehicles/car.gd` (`springs`, steered `fork`, `sheet`),
## - a `streets/ride.gd` (also hooks `fell(at, kick)` automatically),
## - or a light street copy (a `Node3D` + `sheet`, or `set_frame(at, speed)` with no `car`).
##
##   var astride := Astride.new(bike, person)
##   astride.set_helmet(Color("e0b93c"))
##   astride.mount(-1.0)
##   astride.step(dt)
##   astride.dismount()

const Seat := preload("seat.gd")
const Feet := preload("feet.gd")

## Half-breadth, height and half-length of the default procedural half-shell helmet (metres).
const HELMET_SHELL := Vector3(0.120, 0.138, 0.143)
const UP := 0.90
const DOWN := 0.78
const RUNS := 1.2
const STANDS := 0.6

## Whole `vehicles/car.gd`, `streets/ride.gd`, or light street `Node3D`. May be null when using `set_frame()`.
var vehicle: Node3D
## Sheet dictionary (auto-read from `vehicle.sheet` or `vehicle.car.sheet` when empty).
var sheet := {}
## True for a rear passenger (`sheet.pillion`), false for the rider (`sheet.rider`).
var pillion := false
## Optional func(world: Vector3) -> float returning real ground Y. Falls back to `person.floor_at` or `ride.town.footing`.
var floor_at := Callable()
## Use Godot 3D physics capsule probe when checking dismount spots (when inside scene tree).
var use_physics := true
var wall_mask := 1

## Data-driven foot-down settings. NAN / Vector2.INF falls back to sheet.rider / defaults.
var foot_side := NAN
var foot_out := Vector2.INF
var foot_speed := NAN
var foot_rate := NAN
var foot_lift := NAN
## Optional override for light street copies or hosts that supply transform + speed directly.
var frame_at := Transform3D.IDENTITY
var frame_speed := 0.0
var has_frame := false

var _foot := 0.0
var _ride: Node3D
var _car: Node3D
var _helmet_attach: BoneAttachment3D
var _helmet_node: Node3D
var _helmet_owned := false
var _helmet_shell := HELMET_SHELL
var _helmet_spec: Variant = null
var _hair_mats: Array[ShaderMaterial] = []
var _hair_rig: Skeleton3D
var _hair_child_count := -1
var _probe: PhysicsShapeQueryParameters3D
## Wrapped bare Actor support (restored cleanly when released).
var _wrapped_actor: Node3D
var _wrapped_parent: Node
var _wrapped_xform := Transform3D.IDENTITY
var _wrapped_contacts := true
var _wrapped_controller: Controller
var _saved_hair_frame: Node3D
var _saved_hair_air := 1.0
var _has_hair_saved := false

static var _shader_caps := {}


func _init(of_vehicle: Node3D = null, of_person: Node3D = null, is_pillion := false, of_sheet := {}) -> void:
	up_time = UP
	down_time = DOWN
	run_speed = RUNS
	stand_speed = STANDS
	pillion = is_pillion
	if not of_sheet.is_empty(): sheet = of_sheet
	bind_vehicle(of_vehicle)
	if of_person != null: bind_person(of_person)


## Binds a whole `car.gd`, a `streets/ride.gd`, or a light street `Node3D`.
func bind_vehicle(of_vehicle: Node3D) -> void:
	if is_instance_valid(_ride) and _ride.has_signal("fell") and _ride.fell.is_connected(_on_ride_fell):
		_ride.fell.disconnect(_on_ride_fell)
	vehicle = of_vehicle
	_ride = null
	_car = null
	if not is_instance_valid(vehicle): return
	if vehicle.get("car") is Node3D and vehicle.has_signal("fell"):
		_ride = vehicle
		_car = _ride.get("car")
		if not _ride.fell.is_connected(_on_ride_fell):
			_ride.fell.connect(_on_ride_fell)
	elif vehicle.has_method("_fork") and vehicle.get("springs") != null:
		_car = vehicle
	if sheet.is_empty():
		var s := _live_sheet()
		if not s.is_empty(): sheet = s


## Binds either a `people/controller.gd` (initialized or from `People.spawn()`) or a bare `people/actor.gd`.
func bind_person(who: Node3D) -> void:
	if who == null: return
	if who is Controller:
		person = who
		_wake_person()
		return
	# Bare Actor (or Node3D with Skeleton3D + AnimationPlayer): wrap cleanly in a Controller while astride.
	if who.get_parent() is Controller:
		person = who.get_parent()
		_wake_person()
		return
	_wrapped_actor = who
	_wrapped_parent = who.get_parent()
	_wrapped_xform = who.global_transform if who.is_inside_tree() else who.transform
	var contacts := who.get_node_or_null("Skeleton3D/Contacts")
	if contacts:
		_wrapped_contacts = bool(contacts.active)
		contacts.active = false
	if who.get("player") is AnimationPlayer:
		who.player.stop()
	who.set_process(false)
	var ctrl := Controller.new()
	if is_instance_valid(_wrapped_parent):
		_wrapped_parent.add_child(ctrl)
		ctrl.global_transform = Transform3D(Basis(Vector3.UP, _wrapped_xform.basis.get_euler().y + PI), _wrapped_xform.origin)
		_wrapped_parent.remove_child(who)
	var clips: AnimationLibrary = who.player.get_animation_library("") if who.get("player") is AnimationPlayer and who.player.has_animation_library("") else AnimationLibrary.new()
	var g: Callable = floor_at if floor_at.is_valid() else (who.floor_at as Callable if who.get("floor_at") is Callable else Callable())
	ctrl.setup(who, clips, g)
	_wrapped_controller = ctrl
	person = ctrl


## Sets an explicit world frame and speed for light street copies that have no `car` node.
func set_frame(at: Transform3D, speed_mps := 0.0, of_sheet := {}) -> void:
	frame_at = at
	frame_speed = speed_mps
	has_frame = true
	if not of_sheet.is_empty(): sheet = of_sheet


## Immediately puts the person astride (for a ride that began before anybody looked).
## `stands`: start with the road foot planted on the ground.
func sit_now(stands := true) -> bool:
	if not _has_vehicle() or not is_instance_valid(person): return false
	_bind_person()
	_foot = float(stands) if not pillion else 0.0
	progress = 1.0
	state = RIDING
	_stand_at = _stand_spot(side)
	_stand_yaw = _stand_yaw_for(side)
	_on_mounted()
	_place_at_vehicle()
	return true


## Releases the person and any wrapped bare Actor cleanly, removing a procedural helmet.
func give_back() -> void:
	if active(): dismount_now()
	set_helmet(null)
	if is_instance_valid(_ride) and _ride.has_signal("fell") and _ride.fell.is_connected(_on_ride_fell):
		_ride.fell.disconnect(_on_ride_fell)
	if is_instance_valid(_wrapped_controller) and is_instance_valid(_wrapped_actor):
		var land_pos := _wrapped_controller.global_position
		var land_yaw := _wrapped_controller.global_rotation.y
		_wrapped_controller.remove_child(_wrapped_actor)
		if is_instance_valid(_wrapped_parent):
			_wrapped_parent.add_child(_wrapped_actor)
			_wrapped_actor.global_transform = Transform3D(Basis(Vector3.UP, land_yaw + PI), land_pos)
		var contacts := _wrapped_actor.get_node_or_null("Skeleton3D/Contacts")
		if contacts: contacts.active = _wrapped_contacts
		_wrapped_actor.set_process(true)
		_wrapped_controller.queue_free()
		_wrapped_controller = null
		_wrapped_actor = null
		_wrapped_parent = null
		person = null


## Current road-foot share (0 on board/peg, 1 planted on the road).
func foot_down_share() -> float:
	return _foot


## Attaches or removes a helmet on the rider's Head bone, and enables hair pressing
## on any hair shader that declares `covered` and `shell`.
## `what`: null (remove), Color or Dictionary (procedural half-shell), or Node3D (game-supplied).
func set_helmet(what: Variant, shell_size := HELMET_SHELL, local_offset := Transform3D.IDENTITY) -> void:
	if what == _helmet_spec and (what == null or is_instance_valid(_helmet_node)): return
	_clear_helmet()
	_helmet_spec = what
	if what == null or not is_instance_valid(person):
		_tell_hair("covered", 0.0)
		return
	var rig := _skeleton()
	if rig == null: return
	var head_idx := rig.find_bone("Head")
	if head_idx < 0: return
	var on := BoneAttachment3D.new()
	on.name = "HelmetAttachment"
	on.bone_name = "Head"
	rig.add_child(on)
	_helmet_attach = on
	_helmet_shell = shell_size
	var rest := rig.get_bone_global_rest(head_idx)
	var head_scale := clampf(rest.origin.y / 1.51, 0.55, 1.45)
	if what is Node3D:
		_helmet_node = what
		_helmet_owned = false
		if _helmet_node.get_parent(): _helmet_node.get_parent().remove_child(_helmet_node)
		on.add_child(_helmet_node)
		_helmet_node.transform = local_offset if local_offset != Transform3D.IDENTITY else Transform3D.IDENTITY
	else:
		var color: Color = what if what is Color else Color(what.get("color", "e0b93c")) if what is Dictionary else Color("e0b93c")
		if what is Dictionary and what.has("shell"):
			var sh: Variant = what.shell
			_helmet_shell = sh if sh is Vector3 else Vector3(float(sh[0]), float(sh[1]), float(sh[2]))
		_helmet_node = _build_helmet(color, _helmet_shell)
		_helmet_owned = true
		on.add_child(_helmet_node)
		if local_offset != Transform3D.IDENTITY:
			_helmet_node.transform = local_offset
		else:
			var fit_scale := Vector3(1.05, 1.09, 1.09) * head_scale
			_helmet_node.transform = rest.affine_inverse() * Transform3D(
				(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.14)).scaled(fit_scale),
				rest.origin + Vector3(0.0, 0.118 * head_scale, 0.004 * head_scale))
	_tell_hair("covered", 1.0)
	_update_hair_shell()


func helmet_node() -> Node3D:
	return _helmet_node if is_instance_valid(_helmet_node) else null


func _clear_helmet() -> void:
	if is_instance_valid(_helmet_node) and not _helmet_owned and _helmet_node.get_parent() == _helmet_attach:
		_helmet_attach.remove_child(_helmet_node)
	if is_instance_valid(_helmet_attach):
		_helmet_attach.queue_free()
	_helmet_attach = null
	_helmet_node = null
	_helmet_owned = false
	_helmet_spec = null


func _on_ride_fell(at: Vector3, kick: Vector3) -> void:
	eject(at, kick)


# ----------------------------------------------------------- Boarding hooks

func _live_sheet() -> Dictionary:
	if is_instance_valid(_car) and _car.get("sheet") is Dictionary and not _car.sheet.is_empty():
		return _car.sheet
	if is_instance_valid(_ride) and is_instance_valid(_ride.get("car")) and _ride.car.get("sheet") is Dictionary and not _ride.car.sheet.is_empty():
		_car = _ride.car
		return _car.sheet
	if is_instance_valid(vehicle) and vehicle.get("sheet") is Dictionary and not vehicle.sheet.is_empty():
		return vehicle.sheet
	return sheet


func _seat_sheet() -> Dictionary:
	var s := _live_sheet()
	var key := "pillion" if pillion else "rider"
	if s.has(key) and s[key] is Dictionary: return s[key]
	# Allow passing the rider/pillion sub-dictionary directly.
	if s.has("hip") and s.has("feet"): return s
	return {}


func _has_vehicle() -> bool:
	if _seat_sheet().is_empty(): return false
	if is_instance_valid(_ride):
		return not String(_ride.get("folder")).is_empty() and is_instance_valid(_ride.get("car"))
	if is_instance_valid(vehicle): return true
	return has_frame


func _road_transform() -> Transform3D:
	if is_instance_valid(_car):
		return _car.global_transform if _car.is_inside_tree() else _car.transform
	if is_instance_valid(vehicle):
		return vehicle.global_transform if vehicle.is_inside_tree() else vehicle.transform
	return frame_at


func _body_transform() -> Transform3D:
	var road := _road_transform()
	if is_instance_valid(_car) and _car.get("springs") != null:
		return road * _car.springs.body()
	return road


func _bars_transform() -> Transform3D:
	if pillion or not is_instance_valid(_car) or not _car.has_method("_fork"):
		return Transform3D.IDENTITY
	var fork: Dictionary = _car._fork()
	if fork.is_empty(): return Transform3D.IDENTITY
	var p: Array = fork.pivot
	var a: Array = fork.axis
	return _car.about(Vector3(p[0], p[1], p[2]), Vector3(a[0], a[1], a[2]), _car.bar_angle(fork))


func _vehicle_speed() -> float:
	if is_instance_valid(_ride) and _ride.get("driver") != null and _ride.driver.get("drive") != null:
		return absf(float(_ride.driver.speed()))
	if is_instance_valid(_car):
		return absf(float(_car.get("speed")))
	if is_instance_valid(vehicle) and "speed" in vehicle:
		return absf(float(vehicle.get("speed")))
	return absf(frame_speed)


func _vehicle_pose() -> Transform3D:
	var road := _road_transform()
	var y := _ground_y(road.origin, road.origin.y)
	var yaw := road.basis.orthonormalized().get_euler().y
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(road.origin.x, y, road.origin.z))


func _on_mount_start() -> void:
	_foot = 1.0 if not pillion else 0.0
	_save_hair_state()


func _on_mounted() -> void:
	_save_hair_state()
	if is_instance_valid(_ride) and not pillion and not bool(_ride.get("seated")):
		_ride.enter()


func _on_swing_off() -> void:
	if not pillion: _foot = 1.0


func _on_dismounted() -> void:
	_foot = 0.0
	_restore_hair_state()
	if is_instance_valid(_ride) and not pillion and bool(_ride.get("seated")):
		_ride.leave()


func _person_floor() -> Callable:
	return floor_at if floor_at.is_valid() else super._person_floor()


func _before_person_step(dt: float) -> void:
	if state == IDLE: return
	var ss := _seat_sheet()
	var stand_cfg: Dictionary = ss.get("stand", {})
	var thresh := foot_speed if is_finite(foot_speed) else float(ss.get("foot_speed", stand_cfg.get("speed", 0.7)))
	var rate := foot_rate if is_finite(foot_rate) else float(ss.get("foot_rate", stand_cfg.get("rate", 2.6)))
	var want := 1.0 if (not pillion and (_vehicle_speed() < thresh or state != RIDING)) else 0.0
	_foot = move_toward(_foot, want, dt * rate)


func _after_person_step(_dt: float) -> void:
	if state != IDLE:
		_update_hair_shell()
		_update_hair_wind()


func _stand_yaw_for(side_sign: float) -> float:
	var yaw := _road_transform().basis.orthonormalized().get_euler().y
	return yaw + 0.75 * side_sign


func _stand_out_dist() -> float:
	var s := _live_sheet()
	var w := float(s.size[1]) if s.has("size") and s.size is Array and s.size.size() >= 2 else 0.68
	return maxf(0.50, w * 0.5 + 0.22)


func _stand_spot(side_sign: float) -> Vector3:
	var road := _road_transform()
	var yaw := road.basis.orthonormalized().get_euler().y
	var ss := _seat_sheet()
	var z := float(ss.hip[2]) + 0.04 if ss.has("hip") else 0.15
	var p := road.origin + Basis(Vector3.UP, yaw) * Vector3(_stand_out_dist() * side_sign, 0.0, z)
	var y := _ground_y(p, road.origin.y)
	return Vector3(p.x, y, p.z)


func _spot_ok(at: Vector3) -> bool:
	var road := _road_transform()
	if absf(at.y - road.origin.y) > 0.9: return false
	var y := _ground_y(at, NAN)
	if is_finite(y) and absf(y - road.origin.y) > 0.9: return false
	if is_instance_valid(_ride) and _ride.get("town") != null and _ride.town.get("footing") != null:
		if not bool(_ride.town.footing.room(at)): return false
	if not _physics_clear(at): return false
	return super._spot_ok(at)


func _physics_clear(at: Vector3) -> bool:
	var node := _car if is_instance_valid(_car) else (vehicle if is_instance_valid(vehicle) else person)
	if not use_physics or not is_instance_valid(node) or not node.is_inside_tree(): return true
	var space := node.get_world_3d().direct_space_state
	if space == null: return true
	if _probe == null:
		var cap := CapsuleShape3D.new()
		cap.radius = 0.24
		cap.height = 1.3
		_probe = PhysicsShapeQueryParameters3D.new()
		_probe.shape = cap
	_probe.collision_mask = wall_mask
	_probe.transform = Transform3D(Basis.IDENTITY, at + Vector3(0.0, 1.05, 0.0))
	return space.intersect_shape(_probe, 1).is_empty()


func _pick_dismount_spot(want_side: float) -> Array:
	for s: float in [want_side, -want_side]:
		var at := _stand_spot(s)
		if _spot_ok(at): return [at, s]
	var road := _road_transform()
	var yaw := road.basis.orthonormalized().get_euler().y
	var fwd := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var s := _live_sheet()
	var half := (float(s.size[0]) * 0.5 if s.has("size") and s.size is Array and s.size.size() >= 1 else 0.95) + 0.55
	for sign_fb: float in [-1.0, 1.0]:
		var cand := road.origin + fwd * sign_fb * half
		var y := _ground_y(cand, road.origin.y)
		cand.y = y
		if _spot_ok(cand): return [cand, want_side]
	var fallback := road.origin
	fallback.y = _ground_y(fallback, road.origin.y)
	return [fallback, want_side]


func _ground_y(at: Vector3, fallback: float) -> float:
	if floor_at.is_valid():
		var y: float = floor_at.call(at)
		if is_finite(y): return y
	if is_instance_valid(_ride) and _ride.get("town") != null and _ride.town.get("footing") != null:
		var fy: float = _ride.town.footing.floor_height_at(at)
		if is_finite(fy): return fy
	return super._ground_y(at, fallback)


func _ground_callable() -> Callable:
	if floor_at.is_valid(): return floor_at
	if is_instance_valid(_ride) and _ride.get("town") != null and _ride.town.get("footing") != null:
		return _ride.town.footing.floor_height_at
	if is_instance_valid(person) and person.get("floor_at") is Callable and (person.floor_at as Callable).is_valid():
		return person.floor_at
	return Callable()


func _sole_height(side_sign: float) -> float:
	if is_instance_valid(person) and person.get("feet") != null and person.feet.legs.size() == 2:
		var leg: Feet.Leg = person.feet.legs[0 if side_sign < 0.0 else 1]
		var low := 0.0
		for p: Vector3 in leg.sole_foot: low = minf(low, p.y)
		for p: Vector3 in leg.sole_toes: low = minf(low, leg.joint.y + p.y)
		for p: Vector3 in leg.points: low = minf(low, p.y)
		if low < -0.005: return -low + Feet.AIR
		var rig := _skeleton()
		if rig: return rig.get_bone_global_rest(leg.foot).origin.y + Feet.AIR
	return Seat.DEFAULT_SOLE


func _hip_height() -> float:
	var rig := _skeleton()
	if rig:
		var idx := rig.find_bone("Hips")
		if idx >= 0: return rig.get_bone_global_rest(idx).origin.y
	return 0.87


## Callable bound to `person.seat`. Returns the world-space contact dictionary for this frame.
func pose() -> Dictionary:
	if state == IDLE or not _has_vehicle(): return {}
	var ss := _seat_sheet()
	var at := _body_transform()
	var road := _road_transform()
	var bars := _bars_transform()
	var stand_cfg: Dictionary = ss.get("stand", {})
	var f_side := foot_side if is_finite(foot_side) else float(ss.get("foot_side", stand_cfg.get("side", -1.0)))
	var opts := {
		"pillion": pillion,
		"foot_down": _foot,
		"foot_side": f_side,
		"road": road,
	}
	if _foot > 0.0 or progress < 1.0:
		opts["floor_at"] = _ground_callable()
		opts["sole_height"] = _sole_height(f_side)
		if is_instance_valid(person) and person.get("feet") != null and person.feet.legs.size() == 2:
			var leg: Feet.Leg = person.feet.legs[0 if f_side < 0.0 else 1]
			opts["leg"] = leg
			var rig := _skeleton()
			if rig != null and leg.hip >= 0 and person.feet.hips >= 0:
				opts["hip_offset"] = rig.get_bone_global_rest(leg.hip).origin - rig.get_bone_global_rest(person.feet.hips).origin
	if progress < 1.0:
		opts["stand_out"] = _stand_out_dist()
		opts["hip_height"] = _hip_height()
	if foot_out.is_finite(): opts["foot_out"] = foot_out
	if is_finite(foot_lift): opts["foot_lift"] = foot_lift
	if progress >= 1.0:
		return Seat.pose(ss, at, bars, opts)
	return Seat.climb(ss, at, road, side, progress, bars, opts)


# ----------------------------------------------------------- Helmet & hair

func _skeleton() -> Skeleton3D:
	if not is_instance_valid(person): return null
	if person.get("skeleton") is Skeleton3D: return person.skeleton
	if person.get("rig") is Skeleton3D: return person.rig
	return null


func _hair_materials() -> Array[ShaderMaterial]:
	if not is_instance_valid(person): return []
	var rig := _skeleton()
	var cnt := rig.get_child_count() if rig else 0
	if rig == _hair_rig and cnt == _hair_child_count:
		return _hair_mats
	var out: Array[ShaderMaterial] = []
	var fig: Node3D = person.get("figure") if person.get("figure") is Node3D else person
	if is_instance_valid(fig) and "paints" in fig and fig.paints is Array:
		for m in fig.paints:
			if m is ShaderMaterial and not m in out: out.append(m)
	if rig:
		for node: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
			for s in (node.mesh.get_surface_count() if node.mesh else 1):
				var mat: Material = node.get_active_material(s)
				while mat != null:
					if mat is ShaderMaterial and not mat in out: out.append(mat)
					mat = mat.next_pass
	_hair_rig = rig
	_hair_child_count = cnt
	_hair_mats = out
	return out


static func _shader_has(mat: ShaderMaterial, param: String) -> bool:
	if mat.shader == null: return false
	var rid := mat.shader.get_rid()
	if not _shader_caps.has(rid):
		var names := {}
		for info: Dictionary in RenderingServer.get_shader_parameter_list(rid):
			names[String(info.get("name", ""))] = true
		_shader_caps[rid] = names
	return (_shader_caps[rid] as Dictionary).has(param)


func _tell_hair(param: String, value: Variant) -> void:
	for mat in _hair_materials():
		if _shader_has(mat, param):
			mat.set_shader_parameter(param, value)


func _update_hair_shell() -> void:
	if not is_instance_valid(_helmet_node): return
	var rig := _skeleton()
	if rig == null: return
	var head_idx := rig.find_bone("Head")
	if head_idx < 0: return
	var head := rig.get_bone_global_pose(head_idx) * _helmet_node.transform
	_tell_hair("covered", 1.0)
	_tell_hair("shell", (head * Transform3D(Basis.from_scale(_helmet_shell), Vector3.ZERO)).affine_inverse())


func _save_hair_state() -> void:
	if _has_hair_saved or not is_instance_valid(person): return
	var fig: Node3D = person.get("figure") if person.get("figure") is Node3D else person
	if not is_instance_valid(fig): return
	var hair := fig.get_node_or_null("Hair")
	if hair and "frame" in hair:
		_saved_hair_frame = hair.frame
		_has_hair_saved = true
	elif "swing" in fig and fig.swing != null and "air" in fig.swing:
		_saved_hair_air = float(fig.swing.air)
		_has_hair_saved = true


func _update_hair_wind() -> void:
	if not is_instance_valid(person): return
	var fig: Node3D = person.get("figure") if person.get("figure") is Node3D else person
	if not is_instance_valid(fig): return
	var hair := fig.get_node_or_null("Hair")
	if hair and "frame" in hair:
		hair.frame = _car if is_instance_valid(_car) else vehicle
	elif "swing" in fig and fig.swing != null and "air" in fig.swing:
		fig.swing.air = 0.45 if pillion else 1.0


func _restore_hair_state() -> void:
	if not _has_hair_saved or not is_instance_valid(person): return
	var fig: Node3D = person.get("figure") if person.get("figure") is Node3D else person
	if is_instance_valid(fig):
		var hair := fig.get_node_or_null("Hair")
		if hair and "frame" in hair: hair.frame = _saved_hair_frame
		elif "swing" in fig and fig.swing != null and "air" in fig.swing: fig.swing.air = _saved_hair_air
	_has_hair_saved = false


static func _build_helmet(color: Color, shell_size: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Helmet"
	var glossy := StandardMaterial3D.new()
	glossy.albedo_color = color
	glossy.roughness = 0.22
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("17181b")
	dark.roughness = 0.70

	var shell := SphereMesh.new()
	shell.radius = 1.0
	shell.height = 1.0
	shell.is_hemisphere = true
	var dome := MeshInstance3D.new()
	dome.mesh = shell
	dome.material_override = glossy
	dome.scale = shell_size
	root.add_child(dome)

	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 0.94
	rim_mesh.outer_radius = 1.03
	var rim := MeshInstance3D.new()
	rim.mesh = rim_mesh
	rim.material_override = dark
	rim.scale = Vector3(shell_size.x, 0.14, shell_size.z)
	root.add_child(rim)

	var peak_mesh := CylinderMesh.new()
	peak_mesh.bottom_radius = 0.09
	peak_mesh.top_radius = 0.09
	peak_mesh.height = 0.006
	peak_mesh.radial_segments = 20
	var peak := MeshInstance3D.new()
	peak.mesh = peak_mesh
	peak.material_override = dark
	peak.position = Vector3(0.0, 0.014, -0.108)
	peak.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
	peak.scale = Vector3(1.08, 1.0, 1.0)
	root.add_child(peak)

	for x: float in [-1.0, 1.0]:
		var from := Vector3(x * 0.108, 0.0, -0.01)
		for to: Vector3 in [Vector3(x * 0.074, -0.10, -0.035), Vector3(x * 0.045, -0.148, -0.06), Vector3(0.0, -0.160, -0.07)]:
			var strap := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.003, 0.016, from.distance_to(to) + 0.003)
			strap.mesh = b
			strap.material_override = dark
			strap.transform = Transform3D(Basis.looking_at(to - from, Vector3.BACK), (from + to) * 0.5)
			root.add_child(strap)
			from = to
	return root

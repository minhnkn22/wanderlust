extends Node3D
## Unified -Z fight host for Atum World.
## Puts shared `People.Controller` characters (from `People.spawn()`, `Controller.setup()`, or
## `StandIn`) or plain humanoid `Node3D` figures into a fight and cleanly out of it again.
## Reuses fighting/{freeflow,turns,book,motions,knockback,streak,eye,footwork,props,grab,lesson},
## reacting/body.gd (with Vector3.FORWARD), and people/{controller,feet,wrists}.
##
## Outer Fighter roots face -Z (metres, seconds, radians, Y up). The +Z figure sits under H = PI.
## Zero game names, places, language or story rules live here.

signal fighter_entered(who: Fighter)
signal fighter_beaten(who: Fighter, outcome: String)
signal fighter_fled(who: Fighter)
signal player_down
signal blow_landed(blow: Dictionary, form: String, target: Fighter)
signal noise_made(at: Vector3, loud: float)
signal prompt_changed(kind: String, who: Node3D)
signal cue_triggered(id: String, at: Vector3)
signal fight_ended(summary: Dictionary)

const Blow := preload("../blow.gd")
const Book := preload("book.gd")
const Motions := preload("motions.gd")
const Flow := preload("freeflow.gd")
const Turns := preload("turns.gd")
const Eye := preload("eye.gd")
const Streak := preload("streak.gd")
const Footwork := preload("footwork.gd")
const Props := preload("props.gd")
const Grab := preload("grab.gd")
const Lesson := preload("lesson.gd")
const Body := preload("../reacting/body.gd")
const Controller := preload("../people/controller.gd")
const Feet := preload("../people/feet.gd")
const Wrists := preload("../people/wrists.gd")

const FLAT := Vector3(1, 0, 1)
const SCENERY_LAYER := 1
const PEOPLE_LAYER := 2
const EDGE_LAYER := 8
const WALKER_CLIPS_PATH := "res://assets/walkers/rocketbox/clips.res"

## Gameplay tuning (stand-in estimates; all overridable on Host or Fighter specs).
const DEFAULT_WIND := 100.0
const JOG_SPEED := 3.0
const SPRINT_SPEED := 4.6
const STALK_SPEED := 1.9
const FLEE_SPEED := 4.2
const WALL_IMPACT_J := 34.0
const MIN_SEPARATION := 0.56 # metres between fighter capsule centres so nobody stands inside another
const LOW_WALL_Y := 0.4
const WALL_MARGIN := 0.15
const DEFAULT_BASICS := ["kick", "shoulder", "catch_knee", "wrist_palm", "flying"]
const STYLE_GUARDS := {"boxing": "fists", "muay_thai": "fists", "wing_chun": "wc_guard"}
const DEFAULT_REPERTOIRE := {
	"blows": ["jab", "cross", "hook"],
	"red": ["smash"],
	"red_every": 4,
	"harm": 8.0,
	"windup": 0.64,
	"rest": 1.45,
}

## Non-lethal surrender judgement compatible with reacting/body.gd `bears` contract.
class SurrenderBears extends RefCounted:
	signal surrendered

	const STAGGER_J := 35.0
	const FALL_J := 80.0
	const SURRENDER_J := 110.0
	const TRIP_MPS := 2.5
	const SURRENDER_MPS := 12.0

	var reaction := "rock"

	func felt(body: Node, blow: Dictionary, part: String) -> void:
		var is_car: bool = blow.kind == "car"
		var severity: float = blow.push / maxf(body.mass(), 1.0) if is_car else blow.energy
		var down := severity >= (TRIP_MPS if is_car else FALL_J)
		var surrender := severity >= (SURRENDER_MPS if is_car else SURRENDER_J)
		if reaction == "surrender":
			if down: body.fall()
			return
		if down:
			reaction = "surrender" if surrender else "fall"
			var impulse: Vector3 = blow.way * blow.push if blow.kind == "blast" else Vector3.ZERO
			body.fall(impulse, part)
			if surrender: surrendered.emit()
		elif severity >= (0.5 if is_car else STAGGER_J):
			reaction = "stagger"
			body.pain(part, 0.5)
		else:
			reaction = "rock"

	func new_life() -> void:
		reaction = "rock"


## One fighter in the fight. Outer root faces -Z; inner figure sits under H = PI (+Z).
class Fighter extends CharacterBody3D:
	enum {FIGHTS, HELD, DOWN, LEAVES, SITS, FLEE, OUT}

	var host
	var id := ""
	var side := 0
	var wind := DEFAULT_WIND
	var full_wind := DEFAULT_WIND
	var rounds := 1
	var lives := 1
	var toughness := 1.0 # grab resistance multiplier (<1 harder to grab, >1 easier)
	var outcome := "sit" # "sit", "flee", or "stay" when beaten
	var repertoire := {} # {blows, red, red_every, harm, windup, rest, armed, ways}
	var bears: Object
	var person: Controller
	var figure: Node3D
	var skeleton: Skeleton3D
	var player: AnimationPlayer
	var body: Body
	var footwork: Footwork
	var state := FIGHTS
	var beaten := false
	var stance := "fists"
	var guard := "fists"
	var shell := "block"
	var prop: Node3D
	var stays := false
	var drops := false
	var busy_until := -INF
	var attacks := 0
	var next_blow := {}
	var goal := Vector3.INF
	var seat_index := -1
	var flee_target := Vector3.INF
	var _aim := Vector3(-0.2, 1.0, -0.2).normalized()
	var _string := -1
	var _struck := -INF
	var _pace := 0.0
	var _twist := 0.0
	var _since := 0.0
	var _tries := 5.0
	var _within := Vector3.INF
	var _rose := false
	var _again := false
	var _stall_time := 0.0
	var _last_goal_pos := Vector3.INF
	## Restoration record so borrowed People.Controller or plain figures leave the fight cleanly.
	var _restore := {}

	## -Z outer forward heading in world XZ.
	func heading() -> Vector3:
		return (-global_basis.z * FLAT).normalized()

	## Turns -Z root immediately toward `way`; inner +Z figure catches up smoothly.
	func face(way: Vector3) -> void:
		var flat := way * FLAT
		if flat.length_squared() < 1e-6: return
		var to := atan2(-flat.x, -flat.z)
		_twist = wrapf(_twist + rotation.y - to, -PI, PI)
		rotation.y = to

	func look_at_point(at: Vector3) -> void:
		var way := (at - global_position) * FLAT
		if way.length_squared() > 1e-4: face(way)

	func act(clip: String) -> float:
		if state not in [FIGHTS, HELD] or not is_instance_valid(player): return 0.0
		var full := "fight/" + clip
		if not player.has_animation(full): return 0.0
		if host.book.steps.has(clip):
			return _next_step(clip, host.book.steps[clip])
		_play(full, 0.05)
		var long := player.get_animation(full).length
		busy_until = host.now() + long
		return long

	func _next_step(clip: String, begins: Array) -> float:
		var now: float = host.now()
		var full := "fight/" + clip
		_string = mini(_string + 1, begins.size() - 1) if now - _struck < 0.6 and player.current_animation == full else 0
		_struck = now
		var at := float(begins[_string])
		if player.current_animation != full or absf(player.current_animation_position - at) > 0.05:
			_play(full, 0.05)
			player.seek(at, true)
		var last := _string == begins.size() - 1
		var long := player.get_animation(full).length - at if last else float(begins[_string + 1]) - at + 0.13
		busy_until = now + long
		return long

	func pose(clip: String) -> void:
		clip = {"fists": guard, "block": shell}.get(clip, clip)
		stance = clip
		if state == FIGHTS and host.now() >= busy_until and is_instance_valid(player) and player.has_animation("fight/" + clip):
			_play("fight/" + clip, 0.12, true)

	func _play(clip: String, blend: float, keep := false) -> void:
		if not is_instance_valid(player) or not player.has_animation(clip): return
		if keep and player.current_animation == clip: return
		player.speed_scale = 1.0
		var again := player.current_animation == clip
		var b := float(player.get_animation(clip).get_meta("blend_s", blend))
		player.play(clip, b)
		if again: player.seek(0.0, true)

	# --- SurrenderBears / reacting/body.gd duck-typed interface during standing blows
	func mass() -> float: return body.mass() if body else 70.0
	func pain(_part: String, _much: float) -> void: pass
	func fall(_impulse := Vector3.ZERO, _part := "Hips") -> void: drops = true
	func die(_impulse := Vector3.ZERO, _part := "UpperChest") -> void:
		drops = true
		beaten = true

	func drop(impulse: Vector3, lethal := false) -> void:
		if state == DOWN: return
		drops = false
		state = DOWN
		_since = 0.0
		_tries = 5.0
		_within = global_position + Vector3.UP * LOW_WALL_Y
		_rose = false
		_again = false
		host.tally.falls += 1
		_twist = 0.0
		if figure: figure.rotation.y = PI
		if body:
			if is_instance_valid(player): player.stop()
			body.ragdoll.simulator.influence = 1.0
			if lethal: body.die(impulse)
			else: body.fall(impulse)
		else:
			_play("fight/sit_down", 0.08)

	func up() -> void:
		if body and body.state == Body.DEAD:
			state = OUT
			return
		if body and is_instance_valid(body.player):
			body.player.stop()
		if footwork: footwork.reset()
		if beaten:
			if outcome == "flee":
				state = FLEE
				var away: Vector3 = (global_position - host.player.global_position) * FLAT if is_instance_valid(host.player) else -heading()
				if away.length_squared() < 1e-4: away = Vector3.BACK
				flee_target = global_position + away.normalized() * host.flee_distance
			elif outcome == "sit":
				state = LEAVES
			else:
				state = OUT
			_since = 0.0
		else:
			state = FIGHTS
			busy_until = host.now() + 0.3
			pose("fists")

	func _struggle() -> void:
		_tries = _since + 1.0
		if body.rise(): return
		var middle: Vector2 = host.bounds.get_center() if host.bounds.has_area() else Vector2(host.player.global_position.x, host.player.global_position.z)
		var to := Vector3(middle.x, 0.0, middle.y)
		var hips_pos: Vector3 = body.ragdoll.bones.Hips.global_position
		body.fall(((to - hips_pos) * FLAT).normalized() * 90.0 + Vector3.UP * 60.0)

	## Keeps physical ragdoll hips inside fight walls and above floors during hard falls.
	func _stay_within() -> void:
		var limbs: Dictionary = body.ragdoll.bones
		var hips: Vector3 = limbs.Hips.global_position
		if not hips.is_finite(): return
		var floor_y: float = host.floor_height(hips)
		if is_finite(floor_y) and hips.y < floor_y + 0.08:
			var lift := Vector3(0.0, floor_y + 0.08 - hips.y, 0.0)
			for limb: PhysicalBone3D in limbs.values():
				var at := limb.global_transform.orthonormalized()
				at.origin += lift
				PhysicsServer3D.body_set_state(limb.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, at)
				if limb.linear_velocity.y < 0.0:
					limb.linear_velocity.y = 0.0
			hips += lift
		var to := Vector3(hips.x, _within.y, hips.z)
		var hit: Dictionary = host.ray(_within, to, host.scenery_mask | host.edge_mask)
		if not hit:
			_within = to
			return
		if body.state != Body.LIES: return
		var out: Vector3 = (hit.normal * FLAT).normalized()
		if out == Vector3.ZERO: return
		var back := out * (out.dot(hit.position - to) + WALL_MARGIN)
		for limb: PhysicalBone3D in limbs.values():
			var at := limb.global_transform.orthonormalized()
			at.origin += back
			PhysicsServer3D.body_set_state(limb.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, at)
			limb.linear_velocity -= out * minf(limb.linear_velocity.dot(out), 0.0)
		host.tally.held_in_bounds += 1

	func _rises(dt: float) -> void:
		if body.state == Body.RISES:
			_rose = true
			if _again: body.settle_puppet(dt)
		elif body.state == Body.LIES and _rose:
			_rose = false
			_again = true
			body.ragdoll.simulator.influence = 1.0

	func moved(spd: float) -> void:
		_pace = spd

	## Equips a PropNode in the right hand, or null for unarmed.
	func hold_prop(what: Node3D) -> void:
		if prop and prop != what and is_instance_valid(prop):
			prop.queue_free()
		prop = what
		if what:
			if what.get_parent() != figure:
				if what.get_parent(): what.get_parent().remove_child(what)
				figure.add_child(what)
			_aim = Vector3(-0.2, 1.0, -0.2).normalized()
		var prop_kind: String = what.kind if what and "kind" in what else ""
		var how: Dictionary = host.book.props.get(prop_kind, {}) if prop_kind != "" else {}
		guard = str(how.get("guard", STYLE_GUARDS.get(host.style_of(self), "fists")))
		shell = str(how.get("block", "block"))
		if what != null and state == FIGHTS and is_instance_valid(player) and player.has_animation("fight/" + guard):
			busy_until = minf(busy_until, host.now())
			stance = guard
			_play("fight/" + guard, 0.06, false)
			if is_instance_valid(skeleton):
				skeleton.reset_bone_poses()
				player.advance(0.001)
		else:
			pose("fists")
		if what and is_instance_valid(skeleton) and is_instance_valid(player):
			var clip := String(player.current_animation).trim_prefix("fight/")
			var hand_side := "Left" if host.book.mirrored else "Right"
			_aim = Props.carry(what, skeleton, figure, clip, player.current_animation_position, host.book, footwork.leaned if footwork else 0.0, _aim, hand_side)

	func _stand_clip() -> void:
		if _pace < 0.25:
			_play("fight/" + stance, 0.14, true)
		elif _pace < 2.8 or not player.has_animation("Run"):
			var walk_clip := "fight/" + guard + "_walk"
			_play(walk_clip if player.has_animation(walk_clip) else "fight/fists_walk", 0.12, true)
			player.speed_scale = clampf(_pace / 1.7, 0.7, 2.4)
		else:
			_play("Run", 0.14, true)
			player.speed_scale = clampf(_pace / 3.1, 0.6, 1.8)

	func _step_leave(dt: float) -> void:
		var to: Transform3D = host.seat_for(self)
		var way := (to.origin - global_position) * FLAT
		if way.length() < 0.14 or _since > 9.0:
			var there := way.length() < 0.6
			if there:
				global_transform = Transform3D(to.basis.orthonormalized(), to.origin)
			_play("fight/kerb_sit" if there else "fight/floor_sit", 0.4)
			state = SITS
			return
		face(way)
		host.walk(self, way.normalized() * minf(1.6, way.length() / maxf(dt, 0.001)), dt)
		_play("Walk" if player.has_animation("Walk") else "fight/fists_walk", 0.25, true)

	func _step_flee(dt: float) -> void:
		var way := (flee_target - global_position) * FLAT
		if way.length() < 0.4 or _since > host.flee_max_s:
			state = OUT
			host.fighter_fled.emit(self)
			return
		face(way)
		var spd := minf(FLEE_SPEED, way.length() / maxf(dt, 0.001))
		host.walk(self, way.normalized() * spd, dt)
		if player.has_animation("Run"):
			_play("Run", 0.2, true)
		elif player.has_animation("Walk"):
			_play("Walk", 0.2, true)
		else:
			_play("fight/fists_walk", 0.2, true)

	func tick_state(dt: float) -> void:
		_since += dt
		if body and state != DOWN:
			body.settle_puppet(dt)
		match state:
			DOWN:
				if body:
					_stay_within()
					_rises(dt)
					body.go(Vector3.ZERO, dt)
					if _since > _tries and body.state == Body.LIES:
						_struggle()
				elif _since > 1.2:
					up()
			LEAVES:
				_step_leave(dt)
			FLEE:
				_step_flee(dt)
			HELD:
				_play("fight/grab_held", 0.10, true)
			FIGHTS:
				if host.grab.holding(self):
					_play("fight/grab_hold", 0.10, true)
				elif host.now() >= busy_until and (self == host.player or not host.fight.travelling(self)):
					_stand_clip()
		if state not in [DOWN, SITS] and is_instance_valid(figure):
			_twist *= exp(-18.0 * dt)
			figure.rotation.y = PI + _twist
		if footwork:
			footwork.went(global_position, dt)
		_pace = 0.0

	## Advances manual AnimationPlayer, runs synchronous Footwork + Grab IK + Wrists.limit() + prop align.
	func update_pose(dt: float, target_fighter: Fighter) -> void:
		if state == DOWN or not is_instance_valid(player) or not is_instance_valid(skeleton):
			return
		skeleton.reset_bone_poses()
		player.advance(dt)
		if footwork:
			var stands := state in [FIGHTS, HELD, LEAVES, FLEE] and not (body and body.ragdoll and body.ragdoll.is_running())
			var prop_hits := 0.0
			if prop and "spec" in prop:
				prop_hits = float(prop.spec.get("hits", 0.0))
			footwork.apply(dt, {
				"stands": stands,
				"sits": state == SITS,
				"player": player,
				"book": host.book,
				"target_rig": target_fighter.skeleton if is_instance_valid(target_fighter) else null,
				"target_y": target_fighter.global_position.y if is_instance_valid(target_fighter) else global_position.y,
				"self_y": global_position.y,
				"prop_hits": prop_hits,
				"floor_at": host._floor_cb,
			})

	func finish_pose() -> void:
		if state == DOWN or not is_instance_valid(skeleton): return
		if footwork: footwork.finish_wrists()
		if prop and is_instance_valid(prop) and is_instance_valid(player):
			var clip := String(player.current_animation).trim_prefix("fight/")
			var hand_side := "Left" if host.book.mirrored else "Right"
			_aim = Props.carry(prop, skeleton, figure, clip, player.current_animation_position, host.book, footwork.leaned if footwork else 0.0, _aim, hand_side)


# --- Host state and configuration

var book: Book
var fight: Flow
var turns: Turns
var eye: Eye
var grab: Grab
var lesson: Lesson
var streak: Streak
var player: Fighter
var rivals: Array[Fighter] = []
var loose: Array[RigidBody3D] = []
var flying := []

## World & callback configuration supplied by the game.
var bounds := Rect2()
var seats: Array[Transform3D] = []
var camera: Camera3D
var floor_at := Callable() # optional func(world: Vector3) -> float; falls back to physics ray
var scenery_mask := SCENERY_LAYER
var edge_mask := EDGE_LAYER
var people_layer := PEOPLE_LAYER
var use_ragdoll := true
var walk_clips: AnimationLibrary
var allow_lethal := false:
	set(v):
		allow_lethal = v
		if grab: grab.allow_lethal = v

## Runtime toggles.
var ai := true
var sparring := false
var screen_open := false:
	set(v):
		screen_open = v
		if screen_open and fight:
			fight.cancel_threat()
			turns.deflected(_clock)
var style := "boxing"
var learned := {}
var impact_scale := 1.0
var flee_distance := 14.0
var flee_max_s := 6.0
var settings := {"combat_camera": 1.0, "slow_motion": 0.0, "shockwave": 1.0, "camera_shake": 0.6}

## Counters and history for tests and games.
var tally := {"blows": 0, "surrenders": 0, "deaths": 0, "falls": 0, "held_in_bounds": 0, "blocks": 0, "grabs": 0, "disarms": 0, "catches": 0}
var history: Array[Dictionary] = []

var _clock := 0.0
var _tick := 0
var _crowd: Array = []
var _moved := {}
var _taking := {}
var _tossing := {}
var _hit_at := {}
var _over := false
var _stop := 0.0
var _slow := 0.0
var _still := false
var _previous_scale := -1.0
var _wish := Vector3.ZERO
var _sprint := false
var _floor_cb: Callable


func _init(forms_book: Book = null, extra_books := []) -> void:
	book = forms_book if forms_book != null else Book.new(false, extra_books)
	fight = Flow.new(self, book)
	turns = Turns.new()
	eye = Eye.new()
	grab = Grab.new()
	grab.allow_lethal = allow_lethal
	_floor_cb = Callable(self, "floor_height")
	for id in DEFAULT_BASICS:
		learned[id] = true


func _ready() -> void:
	if streak == null:
		streak = Streak.new()
		add_child(streak)


func _exit_tree() -> void:
	_restore_time()


## Adds a learned technique id (or array of ids) used by Book rules.
func learn(ids) -> void:
	if ids is String:
		learned[ids] = true
	elif ids is Array:
		for id in ids: learned[str(id)] = true


func set_style(id: String) -> void:
	style = id
	_apply_rules()


func style_of(who: Fighter) -> String:
	if who == player: return style
	return str(_repertoire_of(who).get("style", style))


func _apply_rules() -> void:
	var prop_kind := ""
	if is_instance_valid(player) and is_instance_valid(player.prop) and "kind" in player.prop:
		prop_kind = player.prop.kind
	book.use_style(style, prop_kind)
	if is_instance_valid(player):
		var how: Dictionary = book.props.get(prop_kind, {}) if prop_kind != "" else {}
		player.guard = str(how.get("guard", STYLE_GUARDS.get(style, "fists")))
		player.shell = str(how.get("block", "block"))
		player.pose("fists")


func _repertoire_of(who: Fighter) -> Dictionary:
	var rep := who.repertoire if not who.repertoire.is_empty() else DEFAULT_REPERTOIRE
	if rep.has("ways") and rep.ways is Array and not rep.ways.is_empty():
		var idx := clampi(who.lives - who.rounds, 0, rep.ways.size() - 1)
		return rep.ways[idx]
	if is_instance_valid(who.prop) and rep.has("armed"):
		return rep.armed
	return rep


## Puts a shared `People.Controller` (`spec.person`) OR a plain humanoid `Node3D` (`spec.figure`)
## into the fight facing -Z at `spec.at` with `spec.yaw`.
## Optional spec keys: id, side (0=player, 1=rival), wind, rounds, toughness, outcome ("sit"/"flee"/"stay"),
## prop (kind string), prop_node (custom Node3D), repertoire, bears, use_ragdoll.
func add_fighter(spec: Dictionary) -> Fighter:
	var f := Fighter.new()
	f.host = self
	f.id = str(spec.get("id", "fighter_%d" % (rivals.size() + (1 if player else 0))))
	f.side = int(spec.get("side", 0 if player == null else 1))
	f.full_wind = float(spec.get("wind", DEFAULT_WIND))
	f.wind = f.full_wind
	f.rounds = maxi(1, int(spec.get("rounds", 1)))
	f.lives = f.rounds
	f.toughness = float(spec.get("toughness", 1.0))
	f.outcome = str(spec.get("outcome", "sit"))
	f.repertoire = (spec.get("repertoire", {}) as Dictionary).duplicate(true)
	f.bears = spec.get("bears") if spec.has("bears") else SurrenderBears.new()
	f.name = f.id.to_pascal_case()
	f.collision_layer = people_layer
	f.collision_mask = scenery_mask | edge_mask
	var capsule := CollisionShape3D.new()
	var cap_shape := CapsuleShape3D.new()
	cap_shape.radius = 0.25
	cap_shape.height = 1.72
	capsule.shape = cap_shape
	capsule.position.y = 0.86
	f.add_child(capsule)
	if not _bind_body(f, spec):
		f.free()
		return null
	if _over:
		_over = false
		history.clear()
		for key in tally: tally[key] = 0
	add_child(f)
	var at: Vector3 = spec.get("at", Vector3.ZERO)
	var gy := floor_height(at)
	if is_finite(gy) and not spec.get("keep_y", false):
		at.y = gy
	f.global_position = at
	f.rotation.y = float(spec.get("yaw", 0.0))
	_attach_ragdoll(f, spec)
	_teach_fighter(f)
	if f.bears and f.bears.has_signal("surrendered"):
		f.bears.surrendered.connect(_on_surrendered.bind(f))
	if f.side == 0 and player == null:
		player = f
	else:
		rivals.append(f)
		var rec := fight.record(f)
		rec.reload = 0.5 + 0.3 * rivals.size()
		_crowd.append(rec)
	if spec.has("prop") and str(spec.prop) != "":
		var pnode: Node3D = Props.make(str(spec.prop), spec.get("prop_node"))
		f.hold_prop(pnode)
	else:
		f.hold_prop(null)
	if f == player:
		_apply_rules()
	# Set initial pose immediately so bones are valid on frame 0.
	f.update_pose(0.001, null)
	f.finish_pose()
	fighter_entered.emit(f)
	return f


func _bind_body(f: Fighter, spec: Dictionary) -> bool:
	var person_in = spec.get("person")
	var fig_in = spec.get("figure")
	if person_in is Controller:
		var ctrl := person_in as Controller
		if not is_instance_valid(ctrl.figure): return false
		var rigs := ctrl.figure.find_children("*", "Skeleton3D", true, false)
		if rigs.is_empty(): return false
		var prev_parent := ctrl.get_parent()
		var prev_xform := ctrl.global_transform if ctrl.is_inside_tree() else ctrl.transform
		var was_fig_proc := false
		var was_fig_anim := ""
		var was_contacts := false
		var had_setup := is_instance_valid(ctrl.player)
		if is_instance_valid(ctrl.figure):
			was_fig_proc = ctrl.figure.is_processing()
			ctrl.figure.set_process(false)
			if "player" in ctrl.figure and is_instance_valid(ctrl.figure.player):
				was_fig_anim = String(ctrl.figure.player.current_animation)
				ctrl.figure.player.stop()
			var rig_node: Skeleton3D = ctrl.skeleton if is_instance_valid(ctrl.skeleton) else rigs[0] as Skeleton3D
			if rig_node != null:
				var c_mod := rig_node.get_node_or_null("Contacts")
				if c_mod != null and "active" in c_mod:
					was_contacts = bool(c_mod.active)
					c_mod.active = false
		if prev_parent: prev_parent.remove_child(ctrl)
		f.add_child(ctrl)
		ctrl.transform = Transform3D.IDENTITY
		f.person = ctrl
		f.figure = ctrl.figure
		f.skeleton = ctrl.skeleton if is_instance_valid(ctrl.skeleton) else rigs[0] as Skeleton3D
		if had_setup:
			f.player = ctrl.player
		else:
			var ap := AnimationPlayer.new()
			ap.name = "FightPlayer"
			f.add_child(ap)
			ap.root_node = ap.get_path_to(f.skeleton.get_parent())
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			f.player = ap
		f.figure.rotation.y = PI
		f._restore = {
			"kind": "person",
			"node": ctrl,
			"parent": prev_parent,
			"xform": prev_xform,
			"had_setup": had_setup,
			"was_fig_proc": was_fig_proc,
			"was_fig_anim": was_fig_anim,
			"was_contacts": was_contacts,
			"own_player": not had_setup,
		}
		return true
	if fig_in is Node3D:
		var fig := fig_in as Node3D
		var rigs := fig.find_children("*", "Skeleton3D", true, false)
		if rigs.is_empty(): return false
		var prev_parent := fig.get_parent()
		var prev_xform := fig.global_transform if fig.is_inside_tree() else fig.transform
		var prev_rot := fig.rotation
		if prev_parent: prev_parent.remove_child(fig)
		f.add_child(fig)
		fig.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		f.figure = fig
		f.skeleton = rigs[0] as Skeleton3D
		var ap := AnimationPlayer.new()
		ap.name = "FightPlayer"
		f.add_child(ap)
		ap.root_node = ap.get_path_to(f.skeleton.get_parent())
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		f.player = ap
		f._restore = {
			"kind": "figure",
			"node": fig,
			"parent": prev_parent,
			"xform": prev_xform,
			"rot": prev_rot,
			"own_player": true,
		}
		return true
	push_error("fighting/host.gd: add_fighter requires spec.person (People.Controller) or spec.figure (Node3D with Skeleton3D)")
	return false


func _attach_ragdoll(f: Fighter, spec: Dictionary) -> void:
	if not use_ragdoll or not bool(spec.get("use_ragdoll", true)): return
	if ProjectSettings.get_setting("physics/3d/physics_engine", "") != "Jolt Physics": return
	var clips := walk_clips
	if clips == null and ResourceLoader.exists(WALKER_CLIPS_PATH):
		clips = load(WALKER_CLIPS_PATH)
	if clips == null: return
	# Ensure required bones exist before building ActiveRagdoll.
	for req in ["Hips", "Spine", "Head", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg"]:
		if f.skeleton.find_bone(req) < 0: return
	f.body = Body.new(f, f.skeleton, clips, {}, Vector3.FORWARD)
	f.body.bears = f.bears
	f.body.lie_for = float(spec.get("lie_for", 1.0))
	f.body.support_mask = scenery_mask | edge_mask
	f.body.stood_up.connect(f.up)
	f.body.died.connect(func(): tally.deaths += 1)
	f.add_child(f.body)
	# Keep Body's own player stopped while fighting so Controller/FightPlayer is the sole pose owner.
	f.body.player.stop()


func _teach_fighter(f: Fighter) -> void:
	var rig := f.skeleton
	f._restore.motion_scale = rig.motion_scale
	f._restore.speed_scale = f.player.speed_scale
	if f.player.has_animation_library("fight"):
		f._restore.library = f.player.get_animation_library("fight")
	var hips_i := rig.find_bone("Hips")
	if hips_i >= 0:
		rig.motion_scale = rig.get_bone_global_rest(hips_i).origin.y
	var opts := {"collars": true, "grip": true, "thumbs": true, "motion_scale": true}
	var lib := Motions.library_for(rig, rig.get_parent(), book, Motions.humanoid(), opts)
	if lib != null:
		if f.player.has_animation_library("fight"):
			f.player.remove_animation_library("fight")
		f.player.add_animation_library("fight", lib)
	var shared_feet: Feet = f.person.feet if f.person != null and f.person.feet != null else null
	var shared_wrists: Wrists = f.person.wrists if f.person != null and f.person.wrists != null else null
	f.footwork = Footwork.new(rig, f.figure, shared_feet, shared_wrists)
	f.footwork.prewarm(f.player)


## Helper for games to knock over a -Z person cleanly via reacting/body.gd.
static func knock_over(parent: Node, figure: Node3D, at: Vector3, yaw := 0.0, push := Vector3.ZERO, clips: AnimationLibrary = null, custom_bears: Object = null) -> Dictionary:
	var who := CharacterBody3D.new()
	var cap := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.25
	shape.height = 1.72
	cap.shape = shape
	cap.position.y = 0.86
	who.add_child(cap)
	if figure.get_parent(): figure.get_parent().remove_child(figure)
	figure.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	who.add_child(figure)
	parent.add_child(who)
	who.global_position = at
	who.rotation.y = yaw
	var rigs := figure.find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty(): return {"who": who, "body": null}
	var lib := clips if clips != null else (load(WALKER_CLIPS_PATH) if ResourceLoader.exists(WALKER_CLIPS_PATH) else null)
	if lib == null: return {"who": who, "body": null}
	var b := Body.new(who, rigs[0] as Skeleton3D, lib, {}, Vector3.FORWARD)
	b.bears = custom_bears if custom_bears != null else SurrenderBears.new()
	who.add_child(b)
	if not push.is_zero_approx():
		b.struck(Blow.of(at + Vector3.UP, push, push.length() * b.mass(), push.length() * b.mass(), "car"))
		if b.state == Body.STANDS: b.fall(push)
	return {"who": who, "body": b}


## Starts a teaching / sparring drill inside this host.
func start_lesson(spec: Dictionary) -> Lesson:
	if lesson and lesson.active:
		lesson.stop(false)
	lesson = Lesson.new()
	if not lesson.start(self, spec):
		return null
	return lesson


## Places a loose prop on the ground at `at` for any fighter to pick up.
func spawn_loose_prop(kind: String, at: Vector3, yaw := 0.0, custom_node: Node3D = null) -> RigidBody3D:
	var p := Props.make(kind, custom_node)
	if p == null: return null
	var place := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5), at)
	var body := Props.loose(p, Vector3.ZERO, place, scenery_mask)
	add_child(body)
	loose.append(body)
	return body


## Ends the fight cleanly: frees hands, props, active grabs, hit-stop, physics pause, and
## returns every borrowed People.Controller or figure to its caller upright and ready to walk.
func end_fight() -> Dictionary:
	_over = true
	if lesson and lesson.active:
		lesson.stop(false)
	grab.clear_all(self)
	fight.reset()
	fight.fighters.clear()
	fight.combo = Streak.Combo.new()
	turns.reset()
	_taking.clear()
	_tossing.clear()
	_restore_time()
	var summary := {
		"tally": tally.duplicate(true),
		"standing_rivals": standing().size(),
		"player_beaten": player.beaten if is_instance_valid(player) else false,
		"history_count": history.size(),
	}
	for b in loose:
		if is_instance_valid(b): b.queue_free()
	loose.clear()
	flying.clear()
	var all: Array[Fighter] = []
	if is_instance_valid(player): all.append(player)
	for r in rivals:
		if is_instance_valid(r): all.append(r)
	for f in all:
		_release_fighter(f)
	player = null
	rivals.clear()
	_crowd.clear()
	prompt_changed.emit("clear", null)
	fight_ended.emit(summary)
	return summary


func _release_fighter(f: Fighter) -> void:
	var rec := f._restore
	if is_instance_valid(f.prop):
		f.prop.queue_free()
		f.prop = null
	if is_instance_valid(f.body):
		f.body.detach()
		f.body = null
	if is_instance_valid(f.player):
		f.player.stop()
		if f.player.has_animation_library("fight"):
			f.player.remove_animation_library("fight")
		if rec.has("library"): f.player.add_animation_library("fight", rec.library)
		f.player.speed_scale = rec.speed_scale
	if is_instance_valid(f.skeleton):
		f.skeleton.motion_scale = rec.motion_scale
		f.skeleton.reset_bone_poses()
	var final_xform := f.global_transform if f.is_inside_tree() else f.transform
	if rec.get("kind") == "person" and is_instance_valid(rec.node):
		var ctrl := rec.node as Controller
		if is_instance_valid(rec.parent):
			if ctrl.get_parent() == f: f.remove_child(ctrl)
			rec.parent.add_child(ctrl)
			if ctrl.is_inside_tree(): ctrl.global_transform = final_xform
			else: ctrl.transform = final_xform
			if is_instance_valid(ctrl.figure):
				ctrl.figure.rotation.y = PI
				ctrl.figure.set_process(bool(rec.was_fig_proc))
				if "player" in ctrl.figure and is_instance_valid(ctrl.figure.player):
					var fig_ap: AnimationPlayer = ctrl.figure.player
					var back_anim := str(rec.get("was_fig_anim", ""))
					if back_anim != "" and fig_ap.has_animation(back_anim):
						fig_ap.play(back_anim, 0.0)
						fig_ap.advance(0.0)
					elif fig_ap.has_animation("Idle"):
						fig_ap.play("Idle", 0.0)
						fig_ap.advance(0.0)
				var rigs := ctrl.figure.find_children("*", "Skeleton3D", true, false)
				if not rigs.is_empty():
					var c_mod := (rigs[0] as Skeleton3D).get_node_or_null("Contacts")
					if c_mod != null and "active" in c_mod:
						c_mod.active = bool(rec.was_contacts)
			if bool(rec.had_setup):
				ctrl.reset()
	elif rec.get("kind") == "figure" and is_instance_valid(rec.node):
		var fig := rec.node as Node3D
		if is_instance_valid(rec.parent):
			if fig.get_parent() == f: f.remove_child(fig)
			rec.parent.add_child(fig)
			var out_xf := final_xform * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
			if fig.is_inside_tree(): fig.global_transform = out_xf
			else: fig.transform = out_xf
	f.queue_free()


# --- Main simulation step (call once per physics tick)

## Advances the fight by `dt` seconds.
## `input` keys (all optional):
##   move: Vector3 world direction (length <= 1)
##   pressed: {strike, heavy, counter, dodge, grab, finish, disarm, throw_held, release, subdue, lethal_subdue, catch, pickup}
##   held: {counter, sprint, shield}
func step(dt: float, input := {}) -> void:
	if dt <= 0.0 or not is_instance_valid(player): return
	_step_time_fx(dt)
	if screen_open:
		# Player is never hit or grabbed while a screen is open.
		return
	_clock += dt
	_tick += 1
	_moved.clear()
	var pressed: Dictionary = (input.get("pressed", {}) as Dictionary).duplicate()
	var held: Dictionary = (input.get("held", {}) as Dictionary).duplicate()
	_wish = (input.get("move", Vector3.ZERO) as Vector3) * FLAT
	if _wish.length() > 1.0: _wish = _wish.normalized()
	_sprint = bool(held.get("sprint", false))
	if _over or player.beaten:
		pressed.clear()
		held.clear()
		_wish = Vector3.ZERO

	# Escape immediately if an NPC is holding the player and the player presses dodge/grab/release.
	if grab.is_held(player) and (pressed.get("dodge", false) or pressed.get("release", false) or pressed.get("grab", false)):
		grab.release(self, "player_escaped")
		pressed.erase("dodge")
		pressed.erase("release")
		pressed.erase("grab")

	# Handle player actions when standing.
	if player.state == Fighter.FIGHTS:
		_handle_player_actions(dt, pressed, held)

	# Run freeflow for normal standing strikes/dodges/guards (not while holding someone).
	if player.state == Fighter.FIGHTS and not grab.holding(player):
		fight.tick(dt, pressed, held)
	else:
		# Still advance knockback travel lanes even during a hold!
		fight.tick(dt, {}, {})

	# Free player movement when not locked in a blow or travel.
	if player.state == Fighter.FIGHTS and not _over and not _moved.has(player) and now() >= player.busy_until - 0.12 and _wish.length() > 0.1:
		var spd := (JOG_SPEED * 0.65) if grab.holding(player) else (SPRINT_SPEED if _sprint else JOG_SPEED)
		walk(player, _wish * spd, dt)
		player.face(_wish)

	# Sustained grab / weapon-catch tick.
	grab.step(self, dt)

	# Lesson or multi-opponent AI.
	if lesson and lesson.active:
		lesson.step(dt)
	elif ai and not _over:
		_think(dt)

	# Thrown props in flight.
	if not flying.is_empty():
		_step_flying()

	# Enforce fighter-to-fighter separation so nobody ever stands inside another.
	_separate_fighters()

	# Tick fighter states and advance poses synchronously (Rule 4: bones final on return).
	var all := _all_fighters()
	for f in all:
		f.tick_state(dt)
	for f in all:
		f.update_pose(dt, struck_by(f))
	# Apply live two-hand contact IK for sustained grabs BEFORE wrist limits!
	if grab.active():
		var h_f := grab.holder as Fighter
		var t_f := grab.held as Fighter
		if is_instance_valid(h_f) and is_instance_valid(t_f) and h_f.footwork and t_f.footwork:
			grab.apply_contacts(h_f.skeleton, h_f.footwork.wrists, t_f.skeleton, t_f.footwork.wrists)
	for f in all:
		f.finish_pose()
	_step_trail(dt)


func _handle_player_actions(_dt: float, pressed: Dictionary, held: Dictionary) -> void:
	# 1. Catch a mid-air disarmed weapon first (atomic, with double-tap safety).
	if (pressed.get("catch", false) or pressed.get("finish", false) or pressed.get("grab", false)) and grab.catch_ready(player, self):
		if grab.catch_disarmed(self, player):
			tally.catches += 1
			pressed.erase("catch")
			pressed.erase("finish")
			pressed.erase("grab")
			return
	# Double-tap protection right after catching a weapon: ignore finish during grace.
	if grab.in_grace():
		pressed.erase("finish")
	# 2. Actions while holding someone in a sustained grab.
	if grab.holding(player):
		if held.has("shield"):
			grab.set_shield(bool(held.shield))
		if pressed.get("throw_held", false) or pressed.get("heavy", false):
			grab.throw_held(self, _wish if not _wish.is_zero_approx() else player.heading())
			pressed.clear()
			return
		if pressed.get("subdue", false) or pressed.get("finish", false):
			grab.subdue(self, false)
			pressed.clear()
			return
		if pressed.get("lethal_subdue", false):
			grab.subdue(self, true)
			pressed.clear()
			return
		if pressed.get("release", false) or pressed.get("grab", false) or pressed.get("dodge", false):
			grab.release(self, "released")
			pressed.clear()
			return
		return
	# 3. Explicit disarm press on nearest armed rival in reach.
	if pressed.get("disarm", false):
		var armed_foe := _nearest_armed_rival(Grab.DISARM_REACH)
		if armed_foe != null:
			var res := grab.disarm(self, player, armed_foe, false, false)
			if res.get("ok", false):
				tally.disarms += 1
				pressed.erase("disarm")
				return
	# 4. Sustained grab press (explicit `hold_grab` or `grab` when behind a rival or holding shield).
	if pressed.get("hold_grab", false) or (pressed.get("grab", false) and (bool(held.get("shield", false)) or _can_rear_grab())):
		var foe := _nearest_rival(Grab.GRAB_REACH)
		if foe != null:
			var res := grab.begin_grab(self, player, foe, false, bool(held.get("shield", true)))
			if res.get("ok", false) or res.get("resisted", false):
				if res.get("ok", false): tally.grabs += 1
				pressed.erase("hold_grab")
				pressed.erase("grab")
				return
	# 5. Throwable prop (e.g. brick).
	if is_instance_valid(player.prop) and "spec" in player.prop and bool(player.prop.spec.get("throwable", false)):
		if pressed.get("strike", false) or pressed.get("heavy", false) or pressed.get("grab", false):
			_start_throw()
			pressed.erase("strike")
			pressed.erase("heavy")
			pressed.erase("grab")
	if not _tossing.is_empty() and now() >= float(_tossing.at):
		_release_throw()
	# 6. Drop / pick up loose prop on `pickup` or `grab` when no rival is in clinch range.
	if pressed.get("pickup", false) or (pressed.get("grab", false) and _reach_for_prop()):
		if pressed.get("pickup", false): _reach_for_prop()
		pressed.erase("pickup")
		pressed.erase("grab")
	if not _taking.is_empty() and now() >= float(_taking.at):
		_finish_pickup()


func _nearest_rival(radius: float) -> Fighter:
	var best: Fighter
	var best_d := radius
	for r in standing():
		if r.state != Fighter.FIGHTS: continue
		var d := (r.global_position - player.global_position) * FLAT
		if d.length() <= best_d and not ray(player.global_position + Vector3.UP, r.global_position + Vector3.UP):
			best_d = d.length()
			best = r
	return best


func _nearest_armed_rival(radius: float) -> Fighter:
	var best: Fighter
	var best_d := radius
	for r in standing():
		if r.state != Fighter.FIGHTS or not is_instance_valid(r.prop): continue
		var d := (r.global_position - player.global_position) * FLAT
		if d.length() <= best_d and not ray(player.global_position + Vector3.UP, r.global_position + Vector3.UP):
			best_d = d.length()
			best = r
	return best


func _can_rear_grab() -> bool:
	var foe := _nearest_rival(Grab.GRAB_REACH)
	if foe == null: return false
	var to_player := (player.global_position - foe.global_position) * FLAT
	return to_player.length_squared() > 1e-4 and foe.heading().dot(to_player.normalized()) < -0.35


# --- Multi-opponent AI with unreachable give-way and corner relief

func _think(dt: float) -> void:
	var crowd := _crowd.filter(func(r): return eligible(r.actor))
	if crowd.is_empty() or player.beaten: return
	var centre := player.global_position
	var cam_pos := camera.global_position if is_instance_valid(camera) else Vector3.INF
	var lead = turns.active if turns.active != null else turns.choose(crowd, centre, self)
	turns.corner_relief(centre, crowd, self, lead)
	for i in crowd.size():
		var rec: Dictionary = crowd[i]
		var who: Fighter = rec.actor
		if rec.busy or rec.staggered > 0.0 or now() < who.busy_until or _moved.has(who): continue
		if (_tick + i) % 6 == 0 or not who.goal.is_finite():
			who.goal = turns.lane(rec, crowd, centre, lead, self, cam_pos)
		who.look_at_point(centre)
		if is_same(turns.active, rec): continue
		var way := (who.goal - who.global_position) * FLAT
		if way.length() > 0.14:
			var before := who.global_position
			var spd := STALK_SPEED * (1.35 if is_same(lead, rec) or way.length() > 3.0 else 1.0)
			walk(who, way.normalized() * minf(spd, way.length() / maxf(dt, 0.001)), dt)
			# Unreachable give-way: if a fighter barely progresses toward their lane, peel off!
			if before.distance_to(who.global_position) < spd * dt * 0.15:
				who._stall_time += dt
				if who._stall_time > 0.9:
					who._stall_time = 0.0
					turns.yield_unreachable(rec, now(), 1.1)
					who.goal = Vector3.INF
			else:
				who._stall_time = 0.0
		else:
			who._stall_time = 0.0
	if turns.active == null and lead != null and player.state == Fighter.FIGHTS:
		_start_rival_attack(crowd, centre)
	_advance_rival_attack(crowd, centre)


func _start_rival_attack(crowd: Array, centre: Vector3) -> void:
	var one = turns.begin(crowd, centre, self)
	if one == null: return
	var who: Fighter = one.actor
	var rep := _repertoire_of(who)
	var windup := float(rep.get("windup", 0.64))
	turns.due = now() + windup
	who.attacks += 1
	var red_every := maxi(1, int(rep.get("red_every", 4)))
	var red := who.attacks % red_every == 0
	var pool: Array = rep.get("red", ["smash"]) if red else rep.get("blows", ["jab", "cross"])
	var clip := str(pool[who.attacks % pool.size()])
	who.next_blow = {"clip": clip, "red": red, "played": false}
	fight.warn(who, clip, windup, red)


func _advance_rival_attack(crowd: Array, centre: Vector3) -> void:
	if turns.active != null:
		var who: Fighter = turns.active.actor
		if not who.next_blow.is_empty() and not bool(who.next_blow.played):
			var clip := str(who.next_blow.clip)
			if now() >= turns.due - float(book.contact.get(clip, 0.2)):
				who.next_blow.played = true
				who.act(clip)
	var one = turns.advance(crowd, centre, self)
	if turns.active == null:
		prompt_changed.emit("clear", null)
	if one == null: return
	var attacker: Fighter = one.actor
	var rep := _repertoire_of(attacker)
	one.reload = float(rep.get("rest", 1.45))
	one["peel_until"] = now() + 0.85
	var red := bool(attacker.next_blow.get("red", false))
	var harm := float(rep.get("harm", 8.0)) * (1.5 if red else 1.0)
	_deliver_rival_hit(attacker, harm, red)


func _deliver_rival_hit(attacker: Fighter, harm: float, red: bool) -> void:
	if screen_open or sparring: return
	# Human shield interception!
	var shield_target := grab.intercepts(player, attacker.global_position, self) as Fighter
	if shield_target != null:
		var at_s := shield_target.global_position + Vector3.UP * 1.25
		var dir_s := ((shield_target.global_position - attacker.global_position) * FLAT).normalized()
		var s_blow := Blow.of(at_s, dir_s, harm * 2.5, 14.0, "blunt", {"by": attacker, "on": shield_target, "shield_intercept": true})
		landed(s_blow, str(attacker.next_blow.get("clip", "jab")), shield_target)
		return
	var share := fight.takes(attacker, red)
	if share <= 0.0: return
	var blocked := share < 1.0
	if blocked: tally.blocks += 1
	player.wind = maxf(0.0, player.wind - harm * share)
	var at := player.global_position + Vector3.UP * 1.35
	eye.jolt(0.25 if blocked else 0.85)
	cue("guard" if blocked else "light", at)
	var clip := str(attacker.next_blow.get("clip", "jab"))
	if not blocked and book.hits.has(clip):
		player.act(str(book.hits[clip].receive))
	if player.person:
		player.person.mood("hurt", 0.7)
	if player.wind > 0.0 or player.beaten: return
	var way := (player.global_position - attacker.global_position) * FLAT
	if way.length_squared() < 1e-4: way = -player.heading()
	player.bears.felt(player, Blow.of(at, way, SurrenderBears.SURRENDER_J, 20.0, "blunt", {"by": attacker, "on": player}), "Chest")
	player.drop(way.normalized() * 55.0)


# --- Fighter separation (nobody stands inside another)

func _separate_fighters() -> void:
	var active_list := _all_fighters().filter(func(f: Fighter): return f.state in [Fighter.FIGHTS, Fighter.LEAVES, Fighter.FLEE])
	for i in active_list.size():
		for j in range(i + 1, active_list.size()):
			var a: Fighter = active_list[i]
			var b: Fighter = active_list[j]
			if (grab.holding(a) and grab.is_held(b)) or (grab.holding(b) and grab.is_held(a)):
				continue
			var delta := (b.global_position - a.global_position) * FLAT
			var dist := delta.length()
			if dist >= MIN_SEPARATION: continue
			var dir := delta / dist if dist > 1e-4 else Vector3.RIGHT
			var push := (MIN_SEPARATION - dist) * 0.5
			# Push non-player out preferentially if player is near a wall.
			var a_w := 0.25 if a == player else 0.5
			var b_w := 1.0 - a_w if a == player else 0.5
			if a_w > 0.0:
				var to_a := a.global_position - dir * (push * 2.0 * a_w)
				if clear(to_a, 0.26): _snap_pos(a, to_a)
			if b_w > 0.0:
				var to_b := b.global_position + dir * (push * 2.0 * b_w)
				if clear(to_b, 0.26): _snap_pos(b, to_b)


func _snap_pos(f: Fighter, pos: Vector3) -> void:
	var gy := floor_height(pos)
	if is_finite(gy): pos.y = gy
	f.global_position = pos


# --- Props: pickup, drop, throw

func within_reach(actor: Fighter = null) -> RigidBody3D:
	var who := actor if actor != null else player
	if not is_instance_valid(who) or is_instance_valid(who.prop) or who.beaten: return null
	var best: RigidBody3D
	var best_d := 1.5
	for one in loose:
		if not is_instance_valid(one): continue
		var d := one.global_position.distance_to(who.global_position)
		if d < best_d:
			best_d = d
			best = one
	return best


func equip(kind: String, who: Fighter = null, custom_node: Node3D = null) -> void:
	var target := who if who != null else player
	if not is_instance_valid(target): return
	if target == player: _taking.clear()
	target.hold_prop(Props.make(kind, custom_node) if kind != "" else null)
	if target == player:
		_apply_rules()


func drop_prop(who: Node3D, push := Vector3.ZERO) -> RigidBody3D:
	var f := who as Fighter
	if not is_instance_valid(f) or not is_instance_valid(f.prop): return null
	var what := f.prop
	f.prop = null
	var body := Props.loose(what, push, what.global_transform.orthonormalized(), scenery_mask)
	add_child(body)
	loose.append(body)
	f.hold_prop(null)
	if f == player:
		_apply_rules()
	return body


func transfer_prop(from_node: Node3D, to_node: Node3D) -> void:
	var src := from_node as Fighter
	var dst := to_node as Fighter
	if not is_instance_valid(src) or not is_instance_valid(dst) or not is_instance_valid(src.prop): return
	var what := src.prop
	src.prop = null
	src.hold_prop(null)
	dst.hold_prop(what)
	if src == player or dst == player:
		_apply_rules()


func consume_loose_prop(body: RigidBody3D, actor: Node3D, kind: String) -> void:
	if is_instance_valid(body):
		loose.erase(body)
		body.hide()
		body.queue_free()
	equip(kind, actor as Fighter)


func _reach_for_prop() -> bool:
	if is_instance_valid(player.prop):
		drop_prop(player, player.heading() * 0.8)
		return true
	var there := within_reach(player)
	if there == null or not _taking.is_empty() or now() < player.busy_until - 0.1:
		return false
	for who in around(player.global_position, 1.45):
		if who != player: return false
	player.look_at_point(there.global_position)
	player.act("pick_up")
	_taking = {"at": now() + 0.22, "what": there}
	return true


func _finish_pickup() -> void:
	var body: RigidBody3D = _taking.get("what")
	_taking.clear()
	if not is_instance_valid(body) or body not in loose: return
	var kind := str(body.get_meta("prop", ""))
	consume_loose_prop(body, player, kind)


func _start_throw() -> void:
	if not _tossing.is_empty() or now() < player.busy_until - 0.1: return
	var spec: Dictionary = player.prop.spec
	var far := float(spec.get("throw_range", 14.0))
	var on: Fighter
	var least := far
	for who in standing():
		var way := (who.global_position - player.global_position) * FLAT
		var gap := way.length() * (0.5 if is_same(who, fight.target) else 1.0)
		if way.length() > far or gap >= least: continue
		if way.length() > 3.0 and player.heading().dot(way.normalized()) < 0.2: continue
		least = gap
		on = who
	if on != null: player.look_at_point(on.global_position)
	player.act("throw")
	_tossing = {"at": now() + float(spec.get("throw_after", 0.30)), "on": on}


func _release_throw() -> void:
	var on: Fighter = _tossing.get("on") if is_instance_valid(_tossing.get("on")) else null
	_tossing.clear()
	if not is_instance_valid(player.prop) or not bool(player.prop.spec.get("throwable", false)): return
	var spec: Dictionary = player.prop.spec
	var kind: String = player.prop.kind
	var from := player.prop.global_position
	var to := _trunk(on)[1] if on != null else player.global_position + player.heading() * 7.0 + Vector3.UP * 1.1
	var way := to - from
	var spd := float(spec.get("throw_speed", 9.0))
	var long := maxf(way.length() / spd, 0.05)
	var grav := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var body := drop_prop(player, way / long + Vector3.UP * 0.5 * grav * long)
	if body == null: return
	body.linear_damp = 0.0
	# Negative X spin matches -Z forward toss!
	body.angular_velocity = -player.global_basis.x * 9.0
	flying.append({"body": body, "kind": kind, "wide": float(spec.get("throw_wide", 0.24)), "from": body.global_position, "until": now() + 3.0})


func _trunk(who: Fighter) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for bname in ["Hips", "Chest"]:
		var bi := who.skeleton.find_bone(bname)
		if bi >= 0:
			out.append(who.skeleton.global_transform * who.skeleton.get_bone_global_pose(bi).origin)
		else:
			out.append(who.global_position + Vector3.UP * (0.9 if bname == "Hips" else 1.25))
	return out


func _step_flying() -> void:
	for one: Dictionary in flying.duplicate():
		var body: RigidBody3D = one.body
		if not is_instance_valid(body) or now() > float(one.until) or (body.linear_velocity.length() < 3.0 and body.global_position != one.from):
			flying.erase(one)
			if is_instance_valid(body): body.linear_damp = 0.4
			continue
		for who in standing():
			var trunk := _trunk(who)
			var near := Geometry3D.get_closest_points_between_segments(one.from, body.global_position, trunk[0], trunk[1])
			if near[0].distance_to(near[1]) > float(one.wide): continue
			var vel := body.linear_velocity
			var blow := Blow.of(near[0], vel, 0.5 * body.mass * vel.length_squared(), body.mass * vel.length(), "blunt", {"by": player, "on": who})
			cue("heavy", near[0])
			who.act("rock")
			landed(blow, str(one.kind), who)
			body.linear_velocity = -vel * 0.12
			body.linear_damp = 0.4
			flying.erase(one)
			break
		one.from = body.global_position


# --- Grab adapter callbacks (called by Grab)

func is_screen_open() -> bool: return screen_open
func is_player(who: Node3D) -> bool: return who == player
func fighter_prop(who: Node3D) -> Node3D: return (who as Fighter).prop if who is Fighter else null
func fighter_staggered(who: Node3D) -> float: return float(fight.record(who).staggered) if is_instance_valid(who) else 0.0
func fighter_wind_share(who: Node3D) -> float:
	var f := who as Fighter
	return clampf(f.wind / maxf(f.full_wind, 1.0), 0.0, 1.0) if f != null else 1.0
func fighter_flow(who: Node3D) -> int: return fight.flow if who == player else 0
func fighter_grab_factor(who: Node3D) -> float: return (who as Fighter).toughness if who is Fighter else 1.0
func fighter_hold_factor(who: Node3D) -> float: return (who as Fighter).toughness if who is Fighter else 1.0
func fighter_can_act(who: Node3D) -> bool: return eligible(who) and (who as Fighter).state == Fighter.FIGHTS
func fighter_can_hold(who: Node3D) -> bool: return is_instance_valid(who) and who is Fighter and not (who as Fighter).beaten and (who as Fighter).state == Fighter.FIGHTS
func fighter_can_be_held(who: Node3D) -> bool: return is_instance_valid(who) and who is Fighter and not (who as Fighter).beaten and (who as Fighter).state == Fighter.HELD
func face_towards(who: Node3D, at: Vector3) -> void:
	if who is Fighter: (who as Fighter).look_at_point(at)


func hand_world(who: Node3D, side := "right") -> Vector3:
	var f := who as Fighter
	if f == null or not is_instance_valid(f.skeleton): return who.global_position + Vector3.UP * 1.2
	var bname := ("Left" if side == "left" else "Right") + "Hand"
	var bi := f.skeleton.find_bone(bname)
	if bi < 0: return f.global_position + Vector3.UP * 1.2
	return f.skeleton.global_transform * f.skeleton.get_bone_global_pose(bi).origin


func position_held_fighter(who: Node3D, at: Vector3, yaw: float) -> void:
	var f := who as Fighter
	if f == null: return
	f.global_position = at
	f.rotation.y = yaw
	f._twist = 0.0
	if is_instance_valid(f.figure): f.figure.rotation.y = PI


func on_grab_resisted(who: Node3D, target: Node3D, push_dir: Vector3) -> void:
	var t := target as Fighter
	var h := who as Fighter
	if t != null:
		t.act("cross")
		fight.record(t).reload = maxf(float(fight.record(t).reload), 0.5)
	if h != null:
		h.act("rock")
		move_fighter(h, push_dir * 3.5, 0.12)
	cue("light", target.global_position + Vector3.UP * 1.3)


func on_grab_started(who: Node3D, target: Node3D, _rear: bool, _shield: bool) -> void:
	var t := target as Fighter
	var h := who as Fighter
	if h != null and is_instance_valid(h.prop):
		# Two-handed hold frees any carried prop cleanly so both hands grip the target.
		drop_prop(h, -h.heading() * 0.6 + Vector3.UP * 0.4)
	if t != null:
		t.state = Fighter.HELD
		t.next_blow.clear()
		if turns.active != null and is_same(turns.active.actor, t):
			_parried()
		t.act("grab_held")
	if h != null:
		h.act("grab_hold")
	cue("grab", target.global_position + Vector3.UP * 1.3)


func on_grab_released(who: Node3D, target: Node3D, reason: String) -> void:
	var t := target as Fighter
	var h := who as Fighter
	if t != null and t.state == Fighter.HELD:
		t.state = Fighter.FIGHTS
		# Separate gently on release so neither fighter overlaps the other.
		if is_instance_valid(h):
			var away := (t.global_position - h.global_position) * FLAT
			var dir := away.normalized() if away.length_squared() > 1e-4 else h.heading()
			if away.length() < 0.72:
				var spot := h.global_position + dir * 0.72
				if clear(spot, 0.28): _snap_pos(t, spot)
		if reason != "thrown" and reason != "subdued":
			fight.record(t).staggered = maxf(float(fight.record(t).staggered), 0.8)
			t.pose("fists")
	if h != null and h.state == Fighter.FIGHTS:
		h.pose("fists")


func on_grab_thrown(who: Node3D, target: Node3D, way: Vector3, spd: float) -> void:
	var h := who as Fighter
	var t := target as Fighter
	if h != null: h.act("grab_throw")
	if t != null:
		fight.record(t).staggered = maxf(float(fight.record(t).staggered), 1.6)
		t.act("tipped")
		fight.launch(t, way, spd, false)
	cue("heavy", target.global_position + Vector3.UP * 1.2)


func on_grab_subdued(who: Node3D, target: Node3D, lethal: bool) -> void:
	var t := target as Fighter
	if t == null or t.beaten: return
	var way := (who as Fighter).heading() if who is Fighter else -t.heading()
	t.wind = 0.0
	if lethal:
		t.beaten = true
		tally.surrenders += 1
		drop_prop(t, way * 0.5 + Vector3.UP * 1.0)
		t.drop(way * 40.0, true)
		fighter_beaten.emit(t, "killed")
	else:
		var blow := Blow.of(t.global_position + Vector3.UP * 1.3, way, SurrenderBears.SURRENDER_J, 18.0, "blunt", {"by": who, "on": t})
		t.bears.felt(t, blow, "UpperChest")
		t.drop(way * 35.0, false)


func on_disarmed(actor: Node3D, target: Node3D, _kind: String, _body: RigidBody3D, _direct: bool) -> void:
	var a := actor as Fighter
	var t := target as Fighter
	if a != null: a.act("disarm_snatch")
	if t != null:
		t.act("disarm_lost")
		fight.record(t).staggered = maxf(float(fight.record(t).staggered), 1.0)
		if turns.active != null and is_same(turns.active.actor, t):
			_parried()
	cue("disarm", target.global_position + Vector3.UP * 1.2)


# --- Freeflow Host Contract

func me() -> Node3D: return player
func figure(who): return who
func now() -> float: return _clock
func steer() -> Vector3: return _wish
func facing(who) -> Vector3: return (who as Fighter).heading() if who is Fighter else Vector3.FORWARD
func hostile(who) -> bool: return who is Fighter and player != null and (who as Fighter).side != player.side
func eligible(who) -> bool:
	return is_instance_valid(who) and who is Fighter and not (who as Fighter).beaten and (who as Fighter).state == Fighter.FIGHTS


func knows(id: String) -> bool:
	return learned.has(id)


func struck_by(who: Fighter) -> Fighter:
	if who != player: return player
	return fight.target as Fighter if is_instance_valid(fight.target) else null


func standing() -> Array[Fighter]:
	return rivals.filter(func(g: Fighter): return is_instance_valid(g) and not g.beaten)


func _all_fighters() -> Array[Fighter]:
	var out: Array[Fighter] = []
	if is_instance_valid(player): out.append(player)
	for r in rivals:
		if is_instance_valid(r): out.append(r)
	return out


func around(at: Vector3, r: float) -> Array:
	var out := []
	var r2 := r * r
	for f in _all_fighters():
		if eligible(f) and f.global_position.distance_squared_to(at) <= r2:
			out.append(f)
	return out


func ray(from: Vector3, to: Vector3, mask := -1) -> Dictionary:
	var w := get_world_3d()
	if w == null: return {}
	var m := mask if mask >= 0 else scenery_mask
	return w.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, m))


func floor_height(at: Vector3) -> float:
	if floor_at.is_valid():
		var y: float = floor_at.call(at)
		if is_finite(y): return y
	var hit := ray(at + Vector3.UP * 0.65, at + Vector3.DOWN * 1.25, scenery_mask)
	return float(hit.position.y) if not hit.is_empty() else at.y


func clear(at: Vector3, r: float) -> bool:
	if bounds.has_area() and not bounds.grow(-r).has_point(Vector2(at.x, at.z)):
		return false
	var w := get_world_3d()
	if w == null: return true
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = r
	query.shape = ball
	query.transform.origin = at + Vector3.UP * (r + 0.14)
	query.collision_mask = scenery_mask | edge_mask
	return w.direct_space_state.intersect_shape(query, 1).is_empty()


func walk(who: Fighter, velocity: Vector3, dt: float) -> void:
	move_fighter(who, velocity, dt)
	who.moved(velocity.length())


func move_fighter(who: Node3D, velocity: Vector3, dt: float) -> void:
	var f := who as Fighter
	if f == null or dt <= 0.0: return
	_moved[f] = true
	var way := velocity * FLAT * dt
	f.global_position.y += 0.03
	for _iter in 3:
		var hit: KinematicCollision3D = f.move_and_collide(way)
		if not hit: break
		way = hit.get_remainder().slide((hit.get_normal() * FLAT).normalized()) * FLAT
	var at := f.global_position
	if bounds.has_area():
		var clamped := Vector2(
			clampf(at.x, bounds.position.x + 0.28, bounds.end.x - 0.28),
			clampf(at.z, bounds.position.y + 0.28, bounds.end.y - 0.28))
		at.x = clamped.x
		at.z = clamped.y
		f.global_position = at
	var fy := floor_height(at)
	f.global_position.y = fy if is_finite(fy) else at.y - 0.03


func landed(blow: Dictionary, form: String, on: Node3D) -> void:
	var who := on as Fighter
	if who == null or who.beaten: return
	if impact_scale != 1.0 and blow.by == player and (is_instance_valid(player.prop) or form == "brick"):
		blow = blow.merged({"energy": blow.energy * impact_scale, "push": blow.push * impact_scale}, true)
	tally.blows += 1
	history.append({"form": form, "on": who, "by": blow.by, "at": now(), "kind": blow.kind, "energy": blow.energy})
	blow_landed.emit(blow, form, who)
	if who.person: who.person.mood("hurt", 0.7)
	var hit: Dictionary = book.hits.get(form, {})
	if turns.active != null and is_same(turns.active.actor, who) and (blow.energy >= SurrenderBears.STAGGER_J or bool(hit.get("interrupts", false))):
		_parried()
	if sparring:
		return
	who.wind -= blow.energy
	who.stays = bool(hit.get("stays", false)) and not bool(blow.get("finish", false))
	_judge(who, blow)
	if who.drops and not hit.has("sends") and not bool(blow.get("finish", false)):
		who.drop(blow.way * blow.push)


func _judge(who: Fighter, blow: Dictionary) -> void:
	var felt := blow
	if who.wind <= 0.0 and who.rounds > 1:
		who.rounds -= 1
		who.wind = who.full_wind
		if not is_instance_valid(who.prop):
			who.guard = str(STYLE_GUARDS.get(style_of(who), "fists"))
			who.stance = who.guard
		felt = blow.merged({"energy": SurrenderBears.FALL_J}, true)
	elif who.wind <= 0.0:
		felt = blow.merged({"energy": maxf(blow.energy, SurrenderBears.SURRENDER_J)}, true)
	who.bears.felt(who, felt, "Chest" if felt.at.y - who.global_position.y > 1.0 else "Hips")


func knocked(on: Node3D, impulse: Vector3, last: bool) -> void:
	var who := on as Fighter
	if who == null: return
	var hard: bool = int(_hit_at.get("tick", -1)) == _tick and (_hit_at.get("at", Vector3.INF) as Vector3).distance_to(who.global_position) < 0.15
	if who.stays and not hard and not last and not who.drops and not who.beaten:
		who.act("rock")
		return
	if sparring:
		who.act("rock")
		return
	if hard: who.wind -= WALL_IMPACT_J
	if last: who.wind = 0.0
	if not who.beaten:
		var push_dir := impulse.normalized() if not impulse.is_zero_approx() else -who.heading()
		_judge(who, Blow.of(who.global_position + Vector3.UP * 1.2, push_dir, SurrenderBears.FALL_J, 0.0, "blunt", {"by": player, "on": who}))
	who.drop(impulse)


func _on_surrendered(who: Fighter) -> void:
	if who.beaten: return
	who.beaten = true
	who.wind = 0.0
	if grab.holding(who) or grab.is_held(who):
		grab.release(self, "beaten")
	drop_prop(who, -who.heading() * 0.6 + Vector3.UP * 1.1)
	if who.person:
		who.person.mood("tired")
		who.person.mood("hurt", 3.0)
	if who == player:
		prompt_changed.emit("clear", null)
		player_down.emit()
		return
	tally.surrenders += 1
	if turns.active != null and is_same(turns.active.actor, who):
		_parried()
	fighter_beaten.emit(who, who.outcome)


func seat_for(who: Fighter) -> Transform3D:
	if who.seat_index < 0:
		var taken := rivals.map(func(g: Fighter): return g.seat_index)
		var best := INF
		for i in seats.size():
			var d2 := seats[i].origin.distance_squared_to(who.global_position)
			if i in taken or d2 >= best: continue
			best = d2
			who.seat_index = i
	return seats[who.seat_index] if who.seat_index >= 0 else who.global_transform


func noise(at: Vector3, loud: float) -> void:
	noise_made.emit(at, loud)


func cue(id: String, at := Vector3.INF) -> void:
	if id == "impact":
		_hit_at = {"tick": _tick, "at": at}
	cue_triggered.emit(id, at)


func kick(at: Vector3, impulse: Vector3, force: float, last: bool) -> void:
	eye.contact(at, impulse, force, last, camera.global_basis if is_instance_valid(camera) else Basis.IDENTITY)


func pulse(weight: float, last: bool) -> void:
	var much := float(settings.get("slow_motion", 0.0))
	if much <= 0.0: return
	_stop = (0.02 + 0.028 * weight) * much
	_slow = 0.5 * much if last else 0.0


func prompt(kind: String, who: Node3D) -> void:
	if kind == "deflected": _parried()
	prompt_changed.emit(kind, who)


func feel(real_dt: float) -> Dictionary:
	return eye.tick(real_dt, float(settings.get("camera_shake", 0.6)), float(settings.get("shockwave", 1.0)) > 0.0)


func _parried() -> void:
	if turns.active != null:
		turns.active.reload = 1.2
		(turns.active.actor as Fighter).next_blow.clear()
	turns.deflected(now())
	prompt_changed.emit("clear", null)


func _set_physics_paused(on: bool) -> void:
	_still = on
	var w := get_world_3d()
	if w != null:
		PhysicsServer3D.space_set_active(w.space, not on)


func _restore_time() -> void:
	_stop = 0.0
	_slow = 0.0
	if _still: _set_physics_paused(false)
	if _previous_scale >= 0.0:
		Engine.time_scale = _previous_scale
		_previous_scale = -1.0


func _step_time_fx(dt: float) -> void:
	if _previous_scale < 0.0:
		if _stop <= 0.0 and _slow <= 0.0: return
		_previous_scale = Engine.time_scale
	var real := dt / maxf(Engine.time_scale, 0.01)
	var stood := _stop > 0.0
	if _stop > 0.0:
		_stop -= real
		Engine.time_scale = minf(_previous_scale, 0.02)
	elif _slow > 0.0:
		_slow -= real
		Engine.time_scale = minf(_previous_scale, 0.32)
	elif _still or Engine.time_scale * 1.5 >= _previous_scale:
		_restore_time()
		return
	else:
		Engine.time_scale *= 1.5
	if stood != _still:
		_set_physics_paused(stood)


func _step_trail(dt: float) -> void:
	if not is_instance_valid(streak) or not is_instance_valid(player) or not book.hits.has(fight.form):
		return
	var clip := "fight/" + fight.form
	if is_instance_valid(player.player) and player.player.current_animation == clip and absf(player.player.current_animation_position - float(book.contact.get(fight.form, 0.0))) < 0.09:
		var ends := _strike_ends(player)
		if ends.size() == 2:
			streak.add(ends[0].lerp(ends[1], 0.6), ends[0].lerp(ends[1], 1.15))
	streak.tick(dt, Color(1.0, 0.92, 0.78, 0.5))


func _strike_ends(f: Fighter) -> Array:
	if is_instance_valid(f.prop) and f.prop.has_method("far"):
		return [f.prop.global_position, f.prop.far()]
	if not book.hits.has(fight.form): return []
	var limb := str(book.hits[fight.form].feel[2])
	var side := "Left" if limb.begins_with("L") else "Right"
	var bones := [side + "LowerLeg", side + "Foot"] if limb.ends_with("Foot") or limb.ends_with("Calf") else ([side + "UpperArm", side + "LowerArm"] if limb.ends_with("Forearm") else [side + "LowerArm", side + "Hand"])
	var out := []
	for b in bones:
		var bi := f.skeleton.find_bone(b)
		if bi >= 0: out.append(f.skeleton.global_transform * f.skeleton.get_bone_global_pose(bi).origin)
	return out

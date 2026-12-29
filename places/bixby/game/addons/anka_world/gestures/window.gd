extends RefCounted
## The window beside whoever drives, and what their near arm does there: on the wheel, on the sill, or held out into the wind.
##
##   var window := Window.new()
##   window.open("res://assets/people/players/pf")       # again after a change of figure. False: no such clips, the window still works
##   window.press()                                      # the window's key: down, or up
##   window.arm(held)                                    # the arm's key, every frame: a tap lays it on the sill or takes it in, held it goes out
##   window.step(dt, speed)
##   car.windows["pane-l"] = window.down
##   figure.step(...)                                    # people/player.gd, "car"
##   window.pose(figure.rig, rim_angle)                  # the other hand stays on the wheel
##   if window.clear(): ride.leave()                     # else window.take_in(), and again when it is
##
## It never lets glass meet an arm: the arm waits inside until the window is open, and the window until the arm is in. `state()` and `restore()` are for saved games.

const Limbs := preload("limbs.gd")

## Seconds for the whole way of the glass.
const TRAVEL := 2.2
## How long a key is held before it means holding the arm out.
const HOLD := 0.38
## How fast an arm goes over, per second, and how softly it sets off and lands.
const PACE := 1.25
const SOFT := 9.0
enum { WHEEL, SILL, WIND }

## 0 shut, 1 all the way down.
var down := 0.0
var wanted := false
## Where the arm is on its way from the wheel (0) over the sill (1) into the wind (2).
var reach := 0.0
var limbs := Limbs.new()
var _rest := WHEEL
var _held := -1.0
var _was_resting := false
var _rate := 0.0
# Where the arm would be if it had no weight.
var _aim := 0.0
var _glass := 0.0
var _time := 0.0
var _wind := 0.0
var _far := 0.0


func open(folder: String) -> bool:
	if limbs.open(folder): return true
	reach = 0.0
	_aim = 0.0
	_rest = WHEEL
	return false


## Which glass sinks beside whoever drives, by the finish in a car's sheet, or "" if none does.
static func pane(sheet: Dictionary) -> String:
	var eye: Array = sheet.get("cabin", {}).get("eye", sheet.get("driver", [-1.0]))
	for finish in sheet.get("finishes", {}):
		var of: Dictionary = sheet.finishes[finish]
		if of.has("travel") and signf(float(of.axis[0])) == -signf(float(eye[0])): return finish
	return ""


## Down, or up again. Whoever shuts it takes the arm in first.
func press() -> void:
	wanted = not wanted
	if not wanted: _rest = WHEEL


## Whether the arm's key is down, every frame. Opens the window first if it is shut.
func arm(held: bool) -> void:
	if held and _held < 0.0:
		_held = 0.0
		_was_resting = _rest != WHEEL
		if limbs.has("sill"):
			_rest = SILL
			wanted = true
	elif not held and _held >= 0.0:
		_rest = WHEEL if _was_resting and _held < HOLD else mini(_rest, SILL)
		_held = -1.0


func take_in() -> void:
	_rest = WHEEL
	_held = -1.0


## Whether the arm is inside, so that the door may open or the hand do something else.
func clear() -> bool: return reach < 0.03


## Whether it lies on the sill or beyond.
func out() -> bool: return reach > 0.9


func step(dt: float, speed := 0.0) -> void:
	if dt <= 0.0: return
	if _held >= 0.0:
		_held += dt
		if _held >= HOLD and _rest == SILL and limbs.has("wind"): _rest = WIND
	# The motor starts and stops softly, and stops at once for an arm.
	var way := 1.0 if wanted else -1.0
	var left := 1.0 - down if wanted else down
	var most := minf(1.0 / TRAVEL, sqrt(maxf(left, 0.0) * 1.6) + 0.02)
	if not wanted and reach > 0.02: most = 0.0
	_glass = move_toward(_glass, way * most, dt * (3.0 if most > 0.0 else 30.0))
	down = clampf(down + _glass * dt, 0.0, 1.0)
	# Up to the first half the arm is still inside the car, and it sets off so that the glass is gone when it gets there.
	var to := float(_rest) if down > 0.985 else minf(float(_rest), 0.45 if down > 0.8 and wanted else 0.0)
	_aim = move_toward(_aim, to, PACE * dt)
	_rate += ((_aim - reach) * SOFT * SOFT - 2.0 * SOFT * _rate) * dt
	reach = clampf(reach + _rate * dt, 0.0, 2.0)
	if absf(to - reach) < 0.0005 and absf(_rate) < 0.01:
		reach = to
		_aim = to
		_rate = 0.0
	# Air lifts a flat hand and lets it go again, slowly, and shakes it a little once it is fast.
	_far = move_toward(_far, smoothstep(2.0, 22.0, absf(speed)), dt * 0.6)
	_time += dt * (0.75 + 0.5 * _far)
	var glide := 0.6 * sin(_time * 1.9) + 0.4 * sin(_time * 3.07 + 1.3)
	var flutter := sin(_time * 21.0) * 0.6 + sin(_time * 33.7) * 0.4
	_wind = lerpf(0.3, 0.55 + 0.4 * glide, _far) + flutter * 0.012 * _far * _far


## Lay the near arm over a figure that drives, after it has taken its pose. `rim` is the angle of the wheel, as player.gd has it.
func pose(rig: Skeleton3D, rim := 0.0) -> void:
	if reach <= 0.0 or not limbs.has("sill") or rig == null: return
	var turn := 0.5 + clampf(rim, -0.75, 0.75) / 1.5
	var wheel := limbs.now(rig, "sill")
	var lift := limbs.at("lift", 0.0, turn)
	var sill := limbs.at("sill", 0.0, turn)
	var wind := limbs.at("wind", _wind, turn) if limbs.has("wind") else sill
	# How much of the way goes on past the sill.
	var on := smoothstep(0.75, 1.25, reach)
	var out := PackedVector4Array()
	out.resize(wheel.size())
	for k in out.size():
		var a := wheel[k]
		var b := Limbs.near(lift[k].normalized(), a)
		var c := Limbs.near(sill[k].normalized(), b)
		var d := Limbs.near(wind[k].normalized(), c)
		# Per half of the way to the sill, and twice that beyond it.
		var through := (c - a) * 0.5
		var past := (d - c) * 0.5 * on
		if reach < 0.5: out[k] = Limbs.ease(a, b, b - a, through, reach * 2.0)
		elif reach < 1.0: out[k] = Limbs.ease(b, c, through, past * 0.5, reach * 2.0 - 1.0)
		else: out[k] = Limbs.ease(c, d, past, Vector4.ZERO, reach - 1.0)
	limbs.lay(rig, "sill", out)
	# The loose sleeve reaches the door before the palm, especially at full
	# lock. Draw the elbow in by up to five degrees during the first lift.
	# -Z in the Rocketbox spine is down and slightly forward in the cabin.
	if reach < 0.5:
		var shoulder := limbs.bones(rig, "lift")[0]
		var pose_ := rig.get_bone_global_pose(shoulder)
		pose_.basis = Basis(Vector3.FORWARD, 0.085 * pow(sin(TAU * reach), 2)) * pose_.basis
		rig.set_bone_global_pose(shoulder, pose_)


func state() -> Dictionary: return {"window": wanted, "arm": mini(_rest, SILL)}


## At once, as it was.
func restore(from: Dictionary) -> void:
	wanted = bool(from.get("window", false))
	down = float(wanted)
	_glass = 0.0
	_rate = 0.0
	_held = -1.0
	_rest = SILL if wanted and int(from.get("arm", 0)) > 0 and limbs.has("sill") else WHEEL
	reach = float(_rest)
	_aim = reach

extends RefCounted
## Keyed gestures for humanoid hands and bodies, played on top of standing or walking so breath, balance and
## steps go on underneath. Written once for a body of 1.8 m and fitted to the arms, shoulders and hips of whoever does it.
##
## A gesture is {"keys": [[seconds, pose], ...]} and may say
##   hold    [from, to]: it goes round between those two moments until it is let go. Equal ones hold one pose
##   lasts   seconds that it is held if nobody says how long
##   to      what its places go with: "chest" (as they are), "head", "hips", "root" (the ground, for somebody else's hand), "table" (the same as far as
##           the table and the mouth above it) or "knees"
##   walk    it goes on while the actor walks (for timed gestures)
##   carries it goes on while the actor walks even when held indefinitely (such as carrying a tray)
##   seat    they sit: the hips go down to whatever is behind them, or to so many metres over the feet if it is a number
##   table   height in metres of the authored table surface, overridden by Controller.table_at when finite
##   wall    they lean against a wall; Controller.wall_at (height) and wall_gap (distance behind) adapt it when finite
##   air     the feet hang
##   pair    two-person specification used by gestures/pair.gd (role, partner, mode, timings, reach height)
##
## A pose has, all of them optional and in metres and radians with +X to the left, +Y up and +Z ahead:
##   L, R        where the middle of the palm is. A key without a hand leaves that arm to the animation
##   Lp, Rp      where the palm looks       La, Ra  where the fingers point       Lt, Rt  where the thumb side looks, in place of the fingers
##   Le, Re      where the elbow points     Lb, Rb  the wrist bent to the palm    Lh, Rh  one of SHAPES in people/wrists.gd
##   hip         the hips moved             lean, twist, side     the back: forward, to the left, onto the left side
##   nod, turn, tilt    the head: down, to the left, onto the left shoulder      sh    both shoulders raised     lf, rf   level places of the ankles

const Wrists := preload("wrists.gd")
const EASE_IN := 0.14
const EASE_OUT := 0.38
const LE := Vector3(0.45, -1.0, -0.35)
const RE := Vector3(-0.45, -1.0, -0.35)
const ZERO := {"hip": Vector3.ZERO, "lean": 0.0, "twist": 0.0, "side": 0.0, "nod": 0.0, "turn": 0.0, "tilt": 0.0, "sh": 0.0, "Lk": 0.0, "Rk": 0.0}
## The body that they were written for: the middle between the shoulders, the head, the hips and the length of an arm to the wrist.
## Where a tray lies between both palms, a little ahead of them, for that body.
const TRAY_AHEAD := 0.03
const WROTE := {"chest": Vector3(0, 1.428, -0.025), "head": Vector3(0, 1.587, 0.008), "hips": 0.895, "arm": 0.557}

static var _known := {}


static func table() -> Dictionary:
	if _known: return _known
	var v := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
	var t := {}
	# --- talking. An open hand that weighs a word, both hands that measure something, and one that throws it away
	t.talk_a = {"walk": true, "keys": [[0.0, {}], [0.34, {"R": v.call(-0.20, 1.17, 0.33), "Rp": v.call(0.62, 0.72, 0.0), "Rh": "open", "nod": -0.03, "twist": 0.05}],
		[0.62, {"R": v.call(-0.22, 1.11, 0.36), "Rp": v.call(0.55, 0.80, 0.0), "Rh": "open", "nod": 0.06, "twist": 0.06}], [0.92, {"R": v.call(-0.23, 1.17, 0.34), "Rp": v.call(0.60, 0.72, 0.1), "Rh": "open", "nod": 0.0}],
		[1.20, {"R": v.call(-0.26, 1.12, 0.35), "Rp": v.call(0.50, 0.82, 0.0), "Rh": "relaxed", "nod": 0.05, "twist": 0.02}], [1.75, {}]]}
	t.talk_b = {"walk": true, "keys": [[0.0, {}], [0.40, {"R": v.call(-0.13, 1.16, 0.33), "L": v.call(0.13, 1.16, 0.33), "Rp": v.call(1, 0.15, 0.0), "Lp": v.call(-1, 0.15, 0.0), "Rh": "relaxed", "Lh": "relaxed", "lean": 0.03}],
		[0.68, {"R": v.call(-0.16, 1.10, 0.35), "L": v.call(0.16, 1.10, 0.35), "Rp": v.call(1, 0.2, 0.0), "Lp": v.call(-1, 0.2, 0.0), "Rh": "open", "Lh": "open", "nod": 0.07, "lean": 0.05}],
		[1.02, {"R": v.call(-0.18, 1.16, 0.33), "L": v.call(0.18, 1.15, 0.33), "Rp": v.call(0.9, 0.35, 0.0), "Lp": v.call(-0.9, 0.35, 0.0), "Rh": "open", "Lh": "open", "nod": -0.02}],
		[1.30, {"R": v.call(-0.20, 1.11, 0.34), "L": v.call(0.20, 1.11, 0.33), "Rp": v.call(0.8, 0.55, 0.0), "Lp": v.call(-0.8, 0.55, 0.0), "Rh": "relaxed", "Lh": "relaxed", "nod": 0.05}], [1.95, {}]]}
	t.talk_c = {"walk": true, "keys": [[0.0, {}], [0.30, {"L": v.call(0.15, 1.18, 0.29), "Lp": v.call(-0.8, 0.1, -0.5), "Lh": "relaxed", "tilt": 0.05}],
		[0.58, {"L": v.call(0.31, 1.13, 0.31), "Lp": v.call(-0.35, 0.85, 0.2), "Lh": "open", "tilt": 0.09, "turn": -0.05, "twist": 0.06}],
		[0.90, {"L": v.call(0.31, 1.10, 0.30), "Lp": v.call(-0.45, 0.80, 0.2), "Lh": "relaxed", "tilt": 0.06}], [1.5, {}]]}
	t.nod = {"walk": true, "keys": [[0.0, {}], [0.20, {"nod": 0.20}], [0.42, {"nod": -0.03}], [0.62, {"nod": 0.14}], [0.95, {}]]}
	t.shake_head = {"walk": true, "keys": [[0.0, {}], [0.20, {"turn": 0.30, "nod": 0.05}], [0.46, {"turn": -0.30, "nod": 0.06}], [0.72, {"turn": 0.22, "nod": 0.06}], [0.96, {"turn": -0.12, "nod": 0.03}], [1.25, {}]]}
	t.shrug = {"keys": [[0.0, {}], [0.36, {"sh": 0.22, "R": v.call(-0.33, 1.13, 0.22), "L": v.call(0.33, 1.13, 0.22), "Rp": v.call(0.25, 0.95, 0.15), "Lp": v.call(-0.25, 0.95, 0.15), "Rh": "open", "Lh": "open", "tilt": 0.14, "nod": -0.04}],
		[0.85, {"sh": 0.20, "R": v.call(-0.34, 1.12, 0.22), "L": v.call(0.34, 1.12, 0.22), "Rp": v.call(0.25, 0.95, 0.15), "Lp": v.call(-0.25, 0.95, 0.15), "Rh": "open", "Lh": "open", "tilt": 0.15}], [1.4, {}]]}
	var points := {"R": v.call(-0.20, 1.40, 0.60), "Rp": v.call(0.45, -0.85, 0.0), "Ra": v.call(0.02, 0.04, 1.0), "Re": v.call(-0.7, -1, 0), "Rh": "point", "twist": 0.10}
	t.point = {"walk": true, "to": "chest", "aims": true, "keys": [[0.0, {}], [0.42, points], [1.15, points], [1.75, {}]]}
	var crossed := {"R": v.call(0.060, 1.175, 0.150), "L": v.call(-0.045, 1.225, 0.195), "Rp": v.call(-0.15, 0.1, -1), "Lp": v.call(0.1, -0.25, -1), "Ra": v.call(1, 0.18, -0.12), "La": v.call(-1, 0.14, -0.22),
		"Re": v.call(-1.0, -1.0, 0.15), "Le": v.call(1.0, -1.0, 0.25), "Rh": "relaxed", "Lh": "relaxed", "lean": -0.03, "sh": 0.02}
	t.arms_crossed = {"hold": [0.6, 0.6], "lasts": 4.0, "keys": [[0.0, {}], [0.6, crossed], [1.1, {}]]}
	var up := {"R": v.call(-0.31, 1.66, 0.17), "L": v.call(0.31, 1.66, 0.17), "Rp": v.call(0.1, 0.1, 1), "Lp": v.call(-0.1, 0.1, 1), "Re": v.call(-1, -0.9, -0.1), "Le": v.call(1, -0.9, -0.1), "Rh": "open", "Lh": "open", "sh": 0.08, "lean": -0.04}
	t.hands_up = {"hold": [0.45, 0.45], "lasts": 2.5, "keys": [[0.0, {}], [0.45, up], [1.0, {}]]}
	var belly := func(lean: float, nod: float) -> Dictionary: return {"R": v.call(-0.03, 1.10, 0.165), "Rp": v.call(0.1, 0.0, -1), "Ra": v.call(1, 0.15, 0.0), "Re": v.call(-1, -0.8, 0.0), "Rh": "relaxed", "lean": lean, "nod": nod, "sh": 0.05}
	t.laugh = {"keys": [[0.0, {}], [0.30, belly.call(-0.10, -0.22)], [0.52, belly.call(0.02, -0.12)], [0.70, belly.call(-0.03, -0.18)], [0.90, belly.call(0.12, 0.02)], [1.08, belly.call(0.07, -0.04)],
		[1.28, belly.call(0.16, 0.08)], [1.46, belly.call(0.10, 0.02)], [1.66, belly.call(0.12, 0.06)], [2.3, {}]]}
	var clap_open := {"L": v.call(0.085, 1.245, 0.30), "R": v.call(-0.085, 1.255, 0.30), "Lp": v.call(-0.92, 0.25, -0.25), "Rp": v.call(0.92, 0.25, -0.25),
		"La": v.call(-0.15, 0.72, 0.68), "Ra": v.call(0.15, 0.72, 0.68), "Le": v.call(0.7, -1.0, -0.2), "Re": v.call(-0.7, -1.0, -0.2), "Lh": "open", "Rh": "open", "sh": 0.02}
	var clap_meet := {"L": v.call(0.008, 1.250, 0.31), "R": v.call(-0.008, 1.255, 0.31), "Lp": v.call(-0.96, 0.20, -0.15), "Rp": v.call(0.96, 0.20, -0.15),
		"La": v.call(0.0, 0.74, 0.67), "Ra": v.call(0.0, 0.74, 0.67), "Le": v.call(0.65, -1.0, -0.2), "Re": v.call(-0.65, -1.0, -0.2), "Lh": "flat", "Rh": "flat", "sh": 0.03}
	t.clap = {"walk": true, "hold": [0.35, 1.71], "lasts": 2.4, "keys": [[0.0, {}], [0.35, clap_open], [0.48, clap_meet.merged({"nod": 0.03})], [0.69, clap_open],
		[0.82, clap_meet.merged({"nod": 0.02})], [1.03, clap_open], [1.16, clap_meet.merged({"nod": 0.03})], [1.37, clap_open], [1.50, clap_meet.merged({"nod": 0.02})], [1.71, clap_open], [2.15, {}]]}
	# --- two people. Written for 1.05 m apart as one-person fallback; gestures/pair.gd solves the live meeting point for any pair
	var knock := {"R": v.call(-0.06, 1.24, 0.485), "Rp": v.call(0.45, -0.9, 0.0), "Ra": v.call(0.10, 0.0, 1), "Rh": "fist", "Re": v.call(-0.8, -1, 0.0), "twist": 0.12, "lean": 0.04}
	t.fist_bump = {"to": "root", "pair": {"mode": "contact", "partner": "fist_bump", "duration": 1.20, "wind": 0.30, "meet": 0.52, "hold": 0.66, "drop": 0.12, "shape_a": "fist", "shape_b": "fist", "palm": "down"},
		"keys": [[0.0, {}], [0.34, {"R": v.call(-0.16, 1.20, 0.30), "Rp": v.call(0.55, -0.8, 0.0), "Ra": v.call(0.10, 0.1, 1), "Rh": "fist"}], [0.52, knock], [0.66, knock], [1.2, {}]]}
	var shaken := func(y: float) -> Dictionary: return {"R": v.call(-0.015, y, 0.505), "Rp": v.call(1, 0.05, 0.05), "Ra": v.call(0.12, 0.02, 1), "Rh": "wide", "Re": v.call(-0.6, -1, -0.1), "twist": 0.14, "lean": 0.06}
	t.handshake = {"to": "root", "pair": {"mode": "contact", "partner": "handshake", "duration": 2.20, "meet": 0.50, "hold": 1.60, "drop": 0.24, "shake": 0.032, "shakes": 3, "shape_a": "wide", "shape_b": "wide", "clasp_a": "grip", "clasp_b": "grip", "palm": "clasp"},
		"keys": [[0.0, {}], [0.5, shaken.call(1.04)], [0.72, shaken.call(1.075)], [0.94, shaken.call(1.02)], [1.16, shaken.call(1.07)], [1.38, shaken.call(1.03)], [1.6, shaken.call(1.045)], [2.2, {}]]}
	var gives := {"R": v.call(-0.09, 1.14, 0.50), "Rp": v.call(0.62, 0.75, 0.0), "Rh": "pinch", "Re": v.call(-0.5, -1, -0.1), "twist": 0.12, "lean": 0.05}
	t.give = {"to": "root", "pair": {"mode": "transfer", "partner": "take", "duration": 1.60, "meet": 0.52, "transfer": 0.68, "hold": 0.88, "drop": 0.20, "shape_a": "pinch", "shape_b": "open", "after_a": "open", "after_b": "pinch", "palm": "offer"},
		"keys": [[0.0, {}], [0.55, gives], [1.05, gives], [1.6, {}]]}
	t.take = {"to": "root", "pair": {"mode": "transfer", "partner": "give", "role": "receiver", "duration": 1.60, "meet": 0.52, "transfer": 0.68, "hold": 0.88, "drop": 0.20, "shape_a": "pinch", "shape_b": "open", "after_a": "open", "after_b": "pinch", "palm": "offer"},
		"keys": [[0.0, {}], [0.50, {"R": v.call(-0.09, 1.13, 0.51), "Rp": v.call(0.95, 0.30, 0.0), "Rh": "open", "Re": v.call(-0.6, -1, -0.1), "twist": 0.12, "lean": 0.05}],
		[0.72, {"R": v.call(-0.09, 1.14, 0.51), "Rp": v.call(0.95, 0.30, 0.0), "Rh": "pinch", "Re": v.call(-0.6, -1, -0.1), "twist": 0.12, "lean": 0.05}], [1.05, {"R": v.call(-0.13, 1.16, 0.28), "Rp": v.call(0.8, 0.3, -0.4), "Rh": "pinch", "nod": 0.12}], [1.6, {}]]}
	t.toss = {"to": "root", "pair": {"mode": "throw", "partner": "catch", "wind": 0.28, "release": 0.48, "follow": 0.64, "end_a": 1.15, "cushion": 0.24, "retract_b": 0.52, "shape_a": "grip", "after_a": "open", "shape_b": "open", "after_b": "grip"},
		"keys": [[0.0, {}], [0.30, {"R": v.call(-0.27, 0.90, -0.10), "Rp": v.call(0.35, 0.2, 1), "Rh": "grip", "Re": v.call(-0.4, -0.4, -1), "lean": 0.08, "twist": -0.10}],
		[0.50, {"R": v.call(-0.20, 1.12, 0.44), "Rp": v.call(0.45, 0.85, 0.15), "Rh": "open", "Re": v.call(-0.4, -1, -0.2), "lean": 0.04, "twist": 0.12}],
		[0.64, {"R": v.call(-0.17, 1.33, 0.46), "Rp": v.call(0.5, 0.65, -0.35), "Rh": "open", "Re": v.call(-0.5, -1, 0), "twist": 0.14}], [1.15, {}]]}
	t["catch"] = {"to": "root", "pair": {"mode": "throw", "partner": "toss", "role": "receiver", "wind": 0.28, "release": 0.48, "follow": 0.64, "end_a": 1.15, "cushion": 0.24, "retract_b": 0.52, "shape_a": "grip", "after_a": "open", "shape_b": "open", "after_b": "grip"},
		"keys": [[0.0, {}], [0.28, {"R": v.call(-0.11, 1.38, 0.44), "Rp": v.call(0.35, 0.25, 1), "Rh": "open", "Re": v.call(-0.7, -1, 0.0), "nod": -0.06}],
		[0.38, {"R": v.call(-0.11, 1.36, 0.42), "Rp": v.call(0.35, 0.25, 1), "Rh": "grip", "Re": v.call(-0.7, -1, 0.0)}], [0.66, {"R": v.call(-0.15, 1.12, 0.28), "Rp": v.call(0.75, 0.55, 0.0), "Rh": "grip", "nod": 0.14}], [1.25, {}]]}
	# --- things
	var reads := {"R": v.call(-0.07, 1.235, 0.32), "Rp": v.call(0.30, 0.50, -0.80), "Ra": v.call(0.30, 0.80, 0.52), "Rh": "phone", "nod": 0.30, "lean": 0.03}
	# The fingers look inwards as the forearms do. Straight ahead is more than a wrist has to the side, and then they hang down from the tray.
	var tray := {"R": v.call(-0.125, 1.10, 0.345), "L": v.call(0.125, 1.10, 0.345), "Rp": Vector3.UP, "Lp": Vector3.UP, "Ra": v.call(0.70, -0.32, 1.0), "La": v.call(-0.70, -0.32, 1.0), "Rh": "flat", "Lh": "flat"}
	t.tray = {"carries": true, "hold": [0.35, 0.35], "keys": [[0.0, {}], [0.35, tray], [0.75, {}]]}
	t.hold_phone = {"walk": true, "hold": [0.5, 3.1], "lasts": 5.0, "keys": [[0.0, {}], [0.5, reads], [1.5, reads.merged({"nod": 0.32, "R": v.call(-0.07, 1.23, 0.32)}, true)], [3.1, reads], [3.6, {}]]}
	var calls := {"R": v.call(-0.108, 1.640, 0.035), "Rp": v.call(1, 0.0, 0.10), "Ra": v.call(0.05, 0.85, -0.45), "Re": v.call(-0.65, -1, 0.35), "Rh": "phone", "tilt": -0.07}
	t.phone_call = {"walk": true, "to": "head", "hold": [0.55, 4.0], "lasts": 5.0, "keys": [[0.0, {}], [0.55, calls], [1.7, calls.merged({"nod": 0.06}, true)], [2.8, calls.merged({"turn": 0.08}, true)], [4.0, calls], [4.5, {}]]}
	# --- whole body
	var sits := {"R": v.call(-0.130, 0.578, 0.045), "L": v.call(0.130, 0.578, 0.045), "Rp": v.call(0.25, -1, 0.0), "Lp": v.call(-0.25, -1, 0.0), "Re": v.call(-1, -0.5, -0.4), "Le": v.call(1, -0.5, -0.4), "Rh": "relaxed", "Lh": "relaxed",
		"hip": v.call(0, 0, -0.30), "lean": 0.42, "nod": -0.12, "lf": v.call(0.14, -1, 0.16), "rf": v.call(-0.13, -1, 0.10)}
	t.sit_kerb = {"to": "knees", "seat": true, "hold": [0.9, 4.9], "lasts": 6.0, "keys": [[0.0, {}], [0.9, sits], [2.9, sits.merged({"lean": 0.38, "nod": -0.05}, true)], [4.9, sits], [5.7, {}]]}
	var rests := {"R": v.call(-0.125, 0.575, 0.030), "L": v.call(0.125, 0.575, 0.030), "Rp": v.call(0.25, -1, 0.0), "Lp": v.call(-0.25, -1, 0.0), "Re": v.call(-1, -0.5, -0.4), "Le": v.call(1, -0.5, -0.4), "Rh": "relaxed", "Lh": "relaxed"}
	var stool := {"lean": 0.24, "lf": v.call(0.15, -1, 0.34), "rf": v.call(-0.15, -1, 0.34)}
	var chair := {"lean": 0.07, "lf": v.call(0.12, -1, 0.42), "rf": v.call(-0.12, -1, 0.42)}
	var round_ := func(seconds: float, shares: Array) -> Array: return [[0.0, {}]] + shares.map(func(row): return [1.0 + row[0] * seconds, row[1]]) + [[1.8 + seconds * float(shares[-1][0]), {}]]
	t.stool = {"to": "knees", "seat": 0.225, "hold": [1.0, 7.0], "keys": round_.call(6.0, [[0.0, stool.merged(rests)], [0.4, stool.merged(rests).merged({"nod": 0.05, "lean": 0.21}, true)], [1.0, stool.merged(rests)]])}
	t.chair = {"to": "knees", "seat": 0.405, "hold": [1.0, 7.0], "keys": round_.call(6.0, [[0.0, chair.merged(rests)], [0.4, chair.merged(rests).merged({"nod": 0.05, "lean": 0.05}, true)], [1.0, chair.merged(rests)]])}
	t.lean = {"wall": true, "hold": [0.8, 4.8], "lasts": 5.0, "keys": [[0.0, {}], [0.8, crossed.merged({"hip": v.call(0, -0.035, -0.06), "lean": -0.15, "nod": 0.10, "lf": v.call(0.10, -1, 0.20), "rf": v.call(-0.13, -1, 0.10)}, true)],
		[2.8, crossed.merged({"hip": v.call(0, -0.035, -0.06), "lean": -0.14, "nod": 0.05, "lf": v.call(0.10, -1, 0.20), "rf": v.call(-0.13, -1, 0.10)}, true)], [4.8, crossed.merged({"hip": v.call(0, -0.035, -0.06), "lean": -0.15, "nod": 0.10, "lf": v.call(0.10, -1, 0.20), "rf": v.call(-0.13, -1, 0.10)}, true)], [5.4, {}]]}
	var waves := func(x: float, tip: float) -> Dictionary: return {"R": v.call(-0.34 + x, 1.70 - absf(x) * 0.15, 0.17), "Rp": v.call(0.1, 0.05, 1), "Ra": v.call(tip, 1, 0.05), "Re": v.call(-0.75, -1, -0.05), "Rh": "open", "sh": 0.03, "tilt": 0.04}
	t.wave = {"walk": true, "keys": [[0.0, {}], [0.40, waves.call(-0.05, -0.25)], [0.62, waves.call(0.06, 0.28)], [0.84, waves.call(-0.06, -0.28)], [1.06, waves.call(0.06, 0.28)], [1.28, waves.call(-0.06, -0.28)], [1.50, waves.call(0.03, 0.15)], [2.05, {}]]}
	for id in t: _ready_to_play(t[id])
	_known = t
	return t


## Registers game-specific gestures into the table. Warns and keeps the existing entry if an id already exists.
static func add(rows: Dictionary) -> void:
	var t := table()
	for id: String in rows:
		if t.has(id):
			push_warning("Gesture already exists: " + id)
			continue
		var one: Dictionary = (rows[id] as Dictionary).duplicate(true)
		_ready_to_play(one)
		t[id] = one


# A hand that a key leaves out keeps the place of the nearest key that has it, with no weight. So it goes straight there and straight back.
static func _ready_to_play(one: Dictionary) -> void:
	for s in ["L", "R"]:
		var low: String = s.to_lower()
		var used: Array = one.keys.filter(func(k): return k[1].has(s))
		var stood: Array = one.keys.filter(func(k): return k[1].has(low + "f"))
		for key in one.keys:
			if not used.is_empty():
				key[1][s + "w"] = 1.0 if key[1].has(s) else 0.0
				var from: Dictionary = key[1]
				if not from.has(s):
					var best: Array = used[0]
					for k in used: if absf(k[0] - key[0]) < absf(best[0] - key[0]): best = k
					from = best[1]
				for part in ["", "p", "a", "t", "e", "b", "h"]:
					if from.has(s + part): key[1][s + part] = from[s + part]
				if not key[1].has(s + "e"): key[1][s + "e"] = LE if s == "L" else RE
				if not key[1].has(s + "b"): key[1][s + "b"] = 0.0
			if not stood.is_empty() and not key[1].has(low + "f"): key[1][low + "fw"] = 0.0
			elif not stood.is_empty(): key[1][low + "fw"] = 1.0
		if not stood.is_empty():
			for key in one.keys: if not key[1].has(low + "f"): key[1][low + "f"] = stood[0][1][low + "f"]


## The pose at `t`, smooth through the keys and still where it turns back.
static func pose(one: Dictionary, t: float) -> Dictionary:
	var keys: Array = one.keys
	var i := 0
	while i < keys.size() - 2 and t > keys[i + 1][0]: i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var span: float = b[0] - a[0]
	var u := clampf((t - a[0]) / span, 0.0, 1.0)
	var before: Array = keys[maxi(0, i - 1)]
	var after: Array = keys[mini(keys.size() - 1, i + 2)]
	var out := {}
	var names := {}
	names.merge(a[1])
	names.merge(b[1])
	for key: String in names:
		var usual = ZERO.get(key, names[key])
		var x = a[1].get(key, usual)
		if x is String:
			# The fingers change over between two keys.
			var to: String = b[1].get(key, x)
			out[key] = Wrists.between(Wrists.SHAPES[x], Wrists.SHAPES[to], smoothstep(0.15, 0.85, u))
			continue
		var y = b[1].get(key, usual)
		if x == y:
			out[key] = x
			continue
		var slope = (y - x) / span
		var left = (x - before[1].get(key, usual)) / maxf(0.001, a[0] - before[0])
		var right = (after[1].get(key, usual) - y) / maxf(0.001, after[0] - b[0])
		out[key] = lerp(x, y, smoothstep(0.0, 1.0, u)) + (_tangent(left, slope) * (1.0 - u) - _tangent(slope, right) * u) * (span * u * (1.0 - u))
	return out


static func _slope(a: float, b: float) -> float: return 2.0 * a * b / (a + b) if a * b > 0.0 else 0.0


static func _tangent(a: Variant, b: Variant) -> Variant:
	if a is Vector3: return Vector3(_slope(a.x, b.x), _slope(a.y, b.y), _slope(a.z, b.z))
	return _slope(a, b)


# --- one that is being played

class Play:
	var id := ""
	var one := {}
	var t := 0.0
	var weight := 0.0
	var left := 0.0
	var ends := false
	## How fast and how large, so that the same words of the hands never look the same twice.
	var rate := 1.0
	var much := 1.0
	## Seconds that it goes round for, INF until told otherwise.
	func step(dt: float) -> void:
		left -= dt
		dt *= rate
		if one.has("hold"):
			if not ends and left <= 0.0: ends = true
			t += dt
			if t > one.hold[1] and not ends: t = one.hold[0] + fposmod(t - one.hold[0], maxf(one.hold[1] - one.hold[0], 0.0001)) if one.hold[1] > one.hold[0] else one.hold[1]
			elif ends: t = minf(t, one.hold[1])
		else:
			t += dt
			if t >= one.keys[-1][0]: ends = true
		var to := 0.0 if ends else 1.0
		weight = move_toward(weight, to, dt / (EASE_OUT if ends else EASE_IN))

	func share() -> float: return smoothstep(0.0, 1.0, weight) * much


static func play(id: String, seconds := 0.0) -> Play:
	var one: Dictionary = table().get(id, {})
	if not one: return null
	var out := Play.new()
	out.id = id
	out.one = one
	out.left = seconds if seconds > 0.0 else float(one.get("lasts", INF))
	return out


## How long it takes as written, or as long as it is usually held.
static func length(id: String) -> float:
	var one: Dictionary = table()[id]
	return one.get("lasts", one.keys[-1][0])

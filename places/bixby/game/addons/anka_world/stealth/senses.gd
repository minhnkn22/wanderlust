extends RefCounted
## Pure sight, hearing, and frame-rate independent noticing maths.
## Metres, seconds, radians, Y up, forward is -Z. No scene nodes, no game names.

const Acoustics := preload("../audio/acoustics.gd")

const RANGE := 52.0
const NARROW := 0.82 # cosine of ~35 deg, looking straight at things
const WIDE := 0.12 # cosine of ~83 deg, corner of the eye
const CLOSE_RADIUS := 1.3
const DARK_FLOOR := 0.14
const CROUCH_SCALE := 0.62
const STILL_SCALE := 0.80
const SPRINT_SCALE := 1.25
const ALERT_BONUS := 0.25
const WALL_ATTENUATION := Acoustics.WALL_ATTENUATION
const RAIN_ATTENUATION := 0.40
const SPEED_OF_SOUND := 340.0

const SURFACES := {
	"stone": 1.0,
	"asphalt": 1.0,
	"tile": 1.35,
	"gravel": 1.30,
	"wood": 1.25,
	"earth": 0.75,
	"grass": 0.70,
	"water": 1.50,
	"carpet": 0.55,
	"straw": 0.60,
}


## Interpret a game ray callback result: true or empty Dictionary means clear.
## Shared with audio/acoustics.gd so guard ears and player ears agree on walls.
static func is_clear(ray_result: Variant) -> bool:
	return Acoustics.is_clear(ray_result)


## How well someone at `eye` looking along `forward` makes out a point at `target`:
## 0 not at all, 1 plainly. Does not test walls; use `see()` to include a game ray.
static func sight(eye: Vector3, forward: Vector3, target: Vector3, light := 1.0,
		crouched := false, speed := 0.0, alert := 0.0, cfg := {}) -> float:
	var dx: float = target.x - eye.x
	var dy: float = target.y - eye.y
	var dz: float = target.z - eye.z
	var far2: float = dx * dx + dy * dy + dz * dz
	var close_r: float = CLOSE_RADIUS if cfg.is_empty() else float(cfg.get("close_radius", CLOSE_RADIUS))
	if far2 < close_r * close_r:
		if far2 <= 1e-12:
			return 1.0
		var far_close: float = sqrt(far2)
		var fwd_len: float = forward.length()
		if fwd_len <= 1e-6:
			return 0.0
		var dot_close: float = (dx * forward.x + dy * forward.y + dz * forward.z) / (far_close * fwd_len)
		return 1.0 if dot_close > -0.15 else 0.0
	var base_range: float = RANGE if cfg.is_empty() else float(cfg.get("range", RANGE))
	var dark_floor: float = DARK_FLOOR if cfg.is_empty() else float(cfg.get("dark_floor", DARK_FLOOR))
	var crouch_scale: float = CROUCH_SCALE if cfg.is_empty() else float(cfg.get("crouch_scale", CROUCH_SCALE))
	var alert_bonus: float = ALERT_BONUS if cfg.is_empty() else float(cfg.get("alert_bonus", ALERT_BONUS))
	var reach: float = base_range * lerpf(dark_floor, 1.0, clampf(light, 0.0, 1.0))
	if crouched:
		reach *= crouch_scale
	reach *= 1.0 + alert_bonus * maxf(0.0, alert)
	if speed < 0.3:
		reach *= STILL_SCALE if cfg.is_empty() else float(cfg.get("still_scale", STILL_SCALE))
	elif speed > 4.0:
		reach *= SPRINT_SCALE if cfg.is_empty() else float(cfg.get("sprint_scale", SPRINT_SCALE))
	if reach <= 0.0 or far2 >= reach * reach:
		return 0.0
	var flat_len2: float = dx * dx + dz * dz
	var fwd_len2: float = forward.x * forward.x + forward.z * forward.z
	if flat_len2 <= 1e-12 or fwd_len2 <= 1e-12:
		return 0.0
	var straight: float = (dx * forward.x + dz * forward.z) / sqrt(flat_len2 * fwd_len2)
	var wide: float = WIDE if cfg.is_empty() else float(cfg.get("wide", WIDE))
	if straight < wide:
		return 0.0
	var narrow: float = NARROW if cfg.is_empty() else float(cfg.get("narrow", NARROW))
	var angle: float = 1.0 if straight >= narrow else remap(straight, wide, narrow, 0.12, 0.8)
	return clampf(pow(1.0 - sqrt(far2) / reach, 1.15) * angle, 0.0, 1.0)


## Sight combined with cover through a game-supplied ray callback.
## `targets` may be a single Vector3 or an Array of Vector3 body sample points
## (e.g. head, chest, knees) for partial cover. Blocked rays always return 0.
static func see(eye: Vector3, forward: Vector3, targets: Variant, ray := Callable(),
		light := 1.0, crouched := false, speed := 0.0, alert := 0.0, cfg := {}) -> float:
	if targets is Vector3:
		var q := sight(eye, forward, targets, light, crouched, speed, alert, cfg)
		if q <= 0.0:
			return 0.0
		if ray.is_valid() and not is_clear(ray.call(eye, targets)):
			return 0.0
		return q
	if targets is Array or targets is PackedVector3Array:
		var count: int = targets.size()
		if count == 0:
			return 0.0
		var best := 0.0
		var exposed := 0
		for pt in targets:
			if not (pt is Vector3):
				continue
			var q := sight(eye, forward, pt, light, crouched, speed, alert, cfg)
			if q <= 0.0:
				continue
			if ray.is_valid() and not is_clear(ray.call(eye, pt)):
				continue
			exposed += 1
			if q > best:
				best = q
		if exposed == 0:
			return 0.0
		return best * (float(exposed) / float(count))
	return 0.0


## How clearly a sound carrying `loud` metres in open dry air is heard, 0 to 1.
static func heard(ear: Vector3, at: Vector3, loud: float, walls := false, rain := 0.0, cfg := {}) -> float:
	if loud <= 0.0:
		return 0.0
	var wall_k: float = float(cfg.get("wall_attenuation", WALL_ATTENUATION))
	var rain_k: float = float(cfg.get("rain_attenuation", RAIN_ATTENUATION))
	var reach: float = maxf(loud * (wall_k if walls else 1.0) * (1.0 - rain_k * clampf(rain, 0.0, 1.0)), 0.01)
	var d2: float = ear.distance_squared_to(at)
	if d2 >= reach * reach:
		return 0.0
	return clampf(1.0 - sqrt(d2) / reach, 0.0, 1.0)


## Hearing with automatic wall test via a game ray callback.
## Uses audio/acoustics.gd's shared wall blockage/reach law; pass `acoustics.occlusion_cfg()`
## in `cfg` to share multi-ray opening/partial-cover probes with the player's ear.
static func hear_ray(ear: Vector3, at: Vector3, loud: float, ray := Callable(),
		rain := 0.0, cfg := {}) -> float:
	if loud <= 0.0:
		return 0.0
	var rain_k: float = float(cfg.get("rain_attenuation", RAIN_ATTENUATION))
	var open_reach: float = maxf(loud * (1.0 - rain_k * clampf(rain, 0.0, 1.0)), 0.01)
	if ear.distance_squared_to(at) >= open_reach * open_reach:
		return 0.0
	var occlusion := 0.0
	if ray.is_valid():
		var probes: int = int(cfg.get("occlusion_probes", 0))
		if probes > 0:
			occlusion = float(Acoustics.probe_occlusion(ear, at, ray, probes, cfg).occlusion)
		else:
			occlusion = Acoustics.ray_blockage(ray.call(ear, at))
	var wall_k: float = float(cfg.get("wall_attenuation", WALL_ATTENUATION))
	var reach: float = maxf(open_reach * Acoustics.wall_reach_factor(occlusion, wall_k), 0.01)
	var d2: float = ear.distance_squared_to(at)
	if d2 >= reach * reach:
		return 0.0
	return clampf(1.0 - sqrt(d2) / reach, 0.0, 1.0)


## How far a footstep carries in metres given surface, movement speed, and posture.
static func step_loudness(surface: String, speed: float, crouched := false, cfg := {}) -> float:
	if speed <= 0.05:
		return 0.0
	var base: float
	if crouched:
		base = float(cfg.get("step_crouch", 1.6))
	elif speed > 4.2:
		base = float(cfg.get("step_sprint", 15.0))
	elif speed > 1.9:
		base = float(cfg.get("step_jog", 5.5))
	else:
		base = float(cfg.get("step_walk", 3.0))
	var table: Dictionary = cfg.get("surfaces", SURFACES)
	var factor: float = float(table.get(surface, SURFACES.get(surface, 1.0)))
	return base * factor


## Propagation delay of a sound through air in seconds.
## Uses audio/acoustics.gd's shared speed-of-sound formula when `temperature_c` is given in `cfg`.
static func sound_delay(ear: Vector3, at: Vector3, cfg := {}) -> float:
	if cfg.has("temperature_c"):
		return Acoustics.travel_time(ear, at, float(cfg.temperature_c), 0.0, 0.0, float(cfg.get("humidity", 0.0)))
	var c: float = maxf(1.0, float(cfg.get("speed_of_sound", SPEED_OF_SOUND)))
	return Acoustics.travel_time(ear, at, Acoustics.DEFAULT_TEMPERATURE_C, 0.0, c)


## Where a listener believes a sound came from: closer to truth when near.
static func guess(ear: Vector3, at: Vector3, spread: float, rng: RandomNumberGenerator) -> Vector3:
	if spread <= 0.0:
		return at
	var off: float = ear.distance_to(at) * spread
	return at + Vector3(rng.randf_range(-off, off), 0.0, rng.randf_range(-off, off))


## Gradual noticing and forgetting over `dt`, independent of frame rate.
## When `gain_rate > threshold`: rises linearly toward `ceiling` (or decays down
## to `ceiling` if already above it). Otherwise forgets at `decay_rate` per second
## (linear by default, or exponential when `exponential = true`).
static func advance(meter: float, dt: float, gain_rate: float, ceiling := 1.0,
		decay_rate := 0.14, threshold := 0.03, exponential := false) -> float:
	var m := clampf(meter, 0.0, 1.0)
	if dt <= 0.0:
		return m
	var cap := clampf(ceiling, 0.0, 1.0)
	if gain_rate > threshold:
		if m < cap:
			return minf(cap, m + gain_rate * dt)
		if m > cap:
			if exponential:
				var next := cap + (m - cap) * exp(-maxf(0.0, decay_rate) * dt)
				return cap if next - cap < 1e-4 else next
			return maxf(cap, m - maxf(0.0, decay_rate) * dt)
		return m
	if exponential:
		var next := m * exp(-maxf(0.0, decay_rate) * dt)
		return 0.0 if next < 1e-4 else next
	return maxf(0.0, m - maxf(0.0, decay_rate) * dt)

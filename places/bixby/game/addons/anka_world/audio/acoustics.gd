extends RefCounted
## Optional spatial acoustics for audio/voices.gd, audio/bed.gd and audio/place_sound.gd.
## Completely off until a game creates an instance, sets `ray` and attaches it.
## Metres, seconds, Celsius, dB(A) at 1 m, Y up, forward is -Z. No scene nodes, no game names.
##
##   var acoustics := Acoustics.new()
##   acoustics.ray = my_wall_ray              # func(from: Vector3, to: Vector3) -> bool or Dictionary
##   acoustics.setup()
##   voices.acoustics = acoustics
##   acoustics.sync(dt, ear_position)         # once per frame
##
## What Godot already does natively (used here rather than reimplemented):
## - AudioStreamPlayer3D stereo panning (`panning_strength`) and Doppler (`doppler_tracking`).
## - AudioEffectReverb, AudioEffectLowPassFilter, AudioEffectAmplify on AudioServer buses.
## - Area3D reverb bus routing (`configure_reverb_area` wires Godot's own Area3D reverb zones).
## Note: AudioStreamPlayer3D's native `attenuation_filter_cutoff_hz` only filters when its own
## distance attenuation model is active, and is bypassed under ATTENUATION_DISABLED (which
## voices.gd and bank.gd use for dB(A) dynamic-range compression). Therefore wall dullness uses
## graduated low-pass filter buses routed into the shared reverb bus.

const Bank := preload("bank.gd")
const Outdoors := preload("outdoors.gd")

## Reference air temperature in Celsius (ISA sea-level standard -> 340.29 m/s).
const DEFAULT_TEMPERATURE_C := 15.0
## Linear hearing reach factor through a solid wall (shared with stealth/senses.gd).
const WALL_ATTENUATION := 0.55
## Default dB(A) level reduction behind a fully solid wall for player audio.
const WALL_LOSS_DB := 12.0
## Open and fully occluded filter cutoff frequencies (Hz).
const CUTOFF_OPEN_HZ := 20500.0
const CUTOFF_CLOSED_HZ := 650.0
## Sounds nearer than this (m) play immediately without propagation delay.
const DELAY_MIN_DISTANCE := 25.0

const AIR_BUS := &"AcousticsAir"
const BAND_PREFIX := "AcousticsOcc"
const BAND_CUTOFFS: Array[float] = [20500.0, 8500.0, 3600.0, 1500.0, 650.0]
const BAND_THRESHOLDS: Array[float] = [0.125, 0.375, 0.625, 0.85]
const BAND_HYSTERESIS := 0.04

## Five blended acoustic space presets (estimates tuned for speech and outdoor clarity).
const SPACES := {
	"field": {"room_size": 0.15, "damping": 0.90, "wet": 0.00, "predelay_msec": 45.0, "predelay_feedback": 0.00, "spread": 0.50, "hipass": 0.15},
	"yard": {"room_size": 0.48, "damping": 0.58, "wet": 0.09, "predelay_msec": 42.0, "predelay_feedback": 0.06, "spread": 0.85, "hipass": 0.14},
	"street": {"room_size": 0.42, "damping": 0.48, "wet": 0.15, "predelay_msec": 28.0, "predelay_feedback": 0.10, "spread": 0.75, "hipass": 0.14},
	"arcade": {"room_size": 0.56, "damping": 0.38, "wet": 0.21, "predelay_msec": 24.0, "predelay_feedback": 0.14, "spread": 0.85, "hipass": 0.12},
	"room": {"room_size": 0.45, "damping": 0.45, "wet": 0.24, "predelay_msec": 20.0, "predelay_feedback": 0.12, "spread": 0.90, "hipass": 0.12},
}

## Acoustic reflectivity estimates (0 = soft/absorptive, 1 = hard/reflective).
const SURFACE_HARDNESS := {
	"stone": 0.92,
	"concrete": 0.90,
	"brick": 0.86,
	"tile": 0.94,
	"metal": 0.95,
	"steel": 0.95,
	"glass": 0.88,
	"asphalt": 0.82,
	"plaster": 0.80,
	"water": 0.85,
	"wood": 0.55,
	"gravel": 0.50,
	"earth": 0.35,
	"sand": 0.30,
	"grass": 0.20,
	"foliage": 0.15,
	"carpet": 0.15,
	"straw": 0.20,
	"cloth": 0.12,
}

const _PROBE_COUNT := 9 # 8 horizontal directions + 1 straight up

# ------------------------------------------------------------------ settings

## Master switch on this acoustics instance.
var enabled := true
## Game wall ray callback: func(from: Vector3, to: Vector3) -> bool or Dictionary.
## `true` or empty Dictionary means clear; `false` or non-empty Dictionary means hit.
## Optional hit keys: "position" (Vector3), "transmission" (0..1), "block" (0..1),
## "hardness" (0..1), "material"/"surface" (String).
var ray := Callable()

## Speed-of-sound air properties.
var temperature_c := DEFAULT_TEMPERATURE_C
var humidity := 0.0
var hpa := 1013.25
var delay_enabled := true
var delay_min_distance := DELAY_MIN_DISTANCE

## Wall occlusion settings.
var occlusion_enabled := true
var wall_loss_db := WALL_LOSS_DB
var cutoff_open_hz := CUTOFF_OPEN_HZ
var cutoff_closed_hz := CUTOFF_CLOSED_HZ
var occlusion_rate := 8.0
## Total occlusion rays permitted per sync() frame across all active voices.
var ray_budget := 16
var max_rays_per_voice := 6
## Minimum seconds between re-probing the same voice while sharing the budget.
var occlusion_interval := 0.05
## Metres to stop a wall ray short of the source (0.0 matches stealth/senses.gd).
var ray_inset := 0.0

## Environment echo / reverb settings.
var reverb_enabled := true
## Set false if the game uses Godot Area3D reverb buses exclusively.
var probe_reverb := true
var reverb_range := 32.0
var ceiling_range := 22.0
var reverb_probe_interval := 0.06
var reverb_rate := 1.2
var reverb_predelay_slew := 12.0
var default_hardness := 0.7

## Close blast ducking and dullness. Set false (comfort) to disable completely.
var blast_effect := true: set = set_blast_effect
var blast_threshold_db := 96.0
var blast_max_duck_db := 14.0
var blast_min_cutoff_hz := 900.0
var blast_decay_rate := 1.6

## Web export settings. In Godot web exports, Sample playback bypasses bus effects.
## When `web_use_stream` is false, Acoustics degrades quietly to delay + level attenuation +
## voice-level blast ducking. Set true if your web export opts into Stream playback.
var web_use_stream := false
## Testing override to force web Sample-mode degradation on desktop/headless.
var force_web_sample := false

## Buses routed through occlusion bands into `air_bus`. Other buses (e.g. Interface, Music) stay untouched.
var spatial_buses: Array[StringName] = [&"Master", AIR_BUS]
var air_bus := AIR_BUS
var master_bus := &"Master"

# ------------------------------------------------------------------ live state

var ear := Vector3.ZERO
var openness := 1.0
var overhead := 0.0
var ceiling_height := 22.0
var hardness := 0.7
var weights := {"field": 1.0, "yard": 0.0, "street": 0.0, "arcade": 0.0, "room": 0.0}
var reverb_state := {
	"room_size": 0.15, "damping": 0.90, "wet": 0.0,
	"predelay_msec": 45.0, "predelay_feedback": 0.0, "spread": 0.50, "hipass": 0.15,
}
var stun := 0.0
var duck_db := 0.0
var blast_cutoff_hz := CUTOFF_OPEN_HZ
var last_rays_used := 0
var last_reverb_rays := 0

## Room-aware indoor/outdoor muffling (off with zero cost until add_rooms/add_building is called).
var room_loss_db := 0.0
var room_opening := 1.0
var room_loss_rate := 40.0
var muffle_outdoors_bus := true
var _muffled_outdoors := false
var current_room := {}

# ------------------------------------------------------------------ internals

var _clock := 0.0
var _synced := false
var _setup_done := false
var _air_idx := -1
var _band_names: Array[StringName] = []
var _reverb: AudioEffectReverb
var _blast_filter: AudioEffectLowPassFilter
var _blast_amp: AudioEffectAmplify
var _external_ducks := {} # StringName -> AudioEffectAmplify
var _pending: Array[Dictionary] = []
var _voices := {} # instance_id -> Dictionary
var _probe_dirs: Array[Vector3] = []
var _probe_dist := PackedFloat32Array()
var _probe_hard := PackedFloat32Array()
var _probe_hit := PackedByteArray()
var _probe_turn := 0
var _probe_clock := 0.0
var _room_sets := {}  # owner_id -> Array[{id, owner, ring: PackedVector2Array, shut, open, step, doors, low?, high?, origin_y, opening_fn}]


func _init() -> void:
	_probe_dirs.resize(_PROBE_COUNT)
	for i in 8:
		_probe_dirs[i] = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 8.0)
	_probe_dirs[8] = Vector3.UP
	_probe_dist.resize(_PROBE_COUNT)
	_probe_hard.resize(_PROBE_COUNT)
	_probe_hit.resize(_PROBE_COUNT)
	_reset_probes()


func _reset_probes() -> void:
	for i in 8:
		_probe_dist[i] = reverb_range
		_probe_hard[i] = default_hardness
		_probe_hit[i] = 0
	_probe_dist[8] = ceiling_range
	_probe_hard[8] = default_hardness
	_probe_hit[8] = 0
	_probe_turn = 0
	_probe_clock = 0.0


# --------------------------------------------------------- pure static helpers

## Speed of sound in air (m/s) from temperature in Celsius and optional humidity (0..1) and pressure (hPa).
## Matches weapons/flight.gd's ideal-gas formula sqrt(gamma * R * T) * (1 + 0.16 * e / p).
static func speed_of_sound(celsius := DEFAULT_TEMPERATURE_C, rel_humidity := 0.0, pressure_hpa := 1013.25) -> float:
	var t := clampf(celsius, -90.0, 80.0)
	var kelvin := t + 273.15
	var dry := sqrt(1.4 * 287.05 * kelvin)
	if rel_humidity <= 0.0:
		return dry
	var vapour := clampf(rel_humidity, 0.0, 1.0) * 6.1078 * exp(17.27 * t / (t + 237.3))
	return dry * (1.0 + 0.16 * vapour / maxf(pressure_hpa, 100.0))


## Propagation delay in seconds between `ear` and `at`. Returns 0 when nearer than `min_distance`.
static func travel_time(from_ear: Vector3, at: Vector3, celsius := DEFAULT_TEMPERATURE_C,
		min_distance := 0.0, speed_override := 0.0, rel_humidity := 0.0, pressure_hpa := 1013.25) -> float:
	var dist := from_ear.distance_to(at)
	if dist < min_distance:
		return 0.0
	var c := speed_override if speed_override > 0.0 else speed_of_sound(celsius, rel_humidity, pressure_hpa)
	return dist / maxf(c, 1.0)


## Interpret a game ray callback result: true, null, or empty Dictionary means clear.
## Shared with stealth/senses.gd so guards and player agree on walls.
static func is_clear(ray_result: Variant) -> bool:
	if ray_result is bool:
		return ray_result
	if ray_result is Dictionary:
		return ray_result.is_empty()
	if ray_result == null:
		return true
	return not bool(ray_result)


## Occlusion blockage of a single ray result: 0 clear, 1 solid wall, or intermediate if the
## hit Dictionary carries `"transmission"` (0..1) or `"block"` (0..1).
static func ray_blockage(ray_result: Variant) -> float:
	if is_clear(ray_result):
		return 0.0
	if ray_result is Dictionary:
		if ray_result.has("transmission"):
			return 1.0 - clampf(float(ray_result.transmission), 0.0, 1.0)
		if ray_result.has("block"):
			return clampf(float(ray_result.block), 0.0, 1.0)
	return 1.0


## Linear hearing reach multiplier for a given occlusion (0..1).
## Shared with stealth/senses.gd so wall attenuation agrees between guards and player.
static func wall_reach_factor(occlusion: float, wall_attenuation := WALL_ATTENUATION) -> float:
	return lerpf(1.0, clampf(wall_attenuation, 0.0, 1.0), clampf(occlusion, 0.0, 1.0))


## Low-pass cutoff frequency (Hz) for an occlusion fraction (0 open .. 1 fully blocked),
## interpolated logarithmically in octaves.
static func cutoff_for(occlusion: float, open_hz := CUTOFF_OPEN_HZ, closed_hz := CUTOFF_CLOSED_HZ) -> float:
	var lo := maxf(closed_hz, 40.0)
	var hi := maxf(open_hz, lo)
	return hi * pow(lo / hi, clampf(occlusion, 0.0, 1.0))


## dB(A) level loss for an occlusion fraction (0..1).
static func loss_for(occlusion: float, max_loss_db := WALL_LOSS_DB) -> float:
	return clampf(occlusion, 0.0, 1.0) * maxf(max_loss_db, 0.0)


## Surface acoustic hardness (0 soft .. 1 hard) from a ray hit Dictionary.
static func surface_hardness(ray_result: Variant, fallback := 0.7) -> float:
	if ray_result is Dictionary:
		if ray_result.has("hardness"):
			return clampf(float(ray_result.hardness), 0.0, 1.0)
		var mat := str(ray_result.get("material", ray_result.get("surface", ""))).to_lower()
		if mat != "" and SURFACE_HARDNESS.has(mat):
			return float(SURFACE_HARDNESS[mat])
	return clampf(fallback, 0.0, 1.0)


## Probe wall occlusion between `from_ear` and `at` using up to `max_rays` calls to `ray_cb`.
## Detects open air, solid walls, corner grazing, and diffracted paths through openings/arches.
## Returns {"occlusion": float, "rays": int, "direct_blocked": bool}.
static func probe_occlusion(from_ear: Vector3, at: Vector3, ray_cb: Callable,
		max_rays := 6, cfg := {}) -> Dictionary:
	if max_rays <= 0 or not ray_cb.is_valid():
		return {"occlusion": 0.0, "rays": 0, "direct_blocked": false}
	var way := at - from_ear
	var dist := way.length()
	if dist <= 0.15:
		return {"occlusion": 0.0, "rays": 0, "direct_blocked": false}
	var dir := way / dist
	var inset := maxf(float(cfg.get("ray_inset", 0.0)), 0.0)
	var target := at - dir * inset if inset > 0.0 and dist > inset * 2.0 else at
	var direct_res: Variant = ray_cb.call(from_ear, target)
	var direct_block := ray_blockage(direct_res)
	var used := 1
	if max_rays == 1:
		return {"occlusion": direct_block, "rays": used, "direct_blocked": direct_block > 0.0}

	var flat := Vector3(dir.x, 0.0, dir.z)
	var side := Vector3(-flat.z, 0.0, flat.x).normalized() if flat.length_squared() > 1e-6 else Vector3.RIGHT

	# Direct line is clear: check two tight lateral edge rays to smooth corner grazing.
	if direct_block <= 0.0:
		if max_rays < 3:
			return {"occlusion": 0.0, "rays": used, "direct_blocked": false}
		var edge := minf(float(cfg.get("edge_spread", 0.65)), dist * 0.25)
		var b_l := ray_blockage(ray_cb.call(from_ear, target - side * edge))
		var b_r := ray_blockage(ray_cb.call(from_ear, target + side * edge))
		used += 2
		var occ := 0.15 * (b_l + b_r)
		return {"occlusion": clampf(occ, 0.0, 0.35), "rays": used, "direct_blocked": false}

	# Direct line is blocked: search for bent paths through openings, around corners, or over low walls.
	var mid := from_ear.lerp(target, 0.5)
	var pivot := mid
	if direct_res is Dictionary and direct_res.has("position"):
		var hp: Vector3 = direct_res.position
		var hit_t := clampf(from_ear.distance_to(hp) / maxf(dist, 0.01), 0.12, 0.88)
		pivot = from_ear.lerp(target, hit_t)

	var near_off := clampf(dist * 0.16, 0.9, 2.2)
	var wide_off := clampf(dist * 0.32, 2.4, 4.8)
	var up_off := clampf(dist * 0.18, 1.3, 2.8)
	var candidates: Array[Vector3] = [
		pivot - side * near_off,
		pivot + side * near_off,
		pivot + Vector3.UP * up_off,
		mid - side * wide_off,
		mid + side * wide_off,
	]

	var best := direct_block
	var clear_paths := 0
	for wp: Vector3 in candidates:
		if used + 2 > max_rays:
			break
		var b1 := ray_blockage(ray_cb.call(from_ear, wp))
		used += 1
		if b1 >= 0.99:
			continue
		var b2 := ray_blockage(ray_cb.call(wp, target))
		used += 1
		var path_block := maxf(b1, b2)
		if path_block >= 0.99:
			continue
		var extra := maxf(from_ear.distance_to(wp) + wp.distance_to(target) - dist, 0.0)
		var detour_occ := clampf(0.22 + 0.56 * (1.0 - exp(-extra * 0.85)), 0.22, 0.82)
		var total_occ := 1.0 - (1.0 - detour_occ) * (1.0 - path_block)
		if path_block <= 0.01:
			clear_paths += 1
		best = minf(best, total_occ)
	if clear_paths >= 2:
		best *= 0.85
	return {"occlusion": clampf(best, 0.0, direct_block), "rays": used, "direct_blocked": true}


## Continuous space weights across field, yard, street, arcade and room (sum == 1.0).
static func space_weights(open_share: float, hit_fraction: float, closeness: float,
		narrow: float, roof: float) -> Dictionary:
	var r := clampf(roof, 0.0, 1.0)
	var sky := 1.0 - r
	var room_share := smoothstep(0.65, 0.95, hit_fraction) * (1.0 - smoothstep(0.25, 0.65, open_share))
	var w_room := r * room_share
	var w_arcade := r * (1.0 - room_share)
	var w_field := sky * smoothstep(0.50, 0.88, open_share) * (1.0 - smoothstep(0.20, 0.60, closeness))
	var out_walled := maxf(sky - w_field, 0.0)
	var street_share := smoothstep(0.35, 0.72, maxf(closeness, narrow))
	var w_street := out_walled * street_share
	var w_yard := out_walled * (1.0 - street_share)
	return {"field": w_field, "yard": w_yard, "street": w_street, "arcade": w_arcade, "room": w_room}


## Blend AudioEffectReverb parameters from space weights, surface hardness and ceiling height.
static func blend_reverb(space_w: Dictionary, surf_hardness: float, ceiling_m := 4.0) -> Dictionary:
	var out := {"room_size": 0.0, "damping": 0.0, "wet": 0.0, "predelay_msec": 0.0, "predelay_feedback": 0.0, "spread": 0.0, "hipass": 0.0}
	var total := 0.0
	for k: String in SPACES:
		var w := maxf(float(space_w.get(k, 0.0)), 0.0)
		total += w
		var row: Dictionary = SPACES[k]
		for field: String in out:
			out[field] += float(row[field]) * w
	if total > 1e-6:
		for field: String in out:
			out[field] /= total
	else:
		out = SPACES["field"].duplicate()
	var hard := clampf(surf_hardness, 0.0, 1.0)
	var indoor_w := float(space_w.get("room", 0.0)) + float(space_w.get("arcade", 0.0))
	if indoor_w > 0.01:
		var h_scale := clampf((ceiling_m - 2.4) / 10.0, 0.0, 1.0)
		out.room_size = clampf(out.room_size + indoor_w * lerpf(-0.08, 0.28, h_scale), 0.10, 0.92)
		out.predelay_msec = clampf(out.predelay_msec + indoor_w * 14.0 * h_scale, 20.0, 120.0)
	out.damping = clampf(out.damping + (0.65 - hard) * 0.42, 0.10, 0.95)
	out.wet = clampf(out.wet * lerpf(0.55, 1.25, hard), 0.0, 0.55)
	out.predelay_msec = clampf(out.predelay_msec, 20.0, 500.0)
	return out


## Convenience adapter wrapping a Godot 3D physics space as a game ray callback.
static func physics_ray(space: PhysicsDirectSpaceState3D, mask := 1, exclude: Array[RID] = []) -> Callable:
	return func(from: Vector3, to: Vector3) -> Dictionary:
		if space == null:
			return {}
		var q := PhysicsRayQueryParameters3D.create(from, to, mask, exclude)
		return space.intersect_ray(q)


# --------------------------------------------------------------- bus & web setup

## Create or attach to the shared Acoustics buses. Safe to call repeatedly.
func setup() -> StringName:
	if _setup_done and AudioServer.get_bus_index(air_bus) >= 0:
		return air_bus
	Bank.protect()
	_air_idx = AudioServer.get_bus_index(air_bus)
	if _air_idx < 0:
		_air_idx = AudioServer.bus_count
		AudioServer.add_bus(_air_idx)
		AudioServer.set_bus_name(_air_idx, air_bus)
		AudioServer.set_bus_send(_air_idx, master_bus)
		_reverb = AudioEffectReverb.new()
		_reverb.dry = 1.0
		_reverb.wet = 0.0
		_reverb.room_size = 0.15
		_reverb.damping = 0.90
		_reverb.predelay_msec = 45.0
		_reverb.predelay_feedback = 0.0
		_reverb.spread = 0.50
		_reverb.hipass = 0.15
		AudioServer.add_bus_effect(_air_idx, _reverb)
		AudioServer.set_bus_effect_enabled(_air_idx, 0, false)
		_blast_filter = AudioEffectLowPassFilter.new()
		_blast_filter.cutoff_hz = cutoff_open_hz
		_blast_filter.db = AudioEffectFilter.FILTER_12DB
		_blast_filter.resonance = 0.35
		AudioServer.add_bus_effect(_air_idx, _blast_filter)
		AudioServer.set_bus_effect_enabled(_air_idx, 1, false)
		_blast_amp = AudioEffectAmplify.new()
		_blast_amp.volume_db = 0.0
		AudioServer.add_bus_effect(_air_idx, _blast_amp)
		AudioServer.set_bus_effect_enabled(_air_idx, 2, false)
	else:
		if AudioServer.get_bus_effect_count(_air_idx) >= 3:
			_reverb = AudioServer.get_bus_effect(_air_idx, 0) as AudioEffectReverb
			_blast_filter = AudioServer.get_bus_effect(_air_idx, 1) as AudioEffectLowPassFilter
			_blast_amp = AudioServer.get_bus_effect(_air_idx, 2) as AudioEffectAmplify
	_band_names.clear()
	for k in BAND_CUTOFFS.size():
		var bname := StringName("%s%d" % [BAND_PREFIX, k])
		_band_names.append(bname)
		var bi := AudioServer.get_bus_index(bname)
		if bi < 0:
			bi = AudioServer.bus_count
			AudioServer.add_bus(bi)
			AudioServer.set_bus_name(bi, bname)
			AudioServer.set_bus_send(bi, air_bus)
			if k > 0:
				var lpf := AudioEffectLowPassFilter.new()
				lpf.cutoff_hz = BAND_CUTOFFS[k]
				lpf.db = AudioEffectFilter.FILTER_6DB if k <= 2 else AudioEffectFilter.FILTER_12DB
				lpf.resonance = 0.35
				AudioServer.add_bus_effect(bi, lpf)
	_setup_done = true
	return air_bus


## True when running under Godot's web Sample playback where bus effects are bypassed.
func is_web_sample_mode() -> bool:
	if force_web_sample:
		return not web_use_stream
	if not OS.has_feature("web"):
		return false
	if web_use_stream:
		return false
	return setting_plays_samples(ProjectSettings.get_setting("audio/general/default_playback_type.web", 1))


## What `audio/general/default_playback_type` says. Its list is "Stream,Sample", so Stream is 0 there, and not AudioServer.PLAYBACK_TYPE_STREAM, which is 1.
static func setting_plays_samples(setting: Variant) -> bool:
	return int(setting) == 1


## True when acoustic players should explicitly request Stream playback (web opt-in).
func should_use_stream_playback() -> bool:
	return web_use_stream and (OS.has_feature("web") or force_web_sample)


## Report which acoustic features are active on this platform/playback configuration.
func capabilities() -> Dictionary:
	var degraded := is_web_sample_mode()
	return {
		"delay": enabled and delay_enabled,
		"occlusion_level": enabled and occlusion_enabled,
		"occlusion_filter": enabled and occlusion_enabled and not degraded,
		"reverb": enabled and reverb_enabled and not degraded,
		"blast_duck": enabled and blast_effect,
		"blast_filter": enabled and blast_effect and not degraded,
		"web_sample_degraded": degraded,
	}


## Route an external game bus (e.g. Outdoors or World) into `air_bus` so it receives place echo and blast response.
func route_bus(bus: StringName) -> void:
	setup()
	var i := AudioServer.get_bus_index(bus)
	if i > 0 and bus != air_bus:
		AudioServer.set_bus_send(i, air_bus)


## Attach a blast ducking AudioEffectAmplify to an external bus without routing it through reverb.
func duck_bus(bus: StringName) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i <= 0 or bus == air_bus or _external_ducks.has(bus):
		return
	var amp := AudioEffectAmplify.new()
	amp.volume_db = -duck_db
	AudioServer.add_bus_effect(i, amp)
	_external_ducks[bus] = amp


## Configure a Godot Area3D to use native Area3D reverb routing with one of the named SPACES presets.
func configure_reverb_area(area: Area3D, preset: String, amount := 1.0,
		uniformity := 0.0, surf_hardness := -1.0) -> StringName:
	var key := preset if SPACES.has(preset) else "room"
	var bname := StringName("AcousticsArea_%s" % key)
	var bi := AudioServer.get_bus_index(bname)
	if bi < 0:
		bi = AudioServer.bus_count
		AudioServer.add_bus(bi)
		AudioServer.set_bus_name(bi, bname)
		AudioServer.set_bus_send(bi, master_bus)
		var rev := AudioEffectReverb.new()
		var h := default_hardness if surf_hardness < 0.0 else surf_hardness
		var params := blend_reverb({key: 1.0}, h)
		rev.dry = 0.0
		rev.wet = maxf(float(params.wet), 0.12)
		rev.room_size = float(params.room_size)
		rev.damping = float(params.damping)
		rev.predelay_msec = float(params.predelay_msec)
		rev.predelay_feedback = float(params.predelay_feedback)
		rev.spread = float(params.spread)
		rev.hipass = float(params.hipass)
		AudioServer.add_bus_effect(bi, rev)
	if area != null:
		area.reverb_bus_enabled = true
		area.reverb_bus_name = bname
		area.reverb_bus_amount = clampf(amount, 0.0, 1.0)
		area.reverb_bus_uniformity = clampf(uniformity, 0.0, 1.0)
	return bname


## Returns a config Dictionary that can be passed to stealth/senses.gd's `hear_ray`
## so guards and player use identical wall probes and air temperature.
func occlusion_cfg() -> Dictionary:
	return {
		"wall_attenuation": WALL_ATTENUATION,
		"occlusion_probes": max_rays_per_voice if occlusion_enabled else 0,
		"ray_inset": ray_inset,
		"temperature_c": temperature_c,
	}


# --------------------------------------------------------------- delay & blast

## Propagation delay in seconds for a sound at `at`. Continuous/looping sounds return 0.
func delay_for(at: Vector3, is_continuous := false) -> float:
	if not enabled or not delay_enabled or is_continuous:
		return 0.0
	return travel_time(ear, at, temperature_c, delay_min_distance, 0.0, humidity, hpa)


## Schedule a delayed sound callback to fire after `wait` seconds without frame-rate drift.
func schedule(wait: float, at: Vector3, owner: Object, callback: Callable) -> void:
	if wait <= 0.0:
		if callback.is_valid():
			callback.call(at)
		return
	var entry := {"due": _clock + wait, "at": at, "owner": owner, "cb": callback}
	# Keep soonest-first order.
	var idx := _pending.size()
	while idx > 0 and float(_pending[idx - 1].due) > entry.due:
		idx -= 1
	_pending.insert(idx, entry)


func cancel_for(owner: Object) -> void:
	for i in range(_pending.size() - 1, -1, -1):
		if _pending[i].owner == owner:
			_pending.remove_at(i)


func pending_count() -> int:
	return _pending.size()


## Comfort toggle: turning blast_effect off immediately clears active ducking and dullness.
func set_blast_effect(on: bool) -> void:
	blast_effect = on
	if not blast_effect:
		stun = 0.0
		duck_db = 0.0
		blast_cutoff_hz = cutoff_open_hz
		_apply_blast_effects()


## Trigger brief ducking and dullness from a loud close-by blast.
## `level_at_1m` is dB(A) at 1 m (or at the ear if `at` is non-finite). Returns new `stun` (0..1).
func blast(at: Vector3, level_at_1m: float, occ := -1.0) -> float:
	if not enabled or not blast_effect:
		return 0.0
	var arrived := level_at_1m
	if at.is_finite():
		var dist := ear.distance_to(at)
		var o := occ
		if o < 0.0:
			o = probe_occlusion(ear, at, ray, mini(max_rays_per_voice, 3), occlusion_cfg()).occlusion if occlusion_enabled and ray.is_valid() else 0.0
		arrived -= Bank.spread(dist) + loss_for(o, wall_loss_db)
	return trigger_arrived_blast(arrived)


## Trigger blast response from an already-computed dB(A) level arriving at the ear.
func trigger_arrived_blast(arrived_db: float) -> float:
	if not enabled or not blast_effect or arrived_db <= blast_threshold_db:
		return stun
	var strength := clampf((arrived_db - blast_threshold_db) / 20.0, 0.0, 1.0)
	if strength > stun:
		stun = strength
		duck_db = stun * blast_max_duck_db
		blast_cutoff_hz = cutoff_for(stun, cutoff_open_hz, blast_min_cutoff_hz)
		_apply_blast_effects()
	return stun


## Extra ducking in dB(A) applied directly to voice gain in web Sample mode where bus effects are bypassed.
func sample_duck_db() -> float:
	if not enabled or not blast_effect or not is_web_sample_mode():
		return 0.0
	return duck_db / Bank.RATIO


# --------------------------------------------------------------- voice tracking

## Pick the occlusion bus for a base bus and occlusion value (with hysteresis when changing bands).
func bus_for(base_bus: StringName, occlusion: float, prev_band := -1) -> StringName:
	if not enabled or not occlusion_enabled or is_web_sample_mode():
		return base_bus
	if not _setup_done:
		setup()
	if not (base_bus in spatial_buses) and base_bus != &"":
		return base_bus
	var band := _pick_band(occlusion, prev_band)
	return _band_names[band] if band < _band_names.size() else base_bus


static func _pick_band(occlusion: float, prev_band := -1) -> int:
	var occ := clampf(occlusion, 0.0, 1.0)
	if prev_band < 0 or prev_band >= BAND_CUTOFFS.size():
		for k in BAND_THRESHOLDS.size():
			if occ < BAND_THRESHOLDS[k]:
				return k
		return BAND_CUTOFFS.size() - 1
	var b := prev_band
	while b < BAND_THRESHOLDS.size() and occ >= BAND_THRESHOLDS[b] + BAND_HYSTERESIS:
		b += 1
	while b > 0 and occ < BAND_THRESHOLDS[b - 1] - BAND_HYSTERESIS:
		b -= 1
	return b


## Probe initial occlusion for a newly spawned voice while strictly respecting `ray_budget`.
## Returns -1.0 when the per-frame ray budget is already exhausted (so sync() probes it first).
func initial_occlusion(at: Vector3) -> float:
	if not enabled or not occlusion_enabled or not ray.is_valid():
		return 0.0
	var remaining := ray_budget - last_rays_used
	if remaining <= 0:
		return -1.0
	var allow := mini(max_rays_per_voice, remaining)
	var res := probe_occlusion(ear, at, ray, allow, occlusion_cfg())
	last_rays_used += int(res.rays)
	return float(res.occlusion)


## Update a continuous tracked player's priority level (dB(A) at 1 m) and position without resetting smoothing.
func update_tracked(player: AudioStreamPlayer3D, at: Vector3, level_at_1m: float) -> void:
	if player == null:
		return
	var v: Variant = _voices.get(player.get_instance_id())
	if v is Dictionary:
		v.at = at
		v.level = level_at_1m


## Register or update a 3D player for ray-budgeted wall occlusion and room-boundary muffling.
## `manage_volume`: true for one-shots (Voices) so sync() updates volume_db smoothly;
## false for Beds which manage their own volume_linear smoothing via `loss_of(player)`.
func track(player: AudioStreamPlayer3D, at: Vector3, level_at_1m: float,
		base_bus := &"Master", manage_volume := true, initial_occ := -1.0, inside := false) -> Dictionary:
	if player == null:
		return {}
	var id := player.get_instance_id()
	var occ := 0.0
	var probed := false
	if initial_occ >= 0.0:
		occ = clampf(initial_occ, 0.0, 1.0)
		probed = true
	elif _voices.has(id):
		var old: Dictionary = _voices[id]
		occ = float(old.occlusion)
		probed = bool(old.probed)
	var r_loss := room_loss_between(ear, at, inside) if not _room_sets.is_empty() else 0.0
	var eff_occ := maxf(occ, clampf(r_loss / 30.0, 0.0, 1.0))
	var band := _pick_band(eff_occ, -1)
	var entry := {
		"player": player,
		"at": at,
		"level": level_at_1m,
		"base_bus": base_bus,
		"manage_volume": manage_volume,
		"inside": inside,
		"occlusion": occ,
		"target_occlusion": occ,
		"effective_occlusion": eff_occ,
		"cutoff_hz": cutoff_for(eff_occ, cutoff_open_hz, cutoff_closed_hz),
		"loss_db": maxf(loss_for(occ, wall_loss_db), r_loss),
		"band": band,
		"probed": probed,
		"last_probe": _clock if probed else -1e9,
	}
	_voices[id] = entry
	_apply_voice(entry)
	return entry


func untrack(player: Object) -> void:
	if player != null:
		_voices.erase(player.get_instance_id())


func voice_info(player: Object) -> Dictionary:
	if player == null:
		return {}
	var id := player.get_instance_id()
	if not _voices.has(id):
		return {}
	var v: Dictionary = _voices[id]
	return {
		"occlusion": v.occlusion,
		"target_occlusion": v.target_occlusion,
		"cutoff_hz": v.cutoff_hz,
		"loss_db": v.loss_db,
		"band": v.band,
		"probed": v.probed,
	}


func occlusion_of(player: Object) -> float:
	if player == null:
		return 0.0
	var v: Variant = _voices.get(player.get_instance_id())
	return float(v.occlusion) if v is Dictionary else 0.0


func loss_of(player: Object) -> float:
	if player == null:
		return 0.0
	var v: Variant = _voices.get(player.get_instance_id())
	return float(v.loss_db) if v is Dictionary else 0.0


func tracked_count() -> int:
	return _voices.size()


# --------------------------------------------------------------- per-frame sync

## Advance acoustics by `dt` seconds with listener at `listener_pos`.
func sync(dt: float, listener_pos: Vector3) -> void:
	ear = listener_pos
	_synced = true
	last_rays_used = 0
	last_reverb_rays = 0
	if not enabled or dt < 0.0:
		return
	_clock += dt
	if not _setup_done and not is_web_sample_mode():
		setup()

	# 1. Fire arrived delayed sounds (in due order).
	while not _pending.is_empty() and float(_pending[0].due) <= _clock:
		var item: Dictionary = _pending.pop_front()
		var owner: Variant = item.owner
		if owner != null and not is_instance_valid(owner):
			continue
		var cb: Callable = item.cb
		if cb.is_valid():
			cb.call(item.at)

	# 2. Recover blast ducking and dullness (frame-rate independent exponential decay).
	if stun > 0.0:
		if not blast_effect:
			stun = 0.0
		else:
			stun *= exp(-dt * maxf(blast_decay_rate, 0.05))
			if stun < 0.005:
				stun = 0.0
		duck_db = stun * blast_max_duck_db
		blast_cutoff_hz = cutoff_for(stun, cutoff_open_hz, blast_min_cutoff_hz)
		_apply_blast_effects()

	# 3. Probe surroundings and blend reverb slowly (no pumping).
	_sync_reverb(dt)

	# 4. Update room-boundary indoor/outdoor muffling when rooms are registered.
	_sync_rooms(dt)

	# 5. Budgeted wall occlusion across all active voices, nearest and loudest first.
	_sync_voices(dt)


# --------------------------------------------------------- room zones (inside vs outside)

## Registers room polygons for an owner (e.g. a building id). Each row holds `ring`
## (PackedVector2Array in world XZ or Array of `[x, z]` in `frame`), optional `storey: [low, high]`,
## `shut` dB (closed openings), `open` dB (open openings), `step` footstep clip name, and `doors`.
## `opening_fn(room: Dictionary) -> float` returns [0..1] (0 shut, 1 open).
func add_rooms(owner_id: String, room_rows: Array, frame := Transform3D.IDENTITY, opening_fn := Callable()) -> void:
	var parsed := []
	for i in room_rows.size():
		var raw: Variant = room_rows[i]
		if not raw is Dictionary or not raw.has("ring"):
			continue
		var ring := PackedVector2Array()
		if raw.ring is PackedVector2Array:
			ring = raw.ring.duplicate()
		elif raw.ring is Array:
			for pt in raw.ring:
				if pt is Vector2:
					var wp := frame * Vector3(pt.x, 0.0, pt.y)
					ring.append(Vector2(wp.x, wp.z))
				elif pt is Array and pt.size() >= 2:
					var wp := frame * Vector3(float(pt[0]), 0.0, float(pt[1]))
					ring.append(Vector2(wp.x, wp.z))
		if ring.size() < 3:
			continue
		var shut_db := float(raw.get("shut", 22.0))
		var open_db := float(raw.get("open", minf(shut_db, 10.0)))
		var entry := {
			"id": str(raw.get("id", "%s_room_%d" % [owner_id, i])),
			"owner": owner_id,
			"ring": ring,
			"shut": shut_db,
			"open": open_db,
			"step": str(raw.get("step", "step_stone")),
			"doors": raw.get("doors", []) if raw.get("doors") is Array else [],
			"origin_y": frame.origin.y,
			"opening_fn": opening_fn,
		}
		if raw.has("low") and raw.has("high"):
			entry["low"] = float(raw.low)
			entry["high"] = float(raw.high)
		elif raw.get("storey") is Array and (raw.storey as Array).size() >= 2:
			entry["low"] = frame.origin.y + float(raw.storey[0])
			entry["high"] = frame.origin.y + float(raw.storey[1])
		parsed.append(entry)
	if parsed.is_empty():
		_room_sets.erase(owner_id)
	else:
		_room_sets[owner_id] = parsed


## Convenience helper for attaching any `interior/rooms.gd` building (duck-typed).
func add_building(building: Object) -> void:
	if building == null:
		return
	var bid := str(building.get("venue_id"))
	var b_rooms: Variant = building.get("rooms")
	if bid == "" or not b_rooms is Array:
		return
	var open_cb := Callable(building, "opening_for") if building.has_method("opening_for") else Callable()
	var b_frame: Variant = building.get("frame")
	add_rooms(bid, b_rooms, b_frame if b_frame is Transform3D else Transform3D.IDENTITY, open_cb)


func remove_rooms(owner_id: String) -> void:
	_room_sets.erase(owner_id)
	if _room_sets.is_empty():
		clear_rooms()


func clear_rooms() -> void:
	if _muffled_outdoors:
		Outdoors.muffle(0.0, 1.0, 100.0)
		_muffled_outdoors = false
	_room_sets.clear()
	current_room = {}
	room_loss_db = 0.0
	room_opening = 1.0


func has_rooms() -> bool:
	return not _room_sets.is_empty()


## Returns the registered room record containing `world_pos`, or `{}` outside all rooms.
func room_at(world_pos: Vector3) -> Dictionary:
	if _room_sets.is_empty():
		return {}
	var p2 := Vector2(world_pos.x, world_pos.z)
	for owner_id in _room_sets:
		for r: Dictionary in _room_sets[owner_id]:
			if r.has("low"):
				if world_pos.y < float(r.low) or world_pos.y > float(r.high):
					continue
			elif absf(world_pos.y - float(r.origin_y)) > 4.0:
				continue
			if Geometry2D.is_point_in_polygon(p2, r.ring):
				return r
	return {}


## Footstep clip name for the room at `world_pos`, or `fallback` outside.
func room_step(world_pos: Vector3, fallback := "step_stone") -> String:
	var r := room_at(world_pos)
	return str(r.get("step", fallback)) if not r.is_empty() else fallback


## Exterior dB(A) muffling currently felt by the listener (0 outdoors, up to room `shut` indoors).
func outdoor_loss_db(extra_loss := 0.0) -> float:
	return room_loss_db + maxf(0.0, extra_loss)


func _room_target_loss(r: Dictionary) -> Dictionary:
	if r.is_empty():
		return {"loss": 0.0, "opening": 1.0}
	var open_fn: Callable = r.get("opening_fn", Callable())
	var op := clampf(float(open_fn.call(r)), 0.0, 1.0) if open_fn.is_valid() else 0.0
	return {"loss": lerpf(float(r.shut), float(r.open), op), "opening": op}


## Room-boundary dB(A) loss between `ear_pos` and a source at `source_pos`.
## Same room or both outdoors -> 0 dB; crossing an exterior wall -> room's opening-dependent loss.
func room_loss_between(ear_pos: Vector3, source_pos: Vector3, source_inside := false) -> float:
	if _room_sets.is_empty():
		return 0.0
	var r_ear := room_at(ear_pos)
	var r_src := room_at(source_pos)
	if not r_ear.is_empty():
		if source_inside and (r_src.is_empty() or (r_src.owner == r_ear.owner and r_src.id == r_ear.id)):
			return 0.0
		if not r_src.is_empty() and r_src.owner == r_ear.owner and r_src.id == r_ear.id:
			return 0.0
		return room_loss_db if ear_pos.distance_squared_to(ear) < 1e-4 else float(_room_target_loss(r_ear).loss)
	if not r_src.is_empty():
		return float(_room_target_loss(r_src).loss)
	return 0.0


func _sync_rooms(dt: float) -> void:
	if _room_sets.is_empty():
		return
	current_room = room_at(ear)
	var target := _room_target_loss(current_room)
	room_opening = float(target.opening)
	var want_loss := float(target.loss)
	if dt <= 0.0:
		room_loss_db = want_loss
	else:
		room_loss_db = move_toward(room_loss_db, want_loss, dt * maxf(room_loss_rate, 1.0))
	if muffle_outdoors_bus and not is_web_sample_mode() and AudioServer.get_bus_index(Outdoors.BUS) >= 0:
		_muffled_outdoors = true
		Outdoors.muffle(clampf(room_loss_db / 30.0, 0.0, 1.0), maxf(dt, 0.016))


## Cast all environment rays at once and snap reverb state (for teleports, loads, or tests).
func probe_environment_now(listener_pos: Vector3) -> void:
	ear = listener_pos
	_synced = true
	if not enabled or not reverb_enabled or not probe_reverb or not ray.is_valid():
		return
	for i in _PROBE_COUNT:
		_cast_env_ray(i)
	last_reverb_rays = _PROBE_COUNT
	var metrics := _env_metrics()
	openness = metrics.openness
	overhead = metrics.roof
	ceiling_height = metrics.ceiling
	hardness = metrics.hardness
	weights = space_weights(openness, metrics.hit_fraction, metrics.closeness, metrics.narrow, overhead)
	reverb_state = blend_reverb(weights, hardness, ceiling_height)
	_apply_reverb_effect()


func _sync_reverb(dt: float) -> void:
	if not reverb_enabled or not probe_reverb or not ray.is_valid():
		return
	if is_web_sample_mode():
		return
	_probe_clock += dt
	var interval := maxf(reverb_probe_interval, 0.005)
	var steps := mini(int(floor(_probe_clock / interval)), _PROBE_COUNT)
	if steps > 0:
		_probe_clock -= float(steps) * interval
		for _s in steps:
			_cast_env_ray(_probe_turn)
			_probe_turn = (_probe_turn + 1) % _PROBE_COUNT
		last_reverb_rays = steps

	var metrics := _env_metrics()
	var env_ease := 1.0 - exp(-dt * maxf(reverb_rate, 0.1))
	openness = lerpf(openness, metrics.openness, env_ease)
	overhead = lerpf(overhead, metrics.roof, env_ease)
	ceiling_height = lerpf(ceiling_height, metrics.ceiling, env_ease)
	hardness = lerpf(hardness, metrics.hardness, env_ease)
	weights = space_weights(openness, metrics.hit_fraction, metrics.closeness, metrics.narrow, overhead)
	var target := blend_reverb(weights, hardness, ceiling_height)

	for field: String in ["room_size", "damping", "wet", "predelay_feedback", "spread", "hipass"]:
		reverb_state[field] = lerpf(float(reverb_state[field]), float(target[field]), env_ease)
	# Slow slew-limited predelay prevents audible delay-line pumping.
	var pre_ease := 1.0 - exp(-dt * maxf(reverb_rate * 0.6, 0.1))
	var cur_pre := float(reverb_state.predelay_msec)
	var want_pre := lerpf(cur_pre, float(target.predelay_msec), pre_ease)
	var max_delta := maxf(reverb_predelay_slew, 1.0) * dt
	reverb_state.predelay_msec = clampf(cur_pre + clampf(want_pre - cur_pre, -max_delta, max_delta), 20.0, 500.0)
	_apply_reverb_effect()


func _cast_env_ray(idx: int) -> void:
	var max_d := ceiling_range if idx == 8 else reverb_range
	var to := ear + _probe_dirs[idx] * max_d
	var res: Variant = ray.call(ear, to)
	if is_clear(res):
		_probe_dist[idx] = max_d
		_probe_hit[idx] = 0
		_probe_hard[idx] = default_hardness
	else:
		_probe_hit[idx] = 1
		if res is Dictionary and res.has("position"):
			_probe_dist[idx] = clampf(ear.distance_to(Vector3(res.position)), 0.2, max_d)
		else:
			_probe_dist[idx] = max_d * 0.35
		_probe_hard[idx] = surface_hardness(res, default_hardness)


func _env_metrics() -> Dictionary:
	var dist_sum := 0.0
	var close_sum := 0.0
	var hits := 0
	var hard_sum := 0.0
	var hard_n := 0
	for i in 8:
		var d := _probe_dist[i]
		dist_sum += d
		close_sum += smoothstep(22.0, 5.0, d)
		if _probe_hit[i] != 0:
			hits += 1
			hard_sum += _probe_hard[i]
			hard_n += 1
	var narrow := 0.0
	for i in 4:
		var span := _probe_dist[i] + _probe_dist[i + 4]
		narrow = maxf(narrow, smoothstep(18.0, 6.0, span))
	var roof := 1.0 if _probe_hit[8] != 0 else 0.0
	if _probe_hit[8] != 0:
		hard_sum += _probe_hard[8]
		hard_n += 1
	return {
		"openness": clampf(dist_sum / (8.0 * maxf(reverb_range, 1.0)), 0.0, 1.0),
		"hit_fraction": float(hits) / 8.0,
		"closeness": close_sum * 0.125,
		"narrow": narrow,
		"roof": roof,
		"ceiling": _probe_dist[8],
		"hardness": hard_sum / float(hard_n) if hard_n > 0 else default_hardness,
	}


func _sync_voices(dt: float) -> void:
	if _voices.is_empty():
		return
	var active: Array[Dictionary] = []
	for id: int in _voices.keys():
		var v: Dictionary = _voices[id]
		var player: Variant = v.player
		if player == null or not is_instance_valid(player):
			_voices.erase(id)
			continue
		if v.manage_volume and not player.playing:
			_voices.erase(id)
			continue
		if player.is_inside_tree():
			v.at = player.global_position
		var dist := ear.distance_to(v.at)
		var ear_db: float = float(v.level) - Bank.spread(dist)
		var age: float = _clock - float(v.last_probe)
		v._dist = dist
		v._ear_db = ear_db
		v._due = (not v.probed) or age >= occlusion_interval
		# Unprobed voices first, then due voices nearest & loudest first, then stalest.
		v._priority = (1000.0 if not v.probed else (200.0 if v._due else 0.0)) + ear_db + minf(age, 2.0) * 8.0
		active.append(v)

	if occlusion_enabled and ray.is_valid() and ray_budget > 0 and not active.is_empty():
		active.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a._priority) > float(b._priority))
		var remaining := ray_budget
		var cfg := occlusion_cfg()
		for v: Dictionary in active:
			if remaining <= 0:
				break
			if not v._due and remaining < max_rays_per_voice:
				continue
			var allow := mini(max_rays_per_voice, remaining)
			var res := probe_occlusion(ear, v.at, ray, allow, cfg)
			remaining -= int(res.rays)
			last_rays_used += int(res.rays)
			v.target_occlusion = float(res.occlusion)
			if not v.probed:
				# Snap initial probe so a newly spawned voice behind a wall does not leak bright.
				v.occlusion = v.target_occlusion
				v.probed = true
			v.last_probe = _clock

	var ease_ := 1.0 - exp(-dt * maxf(occlusion_rate, 0.1))
	var has_r := not _room_sets.is_empty()
	for v: Dictionary in active:
		v.occlusion = lerpf(float(v.occlusion), float(v.target_occlusion), ease_) if occlusion_enabled else 0.0
		var r_loss := room_loss_between(ear, v.at, bool(v.get("inside", false))) if has_r else 0.0
		var eff_occ := maxf(float(v.occlusion), clampf(r_loss / 30.0, 0.0, 1.0)) if occlusion_enabled else 0.0
		v.effective_occlusion = eff_occ
		v.cutoff_hz = cutoff_for(eff_occ, cutoff_open_hz, cutoff_closed_hz)
		v.loss_db = maxf(loss_for(v.occlusion, wall_loss_db), r_loss) if occlusion_enabled else 0.0
		_apply_voice(v)


func _apply_voice(v: Dictionary) -> void:
	var player: AudioStreamPlayer3D = v.player
	if player == null or not is_instance_valid(player):
		return
	var occ_bus := float(v.get("effective_occlusion", v.occlusion))
	var target_bus := bus_for(v.base_bus, occ_bus, int(v.band))
	if target_bus != player.bus:
		player.bus = target_bus
	v.band = _pick_band(occ_bus, int(v.band))
	if v.manage_volume:
		var dist := ear.distance_to(v.at)
		var eff_level: float = float(v.level) - Bank.spread(dist) - float(v.loss_db) - sample_duck_db()
		player.volume_db = Bank.gain(eff_level)


func _apply_reverb_effect() -> void:
	if _air_idx < 0 or _reverb == null or is_web_sample_mode():
		return
	_reverb.room_size = float(reverb_state.room_size)
	_reverb.damping = float(reverb_state.damping)
	_reverb.wet = float(reverb_state.wet)
	_reverb.predelay_msec = float(reverb_state.predelay_msec)
	_reverb.predelay_feedback = float(reverb_state.predelay_feedback)
	_reverb.spread = float(reverb_state.spread)
	_reverb.hipass = float(reverb_state.hipass)
	AudioServer.set_bus_effect_enabled(_air_idx, 0, reverb_enabled and float(reverb_state.wet) > 0.004)


func _apply_blast_effects() -> void:
	var active := enabled and blast_effect and stun >= 0.005 and not is_web_sample_mode()
	if _air_idx >= 0 and _blast_filter != null and _blast_amp != null:
		_blast_filter.cutoff_hz = blast_cutoff_hz
		_blast_amp.volume_db = -duck_db
		AudioServer.set_bus_effect_enabled(_air_idx, 1, active)
		AudioServer.set_bus_effect_enabled(_air_idx, 2, active)
	for bus: StringName in _external_ducks:
		var amp: AudioEffectAmplify = _external_ducks[bus]
		amp.volume_db = -duck_db if active else 0.0


# --------------------------------------------------------------- origin & teardown

## The whole world has moved by `by` (onward/road.gd floating-origin shift).
func carry_over(by: Vector3) -> void:
	ear += by
	for item: Dictionary in _pending:
		item.at = Vector3(item.at) + by
	for id: int in _voices:
		_voices[id].at = Vector3(_voices[id].at) + by
	var by2 := Vector2(by.x, by.z)
	for owner_id in _room_sets:
		for r: Dictionary in _room_sets[owner_id]:
			var ring: PackedVector2Array = r.ring
			for i in ring.size():
				ring[i] += by2
			r.ring = ring
			r.origin_y = float(r.origin_y) + by.y
			if r.has("low"):
				r.low = float(r.low) + by.y
				r.high = float(r.high) + by.y


## Clear pending sounds, tracked voices, blast stun and reverb to open field.
func reset() -> void:
	_pending.clear()
	_voices.clear()
	_synced = false
	stun = 0.0
	duck_db = 0.0
	blast_cutoff_hz = cutoff_open_hz
	room_loss_db = 0.0
	room_opening = 1.0
	current_room = {}
	openness = 1.0
	overhead = 0.0
	ceiling_height = ceiling_range
	hardness = default_hardness
	weights = {"field": 1.0, "yard": 0.0, "street": 0.0, "arcade": 0.0, "room": 0.0}
	reverb_state = SPACES["field"].duplicate()
	_reset_probes()
	_apply_blast_effects()
	_apply_reverb_effect()


## Clean teardown: resets state and removes any external bus duck effects added via duck_bus().
func dispose() -> void:
	reset()
	clear_rooms()
	for bus: StringName in _external_ducks:
		var i := AudioServer.get_bus_index(bus)
		if i < 0:
			continue
		for k in range(AudioServer.get_bus_effect_count(i) - 1, -1, -1):
			if AudioServer.get_bus_effect(i, k) == _external_ducks[bus]:
				AudioServer.remove_bus_effect(i, k)
	_external_ducks.clear()

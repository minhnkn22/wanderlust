# Stealth

Guards, perception, group knowledge, disguise evaluation, data-driven zones and
offences, and pursuit cooling. Pure `RefCounted` GDScript: no scene nodes, no
autoloads, no animation or person models, and no game names. Metres, seconds,
radians, Y up, forward is `-Z`.

## Files

| File | Does |
| --- | --- |
| `senses.gd` | Pure sight cone, light/posture/speed/alert, cover via game ray, hearing with walls/rain/surfaces, sound delay, and frame-rate independent noticing/forgetting (`advance`) |
| `pursuit.gd` | Single authority for stars, heat, cooling, outfit recognition/warrants, data-driven zones and offences, crowd/company pace blending, finite-range weapons, and `evaluate()` display tokens |
| `hunt.gd` | Group knowledge: last seen place, time-expanding search points, shot lines & bangs (muzzle vs crack, roof perches, narrowing error), oddities (doors, grouped bodies, missing colleagues), delayed telling, and giving up |
| `guard.gd` | Single-guard 7-state machine (`PATROL`, `CURIOUS`, `INVESTIGATE`, `LURED`, `SEARCH`, `CHASE`, `RETURN`), optional vehicle slot with no-vehicle dismount, roadblock layout helper, fair warning, sustained catch, and stuck recovery |

## Quick start

```gdscript
const Pursuit := preload("res://addons/anka_world/stealth/pursuit.gd")
const Hunt := preload("res://addons/anka_world/stealth/hunt.gd")
const Guard := preload("res://addons/anka_world/stealth/guard.gd")

var pursuit := Pursuit.new({
    "max_stars": 3, "wanted_from": 1, "wanted_level": 2,
    "wanted_seconds": 40, "remember_seconds": 80,
    "cooling": {"open": 1, "hidden": 3, "alley": 5},
    "signs": {
        "running": {"weight": 0.2, "why": "running", "help": "walk"},
        "recognised": {"weight": 0.45, "why": "recognised", "help": "change_outfit"},
        "wanted": {"weight": 0.95, "why": "wanted", "help": "hide_or_change"},
    },
    "zones": {
        "annex": {
            "polygon": [[10, -20], [40, -20], [40, 10], [10, 10]],
            "hours": [8, 20], "allowed_outfits": ["staff"],
            "allowed_passes": ["keycard"], "weight": 0.72,
            "why": "restricted", "help": "pass:keycard",
        },
        "alley": {
            "polygon": [[40, -20], [80, -20], [80, 10], [40, 10]],
            "cover": "alley", "allow_vehicle": false, "foot_give_up_seconds": 5.0,
        },
    },
    "offences": {
        "vandalism": {"smash": {"stars": 1, "seconds": 45}},
        "vehicle": {
            "wreck": {
                "stars": 2, "seconds": 90,
                "escalate": {"count": 3, "window_seconds": 60, "stars": 3, "seconds": 120, "id": "wreck_spree"},
            },
        },
    },
})
var hunt := Hunt.new(pursuit, {"seed": 77})
var guard := Guard.new(
    {"id": "g1", "pos": Vector3(15, 0, 0), "yaw": 0.0,
     "duty": {"kind": "beat", "points": [Vector3(15, 0, 0), Vector3(15, 0, -10)], "loop": true}},
    {"ray": clear_ray, "floor": floor_y, "path": find_path, "move": step_body,
     "say": on_bark, "zones": pursuit.zone_at, "noises": poll_noises},
    hunt, pursuit
)

# One evaluation per tick feeds both the player display and every guard:
var report := pursuit.evaluate(outfit, active_signs, 0.0, {
    "pos": player_pos, "vel": player_vel, "hour": clock_hour,
    "passes": held_passes, "neighbours": nearby_folk, "weapon": held_weapon,
})
# Display reads report.tokens: [{id, weight, why, help, (optional) range}], heaviest first.
var intent := guard.tick(dt, {
    "pos": player_pos, "vel": player_vel, "light": light_on_player,
    "crouched": is_crouched, "hidden": is_hidden, "report": report, "hour": clock_hour,
})
```

## Pursuit, disguise, zones and offences (`pursuit.gd`)

- `pursuit.gd` stays the single authority for stars, heat and cooling. All
  existing callers of `alert()`, `tick()`, `level()`, `recognised()`, `wanted()`,
  `evaluate(outfit, signs, blend)`, `capture()`, `state()` and `restore()` keep
  their exact behaviour.
- `tick(dt, seen, outfit="", cover="", cooling_scale=1.0)`: an already-expired
  pursuit (`level() == 0`) stays cold on a passing sighting until a fresh
  `alert()` or witnessed `report_offence()`. `cooling_scale` lets a game apply
  ally or fact multipliers without mutating the rules dictionary.
- **Zones as data** (`rules.zones`, Dictionary or Array): each entry has
  `polygon: [[x, z], ...]` or `box: [x0, z0, x1, z1]`, optional `min_y`/`max_y`,
  `hours: [from, to]` (active restriction hours, midnight-safe), `open_hours: [from, to]`
  (publicly open hours), `allowed_outfits`, `allowed_passes`, `weight`, `why`,
  `help`, `priority`, plus any game keys such as `cover`, `allow_vehicle` and
  `foot_give_up_seconds`. Query via `zone_at(pos, hour)` and `zones_at(pos, hour)`.
- **Offences as data** (`rules.offences`): flat `event -> rule` or grouped
  `group -> event -> rule`. Each rule takes `stars` or `add_stars`, `seconds`,
  and optional `escalate` (`count`, optional `window_seconds`, `stars`, `seconds`,
  `id`). Call `report_offence(event_id, witnessed, outfit, chapter, now_s, at, hour)`
  — unwitnessed offences do nothing; per-pursuit counts clear when `level() == 0`
  or `capture()`.
- **One answer for guards and display** (`evaluate(outfit, signs, blend=0, context={})`):
  - Combines independent signs (`1 - prod(1 - w_i)`), auto-includes `recognised`,
    `wanted`, active trespassing/curfew zones, and optional `weapon` (`{id, weight, range, why, help}`).
  - Crowd/company blending (`blend_in()`): nearby bystanders and pace-matched
    companions walking in the same direction reduce non-unmistakable scores;
    sprinting past a walking crowd, trespassing or carrying a long-range weapon
    breaks the blend.
  - Returns `score`, `base_score`, `reason`, `tokens` (`[{id, weight, why, help, (range)}]`,
    heaviest first for UI), `blend`, `blended`, `company_pace`, `zone`, `trespassing`,
    `weapon_range`, and `verdict` (`0..3`).
  - Guards at distance `d` read `Pursuit.score_at(report, d)` and `Pursuit.verdict_at(report, d)`
    for the exact score at their range (bit-for-bit equal to `evaluate(..., {"distance": d})`).

## Senses (`senses.gd`)

- `sight(eye, forward, target, light, crouched, speed, alert, cfg)` — pure sight
  cone (core + peripheral edge, close-range beside/front check), distance, light,
  posture, movement and alert, 0..1.
- `see(eye, forward, targets, ray, ...)` — combines `sight()` with cover through
  a game `ray(from, to)` callback (accepts `bool` clear or Godot `intersect_ray`
  `Dictionary` empty-on-clear). `targets` may be a `Vector3` or an `Array` of
  sample points (e.g. head/chest/knees) for partial cover. Blocked rays always
  return `0.0`.
- `heard(ear, at, loud, walls, rain, cfg)` and `hear_ray(...)` — open-air reach
  attenuated by walls (`0.55`, shared with `audio/acoustics.gd`) and rain (`1 - 0.4 * rain`).
  Pass `acoustics.occlusion_cfg()` in `cfg` to share multi-ray opening/partial-cover probes
  and air temperature with the player's ear.
- `step_loudness(surface, speed, crouched, cfg)` — footstep range in metres by
  surface table (`stone`, `asphalt`, `tile`, `gravel`, `wood`, `earth`, `grass`,
  `water`, `carpet`, `straw`), speed and crouch.
- `sound_delay(ear, at, cfg)` and `guess(ear, at, spread, rng)` — air travel
  delay (340 m/s by default, or `audio/acoustics.gd`'s temperature-based speed when
  `cfg.temperature_c` is set) and distance-scaled localisation error.
- `advance(meter, dt, gain_rate, ceiling, decay_rate, threshold, exponential)` —
  frame-rate independent noticing and forgetting.

## Group hunt (`hunt.gd`)

- `note_sighting(at, velocity, by_id)` records `last_seen`, `last_seen_at`, and
  `last_velocity`. `search_radius()` expands linearly with elapsed time up to
  `max_radius`.
- `next_search_point(guard_id, guard_pos, floor_cb)` assigns unclaimed shot-line
  sectors first, then unvisited registered hiding spots within `search_radius()`,
  then separated expanding ring points snapped via `floor_cb`.
- `report_shot(from, to, listeners, floor_cb)` distinguishes muzzle listeners
  (close to `from`, snapping elevated shots to registered perches) from crack
  listeners along `from -> to` (who misjudge back along the trajectory), builds
  search sectors along the inferred line, narrows angular error with repeated
  shots from the same spot, and remembers sniper perches (`suspicion_of()`,
  `fade_memory(hours)`).
- `report_noise(at, loud, kind, listeners, ray, rain, source_id)` queues
  distance-delayed noise deliveries.
- `add_oddity(id, at, kind, extra)`, `hide_oddity()`, `check_oddities()`,
  `resolve_oddity()`, and `report_missing(guard_id, mate_id, last_pos)`: handles
  open doors/doused lamps (with optional `undo` callback), groups nearby unhidden
  bodies into a single discovery incident, and triggers each missing colleague
  once.
- `tell(from_id, from_pos, target_pos, kind, listeners, range_m)` queues delayed
  guard-to-guard relays (`relay_delay + distance / relay_speed`).
- `tick(dt, on_event)` delivers due events and emits `give_up` when the bound
  `pursuit` cools to `0` or shot sectors expire.

## Guard state machine (`guard.gd`)

The `caught` event fires once when the catch meter fills. Holding the same target in reach does not repeat the penalty each tick.

- States (`Guard.State`): `PATROL`, `CURIOUS`, `INVESTIGATE`, `LURED`, `SEARCH`,
  `CHASE`, `RETURN`.
- Callbacks supplied by the game:
  - `ray(from, to) -> bool | Dictionary`: occlusion test (never seen through walls).
  - `floor(at) -> float`: floor height `y` or `NAN` if unwalkable (matches `underfoot.gd`).
  - `path(from, to) -> Array[Vector3]`: optional pathfinder (e.g. `walking/wayfinder.gd`, `NavigationServer3D.map_get_path`, or street graph).
  - `move(guard, desired_pos, dir, speed, dt) -> Vector3 | {pos, blocked}`: moves the game body and reports actual position.
  - `say(guard, line_key, info)`: bark hook with cooldown throttling.
  - `zones(at, hour) -> Dictionary`: zone query (defaults to `pursuit.zone_at`).
  - `noises(guard) -> Array`: optional pull source for nearby noises.
- Vehicle slot (`config.vehicle`): mounted guards drive at `vehicle.speed` and
  automatically dismount (`dismount` event/bark) before entering a zone with
  `allow_vehicle: false`, when closing within `dismount_distance`, or if blocked.
- Roadblock (`assign_roadblock()` and static `Guard.roadblock_layout()`):
  positions cones and a parked vehicle bay while guaranteeing a passable gap of
  at least `clearance_width`.
- Player gets the upper hand:
  - Fair warning time (`max_notice_rate`, `curious_pause` before escalating).
  - Never seen through walls (`Senses.see()` always tests `ray`).
  - No instant loss (`catch_progress` requires sustained clear reach over `catch_seconds`, default `1.2 s`).
  - Guards never stuck for good (tiered repath, lateral sidestep, and bounded abandonment of unreachable goals).

## Save and restore

`Pursuit`, `Hunt`, and `Guard` each expose plain JSON-safe `state() -> Dictionary`
and `restore(data: Dictionary)` (including `Hunt.rng` state, pending delayed
messages, oddities, shot-line sectors, vehicle mount state, and mid-chase timers).
A positive `max_stars` limits a restored pursuit peak as well as new alerts. Omit it for no limit.
Runtime callables (callbacks and oddity `undo` hooks) are re-attached by the host.

## What was considered and why not used

- **LimboAI**: C++ GDExtension / custom engine module with editor-authored `.tres`
  Behavior Trees and HSMs. Not used because `addons/anka_world` must run in any
  plain Godot 4.7 project as pure GDScript with no editor plugin, no native
  GDExtension binaries (including browser/phone exports), and no speculative
  framework where a 7-state guard machine suffices.
- **Godot `NavigationServer3D` / `NavigationAgent3D`**: Not coupled directly into
  `guard.gd` because it requires live scene-tree `NavigationRegion3D` nodes, has
  1-frame deferred update latency, RVO avoidance ignores navmesh boundaries in
  tight corridors, and headless/grid worlds already use `walking/wayfinder.gd` or
  street graphs. Games that bake a navmesh plug `NavigationServer3D.map_get_path()`
  directly into the `path` callback.

## Costs and limits

- Measured on the shared lab Linux machine (Godot 4.7.2 headless,
  `tests/anka_guards.gd`, 50 guards in mixed patrol/search/chase/lured/vehicle
  states across 12 walls, 1 shared `Pursuit.evaluate()` + `Hunt.tick()` +
  50 × `Guard.tick()`, 300 ticks at 60 Hz across two runs): **median 1.72–2.05 ms,
  mean 1.69–1.94 ms, p95 2.08–2.38 ms, per-tick range 1.11–4.31 ms** (~0.034–0.041 ms
  per guard per tick; spikes reflect shared-machine background load).
- Frame-rate independence verified across 20, 60 and 144 Hz in `tests/anka_guards.gd`
  (transition times within 0.12–0.20 s, end positions within 0.35 m, meter within 0.03).
- Out of scope (stays in the game or other shared modules): actor meshes,
  skeletons, animation/poses (`people`), melee/ranged combat (`fighting`,
  `weapons`), vehicle physics/meshes (`vehicles`, `streets`), alarm drums/curfew
  prose, evidence chests, fines, and story/dialogue lines.

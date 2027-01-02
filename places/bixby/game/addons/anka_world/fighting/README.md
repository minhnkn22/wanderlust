# Fighting

Complete shared close-quarters combat for Atum World: a unified `-Z` fight host ([host.gd](host.gd)), style & prop form books ([book.gd](book.gd)), procedural clip baker ([motions.gd](motions.gd)), freeflow strike/counter/dodge/flow controller ([freeflow.gd](freeflow.gd)), crowd turn-taking & encirclement ([turns.gd](turns.gd)), knockback ([knockback.gd](knockback.gd)), synchronous height-matched footwork & wrist clamping ([footwork.gd](footwork.gd)), data-driven props ([props.gd](props.gd), [props.json](props.json)), sustained grab/shield/throw/subdue & disarm/weapon-catch ([grab.gd](grab.gd)), sparring lessons ([lesson.gd](lesson.gd)), trails ([streak.gd](streak.gd)), and hit-camera feel ([eye.gd](eye.gd)).

Outer fighter roots face **`-Z`** (metres, seconds, radians, Y up). Clips, `motions.gd`, `footwork.gd`, and `forms/*.json` live in the model's **`+Z`** space under the single half-turn `H = Basis(Vector3.UP, PI)`. Zero game names, places, languages or stories live here.

## Quick start: complete fight via `fighting/host.gd`

```gdscript
const Host := preload("res://addons/anka_world/fighting/host.gd")

var host := Host.new()
host.bounds = Rect2(Vector2(-3.0, -8.0), Vector2(6.0, 16.0))
host.seats = [Transform3D(Basis.IDENTITY, Vector3(2.2, 0.0, -1.0))]
add_child(host)

var hero := host.add_fighter({"id": "player", "person": my_controller, "side": 0, "at": Vector3(0, 0, 1.5), "yaw": 0.0})
var rival := host.add_fighter({"id": "rival", "figure": my_humanoid_rig, "side": 1, "at": Vector3(0, 0, -0.5), "yaw": PI, "prop": "bat", "outcome": "flee"})
host.set_style("wing_chun") # "boxing", "muay_thai", "wing_chun", or custom style from Book.add_file()

# In _physics_process(dt):
host.step(dt, {"move": wish_world_xz, "pressed": {"strike": ..., "heavy": ..., "counter": ..., "dodge": ..., "grab": ..., "disarm": ..., "throw_held": ..., "release": ..., "subdue": ..., "catch": ..., "pickup": ...}, "held": {"counter": ..., "sprint": ..., "shield": ...}})

# When finished (frees hands, props, physics pause, time_scale, and returns borrowed People.Controller / figures upright & idle):
var summary := host.end_fight()
```

`add_fighter(spec)` accepts either `spec.person` (a `People.Controller` from `People.spawn()`, `Controller.setup()`, or `StandIn.spawn()`) or `spec.figure` (any plain humanoid `Node3D` with a `Skeleton3D`). It reuses `fighting/freeflow.gd`, `fighting/turns.gd`, `reacting/body.gd` (`Vector3.FORWARD`), `people/feet.gd`, and `people/wrists.gd` — never a second turn-taker, falling body, or person.

### Built-in safety & non-lethal defaults

- **Non-lethal by default**: `Host.SurrenderBears` (`STAGGER_J = 35`, `FALL_J = 80`, `SURRENDER_J = 110`) drops beaten fighters without killing; `grab.allow_lethal = false` by default (`host.allow_lethal = true` opts in).
- **Player upper hand**: `host.screen_open = true` blocks all incoming blows/grabs and cancels active threats; `turns.gd` yields unreachable attackers (`give_up_s`), peels off after strikes (`peel_until`), avoids camera overlap (`camera_pos`), and opens an escape lane in corners; `host.gd` separates overlapping fighters (`MIN_SEPARATION = 0.56 m`), clamps physical ragdoll falls inside walls and above floors (`_stay_within`), and breaks any hold on the player after `player_held_max_s` or on `dodge`/`release`/`grab`.
- **Feature switches on `host.grab`**: `allow_grab`, `allow_shield`, `allow_throw`, `allow_disarm`, `allow_catch`, `allow_lethal` can each be toggled off independently.
- **Props (`props.gd` & `props.json`)**: ships data-driven `bat`, `stick`, and throwable `brick` (with provenance beside every dimension); games register custom props/meshes via `Props.register(kind, spec)` or pass `spec.prop_node`.
- **Lessons (`lesson.gd`)**: `host.start_lesson({"target": "jab", "need": 3, "sparring": true})` or `"drill": "slip"|"counter"|"block"|"grab"|"disarm"` drives safe sparring and teaching drills.
- **Standalone knock-over**: `Host.knock_over(parent, figure, at, yaw, push, clips, bears)` knocks over a `-Z` person via `reacting/body.gd` without starting a full fight.

## Low-level controller (`book.gd`, `motions.gd`, `freeflow.gd`, `turns.gd`)

Existing direct callers of `Book`, `Motions`, `Flow`, and `Turns` keep working unchanged. The low-level files only depend on [Blow](../blow.gd) (the full `host.gd` also uses `people/{controller,feet,wrists}.gd` and `reacting/body.gd`).

```gdscript
const Book := preload("res://addons/anka_world/fighting/book.gd")
const Motions := preload("res://addons/anka_world/fighting/motions.gd")
const Flow := preload("res://addons/anka_world/fighting/freeflow.gd")

var book := Book.new(false) # true mirrors the stance, joints and impact side
var library := AnimationLibrary.new()
var fight := Flow.new(self, book)

func prepare(sk: Skeleton3D, player: AnimationPlayer) -> bool:
    var root := player.get_node(player.root_node)
    if not Motions.teach(library, sk, {}, Motions.humanoid(), book, root): return false
    return player.add_animation_library("fight", library) == OK
```

Adapt the figure to play e.g. `fight/jab` for `act("jab")`. Bake once and reuse via `Motions.library_for(sk, root, book, map, opts)` on figures sharing rest bone ratios and relative paths. `opts` enables opt-in `collars` (neutral clavicle tracks), `grip` (two-hand prop shaft alignment along clip `tip`), `thumbs` (tucked fist thumb curl), and `motion_scale` (hip offset division by `skeleton.motion_scale`, needed on `People.Controller` / `Body` rigs).

`Motions.rocketbox()` names the Bip01 bones of the close player model. `Motions.humanoid()` names normalized walkers. Required joints are Pelvis, Spine, Spine1, Spine2, Neck, Head and each L/R Clavicle, UpperArm, Forearm, Hand, Thigh, Calf and Foot.

## Low-level host contract (`freeflow.gd` & `turns.gd`)

Call `fight.tick(dt, pressed, held)` once per physics step with seconds and dictionaries of booleans. Send each edge once. Map LMB to strike, R to heavy, C to counter (also held for guard), Space to dodge, F to grab, E to finish. Held sprint is optional. Return WASD in world space from `steer()`.

| Host members | Meaning |
| --- | --- |
| `me() -> Node3D`, `figure(who)` | Controlled fighter and adapter with `act(id) -> seconds`, `pose(id)`, `look_at_point(world_point)` |
| `around(at, radius) -> Array`, `hostile(who)`, `eligible(who)` | Stable snapshot of live nearby Node3Ds with world positions at their soles. Return false for unavailable actors |
| `now() -> float`, `facing(who)`, `steer()`, `knows(id)` | Simulation seconds, horizontal unit heading, desired world direction or zero, and learned technique predicate |
| `ray(from, to, mask = 1) -> Dictionary`, `clear(at, radius) -> bool` | Scenery only. Return Godot ray position and normal, or an empty dictionary. Clear checks room at a destination |
| `move_fighter(who, velocity, dt)` | Resolve collisions and floor height synchronously. One movement owner per tick |
| `landed(blow, form, on)`, `knocked(who, impulse_ns, finish)` | Apply game consequences once. A blunt Blow carries by, on, shape, way, energy and push. A finish or completed launch calls `knocked` once |
| `noise(at, loud)`, `cue(name, at)`, `kick(at, impulse, force, finish)`, `pulse(weight, last)`, `prompt(kind, who)` | Sound, witnesses, camera, hit stop and defensive prompts |

Use one `turns.gd` instance per crowd. `choose(crowd, centre, host)` picks the approach lead; `lane(g, crowd, centre, lead, host, camera_pos)` picks an encirclement slot avoiding camera overlap and opening corner exits; `begin(crowd, centre, host, windup)` reserves one close attacker; `advance(crowd, centre, host)` yields if the attacker cannot reach in `give_up_s` and returns the attacker once at contact; `deflected(now)` clears the turn and starts `peel_until`.

## Forms & adding a discipline

Include `addons/anka_world/fighting/forms/*.json` and `addons/anka_world/fighting/props.json` as non-resource files when exporting. `Book` loads all JSON files in `forms/` at construction, and games can append extra books via `book.add_file(path)` or `book.add_data(dict)`. Default books are [boxing](forms/boxing.json) and [Muay Thai](forms/muay_thai.json); opt-in books (`"opt_in": true` or `"style"`) are [wing_chun](forms/wing_chun.json), [props_nonlethal](forms/props_nonlethal.json), and [grappling](forms/grappling.json), activated via `book.use_style(style, prop_kind)`.

- `moves[id] = [length_seconds, loop, [t, pose], ...]` in `+Z` model space (`hip`, `L`/`R`, `le`/`re`, `lf`/`rf`, `turn`, `lean`, `twist`, `nod`, `tilt`, `lt`/`rt`, `fist`, `lr`/`rr`, optional `tip` for held props).
- `blend_s[id]` sets custom `AnimationPlayer.play` blend seconds; `steps[id]` marks multi-hit sequence offsets; `props[kind]` maps a prop kind to `{guard, block}`.
- `contact[id]` gives impact time in seconds; `hits[id]` gives `next`, `energy`, `reach`, `spacing`, `feel`, `receive`, plus optional `stuns`, `sends`, `round`, `aside`, `settle`, `stays`, `aims`, `interrupts`.
- `rules` holds ordered `{"when": {...}, "use": "..."}` rows matching `clip`, `keys`, `history`, `knows`, `distance`, `across`, `incoming`, `answer`, `finish`, `full`, `same`, `sprint`, `approaching`, `prop`, `style`.
- Every JSON file carries a `sources` block stating provenance (`measured`, `stand-in`, or `estimated`).

## Effects, cost and limits

- **Trails & hit camera**: `streak.gd` provides `Combo` and an optional trail mesh; `eye.gd` computes camera turn, FOV punch, and shockwave UV through hit stop.
- **Measured CPU cost (headless Linux, Godot 4.7.2, 4 alternating turns × 400 steps via `tests/anka_fights.gd -- --bench`)**:
  - Bare `freeflow` + `turns` (5 bare fighters): **12.5–14.3 µs / fighter / step**.
  - Full `Host` 1v4 alley (5 `StandIn` fighters with `Footwork`, `Feet`, `Wrists`, `AnimationPlayer`, `CharacterBody3D` collision & separation): **147.1–171.7 µs / fighter / step**.
  - Full `Host` 1v1 yard duel with held prop + live two-hand `Grab` IK (2 Rocketbox fighters): **312.6–321.7 µs / fighter / step**.
  - Bake time (headless M2 / Linux): ~140–412 ms per distinct rest-skeleton mould (cached by `Motions.library_for()`).
- **Limits**:
  - Software Lavapipe renders only; real GPU frame time, interactive game feel, and live game integration are not measured here.
  - `footwork.gd` height-matching bends knees/spine up to ±0.42 rad; very steep staircases or > 0.6 m height gaps still rely on host step/ledge positioning.
  - `host.gd` ragdoll falls require Jolt Physics (`physics/3d/physics_engine == "Jolt Physics"`) and a humanoid rig with `Hips`, `Spine`, `Head`, and limb bones; otherwise `host.gd` falls back to scripted `sit_down` knockdowns.
  - Procedural `Props` meshes (`bat`, `stick`, `brick`) are stand-ins; games supply real meshes via `Props.register()` or `spec.prop_node`.

## Provenance & tests

- Core forms (`boxing.json`, `muay_thai.json`), `freeflow.gd`, `turns.gd`, `knockback.gd`, `streak.gd`, `eye.gd`: studio-authorized reuse (`455b0181` & `b904774`).
- `host.gd`, `footwork.gd`, `props.gd`, `lesson.gd`, `forms/wing_chun.json`, `forms/props_nonlethal.json`: studio-authorized generalization (`feat/living-town-7`, `402b32f`).
- `grab.gd`, `forms/grappling.json`, `turns.gd` encirclement extensions: studio-authorized generalization (`main`, `b904774`).
- Reference photos checked for biomechanics (reference only, nothing copied): Wikimedia Commons boxing jab/guard, rear holds, self-defense & judo disarm categories (URLs recorded in [docs/plans/fights.md](../../../docs/plans/fights.md)).
- Run:
  - `python3 tests/circles.py`
  - `godot --headless --path . --script tests/anka_fighting.gd` (low-level contract & 3 rigs)
  - `godot --headless --path . --fixed-fps 60 --quit-after 3000 --script tests/anka_fights.gd` (59 checks across alley 1v4 + yard duel with props/grab/disarm, 8 `--fault` checks, `--bench` timing)


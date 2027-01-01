# Fighting

One controller per fighter, human or scripted. Boxing and Muay Thai share a book of 39 motions, 22 of them hits. The only dependency outside this folder is [Blow](../blow.gd). The host owns the actors, input bindings, world queries, consequences and presentation.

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

Adapt the figure to play e.g. `fight/jab` for `act("jab")`. Bake once and reuse the library on figures with the same rest skeleton and relative paths. The root defaults to the skeleton's parent. Pass the model root explicitly for nested imports. Work in metres with an unscaled +Z model, Y up and soles at zero. Turn the outer actor to face the opponent.

`Motions.rocketbox()` names the Bip01 bones of the close player model. `Motions.humanoid()` names the normalized walkers. A custom dictionary maps logical names to rig names. Required joints are Pelvis, Spine, Spine1, Spine2, Neck, Head and each L/R Clavicle, UpperArm, Forearm, Hand, Thigh, Calf and Foot. Binding returns false for missing required joints. Clavicles may hang from the neck or upper chest, thighs from the pelvis or first spine. The solver transforms deltas through parent rest bases and uses the actual segment lengths. Optional finger tracks use `hands.L.palm` and `hands.R.palm` directions in model space or estimate them from the finger spread. Optional cloth names include `Sleeve L`, `Cuff R`, `Skirt LF` and `Hem RB`. Unmapped tracks stay untouched. Use a separate library as matching clip names are replaced.

## Host contract

Call `fight.tick(dt, pressed, held)` once per physics step with seconds and dictionaries of booleans. Send each edge once. Map LMB to strike, R to heavy, C to counter (also held for guard), Space to dodge, F to grab, E to finish. Held sprint is optional. Return WASD in world space from steer. One buffered press keeps its aim. The beat extends from 100 ms before recovery to 240 ms after it. A single timely follow-up scores twice. Flow cools after three seconds. Finish on a staggered opponent or spend eight flow on any target. Grab again within a second of clinch contact to throw along the new aim. A learned heavy from the clinch knees instead.

| Host members | Meaning |
| --- | --- |
| `me() -> Node3D`, `figure(who)` | Controlled fighter and adapter with `act(id) -> seconds`, `pose(id)`, `look_at_point(world_point)` |
| `around(at, radius) -> Array`, `hostile(who)`, `eligible(who)` | Stable snapshot of live nearby Node3Ds with world positions at their soles. Return false for unavailable actors |
| `now() -> float`, `facing(who)`, `steer()`, `knows(id)` | Simulation seconds, horizontal unit heading, desired world direction or zero, and learned technique predicate |
| `ray(from, to, mask = 1) -> Dictionary`, `clear(at, radius) -> bool` | Scenery only. Return Godot ray position and normal, or an empty dictionary. Clear checks room at a destination |
| `move_fighter(who, velocity, dt)` | Resolve collisions and floor height synchronously. One movement owner per tick |
| `landed(blow, form, on)`, `knocked(who, impulse_ns, finish)` | Apply game consequences once. A blunt Blow carries by, on, shape, way, energy and push. A second fighter struck during travel gets a separate collision Blow. A finish or completed launch calls knocked once |
| `noise(at, loud)`, `cue(name, at)`, `kick(at, impulse, force, finish)`, `pulse(weight, last)`, `prompt(kind, who)` | Sound, witnesses, camera, hit stop and defensive prompts. The host can ignore effects via its settings |

For a standing hit let the paired clip play. Keep physical reactions out of landed. During travel leave the moving actor to the lane solver. At knocked, pass the impulse in N·s to the physical fall owner. Completed travel hands off zero residual impulse. Restore normal control after get-up. The raw player skeleton needs a different adapter from the normalized ragdoll.

Use one `turns.gd` instance per crowd. Supply records from `fight.record(actor)` or objects with world position, busy flag, reload and staggered seconds. The controller updates its own records each tick. Use `choose(crowd, centre, host)` for the approach lead and `lane(g, crowd, centre, lead, host)` for destinations. Apply movement in the host. `begin(crowd, centre, host, windup)` reserves one close attacker. Call `fight.warn(attacker, clip, windup, red)` and play its wind-up. Poll `advance(crowd, centre, host)` until the reservation clears. It returns the attacker once if still in range. Scale the incoming hit by `fight.takes(attacker, red)`. On a deflected prompt call `turns.deflected(now())`. Red bypasses guard and counter. A timed dodge opens a strike riposte.

## Adding a discipline

Include `addons/anka_world/fighting/forms/*.json` as non-resource files when exporting. Book reads all JSON files at construction. Later filenames in lexical order take precedence, rows within each file run top to bottom. Use unique clip ids. See [boxing](forms/boxing.json) and [Muay Thai](forms/muay_thai.json).

- `moves[id] = [length_seconds, loop, [t, pose], ...]`. At least two keys, ordered from zero to length. Unspecified fields inherit STAND at each key. Model-space triples are hip offset, L/R wrists, le/re elbow poles and lf/rf ankles. Angles in radians are turn, lean, twist, nod, tilt and lt/rt heel lift. Fist curl is fist from 0 to 1. Optional lr/rr roll the forearm in radians relative to the elbow hinge. Zero holds the thumb toward the inside of the bend. With elbows down, +π/2 turns either palm up and −π/2 turns it down. Mirroring swaps the channels.
- Optional top-level `blend_s` maps clip ids to seconds. The host can pass `clip.get_meta("blend_s", default_blend)` as the custom blend to AnimationPlayer.play, e.g. 0.05 for a short still beat.
- `contact[id]` is the instant of extension in clip seconds. Give a synchronized receive the same entry to start both clips together. Other receives start on impact.
- `hits[id]` gives next (seconds from start until recovery), energy (estimated J), reach (acquisition metres before lunge), spacing (origin separation at contact), feel (zone head/side/body, weight, logical limb, follow-through metres) and receive (clip id). Optional stuns in seconds, sends in m/s, round in metres and aside for directed throws.
- `rules` contains ordered `{"when":{"clip":"heavy","keys":"LH","knows":"elbow"},"use":"elbow"}` rows. All fields must match. Keys match the suffix of up to four L/H/F/C/E inputs, history the suffix of up to four landed ids. Distance and across take inclusive [min,max] ranges in metres and signed lateral direction cosine. Other predicates match exactly, including incoming, answer (perfect/riposte/clinch or empty), finish, full, same, sprint and approaching. Use a list of hit ids for a same-target sequence with one final pulse. Steering breaks continuation.

## Effects, cost and limits

`streak.gd` provides Combo and an optional trail mesh, sampled with add(root, tip) and tick(dt, hue). `eye.gd` accepts contact(point, impulse, weight, finish, camera_basis) and jolt(amount). Tick with real seconds through hit stop. Apply turn in local radians, subtract zoom in degrees from base FOV and pass shock to the optional full-screen canvas shader alongside contact in screen UV. Hide it off-screen or at zero strength. A normal jab produces no wave.

The three headless rig bakes took about 140–250 ms each on the M2 mini under varying load. Every clip samples at 60 Hz with exact contact keys. The larger bake ran in 174–412 ms per rig under shared load. Runtime scans nearby actors per acquisition and launch. Crowd selection is quadratic in the small local group. The optional shader reads the screen once per pixel. GPU cost and rendered choreography have not been judged. Spacing starts from the source rig and needs per-cast tuning. Rays approximate body width. Travel stops at missing floor. The host must handle ledges, navigation and physical recovery.

Source checked 31 December 2026 at [Veil 455b0181](https://github.com/anka-ventures-labs/veil/tree/455b0181167d399dd6131c96903417f318f3cec5). Studio-authorized reuse of hand-authored people/fight.gd poses, contacts and IK, game/player/fight.gd tuning, game/people melee, encirclement and travel logic, player trail and view envelopes, and the ui/fight_light wave. Selection rules were authored here. Energy uses source gameplay values as estimates. Drive, flying and pivot tuning, zone heights, collision energy and impulse scaling are gameplay estimates. No study files or rig data were imported.

Run `python3 tests/circles.py` and `godot --headless --path . --script tests/anka_fighting.gd` from the repository root. The test uses actual Atum rigs, invented terrain and scripted movement.

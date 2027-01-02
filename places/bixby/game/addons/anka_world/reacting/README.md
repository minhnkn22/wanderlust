# reacting

People who can be hit. They rock, step to catch themselves, fall, get up the way they lie, hold where it hurts, limp and die. Nothing is random.
Who limps, who dies and who stays down says `bears.gd`, or the game.

| File | Does |
| --- | --- |
| `body.gd` | One person: walks, takes blows, falls, gets up. This is what a game uses |
| `bears.gd` | What a wound, a blast or a car does to somebody, where a game has nothing of its own to say. `body.bears = mine` with `felt(body, blow, part)` and `new_life()`, or `null` |
| `flinch.gd` | Pain for a moment: a hand on the belly, or bent down over the leg |
| `ragdoll/` | [godot-active-ragdoll](https://github.com/DanilKhmyrov/godot-active-ragdoll) 09c62fd, MIT: the physical body, its muscles, its balance. Not edited by hand, see [tools/reacting](../../../tools/reacting) |

```gdscript
const Body := preload("res://addons/anka_world/reacting/body.gd")
var body := Body.new(who, skeleton, load("res://assets/walkers/rocketbox/clips.res"))    # who: a CharacterBody3D, the skeleton somewhere under it
who.add_child(body)

func _physics_process(dt): body.go(want, dt)              # want: metres a second. Walks, stumbles, plays the clips

var part := body.hit(hit.position, hit.direction, 2.0 * hit.energy / hit.speed)    # newton seconds. Says which part it was
body.pain(part, 1.0)
body.limp = "HurtLeg"                                     # or "HurtStomach", "HurtBadly"
body.fall(push); body.die(push); body.rise(); body.reset()
body.settle_puppet(dt)                                    # blend out a puppet ragdoll when an external host owns standing clips
body.detach()                                             # remove ragdoll & modifiers cleanly when a borrowed person leaves a fight
body.fell.connect(...); body.stood_up.connect(...); body.died.connect(...)
```

A blow on the head kills from 60 J on, whatever it comes from. ESTIMATE

`body.struck(blow)` is all of it at once, for whoever speaks as [blow.gd](../blow.gd) says: `weapons/lands.gd` for shots, blades and grenades, `streets/bumps.gd` for cars. A car's front takes the whole body
along for as long as it touches, so somebody flies as far as measured people do: 15 m at 50 km/h, where a published case has 16.

What a ray or a blade meets carries the person as `reacting`: `hit.collider.get_meta("reacting")`. That is the character while they stand and
one of 15 limbs while they are physical, so:

- **Rays need both layers**, the character's and `body.layer` (layer 10 unless you set it). With the first alone one shoots through anybody who
  was just hit, or lies.
- **Count a person once for each swing** of a blade or a club. The first touch turns one body into fifteen, and the blade goes on through them.
  `tools/weapons/range_people.gd` shows how.

## Needs

- **Jolt**, like `breaking`.
- A skeleton with Godot's humanoid bone names, facing +Z, in metres. The character above it faces +Z as well, or has the
  skeleton under half a turn and is made with `Vector3.FORWARD` as its last argument. New games do the second. Its bones may rest along the limbs or unturned. Neck, shoulders and toes may be missing.
- Nothing scaled, neither the character nor the model under it: the feet jump at each blow and float while the body is physical. Somebody of another size
  needs a skeleton of that size.
- An `AnimationLibrary` with `Idle`, `Walk`, `Run`, and what there is of `Up…`, `HurtLeg`, `HurtStomach`, `HurtBadly`. The clips of
  `assets/walkers` are made for unturned bones and for bodies of common build.

## How hard is a blow

| Newton seconds | What it is | What it does at `drama` 1 |
| --- | --- | --- |
| 3 to 12 | A bullet, pistol to big rifle | Rocks what it meets by some centimetres. **No bullet pushes anybody over.** Films lie |
| 10 to 30 | A punch, a club | The same, more of it |
| 34 to 135 | A shove | Steps to catch it |
| Above | A car, a blast near by | Trips after a few steps, or is off their feet |

`drama` multiplies all of it, also what `fall` and `die` are given, for a game that wants more. People who are shot go down from pain and wounds, so use `pain`, `limp`, `fall` and `die`.

## What is real and what is not

| | From |
| --- | --- |
| Getting up, two ways each from the front, a side and the back | Recorded people, CMU 140. The one that starts most like they lie is taken |
| Limping, hand on the belly, bent over the leg | Recorded people, CMU 91 and 77. Actors, not patients |
| Walk, run, standing | Recorded people, Microsoft Rocketbox |
| First step 0.2 s after a push | A study found 0.25 s on average, 0.16 at the earliest. **Read in a search result, the paper was not open to us** |
| Falling | Physics. Hips are down 0.6 to 0.7 s after a hard shove. A recorded fall from a pulled rug takes 0.4 s from when they sink, a study names 0.72 s after losing balance (from a search result too) |
| When one steps and when one falls, how arms fly out and reach for the ground, how firm muscles are | **Set by eye** by the maker of the ragdoll, and the head by us |
| How long pain lasts | **Set by eye** |

## Cost

One slow computer without a graphics card, median of a tick, for each person: standing 0.07 ms, physical 0.3 ms, falling 0.3 ms, lying 0.25 ms,
the blow itself 0.9 ms once. Nobody has measured it on the target machine. Two seconds after the last blow a body is only drawn again.
Those who lie stay physical until they get up or are removed.

## Looked at before

Three projects got the same blows in newton seconds on the same person, except the last:

- [Kickback](https://github.com/blugart-dev/kickback) (MIT): a shove of 200 newton seconds from the side bends the neck and the feet never move. Falling is a throw of
  dice, which was off. Its own audit says that the feet carry nothing and advises to write the muscles anew.
- [EMIL](https://github.com/temabot41-dev/emil-ragdoll) (MIT): not tried. It brings a physics engine of its own, does not touch the scene and cannot get up yet, says its author.
- godot-active-ragdoll (MIT): steps, reaches for the ground, gets up along a clip. Taken, with 17 changes: limbs need not lie along their
  bones, nobody steps before a human could, a rise that is broken off leaves nothing behind, no global names, and its invented crawl is left out.

## Cannot

- Push other people or cars. Limbs meet the configured support layers (1 by default). Other characters do not feel that contact.
- Keep both feet planted before the first step: a hard shove drags them by up to 9 cm, for the leg is too short for a body that leans so far.
- Show the blow itself while pain is shown: from the belt up one sees the recording then.
- Step over things, hold on to something, or fall down stairs believably. Not tried.
- Get up where there is no room, as under a table or with somebody standing on the spot. They lie on and try again twice a second, and `rise` says false.
- Set the feet right on a slope, or be turned over by somebody.
- Show blood, wounds or a face in pain, or make a sound.
- Slow down with a game's own slow motion. Use `Engine.time_scale`.

## Fixed supports and seated occupants

Set `body.support_mask` to the layers carrying floors and fixed walls. It defaults to 1. The limbs, wall reach and get-up ground search use that mask, excluding the limbs' own layer. Keep loose glass and props out of it. Give the walker capsule its own movement mask for anything that can block the path. Mercado uses `1 | 8` for supports and `1 | 8 | 16 | 64` for movement. Held glazing has bit 64.

`restraint.gd` models the torso and head as two coupled effective masses above a fixed pelvis. Call `advance(local_delta_velocity, dt)` once per physics tick with the change of velocity at the seat in current vehicle axes, including rotation. Read `torso` and `head` as two pairs of radians, positive forward and left. Head motion is relative to the chest. `tension` is the peak shoulder belt force in newtons during that tick. The solver takes steps of at most 1/240 s. The seat cushion, neck stops, headrest, belt slack and load limiter use gameplay estimates. A load limiter operated in the actual [NCAP 11288 test](https://nrd-static.nhtsa.dot.gov/reports/vehdb/v10000/v11200/v11288R001.pdf#page=23), p. 19. Frontal protection is optional. The simulation omits injuries and reaction forces back into the vehicle.

`tools/impact/response5.gd` applies this state to the existing m08 driver with `dynamics6` enabled. The grip is fixed to the baked wheel. Each elbow follows a two-segment reach solve between the moving shoulder and that wrist. The landmarks are estimates from the seated mesh and `recipes/people/rocketbox/m08/recipe.json`. Other clothing or drivers need their own fitted weights.

`godot --headless --fixed-fps 60 --script tests/anka_occupants7.gd` exercises the shop pillar and empty lane, oblique and rear driver impulses, grip continuity, belt slack, settling, and agreement between 60 and 120 Hz on an invented pulse. Two alternating runs per driver on the shared Linux machine, 15,000 pose ticks per run with a velocity pulse every second, cost 4.70–6.57 µs per tick for the earlier pose and 15.32–15.38 µs with the restraint and elbows. These are headless averages for one driver, excluding mesh preparation, pedestrians, vehicle physics and rendering.

### Front seats in moving collisions

Set `frontal=true` on each occupied seat to enable a single pretensioner and a vented frontal airbag. Use `passenger=true` on a seat facing the dash. Supply `advance(seat_delta, dt, body_delta)` with two velocity changes in current vehicle axes. The centre signal drives the deployment decision shared by both seats. Local acceleration at the hips includes the effect of rotation. It can move the two occupants differently. Omitting the third argument uses the seat signal for both.

[NHTSA’s air bag guide](https://www.nhtsa.gov/vehicle-safety/air-bags) describes frontal or near-frontal impacts equivalent to hitting a solid wall at 8–14 mph or higher and inflation in under 50 ms. These are general references. The solver uses an estimated 50 ms exponential velocity integral, pretension above 1.8 m/s and deployment above 3.4 m/s of frontal loss with an angular gate. It fills in 31 ms and then vents. A one-way spring and damper reduce head travel on contact. The thresholds, geometry, belt slack and forces are gameplay estimates. They cannot predict injury or the behaviour of a production restraint.

In `tools/impact/response5.gd`, set `advanced=true` before `attach(player)` and use `attach_other(traffic)` for the crossing driver. Reuse the fitted Rocketbox m08 and m09 drivers and f05 passenger. Each seat has its own restraint, mirrored sash and elbow solve. The passenger mesh omits the baked steering ring and targets the lap. The driver's forearms move apart as the bag fills. The fabric shell uses a shared mesh with a raised seam, anchored at the wheel or dash. These meshes are stand-ins for the exterior car models. Close views may show contact overlap with sleeves or hands. There is no cloth solver, finger release or face animation. The moving pileup adds the opt-in side curtain below.

`occupants()` returns each seat’s deployment state, peak and current head excursion in metres, current and peak webbing load in newtons, and normalised bag pressure. On a settled snapshot, call `restore_bags(records)` after placing the vehicles and setting their velocities. It preserves spent cartridges and maximum readings while clearing transients.

Run `godot --headless --fixed-fps 60 --script tests/anka_restraints8.gd`. The synthetic oblique pulse reached 210 mm of forward head travel at 60, 120 and 240 Hz. The test also checks off-axis rejection, independent seat response, spent bags after reloading and passenger geometry. In two alternating sets of 4,000 headless ticks on the shared Linux worker, updating two legacy belted drivers took 19–25 µs per tick and updating the enhanced three seats took 44–46 µs per tick. This excludes initial asset loading, rendering, the car physics and pedestrians.


### Side impact and anticipation

Enable `lateral=true` alongside `advanced=true` on the impact response before attaching the seats. A driver and front passenger can now notice another car on a closing trajectory or react to heavy braking. The estimate uses the next 720 ms of relative travel, the forward and side field of view and a 145 ms response delay. As `brace` rises, the driver holds the wheel with raised elbows, the passenger lifts both forearms and the torso and neck gain stiffness and damping. A surprise side strike can fire a curtain before anyone braces. This predictor does not look through the world for intervening obstructions or animate eye tracking.

The independent `restraint.gd` setting requires `frontal=true`. Set `window` to +1 beside a left window, −1 beside a right window, or 0 to disable. Drive `threat` from the approaching hazard. The body velocity signal selects the struck side. A rolling lateral change of at least 2.65 m/s exceeding 47% of the absolute longitudinal change fires the adjacent cartridge once. The head feels a unilateral spring and damper force near the inflated surface. The opposite window contributes no force during inward lean. Positive `lateral` means leftward head travel in metres. Read `peak_lateral` for the maximum absolute travel and `peak_side_load` for peak cushion force in newtons. A save retains the spent cartridge, peak travel, load and brace. Transient pressure and muscle activity clear on reload.

[IIHS](https://www.iihs.org/research-areas/airbags) describes side deployment in the first 10–20 ms. The [S90 manual](https://www.volvocars.com/static/support-content/pdfs/uk_en-GB_s90-recharge-plug-in-hybrid_2024_UM_473ae36cde36b4fd94adf740e3b17e7a.pdf#page=133) shows its attachment above both rows and explains the longer inflation. Measured Model Y mesh clearances from the front eye point to the upper side glazing were 300–330 mm near the front row and about 250 mm towards the rear. The curved fabric mesh in `tools/impact/side_curtain.gd` approximates that taper using each car’s dimensions. The 14 ms fill, 2.8 s hold, venting, deployment thresholds, tissue motion, grip and fabric response are estimates for play. Only windows next to simulated occupants have cartridges. There is no rollover sensor, separate thorax bag, deformation of the seat mounts or injury prediction. Severe intrusions can leave visible clipping.

Run `godot --headless --fixed-fps 60 --path . --script tests/anka_occupants9.gd`. A 7 m/s synthetic side pulse at 60 Hz gave 184 mm of head excursion towards the cabin centre and 128 mm towards the protected window. The latter changed by less than 1 mm at 120 and 240 Hz. The two oriented vehicles test approach, hand movement, opposite windows, pressure, recovery and restoring spent bags. Add `-- timing` for alternating four-thousand-tick runs. Two runs per setting on a shared four-core Linux worker measured 84–89 µs per tick for three seats without side response and 80–119 µs with it. Concurrent loads make these ranges overlap. They exclude mesh fitting at startup, vehicle integration and rendering.

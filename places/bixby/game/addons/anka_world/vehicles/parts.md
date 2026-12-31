# Progressive body mounts

Attach a wreck and set `shell.assemblies = true` before `FreeChassis.take()`. This enables the door and mirror checks as well. Leave the switch off for the earlier `latch_failure` behaviour. Use the same `adaptive`, `dynamics6`, `pair_crush` and `multi_crush` settings as the [suspension trials](suspension.md) to include drag from a scraping part.

The existing contact, pair, post and blast solvers send impulses to `load_panels(world_point, world_impulse)`. A separate simulation driving these inputs should send each impulse once. The chassis resolves it in the local frame and divides by vehicle mass. The first damaged attachment leaves a swinging part. A later impact, road abrasion or sufficiently violent first strike can tear the remaining mount. Release emits `panel_lost(key, body)` after the body enters the world.

| Stock geometry | Pieces that can come away in this mode |
| --- | --- |
| Model Y | `bonnet`, front `bumper` including grille and lower trim, `door-fl`, `door-fr`, mirrors |
| Defender 110 | `bonnet`, front `bumper` bar and fittings, `exhaust-l`, `exhaust-r` tailpipes |
| S90 | `bonnet`, painted front `bumper`, `exhaust-l`, `exhaust-r` outlet trims |

The geometry comes from the vehicles' own `body.glb.bin` packs. Joining vertex positions rounded to 0.1 mm identifies connected triangle islands by finish. `panel_ranges.gd` stores the selected islands as runs of triangle numbers with an exclusive upper bound. The first car reuses the front selection in `fascia.gd`. The controller checks all required finish counts before changing a mesh. Rebuilding a pack with a different index order requires measuring the selections again even if the counts still match.

## Response and limits

* The first clip yields at accumulated local speed changes equivalent to 4.2 m/s at the front bumper, 6.8 m/s at the bonnet or 4.6 m/s at a rear hanger. Glancing and vertical loads have lower weights. A fresh hard blow after rebound places both shares of the load on the last clip. Separation requires 3.65 times the initial load, or 4.3 times for the bonnet, and at least 0.20 s of motion. A later chassis speed change above 5 m/s also strains a dangling exhaust.
* The pivot and tip follow the crush field. Gravity, chassis acceleration, bonnet lift and damping advance the swing. A single road ray limits the low end of a bumper or tailpipe and adds wear over sliding distance. Doors keep their pack hinges. Once unlatched they accumulate squared lateral speed changes near the hinge for the existing shear check.
* The released part inherits chassis motion, hinge rotation and some retained velocity from before the strike. It has continuous collision detection, the chassis collision layers and a permanent exception for its source. The convex hull samples 48 indexed vertices per split finish, displaced by the grid. A door uses the existing door sampler. Fine surface folds and holes can differ from the hull. Attached pieces have no individual contact shapes.
* Loads, lever arms, rates and masses are gameplay estimates. A bonnet uses 16 kg, a bumper 8 kg, an exhaust part 5 kg and a front door 32 kg. These masses move from the shell to the loose pieces independently of hub loss and return on repair. The centre of mass stays fixed and Jolt still estimates inertia from the remaining chassis collision shapes. Legacy mirror caps are outside this transfer. One axis per tether and the existing chassis collision skin approximate the attachment. There is no simulation of bolt geometry, under-bonnet equipment or a full exhaust system. Welded body areas, rear bumpers and doors without separate pack hinges stay with the shell.

## Lifecycle

`mounts.joints` holds the swinging body pieces, `mounts.yielded()` counts them and `shell.dangling` holds unlatched doors. `mounts.loose` maps released body pieces and doors to rigid bodies. Existing mirrors and wheels retain their own registries. `car.wreck.heal()` clears the damage and releases, and retiring the controller gives the car its stock body meshes back.

For a matching car, save `wreck.state()`, `shell.panels()` and `shell.mechanical_state()` after the physics tick. Restore in that order after `take()` with the same options and world coordinates. Restoring the panel list alone hides missing parts. The mechanical record also preserves mount work, hinge motion, original release deformation, rigid hulls, world transforms and velocities. For a settled scene zero both velocity entries at indices 1 and 2 of each row in `data.assemblies.loose` as for wheels, then zero the joint rates and door swing. Reload emits no fresh release events.

## Checks and cost

Run `godot --headless --fixed-fps 60 --path . --script tests/anka_parts10.gd`. The test checks triangle counts, a parking tap, progressively torn mounts, door fatigue, a later dent on the source, a second hanger staying intact, road collision, simultaneous hub and panel mass loss, repair, repeated restore and instance isolation. The stock controller failed the capability check. The new run released nine body pieces across three cars and one wheel. The car losing its door, bumper, bonnet and one hub fell from a synthetic 2350 kg to 2263 kg. Refunding the loose pieces early in a fault-injected copy failed all three mass totals.

Append `-- timing` for four runs per setting in alternating order. On a shared Linux cloud host with Godot 4.7.2, three cars each received one synthetic 8 m/s front load. Over 180 headless ticks per run the median intervals were 1.72–1.82 ms with body mounts and 1.35–1.48 ms with the previous settings. The 95th percentile ranges overlapped at 2.34–4.68 ms and 1.81–3.59 ms respectively. These intervals include Jolt and host contention and exclude drawing. First use of the new mode took 125 ms in setup for all three preloaded models in this run. Keep split resources warm for close traffic. Each split finish retains full vertex streams with separate index lists and adds a draw per visible piece.

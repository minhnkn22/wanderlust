# 11.0 · Secondary impacts from detached parts

The `weight` run opts into `loose_hits.heavy` at setup. The `old` switch and
earlier scenes keep their existing wheel and roadside debris handler.
Choose the mode before spawning the vehicles. The released bodies are
tagged for the life of the scene.

## From a released part to a second impact

1. The 10.0 mounts and hubs already transfer mass and velocity to separate
   Jolt bodies. On release, `pileup.gd` calls `track` for a door, bumper,
   bonnet, tailpipe or wheel. The release code excludes the donor chassis.
   The debris listener also ignores the donor by identity.
2. Jolt solves the collision. The tagged part owns the damage calculation
   even when the recipient reports zero contacts. The recipient's general
   chassis callback skips that part. No second impulse is applied.
3. Once per physics step, combine up to six contact points per part into
   one impulse-weighted position and resultant normal per target. Use the
   previous linear and angular velocities and the current arms to estimate
   positive closing speed `u` at the hit. Let `v` be the signed speed
   afterwards, `J` the resultant normal impulse and `k` the sum of the
   inverse masses and rotational terms `(r × n) · I⁻¹(r × n)`. A frozen
   target contributes zero. Estimate normal work in joules as
   `min(u² / (2 k), J (u + v) / 2)`. Rebound reduces this estimate.
4. Ignore approaches below 3 m/s and work below 10 J. A pair stays locked
   for 0.20 seconds after the last contact. Chunks on the same held wall
   or pane share one target ID. Dispatch up to eight strongest released-part
   strikes per step. A fixed eight-entry queue drops excess damage records
   while Jolt and the fixture bolts still respond to every physical impact.
5. Vehicles receive mechanical and panel loads and the usual collision
   signal. A horizontal hit can affect sheet metal or glazing. A vertical
   hit on a weighted chassis uses the contact footprint in local space.
   A downward hit loads the roof. An upward hit lifts the floor rails.
   Loose furniture follows the same vertical rule if the chassis misses
   its contact. A held breakable uses its own fracture model.
   Roadside mounts decide whether to let go from their own transferred
   kinetic energy. A recorded strike can leave the fixture standing.

`secondary` counts delivered part strikes. `work` sums their estimated
joules and `peak` holds the largest. `skipped` counts overload drops.
`hits` also includes legacy furniture debris. Cosmetic mirrors, loose
masonry and tiny glass fragments receive no new damage handler. Work is
an approximation at each opposing pair, especially with simultaneous
contacts, supports or rapid spin. Tangential scraping is outside the
model. The scan scales with the number of loose bodies. The callback
limit bounds count, while fracture cost still varies with geometry.

## Repeatable check

Run from the project root with the imported car assets and Godot 4.7.2.

```sh
godot --headless --fixed-fps 60 --path . --script tests/anka_debris11.gd
godot --headless --fixed-fps 60 --path . --script tests/anka_debris11.gd -- baseline
godot --headless --fixed-fps 60 --path . --script tests/anka_fragments9.gd
```

The first test releases actual Model Y and Defender parts using the existing
joints. To isolate the second contact it then places each released body
4 m from its own target at 17 m/s with gravity off. Five runs produced
five strikes each, 5.87 kJ in total and 2.85 kJ peak. The door and wheel
dented two separate S90s about 100 and 160 mm. The bonnet broke the pane,
the bumper knocked over the bin and the light exhaust hit the sign without
shearing its bolts.

An additional launch sends the same wheel upward at 24 m/s into the
underside of a weighted Model Y. Its chassis reports zero contacts, forcing
the loose part to supply the strike. An estimated 7.76 kJ lifts one rail by
31.6 mm with zero roof crush. A second upward launch uses the detached bin
and checks for one more floor pulse. A separate overload check sends twelve
box proxies to twelve bins together. All twelve bins release and eight strikes
are logged. The baseline command times only the initial five launches with
the earlier listener. The 10.0 checkout fails the capability check.

Median of five runs per mode on a shared Linux host, in microseconds per
listener call. Each run samples 55 consecutive physics ticks and includes
synchronous damage and glass fracture. This excludes the Jolt step, rendering,
the initial joint releases, the upward strikes and the overload check.

| Listener | Median | 95th percentile | Maximum |
| --- | ---: | ---: | ---: |
| Earlier | 30 | 69 | 3,026 |
| Heavy parts | 60 | 141 | 5,754 |

The slowest individual heavy call took 19.66 ms, longer than a 60 Hz frame.
These wall times include host scheduling noise. The per-step limit alone
cannot guarantee a frame rate during synchronous fracture.

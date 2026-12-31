# Bent suspension links

Attach a `Wreck` and set `adaptive`, `dynamics6` and `pair_crush` on the free chassis before `take()`. A hit applies work to each nearby wheel according to its distance from the impact. Even with little visible damage to the body, a blow near the axle can bend a suspension arm and shorten the spring. Additional blows retain the bend and can buckle the corner or tear the wheel away.

* `mechanics.bend[key]` gives the permanent horizontal displacement of the arm in local metres. `mechanics.offset(key, car.wreck.wheel(key))` combines the arm with the surrounding metal. On each horizontal axis the larger displacement wins, preventing double counting. This changes the spring ray, contact lever arm, collision stop, visible wheel and hub. The existing alignment model derives toe, camber, grip loss and steering response from this position.
* `mechanics.drop[key]` gives the extra loss of unloaded spring length in metres. It supplements the ordinary wear and flat tyre terms. The load solver determines how far the body actually settles.
* Call `mechanical_state()` and `restore_mechanical(data)` alongside the existing wreck and panel state. Both the last attached pose pending release and each detached wheel can be saved. A released wheel starts at its last visible rim centre with the same orientation. Restore older saves with zero extra link deformation. Call `car.wreck.heal()` to repair.

## Evidence and limits

The pack supplies the pivots and radii. Link travel, the 395 kJ local work scale, the additional spring loss of up to 18% of pivot height and the release thresholds are gameplay estimates. The model uses one ground ray per wheel. It has no separate arms, rack joints or simulation of a tyre catching in the arch. Only the free chassis retains this extra deformation.

Run `godot --headless --fixed-fps 60 --path . --script tests/anka_suspension8.gd`. In the synthetic 175 kJ corner test, the S90 had 135 mm of wheel setback and 30 mm of additional spring loss. Opposite-side impact on the taller Defender gave 145 mm and 32 mm. The test also checks changed yaw, repeat impacts, hub release, repair and saves on either side of detachment.

On a shared four-core Linux host, two headless 120-tick runs with both vehicles driving on a level road after the first corner hit gave median tick intervals of 1.07–1.18 ms with the earlier response and 1.08–1.12 ms with pair response enabled. The runs alternated order at fixed 60 Hz. The ranges overlap. These measurements exclude rendering and the initial impact.

## Disconnected steering and seized wheels

Enable `multi_crush` alongside the options above before `take()`. The same local damage fraction drives three stages of failure. The thresholds, residual toe, friction and cover tension are estimates for play.

* At 40% damage a front wheel loses its steering link. `mechanics.broken` stores the retained angle in radians. Alignment from the bent suspension still adds toe and camber. Changing the steering input affects the surviving wheel. The damaged hub keeps its direction even when airborne.
* At 59% the bearing seizes on either axle. A key in `mechanics.locked` means the tread stops rotating and the hub receives no drive torque. When loaded, the contact opposes sliding in both directions, limited to 88% of the available grip and a fraction of the impulse to stop. At 100% the hub comes away and leaves both failure lists. The two lists survive a save and clear on repair. A save predating this mode restores with neither failure.
* A supported split bumper cover uses its existing tip probe to determine ground contact. `mechanics.drag` is the current resistance in newtons. Applied at the torn edge, the force opposes translation and rotation at that point. It rises from 42 to 212 N and tapers near rest. This assumes flat ground and the fitted Model Y cover. It requires `latch_failure`.

When the front or rear and a flank deform over the same cells, `wreck.fold_corners` adds a diagonal vertical crease up to 105 mm. The smaller local displacement bounds the rise. The nominal crush and energy law stay the same. Simultaneous plastic loads can set `patch.batch` on `wreck.press` and call `wreck.flush_batch()` once after the last load, before any collision report. This advances the compressed columns on each hit and rebuilds the displacement field, glass, tyres and drawn shape once for the group.

Run `godot --headless --fixed-fps 60 --path . --script tests/anka_mechanics9.gd`. The saloon and utility fixtures use 175 kJ at a front hub to break one link, then another 76 kJ to seize the wheel. The saloon test releases it after another 235 kJ and verifies repair and reload. On the same flat road, the Model Y cover scraped for 68 of 80 ticks. The speed at the end was 13.134 m/s versus 13.187 m/s with 8.0 drag. A front and side strike added 72 mm of vertical crease at the measured sample. Batching and restoring the same two strikes reproduced the same grid bytes.

Append `-- timing` for two runs per mode in reverse order on the second pass. Across 120 headless ticks with three cars, one broken link, one seized wheel and a dragging cover, median callback intervals were 1.87–2.18 ms versus 1.35–2.43 ms using 8.0 at the same applied work. Concurrent jobs on the shared four-core Linux machine affected both timings. The ranges overlap. This measures driving after the strikes and excludes rendering.

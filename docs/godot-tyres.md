# Road wheel contact in Godot

The original Model Y rig already carries the front and rear rolling radii
(355.95 and 362.95 mm), lateral pivots and a 2.89 m wheelbase. See the
[vehicle calibration](../lab/vehicles/README.md) for the distinction between
manufacturer references and fitted details. No new source art is used.

The native renderer negated steering input and applied a fixed 0.44 rad
lock to both front wheels. The car actually turns about positive Y for
positive steering, with a speed-dependent limit. Now the wheel extensions
meet at the rear axle's instantaneous turn centre as in src/play.js. Each
wheel rolls by speed times elapsed seconds divided by its own radius. The
five unlit contact planes from src/modelY.js cancel suspension motion like
the wheels. Detection assumes isolated horizontal mapped transparent meshes
within 8 cm of road level in the player export. Check this on a new rig.
The implementation assumes front steering and a centred two-axle frame.
No independent tyre slip, bank deformation or moving ground is simulated.
Handling inputs, game state, profiles and browser code are unchanged.

Run node godot/check.mjs against a generated project. The tyres case checks
192 component transforms across 16 steering and speed combinations. For
Metal comparisons run godot/tests/tyre_views.gd with --path pointing to a
scratch build and -- --capture-trial followed by an existing directory.
The fixed poses exaggerate body roll to isolate suspension from the road.
[Matched views](../records/runs/engines/tyres) show opposite locks at a dry
shop and wet pier. Draw counts matched for all six poses. This says nothing
about sustained performance or the driver's perception of handling.

The isolated tyre test loads vehicle metadata only. Full scenery setup needs terrain shaders omitted by the small headless fixture. The focused fixture passed after removing that unrelated dependency.

## Verification on b8cc996

The generated project passed all 41 native entries. An additional isolated
manual-input check then passed both directions over 15 updates per turn.
The sampled assisted replay stopped at the pier. The signed macOS export
rendered all 15 fixed views and passed low-sun checks. The 40 fps capped
drive had two long frames with CPU tests running and one 148 ms gap on a
solo repeat. The latter test script reported 12 objects at shutdown. No
causal attribution or frame-rate improvement is claimed. See the
[replay log](../records/runs/engines/tyres/verification.log).

Review found that residual yaw at very low assisted speed can request a
turn past the physical steering limit. Clamp only the displayed central
angle before solving the two wheel angles. Both directions held the model
limit with 1.28 and 1.55 rad inputs in the focused test. The assist path
and motion simulation are unchanged.

## Final runtime 8017dbc

Rebuilt the signed macOS app after bounding assist. Repeated the 15 packaged
views, six wheel captures and assisted approach to a full stop at the pier.
The additional sine check verifies spin direction as well as magnitude.
The browser's arcade handbrake and slide effects are out of scope. Parking
still needs a separate comparison of actual tyre paths with the displayed
steering geometry because the controller rotates around mid-wheelbase.

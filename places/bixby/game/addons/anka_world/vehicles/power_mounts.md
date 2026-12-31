# Drive unit supports

The structural chassis can shift a rigid drive unit within the existing
[stock bay](bay.md). The same displacement and rotation move the visible
block and determine how far each rubber support stretches. The mount
failure count limits the torque sent to connected wheels.

## Handoff

Fit the bay after `car.wear(wreck)`. Use the same instance in
`FreeChassis.bay` and set `adaptive`, `dynamics6`, `weighted` and
`structural` before `take()`. The street does this in
`tools/impact/block_run.gd`. An unfitted bay has no drive unit.
The 11.0 comparison leaves the bay following the original sheet deformation.

Read `power_mounts.offset` in chassis-local metres and
`power_mounts.rotation` in radians. `failed` counts severed mounts.
`power` is the available fraction from mount integrity alone.
`mechanics.power` also includes axle, hub, drive and thermal damage.
`mechanics.connected(key)` supplies the corresponding per-wheel fraction.
Keep `mechanical_state()` with the wreck snapshot. Restore it after the
chassis handoff. This restores the pose, plastic slips and accumulated
tearing, with stationary relative motion. The next physics tick can
continue settling. Healing the wreck resets the supports. Retirement
clears the shader override and disconnects the listener.

## Model and assumptions

The body already carries the drive unit's share of total vehicle mass.
The internal solver reads the velocity change at the nominal unit centre,
including the chassis spin acting on its lever arm. It also reads the change
in angular velocity. It subtracts both in chassis coordinates, once per
physics tick. Four spring and damper forces act between the rigid unit and
four points in `Wreck.at()`. A changed grid moves those anchors even during
a stationary press. Summing the forces and their moments drives relative
translation and rotation in four substeps at 60 Hz. The maximum substep
is 1/240 s and the maximum integrated time per call is 50 ms.

| Estimated quantity | Combustion | Front electric |
| --- | ---: | ---: |
| Supported mass | 208 kg | 96 kg |
| Diagonal inertia X, Y, Z in kg m² | 13, 16, 12 | 4, 9, 7.5 |
| Lateral, vertical, longitudinal arm in mm | ±265, −38, ±213 | ±320, −38, ±166 |
| Initial rate per support | 295 kN/m | 195 kN/m |
| Damping per support | 1,870 N·s/m | 915 N·s/m |
| Elastic travel | 35 mm | 29 mm |
| Additional cumulative slip to rupture | 42 mm | 35 mm |

Upright preload balances normal gravity. The elastic rate rises
quadratically by up to 42% at yield. Further extension moves the rest
position and weakens the support. Accumulated slip in any direction
continues tearing it. A ruptured support contributes no force. The tray,
hoses and bulkhead are approximated by a weaker damped restraint about
the mean anchor displacement, plus bounded travel and rotation. Even
after complete rupture the block stays in the car.

The combustion torque fraction is 1 with sound supports, 0.61 with one
rupture and 0 after two. The front electric unit controls an estimated
half of total torque, leaving half available from the rear. Both fractions
act on the common drive request. Axle-specific electric torque allocation
and a separate hybrid motor are unmodelled.

The pivot comes from the existing bay fit. UV.x marks either the cast
block with its fixed accessories or the front electric housing underneath
the storage tub. The shader transforms these rigid vertices and normals
once, using an instance-specific pose. The remaining vertices use the
11.0 crush field. The engine adds no additional surface or draw call.
The existing fit, external mesh measurements and asset references are
in [bay.md](bay.md). Internal dimensions, forces, inertia, travel limits
and torque reductions are gameplay estimates. No matched engine-bay
photographs or instrumented mount tests have validated them.

This is a one-way internal suspension. Jolt supplies carrier motion and
retains the full vehicle mass. There is no separate Jolt engine body or
second contact impulse. A Jolt joint with another rigid body would also
require a mass split and new vehicle inertia and collision filters. The
current approach reuses the existing shell field and power model. It
approximates small-angle rotation with bounded local Euler components.
Contact with hoses or a torn bulkhead can produce visible intersections.

## Verification and cost

Run `godot --headless --path . --fixed-fps 60 --script tests/anka_engine12.gd`
and append `-- timing` for alternating cost samples. The test exercises an
invented carriage, all three stock bays, opposite impulses, the shader pose,
the live free-chassis torque path, repair, retirement and saved damage.
A 104 kJ synthetic front press 280 mm off centre tore two supports in each
stock layout. After 55 ticks the Defender block had shifted about 37 mm
rearward and 63 mm down. A separate prescribed 17 m/s stop tore four
supports on all three models. The 11.0 checkout fails the capability check.

On a shared Linux host under Godot 4.7.2 headless, 23 alternating batches
of 50 updates after warmup yielded the following microseconds per tick.
The baseline sets the same synthetic carrier speed with no unit update.
The active column includes shader parameter writes. Both exclude Jolt
integration, rendering and geometry updates. Scheduling noise affects timing.

| Model | Baseline median (range) | With supports median (range) |
| --- | ---: | ---: |
| Model Y | 0.14 (0.12–0.16) | 16.30 (14.00–17.44) |
| Defender 110 | 0.14 (0.12–0.58) | 16.20 (15.48–32.78) |
| S90 | 0.14 (0.14–1.24) | 17.68 (13.98–27.24) |

The inspection reel uses a fixed rig with the bonnet and bumper hidden.
Both views receive the same prescribed lateral jolt or offset press.
The sheet settings are identical to isolate the mount response. These
loads are distinct from the moving street collisions.

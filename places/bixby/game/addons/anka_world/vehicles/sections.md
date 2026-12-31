# Yielding frame sections

Call `wreck.enable_sections()` after creating the wreck and before `wear()`,
`restore()` or the first impact. Without this call `wreck.sections` stays
null and the previous panel and floor behaviour applies. The section model
uses the same car sheet and body bounds as the panel grid. All positions
are local to the car, with Y up and −Z forward.

* `wreck.at(p)` samples the total displacement in metres. It already includes
  the displacement from `wreck.sections.offset(p)`. Use the latter by itself
  for hard points attached to the frame. `wreck.depth` tracks local panel crush.
* `sections.front` and `rear` report the larger permanent displacement of the
  two end members in metres, including vertical bend. `cabin` is the maximum
  combined axial and lateral stroke of a cell member. `twist` is the front
  transverse slope angle minus the rear angle in radians.
* `sections.work` counts joules spent on horizontal frame deformation.
  `Wreck.state()` saves that work, stroke and bend. Floor strokes stay in
  `rails`. Loading an older state preserves its rail strokes and begins with
  zero horizontal frame damage. `heal()` clears both.

## Load paths

Once the contact solver has removed the elastic part of a blow, one call
to `Wreck._press()` divides the remaining work E. For a unit load direction n
the axial allowance is 0.25 E n.z² and the lateral allowance is 0.12 E n.x².
The longitudinal split uses the centre of the contact width clipped to the
car, transferring at least 6.5% to the far rail. Side loads follow the struck
sill or end according to position. Fully yielded members return excess
work to the contact columns. Only the work actually spent is deducted.
Local sheet dents and roof loads bypass these members. The existing shell
solver supplies four lower rail lifts at its own cost. Jolt still carries
the car's mass and receives the original impact impulse once.

Each end rail loads the stronger cell rail on the same side in series.
For force F = A + B d at permanent stroke d, work from the current force
Fi to a new peak F is (F² − Fi²) / (2 B). Solve for the common peak using
the available work. Clamp each member's share to zero below its own yield
force and to its remaining capacity at full stroke. Left and right shorten
independently. Opposing hits progressively use the same cell stroke.
Lateral movement follows the same work integral separately.

| Estimated member | A (kN) | B (MN/m) | Limit (mm) |
| --- | ---: | ---: | ---: |
| Front axial | 145 | 2.37 | 232 |
| Rear axial | 171.1 | 3.3654 | 232 |
| Cell axial | 435 | 4.61 | 105 |
| End lateral | 68 | 1.14 | 168 |
| Cell lateral | 128 | 2.15 | 168 |

The old end curves include rail collapse. With separate rails, the remaining
panel hardening is multiplied by 1.50 at the front and 1.37 at the rear.
These factors, member laws, work shares and interpolation dimensions are
gameplay estimates tuned against the existing
[crash probes](../../../tests/anka_wrecks.gd). They are shared across cars.
Individual frame dimensions and stress curves remain unmeasured.

## Body and contacts

Load above or below the estimated 0.44 m rail height adds a signed bend
proportional to stroke. The field interpolates between the two rails at 12%
and 88% of body width, and along the car through 13%, 30%, 70% and 92% of
body length. The cell carries 16% of the neighbouring end rise at each
bulkhead. Horizontal crush fades up the pillars to 12% at 1.31 m.
The displacement enters the grid after the cached panel fields. A batched
contact can therefore rebuild the mesh and collision skin once.

With an adaptive skin, a typical nose strike uses 21 lower convex cells
split at two bulkheads and one upper cell. Side and roof damage can increase
this to 42 lower and 12 upper cells. The hulls sample the same displacement
at coarse stations. The lower and upper faces rise together, with additional
roof crush where applicable. Small dents and local folds can fall between
samples. The chassis remains a single rigid body. This model estimates
residual shape and omits separate vibrating members, tearing, weld failure
and internal stress propagation.

## Reproduce

Run `godot --headless --path . --fixed-fps 60 --script tests/anka_sections12.gd`.
The test fails on 11.0 with the missing frame model. Synthetic loads check
mirrored twist, diagonal work, stroke limits, yield transfer and splitting a
hit into five steps. A panel-only control at matching stiffness verifies the
deduction of frame work from the crush columns.

Using the [NHTSA measurements](../../../SOURCES.md#crashes), the Model Y
at 15.73 m/s and 2163.5 kg gives 414 mm six-station mean front crush against
409 mm in test 11288. Front wheel setback is 74 mm against 95 mm. Glass
stays intact. The side and rear tests use other cars as stand-ins. At 27 kJ
the door moves 200 mm against 194 mm and the sill moves 151 mm against
107 mm in test 10083. The 44 mm sill error is near the 50 mm tolerance.
At 83 kJ the rear moves 174 mm against 160 mm in test 5088. These are
calibration checks. Matched-camera validation remains open.

On the S90, opposite offset presses of 205 and 92 kJ plus a 60 mm corner
lift rebuilt the skin once. Jolt rays found the nose 447 mm farther in
and the underside 53 mm higher against a 60 mm field sample. A binary
save and reload reproduced the full grid and twist. Repair restored the
original nose contact.

Append `-- timing` for alternating frozen Model Y bodies, with and without
sections. Each sample includes a 205 kJ offset press, visual wear and a
reused hull update. It excludes repair, rendering and Jolt stepping.
On shared Linux with Godot 4.7.2, discarding four warmup pairs and keeping
23 pairs gave 3.31 ms median (2.99–11.56) without sections and 5.49 ms
(3.69–31.82) with them. Concurrent jobs made the upper tail noisy.
Target-device frame time during simultaneous impacts remains unmeasured.

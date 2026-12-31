# Moving vehicle contact

Set `adaptive = true` and `pair_crush = true` on **both** free chassis before `take()`. Each needs a Car wearing a Wreck, a common physics world and reciprocal collision masks. Use `dynamics6` for loaded tyres and independent axles and optionally `yield_mask` for the fixed-barrier solver. See [suspension](suspension.md) for how the same switch enables bent arms. Leaving the switch off retains the existing rigid response.

## Angled collisions and pileups

For 9.0 also set `multi_crush = true` on each participating body **before** `take()`. Cars with different contact modes use ordinary Jolt contact with each other. The earlier mode remains available for direct comparisons.

The first enabled body in each world finds potential pairs. Each adjacent pair shares one contact and one temporary exception. The sweep identifies the first axis to overlap. On each box the solver finds a strip near the supporting edge and clips the two strips against each other along the tangent. Their common centre locates the strike, including when a corner catches a long side. Each physics update recomputes the overlap in that direction as the cars slide and yaw. A diagonal hit within floating-point tolerance of 45° uses the end material consistently under mirroring.

Each link retains the two material laws below. The solver shares linear and angular velocities across all active links and alternates their order at each substep. Every impulse acts equally and oppositely at one world point. The next link sees the speed left by the previous impulse, including the rotation caused by friction. The normal load stops when the motion reverses, a travel limit is reached or contact is lost. After all links advance, two or more simultaneous presses on one car update its work grids separately and rebuild its bent surface once. The glass, tyres, suspension and collision callbacks then see the shared result. Removing a car releases only its attached links.

`pair.count` is the number of active contacts. `pair.peak` is the highest simultaneous count since the body was taken over. `pair.total_work` is the cumulative plastic work allocated to this chassis by progressive car contacts, in joules. Other readings describe the latest link processed. The same chassis can emit one signal per finished link in the same tick. Wait for `pair.active` to clear on every car before saving.

The moving contact remains a lower-box approximation. It keeps the initial world normal through a short pulse and sweeps translation, so new contacts caused entirely by rotation may be missed. The 9.0 strip depth of 16 cm and minimum overlap of 15 mm are estimates. In addition to direct strikes, a closing speed of at least 0.65 m/s and tangential slip of at least 4 m/s can start a sideswipe. A quarter of the friction loss contributes to panel damage. The other screening limits on height, body tilt and proximity still apply. A roof strike or a pre-existing overlap stays with Jolt. The candidate search remains quadratic in the number of participating vehicles. Enable this on nearby vehicles.

### Reproduce

Run `godot --headless --fixed-fps 60 --path . --script tests/anka_pairs9.gd`. Two cars hit opposite sides of a third. The test measures momentum and kinetic energy through first separation with no road, damping or detachable wheels. It also checks mirrored and reordered launches, one car retiring during a hit, collision masks, a sideswipe with 9 m/s tangential slip and a parallel near miss. At 2 m/s closing speed the sideswipe moved the contact station 19 mm and assigned 3.45 kJ of crush across the two panels.

Append `-- sweep` to run 100 angles from 25° through 65° at 13–21 m/s plus three symmetry and order cases. All 103 trials loaded both sides over multiple ticks. The final kinetic energy plus plastic work stayed below 93% of launch energy. Tangential slip and the rigid handoff dissipate additional energy. The maximum drift in total momentum was below 0.024 kg·m/s. The measured spin during loading reversed under mirroring. The later rigid contact can change its magnitude.

Append `-- batch` to compare two plastic presses on a front corner with and without a single shared refresh. The resulting deformation grids matched byte for byte in all 126 pairs of trials. On a shared four-core Linux host, 40 timed samples after warm-up on each of three models gave median times of 7.5–10.3 ms for two independent refreshes and 4.4–7.9 ms with one refresh. These timings exclude rendering, physics integration and collision hull uploads. Use `-- timing` for alternating 8.0 and 9.0 runs over the same ten callback intervals around impact. Concurrent jobs affect these timings and a pileup can exceed a 60 Hz frame budget.

In four alternating runs per mode under concurrent software rendering, ten wall-clock intervals around the 45° hit took 123–201 ms with separate 9.0 refreshes and 161–253 ms with a shared refresh. Sampling main-thread CPU time separately gave overlapping ranges of 81–110 and 62–116 ms. These trials do not establish a speedup for the whole scene.

## Original pair mode

The two moving lower hulls are swept over a physics tick on their four horizontal separating axes. The first eligible participant temporarily takes only this pair out of Jolt's rigid collision solver. The contact keeps the world normal and both local contact stations. Each tick, their current midpoint receives equal and opposite impulses. The effective mass includes the rotational response of each body about its displaced centre of mass. Motion is integrated in steps no longer than 0.8 ms. Tangential friction is limited to the impulse required to stop local sliding, up to an estimated 28% of the normal impulse.

The two faces act as springs in series. Each uses the A and B coefficients for its struck surface in `wreck.gd`, scaled by the common loaded width. Previous displacement at the station raises its initial force. At force F, the work left in one face is the larger of zero and (F² − A²) / (2 B). Solving for the common force from the sum gives the work assigned to each car. A softer panel can take most of the damage. Two fresh faces with equal coefficients share work equally even if the vehicles have different masses. Each increment updates the deformation grid and collision skin. A speed fraction of 0.14 is reserved for rebound, an estimate. Friction, wheels, subsequent rigid contact and detached parts also affect the final motion.

Each chassis emits one `collision(at, speed, energy)` at the end of loading with its own plastic work in joules. Use one report for a shared sound. Read `shell.pair` for the last compliant strike.

| Reading | Meaning |
| --- | --- |
| `active`, `hits`, `peer_id` | In progress, cumulative starts, other chassis instance ID |
| `point`, `normal`, `local_point`, `face` | Shared world contact, inward world normal for this body, station in body space and Wreck face |
| `incoming`, `elapsed`, `ticks` | Initial closing speed in m/s, integrated loading time in seconds, sampled ticks |
| `applied`, `impulse` | Normal impulse magnitude and full world impulse vector including friction in N·s |
| `work`, `other_work` | Work assigned to this car and the other car in joules |

Only settled vehicle damage should be saved. These readings and temporary contact exceptions are transient. Retirement, freezing a participant or removing a collision mask aborts the pair. A continued manifold after handoff cannot repeatedly claim the original work. A subsequent collision after separation and the rebound window can damage the car again.

## Original scope and cost

The existing Godot/Jolt solver retains the suspension, other bodies and final rigid contact. Its normal contact report arrives after rigid resolution, which is too late to spread that same impulse through several steps. The optional sweep uses original lower boxes for detection and the existing damage grid for local resistance. It approximates intrusion at a prior dent. It assumes upright, roughly parallel or perpendicular cars with an end participating, an overlap of at least 13 cm and at least 4 m/s normal closing speed. Screening is limited to 8 m centre distance and a 38 cm height difference. The local candidate scan is quadratic across the opted-in nearby cars. Each chassis can be in one compliant pair at a time. Other simultaneous contacts, very oblique approaches, roof contacts and initial overlaps stay rigid. The load stops after 125 ms or at estimated travel limits, half a hull half-length at the ends and 80% of the half-width at the sides. Jolt handles any remaining approach. These estimates are for play.

Run `godot --headless --fixed-fps 60 --path . --script tests/anka_pairs8.gd`. This compares crossing direction and creation order, head-on, rear, repeat, disabled and interrupted contacts. A three-car queue also checks that the middle car releases its first partner and transfers momentum to the third car. In the gravity-free crossing test the two bodies absorbed 35.57 and 90.89 kJ in their metal over three deformation updates. Mirroring changed each result by less than 0.2 J. The second rear-end strike increased existing peak nose crush from 22 to 40 cm.

Append `-- timing` for four alternating runs per setting. On a shared four-core Linux worker, eight callback intervals around the crossing took 25–88 ms total with the switch off and 56–103 ms on. The slowest individual interval in the revised runs ranged from 14 to 44 ms. Concurrent jobs affected both settings. These are headless wall times including scheduling, vehicle damage and physics, excluding rendering. The additional grid and hull updates can exceed a 60 fps frame budget.

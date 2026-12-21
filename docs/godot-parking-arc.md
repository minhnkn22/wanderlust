# Manual parking arcs

The browser-derived manual motion advanced the vehicle centre along a
filtered heading. In a slow turn this sweeps the rear wheels sideways even
after the steering geometry is correct. The manual controller now integrates
a circular chord at the rear axle and returns the midpoint between axles to
the existing contact and camera consumers. Speed is treated as signed
rear-axle speed in this regime. Both front wheel angles and individual
rolling distances follow from the same curvature and metric rig pivots.

Use the [existing vehicle fit](../lab/vehicles/README.md). No added assets.
This is a kinematic approximation on flat pavement, not measured tyre data.
The full effect below 4.2 m/s fades to zero by 7.5 m/s. These thresholds
are tuning choices. Steering, power, yaw response, dynamic heading, saves,
assistance and Three.js stay unchanged. The handbrake retains dynamic
motion. Rolling animation estimates free rolling even under braking.
The controller still checks proposed poses, without continuous swept contact.

## Reproduction

Run node godot/check.mjs against a current generated project. parking_arc.gd
measures the absolute lateral component of each rear axle displacement in
the midpoint orientation, in local metres. Both locks, both directions and
30/60/120 Hz start at 2.4 m/s with 24% pedal for one second. Across 12 cases
the former 0.78–1.05 m accumulated lateral motion fell below 0.01 mm. This
is numerical consistency near the local origin, not physical accuracy.

Run parking_arc_views.gd with --capture-trial and an empty directory after
the Godot argument separator. [Recordings](../records/runs/engines/parking-arc)
compare the same forward Moonbucks and reverse pier inputs with 52de23a.
The fixed camera follows neither the car nor the driver. Traffic is disabled
in these poses. The shop roof glass looks unusually clear from above in
both versions. Optical appearance and the underlying driver feel need a
human playtest.

With the revised reverse trajectory the pump masks the projected centre of
the far bollard at the shop left-turn sample. The camera check now uses a
point 4 cm toward image left on that pose, inside the 8 cm yellow shaft in
src/services.js. The colour threshold is unchanged. The revised shop day
and existing rainy pier replay pass.

## Package and remaining collision issue

[Final checks](../records/runs/engines/parking-arc/checks.log) include all 42
native entries, 954 browser comparisons of yaw, heading, speed and steering
(not position), signed macOS export, 15 views and low-sun contrast. First
reverse activation reached 564 ms during the initial shop run, 44 ms on
repeat. A sustained frame rate was not established.

Both render trials expose an existing collision omission. Run the pier leg
of parking_arc_views.gd and transform the [measured post](godot-parking-motion.md)
at preset-local (1.023, .65, 3.985) into final car coordinates. Flow.contains
reports true on both 52de23a and fb3b908. The final two log rows are in that
order. Parking geometry does not itself supply missing obstacle data. Next
derive collision for thin street fixtures from their source placement and
check boarding, reverse, walking and assist against those same obstacles.

## Stop follow-up

Independent review cleared the parking geometry through bd74750. A later
stop test found an exception to the stationary assumption. After braking
in a turn from 5 and 10 m/s, releasing the handbrake caused 8.7 and 15.9 mm
of translation as the slip correction continued rotating the parked car.
At zero speed, let the heading settle without correcting body yaw. The added
stop tests held both orientation and position for two seconds after release.
Test the blend into ordinary driving at 15–27 km/h and handbrake changes
during the next owner playtest. These remain tuning questions.

Final runtime 738d32c passed package signature, checksum, 15 views, low-sun
contrast and both parking replays from parking_arc_views.gd. In an added
60 Hz sweep at 35% throttle, rear lateral speed rose from near zero at 4 m/s
to 0.48 m/s at 8 m/s at quarter rack and 2.02 m/s at full rack. The latter
two values match the old controller. The blend reduces scrub in parking
turns, without solving it across the entire speed range. The binary
handbrake transition is still a possible source of a sudden change in feel.

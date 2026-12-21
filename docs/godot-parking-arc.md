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

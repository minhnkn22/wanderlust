# Walking between pavement and sand

The two beach approaches expose different step heights in the existing
collision bake. No coordinates are used in the camera controller. While
the stride controller is still taking up a step, limit the existing
smoothed ground-follow movement to 1 m/s. The usual slope response,
camera cuts, airborne movement and body placement stay independent.
The speed is a comfort choice, not a measured human gait parameter.

[Before](../records/runs/engines/beach-steps/before.log) and
[after](../records/runs/engines/beach-steps/after.log) use the same
retained Vegetation-0abf186 geometry, with input through Game.advance.
Run godot/tests/beach_steps.gd headless with --capture-trial after the
argument separator, or use node godot/check.mjs with a generated project.

At 17865 the 233 mm step reached 1.416 m/s peak vertical camera speed.
The revised response reached 1.0 m/s across both directions, walking
and running, at 30, 60 and 120 Hz. The 110 mm step at 15339 was already
slower and all 12 measurements stayed unchanged. Endpoint and step-height
values match at logged precision. Each run settles within 5 mm after
0.6 s. The separate beach access, sand tracks, contact, locomotion and
six-location controller tests also passed.

This measures the first-person eye at two access points. It cannot prove
perceived comfort, animated shoe clearance or performance on hardware.
Check both approaches in the assembled beach pass before release.

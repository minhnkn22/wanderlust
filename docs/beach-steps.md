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

## Signed beach comparison

After the visual handoff, run
`godot/tests/mac_environment.sh "$BUILD" "$OUT" --shore`
with an absolute build directory and a new output folder. This adds a
third capture with beach detail disabled while vegetation stays enabled.
It checks the same sand patches as the existing shore replay in two
locations, with matched camera, hour, rain and resolution. It rejects
a missing effect or differences confined to a few pixels. It cannot
establish realism, correct placement, wave movement or walking contact.

Negative controls on the retained pre-beach package gave mean RGB
changes of 0.021 at the pier and 0.003 at Carbon for vegetation alone.
Both failed the sand gate as intended, as did identical inputs. A local
synthetic ten-code perturbation inside each crop passed. Altering only
the recorded hour or rain was rejected. Actual beach results still
require the signed candidate and its --no-shore control.

## Footfall placement

The fixed gait clock assumes cycles of 1.47 and 3.02 m. The two rigs
actually walk in cycles of 1.52 and 1.31 m and run in 2.22 and 2.28 m.
The former marks could belong to the raised foot. The integrated renderer
samples the supporting shoe after animation, 45% along the ankle-to-toe
segment. An 85 mm vertical threshold and a 12 mm height difference avoid
marking during ambiguous swing. These are fitted tolerances for the two
rigs, not a pressure model. The footprint shape and facing approximation
are unchanged. Controller-only tests keep their gait fallback.
The [contact regression](../records/runs/engines/beach/shoes.log) found
188 alternating contacts over 16 walks and runs across both beaches.

## Review follow-up

A sustained steep grade could repeatedly trigger the old camera reset
if the stride spring remained active. Neither approach reproduced the
reset. The filter now eases out of the step cap over 16–29 cm of lag.
An added three-second climb and descent at 2.8 vertical m/s tracked at
both 60 and 120 Hz, with a maximum lag of 21.5 cm, below the 38 cm cut
threshold. The original 24 approach cases passed again. The 233 mm step
still peaks at 1 m/s. Actual shoe pressure on slopes remains unmeasured.

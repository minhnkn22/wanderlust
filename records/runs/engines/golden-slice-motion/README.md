# Golden slice motion and ground contact · 21 December 2026

Retained evidence for [the motion, contact and street light pass](../../../../docs/godot-motion-feel.md).
Mac mini M2, 8 GB, Godot 4.7.2 Forward+ on Metal, 1280 × 720 window,
isolated profile. "Before" is the unmodified Studio-627598e project.

- `matched-day.webp`: the walker at lane, sidewalk, kerb, ocean sidewalk,
  pier lot and kerb ramp, same camera, before above and after below. Every
  "before" frame taken from the road side also shows the opaque lamp wash.
- `matched-night.webp`: 21:00 at station 16872, lane and sidewalk. Before
  above, after below.
- `jump-side-before.webp`, `jump-side-after.webp`: side view of a jump.
- `real-input-motion.json`: summaries from `godot/tests/motion_trial.gd`,
  real key events at capped frame rates, both avatars and the car.
- `contact-probe-after.txt`: worst gap between the sole and the highest
  drawn surface by surface and lateral, 1,500 unblocked positions.
- `native-suite.log`: the full `node godot/check.mjs` run on the candidate.

The player's own screenshot and the real-world reference photographs were
inspected privately and are not stored here.

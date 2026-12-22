# Dusk study · 22 December 2026

Evidence for [the dusk hand-over study](../../../../docs/godot-dusk.md). Branch `feat/dusk-study` from `7eb0c83`. The initial study used headless Godot 4.7.2. The follow-up used native Metal on the M2 Mac mini.

| File | What it is |
| --- | --- |
| [dusk.log](dusk.log) | `godot/tests/anka_dusk.gd`: the rig's output every tenth of an hour for two regions under both hand-overs, and 26 checks |
| [tests.log](tests.log) | That run, the unchanged `anka_lighting` test, two deliberate faults and the expected pin failure |
| [SHA256.txt](SHA256.txt) | Digests of the two logs |

## Read with care

- Model values are linear display radiance for a cloudless mean sky. They are not pixels.
- The fixed comparison covers one camera. The motion comparison remains open.
- The reference for how fast twilight falls was not traced to a publisher.
- The native suite, the build and the browser checks were not run.

## Fixed Metal comparison · d991801

[Measured values](fixed.log) use full-frame display luma from 1280 × 720 PNGs. The reports [original](baseline.json) and [trial](trial.json) record native cameras, lighting profiles and renderer counts. Retained frames show 18:12 and 18:18 for each curve. [Digests](fixed-sha256.txt) cover all 14 source images. These are native game renders.

Both fixed runs exited zero with no logged renderer errors. A separate 489-frame original run reported nine Metal fence timeouts starting after walk-dusk-119. The trial was skipped. Active host swapping coincided with the errors, but the cause remains unknown.

## Moving repeat · 37d2455

Both [baseline](motion-baseline.json) and [trial](motion-trial.json) ran offscreen on M2 Metal using the 489-frame procedure. The cameras and clock matched, both logs were clean, and all images passed blank-frame checks. The strict verifier failed first at walk-21-01. The separate [diagnostic](motion-differences.log) lists every changed control, with mean absolute RGB change (rounded to six decimals), maximum channel difference and bounding box. Sixteen night frames differed, peak 3/255, maximum mean 0.000020. No day or stationary control changed. No tolerance was added.

The diagnostic continued after the exact-control failure using dusk_pair.read_frame and the same peak luma calculation. The largest adjacent-frame changes were 0.910 and 1.007 on foot at frame 59, then 2.032 and 2.079 in the car at frame 64, original then trial. Motion and lighting both affect whole-frame luma. This result does not show improved continuity. The six-minute fall at the fixed house repeats the shorter run. Keep version 1.

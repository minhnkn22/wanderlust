# Dusk study · 22 December 2026

Evidence for [the dusk hand-over study](../../../../docs/godot-dusk.md). Branch `feat/dusk-study` from `7eb0c83`. Apple M2 Mac mini under heavy swap, Godot 4.7.2 headless, no renderer. The only measured pixels are the earlier [window light sweep](../window-light/pixels.txt).

| File | What it is |
| --- | --- |
| [dusk.log](dusk.log) | `godot/tests/anka_dusk.gd`: the rig's output every tenth of an hour for two regions under both hand-overs, and 26 checks |
| [tests.log](tests.log) | That run, the unchanged `anka_lighting` test, two deliberate faults and the expected pin failure |
| [SHA256.txt](SHA256.txt) | Digests of the two logs |

## Read with care

- Model values are linear display radiance for a cloudless mean sky. They are not pixels.
- No frame was rendered with the candidate. Its effect on the picture is a prediction.
- The reference for how fast twilight falls was not traced to a publisher.
- The native suite, the build and the browser checks were not run.

# Architecture detail evidence · 22 December 2026

Supports [docs/godot-architecture-detail.md](../../../../docs/godot-architecture-detail.md). Branch `t3/malibu-architecture-detail` on base `3a03f92`.

Captured on an Apple M2 Mac mini with Godot 4.7.2 Forward+ Metal by [architecture_views.gd](../../../../godot/tests/architecture_views.gd) at 1280 × 720, offscreen, each run in its own empty profile. Two disposable copies of one generated project were used: an untouched one ("before") and one patched with this branch ("after"; with `--no-architecture`, "pass off"). The full-size frames stay outside Git. The sheets here are reduced WebP derivatives of rendered game frames only: no photograph, private capture or third-party image.

| File | What it is |
| --- | --- |
| `poses.json` | The 26 poses: 22 fixed views (eight sites at 14:00 and 21:00, two in rain, four at arm's length) and four moving passes |
| `villa.webp`, `house.webp`, `terraces.webp`, `road-pier.webp`, `close.webp`, `rain.webp` | Before on the left, after on the right, same camera, hour and weather |
| `drive-14.webp`, `drive-21.webp` | Frames 0, 6, 12, 18 and 25 of a 250 m pass along the road in 10 m steps. Before above, after below |
| `walk-14.webp`, `walk-21.webp` | The same frames of a 25 m pass along the seaward pavement in 1 m steps |
| `report-before.json`, `report-pass-off.json`, `report-after.json` | The harness report for each configuration: per view eye, draw calls, primitives, brightness and frame time, then landscape, flora and coast counts. The after report also holds `scenery.buildings.counts()` |
| `report-before-economy.json`, `report-after-economy.json` | The same with `--economy` |
| `cost.md` | Frame times, draw calls and primitives side by side |
| `difference.txt` | Pass off against the untouched base over all 126 frames, and how much each fixed view changes with the pass on |
| `tests.log` | The record step, the three focused tests, the headless suite and the real game's own capture run |

Frame times are milliseconds per unpresented frame of the static scene on this machine, taken one configuration at a time with nothing else running. They compare configurations. They are not a frame rate and say nothing about other hardware.

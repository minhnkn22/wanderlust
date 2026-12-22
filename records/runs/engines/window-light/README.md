# Window light · 22 December 2026

Evidence for [the window light pass](../../../../docs/godot-window-light.md). Base `228b079`, branch `t3/godot-lighting-plausibility`. Apple M2 Mac mini, Godot 4.7.2 Forward+ Metal, offscreen, isolated profile. "Before" is an untouched copy of the generated project of the signed-off build `Architecture-aff3cc0`. "After" is a second copy with this branch's scripts. "Switched off" is the second copy run with `--no-window-light`.

The 108 audit frames and the full-size captures stay outside Git. The sheets here are reduced. Every figure can be remade with the commands under Reproduction in the note.

| File | What it is |
| --- | --- |
| [poses.json](poses.json) | 49 poses: eight views at 14:00, dusk and 21:00, 21 dusk frames a tenth of an hour apart, and walking and driving passes of 41 frames at dusk and at 21:00 |
| [villa.webp](villa.webp), [house.webp](house.webp), [road.webp](road.webp) | Matched before and after pairs in the villa recipe, the generic house recipe 680 m west, and from the road |
| [walk-21.webp](walk-21.webp), [drive-21.webp](drive-21.webp) | Five of 41 matched frames on foot (0.25 m steps) and driving (5 m steps) at 21:00 |
| [dusk.webp](dusk.webp) | Five of 21 matched frames from 17:48 to 18:36 |
| [rectangle.webp](rectangle.webp), [rectangle.log](rectangle.log) | One 2 m pane over a grey floor as a rectangle light and as a lobe, against the analytic form factor |
| [pixels.txt](pixels.txt) | Day identity, fallback identity, how much dusk and night views change, motion steps and the dusk sweep, from `godot/tests/window_light_pixels.py` |
| [cost.md](cost.md) | Milliseconds per unpresented frame for five configurations over 26 poses, and what was tried and dropped |
| `report-*.json` | The harness's own reports for each cost run and for the 49-pose after run: counts, errors and warnings |
| [tests.log](tests.log) | Focused checks, the native suite, the browser steps, the build, the pin check and the deliberate faults |
| [SHA256.txt](SHA256.txt) | Digests of the files above |

## Read with care

- Times compare configurations on one machine. They are not a frame rate.
- Sheets show still frames. Shimmer at display rate was not measured.
- The signed package, the six-view study and a laptop were not part of this pass.
- Nine browser steps need a Playwright browser that is not installed on this machine. They did not run.

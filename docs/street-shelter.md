# Weather at doorways

Rain used to follow the camera through the café roof and disappear across
the entire view when the camera entered the studio. Now a world-space
test discards the rain fragments below each registered roof. Rain outside
the studio remains enabled even when the camera is inside. The weather mix
uses the listener's position and a one-metre transition at the roof edge.

The shared Anka World weather module accepts rigid, yaw-only floor frames
and rectangular roof dimensions in metres. The three current volumes use
the original game geometry. The station mesh and the native route compiler
read the same canopy and café boxes from src/serviceLayout.js. The studio
mesh and its shelter read the same dimensions from home.gd. No new
photographs, assets, dependencies or changes to save fields. Recompile
route.json for the station volumes. Older route data still loads with
only studio shelter.

## Verification

Anka World's standalone headless test covers translated and rotated
overlapping roofs, edge falloff and vertical bounds. With Godot 4.7.2
and Dummy audio, the [game checks](../records/runs/engines/street-shelter/levels.log)
measure wind at the counter, under the canopy, in the studio, on the
terrace, above the roof and on the highway. The same test samples 81
points through the entrance, checks surf gain where audible, and checks
open and closed cabin levels. The focused home, window, daytime and
economy light, beach-step and gameplay checks passed. An in-memory Vite
production build passed with identical original station box values.

The acoustic weights are artistic estimates. This is a weather mix, not
room acoustics. It does not simulate sound diffraction, surface drying or
opened doors. Only the three registered roofs occlude streaks. The [Metal trial](../records/runs/engines/street-shelter/metal.log)
isolated the actual rain shader without the surrounding buildings.
Fewer streak pixels appeared beneath every roof, exterior rain stayed
visible and disabling the volumes restored the original counts. This
does not verify all sightlines through glass or hardware listening.

## Architectural section packaging

The façade pass produces nested per-section files. The build
size calculation now counts files recursively. Before the Metal trials,
mac_environment.sh opens the signed application's PCK through a headless
Godot process in an empty directory. It compares the path and SHA-256
of every BIN, JSON and TXT against the generated project's data tree.
An architecture.json manifest also requires at least one section.
This tests the export, not whether the renderer uses the records.

The retained Beach-7348f33-steps package matched all 369 existing data
files. A disposable export using the same preset preserved a nested
architecture/r61.bin without any export-filter change. Both altered
contents and a renamed section failed the check. The signed
M3 build matched 394 files including 24 nested sections.

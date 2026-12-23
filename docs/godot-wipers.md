# Native driver windshield

19 December 2026 · Native Mac comparison at fbb6987, based on the window build.

## Driving

Use preset 1, then **V** for rain. **/** cycles Auto → Off → I → II → III → IV → Auto and displays the browser's mode notice. Auto starts above 0.07 rain and accelerates with absolute vehicle speed. Off and dry Auto finish the current stroke. I and II dwell at park for 3.6 and 1.4 seconds respectively. III and IV run continuously. Manual selections also work in dry weather.

Escape freezes the simulation, including the drops. V and slash ignore paused input. Slash ignores Shift, walking and transfers. Exiting parks the blades and preserves the selection for reentry. Presets reset to Auto. Native v1 manual and auto saves add only the optional integer `wipers`. A missing, malformed or out-of-range value selects Auto. Loading starts from park with fresh transient water and motion state. No browser or player profile migration.

## Reuse and limits

- [Browser timing](../src/cabinSystems.js#L90), [controls](../src/play.js#L4027) and [driver update](../src/play.js#L5889) define the contract. [Native game](../godot/malibu/game.gd) advances [the cycle](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/wipers.gd) on its existing simulation step. [Main](../godot/malibu/main.gd) synchronizes only the driver camera. [Pacific](../godot/malibu/pacific.gd) still owns exterior rain, lighting and audio. [Scenery](../godot/malibu/scenery.gd) still owns the door and side window.
- [The baker](../godot/bake.js#L111) flattened [the original washers](../src/rain.js#L4) into 46 parked cylinders. The supplied Window-4b9f53b cockpit is byte-identical to next-681828e's cached cockpit. [The native pane](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/windshield.gd) finds 52-vertex parts by parked centre within 0.1 mm, then applies the new pose times the inverse parked pose. At park it restores identity. A changed bake must pass the binding test. No new model, texture, dependency, subscription or export. [The separate exterior recipe](../src/coachMechanisms.js#L7) uses a different canopy and stays parked in this trial.
- The omitted shader pane uses the existing [upholstery grid](../src/upholstery.js#L46) in car-local metres, +X right, +Y up, −Z forward. One native PlaneMesh grid bent into an ArrayMesh adds 615 vertices and 1,120 triangles only drawn in wet cockpit views. It inherits cockpit layer 2, excluded from mirrors. Driver glass and blade points share one surface function. [Water](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/windshield.gdshader) takes the younger of the last two blade passages at each point, preserving previous return age during intermittent stops. It adapts the original bead, drift and runnel functions with alpha shading and highlights to avoid a screen copy. Browser scene refraction and water on other panes remain outside this slice. Three new runtime source files total 8,511 bytes before packaging.

## Local verification

Run from the repository root with Node 24 and installed lockfile dependencies. The [runner](../godot/check.mjs) stages temporary data, generates [reference frames](../godot/tests/wipers.mjs) from the production Three.js functions without WebGL, and runs [the native checks](../godot/tests/wipers.gd) under a separate test profile. Each Godot invocation has a 90-second limit.

```sh
export GODOT=/tmp/wander-godot472/Godot.app/Contents/MacOS/Godot
BASE=/Volumes/AtumRelease57/Wanderlust-Malibu/Window-4b9f53b/MalibuOne
node lab/cabin.mjs
node godot/check.mjs "$BASE"
```

| Check | Evidence |
| --- | --- |
| Node 24.18.0 | Cabin optics, reverse selection and blade park passed. |
| Godot 4.7.2 headless | 1,390 steps at 60 Hz matched the browser with zero reported maximum error in phase, angle, rate, wait, previous rate and parked age. Includes threshold rain, reverse, speed saturation, intermittent restart, dry manual and switching off mid-cycle. |
| Geometry and controls | Five poses × 46 parts, maximum sampled centre or endpoint error 0.000000537 m rounded up. Pause, V, slash, J, K, Shift+L, assist, exit, reentry, independent slots and simulated legacy/malformed fields passed. Focused rerun also verified exact dry return to identity after the final pane adjustment. |
| Existing native suite | 954 handling and 4,000 traffic comparisons, 80 arrivals, gameplay, cross-process resume, people, counter, boarding and window passed. |
| Initial headless run only | Headless verifies mesh and shader inputs only. No rendered pixels, shader compilation on Metal, frame timings, browser jobs, full npm suite, release build, packaging, CI or deployment. |

## Coordinator's matched Metal check

Use a new disposable folder on the build volume. Keep the generated ground and apron shaders. Copy the current game scripts and both cabin shaders. The [capture script](../godot/tests/wiper_views.gd) additionally requires the save-isolating capture flag. The assembled test produced eight views on Apple M2.

```sh
WORK=$(mktemp -d /Volumes/AtumRelease57/Wanderlust-Malibu/Wipers.XXXXXX)
P="$WORK/project"
OUT="$WORK/views"
mkdir "$P" "$OUT"
cp -R "$BASE/." "$P/"
cp godot/malibu/*.gd godot/malibu/window.gdshader godot/malibu/windshield.gdshader "$P/"
find godot/malibu -maxdepth 1 -name '*.gdshaderinc' -exec cp {} "$P/" \;
sed -i '' "s|^config/custom_user_dir_name=.*|config/custom_user_dir_name=\"$(basename "$WORK")\"|" "$P/project.godot"
"$GODOT" --path "$P" --audio-driver Dummy --script "$PWD/godot/tests/wiper_views.gd" --quit-after 120 -- --capture-trial "$OUT"
```

Inspect all eight PNGs and `wipers.json` for matched camera, angle, dwell, calls and primitives. Compare `off` against `out` at step 31 and `off-park` against `park` at step 91. Water should remain beyond the two arcs, disappear behind each moving rubber strip, and refill by step 180. Check for an unobscured dry road, no stationary duplicate blade, and no droplets on the dashboard. A fixed capture cannot establish real-time frame cost.

The windshield follows cabin visibility through arm withdrawal. The Metal window_exit test switches rain on at F and compares the displayed angle with the simulation every frame. Both drivers passed for 35 frames from the sill and 70 from a lean.

## Assembled Mac comparison

Opus cleared fbb6987 after a separate 60,000-step comparison and two-way save check with 110f8e2. The [full native suite](../records/runs/engines/wipers/checks.log) passed. The [local Mac archive](../records/runs/engines/wipers/SHA256.txt) passed strict ad hoc signature verification after extraction and its app captured all 15 standard views on Metal. The browser sources and profile remain independent. No hosted workflow runs for this repository.

The [fixed camera report](../records/runs/engines/wipers/wipers.json) records 1,494 calls and 1,473,077 primitives in both [Off](../records/runs/engines/wipers/off.webp) and [I](../records/runs/engines/wipers/out.webp) at step 31. The [return](../records/runs/engines/wipers/return.webp), [park](../records/runs/engines/wipers/park.webp) and [refill](../records/runs/engines/wipers/refill.webp) show the wet field clearing within the blade arcs and returning during dwell. Dry weather changes visibility and scene cost, so comparing dry and wet counts cannot isolate the cost of the windshield.

The [reel](../godot/tests/wiper_reel.gd) uses the same command as wiper_views with a fresh output folder and --quit-after 500. It advances two simulation ticks per frame and records silent JPEGs for 30 fps playback. For real time use [play.gd](../godot/tests/play.gd) with -- --capture-trial --rain-test and omit --quit-after. Both use the generated project.

Open checks include nighttime glass and sorting against transparent façades. Speed changes can jump the droplet pattern on long drives because both engines scale elapsed time by current drift. The slash shortcut appears in the guide and mode notices but is absent from the short HUD help.

The [wet drive](../records/runs/engines/wipers/rain-trip.log) reached Malibu Pier at station 17,697.48 m. Auto completed 72 cycles during 7,502 rendered frames in 76.18 seconds on M2. The 95th percentile was 12.66 ms. One gap exceeded 100 ms, reaching 666.991 ms. There was no paired dry run or frame trace to establish cause. Profile that pause before claiming smooth playback.

## Matched pause probe

On 19 December, [play.gd](../godot/tests/play.gd) traced the assisted trip from 15,444 m after 30 warm-up draws. The [trace](../records/runs/engines/wipers/pause.log) uses the 673c07a test with the fbb6987 generated project on M2 Metal Forward+ at 1280 × 720. Run the command below serially on a disposable copy with a fresh `config/custom_user_dir_name` per drive. Append `--rain-test` for wet Auto.

```sh
"$GODOT" --path "$P" --audio-driver Dummy --script "$PWD/godot/tests/play.gd" -- --capture-trial
```

The three timing columns partition consecutive post-draw callbacks at `process_frame` and `frame_pre_draw`. The first includes waits and physics, the second includes scene updates and the third covers the draw signals’ interval. These measure wall time. They cannot isolate GPU execution or scheduling. The probe prints intervals above 50 ms after arrival, or the longest if none qualify.

| Drive | Frames | p95 ms | Worst ms | End of worst interval (m) | Over 100 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Dry | 4,271 | 21.294 | 212.625 | 16,034.15 | 4 |
| Wet Auto | 7,644 | 12.541 | 81.429 | 16,918.83 | 0 |
| Wet Auto repeat | 7,673 | 12.511 | 291.191 | 17,665.00 | 2 |

All reached the pier. Both wet drives completed 72 cycles. The original 666.991 ms gap remains unexplained. Neither wet drive repeated the other’s long-frame locations. Three of four dry gaps over 100 ms spent most of their time before process. The two wet gaps over 100 ms spent 255.709 and 223.976 ms between process and pre-draw near 17,593 and 17,665 m. Profile scene updates and thread waits there if the pause returns. Rain changes lighting and fog too, so this comparison cannot isolate blade cost.

All 175 sections were prepared before departure. Each trip recorded 13 draw pipeline compilations. No interval above 50 ms showed a draw counter increase or net section count change. Equal counts can hide section swaps. Capture skipped resume, autosave and manual save keys were disabled, and no trial slots appeared. The fixture and native player directory retained identical path, size and modification-time inventories. No native CI workflow is configured.

## Wet update timing

The [staging script](../godot/tests/frame_probe.mjs) copies the generated project into a temporary directory, assigns a fresh custom profile and instruments the copy of the 8969b19 drive. From the repository root with Node 24 and GODOT set, run once per trip. Append `--check-only` for a headless syntax check without driving.

```sh
node godot/tests/frame_probe.mjs "$ROOT/Native-fbb6987/MalibuOne"
```

The [probe](../godot/tests/frame_probe.gd) resets after warm-up and then at each post-draw. The log reports inclusive wall times in microseconds. Sum only `physics`, `main` and `outside` to recover the frame gap. Physics includes every game physics callback in the interval, with `step` and `refresh` timed separately. Missing physics timings mean zero calls. Main includes the mute check and `sync` (the unpaused sync_world call), which includes streaming, animation, windshield, lamps, lead, panel, mirrors, Pacific and people. Maxima are independent across frames. Section IDs come from the actual insertions and removals in scenery.stream. The probe checks their net count each frame and prints details only after arrival.

These clocks include waits and any preemption inside a call. Time outside the callbacks includes the observer, other engine activity and waits. Deferred work initiated by an update can execute there. The measurements cannot separate CPU execution, thread scheduling, GPU work or presentation waits.

### Two serial M2 trips on 19 December

[Raw timings](../records/runs/engines/wipers/update-timing.log) cover the fbb6987 fixture on Godot 4.7.2 Metal Forward+ at 1280 × 720 with Dummy audio, `--capture-trial --rain-test` and 30 warm-up draws. Run 2 added `--people` to record crew visibility transitions even on short frames and to time the player, crew, visibility assignment and animation play and advance calls. Both drives reached the pier with 72 Auto cycles. The first recorded 7,527 frames at 12.578 ms p95, the second 7,649 at 12.583 ms p95.

All five gaps above 100 ms are shown below. Sync is included in main. All times are milliseconds.

| Run / frame | End station (m) | Gap | Physics | Main | Sync | Outside | Largest measured interval |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| 1 / 1458 | 15,742.89 | 1,028.305 | 4.677 | 0.836 | 0.831 | 1,022.792 | 1,013.737 before process excluding physics |
| 1 / 5442 | 17,269.38 | 127.888 | 0.731 | 0.596 | 0.591 | 126.561 | 106.921 between process and pre-draw excluding main |
| 1 / 6449 | 17,593.09 | 202.309 | 0.734 | 190.574 | 190.567 | 11.001 | 190.086 in update_people |
| 2 / 1532 | 15,740.59 | 271.223 | 4.211 | 0.561 | 0.556 | 266.451 | 260.520 before process excluding physics |
| 2 / 4656 | 16,942.18 | 212.720 | 0.588 | 184.554 | 184.550 | 27.578 | 183.138 in stream, added r61 |

- The two worst frames crossed the same stretch near 15,740 m. Each ran eight physics callbacks totaling under 5 ms. A system trace of the main and render threads there would distinguish CPU activity from waits. Station alone cannot establish a geographic trigger.
- At the earlier pause location near 17,593 m, run 1 localized the delay to people. On run 2 Nico became visible at 17,593.33 m in an 18.984 ms frame with 12.078 ms in people, followed by Val in a 13.761 ms frame. Run 1 lacks actor events. No specific actor or animation is established as the cause. Neither run recorded a gap above 50 ms near 17,665 m.
- Of seven gaps above 50 ms, only the r61 frame changed section IDs. All 175 sections were prepared before departure. The stream timer includes selection and visibility changes together. No slow frame incremented the draw compilation counter. Across both runs wiper simulation peaked at 0.045 ms per frame and windshield synchronization at 0.474 ms. Their direct CPU-side calls do not account for the long pauses. Shader cost and the original 666.991 ms event remain unresolved.
- Both processes exited successfully. The fixture and native profile retained matching path, size and modification-time inventories. No trial slots appeared. The staged scripts passed headless syntax checks. No hosted workflow is configured. These targeted drives omit the full regression suite, packaging and browser comparison.

### Thread sample

The tester reported one final wet M2 drive at f902463. It reached the pier with 72 Auto cycles, 7,608 frames and a 12.549 ms 95th percentile. Across the 184 frames from 15,710 to 15,770 m the worst gap was 12.921 ms. All six gaps over 100 ms occurred outside the thread sampling window. No raw thread samples are included. Fixture and player inventories were unchanged.

This run did not establish a repeatable geographic trigger or identify a thread responsible for a pause. If investigating again, correlate thread activity with long frames across the entire drive. No change to gameplay or the packaged build followed this test.

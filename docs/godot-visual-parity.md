# Malibu One visual parity · 20 December 2026

The browser remains the reference. The [baseline](../records/runs/engines/visual-parity/baseline/) is the second, nonblank 15-view launch of native 6f45de0, before lighting changes. The six browser counterparts in [the gallery](../godot/gallery.mjs) use the same authored camera poses. Actor position, wave phase, resolution, exposure and scene content still vary.

## Compare a candidate

Capture with the existing --capture command in the [native guide](../godot/README.md). Convert the PNGs with cwebp -q 90 as for the baseline, retaining metrics.json. From the repository root run

```sh
python3 godot/tests/visual_parity.py "$VIEWS" > "$VIEWS/comparison.json"
node godot/gallery.mjs "$VIEWS" "$VIEWS/Compare.html"
```

The [measurement script](../godot/tests/visual_parity.py) uses the lab's Pillow installation. It checks view IDs, camera positions, field of view, resolution and blank frames. It records changes in draw calls and primitives, broad RGB error against the browser at 80 × 45, and brightness, contrast and clipping in fixed regions at 1280 × 720. The error pair lists previous then candidate. These diagnostics cannot replace inspection at full size and in motion. Head position, camera rotation and time still need to match the retained views.json.

The unchanged baseline matched itself across the six comparisons. The first music build capture failed the blank-frame guard at the bench as expected. The six reference switches passed a script rehearsal. In the previous night driver frame the sampled interior averaged 9 on a 0–255 scale against 46 in Three.js. The night café paving was brighter at 152 against 111. A single global exposure adjustment would move those errors in opposite directions.

## Vehicle lighting checkpoint

[Vehicle lights](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/vehicle_lights.gd) use the original [low beam and interior light](../src/environment.js) and [asymmetric cutoff](../src/illumination.js). Godot's built-in SpotLight3D, projector and OmniLight3D attach to the existing vehicle transform. No extra assets, dependencies or trip fields. Rain substitutes for the browser cloud amount. Initial energy values are estimates. The automatic beam follows the car and is off on foot. Manual high beams are outside this pass.

The [headless check](../godot/tests/vehicle_lights.gd) verified beam aim in two headings, the cutoff, day, rain, night, cockpit and walking. A preliminary lighting trial restored a visible pool on the road but left the cabin dark. Use [the calibration script](../godot/tests/cabin_light.gd) with --capture-trial and an empty output directory after the lighting worker releases Metal. Check the wheel, upholstery and hands against the same browser pose. Validate the combined materials, terrain, day/night transitions, reverse camera contrast, capture stability and frame cost before accepting a package.

## Forecourt calibration

A preliminary lighting trial left daylight paving near 214 against the browser's 183, while sand was already near 176 in both. The [native apron compiler](../godot/apron.mjs) scales only the concrete term before blending asphalt, oil and paint. The initial 0.65 linear multiplier is a trial value. Rebuild apron.gdshader with the compiler before judging the day and night paving regions. The generator check verifies the insertion point, not the rendered result.

## Lighting and terrain trial

[Measurements](../records/runs/engines/visual-parity/lighting/report.json) cover the first combined pass before material import changes. The daylight hillside gain was raised from the isolated estimate of 0.53 to 0.65, moving the measured slope from 122 to 133 against 138 in the browser. The café slab gain remained at 0.65. Day and night paving measured 192 and 104 against 183 and 111. The sky and station checks passed. The [lighting-only trials](godot-visual-light.md) still showed a first reverse activation of 684 ms. Repeat performance checks on the final assembly.

A six-level instrument light test on Metal put the wheel and door closest to their night references at energy 0.5. The final trial restricts interior bounce to the existing cabin layer, with a weaker cooler daylight fill. The [night view](../records/runs/engines/visual-parity/lighting/15444-21-normal-driver.webp) measures 19.5 on the wheel against 19.9 and 36.2 on the door against 37.8. The visor remains too dark at 5.5 against 19.9. The original mixed cabin box includes some road, so the comparison now also reports separate road, visor, wheel and door samples. All six broad RGB differences fell relative to 6f45de0. These are interim results. No overall visual or performance parity claim.

## Combined timing

On an Apple M2 with Godot 4.7.2 Forward+ Metal at 1280 × 720, run [visual_timing.gd](../godot/tests/visual_timing.gd) using --audio-driver Dummy and -- --capture-trial. Each fixed pose uses 45 warm-up draws and 240 timed post-draw intervals. Regular mirror scheduling remains active. There are no image readbacks in the timed interval. These are wall-clock samples from the generated project, not GPU timestamps or a driving benchmark.

| Pose | [Previous p95, ms](../records/runs/engines/visual-parity/combined/baseline-timing.log) | [Combined p95, ms](../records/runs/engines/visual-parity/combined/candidate-timing.log) |
| --- | ---: | ---: |
| Driver at 14:00 | 15.63 | 16.68 |
| Driver at 21:00 | 10.72 | 12.67 |
| Pier | 15.50 | 14.75 |
| Carbon Beach | 9.48 | 10.10 |

The night driver run included one 133 ms maximum. One pass per build does not isolate the costs of light projection, shadows and additional terrain sampling. The existing stalls remain open. The [terrain changes](godot-visual-terrain.md) add dry-land samples. The [material changes](godot-visual-material.md) reuse existing meshes and the [lighting](godot-visual-light.md) uses the existing Pacific sky. No new assets or dependencies.

## Packaged results

The [Mac archive](../records/runs/engines/visual-parity/combined/SHA256.txt) at c31f636 is 245,828,646 bytes, 203,328 bytes larger than 6f45de0. The ad hoc signed app passed strict verification, launched on Metal and produced 15 nonblank frames. All 15 retained the same reported draw and primitive counts. This does not account for more expensive shading or shadow work. [Full native checks](../records/runs/engines/visual-parity/combined/checks.log), the [shoreline replay](../records/runs/engines/visual-parity/combined/shore.json) and [all four reverse trials](../records/runs/engines/visual-parity/combined/reverse.json) passed. The latter two used the matching generated project. First reverse draws took 21–47 ms in this run. An isolated earlier lighting trial took 684 ms on one activation.

| [Broad RGB error](../records/runs/engines/visual-parity/combined/report.json) vs Three.js | Previous | Updated |
| --- | ---: | ---: |
| Driver, day | 20.67 | 16.09 |
| Driver, night | 28.70 | 19.38 |
| Café, day | 20.96 | 9.61 |
| Café, night | 25.86 | 17.56 |
| Carbon Beach | 12.11 | 11.85 |
| Pier | 11.20 | 9.55 |

The [review corrections](godot-visual-material.md#actual-cabin-refresh) passed [direction checks](../records/runs/engines/visual-parity/combined/directions.log) and [night withdrawal](../records/runs/engines/visual-parity/combined/withdraw.log) for both drivers. The review covered ef2b322 before these fixes. The reviewer's first headless probes used the native app log folder and may have rotated older logs. No player save edits were reported. No hosted workflow is configured. Browser cabin, terrain, ocean and shoreline tests passed. The browser release and full browser regression were not rerun.

The final [fixed-view rerun](../records/runs/engines/visual-parity/combined/visual_timing.log) after the UV and exit fixes measured p95 of 15.97 ms by day and 12.37 ms at night in the car, 14.02 ms at the pier and 10.99 ms at Carbon. The [assisted drive](../records/runs/engines/visual-parity/combined/render.log) parked at the pier after 2,260 m and let the driver out. It sampled rendering at 0.5 simulated second intervals and does not establish real-time smoothness.

## Cabin follow-up

The first visual package still has a visor region averaging 6.57 by day and 5.38 at night, against 28.46 and 19.90 in the browser. Preserve wheel and door detail while addressing the dark trim. Check the centre and both side mirrors through edge-of-view turns and reverse tilt, including return from exterior, while retaining at most one normal mirror update per frame. Recheck frame time and all 15 views before accepting the next build.

Use the latest packaged reference for incremental comparisons. Omitting the optional baseline retains the original 6f45de0 comparison. At the start of this pass the original report reproduced exactly. Using c31f636 on both sides produced equal region statistics and zero count deltas across all views. The gallery embedded the same native frames on both sides for all six pairs in that self-check.

```sh
base=records/runs/engines/visual-parity/combined
python3 godot/tests/visual_parity.py "$VIEWS" --baseline "$base" > "$VIEWS/comparison.json"
node godot/gallery.mjs "$VIEWS" "$VIEWS/Compare.html" "$base"
```

## Night detail

Use `records/runs/engines/visual-parity/cabin` as the next baseline with --cabin. These are the b42c824 package frames. The night hand patch averages 38.66 versus 60.66 in the browser. The daylight hand is already 209.84 versus 204.63. The patch includes nearby surfaces, so inspect skin and clothing with both drivers, across window and door transitions, before accepting a closer mean. Preserve daylight trim and check the already dark A-pillar separately.

Compare raw and displayed reflections during head turns with the existing curved mirror controls. Verify that dark detail survives without lifting true blacks, changing the daylight tint or adding refresh passes. Keep the 391 ms night pause open. Measure the combined runtime before drawing performance conclusions.

## Coastal depth

The next comparison uses the 8fe2a3a package frames. Use the additional fixed boxes to tell whether a lighting change affects the foreground and background differently. These regions contain mixed materials and edges, especially at the jetty. Inspect the silhouettes, buildings, haze and wave motion directly. The samples are diagnostics, not targets for a global correction.

| Mean display luma | Three.js | Native 8fe2a3a |
| --- | ---: | ---: |
| Pier near slope | 97.52 | 101.33 |
| Pier distant headland | 121.74 | 163.53 |
| Carbon distant headland | 153.33 | 150.38 |
| Carbon foreground rock face | 49.67 | 69.45 |

```sh
base=records/runs/engines/visual-parity/night
python3 godot/tests/visual_parity.py "$VIEWS" --baseline "$base" --cabin --coast > "$VIEWS/comparison.json"
node godot/gallery.mjs "$VIEWS" "$VIEWS/Compare.html" "$base"
```

The self-comparison matched every sampled region and all 15 draw and primitive counts. Omitting --coast still reproduces the previous night report byte for byte with the cabin baseline.

The [fresh 8fe2a3a timing baseline](../records/runs/engines/visual-parity/coastal-depth/baseline.log) used a disposable copy of the generated project and the standard visual_timing.gd procedure. Pier and Carbon p95 were 14.55 and 9.17 ms. The two driver views measured 15.86 and 12.74 ms. Repeat the same four poses after assembly. These fixed-view samples do not establish frame pacing in motion.

## Wet-weather comparison

The reference is the 15ac1fa [gallery](../records/runs/engines/visual-parity/ridge-visibility/package). Compare rain with the original [browser glass](../src/rain.js) and [exterior blades](../src/coachMechanisms.js). Retain the existing 1,390 timing comparisons. Check preservation of the unobstructed road between drops, the swept area and dry glass. Check the dash, pillar and mirror edges for foreground bleed. Switch cameras during a sweep, while parked and through boarding. Verify rain under daylight and at night.

Run [rain_timing.gd](../godot/tests/rain_timing.gd) on isolated copies of both generated projects with --audio-driver Dummy and -- --capture-trial. It uses the regular renderer with one 1/60 s simulation step per draw and 45 warm-up frames before each 240-frame sample. It reports dry, wet, exterior, return and cleared intervals at the café and pier. These stationary samples exclude first activation and do not replace the real-time wet drive. The [previous build run](../records/runs/engines/visual-parity/rain-glass/previous.log) passed all ten states on 15ac1fa. Wet cockpit medians were 12.56 ms at Moonbucks and 9.33 ms at the pier, rising to 12.31 ms at the pier after returning to the cabin. The wet shop maximum reached 441.59 ms. Compare the same states between builds because weather also changes lighting and visibility. The return to dry completed one final cycle at both sites. This trial checked the simulated phase and the displayed cockpit blades, not visible exterior motion.

## Cabin glass in motion

Use the [wet-glass package](../records/runs/engines/visual-parity/rain-glass/report.json) for the next baseline. Compare left, right, sky and rear views in the dry, in rain, while lowering the driver window and when leaning out. Check depth around trim, mirrors, hand and open air. Preserve the existing 8 cm windshield guard, swept area, exterior blade timing, HUD and isolated profiles. Verify the new pane cost before accepting a package.

The previous windshield displacement multiplies elapsed time by instantaneous wind. After 600 seconds at rest a change to saturated wind would alter the displacement by about 1,260 cells. [Wipers](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/wipers.gd) now integrates the wind factor per step. The front travel is −0.74 times elapsed seconds plus 2.10 times accumulated wind seconds. Roof travel uses accumulated wind seconds directly. Keep time-based bead ageing and fixed-speed side and rear motion separate. These transient terms reset with the wiper state and do not enter saves.

The [headless checks](../records/runs/engines/visual-parity/cabin-rain/drift.log) cover forward, reverse, saturation, abrupt speed changes after ten simulated minutes and both blade rigs. The timing calculation alone does not establish visual continuity. Verify the assembled shader before claiming the jump is fixed.

## Driver window clearance

Use the [02d517f frames](../records/runs/engines/visual-parity/cabin-rain) and compare the actual opening when fully raised, midway, fully open and reversing direction. The old wet-driver box starts at x=465, excluding part of the missing glass. Before allowing any new wet pixels left of that line, require an independent same-pose glass silhouette, and keep negative checks on the pillar, headliner and open air. The camera pass must preserve reach, wheel, door and visibility checks for both drivers.

The expanded [exit test](../godot/tests/window_exit.gd) uses --capture-trial followed by an existing output directory on Metal or --verify on a headless run. [Baseline](../records/runs/engines/visual-parity/window-clearance/baseline.log) at Moonbucks and the pier held the cabin for 35 ticks from the sill and 70 from a lean. The pier cases look toward the side window and back into the cabin. Glass remained lowered and the wet layer remained hidden through withdrawal. Headless checks cannot establish visual clearance.

### Glass boundary check

The cabin rain comparison keeps the old rectangle and five-pixel tolerance. For the driver-side closed and half-lowered views only, the new test subtracts fully white pixels from the independent unobstructed glass mask before counting out-of-bounds changes. It verifies the expected size, occupied bounds and white count. The full-open, lean, pillar and other controls are unchanged. Generate glass-closed.png and glass-half.png alongside the new frame pairs before running cabin_rain.py. Without masks, the original checks apply.

Both old and revised scripts returned identical counts on the same pre-change PNGs. The shop dry count from this scratch set was zero versus one in the previously committed report. Both are below tolerance. Testing the new masked area awaits the integrated glass geometry.

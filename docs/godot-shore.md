# Malibu One native shore · 19 December 2026

At `0eacabf`, the ocean followed the survey but a separate sine wave and a fixed roughness ramp shaded the beach. The two surfaces disagreed about the waterline. The new material uses the interpolated terrain height, the mapped sea datum and the current and previous surge (1.15 s apart). It leaves a narrow reflective film and a broader damp band on the retreat. The road-side and height masks still bound the beach. No change to terrain geometry, beach access, saves or the browser.

## Integration and assets

The existing [Pacific adapter](../godot/pacific.mjs) now compiles the [ground template](../godot/malibu/ground.gdshader) when given the project directory. The normal [build](../godot/build.mjs) supplies it. The single-argument ocean lab still emits just PAC1. The template requires this compilation, like the apron. The adapter reads bounded shader sections from [environment](../src/environment.js), [terrain relief](../src/terrainRelief.js), [tide](../src/tide.js) and [breakers](../src/breakers.js) and imports [swell](../src/swell.js). Recheck these boundaries when changing GLSL. Godot uses the foam colour and coverage separately so its lit sand can receive native shadows beneath the reflected sky and foam.

[Scenery](../godot/malibu/scenery.gd) creates one terrain material before [Pacific](../godot/malibu/pacific.gd) starts. Pacific gets that material from its parent's scenery, binds the ocean's actual tide and damp textures, then feeds both surfaces the same clock, wind, sun and cloud state. Y is up. Survey samples restore the (−15000, 0, −3000) m origin. The scans use integral cycles per 512 m grid with local derivatives. The hand-tuned midday and grazing-light gains account for Godot ACES and fill light. The clear-water correction fades out in fog at the horizon, rain and darkness. At night the ground retains the water shader's moonlit foam tint where the browser fades its ground-side foam.

The [existing asset notices](../DATA.md) cover Coast Sand 02, Damp Beach Sand, Coast Sand 04 and Grass Path 3. Four additional existing CC0 WebPs supply sand normals, shell colour and normals, and low-frequency variation. Their rows flip before mip generation, with normals sampled as data. No new dependency, geometry, network access or license. The survey and swell already exist in the game and the [water review](../lab/oceanReview.md) covers alternatives.

## Images and motion

| Pose | Browser | Original native | Updated native | After 2.6 s |
| --- | --- | --- | --- | --- |
| Carbon at 11 h | [2 s](../records/runs/malibu-shore/after/carbon.webp) | [Day](../records/runs/engines/malibu/carbon.webp) | [2 s](../records/runs/engines/shore/carbon.webp) | [Native](../records/runs/engines/shore/carbon-later.webp) · [Browser](../records/runs/malibu-shore/after/return.webp) |
| Pier at 17.5 h | [9 s](../records/runs/malibu-shore/after/pier.webp) | [Evening](../records/runs/engines/malibu/pier.webp) | [9 s](../records/runs/engines/shore/pier.webp) | [Native](../records/runs/engines/shore/pier-later.webp) |

The updated images are whole frames from the full scene in an isolated copy of the generated project, encoded at 800 × 450 WebP quality 87. The normal capture path advances the clock once after setting the nominal time. [Carbon rain](../records/runs/engines/shore/carbon-rain.webp) and [pier at 21 h](../records/runs/engines/shore/pier-night.webp) are visual checks only. The pier foreground, scenery, actors, hull reflections and exposure still differ. The first trial lacked a second evening frame. The integration check below adds that comparison.

The [focused test](../godot/tests/shore.gd) loads the static sections and Pacific without players or saves. It compensates for the clock increment, samples both phases, and resizes the raw framebuffer with Lanczos to the [reference](../records/runs/malibu-shore/after/views.json) resolution. Each error is the mean absolute difference across RGB channels on a 0–255 scale in the fixed rectangles defined in the test. Motion measures the same statistic between instants in the edge rectangle. The two poses informed colour tuning and are regression checks, not independent validation of all lighting.

| Pose | Surf error before → after | Sand | Water | Native motion | Browser motion |
| --- | --- | --- | --- | --- | --- |
| Carbon | 33.87 → 4.17 | 37.50 → 4.82 | 15.61 → 5.55 | 8.63 → 26.73 | 24.14 |
| Pier | 34.88 → 4.52 | 18.91 → 2.94 | 6.40 → 4.01 | 30.72 → 34.29 | Unknown |

Carbon return error fell from 30.63 to 5.17. The unchanged baseline failed the image tolerances as expected. Two ObjectDB instances were reported at shutdown in that control run. The final candidate and six full-scene captures completed without warnings or errors.

## Integrated two-phase check

A [fresh browser reference](../records/runs/engines/photoreal-light/shore-native/views.json) adds the second pier view at 11.6 seconds at the same evening hour. The [integrated Metal run](../records/runs/engines/shore/integrated.json) compares the edge after 2.6 seconds at both sites. Pier error was 4.31 then 4.33. Mean absolute change between pier frames measured 31.95 in Chromium and 34.29 in Godot. Carbon error was 4.17 then 5.18. These are patch metrics on two selected views, not full-scene parity.

The first run passed its image checks but reported two ObjectDB instances at shutdown. The verbose repeat did not reproduce that warning. The motor loop still started during muted setup, so it now honours the same initial mute as the other streams. The test asserts no playback on initialization. The final pass had no warnings or errors. The link between the original warning and the motor is unconfirmed.

## Cost and reproduction

[Raw metrics](../records/runs/engines/shore/metrics.json) on Apple M2, Godot 4.7.2 Forward+ Metal, 1280 × 720. One serial run per revision, 12 warm-up frames and 120 moving frames per pose. Times are wall intervals between post-draw callbacks excluding image readback. Static-section timings omit traffic, gameplay and actors. Full-scene counts are recorded separately. These samples cannot establish game FPS or cost on other devices.

| Pose | Median ms before → after | p95 ms | Draw calls | Primitives |
| --- | --- | --- | --- | --- |
| Carbon | 8.361 → 8.371 | 9.195 → 8.786 | 830 | 2,129,871 |
| Pier | 12.277 → 13.365 | 13.243 → 14.234 | 1,234 | 2,830,626 |

Calls and primitives were unchanged. Reported texture memory rose from 422,705,792 to 437,942,912 bytes. Generated data grew by 917,479 bytes including 917,426 bytes of scans. The compiled ground shader grew by 7,673 bytes. Repeated terrain and Pacific bakes matched byte for byte. The two Node tests below passed. Whole-project regression, packaging and release verification remain with assembly.

To repeat on a disposable copy of a generated project, set PROJECT to the copy, GODOT to the editor binary and SHOTS to an empty output directory. Use absolute paths. For the original control run skip the copy and bake commands on a separate unmodified copy.

```sh
node shoreline.test.mjs
node lab/ocean.test.mjs
cp godot/malibu/pacific.gd godot/malibu/scenery.gd "$PROJECT/"
node godot/pacific.mjs "$PROJECT/data" "$PROJECT"
"$GODOT" --path "$PROJECT" --audio-driver Dummy --script "$PWD/godot/tests/shore.gd" -- --capture "$SHOTS" "$PWD/records/runs/engines/photoreal-light/shore-native"
```

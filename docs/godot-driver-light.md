# Night driver lighting · 20 December 2026

The [night hand](../records/runs/engines/visual-parity/driver-light/15444-21-normal-driver.webp) reached 58.80 mean luma against 60.66 in the [browser](../records/runs/malibu/roadside/after/15444-21-normal-driver.webp) and 38.66 in [b42c824](../records/runs/engines/visual-parity/cabin/15444-21-normal-driver.webp). This is an isolated Metal trial from 98f70b1. It excludes concurrent mirror work.

## Source and scope

[Three.js](../src/environment.js) places a warm point light at car-local (0, 1.28, 0) metres. [The seated avatar](../src/cabinBody.js) uses the [cast materials](../src/cast.js). The instrument light reaches it even though [glass lighting](../src/cabinLight.js) limits its arm treatment to materials marked cabinOnly. The native upholstery fill only reaches layer 2.

[Vehicle lights](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/vehicle_lights.gd) now reuse Godot's OmniLight3D with the browser position, 1.6 decay and 0.285 × night / π energy. The existing native instrument tint, specular weight and 3.2 m range replace the browser's more orange tint and 19 m range. The source tint alone measured 54.66 with an orange cast in an uncompressed trial. The native tint measured 58.74. A separate blue [screen lamp](../src/interior.js) brightened the outer fingers without improving the central sample, so the trial keeps one shadowless light.

[People](../godot/malibu/people.gd) adds layer 3 to the player's skinned body while retaining layer 1 for the world and mirrors. The mask excludes heads, props, crew, roads and trim. It includes sleeves and the rest of the body. The light fades with daylight and runs only in the cockpit, including arm withdrawal. Existing scene wiring, camera, pose, textures, shadows and weather remain unchanged. The two runtime files grew by 853 bytes in total. No new assets or dependencies.

## Checks

Used a clone of the b42c824 generated project with a unique custom user directory. Replaced only the two runtime scripts. Used Dummy audio throughout. Capture the 15 views with `-- --capture <views>`, convert PNGs using `cwebp -q 90`, then run `python3 godot/tests/visual_parity.py <views> --cabin --baseline <b42c824-views>`.

The [report](../records/runs/engines/visual-parity/driver-light/report.json) shows identical camera positions, fields of view, draw and primitive counts across all 15 views. Night driver broad RGB error fell from 18.07 to 17.89. Night visor, door, dash and strip held at 19.56, 37.73, 20.96 and 41.95. The wheel moved from 20.99 to 21.00. The other five broad comparisons changed by at most 0.01.

The [day hand](../records/runs/engines/visual-parity/driver-light/15444-14-normal-driver.webp) matched every raw RGB pixel in the 32 × 45 box at (326, 654). WebP means were 209.84 before and 209.93 after versus 204.63 in the browser. The night box includes shadow and nearby edges. Its contrast rose from 8.46 to 24.37 against 22.45. The outside fingers still look warmer than the reference. Day pillar and lower cabin differences remain.

Run [driver_light.gd](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/tests/driver_light.gd) with `--script <absolute-script> -- --capture-trial <existing-output-directory>`. The [capture sheet](../records/runs/engines/visual-parity/driver-light/transitions.webp) shows pf then pm, two rows each. Read across for day, rainy night closed, open, sill, lean, withdrawal, door and on foot. The [run](../records/runs/engines/visual-parity/driver-light/driver.log) also checked dusk, exterior view, return and daylight closure. The first test assumed one camera cycle after boarding. Three presses reached the driver view and the corrected test passed. The shop canopy already lights both drivers strongly. A repeat with the new lamp disabled confirmed that local lighting. These extra poses lack matched browser frames.

The [exit check](../records/runs/engines/visual-parity/driver-light/exit.log) held the cabin for 35 or 70 frames. [Headless checks](../records/runs/engines/visual-parity/driver-light/headless.log) covered vehicle_lights, interior_light, check_people and the geometry portion of [window.gd](../godot/tests/window.gd) through closure, omitting save interactions in capture mode. Across both drivers, sill and lean at three steering angles, maximum absolute sill and rim gaps were 1.29 and 1.49 mm.

## Cost

One serial [before](../records/runs/engines/visual-parity/driver-light/baseline.log) and [after](../records/runs/engines/visual-parity/driver-light/timing.log) run of [visual_timing.gd](../godot/tests/visual_timing.gd) on Apple M2, Godot 4.7.2 Forward+ Metal, 1280 × 720. Each fixed view gets 45 warm-up draws and 240 post-draw intervals.

| p95 ms | b42c824 | Trial |
| --- | ---: | ---: |
| Driver day | 16.08 | 16.38 |
| Driver night | 12.77 | 12.64 |
| Pier | 13.83 | 14.39 |
| Carbon | 8.91 | 9.24 |

Night median moved from 11.92 to 12.03 ms and the maximum from 186.06 to 74.71 ms. Wall intervals cannot isolate light cost or establish that stalls improved. Combined regression, review and packaging remain with assembly.

## Assembly checkpoint

The [headless rerun](../records/runs/engines/visual-parity/driver-light/assembly.log) used the b42c824 data and the integrated driver scripts in an isolated project. The standard vehicle light test now checks daylight, dusk power, exterior view, rain and walking. The people test switches between the two default players, checks that each retains its original world layer and that only the body mesh receives the instrument fill, and excludes all 12 bystanders. The 28 trim materials passed their map and lighting checks. The full scene and package still need the mirror changes and a combined review.

## Combined Mac package · 8fe2a3a

The [archive](../records/runs/engines/visual-parity/night/SHA256.txt) passed checksum and strict signature verification after extraction. The signed app launched on Metal with Dummy audio and produced 15 nonblank views. [Full native checks](../records/runs/engines/visual-parity/night/checks.log) passed. Opus cleared the runtime. The [night mirror comparison](godot-mirror-night.md#assembled-metal-checks), [partial lens check](../records/runs/engines/visual-parity/night/mirror_glass.log), [driver transitions](../records/runs/engines/visual-parity/night/driver_light.log) and [withdrawal](../records/runs/engines/visual-parity/night/window_exit.log) used matching generated scenes. The first compared raw and displayed reflections without any new reflection passes.

The [packaged comparison](../records/runs/engines/visual-parity/night/report.json) used --cabin and --baseline records/runs/engines/visual-parity/cabin. Night hand luma reached 58.65 against 38.66 previously and 60.66 in the browser. Raw daylight hand pixels were identical between native builds. Night driver broad RGB error fell from 18.07 to 17.80. All 15 draw and primitive counts held. The outer fingers remain warm, the side window lifts left mirror shadows, and dark saturated paint can lose some saturation. The mirror test checks actual night scene detail instead of targeting the apparently sunlit glass in the browser's static reference.

The [240-frame samples](../records/runs/engines/visual-parity/night/visual_timing.log) measured p95 at 15.86 ms by day and 12.18 ms by night in the cockpit. The [sampled assisted drive](../records/runs/engines/visual-parity/night/render.log) parked at the pier after 2,260 m. This is separate from the real-time drive. No hosted workflow is configured. Browser cabin checks passed and the full browser suite was not rerun. The web game and native trip format are unchanged.

The [real-time wet drive](../records/runs/engines/visual-parity/night/wet-drive.log) used the corrected frame_probe.mjs --people hooks against the assembled project. It reached the pier in 75.90 seconds across 6,098 frames with 72 wiper cycles and 14.93 ms p95. Three gaps exceeded 100 ms. The 116 ms gap was mostly outside measured callbacks. The 144 ms and 452 ms frames coincided with Nico and Lou becoming visible. The latter spent 435 ms inside crew updates, including 119 ms in play and 301 ms in advance. These elapsed times include waits. No section changes or new draw compilations appeared on those frames. Test first visible animation costs before attributing the pauses.

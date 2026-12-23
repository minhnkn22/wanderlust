# Malibu One interior lighting trial · 20 December 2026

> Describes the car used until 23 December 2026. The one that replaced it is in [godot-car.md](godot-car.md). The scripts named below are in Git history.

The [day](../records/runs/engines/visual-parity/interior/15444-14-normal-driver.webp) and [night](../records/runs/engines/visual-parity/interior/15444-21-normal-driver.webp) captures use a save-isolated copy of the c31f636 generated project with the cockpit changes alone. The browser remains the reference. The display and mirrors still show the previous native content.

## Lighting and integration

[Vehicle lights](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/vehicle_lights.gd) share one [shader](../godot/malibu/interior.gdshader) across 28 opaque static trim materials. The existing directional light, sky, shadows, beam and instrument lamp stay in place. The shader reuses the exported base color, linear vertex tint, metallic factor, green roughness channel, normal scale and tangent frame. There are no new textures, passes or dependencies. The two source files add 6,616 bytes before packaging and assembly.

[Browser cabin lighting](../src/cabinLight.js) supplies the glass and visor intersections, sky and footwell weighting, lower hemisphere, screen and rim falloffs. Coordinates are baked vehicle metres, X right, Y up, forward −Z. The stowed angle and pivots follow [trim](../src/trim.js) and the panel center follows [Juniper](../lab/vehicles/juniper.json). Native visors are fixed. Moving meshes including wheel, blades, display and mirrors keep their original materials. The driver and exterior sill copy are separate.

Godot's built-in lighting retains the material response and exterior shadows. The shader approximates directional transmission with ambient occlusion and its direct-light weight. This can also attenuate other incident light. Geometric normals guide the analytic terms and the normal maps still drive surface lighting. Screen spill uses the day cycle, independent of screen content. The roof textile gain, weaker door spill, dash fill and occlusion strengths are hand fits for the native tone map. Texture presence and tint approximate a dark fabric finish. Recheck those assumptions with different cabin assets.

The probe used a temporary scene script with these two changes to the coordinator's entry point. After `windshield.setup(cabin)` call `vehicle_lights.setup_cabin(cabin, pacific.sun, scenery.motion, windshield.parts)`. Pass `game.aperture` as the optional fifth argument to `vehicle_lights.update`. The test runner should copy `interior.gdshader` alongside `windshield.gdshader` and run [interior_light](../godot/tests/interior_light.gd).

## Fixed views

[Measurements](../records/runs/engines/visual-parity/interior/comparison.json) use 15 Metal captures at 1280 × 720, converted with `cwebp -q 90`. All matched the previous cameras, field of view, draw and primitive counts. [visual_parity.py](../godot/tests/visual_parity.py) used `BASE = BASE.parent / 'combined'` for c31f636. Both driver regions also included the following boxes in pixels.

```python
dict(dash=(60,485,260,518), liner=(465,60,604,95), pillar=(744,337,775,355),
     hand=(326,654,358,699), strip=(683,517,781,549))
```

| Mean luma (0–255) | Day browser | c31f636 | Trial | Night browser | c31f636 | Trial |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Visor | 28.5 | 6.6 | 28.1 | 19.9 | 5.4 | 19.6 |
| Overhead console | 16.0 | 8.0 | 15.5 | 24.5 | 22.9 | 22.6 |
| Dash | 91.1 | 104.2 | 97.3 | 22.9 | 19.1 | 21.0 |
| Instrument strip | 40.3 | 44.9 | 43.8 | 41.0 | 31.1 | 41.9 |
| Wheel region | 54.6 | 57.3 | 56.3 | 19.9 | 18.3 | 21.0 |
| Door | 62.3 | 75.6 | 62.4 | 37.8 | 36.6 | 37.7 |
| Hand region | 204.6 | 209.9 | 209.9 | 60.7 | 38.6 | 38.7 |

Broad RGB error against the six [gallery](../godot/gallery.mjs) references fell from 16.09 to 14.20 for the daylight driver and 19.38 to 18.09 at night. The café changed from 9.61 to 9.62 by day and held at 17.56 at night. Carbon held at 11.85 and the pier moved from 9.55 to 9.59. Animated background and wave phases vary. The visor and strip are easier to distinguish. The pillar region got darker by day, the night overhead console remains too contrasty, and the night hand and mixed lower cabin still look dark. The sample boxes include edges and adjacent surfaces.

## Cost and limits

[Baseline](../records/runs/engines/visual-parity/interior/c31f636.log) and [trial](../records/runs/engines/visual-parity/interior/timing.log) ran serially on Apple M2, Godot 4.7.2 Forward+ Metal, Dummy audio. [visual_timing.gd](../godot/tests/visual_timing.gd) samples 240 post-draw intervals per fixed pose after 45 warm-up draws.

| p95 milliseconds | c31f636 | Trial |
| --- | ---: | ---: |
| Driver day | 16.50 | 17.55 |
| Driver night | 12.75 | 13.68 |
| Pier | 14.62 | 14.93 |
| Carbon | 10.31 | 10.24 |

One run per version. The night maximum rose from 80 to 105 ms. These wall-clock timings exclude continuous simulation updates and cannot isolate GPU cost or explain the stalls. Repeat on the assembled build.

[Headless checks](../records/runs/engines/visual-parity/interior/focus.log) verified texture identity, moving part exclusions, two headings, aperture, night, beam and tangent orientation. The regular exit probe waits for a rendered frame and stalled headless. The headless rerun omitted that wait and screenshot only. Both drivers retained their cabin lights throughout arm withdrawal. Full regression, rendered exit and package checks remain with assembly.

## Combined package · b42c824

The [Mac archive](../records/runs/engines/visual-parity/cabin/SHA256.txt) is 245,818,422 bytes. Both the original extraction and the delivered app passed strict ad hoc signature verification. The app launched under Metal and rendered 15 nonblank standard views. The [native suite](../records/runs/engines/visual-parity/cabin/checks.log) includes interior_light. The full scene tests used the matching staged project. Opus cleared the assembled runtime, including 1,200 panning frames per driver and 14 lighting and weather combinations. No hosted workflow is configured. Browser cabin checks passed. The browser game and player storage were unchanged.

Reproduce the [combined comparison](../records/runs/engines/visual-parity/cabin/report.json) with the visual_parity.py command in the [comparison guide](godot-visual-parity.md#cabin-follow-up) plus --cabin. All 15 draw and primitive counts matched c31f636. Mean absolute RGB error relative to Three.js fell from 16.09 to 14.08 for the [day driver](../records/runs/engines/visual-parity/cabin/15444-14-normal-driver.webp) and from 19.38 to 18.07 [at night](../records/runs/engines/visual-parity/cabin/15444-21-normal-driver.webp). The other four differences moved by at most 0.02. Visor brightness was 28.14 by day and 19.56 at night versus 28.46 and 19.90 in Three.js. The daylight pillar fell from 67.91 to 60.93 against 78.01. The night hand measured 38.66 against 60.66. The fixed visors and screen spill remain approximations.

The separate [mirror tests](godot-mirror-glass.md#combined-metal-checks), [two reversing trials](../records/runs/engines/visual-parity/cabin/reverse.json) and [2,260 m sampled arrival](../records/runs/engines/visual-parity/cabin/render.log) passed. The [first exit test](../records/runs/engines/visual-parity/cabin/window_exit.log) passed the light checks but warned about 12 live objects on shutdown. Muting the test environment and freeing the scene before exit produced a [clean repeat](../records/runs/engines/visual-parity/cabin/exit-repeat.log). No runtime change was needed for that test.

The [combined fixed-view run](../records/runs/engines/visual-parity/cabin/visual_timing.log) measured driver p95 of 17.22 ms by day and 12.48 ms at night versus 15.97 and 12.37 in the [previous package run](../records/runs/engines/visual-parity/combined/visual_timing.log). A night frame took 390.98 ms. These single runs cannot establish cause or sustained performance.

# Refracting rain on the driver windshield

20 December 2026 · Local Metal comparison from c5abae3 with the generated 15ac1fa project.

The [native pane](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/windshield.gd) already binds the 46 moving blade parts and supplies glass metres, drift, simulation seconds and both sweep ages. Only [its shader](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/malibu/windshield.gdshader) changes. It reuses the original [browser optics](../src/rain.js) and native bead and runnel field. No new assets, dependencies, uniforms supplied by game code, controls or save fields. The shader grew from 3,397 to 5,035 bytes.

* Above 0.015 water coverage the lens offsets scene colour by up to 0.006 screen widths and 0.012 heights, reversing the browser's vertical convention. The residual ring film blends over the result. Small highlights dim with local linear luminance to keep the unlit sky dark. The intensity curve and bounded transmission are artistic adjustments.
* The opaque depth at the fragment and all four texels of the displaced bilinear footprint must clear the pane by 8 cm on the camera Z axis. Forward+ uses reverse Z. The initial 6 cm margin missed some arm and hub samples. The independent review measured up to 7.3 cm from the driver eye. The revised margin covers that sample, but is not proof across all camera angles. Near fragments discard and invalid offsets use the undistorted colour. The guard is conservative and uses the original fragment's pane depth.
* Only the existing visible wet pane requests screen colour and depth. Dry sync hides it, and the cabin still owns withdrawal and mirror visibility. No separate viewport, persistent copy pass, mip chain or frame clock was added. Godot's opaque snapshot excludes transparent scenery and exterior precipitation. They can show through the alpha blend but cannot themselves be refracted. Side, roof and rear glass and exterior blade motion are outside this change.

## Fixed views

The [pixel test](../godot/tests/rain_glass.py) compares raw PNGs from the [capture](https://github.com/minhnkn22/wanderlust/blob/aefa1c1/godot/tests/rain_glass.gd) with one frozen scene per pose. Count a pixel when any 8-bit RGB channel moves by at least four. The WebPs below are compressed viewing copies.

| Stop | Original | Refracting | Intermittent I, outward |
| --- | --- | --- | --- |
| Moonbucks, 11:00 | [Before](../records/runs/engines/rain_glass/shop-base.webp) | [Off](../records/runs/engines/rain_glass/shop-on.webp) | [Sweep](../records/runs/engines/rain_glass/shop-out-on.webp) |
| Malibu Pier, 21:00 | [Before](../records/runs/engines/rain_glass/pier-base.webp) | [Off](../records/runs/engines/rain_glass/pier-on.webp) | [Sweep](../records/runs/engines/rain_glass/pier-out-on.webp) |

[Counts](../records/runs/engines/rain_glass/pixels.json) compare at tick 31, 60 Hz, wipers Off except for the stroke. A test-only shader with zero displacement isolates refraction from shading. A second bypasses the displaced depth and bounds guard.

| Changed pixels | Shop | Pier |
| --- | ---: | ---: |
| Original vs new | 19,878 | 32,812 |
| Zero offset vs new | 8,966 | 4,751 |
| Guard bypass vs new around rear-view mirror | 148 | 109 |
| Offset effect in swept road patch, Off → I | 159 → 5 | 209 → 2 |
| Offset effect outside sweep, Off → I | 135 → 135 | 117 → 117 |
| Lower cabin including display, mirror interior, pause | 0 each | 0 each |
| Dry original vs new | 1 | 0 |

One dry pixel differed near the left road view at (263, 289), outside the windshield. The pane was hidden. In the inspected night views the headlight pool and road edges bend through beads while the mirror and instrument faces remain readable. The existing eight [wiper views](../godot/tests/wiper_views.gd) rendered successfully. [Window exit](../godot/tests/window_exit.gd) retained the visible pane and matched blade angle for 35 sill and 70 lean ticks for each driver.

## Cost

Apple M2, Godot 4.7.2 Metal Forward+, 1280 × 720 with the project's 2× MSAA. Each row uses original, new, new, original blocks of 20 warm-up and 60 measured draws. These are consecutive post-draw wall intervals in milliseconds with the parked scene held still. The viewport GPU timer returned zero throughout, so isolated GPU timings are unavailable. [Measurements and cameras](../records/runs/engines/rain_glass/timings.json) include those unsupported readings. Counts are identical within each pair.

| Pose | Calls | Primitives | Original median / p95 | New median / p95 |
| --- | ---: | ---: | ---: | ---: |
| Shop wet | 1,495 | 1,529,473 | 9.995 / 10.293 | 10.802 / 11.355 |
| Pier wet | 1,446 | 1,043,553 | 8.756 / 8.888 | 9.626 / 9.981 |
| Shop dry | 3,017 | 2,723,485 | 11.451 / 11.885 | 11.390 / 11.729 |

The wet median increased by 0.81–0.87 ms. Dry differences are small in this run. These samples cannot establish driving performance, first-use stalls or memory residency. No browser, packaging, deployment or full regression run here.

## Reproduce serially on the isolated Metal lane

Set GODOT to the editor executable and BASE to the untouched generated 15ac1fa MalibuOne directory. Use the existing Pillow environment for pixel counts.

```sh
set -e
W=$(mktemp -d /tmp/rain_glass.XXXXXXXX)
P="$W/MalibuOne"
cp -cR "$BASE" "$P"
mkdir "$W/views"
sed -i '' "s|^config/custom_user_dir_name=.*|config/custom_user_dir_name=\"$(basename "$W")\"|" "$P/project.godot"
git show c5abae3:godot/malibu/windshield.gdshader > "$P/rain_glass_base.gdshader"
cp godot/malibu/windshield.gdshader "$P/"
find godot/malibu -maxdepth 1 -name '*.gdshaderinc' -exec cp {} "$P/" \;
for test in wiper_views rain_glass window_exit; do
  "$GODOT" --path "$P" --audio-driver Dummy --rendering-driver metal \
    --script "$PWD/godot/tests/$test.gd" --quit-after 4000 -- --capture-trial "$W/views"
done
python3 godot/tests/rain_glass.py "$W/views"
```

## Coordinator rerun

The [independent pixel rerun](../records/runs/engines/visual-parity/rain-glass/pixels.json) used the real 15ac1fa generated project with only the new shader and a copy of its predecessor for comparison. The number of pixels affected by the optical displacement in the swept box fell from 159 to 5 at Moonbucks and 209 to 2 at the pier. Outside the sweep it remained 135 and 117 respectively. No pixel crossed the four-level threshold in the dashboard, mirror interior, paused or dry comparisons.

[Paired wall timings](../records/runs/engines/visual-parity/rain-glass/timings.json) gave median differences of +0.765 ms in daylight rain, +0.781 ms at the rainy pier and +0.033 ms on dry glass. The GPU counter still reported zero. These measurements precede exterior blade integration.

## Combined package · c38abf1

Opus cleared the 6b606fb implementation. The subsequent 8 cm guard passed the [full native suite](../records/runs/engines/visual-parity/rain-glass/checks.log), [15-view comparison](../records/runs/engines/visual-parity/rain-glass/report.json) and [paired Metal tests](../records/runs/engines/visual-parity/rain-glass/assembled-pixels.json). The signed app launched and the [delivered archive](../records/runs/engines/visual-parity/rain-glass/SHA256.txt) was 244,311,246 bytes. The specific rain, animation and timing trials used the matching generated project. The browser cabin test passed. No browser release or profile changes.

Refraction affected 8,913 pixels at Moonbucks and 4,722 at the pier. None crossed the test threshold on the lower dashboard, mirror interior, pause or dry comparison. The test patch in the sweep went from 159 displaced pixels to 5 in daylight and 209 to 2 at night. Outside the stroke the counts held. Transparent scenery is absent from the opaque screen copy. The 8 cm depth margin is conservative and may exclude other objects close to the windshield.

[Paired shader timing](../records/runs/engines/visual-parity/rain-glass/assembled-timings.json) measured a median cost of 0.787 ms at the wet shop, 0.876 ms at the wet pier and −0.015 ms dry. In the [camera switching run](../records/runs/engines/visual-parity/rain-glass/rain_timing.log) the first wet draw took 17.26 and 5.35 ms respectively. The first dry frame at scene start took 294 ms. The [previous run](../records/runs/engines/visual-parity/rain-glass/previous.log) did not measure the first draw. These are post-draw wall intervals, not GPU timings. The [rendered arrival](../records/runs/engines/visual-parity/rain-glass/render.log) sampled every half simulated second. Its initial rehearsal reported 12 objects at shutdown. The final test muted the world and explicitly freed the scene.

The [real-time wet drive](../records/runs/engines/visual-parity/rain-glass/drive.log) reached the pier in 75.79 seconds with 72 Auto cycles. Of 5,553 frames, p95 was 16.314 ms and one gap exceeded 100 ms at 434.546 ms. This single trial does not establish the cause of the pause. [Exterior validation](godot-exterior-wipers.md#combined-metal-verification) and the fixed-clock clip are separate.

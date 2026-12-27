# Malibu One rear camera in motion · 20 December 2026

The [tailgate shader](../godot/malibu/addons/anka_world/vehicles/rear_camera.gdshader) lifts shadows on the reverse image. In rain at 22:00, the [pier lamp and pavement](../records/runs/engines/parking-motion/pier-rain-near.jpg) separate more clearly than in the [same frame with neutral gain](../records/runs/engines/parking-motion/pier-rain-neutral.jpg). The camera still has a first-use pause on some runs.

## Scope and tradeoffs

- The [browser](../src/parkingCamera.js) supplies the existing optical and steering model. Native code keeps the same 480 × 320 render target, mirrored projection, 55 ms sampling interval and lazy allocation described in [the original comparison](godot-parking.md).
- The dashboard passes the game hour to the existing camera refresh. The fade follows the native traffic lamp night factor in [main.gd](../godot/malibu/main.gd). One scalar multiplies all three channels, tapering to unity at white and in guide cores. The coefficients are chosen for this display. There is no simulated lamp, automatic metering or extra render pass. No new assets, dependencies, browser code, save fields or licence changes. The three runtime sources grew by 520 bytes combined. Package size and GPU memory were not measured.
- With the car backing at 1.25 m/s, the test freezes the sampled image and redraws the panel with gain disabled. Both daylight panels matched their neutral references byte for byte. At night the instrument column and all six sampled guide cores matched exactly.

Between the rails, the dark pier pavement rose from a mean of 5.0 to 19.4 and a standard deviation of 1.26 to 3.30. The shaft changed from RGB #060e1e to #0f224a. At [Moonbucks](../records/runs/engines/parking-motion/shop-rain-near.jpg) the already [lit apron](../records/runs/engines/parking-motion/shop-rain-neutral.jpg) got brighter (77.0 to 113.5), with a modest loss of local contrast (7.49 to 6.33). Ground measurements use weighted display codes on a 0–255 scale in a 100 × 100 patch starting at (470, 255), before JPEG encoding.

## Motion and registration

The [test](../godot/tests/parking_motion.gd) starts 2.4 m ahead of each preset in the driver's seat. It supplies the same signed inputs as the physical keys to game.step at 60 Hz. It holds S for 15 ticks, taps S every third tick through tick 144, applies A on ticks 48–54 and D on ticks 88–94, then holds W to brake and drive away. Only the starting pose is placed. The normal motor, traffic, contact and gear logic move the car. Each run backed 2.57 m before braking. The tests bypass physical keyboard delivery.

A second replay uses one tick per draw and a fresh camera target. The first S tick selected R at −0.073 m/s and produced a registered image on that draw. Six samples through the actual mounted lens checked both sides of the 1, 2 and 3 m ticks on [entry](../records/runs/engines/parking-motion/pier-rain-entry.jpg), when steering [left](../records/runs/engines/parking-motion/shop-day-left.jpg) and [right](../records/runs/engines/parking-motion/shop-day-right.jpg) and near the post. At 60 Hz the feed updated every fourth tick. On the [first D frame](../records/runs/engines/parking-motion/pier-rain-map.jpg) (tick 154 dry, 156 wet), the map marker returned and the former camera rectangle matched a forced redraw at the new station. There were no more camera requests in D.

The lamp shaft centre was measured from the lower ring in exported r61 mesh 26 at preset-local X 1.023 m, Z 3.985 m. The test projects a point 65 cm up the shaft and checks the edge against adjacent pavement. It moves from panel pixel (575, 157) to (658, 183). At tick 141, with the rack straight again, the centre is 3.2 cm outside the right rail, within the shaft radius. The painted guide crosses its base. At the shop the [far bollard](../src/services.js) emerges from behind the pump. These are visual checks on flat ground. The lines cannot predict clearance or detect obstacles.

## Metal measurements

Godot 4.7.2 ed1daf0bf, Forward+, Apple M2, Metal 4.0, 1280 × 720, Dummy audio. Each case starts a fresh editor process on the isolated ab80f37 scene. The shader cache can survive process restarts. The test warms the scene for 45 frames in Park and measures real post-draw intervals with normal mirrors and no pixel readback. It records first activation separately from subsequent reversing. Timing includes engine and OS scheduling and excludes input-device and monitor latency. Short runs cannot establish sustained performance.

| [Final pass](../records/runs/engines/parking-motion/motion.json) | First R ms | Backing frames | Median ms | p95 ms | Max ms | Forward p95 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Moonbucks 11:00](../records/runs/engines/parking-motion/shop-day-near.jpg) | 47.87 | 153 | 15.06 | 20.45 | 61.47 | 16.26 |
| Moonbucks 22:00 rain | 24.40 | 238 | 9.58 | 13.60 | 37.35 | 10.75 |
| [Pier 11:00](../records/runs/engines/parking-motion/pier-day-near.jpg) | 16.71 | 176 | 13.82 | 18.91 | 38.60 | 14.61 |
| Pier 22:00 rain | 17.32 | 261 | 9.09 | 12.70 | 60.77 | 10.08 |

**First-use hitch remains open.** The [first pass](../records/runs/engines/parking-motion/first-pass.json) with the same runtime measured 634.68 ms at the wet pier on first activation despite zero additional draw pipeline compilations reported. An earlier shader iteration hit 667 ms at the shop and the unchanged fixture took 255 ms at the pier. The final pass reused the test cache and added the paired render-cost measurement after timing. This does not establish the cause of the stalls. A headless test in a different project overlapped some initial runs. Only one Metal session ran at a time. A shutdown warning about 12 ObjectDB instances on the first wet pier run did not recur after explicitly freeing the test scene and draining two frames. Verbose final logs reported RGB8 to RGBA8 texture conversions.

The replay compares two whole frames at the same near pose, with the mirrors held. Both update the dashboard. The second also requests a tailgate redraw. Counts include the main view. They indicate render work, not GPU time.

| Site | Panel only, calls | With feed, calls | Added calls | Added primitives |
| --- | ---: | ---: | ---: | ---: |
| Moonbucks 11:00 | 3,024 | 4,606 | 1,582 | 2,598,061 |
| Moonbucks 22:00 rain | 1,507 | 2,417 | 910 | 1,102,136 |
| Pier 11:00 | 2,776 | 3,628 | 852 | 2,000,160 |
| Pier 22:00 rain | 1,459 | 1,949 | 490 | 1,193,473 |

## Repeat on an isolated staged copy

Run from the repository root in a Mac shell with the editor and build volume configured. Use a new output folder and custom user directory. Keep the staged scenery and route unchanged.

```sh
set -eu
source /tmp/malibu-env
stage=$(mktemp -d "$ROOT/ParkingMotion.XXXXXX")
project="$stage/MalibuOne"
cp -cR "$ROOT/Native-ab80f37/MalibuOne" "$project"
sed -i '' "s|^config/custom_user_dir_name=.*|config/custom_user_dir_name=\"$(basename "$stage")\"|" "$project/project.godot"
cp godot/malibu/dashboard.gd "$project/"
for case_id in pier-rain shop-day pier-day shop-rain; do
  mkdir "$stage/$case_id"
  "$GODOT" --path "$project" --audio-driver Dummy --verbose \
    --script "$PWD/godot/tests/parking_motion.gd" -- --capture-trial \
    "$stage/$case_id" "${case_id%-*}" "${case_id#*-}" > "$stage/$case_id/log" 2>&1
done
```

The [retained results](../records/runs/engines/parking-motion/) include raw panel sample values and selected JPEGs. The script emits all poses. Capture mode suppresses profile loading and saving. No packaged launch or browser run was part of this check.

## Combined reverse visibility · 9e52bd1

The [moving replay](../records/runs/engines/reverse-visibility/motion.json) ran on the assembled project with [side mirror tilt](godot-mirror-dip.md) on. Each fresh process backed 2.57 m using simulated pedal inputs, showed the feed on the first reverse draw, checked both steering directions and restored the map in drive. The editor used Metal on the M2 at 1280 × 720 with Dummy audio.

| Location | First reverse draw | Moving p95 | Added feed calls |
| --- | ---: | ---: | ---: |
| Moonbucks day | 18.09 ms | 20.29 ms | 1,582 |
| Moonbucks rainy night | 92.83 ms | 11.14 ms | 910 |
| Pier day | 27.34 ms | 18.56 ms | 852 |
| Pier rainy night | 21.51 ms | 12.79 ms | 490 |

At the pier, the standard deviation of pavement brightness rose from 1.05 to 2.96 ([neutral](../records/runs/engines/reverse-visibility/pier-rain-neutral.jpg), [revised](../records/runs/engines/reverse-visibility/pier-rain-near.jpg)). At the brighter shop it fell from 7.49 to 6.33 ([neutral](../records/runs/engines/reverse-visibility/shop-rain-neutral.jpg), [revised](../records/runs/engines/reverse-visibility/shop-rain-near.jpg)). Daylight comparison and instrument and guide checks passed.

Run [reverse_cut.gd](../godot/tests/reverse_cut.gd) in the same staged project with -- --capture-trial shop or -- --capture-trial pier. In separate launches X from exterior to reverse took [54.33 ms](../records/runs/engines/reverse-visibility/cut-shop.log) and [61.79 ms](../records/runs/engines/reverse-visibility/cut-pier.log) through the first draw. The earlier 634.68 ms hitch remains unexplained. These are single samples with programmatic input, not physical keyboard or end-to-end display latency.

The [mirror measurements](../records/runs/engines/reverse-visibility/mirrors.json) show both sides at −0.215 radians and the centre unchanged. Compare the [parked](../records/runs/engines/reverse-visibility/shop-park.jpg) and [reverse](../records/runs/engines/reverse-visibility/shop-reverse.jpg) strips. Both sites requested eight mirror updates in 12 backing frames and zero outside the cockpit. A partly visible mirror can still show an old frame when its centre is outside the view.

Opus cleared the runtime at 9e52bd1, including a reversing trip from 2cdfc10. The [headless suite](../records/runs/engines/reverse-visibility/checks.log) passed. The [archive](../records/runs/engines/reverse-visibility/SHA256.txt) was extracted and the signed app passed strict verification and launched for 15 standard captures. The dedicated moving and mirror checks used the staged editor project. Browser cabin checks passed. No browser source changed, and the full browser suite and publication were skipped.

# Malibu One · rear camera

Press **S** in the driver's seat to back up. The rear view takes over the map and stays on when you stop. **A** bends the guides left and **D** bends them right. Press **W** to brake and drive forward. The map returns as you change direction. Speed, battery, clock, cruise, gear and destination distance stay on the panel.

**X** switches between reverse and drive at rest. Selecting reverse cancels assist and brings you into the driver's seat. Use **C** for exterior views. **R** retains road recovery. The pause card also lists **/** for wipers.

## Implementation

- [Route export](../godot/route.mjs) takes the tailgate centre, tilt, vertical field of view and wheelbase from [driverOptics.parking](../src/cabinSystems.js). The generated route grew by 74 bytes against fbb6987. The browser, existing car art, cockpit display mesh, streamed world and licences are unchanged. No new dependency or asset.
- [Game](../godot/malibu/game.gd) follows the browser's directionGear selection. Motion beyond ±0.05 m/s takes precedence over the pedal. Inside that band the last selection holds without input. Native assist drives nose first even on a southbound trip. X is the native shortcut for stationary R/D selection. The motor still uses the original pedals. Gear is transient. Loading v1 derives it from speed and assist, defaulting to P at rest. No new save fields.
- [Dashboard](../godot/malibu/dashboard.gd) nests a lazy [480 × 320 SubViewport](../godot/malibu/addons/anka_world/vehicles/rear_camera.gd) in the existing 768 × 470 display. It uses the mirror cameras' world and layer convention. The tailgate sees layer 1 and excludes the layer 2 cabin. The target remains allocated after first use. One RGBA8 colour plane alone is 614,400 bytes. Actual GPU residency, depth and intermediate buffers were not measured.
- The [canvas shader](../godot/malibu/addons/anka_world/vehicles/rear_camera.gdshader) mirrors horizontally once. It adapts the [browser equations](../src/parkingCamera.js) to top-down canvas UVs. A dark edge preserves contrast on pale concrete. The red ticks mark 1 m, the cream ticks 2 and 3 m behind the lens. The path uses the road wheel angle and the 2.89 m wheelbase. These flat-ground guides do not detect obstacles, model slopes or change collision handling.
- Reverse entry and camera cuts request an immediate image. Subsequent updates use the [browser](../src/interior.js) 55 ms interval, quantized to render ticks. Guides and image refresh together. Leaving the cockpit or selecting drive stops tailgate draws. Looking around within driver view keeps the feed running.

## Focused checks · 19 December 2026

[Headless results](../records/runs/engines/parking/head.log) cover 252 comparisons with the production selector, X at rest and while moving, pedal transitions, handbrake, assist, pause, exit, charging and recovery. Node also checked the reference optics with no browser launch.

[Metal results](../records/runs/engines/parking/parking.json) used Godot 4.7.2 Forward+ on Apple M2, 1280 × 720, Dummy audio, dry at 11 am. These are fixed-view whole-frame counts with all three mirrors refreshed for capture. The difference includes the panel update. This measures draw cost, not frame time or sustained performance.

| Pose | Map calls / primitives | Reverse refresh calls / primitives | Added calls |
| --- | ---: | ---: | ---: |
| Moonbucks, 15,444 m | 6,701 / 9,043,579 | 8,294 / 11,642,030 | 1,593 |
| Malibu Pier, 17,698 m | 4,545 / 7,121,124 | 5,413 / 9,121,416 | 868 |

At each stop the rendering server reported **3 requests in 12 reverse ticks** at a simulated 60 Hz and **0 in 12 forward ticks** and **0 in 12 exterior ticks**. Unsampled reverse frames matched the map's draw count. The first panel after a camera cut passed the same projection check after the car moved and steered outside the cockpit. Raw speed and instrument pixels matched on entry. The navigation region matched byte for byte on manual exit at the identical pose, before advancing physics.

The test projects six ground points through the mounted camera and samples their displayed colours. At 3 m the selected A and D samples shift the path centre by −0.799 and +0.483 m respectively. The angles differ because the second input reverses the rack. Above the lines, error against the horizontally flipped image was 5.8–9.4% of error against the unflipped image. The shop pump and the pier post appear on the driver's right.

| Site | Map | Reverse | A | D | Back to drive |
| --- | --- | --- | --- | --- | --- |
| Moonbucks | [Before](../records/runs/engines/parking/shop-map.jpg) | [Straight](../records/runs/engines/parking/shop-straight.jpg) | [Left](../records/runs/engines/parking/shop-left.jpg) | [Right](../records/runs/engines/parking/shop-right.jpg) | [After](../records/runs/engines/parking/shop-return.jpg) |
| [Pier cockpit](../records/runs/engines/parking/pier-left-seat.jpg) | [Before](../records/runs/engines/parking/pier-map.jpg) | [Straight](../records/runs/engines/parking/pier-straight.jpg) | [Left](../records/runs/engines/parking/pier-left.jpg) | [Right](../records/runs/engines/parking/pier-right.jpg) | [After](../records/runs/engines/parking/pier-return.jpg) |

## Stage a disposable Mac check

Run from the checkout with Node 24. ROOT and GODOT point to the build volume and editor. Preserve the fixture's generated ground and apron shaders. Copy only the changed runtime files, then regenerate route.json even when reusing the scenery. Use the following test copy only for checks. The normal build handles the new scripts, shader and route automatically.

```sh
set -eu
source /tmp/malibu-env
stage=$(mktemp -d "$ROOT/Parking.XXXXXX")
project="$stage/MalibuOne"
cp -cR "$ROOT/Native-fbb6987/MalibuOne" "$project"
mkdir "$stage/views"
sed -i '' "s|^config/custom_user_dir_name=.*|config/custom_user_dir_name=\"$(basename "$stage")\"|" "$project/project.godot"
cp godot/malibu/{dashboard,game,hud,main}.gd "$project/"
node godot/route.mjs "$project/data"
node lab/cabin.mjs
node godot/tests/parking.mjs "$project/data/parking.json"
"$GODOT" --path "$project" --headless --script "$PWD/godot/tests/parking.gd" -- --capture-trial
"$GODOT" --path "$project" --audio-driver Dummy --script "$PWD/godot/tests/parking_views.gd" -- --capture-trial "$stage/views"
```

The [standard native runner](../godot/check.mjs) generates the selector vectors in a temporary project. The [Metal test](../godot/tests/parking_views.gd) needs the full scene. Both parking checks require capture mode, which disables trip loads and saves. The focused run did not exercise a packaged build, rain, night, browser rendering or the full regression suite.

## Assembled comparison · ab80f37

Opus cleared the runtime after checking save interchange with 105dcdc, randomized controls and 33 reverse entries. Reverse motion loads in R. Saving at rest in R reloads in Park. The [native suite](../records/runs/engines/parking/checks.log) passed. The extracted [Mac archive](../records/runs/engines/parking/SHA256.txt) passed strict signature verification and the app rendered the 15 standard views. Direct panel captures use the staged project. The browser cabin lab passed. Browser sources were unchanged and the browser suite and deployment were not rerun.

Run [parking_timing.gd](../godot/tests/parking_timing.gd) in place of parking_views.gd above with an empty output folder. Each [stationary sample](../records/runs/engines/parking/metal.log) measured 240 post-draw intervals after 45 warm-up frames on M2 Metal at 1280 × 720. The simulation was held still, with normal mirror scheduling and real display time.

| Site | Park p95 | Reverse p95 | Drive p95 |
| --- | ---: | ---: | ---: |
| [Shop, dry daylight](../records/runs/engines/parking/shop-reverse.jpg) | 14.53 ms | 18.67 ms | 14.11 ms |
| [Pier, rain at 22:00](../records/runs/engines/parking/pier-night-rain-reverse.jpg) | 9.68 ms | 12.45 ms | 10.33 ms |

The guides remained legible at night but the pavement and post are dark. Reverse increased the upper frame times at both sites. One 260 ms pause occurred in Park before first use. These short samples do not isolate GPU time, first activation, or reversing in motion.

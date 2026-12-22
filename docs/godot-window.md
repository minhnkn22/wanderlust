# Native driver window

19 December 2026 · Local Godot 4.7.2 comparison on top of b76d990. Rebuild the people data and include the window shader. Existing scenery works. The installed apps and browser source are unchanged.

## In the car

| Key | Action |
| --- | --- |
| J | Lower or raise the driver glass. Reverse it at any point. Raising it brings the driver inside first. |
| K | Lower the glass and put the left arm on the sill. Press again to bring it in. |
| Shift+L | Lean out, using the right hand on the near rim. Drag or use arrows to look back. Press again to return to the sill. |
| L | Keep the existing time cycle. |
| C | Inspect the pose from outside. K and Shift+L select the seat camera when engaging the pose. |

Window controls are inactive on foot, paused and during transfers. A sip retracts the driver before the existing cup motion, then restores the requested pose. A successful exit commits the walking destination immediately, holds the door until both hands return, then uses the existing [boarding sequence](godot-boarding.md). The window stays where you left it. New presets start closed.

## What is shared

- [Browser controls and camera](../src/play.js), [arms](../src/grip.js), [seating](../src/cabinBody.js) and [hand checks](../lab/cabinHands.test.mjs) define the reference. [Native gameplay](../godot/malibu/game.gd) owns the targets. The exposed fraction moves through full travel in 0.64 s and feeds both glass and Pacific audio. Each arm or lean stage takes 0.58 s and reverses in place. The outside camera uses the browser eye, yaw, pitch and shoulder offset with a dip during the crossing.
- [The baker](../godot/bake.js) retains door membership but omits the shader pane of the detailed cockpit. [Scenery](../godot/malibu/scenery.gd) reuses the only transparent part of the negative-angle door in both views. The [shader](../godot/malibu/window.gdshader) clips that curved pane at the moving edge from [solarGlass](../src/greenhouse.js). The cockpit uses the existing 18% tint. The exterior follows the hinge. A copy of the rounded [interior trim](../src/interior.js) extends down to the outer seal with its top at 1.060 m. Its baked centre identifies it in this cache. Recheck both selections after changing the vehicle.
- [People export](../godot/people.mjs) uses the existing MIT Rocketbox drivers, Juniper wheel, cabinBody seat, rest and wheel solves. Four extra clips each sample 31 steering positions. [Playback](../godot/malibu/people.gd) seeks adjacent poses at the same steering input and blends the skeleton and its separate Bip01 parent. The holder is independent of the roll. Hand fitting covers palm thickness, elbow lift, chest rotation, gaze and the cross-wheel grip. No new source assets, dependency or license. Two [exports](../records/runs/engines/window/people.log) matched across all 48 files. Total 14,515,867 bytes, up 452,152.
- The v1 manual and auto slots keep the original numeric aperture endpoint and add optional window_rest outside the required field list. Loading resolves motion to its target. Missing pose means hands on wheel. Missing aperture means closed. A walking or closed-window save cannot restore an outside arm. A sip resumes before the arm moves.

## Local evidence

| Check | Result |
| --- | --- |
| Node 24 | [Handling](../records/runs/engines/window/node.log), vehicle package and deterministic people export passed. Maximum settled wrist bend 38.85°, deviation 24.51°. |
| Godot headless | [Native runner](../records/runs/engines/window/headless.log) passed 954 handling comparisons, 4,000 traffic comparisons, 80 arrivals, gameplay, restart, people, counter, boarding and window. |
| Contact | [Window regression](../godot/tests/window.gd) and [final moving check](../records/runs/engines/window/moving.log) passed both drivers at the shop and pier respectively, then assist and manual takeover at 6.80 m/s on the road. |
| Compatibility | [Eight files written by eba33f5 scripts](../records/runs/engines/window/v1.log) resumed and transferred with both drivers, both foot and car modes, glass up and down, 4,175 cents and two sips. A separate [boarding run](../records/runs/engines/window/boarding-pad.log) added the fitted trim faces to the usual moving-door test, 9,468 triangles in all. |
| Metal | One [Forward+ run](../records/runs/engines/window/metal.log) on Apple M2 at 1280 × 720, 11 AM. [All 22 camera and render samples](../records/runs/engines/window/window.json) recorded. The audio input followed the aperture using Dummy audio. |

The two contact poses at left lock, centre and right lock for each driver gave 12 samples. The nearest right-hand skin and turned cockpit rim vertices were within 1.50 mm. Left-hand skin over the padded trim ranged from 1.29 mm below its bounding top to 1.14 mm above. At 60 Hz through the straight-wheel return the largest wrist or eye step was 3.60 cm. The deepest body or sleeve vertex in the trim footprint reached 8.19 mm below its top. These are sampled distances. They do not establish exact palm pressure, individual finger clearance or continuous collision avoidance.

| Location | Exterior sequence and outside view | Cockpit |
| --- | --- | --- |
| Moonbucks, pf | [Glass and reach](../records/runs/engines/window/pf-door.jpg) | [Seat](../records/runs/engines/window/pf-seat.jpg) |
| Pier, pm | [Glass and reach](../records/runs/engines/window/pm-door.jpg) | [Seat](../records/runs/engines/window/pm-seat.jpg) |

Read left to right, starting at the top. Both sheets show closed, half open, open and resting. The last exterior row shows the lean and its gameplay camera. Within each stop the five door transforms match, as do the first four cockpit transforms. Fully lowering the glass removed one draw and 504 submitted primitives in each comparison. These are same-build comparisons. The pf shoulder pinches at full reach, the torso rises from the seat and the external eyes stay closer to the car than the gameplay camera. Full-body clearance, listening quality, frame rate and parity with the live browser remain open.

## Repeat

Use a disposable copy of the generated project with a unique custom user directory. Set P to the copy, OUT to a new capture folder and GODOT to the 4.7.2 executable. Start from the repository root. Use one renderer at a time.

```sh
cp godot/malibu/*.gd godot/malibu/window.gdshader "$P/"
find godot/malibu -maxdepth 1 -name '*.gdshaderinc' -exec cp {} "$P/" \;
node godot/people.mjs "$P/data"
node lab/vehiclePackage.mjs
npm run test:handling
node godot/check.mjs "$P"
mkdir -p "$OUT"
"$GODOT" --path "$P" --audio-driver Dummy --script "$PWD/godot/tests/window_views.gd" --quit-after 180 -- --capture-trial "$OUT"
```

The [capture script](../godot/tests/window_views.gd) bypasses profile loading and saving. The local run used a clone of the generated eba33f5 project. No scenery extraction, browser suite, package build, hosted CI or release was run.

## Integrated motion at 4b9f53b

The [real-time run](../records/runs/engines/window/realtime.log) used a fresh native project with 14,515,867 bytes of regenerated people data on M2 Metal. The game itself advanced the clock. After starting assist the test requested K, Shift+L and J. It checked the pose at each stage, rejected any overlap between partly raised glass and an extended arm, and arrived at the pier. This run measured 4,232 post-draw callbacks in 74.58 s, p95 22.72 ms, worst 118.54 ms and two gaps above 100 ms. It exercised different inputs than the earlier drive and cannot attribute differences to the window update alone.

The [exterior preview](../records/runs/engines/window/preview.log) uses the same native controls while fixing the camera for each driver. It samples 432 frames at 30 Hz, with a cut between the two drivers. Set P to the generated project and OUT to a new empty directory. The preview is silent and rendered independently of normal gameplay timing.

```sh
"$GODOT" --path "$P" --audio-driver Dummy --script "$PWD/godot/tests/play.gd" -- --capture-trial --window-test
"$GODOT" --path "$P" --audio-driver Dummy --script "$PWD/godot/tests/window_reel.gd" --quit-after 900 -- --capture-trial "$OUT"
ffmpeg -framerate 30 -i "$OUT/%04d.jpg" -c:v libx264 -crf 18 -pix_fmt yuv420p -movflags +faststart "$OUT/Window.mp4"
```

## Exit from the window poses

Opus cleared the comparison runtime at 4b9f53b and reported that pressing F could replace the dashboard while the camera was still at the driver’s eye. The Metal test failed on that build. The cabin, dashboard, mirrors and interior sound now remain active until the arm is back. The destination and save behavior are unchanged. [Both drivers](../records/runs/engines/window/exit.log) retained the original camera for 35 steps from the sill and 70 from a lean at 60 Hz. Then the exterior took over. Reproduce with the window_views command above, substituting window_exit.gd and a new output directory.

The cockpit copy of the pane now depth-tests behind the front trim while retaining its screen projection. Compare the [original](../records/runs/engines/window/before-trim.jpg) and [corrected](../records/runs/engines/window/after-trim.jpg) closed views. The exterior pane and door geometry are unchanged. The depth offset is an approximation for the current interior, not a change to physical glass. All 22 camera samples ran again without shader errors. The comparison retains the original profile format.

The final [archive digest](../records/runs/engines/window/SHA256.txt) and [native regression](../records/runs/engines/window/release-checks.log) cover 718e0bf. The ad hoc signed universal app passed verification and generated 15 Metal views on Apple M2. The 14.4-second preview was recorded before the cabin-only follow-up. Its exterior window sequence is unchanged.

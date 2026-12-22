# Native Malibu boarding

19 December 2026 · Native Mac comparison built on 819649c and verified at eba33f5. The browser game and older packages were preserved.

## Play

Stop and press F. The camera comes through the side window, the driver ducks and swings both feet out, then turns away after closing the door. Return within four metres and press F from the side or near a bumper. If a path is clear the player walks to the handle and reverses the sequence. A fresh WASD or Space input skips to normal controls. G can queue departure while getting in. A manual input takes over. Esc freezes the motion. Charging, an unfinished pickup or sip, sitting, jumping, a moving car and an obstructed door prevent starting it.

[Game](../godot/malibu/game.gd) commits the destination mode at F and holds the parked car while [Boarding](../godot/malibu/boarding.gd) advances. The existing v1 manual and auto slots therefore reload at the destination, with the same sips, money and vehicle, without replaying the transfer. A successful load or a preset clears the temporary motion. An earlier v1 trip can be on foot beside a rail where only the landing was checked and the new door swing does not fit. If the path to the handle is clear, F keeps the original immediate entry there with the door closed. The HUD reflects the destination during the transition. Traffic keeps updating and checks the approaching walker or the reserved landing. The door, body, cup and camera sample one clock. Switching driving mode on load no longer starts a separate door swing.

## Reuse and fitting

- [Browser motion](../src/boarding.js) supplies the 150 samples of position, yaw, stance, foot placement, lean, brace and opening for the 2.48 s door movement. [Native approach](../godot/malibu/boarding.gd) translates its shorter clear route and walking ramp, retaining native collision extents. A 0.44 s turn joins the variable approach or departure heading to a common pose. The camera uses the [play.js](../src/play.js) side shot with clearance for the pillar and a curved approach.
- [Exporter](../godot/boarding.mjs) bakes Board and BoardCup on both [existing MIT Rocketbox variants](../ASSETS.md#microsoft-rocketbox-avatars). It uses the fitted straight-wheel [cabin pose](../src/cabinBody.js), idle, two-bone legs and [hand solver](../src/hold.js). The left hand releases during the swing. The right carries the same coffee mesh from the holder. The [Juniper hinge](../lab/vehicles/juniper.json) turns the hand targets and the exported door. No new dependencies, asset sources, renderer extensions or license changes.
- The torso bend, closing reach, grip offsets, turn and cup clearance are hand fitted. The whole actor blends uniformly between existing cabin and walking scales. The arm translation tracks stay within the existing Drive and Idle endpoints. The pf upper arm spans 0.25268–0.26802 m in model space, the pm upper arm 0.28580–0.28827 m. No extra limb extension for the door.
- Regenerate the people data together. Two exports matched all 48 files byte for byte. [People output](../records/runs/engines/boarding/people.log) totals 14,063,715 bytes, up 518,640 bytes including the 10,372 byte shared motion table. Existing scenery and texture data are reusable.

## Evidence

Independent source review on 19 December found one blocking regression in `0980ac4`. A save written by the `819649c` scripts at station 15,110 m, car offset −5.25 m, loaded on foot and then refused both F and R followed by F. Only a preset, which resets the trip, gave the car back. A grid of 134,862 clear parked poses had 126,820 that the earlier exit accepted, of which 1,570 failed the new swing check. The fallback above restores entry at those poses. Getting out still requires room for the door. The regression includes this save case. The review used headless Godot only and repeated no rendered views.

[Headless regression](../godot/tests/boarding.gd) and [full native log](../records/runs/engines/boarding/headless.log) cover pf and pm at Moonbucks and Malibu Pier. Each exit and diagonal return carried two sips. Both also exited empty-handed at Moonbucks. The approach started at car X −2.65 m, Z 1.73 m. A separate first-person approach from X +1.55 m, Z +0.6 m exercised a bumper route. Occupied door, charging, pause, repeated input, mid-motion saves, movement skips and G takeover passed.

At 60 simulation steps per second the harness skinned the imported meshes on the CPU. It compared overhead vertices with the exported roof and nearby triangle edges with the moving driver panel including glass. Ten vertical segments sampled the cup perimeter. No sampled door intersections. The measured minima and maxima include the angle changes and handoffs to the normal poses.

| Driver | Minimum roof clearance | Largest head or hip step | Largest wrist step | Largest visible cup step |
| --- | ---: | ---: | ---: | ---: |
| pf | 13.20 cm | 4.12 cm | 10.66 cm | 5.30 cm |
| pm | 7.93 cm | 4.34 cm | 11.13 cm | 5.47 cm |

The camera retained its initial transform on F. The largest position step was 28.12 cm and rotation step 5.40°. The bake measured 9 and 7 samples for pf and 9 and 9 for pm within 2 cm of the fitted grip targets in the first and second halves. These are solver targets with clearance offsets. Exact visible fingertip contact, sole slip, other vehicle surfaces, arbitrary grades, every wheel angle and continuous collision between samples remain unverified.

### Matched Metal views

Godot 4.7.2 Forward+ on Apple M2, 1280 × 720 at 11 AM. Each pair shows the earlier 52fbec8 Mac project on the left and the new motion on the right. The side views use the same car-relative camera 74 ticks into the door sequence. The new return first walks and turns for 109 ticks. The earlier game starts its timer immediately. Camera transforms agreed to 0.000001 per printed component across 52 matched side views. [Before](../records/runs/engines/boarding/before.json) and [after](../records/runs/engines/boarding/after.json) include the changing gameplay camera as well. Matched side views ranged from 659–790 to 654–790 draw calls, with peak submitted primitives changing from 1,834,756 to 1,834,780. Traffic and framing affect workload. These samples do not establish a frame rate.

| Location | Exit | Return | Gameplay camera, exit above return |
| --- | --- | --- | --- |
| Moonbucks, pf | [Pair](../records/runs/engines/boarding/pf-out.jpg) | [Pair](../records/runs/engines/boarding/pf-in.jpg) | [Sequence](../records/runs/engines/boarding/pf-play.jpg) |
| Pier, pm | [Pair](../records/runs/engines/boarding/pm-out.jpg) | [Pair](../records/runs/engines/boarding/pm-in.jpg) | [Sequence](../records/runs/engines/boarding/pm-play.jpg) |

### Repeat

Use a disposable copy of the generated project and a unique custom user directory. Keep its generated shaders and scenery. Set P to the copy and GODOT to the 4.7.2 executable. From the repository root run the following, one renderer at a time.

```sh
cp godot/malibu/*.gd "$P/"
node godot/people.mjs "$P/data"
node godot/check.mjs "$P"
mkdir -p "$P/../boarding-views"
"$GODOT" --path "$P" --audio-driver Dummy --script "$PWD/godot/tests/boarding_views.gd" -- --capture-trial "$P/../boarding-views"
```

The [capture script](../godot/tests/boarding_views.gd) also runs against an unchanged disposable copy of the earlier project. It bypasses normal saves. The earlier project needs its own output directory. Node handling checks passed. A [rendered assisted drive](../records/runs/engines/boarding/drive.log) reached the pier in 150 samples over 2,260 m. No browser regression, release build, deployment or hosted CI was run for this local change.

## Compatibility and replay

The old native build could accept Space and F within one simulation tick, saving a pending jump while driving. A test file created by the previous application scripts reproduced a vertical velocity of 3.8 m/s at zero lift, blocking exit indefinitely. The loader clears only the on-foot jump fields when the saved player is driving. The same old file then allowed F. The regression also exercises the rail-side exception above. No browser profile is read.

To reproduce the silent 17.6-second preview set P to the built project, GODOT to the editor binary and OUT to a new empty directory. The capture uses two 60 Hz steps per image. The four shots use the actual gameplay camera with a cut to an angled approach between leaving and entering. Each driver retains two sips. This demonstrates the motion, not real-time performance.

```sh
"$GODOT" --path "$P" --audio-driver Dummy --script "$PWD/godot/tests/boarding_reel.gd" --quit-after 900 -- --capture-trial "$OUT"
ffmpeg -framerate 30 -i "$OUT/%04d.jpg" -c:v libx264 -crf 18 -pix_fmt yuv420p -movflags +faststart "$OUT/Boarding.mp4"
```

## Release verification

The local Mac package uses eba33f5, including the ecec189 review fix and the subsequent jump-state normalization. The browser runtime, package manifest and browser tests match 819649c. The full browser regression was already green on that source. The focused [browser door comparison](../records/runs/engines/boarding/browser.log) was repeated using an explicit Chromium executable because the default headless shell was absent.

The regenerated [native suite](../records/runs/engines/boarding/release-checks.log) includes 954 handling comparisons, 4,000 traffic comparisons, 80 approaches, native gameplay, restart, crew, café and boarding. A separate test used a save created by the earlier native scripts with Space and F in a single tick. The final generated project allowed exit without removing the save. The older rail fixture is in the automated suite. Neither check used a player profile.

The universal Mac archive passed codesign verification. Its unpacked arm64 application launched with Metal and produced [15 views](../records/runs/engines/boarding/release-views.json) without logged engine errors. [The digest](../records/runs/engines/boarding/SHA256.txt) identifies the local archive. The [528-frame preview](../records/runs/engines/boarding/preview.log) ran against that same generated project through the Godot editor. Intel hardware and exact clearance between frames remain untested. A late obstruction can still appear on a path that was clear when the driver started walking.

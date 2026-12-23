# Native Malibu boarding

23 December 2026 · The motion was rebuilt on captured movement after the owner said getting in and out still looked off. The rules for when F works, saves and skipping are unchanged from 19 December. The browser game keeps its own motion.

## Play

Stop and press F. The camera comes through the side window, the driver puts the left foot out, stands up over it, steps clear and pulls the door shut. Return within four metres and press F from the side or near a bumper. If a path is clear the player walks to the handle, opens the door, sits down hips first and brings the left foot in last. A fresh WASD or Space input skips to normal controls. G can queue departure while getting in. A manual input takes over. Esc freezes the motion. Charging, an unfinished pickup or sip, sitting, jumping, a moving car and an obstructed door prevent starting it.

[Game](../godot/malibu/game.gd) commits the destination mode at F and holds the parked car while [Boarding](../godot/malibu/boarding.gd) advances. The existing v1 manual and auto slots therefore reload at the destination, with the same sips, money and vehicle, without replaying the transfer. A successful load or a preset clears the temporary motion. An earlier v1 trip can be on foot beside a rail where only the landing was checked and the new door swing does not fit. If the path to the handle is clear, F keeps the original immediate entry there with the door closed. The HUD reflects the destination during the transition. Traffic keeps updating and checks the approaching walker or the reserved landing. The door, body, cup and camera sample one clock. Switching driving mode on load no longer starts a separate door swing.

## How people really do it

Footage and papers were used to look and measure only. No photo or footage is in the repository.

| Source | What it gave us |
| --- | --- |
| [Review of entry and exit studies](https://www.longdom.org/articles/486404/a-systematic-review-of-driver-ingress-and-egress-using-passenger-vehicles-considerations-for-designers) | Entry has three phases: open the door, move in, sit. The left leg goes in last. Exit led with the left leg in 90 of 100 motions. Both legs together was only 10%. Hands were used in more than 65% of observations, most often on the wheel. |
| [Fernandes 2023](https://www.mdpi.com/2624-8921/5/4/82) | 49 older drivers used five ways in and three ways out. The most common exit is one foot out with the head leaning forward. |
| [Hanson and others 2007](https://rd.springer.com/content/pdf/10.1007/978-3-540-73321-8_95.pdf) | How far the back bends is what varies most between people. |
| [Shippen and May 2016](https://www.movella.com/hubfs/Downloads/Research%20papers/shippen_may.pdf) | Older drivers across several cars. A small number of movement patterns describes everyone, so one good motion with small adjustments is a fair start. |
| [Footage, a man getting in](https://mixkit.co/free-stock-video/man-getting-into-a-car-and-putting-on-a-seat-36155/) | The hips drop back and sideways while the trunk pitches 60 to 70 degrees and the head falls to wheel height. He lands bowed and still turned out. The left foot comes in last, then the door closes. About 3.5 s from the hips dropping to the left foot in. |
| [Footage, a couple getting out](https://mixkit.co/free-stock-video/couple-getting-out-of-their-car-on-a-road-trip-42523/) | The head turns and leans out as the door opens. The left foot is down about 1 s in. Head and shoulders lead over that foot, the right foot follows, the hand stays on the door, and a step back lets it swing shut. About 3.5 s from door opening to closed. |

No paper gave the length of each phase in seconds, so the timing comes from the two clips. Two people are a small sample. Exit is not entry played backwards: the leading foot, the lean and the hands all differ.

## What was wrong

The old exit twisted the body 90 degrees and brought both legs out together. One foot hovered. One arm held the cup out like a tray while the other hung loose. The driver then spun about 164 degrees on the spot with sliding feet. Entry was that clip played backwards. Each took 2.48 s.

## What happens now

| Getting out, 4.2 s | Getting in, 4.8 s after the walk |
| --- | --- |
| 0 to 0.6 s: look out, left fingertips push the door | 0 to 1.1 s: left hand finds the handle and pulls, a step back clears the door |
| 0.5 to 1.2 s: left foot to the ground, right hand still on the wheel or the cup | 1.2 to 1.7 s: left foot steps up beside the car |
| 1.1 to 2.5 s: lean over that foot and rise, left hand on the door ledge, right foot follows | 1.7 to 2.6 s: right foot over the sill, back bends, head passes under the roof |
| 2.5 to 3.4 s: two steps back, left hand on the rear of the ledge | 2.3 to 3.4 s: hips sit first, left hand on the ledge, right hand on the wheel |
| 3.2 to 3.9 s: the door swings shut | 3.2 to 3.9 s: left foot comes in last |
| 3.9 to 4.2 s: settle to a stand | 3.9 to 4.8 s: the door closes, left hand goes to the wheel |

A 0.44 s turn still joins the walk to the clip at the start of entry and the end of exit.

## How it is made

- **Captured motion.** Hips, spine, shoulders, head and weight shift come from seven MIT Rocketbox clips of people sitting down, standing up, turning and opening a door, a set for each character. [Sources](../ASSETS.md#microsoft-rocketbox-avatars). They are chair and room captures, not car captures. The CMU motion index has no car trial. Data that bars redistribution or commercial use was not used.
- **[Choreography](../godot/people/boarding.json).** When each clip plays, where the hips and feet go, and which hand holds what, in seconds and car metres.
- **[Vehicle](../lab/vehicles/juniper.json).** `entry` holds the seat, handle, door ledge, sill, roof edge and cup, measured on the exported car. The hinge and the wheel were already there.
- **[Solver](../godot/boarding.mjs).** It lays the capture through those keys and adds only smooth corrections. A shoe is fixed at the ball while it carries weight and rolls onto it before leaving. Going over the sill it is steered round the rear pillar. Hips drop until the legs reach. The back leans until the hand reaches and bends until the head clears the roof. Fingers use the shared [hand solver](../src/hold.js).
- **[Playback](../godot/malibu/boarding.gd).** One clock moves the body, door, cup and camera. The clips assume level ground, so `settle` gives each shoe back to the street and each working hand back to the door. The street is about 9 cm off the car's plane at the pier stop.

The bake writes `BoardOut`, `BoardOutCup`, `BoardIn` and `BoardInCup` for both characters. It fails if a planted leg cannot reach or a hold is missed for half its time. If there is no room to stand at the handle, F keeps the immediate entry.

## Checks

[Evidence folder](../records/runs/engines/boarding-motion/README.md) with before and after sheets. [The regression](../godot/tests/boarding.gd) runs both characters at Moonbucks and the pier, with and without the cup. New checks are in bold.

| Measure at 60 steps a second | pf | pm | Limit |
| --- | ---: | ---: | ---: |
| Smallest roof clearance | 12.9 cm | 7.1 cm | above 0 |
| **Skin through the roof, the driver door or the car side behind it** | none | none | none. The car side is new |
| **Largest slide of a planted shoe** | 0.12 cm | 0.09 cm | 1.2 cm |
| **Left fingertip joint to its door point, worst** | 4.7 cm | 4.6 cm | 6 cm on 80% of held frames, hit on all |
| **Largest jump where one clip meets another** | 1.5 cm | 1.9 cm | 3.5 cm |
| Largest head or hip step | 3.1 cm | 4.1 cm | 6 cm, was 10 |
| Largest wrist step | 6.1 cm | 7.1 cm | 15 cm |
| Largest cup step | 2.9 cm | 3.0 cm | 10 cm |

A changed car was also baked for both characters from data alone, with the sill 4.5 cm higher, the roof 4 cm lower, and the handle, ledge and seat moved. Every hold passed the bake's limits. It was not rendered or added to the game.

Seven other native test scripts waited a fixed 4 s for boarding. They now wait for the longer motion. What they check is the same.

## Still open

- Fingertips touch the handle and the ledge. They do not wrap round them.
- Late in getting in, pf's right hand sits up to 5 cm off the wheel rim before it settles.
- The door is let go for part of its swing and coasts.
- pm bows low when getting in, with the least room under the roof.
- The turn after getting out still pivots on the spot with a small foot lift.
- Getting out at the pier ends with the walking camera very close behind the driver, because the car blocks it. The old build ends in the same place. On the way there the cup fills the view for a moment.
- Another car needs its own choreography keys as well as its measurements. The solver corrects small differences, not a truck or a right-hand-drive car.
- Contact between frames, steep ground and other vehicles are not checked.
- The browser game still has the old motion. No Mac package has been made with the new one.

## For Atum World later

Four parts know nothing about Malibu: the solver that lays captured clips through an opening, the clip converter, the shape of the `entry` data, and the ground correction in `settle`. They stay here until a second vehicle or a second game uses them. That use would show which choreography keys can be worked out from the opening. Atum World was not changed.

## Repeat

To rebuild the clips from source, download the FBX files named in [sources.json](../godot/people/motion/sources.json) at the listed commit, then run the converter. Hashes are checked. Normal builds use the committed files.

```sh
node godot/people/motion.mjs <folder of FBX files> <FBX2glTF binary>
node godot/build.mjs <output folder>
node godot/check.mjs <output folder>/MalibuOne
```

For the views, use a disposable copy of the generated project and set P to it, GODOT to the 4.7.2 executable and OUT to an empty folder.

```sh
"$GODOT" --path "$P" --audio-driver Dummy --script "$PWD/godot/tests/boarding_views.gd" -- --capture-trial "$OUT"
```

## History: the 19 December motion

The numbers and pictures in this section describe the earlier 2.48 s motion.

Independent source review on 19 December found one blocking regression in `0980ac4`. A save written by the `819649c` scripts at station 15,110 m, car offset −5.25 m, loaded on foot and then refused both F and R followed by F. Only a preset, which resets the trip, gave the car back. A grid of 134,862 clear parked poses had 126,820 that the earlier exit accepted, of which 1,570 failed the new swing check. The fallback above restores entry at those poses. Getting out still requires room for the door. The regression includes this save case. The review used headless Godot only and repeated no rendered views.

[Headless regression](../godot/tests/boarding.gd) and [full native log](../records/runs/engines/boarding/headless.log) cover pf and pm at Moonbucks and Malibu Pier. Each exit and diagonal return carried two sips. Both also exited empty-handed at Moonbucks. The approach started at car X −2.65 m, Z 1.73 m. A separate first-person approach from X +1.55 m, Z +0.6 m exercised a bumper route. Occupied door, charging, pause, repeated input, mid-motion saves, movement skips and G takeover passed.

At 60 simulation steps per second the harness skinned the imported meshes on the CPU. It compared overhead vertices with the exported roof and nearby triangle edges with the moving driver panel including glass. Ten vertical segments sampled the cup perimeter. No sampled door intersections. The measured minima and maxima include the angle changes and handoffs to the normal poses.

| Driver | Minimum roof clearance | Largest head or hip step | Largest wrist step | Largest visible cup step |
| --- | ---: | ---: | ---: | ---: |
| pf | 13.20 cm | 4.12 cm | 10.66 cm | 5.30 cm |
| pm | 7.93 cm | 4.34 cm | 11.13 cm | 5.47 cm |

The camera retained its initial transform on F. The largest position step was 28.12 cm and rotation step 5.40°. The bake measured 9 and 7 samples for pf and 9 and 9 for pm within 2 cm of the fitted grip targets in the first and second halves. These are solver targets with clearance offsets. Exact visible fingertip contact, sole slip, other vehicle surfaces, arbitrary grades, every wheel angle and continuous collision between samples remain unverified.

### Matched Metal views, 19 December

Godot 4.7.2 Forward+ on Apple M2, 1280 × 720 at 11 AM. Each pair shows the earlier 52fbec8 Mac project on the left and the new motion on the right. The side views use the same car-relative camera 74 ticks into the door sequence. The new return first walks and turns for 109 ticks. The earlier game starts its timer immediately. Camera transforms agreed to 0.000001 per printed component across 52 matched side views. [Before](../records/runs/engines/boarding/before.json) and [after](../records/runs/engines/boarding/after.json) include the changing gameplay camera as well. Matched side views ranged from 659–790 to 654–790 draw calls, with peak submitted primitives changing from 1,834,756 to 1,834,780. Traffic and framing affect workload. These samples do not establish a frame rate.

| Location | Exit | Return | Gameplay camera, exit above return |
| --- | --- | --- | --- |
| Moonbucks, pf | [Pair](../records/runs/engines/boarding/pf-out.jpg) | [Pair](../records/runs/engines/boarding/pf-in.jpg) | [Sequence](../records/runs/engines/boarding/pf-play.jpg) |
| Pier, pm | [Pair](../records/runs/engines/boarding/pm-out.jpg) | [Pair](../records/runs/engines/boarding/pm-in.jpg) | [Sequence](../records/runs/engines/boarding/pm-play.jpg) |

## Compatibility and replay

The old native build could accept Space and F within one simulation tick, saving a pending jump while driving. A test file created by the previous application scripts reproduced a vertical velocity of 3.8 m/s at zero lift, blocking exit indefinitely. The loader clears only the on-foot jump fields when the saved player is driving. The same old file then allowed F. The regression also exercises the rail-side exception above. No browser profile is read.

To reproduce the silent preview set P to the built project, GODOT to the editor binary and OUT to a new empty directory. The capture uses two 60 Hz steps per image. The four shots use the actual gameplay camera with a cut to an angled approach between leaving and entering. Each driver retains two sips. This demonstrates the motion, not real-time performance.

```sh
"$GODOT" --path "$P" --audio-driver Dummy --script "$PWD/godot/tests/boarding_reel.gd" --quit-after 900 -- --capture-trial "$OUT"
ffmpeg -framerate 30 -i "$OUT/%04d.jpg" -c:v libx264 -crf 18 -pix_fmt yuv420p -movflags +faststart "$OUT/Boarding.mp4"
```

## Release verification, 19 December

The local Mac package uses eba33f5, including the ecec189 review fix and the subsequent jump-state normalization. The browser runtime, package manifest and browser tests match 819649c. The full browser regression was already green on that source. The focused [browser door comparison](../records/runs/engines/boarding/browser.log) was repeated using an explicit Chromium executable because the default headless shell was absent.

The regenerated [native suite](../records/runs/engines/boarding/release-checks.log) includes 954 handling comparisons, 4,000 traffic comparisons, 80 approaches, native gameplay, restart, crew, café and boarding. A separate test used a save created by the earlier native scripts with Space and F in a single tick. The final generated project allowed exit without removing the save. The older rail fixture is in the automated suite. Neither check used a player profile.

The universal Mac archive passed codesign verification. Its unpacked arm64 application launched with Metal and produced [15 views](../records/runs/engines/boarding/release-views.json) without logged engine errors. [The digest](../records/runs/engines/boarding/SHA256.txt) identifies the local archive. The [528-frame preview](../records/runs/engines/boarding/preview.log) ran against that same generated project through the Godot editor. Intel hardware and exact clearance between frames remain untested. A late obstruction can still appear on a path that was clear when the driver started walking.

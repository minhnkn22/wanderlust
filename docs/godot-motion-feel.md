# Native motion, ground contact and street light · golden slice playtest

Hands-on pass over native Malibu One after the MacBook Air M2 playtest of
Studio-627598e. Branch `fix/golden-slice-playtest`, 21 December 2026.
Evidence is in [records/runs/engines/golden-slice-motion](../records/runs/engines/golden-slice-motion/README.md).

## Verdict

The report was right and the earlier checks could not see it. Four defects
were reproduced on Metal and fixed in shared native systems. The browser
edition, its saves and the version 1 native save are unchanged.

| Reported | Cause found | State |
| --- | --- | --- |
| Bright orange road pool, feet sunk into it, at 08:13 near station 16872 | 86 street-lamp washes (`src/illumination.js`, additive, `night × 0.083`, hidden by day) were exported without their blend mode and drawn as opaque unlit discs 6.9 cm above the road, above a 1.9 cm sole, at every hour | Fixed |
| Feet sunk on the sidewalk | One height rule (7.1 cm) stood in for a slab drawn at 10.4 cm, a kerb at 11.9 cm, ramps down to 2.2 cm and a bare shoulder at −11 cm. On the ocean sidewalk over two beach bands the walker stood 13 to 21 cm inside the slab | Fixed |
| Limping and glitching while walking | The game stepped on the 60 Hz physics tick and drew at the display rate, so a drawn frame held zero, one or two steps. The avatar then chose Walk or Run from one drawn frame's distance | Fixed |
| Running and jumping broken | Run inherited the same judder (speed 3.98 to 8.03 m/s frame to frame). Jump was an instant 3.8 m/s impulse to 0.70 m with the walk or idle clip still playing in the air, facing snapped 180° in one frame, and motion started and stopped instantly | Fixed |
| Driving like a 2000s game | Same 0/1/2 step judder at any rate other than 60 fps, a rigid body with no pitch, roll or heave, a chase camera bolted to the car's yaw at a fixed field of view, and a dead stop from any speed on touching the kerb line | Fixed, with limits below |
| Graphics behind the browser | The orange wash covered the whole street in every daytime view from the walker. Other visual gaps are listed under unresolved items | Partly |

## What changed

Reusable modules. None holds a place name, station or array index.

- `stride.gd`, now in Atum World's `walking/`: on-foot momentum, turn rate, gait choice with
  hysteresis, kerb easing and the jump cycle. A port of `src/foot.js`
  `steps()` and `src/leap.js` with the same constants: 14/s to speed and
  19/s to stop, 0.93 and 0.095 in the air, turn limit 7.3 − 1.9·run rad/s,
  gather 0.16 − 0.052·run s, launch 2.83 + 0.36·run m/s, 0.25 s landing,
  0.16 s press buffer.
- `godot/malibu/addons/anka_world/vehicles/chassis.gd`: sprung body over planted wheels with the
  browser's lightweight response from `src/play.js` (pitch 118/14.6,
  roll 93/12.8 through the vehicle's own `chassis.lever`, clamps 0.074 and
  0.095 rad, occupant sway and surge).
- `Game.advance(dt, …)`: one drawn frame. It splits the frame into steps no
  longer than 1/60 s and clamps a stall to 0.1 s. `_process` calls it; the
  physics tick is no longer used. The chase camera trails the car's yaw and
  widens up to 6° with speed, as in `play.js`.
- `Game.glance`: a shallow touch on the kerb line or rail slides the car
  along the road. The whole turn costs cos(a)·(1 − 0.45·sin(a)) of the
  speed once, at any frame rate. Clamp the forward dot to [−1, 1] before
  deriving the angle because rounding on a parallel scrape can otherwise
  invalidate both speed and suspension. A post standing in from the edge shoves the
  car up to 0.3 m toward the road at a further cost. A square hit, a crawl
  and the assisted driver still stop.
- `godot/footing.gd` (build tool) and `Road.footing_y`: the build decodes
  every section and records the highest drawn, upward-facing surface between
  −0.45 and +0.16 m under a 0.5 m × 0.25 m grid in route coordinates
  (station, lateral), 5,801 × 77 samples, 0.9 MB, 7 s. A sample is a
  shoe-length footprint because slabs have 2 cm expansion joints. `floor_y`
  stands the walker on that surface plus a 1.9 cm sole. The browser rules
  remain where they agree within 2 cm (lane paint, plates, the shop apron),
  where nothing was baked, and in a build without the file. Home, deck and
  shop floor are decided first, as before.
- `scenery.gd`: lamp washes are detected (`additive` in a current export,
  the tinted unlit opaque mapped plane in an older cache), drawn additive
  without depth write, shadow or fog, at `0.083 × night`, hidden by day.
  `godot/bake.js` now records `additive`.
- `people.gd`: clip from the controller's gait, not from one frame;
  0.24 s blends into and out of Run; a procedural crouch, tuck and landing
  on the thigh, calf and foot bones named in `LEGS`, so both Rocketbox
  avatars and any rig with those three bones per leg share it.
- `boarding.gd`: the body height eases across a kerb or road edge. The
  pier landing straddles the edge of the asphalt.

Save data: `foot`, `chassis` and `trail` are transient. `FIELDS` is
unchanged; `locomotion.gd` freezes the 61 saved keys. A trip saved in
mid-air resumes its fall.

## Measured before and after

Real key events in a real Metal window on the Mac mini M2, isolated
profile, `godot/tests/motion_trial.gd`. Before is the unmodified
Studio-627598e project.

| | Before | After |
| --- | --- | --- |
| Clip changes in 1.9 s of steady walking, 55 fps, `pm` | 20 | 0 |
| Clip changes over the whole 17 s course, `pm` | 82 | 9 |
| Walk speed spread at 55 fps (σ/mean) | 0.27 | 0.001 |
| Run speed spread at 55 fps, range | 0.26, 3.98 to 8.03 m/s | 0.0003, 4.373 to 4.381 m/s |
| Largest turn in one frame | 3.141 rad | 0.133 rad |
| Jump apex standing, running | 0.705 m, 0.705 m | 0.408 m, 0.519 m |
| Driving at 40 fps, distance per frame over speed | 0.67 to 1.33 | 0.994 to 0.998 |
| Body pitch and roll while driving | 0, 0 | +0.022/−0.023, ±0.05 to 0.09 rad |
| Chase field of view | 61° fixed | 61° to 66.8° |
| Kerb touch at speed | 0 m/s from 34 m/s, "Path blocked" | scrapes on: about 6% of speed lost at 7°, about 31% at 29° |

Geometry, `godot/tests/footing.gd` and the scratch probe behind it:
1,500 foot positions every 23 m across twelve laterals. Before, the
first-pass probe counted 27 under the drawn surface and 163 more than 6 cm
above it. After: none under, none more than 3.4 cm above a slab on a ramp.

[Matched day stills](../records/runs/engines/golden-slice-motion/matched-day.webp)
show lane, sidewalk, kerb, ocean sidewalk, pier lot and kerb ramp from the
same camera in both builds.
[Night](../records/runs/engines/golden-slice-motion/matched-night.webp)
shows the wash as light on asphalt with its markings visible.
[Before](../records/runs/engines/golden-slice-motion/jump-side-before.webp)
and [after](../records/runs/engines/golden-slice-motion/jump-side-after.webp)
side views show the jump.

## Checks

`node godot/check.mjs <project>` passed in full with four additions.

- `locomotion.gd`: walk and run for 4 s at 30, 45, 60, 90 and 144 fps and
  on uneven 38 to 75 fps frames (distance within 1.2%, pace ripple under
  2%, one gait change at most); a 0.75 s stall; reversal and stop; jump
  apex and air time at 30, 60, 144 and uneven rates, no double jump, one
  buffered jump, mid-air save and load; road to kerb to slab at the
  reported station, the ocean sidewalk over a beach band, two sand slopes,
  and a moved, data-only footing grid; real W, Shift and Space key events
  through `_process`; six seconds of driving at each rate with squat, dive,
  lean and settling; kerb graze, 29° hit, square hit and assist.
- `avatars.gd`: `pf` and `pm` through the real controller at uneven,
  55, 40 and 144 fps. One clip per gait, at most four changes over idle,
  walk, run and stop, crouch 7.3 cm, ankle tucked 18 and 22 cm in flight,
  hips back within 1 cm.
- `lamp_glow.gd`: the detection rule in both directions, 14 washes in two
  shipped sections, hidden at 08:12, 12:00 and 14:00, additive and at most
  8.3% at 18:00 and 22:00.
- `footing.gd`: 2,554 foot positions against the decoded meshes of two
  sections.

Five existing tests changed with the behaviour: the three that called
`_physics_process` call `_process`; the waypoint walkers in `gameplay.gd`
and `home.gd` release the key a stopping distance early; `sand_tracks.gd`
allows six frames to reach walking pace.

Reproduce the windowed measurements, from the repository root, with the
project built by `node godot/build.mjs <out>`:

```sh
"$GODOT" --path <project> --resolution 1280x720 -s godot/tests/motion_trial.gd -- \
  --capture-trial --fps 55 --mode foot --who pm --out <folder>
"$GODOT" --path <project> --resolution 1280x720 -s godot/tests/walker_stills.gd -- \
  --capture-trial --out <folder> --spots "16872,5.6,1,lane;16872,7.4,1,sidewalk"
```

Set `config/custom_user_dir_name` in the copy's `project.godot` first so a
player's profile is never read. `--mode drive` measures the car.

## Browser comparison

Compared in code, line for line, not in a matched capture: no browser
session was run in this pass.

| | Browser | Native before | Native now |
| --- | --- | --- | --- |
| Step | `requestAnimationFrame` delta, clamped | fixed 60 Hz tick drawn at display rate | drawn frame, substeps ≤ 1/60 s |
| Walk start and stop | 14/s and 19/s | instant | same as browser |
| Facing | 7.3 − 1.9·run rad/s | instant | same |
| Jump | gather, 2.83 to 3.19 m/s, tuck, settle | 3.8 m/s impulse, no pose | same as browser, without vault and perch |
| Body | Rapier chassis or the spring fallback | rigid | the spring fallback |
| Chase camera | yaw eased at 6/s, FOV + 0.14·speed | bolted, fixed | trail decays at 6/s, same FOV |
| Lamp wash | additive, night only | opaque, always | additive, night only |
| Sidewalk height | 7.1 cm rule | 7.1 cm rule | drawn surface |

The browser has the same single sidewalk height. It was not changed here.

## Real-world reference

A bounded pass. No video was inspected: this session could not view
footage frame by frame, so motion is compared with the browser model and
with numbers, not with film. Photographs were viewed privately and are not
stored in the repository. None is at the reported station; each is a proxy.

| Source | Taken | Use |
| --- | --- | --- |
| [Malibupacificcoasthighway.jpg](https://commons.wikimedia.org/wiki/File:Malibupacificcoasthighway.jpg), Coolcaesar, CC BY-SA 3.0 | 2 April 2006, midday, driver's view on PCH in commercial Malibu, not geotagged | Closest street proxy |
| [Pacific Coast Highway Malibu.jpg](https://commons.wikimedia.org/wiki/File:Pacific_Coast_Highway_Malibu.jpg), Carolineliebes, CC0 | 8 July 2023 12:29, through a windscreen, location not stated | Edge line and shoulder |
| [Malibu, California, Pacific Coast Highway (3125721526)](https://commons.wikimedia.org/wiki/File:Malibu,_California,_Pacific_Coast_Highway_(3125721526).jpg) and (3125721622), Ken Lund, CC BY-SA 2.0 | 17 October 2008 11:33, 34.0473 N 118.9240 W, about 25 km west of the pier | Shoulder and light only |

Observations and what followed:

- Lamps on tall cobra-head poles put no visible pool on the road by day.
  The native wash is now absent by day. This supports the fix; it did not
  set the night level, which is the browser's.
- The 2006 road is pale, sun-bleached grey, mean sRGB about 150, 149, 140
  over a lane patch. The native lane at 08:13 averages 61, 62, 64 over a
  patch that includes markings. Exposure and time of day differ, so this is
  a direction, not a target. Not changed: `pavement.gdshader` was tuned for
  parity with the browser and the ground colour is being reworked from
  aerial imagery in parallel. Recommended next comparison.
- The same view has a centre two-way turn lane, a red kerb, a narrow
  sidewalk and parked cars on the shoulder. The native street has a double
  yellow centre line and no parked cars at this station. Not changed.
- The 2023 view has a solid white edge line with a dirt and gravel
  shoulder beyond it, which matches the native shoulder and pier lot
  surface the walker now stands on.
- Repository field references (`lab/coastLight.md`, `lab/sightlines.md`)
  cover the wider coast, not this street at walker height.

## Other findings, not fixed

Ordered by what a player meets first.

1. The car does not follow the drawn ground. It keeps y = 0 on the
   sidewalk (wheels 10 cm inside the slab; the drivable edge is 7.97 m from
   the centreline and the kerb is at 6.37 m) and on the pier's dirt lot
   (11 cm above it). The footing grid now has the heights; four wheel
   samples feeding `chassis.gd` is the next step. It moves the seated eye
   and the boarding pose, so `boarding.gd` and `parking.gd` tests need to
   move with it.
2. Low drawn objects have no collision. The probe met tops of 0.36 to
   0.66 m inside walkable cells near stations 15481, 15840, 16200, 16920,
   17640 and 17820, laterals 6.9 to 8.6 m. A walker passes through them.
3. One 110 to 147 ms frame about 2 to 8 s after launch in every run of both
   builds, also standing still with no section, traffic or crew change.
   Not traced. The 1.7 s gaps logged on the earlier wet drive were not
   investigated here.
4. Run plays at about 1.5 times its authored cadence at 4.38 m/s, and the
   Walk and Run clips are not phase-matched across the blend. Unverified
   against the browser's `gait.js`.
5. `leap.js` vault and perch (jumping onto and over objects) and wading
   are not ported. The native jump clears a kerb, not a wall.
6. The asphalt tone and street dressing noted above.
7. The chassis has no per-wheel suspension, tyre slip audio or road camber.
   The 2.8 mm distance-driven heave is a native approximation, not a model.

## Scale readiness

- Footing is route-relative data. A second route with the same
  `route.json` and section layout gets it from the build with no code.
  It covers 9.5 m either side of the centreline; plazas and side streets
  need a wider or second grid.
- `Road.floor_y` and `Road.blocked` still hold Malibu rules in code: the
  sidewalk span after station 15480, the pier approach, the shop apron at
  14.7 m and the deck. With footing in place the first two are now only a
  fallback and can move to data.
- All 175 sections are decoded at launch (2.7 to 3.3 s here). A longer
  route needs sections loaded as they approach.
- `godot/check.mjs` copies two named sections. A second region needs its
  own pair in data, not in the script.

## Reuse

Reused: the browser's own locomotion, jump and chassis constants; the
existing avatars, clips and bone names; the beach band sample format as
the model for the footing grid; the existing `chassis.lever` vehicle data.
Hand-authored: the procedural crouch and tuck angles (0.42 and 0.4 rad),
the kerb contact shove and its costs, the 2 cm footing tolerance, the
heave amplitude. No asset, dependency or download was added.

Unverified: `godot/bake.js` now writes `additive`, but no fresh browser
export was run; the shipped cache takes the older-cache rule, and only the
rule itself is tested for the new flag. Frame rates above 60 fps were
exercised headless and at an uncapped 65 fps window, not on a 120 Hz
display. Nothing here was run on the MacBook Air.

## Integrated playtest · c6889d3

The [assembly records](../records/runs/engines/golden-slice-motion/integrated/) use a fresh browser export with explicit additive flags and a newly baked walking grid. The home and browser editions are preserved. The package staging folder uses the original builder prefix 29ea476. The coordinator copied in the reviewed parallel-kerb fix before export and verified all runtime scripts against c6889d3. The extracted signature, ZIP checksum, 15 native captures and both sunset contrast checks passed.

The first fresh material test cleared a texture used by the now-explicit lamp material, then incorrectly expected the light itself to cast a shadow. The corrected fixture retains those maps and checks additive blending, no shadow and daytime hiding. The actor at 08:13 at route metre 16872 was reproduced from the game, without the private screenshot. Ground heights were 0.019 m on the lane and 0.123 m on the sidewalk. The new probe covered 2,554 positions in r53 and r61. One tall object remained passable.

The female avatar's Metal input run at a 55 fps cap held a single clip during each steady gait. Standing and running apexes were 0.408 and 0.519 m. The 40 fps car run reached 40.36 m/s, and the normalized frame travel range was 0.9938 to 0.9983. These are controlled tests. They do not establish parity with Three.js or the feel on the owner's laptop. The first wet arrival overlapped the headless suite and had 22 gaps over 100 ms with a worst gap of 1,350 ms.

The aerial layer changed 2,908 pixels near the dunes, 24,084 at the pier and 1,067 on the road bend at an absolute luma threshold of 5. The view toward open water had zero changes at that threshold. The four paired views retained their draw counts. These are subtle distant colour changes. The remaining dark pavement, prop contact, tyre heights and gait cadence deserve further work before scale-out.

The repeat without the regression suite reached the pier in 83.05 s with 72 wiper cycles, p95 24.95 ms, 21 gaps over 100 ms and a 2,465 ms maximum near station 17593. Metal reported one fence timeout. This remains a severe unresolved performance issue. No frame-rate claim or expansion approval.

## The car answers the key again · 27 December 2026

The owner found the older browser game more responsive, "but not too much; quite like GTA6". Both games have the same tyres and the same steering rack. On 23 December this one had been given a second easing before the rack, because the drawn wheel jerked. Now only the drawn wheel is eased, after the car (`game.gd`, `turn_rim`).

| Holding A at | Half the turn after: older game | with two easings | now | Nine tenths: older game | with two easings | now |
| --- | --- | --- | --- | --- | --- | --- |
| 8 m/s | 83 ms | 233 ms | 83 ms | 300 ms | 483 ms | 283 ms |
| 20 m/s | 83 ms | 250 ms | 83 ms | 283 ms | 516 ms | 283 ms |
| 30 m/s | 83 ms | 283 ms | 83 ms | 283 ms | 583 ms | 283 ms |

Reckoned at 60 steps a second from both formulas, without the delay of the screen. `gameplay.gd` holds the key down and checks it.

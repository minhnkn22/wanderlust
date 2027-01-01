# Atum impact review

## Structural vehicle physics 12.0

Run `godot --path . tools/impact/frame.tscn` in Godot 4.7.2 with Jolt. Start with **E**, then try **F6**. Keep the same view and press **V** to replay the trial with the 11.0 vehicle model. Each run starts from the same poses and speeds. A fresh simulation can resolve simultaneous contacts in a different order. **T** slows play and **L** reduces effects.

| Key | Trial |
| --- | --- |
| E | Head-on, orange Model Y at 57.6 km/h against blue S90 at 50.4 km/h |
| F6 | Same pair and speeds with centrelines 1.08 m apart |
| F7 | Defender at 75.6 km/h catches S90 at 14.4 km/h, offset 0.49 m |
| F8 | Defender at 39.6 km/h over a 120 mm kerb under the left wheels |
| F10 | Defender at 75.6 km/h, left wheels on a 25° ramp |
| P | Five-car motorway collision with the Model Y at 120 km/h |
| O / K | Model Y or Defender into a concrete pillar at 100 km/h |
| U / Y / F | Suspension landing, roof landing or offset floor strike |
| X / Z / G | Close, cabin or glass view. Try X with F8, Z with F6 |
| C / H / F2 | Cycle camera, help or clean view |
| F5 / F9 | Save settled damage or restore from `user://frame-12.save` |
| Q | Leave these trials for the original 11.0 motorway |

The upper display follows the blue Defender in P and the player elsewhere. Front, cell and rear are maximum permanent member displacements in millimetres. Twist is the difference between the rail angles at the two ends. The lower display always follows the player's car. DRIVE estimates remaining propulsion. Steering, braking and manual driving use the earlier controls. Reload starts with stopped cars and retains frame shape, bent shields, torn engine supports and wheel damage. Older saves remain separate.

The two oncoming launches start 21 m apart. The rear trial starts with 15 m between origins. The drivers hold their lines in these three trials. The kerb measures 0.65 × 0.12 × 1.4 m. The ramp is 0.74 m wide and 3.6 m long with a 0.2 m thick contact box. These are estimated test fixtures. Wheel and body contacts produce the rotation. There is no launch spin or scripted overturn. P keeps the earlier traffic, braking and avoidance.

### Matched recordings

| Measurement in one pair of takes | 11.0 | 12.0 |
| --- | ---: | ---: |
| E · Model Y drive remaining | 45.5% | 22.8% |
| E · steering wheel intrusion | 40.4 mm | 23.6 mm |
| F6 · steering wheel intrusion | 9.1 mm | 21.2 mm |
| F7 · peak speed of the struck S90 | 49.54 km/h | 49.53 km/h |
| F8 · peak spring compression across loaded corners | 56 mm | 92 mm |
| F10 · peak Defender tilt from upright | 142.7° | 177.0° |
| P · peak Defender tilt from upright | 121.3° | 42.0° |
| P · peak Defender centre height | 2.00 m | 1.39 m |
| P · vehicles involved | 4 | 5 |

In E the Model Y front members displaced up to 105 mm, with no permanent cell stroke. Two of four motor supports failed. In F6 the front and cell readings reached 139 and 8.5 mm. The shift of the motor peaked at 83 mm. In F7 the S90 rear took 35 mm of frame movement while its front stayed straight. The striking Defender took 76 mm at the front. The rear trial shows how similar the overall motion can remain with different local damage. Never add the maximum sheet and member values to estimate a dent. They can occur at different positions.

The motorway SUV in 12.0 stayed upright, lost one wheel and broke all four mounts. The ramp trial rolled it across its roof. These two outcomes are sensitive to initial contact. The ramp is a separate experiment. See the [model assumptions](../../addons/anka_world/vehicles/README.md#structural-vehicle-physics-120) and [probe results](../../addons/anka_world/vehicles/sections.md#reproduce) before using the numbers. The car still rides on one rigid chassis. Arch and tread clipping can occur over sharp edges. The support response is one-way and the unit stays inside its bay. These measurements have no matched-camera crash-film validation.

### Recording and regression tests

Use a fresh output folder per take. The proof script defaults to the motorway. Add `head`, `offset`, `rear`, `kerb`, `ramp`, `pier`, `coolant`, `drop`, `roof` or `floor`. Add `old` to run 11.0 in the same scene. The camera can also take `nose`, `inside`, `windshield` or `high`. Use `low` for reduced effects.

```sh
godot --headless --fixed-fps 60 --path . --script tools/impact/junction_proof.gd -- frame log /tmp/atum-p12 to 212
godot --headless --fixed-fps 60 --path . --script tools/impact/junction_proof.gd -- frame old log /tmp/atum-p11 to 212
godot --path . --rendering-method gl_compatibility --resolution 768x432 --fixed-fps 30 --disable-vsync --audio-driver Dummy --script tools/impact/junction_proof.gd -- frame offset record /tmp/atum-offset12 from 2 to 148
godot --headless --fixed-fps 60 --path . --script tests/anka_frame12.gd
```

The recordings sample 60 Hz physics, save every second frame and hold the captured frames for slow replays. The driving films use the recorded event stream and `block_audio.py` for sound. The separate inspection rig hides the bonnet and bumper and applies prescribed inputs to isolate the supports. The five new scripts in `tests/run.sh things` cover sections, mounts, wheels, shield drag and the playable controls with version switching and save restoration.

### Reproducing the contact grid after asset updates

The motorway comparisons (including 9.0 through 12.0) share a fixed set of sheet-metal samples. The foundation now draws a lighter distant model. Rebuilding the collision grid from its triangles changed the 9.0 storefront strike and the 10.0 pillar angle even though the test launches were unchanged. `crush_grid.bin` holds the local bounds, sampling intervals, face distances, upper profile, bonnet width and crush clearances for the three trial cars. It contains no trajectories, contact events, impulses or rendering meshes. The same 12.0 sheets supply the changed wheel heights, radii and longitudinal positions in `crush_grid.gd` for the motorway trials. Each car still takes glass normals and material strengths from the current foundation. Other streets and cars continue to build their standard shape from the current car folder.

The 20,220-byte file comes from the project's own 12.0 car data at `e2a954b568beb947e5648057cb7ddb47cb8e5429`. Regenerate it from the repository root with Godot 4.7.2 and compare the result before changing a baseline.

```sh
source_dir=$(mktemp -d)
git archive e2a954b568beb947e5648057cb7ddb47cb8e5429 -- assets/cars/model_y assets/cars/defender_110 assets/cars/volvo_s90 | tar -x -C "$source_dir"
godot --headless --path . --script tools/impact/crush_grid.gd -- "$source_dir/assets/cars" "$source_dir/crush_grid.bin"
cmp "$source_dir/crush_grid.bin" tools/impact/crush_grid.bin
```

The runner reads the table once and makes a shallow per-car copy of the shape dictionary. The ordinary vehicle cache remains shared. A change in body dimensions, panels or axle layout warrants a new calibration and new comparisons. Run `anka_pileup9.gd`, `anka_wreck10.gd`, `anka_weight11.gd` and `anka_frame12.gd` from `tests/` with fixed 60 Hz physics.

### Timing the five-car trial

Godot 4.7.2 on shared Linux, six headless runs of 210 physics ticks in the order 11, 12, 12, 11, 11, 12. These are ranges in milliseconds between consecutive physics callbacks, including simulation, effects and trace sampling. The measurements below were taken after the test suite, video rendering and encoding finished. These elapsed times can include scheduling noise.

| Vehicle settings | Median | p95 | Maximum |
| --- | ---: | ---: | ---: |
| 11.0 | 9.26–11.59 | 16.58–22.90 | 24.50–35.49 |
| 12.0 | 8.52–16.49 | 17.53–43.02 | 39.89–113.33 |

The two models produce different secondary impacts in P. These figures compare the cost of the whole incident, including the extra car hit in 12.0. An earlier pass during asset processing had p95 intervals of 24.65–44.48 ms in 11.0 and 22.35–66.28 ms in 12.0. A second pass alongside the regression tests, with the encoders off, gave 16.70–21.58 ms and 19.43–31.73 ms respectively. Its largest stalls were 442 and 308 ms. Both settings can exceed the 16.7 ms budget before rendering. A target-device 60 fps claim would require a separate real-time capture.

## Vehicle weight 11.0

Open `weight.tscn` in Godot 4.7.2 with Jolt, or run `godot --path . tools/impact/weight.tscn` at the repository root. Watch the blue Defender land after the pier strike. Use **V** to compare the same starting conditions and angle with the 10.0 settings. **T** slows the simulation. Real-time video and slowed replays of recorded frames keep the original physics ticks.

| Key | Test or control |
| --- | --- |
| Q | Return from older street trials to the 11.0 motorway |
| P | Five-car motorway, orange Model Y at 120 km/h, blue Defender at 46.8 km/h |
| O / K | Model Y or Defender, 100 km/h, offset 44 cm from the pier |
| U / Y / F | Defender on wheels, inverted onto its roof, or onto an offset concrete block |
| V | Toggle 10.0 and 11.0 for any of those six tests |
| X / Z / G | Bodywork, cabin or glass. Use X in F to see the block. O has the detailed cabin |
| C / B / N / I | Cycle camera, driver, both occupants or damage view |
| WASD / Space | Take the wheel or brake |
| L / H / F2 | Reduced effects, help or clean view |
| F5 / F9 | Save or restore the damage in the new `user://weight-11.save` slot |
| 9 / M | Leave this suite for the earlier motorway or double impact |

The top panel tracks the blue Defender in P and the player elsewhere. Height is the peak centre of mass above the road. Tilt is current inclination from upright. Bump is the greatest positive compression among loaded wheels. The speedometer always follows the player. Save after active crush ends. F9 restores a stationary aftermath including bent rails. Earlier saves use their own slots.

Each drop starts at 5 m/s forward and 6° of lean. Set the upright release 1.12 m above normal height plus the bank correction. The inverted release uses 1.62 m clearance from the vehicle envelope. F adds a 0.58 × 0.56 × 0.76 m block offset 0.22 m towards the left rail. Its position is fixed at setup. Only the initial pose and velocity are prescribed. The estimates and assumptions are in [vehicle weight and landings](../../addons/anka_world/vehicles/README.md#weight-and-landings-110), [shell loads](../../addons/anka_world/vehicles/shell.md), [the stock bays](../../addons/anka_world/vehicles/bay.md) and [secondary impacts](debris11.md).

### Matched recordings

| Measurement | 10.0 | 11.0 |
| --- | ---: | ---: |
| P · peak Defender centre height | 2.98 m | 2.00 m |
| P · peak angular speed | 6.48 rad/s | 5.70 rad/s |
| P · longest measured interval without support | 1.10 s | 0.85 s |
| P · pier contact after release | 1.983 s | 1.800 s |
| P · tilt at the pier | 163.3° | 121.3° |
| P · tilt at 4.17 s | 3.3° | 96.8° |
| P · vehicles hit | 5 | 4 |
| U · peak upward speed | 0.68 m/s | 0.60 m/s |
| Y · residual peak roof depth | 880 mm | 228 mm |
| F · residual rail lift | 0 mm | 51 mm |
| F · peak tilt during the clip | 62.9° | 27.6° |

In the P take the SUV stayed on its side. Two loose parts caused secondary contact events with a combined estimated 145 J. In Y the 11.0 roof depth advanced through 68, 148, 201, 226 and 228 mm. In F the front-to-rear rail angle reached −1.08°. The left rail rose without pressing the roof. The wheel landing is a smaller change. Peak upward speed in the block trial actually rose from 0.32 to 1.24 m/s. The rigid block and tyre stops can still produce a sharp kick.

These numbers describe individual recordings. The runs share launch conditions, gravity, road and traffic. A replay can differ when Jolt resolves simultaneous contacts in a different order. Unsupported time counts consecutive samples without a loaded wheel or upward static contact (normal Y above 0.4). A lateral collision or another moving car may still be in contact. Roof depth and rail lift are modelled residual displacements. No crash-test footage or matched photographic camera has validated the magnitudes.

### Reproduce the runs

From the repository root use a fresh directory per take.

```sh
godot --headless --fixed-fps 60 --path . --script tools/impact/junction_proof.gd -- weight log /tmp/atum-p11 to 250
godot --headless --fixed-fps 60 --path . --script tools/impact/junction_proof.gd -- weight old log /tmp/atum-p10 to 250
godot --headless --fixed-fps 60 --path . --script tools/impact/junction_proof.gd -- weight floor log /tmp/atum-floor to 124
godot --path . --rendering-method gl_compatibility --resolution 768x432 --fixed-fps 30 --disable-vsync --audio-driver Dummy --script tools/impact/junction_proof.gd -- weight roof record /tmp/atum-roof from 2 to 130
```

Use `drop`, `roof`, `floor`, `pier` or `coolant` for U, Y, F, O or K. Omit the trial for P. Add `old` for 10.0 or `low` for reduced effects. `nose`, `high`, `shop`, `inside` and `windshield` select the recorded view. `trace.json` contains the existing motorway fields and one row per physics tick. Heights are metres, `vy` and `down` are m/s, `spin` is rad/s, `landed` is time of first reacquired support in seconds (negative before that), `spring` is compression in mm on loaded wheels, `loads` are newtons, `roof` and `floor` are mm, and `twist` is degrees. `secondary` and `work` count accepted released-part events and their cumulative work in joules. Earlier settings lack these counters. The comparison overlays use 60 Hz telemetry and 30 fps frames. The review mix reconstructs effects from events using `block_audio.py`.

### Processing cost

Six 210-tick P runs alternated 10, 11, 11, 10, 10, 11 under headless Godot 4.7.2 on shared Linux during other tests. Both settings use the optimized crush calculation. These are ranges of elapsed milliseconds between consecutive callbacks. They include physics, secondary effects and sampling, excluding graphical rendering and encoding.

| Settings | Median | p95 | Maximum |
| --- | ---: | ---: | ---: |
| 10.0 | 7.16–7.92 | 13.81–15.09 | 19.05–72.04 |
| 11.0 | 7.24–8.76 | 13.32–18.06 | 18.96–30.56 |

The isolated metal calculation improved. Whole-scene ranges overlap and individual frames still exceed 16.7 ms. A stable rendering rate on target hardware remains unverified. Run `tests/anka_weight11.gd` at a fixed 60 Hz for the controls, landing, pose, comparison and save checks.

## Vehicle destruction 10.0

Open `wreck.tscn` with Godot 4.7.2 and Jolt. All three scenarios use the existing Atum motorway geometry and stock car folders. The overpass and its 0.86 × 1.04 m concrete pier are a synthetic test fixture. The striped column is rigid. Only its upright has a collider. Car, barrier and pillar contacts determine the rollover. The camera and telemetry observe the result.

| Key | Action |
| --- | --- |
| P | Orange Model Y at 120 km/h catches the blue Defender on a five-car road |
| O | Model Y at 100 km/h into the column, offset 44 cm |
| K | Defender at the same speed and offset, using an estimated diesel powertrain |
| V | Repeat the current setup and view with the 9.0 or 10.0 settings |
| X / Z / G | Inspect bodywork, cabin or windscreen. O has the detailed cabin |
| C / N / B / I | Cycle views, see both occupants, driver or damage |
| T / L / H / F2 | Slow motion, reduced effects, controls, hide display |
| WASD / Space | Drive the player car or brake |
| F5 / F9 | Save or restore in a separate slot shared by P, O and K |
| 9 / M | Return to the original 9.0 motorway and double strike |

The upper panel follows the Defender in P and the player in O and K. Tilt is the maximum over the scene. Parts off counts released assemblies, excluding wheels and mirror caps. The speedometer always belongs to the player. Wait for contact to end before saving. Reload brings back the stationary wreck, detached hulls and poses, coolant loss, spent restraints and broken panes. Springs and fluid loss continue. Smoke and flying glass are transient.

The 9.0 switch uses the previous car settings in the new layout. The older motorway scene has a different shop position and no test column. Runs have matching initial conditions. Solver ordering and secondary collisions can differ across separate camera takes. See the [vehicle notes](../../addons/anka_world/vehicles/README.md#vehicle-destruction-100) for the geometry, materials, suspension and cooling assumptions.

### Measured in the recorded runs

| Observable | 9.0 | 10.0 |
| --- | ---: | ---: |
| Cars struck in P | 5 | 5 |
| Defender contact with pier from launch, street view | 1.983 s | 1.983 s |
| Defender tilt at that contact | 163.77° | 163.75° |
| Orange car peak crush in P | 718 mm | 718 mm |
| Model Y peak crush in O | 882 mm | 882 mm |
| Steering hub movement toward driver in O | Fixed | 108 mm |

In P the front bumper came off the orange car at 1.433 s. The Defender lost seven tempered panes over successive contacts and shed the left exhaust at the pillar. In O the bonnet sprang up, the driver's door swung and the front bumper separated. The laminate retained a star crack. The estimated dash moved 138 mm near the driver. In K the Defender recorded 789 mm of peak crush. The drive cut at 6.75 s from low oil pressure. A less severe synthetic radiator strike under sustained load in the thermal test exercises overheating separately. These outputs have no matching instrumented crash or same-camera photograph. The game does not predict injury.

### Reproduce

From the project root, use a different output folder per take. Recording requires a graphics display. The extracts sample actual engine frames. Holds slow the replay and the review track uses event times and the local impact sound bank.

```sh
godot --path . tools/impact/wreck.tscn
godot --path . --rendering-method gl_compatibility --resolution 768x432 --fixed-fps 30 --audio-driver Dummy --script tools/impact/junction_proof.gd -- wreck record /tmp/atum-roll from 2 to 172
godot --headless --path . --fixed-fps 60 --script tools/impact/junction_proof.gd -- wreck coolant log /tmp/atum-diesel to 445
godot --headless --path . --fixed-fps 60 --script tests/anka_wreck10.gd
```

Append `old` for the 9.0 baseline and `low` for reduced effects. Select `pier` or `coolant` for O or K. Select `high`, `shop`, `inside`, `nose` or `windshield` for the other angles. In `trace.json`, `ticks` identifies saved images. `frames` contains all 60 Hz samples. Per car, `parts` is the swinging mount count and released names, `panes` is retained stars, missing tempered panes and live bursts, and `systems` contains litres, temperature in °C and the failure reason. `dash` and `steering` measure estimated rearward movement in mm. `column` is time in seconds, negative before contact. `at_column` is the striking body's tilt in degrees. The separate `glass` field still counts shop windows.

### Timing and limits

Two sets of six 210-tick P runs alternated the versions in pairs on the shared Linux machine. Each set ran 9, 10, 10, 9, 9, 10. The following ranges span the three runs per setting in the second set, during other headless tests. They measure elapsed time between physics callbacks, including contacts, effects setup and recording telemetry. They exclude startup, graphics rendering and video encoding.

| Setting | Median interval | 95th percentile | Longest interval |
| --- | ---: | ---: | ---: |
| 9.0 | 8.37–9.25 ms | 16.87–28.92 ms | 23.65–124.72 ms |
| 10.0 | 8.18–9.50 ms | 18.32–22.29 ms | 44.23–100.67 ms |

During the first set, which overlapped Blender and other tests, medians spanned 7.84–10.16 ms for 9.0 and 7.55–13.55 ms for 10.0. The worst observed 10.0 interval was 174 ms. Timing noise prevents a claim of faster overall collisions or sustained 60 fps. Repeated multi-face grid updates and the warm side-window strike improved in separate tests. Extra moving objects, glass and cabin work add cost. Both effects levels were inspected in OpenGL Compatibility with software rendering. Hardware frame time, Forward+ and matched real crash footage remain unverified.

## Motorway 9.0

Run `pileup.tscn` in Godot 4.7.2 with Jolt. Both trials use the existing three-lane road and Mercado shop with an opening in the barrier. This is a synthetic test track. The road geometry, velocities, steering decisions and reaction times are test inputs. The cars receive no scheduled crash impulses, forced rotations or commands to break a window.

| Key | Trial or action |
| --- | --- |
| 9 | Replay the motorway drive with five cars |
| M | Two Volvos approach opposite corners of a stopped Defender at 32° |
| V | Replay the same trial from the same camera with 8.0 or 9.0 enabled |
| T / L | Slow time or reduce effects |
| C / B / N / I | Cycle views, driver, front seats or damage |
| WASD / Space / J | Take over, brake or sound the horn |
| F5 / F9 | Save or restore stationary damage in the current mode |
| H / F2 | Help or hide display |
| 6–8 / 0 | Return to the earlier intersection tests or the market drive |

On the motorway the orange Model Y starts at 120 km/h. The blue Defender starts at 13 m/s with a 0.19 rad slip angle. Its estimated centre of mass is 0.76 m above the road in **both** versions. The 0.25 m raised island runs along the inside of the service area. Traffic checks projected gaps up to 1.18 s ahead, waits 0.54 s and tests the next lane before turning. It can abandon a manoeuvre during that delay. These are local responses without routes or lane planning. The two motorway scenarios share `user://pileup-9.save` and can restore each other's snapshots. Save after the wrecks settle. Motion, fire and transient restraint forces do not resume.

The 8.0 comparison runs the older pair, suspension and occupant settings on the new road. All the same cars launch from the same poses. The comparison includes the previously available wheel damage and rigid contact fallback. The 9.0 trial enables [simultaneous and glancing contacts](../../addons/anka_world/vehicles/pair_crush.md), [corner creases and mechanical failures](../../addons/anka_world/vehicles/suspension.md) and [anticipation and side restraints](../../addons/anka_world/reacting/README.md). Each feature can be tested independently.

`debris_contact.gd` follows detached wheels and broken street fixtures. It reads Jolt contact impulses and previous velocities. Estimated transferable work is limited by the incoming momentum of the piece. It can dent a missed car panel or strike retained glass. Bolts still fail through the normal fixture solver. Repeated contacts stay quiet until the pair separates for 0.20 s. The cutoffs of 3 m/s and 10 J are estimates. This extra pass excludes generic flying chips. Jolt handles their normal collisions. The separate wheel test sends four wheels into two cars, one bin and one pane and checks that reactions occur once.

### Comparing the runs

Recorded at 60 physics updates per second. Each recording restarts the trial. The clips use sampled images, frame holds for slow motion and offline event-driven effects. Later contacts with moving debris can vary. The tilt in the five-car recording is the largest angle from upright across the cars. In both 9.0 takes the Defender reached the largest tilt.

| Measurement | 8.0 | 9.0 |
| --- | ---: | ---: |
| Cars hit in the motorway run | 5 | 5 |
| Peak tilt, overhead take | 34° | 124° |
| Peak tilt, roadside take | 31° | 119° |
| Broken shop panes, overhead take | 1 | 2 |
| Driver side curtain, orange car | Unavailable | Fired |
| Peak progressive contacts on the centre car, M trial | 0 | 2 |
| Centre vehicle peak crush, M trial | 200 mm | 254 mm |

The two 32° strikes in the M trial load the centre car together on ticks 9–13. In 8.0 both contacts use Jolt's rigid response at this angle. The motorway test also uses Jolt when a car has rolled too far for the horizontal sweep. The torso and arms have limited fitted movement and the curtain is an approximate surface. Body panels can intersect at extreme crush. The deformation grid, tyre rays and failure thresholds are game approximations.

### Reproduction

From the project root, use an empty output folder for each recording. Substitute `dash`, `shop` or `cabin` for `high`, or omit the camera option for the roadside. The headless log records every tick. A capture at 30 fps saves every second tick. Use 60 fps for the double impact.

```sh
godot --headless --fixed-fps 60 --path . --script tools/impact/junction_proof.gd -- pileup old to 210 log /tmp/motorway8
godot --headless --fixed-fps 60 --path . --script tools/impact/junction_proof.gd -- pileup to 210 log /tmp/motorway9
godot --fixed-fps 60 --resolution 768x432 --path . --script tools/impact/junction_proof.gd -- pileup squeeze high record /tmp/double9 to 64
godot --headless --fixed-fps 60 --path . --script tests/anka_pairs9.gd -- sweep
godot --headless --fixed-fps 60 --path . --script tests/anka_pileup9.gd
```

Each `cars` entry contains X, Z in metres, horizontal velocity components in m/s, yaw in degrees, peak depth in mm, drive fraction, maximum corner damage fraction and detached wheel count. `tilt` is in degrees. `wear` gives broken steering links, locked wheels and drag in newtons. `energy` is cumulative work from progressive contacts on each car in joules. Rigid impacts are separate. `seats` gives restraint state with travel in metres and force in newtons. The JSON `timings` array gives median, 95th percentile and maximum wall times between callbacks in milliseconds.

### Timing on the shared worker

Six headless 210-tick motorway drives ran in the order 8, 9, 9, 8, 8, 9 after closing the video recorders. The median callback interval was 6.6–9.0 ms for 8.0 and 7.3–9.7 ms for 9.0. The 95th percentiles were 14.6–17.3 ms and 15.3–19.4 ms. The worst single intervals ranged from 30 to 161 ms and 48 to 128 ms respectively. These include scheduling and exclude graphics. The ranges overlap and cannot establish an overall speedup. A busy crash can still exceed 16.7 ms. No target GPU was tested.

The [isolated double impact](../../addons/anka_world/vehicles/pair_crush.md#angled-collisions-and-pileups) compares grid updates before and after combining simultaneous presses. All 126 comparisons matched. The three-body sweep excludes ground forces, damping and wheel detachment so momentum and energy can be checked across the three cars alone.

## Mercado junction 8.0

Open `junction.tscn` in Godot 4.7.2 with Jolt. The orange Defender coasts towards a blue Volvo. The launch positions, braking policy, pedestrian routes and camera moves are authored. The cars receive no scripted spin, wheel loss or kick towards the shop. You can take over with the normal driving inputs. The separate `living.tscn` still opens on the earlier market drive.

| Key | Action |
| --- | --- |
| 6 / 7 / 8 | Replay the junction, mirror the approach or exchange models and masses |
| V | Repeat this crossing using the other version, retaining the current view |
| C / B / N / I | Cycle cameras, see the driver, see both seats or inspect the damage |
| T / L | Slow time or reduce effects |
| WASD / Space / J | Drive, brake or sound the horn |
| H / F2 | Controls or hide the overlay |
| F5 / F9 | Save or restore settled damage in the current mode |
| R / 0 / 1–5 | Restart at rest, return to the market drive or run the earlier brake and barrier trials |

Both sides of the comparison use the new junction and the same inputs. The 7.0 setting keeps the rigid car contact, original suspension and belted driver. Version 8.0 adds [progressive contact](../../addons/anka_world/vehicles/pair_crush.md), [permanent suspension damage](../../addons/anka_world/vehicles/suspension.md), two front seats in the player car and a belted driver in the other car. The [front restraint model](../../addons/anka_world/reacting/README.md#front-seats-in-moving-collisions) uses estimated loads and a fitted bag surface. No side bags, injury prediction or full fabric solver. Each upright car can participate in one progressive contact at a time. Jolt handles other simultaneous contacts, rollovers and glancing hits outside the supported range.

The commuters anticipate closing gaps. Their first brake inputs can precede the crash. Standing pedestrians can evade cars and respond to approaching wheels, broken props and moving chunks of at least 150 g. A short horizontal approach test predicts up to 180 ms ahead and checks for solid cover. A close hit transfers a limited impulse to the person and the opposite impulse to the loose object. This approximates the walker with a vertical capsule. Purely vertical falls, fragment rotation and lighter chips are outside this test. The default street run shows avoidance. See `anka_debris8.gd` for a wheel strike, cover, recovery and a busy fragment list.

The crossing uses its own `user://junction-8.save`. Wait for debris to settle before saving. F5 refuses a partial snapshot while the two cars are exchanging load. F9 restores damage and spent bags with traffic at rest. The player can drive again and encounter new shards. Active fire, midair motion and ragdoll poses do not resume.

### Recorded crossing

The 2,350 kg Defender starts at 22.2 m/s and the 2,040 kg Volvo at 9 m/s. These are test inputs. The following are measurements from two 196-tick runs, with the last sample at 3.267 s. The heading change is measured from the Volvo's initial −90° heading. Pier stress is the game’s damage fraction for the affected support.

| Measurement | 7.0 | 8.0 |
| --- | ---: | ---: |
| Volvo heading change | 83.7° | 138.2° |
| Defender peak crush | 381 mm | 333 mm |
| Volvo peak crush | 617 mm | 588 mm |
| Peak driver head travel relative to seat | 241 mm | 234 mm |
| Right pier stress | 27% | 44% |

The 8.0 pair deformed over four updates, assigning 45.8 kJ to the Defender and 114.5 kJ to the Volvo. The Volvo lost its front right wheel. The cars met again at 1.18 s and glass broke at 1.33 s. The shop stayed up. One flat tyre and reduced drive remained on the Defender. The two front airbags fired in the Defender. The Volvo driver's frontal bag stayed stowed through the initial side strike. The footage uses sampled Godot frames, held in slow motion and mixed with separate event-driven Foley. Camera angles were recorded on repeated runs. Contact order and loose pieces can vary across builds.

From the project root, run the following commands. The proof script prints final measurements and median, 95th percentile and maximum wall time in milliseconds between physics callbacks. Use `-- old` for 7.0 and `-- mirror`, `-- swap` or `-- low` to vary the trial. Use an empty output directory for each recording.

```sh
godot --headless --fixed-fps 60 --path . --script tools/impact/junction_proof.gd -- to 196
godot --headless --fixed-fps 60 --path . --script tools/impact/junction_proof.gd -- old to 196
godot --path . --fixed-fps 60 --resolution 768x432 --script tools/impact/junction_proof.gd -- cabin record /tmp/atum-cabin from 40 to 92
```

Other camera arguments are `high`, `shop` and `dash`. Omit the camera argument for the street. The JSON file records every physics sample. Its `ticks` list identifies the saved frames. `cars` stores X and Z in metres, horizontal velocities in m/s, yaw in degrees, maximum crush in mm, drive fraction, maximum wheel damage fraction and detached wheel count. Head travel is in metres. Run `tests/anka_junction8.gd` through the same headless command for keyboard control, restoration, traffic, mirror, mass swap and hull reuse checks.

### Cost

Three runs per version on a shared four-core Linux worker used the order 7, 8, 8, 7, 7, 8. Median callback intervals were 6.9–7.3 ms in 7.0 and 8.5–11.1 ms in 8.0. The respective 95th percentiles were 16.7–17.5 ms and 18.5–28.1 ms. The slowest intervals reached 42 ms and 86 ms. These are headless wall times including scheduling. The 60 Hz simulation can still miss a frame budget. No target GPU measurement is available.

The revised hull skips unchanged cells. The standard drive reused 35 cells alongside 89 writes on the Defender. Grid deformation also skips unused columns and reuses weights. Two isolated runs comparing the old and revised deformation calculations gave identical results across 540 checks. With two damaged faces, the median press fell from 6.0–7.5 ms to 3.5–4.0 ms. With five, it fell from 12.0–17.6 ms to 5.8–6.8 ms. These isolate one operation and exclude rendering.

The four earlier review reels use the Model Y in `assets/cars/model_y`. Each shot runs for four seconds followed by a half-speed replay, except for the six-second building shot and its eight-second replay. The yard, paint, cameras, lighting, speeds and blast settings are test inputs. The yard has no traffic AI routes or save data. The sound mix is original synthesized Foley, shared across the comparison and added offline. The game's optional spatial sounds have a separate test.

## Mercado 7.0

Open `living.tscn` in Godot 4.7.2 with Jolt. The opening 18-second drive still allows immediate takeover. The street now uses a separate `user://mercado-7.save` snapshot. The former 6.0 results below describe the earlier revision.

| Key | Trial |
| --- | --- |
| 0 | Market drive with traffic, a window, cold case, fire and structural failure |
| 1 / 2 | Full braking from 100 or 120 km/h |
| 3 | Full-width barrier at about 56.6 km/h |
| 4 / 5 | Left or right 25% overlap at about 64.3 km/h |
| B / I / C | Driver, damage or next exterior camera |
| T / L | Slow time or change effects budget |
| R / H | Fresh manual start or controls |

The barrier uses the normal vehicle controller and starts at rest on the street. The car coasts from 10 m away with the NCAP reference mass. The corner barrier has a faceted 150 mm inside radius, approximating IIHS protocol VII. Its markings are illustrative. In a barrier trial the automatic driver applies the brake after 1.85 s. F5/F9 retain the selected barrier along with the settled scene. Save only after the crash has settled. Returning to 0 or R removes the fixture.

A separate regression drives the same car into a 260 mm square post twice at 36 km/h. Peak crush grows from about 43 cm to 62 cm. A 50° glancing case uses the rigid response. The fixtures test continuity and energy limits, with no reference measurements for those two cases.

The [free chassis](../../addons/anka_world/vehicles/README.md#progressive-frontal-contact) integrates loading on eligible fixed surfaces, and a constrained upper body follows the measured seat velocity. See [people](../../addons/anka_world/reacting/README.md#fixed-supports-and-seated-occupants). Pedestrians seek a brace against intact load-bearing surfaces. Their capsule can still meet moving fixtures. The wrists are fitted to the baked steering wheel. There is no airbag, occupant injury model or reaction force back onto the car.

### Three connected bays

The centre piers share the shopfront with two shorter side spans. Losing a bearing transfers load to its neighbour. A failure can propagate to the next bay or stop after one. Each wing has four pier courses and five detachable bodies released in stages. The lintel, lettering, fixtures, glazing and upper floor follow the supports. Fixed masonry shields heat, sight and hand placement until the pieces detach. The outer returns, rear structure and surrounding district remain fixed. Failure thresholds, material fatigue and timings are estimates for play. This lab does not rebuild city navigation or acoustics.

In this street, a walker approaching a blocked route sweeps a 24 cm radius capsule up to 1.1 m ahead and tries a short detour. An open path lets the walker head directly for the original destination. Intact glass and retained shards also block the walker while leaving the view clear. Loose glass drops out of the walking test. The capsule still meets loose masonry, which no longer supports bracing. The live impact kit samples three rays from each new source to the camera through the same supports that shield heat. Full obstruction reduces the level by about 12 dB. A missing pier restores full gain. The rotated bay test checks both changes before and after restoring a save. These are local checks at the next step or sound onset. The review films use separate Foley.

The main annealed pane retains edge pieces, the side windows use tempered fragments and upper panes tear in laminated strips. Flat panes use a planar Voronoi clipper, preserving 3D pieces for collision. The 4.0 and 5.0 comparison shop requests the general cutter to preserve its original contact order. The legacy tests caught a change in how the car met the cold case when shard contact order changed. See [window costs and limits](../../addons/anka_world/breaking/pane.md).

Two alternating headless runs per version of an 8.6 MJ isolated shop burst gave 95th-percentile callback intervals of 21–28 ms with fixed side bays and 22–29 ms with moving side bays. The worst 7.0 intervals reached 66–95 ms on a shared four-core Linux worker. This is sensitive to scheduling and excludes rendering. A large collapse can still stall a frame. The design borrows the idea of connected islands from Blast and coordinated opening changes from the [Siege production presentation](https://media.gdcvault.com/gdc2016/Presentations/LHeureux_Julien_Art_Of_Destruction.pdf). Neither SDK is linked.

### Reproduce

Use a fresh output directory for each capture. The last command requires an OpenGL display. It writes one JPEG per simulation sample and `trace.json` with tick, signed world forward km/h, maximum grid crush in mm, yaw in degrees and world Z in metres. Modes 1, 2 and 3 in this recorder correspond to keys 3, 4 and 5. Append `cabin` or `low` after the directory to change the view or effects budget. The full drive recorder still uses 30 fps.

```sh
for name in impact7 occupants7 bays7 materials7 controls7 living6; do
  godot --headless --path . --fixed-fps 60 --script "tests/anka_$name.gd" || exit 1
done
godot --rendering-method gl_compatibility --resolution 800x450 --fixed-fps 60 --path . --script tools/impact/impact_proof.gd -- 2 ../left
```

## Mercado 6.0

Run `godot --rendering-method gl_compatibility --path . tools/impact/living.tscn` with Godot 4.7.2 and Jolt. The separate playable project opens on this scene. Let it run for 18 seconds. The driver operates the pedals and steering from the car's current speed, heading and location. Take over at any point. The road, traffic, display cases, people, fire and debris keep running through the whole drive.

| Key | Action |
| --- | --- |
| 0 | Start a fresh 120 km/h drive |
| 1 / 2 | Apply full braking from 100 or 120 km/h |
| W / S, A / D | Accelerate or reverse, steer |
| Space, J | Brake, sound the horn |
| R | Start at rest in manual control |
| C | Cycle chase, street cameras, overhead and shop |
| I / B | Inspect damage or watch the driver |
| T / L | Slow motion or reduce effects |
| F5 / F9 | Save or restore the settled scene |
| H, F2, Esc | Controls, hide the display, exit |
| Tab | Switch to or from Crash Lab 5.0, starting a fresh instance |

### What changes the outcome

The car starts 58 m from the shop. At 100 km/h with full brakes its origin stopped 16.5 m short in the recorded run. At 120 km/h the nose broke the window and the car stopped before the cold case. The opening drive brakes later. In the filmed take it clipped a car at 1.13 s, broke the first pane at 1.92 s, damaged the front left tyre and came to rest with its origin 3.82 m inside. The dashboard shows the fraction of drive available through the surviving wheel mounts and axles. With 74% left the car reversed 41.82 m, then drove back under power.

The displaced cold case loaded a concrete lining. Breaking that section with sufficient work triggered a short at 2.53 s. The wiring and fuel locations are authored. Heat builds up across the packaging, bin and drums with distance and shielding. The first drum ruptured at 10.63 s. The shop lost support at 10.77 s and the second drum burst at 11.43 s. The shop has six panes. Only the large entrance retains individual shards on the frame. A second hit, wheel pressure or frame loss can release them. Repeated vehicle impacts can also break a support without any fire. The rotated shop test loads one pier to 52%, saves and reloads, then severs it on the second hit.

Each restart runs new contacts. A different glancing hit, shelf orientation or loose fragment can change the trajectory, keep the case intact or trap the car. The driver can rock the car using the pedals and steering. After two unsuccessful attempts it gives control back. Use **R** if the car is pinned or disabled. The body uses rigid contact shapes and a deforming skin. The cooling cabinet carries the mass of its moving cover. The bay can collapse locally. The surrounding buildings remain fixed. This fictional fixture uses the [Mercado sources](#cost-scope-and-sources) and existing car and character packs. Its loads, delays, tyre constants and cause of ignition are gameplay estimates. No matching crash footage or measured vehicle telemetry was available for calibration.

The demo uses four full chassis, a local junction controller and three pedestrians. Two approaching cars judge stopping distance and a closing gap. Walkers check visibility against solid walls, can react again after reaching cover and can stumble at low speed. The [street module](../../addons/anka_world/streets/README.md) separately supports damage through transitions between lane driving and free Jolt bodies. Set `wrecks.living = true` before `wrecks.join(ride)` to opt into that behavior in a map. See [vehicles](../../addons/anka_world/vehicles/README.md) for the per-wheel model and [breaking](../../addons/anka_world/breaking/README.md) for the exact clipping comparisons.

**F5** writes one local slot in `user://mercado-6.save`. The older lab has its own file. Save after the scene settles. **F9** returns the cars at rest in manual control with damage, remaining glass, support fatigue, displaced props, marks and spent drums. Loose debris has a budget. Fire, heat, moving ragdolls, loose panel motion and ongoing reactions expire. People return standing. A mid-crash save can settle differently.

### Repeat the measurements

```sh
godot --headless --fixed-fps 60 --path . --script tests/anka_living6.gd
godot --headless --fixed-fps 60 --path . --script tools/impact/living_proof.gd
godot --headless --fixed-fps 60 --path . --script tools/impact/living_proof.gd -- low
tools/impact/living_capture.sh ../mercado-review
```

The capture requires a display, FFmpeg, Python 3, Pillow, NumPy, SciPy, Liberation Sans and DejaVu Sans Mono. Use an empty folder. Four fresh 30 fps captures sample a 60 Hz simulation. The chase take is continuous. The alternate take uses six cameras. The editor checks position, time, speed and damage agreement before pairing views. Replays repeat source frames and stretch the event-based sound. The braking comparison uses the right-hand run for audio. The files in `videos/` use recorded physics events and synthesized Foley. The live project uses the impact kit and the [everyday sound bank](../../assets/sounds/everyday/CREDITS.md).

Two passes per effects setting in full, reduced, reduced, full order on four shared Linux CPUs gave these intervals between physics callbacks in milliseconds. Each run covered 18 simulation seconds. Measurements include scheduling delays and exclude startup, display capture, live sound and GPU rendering.

| Effects | Median | 95th percentile | 99th percentile | Slowest interval |
| --- | ---: | ---: | ---: | ---: |
| Full | 4.65–6.46 | 9.89–17.67 | 15.14–32.48 | 53.28–148.13 |
| Reduced | 4.89–5.04 | 10.43–10.67 | 16.38–19.84 | 29.20–107.33 |

The 60 Hz budget is 16.67 ms. Both settings saw stalls. This run cannot establish a sustained rendered frame rate. Reducing effects thins the smoke and light work along with the existing debris budgets. Contact resolution and heat propagation continue.

## Crash Lab 5.0

Run `godot --rendering-method gl_compatibility --path . tools/impact/crash_lab.tscn` in Godot 4.7.2. Each key starts a fresh experiment. Speeds are initial conditions. Rolling resistance and braking change the speed before contact.

| Key | Start | Look for |
| --- | --- | --- |
| 1 | 30 km/h, parked car | Offset contact, modest permanent crush, tyres still inflated |
| 2 | 100 km/h, pillar | Folded bonnet, wheel displacement, a swinging front door, torn bumper and drag marks |
| 3 | 80 km/h, crossing | The moving target takes the side hit and travels through the shop window |
| 4 | 90 km/h, storefront | A window, a shelf, its contents, a cold case and the rear lining react in sequence |
| 5 | 67 km/h, fuel drums | The first drum ruptures on contact. The second needs sustained heat. Watch the sign and support piers. |
| 6 | 115 km/h, motorway | Three drivers react to closing speed. Five cars exchange momentum. |
| 7 | 45 km/h, repeated impact | The same car hits a post, backs up under power and hits it again. This is the opening run. |

Let run 7 play for eight seconds. **V** restarts the current trial with the other physics version. **R** starts fresh. **WASD** takes control and **Space** brakes. **C** cycles through automatic, chase and overhead views, plus a shop interior in run 4. **B** shows the driver in 5.0. **I** inspects damage. **L** toggles reduced effects. **F1** shows vehicle credits. **Esc** exits. The chase view follows a manual detour outside the fixed cameras.

**F5** replaces one local 5.0 snapshot in `user://crash-lab-5.save`. **F9** loads it and gives you manual control. Wait for objects to settle. Vehicles resume at rest. Damaged contact shapes, broken panels, loose wheels, street furniture, scorch and tyre marks, spent drums, shop supports, window states and displaced cases survive. A bounded set of fine fragments returns as visual debris. Lost door and mirror props, fire, heat, smoke, reactions and velocities are transient. Walkers stand at their saved controller positions. Saving in midair can leave objects free to fall. The lab keeps its data separate from Mercado and town saves.

### What to compare

- **Two impacts.** Both versions bypass the optional 30 cm automatic drive cut-off for this test. All other runs retain it. The car coasts, reverses at 1.58 s, applies forward drive at 3.22 s and brakes at 6.30 s. No teleport or second launch impulse occurs. The first collision speed is 43.5 km/h. A ray at 55 cm above the local road datum measures the centre of the collision surface. After the first impact the 4.0 collision surface stayed in place and the 5.0 one moved in 34.5 cm. The 5.0 surface moved in 40.7 cm after the second impact. The second contact itself was 30.8 cm farther back in car space than the first. The maximum reverse distance along the road from first contact fell from 7.24 m to 5.15 m. The second impact speeds differ because the car responds to the same inputs.
- **Offset post.** Watch the front-right wheel separate, then the chassis settle on the remaining supports. The new [chassis option](../../addons/anka_world/vehicles/README.md#adaptive-collisions) estimates loss of steering authority, suspension travel, grip and drive. The dashboard power figure is the available drive fraction before individual wheel losses.
- **People.** The [seated m08 mesh](../../assets/people/rocketbox/CREDITS.md) uses a belt and damped torso and neck motion driven by changes in velocity. Hands stay near the rim. The pose contributes no forces or injury prediction. Pedestrians estimate time to the car's path, wait an estimated 220 ms and move away or dive. They have no occlusion or full navigation model.
- **Market.** One pane breaks on the storefront run. A shelf and a cold case transmit a second load into the car as the case strikes the lining. In the fuel run all six panes break. The two brick piers track accumulated pressure independently. The sign panels can split, and a bent metal shade can swing from its surviving bracket. In the recorded fuel runs the first blast preceded the support-loss event by 33 ms in 4.0 and 150 ms in 5.0. This is the beginning of a local collapse. It does not measure the fall time of an entire building. The material thresholds are estimates.

### Reproduce the comparison

From a full checkout containing commit `1e2d342`, provide a fresh destination and an OpenGL display. The recorder extracts that revision, adds just the shared inputs and recorder, then runs both versions. A standalone playable zip can run the trials and tests without the Git archive.

```sh
tools/impact/proof_capture.sh ../comparison
godot --headless --fixed-fps 60 --path . tools/impact/crash_lab.tscn -- return check five
godot --headless --fixed-fps 60 --path . tools/impact/crash_lab.tscn -- fuel check five low
```

The comparison uses 30 source frames per second at a fixed 60 Hz physics rate. The 4.0 post, shop and fuel shots reuse the original 896 × 504 takes through their shared camera interval. New takes are 768 × 432. The repeat test uses fresh takes in both versions. The interior replays check frame times, speed and damage against the exterior pass. The passenger view pairs two 5.0 angles. Slowed segments repeat frames and stretch the physics sound mix from the 5.0 event log. The normal-speed 5.0 cut has no overlays. The lab uses in-engine sound during play.

### 5.0 timing checks

Two alternating passes per trial with full effects, reversing the order on pass two. The table reports the range of 95th-percentile intervals between physics callbacks in milliseconds. The 4.0 column uses the legacy settings in the same executable. Godot 4.7.2, Jolt, four shared cloud CPUs, headless. Other tasks used the host. There was no target GPU test.

| Trial | 4.0 p95 | 5.0 p95 |
| --- | ---: | ---: |
| return | 1.77–2.56 | 4.19–4.45 |
| pillar | 3.04–5.04 | 2.73–6.95 |
| shop | 6.38–7.38 | 9.37–10.79 |
| fuel | 6.53–13.72 | 10.18–10.46 |
| crossing | 11.88–12.40 | 9.10–17.28 |
| queue | 5.68–7.66 | 6.42–19.01 |
| parking | 3.42–3.58 | 3.26–4.50 |

The 60 Hz budget is 16.67 ms. Crossing and queue each missed it at p95 on one pass. The worst single 5.0 interval reached 100.51 ms. Some spikes also occur on the reference runs. Launch overhead is excluded. This test includes scheduling noise and cannot establish a stable rendered frame rate.

### Original 4.0 capture workflow

Use a fresh output directory. The capture uses an OpenGL display, FFmpeg, Python 3, Pillow, NumPy, SciPy, Liberation Sans and DejaVu Sans Mono. To change the executable set `GODOT` in the environment.

```sh
tools/impact/trial_capture.sh ../crash-review
godot --headless --fixed-fps 60 --path . tools/impact/crash_lab.tscn -- shop check
godot --headless --fixed-fps 60 --path . tools/impact/crash_lab.tscn -- fuel check low
```

The names are `parking`, `pillar`, `crossing`, `shop`, `fuel` and `queue`. Each recording includes an uninterrupted run, the contact at half speed, then the physical aftermath at half speed. The inspection camera cuts to the scene as it continues to settle. The shop uses a second take from inside only if its frame readings and event history match the exterior take through the replay. The editor reuses every original frame twice for slow motion. It never interpolates damage. Under `videos/` it writes six MP4s, a chaptered review and a 40-second cut at normal speed with all overlays removed.

The speed readout follows the player's body. Max crush reports the deepest displacement recorded by any car's damage model. Panes lost counts shattered sheets. The 60 Hz simulation is sampled at 30 fps. The review mix uses event timing and original synthesized sounds in `block_audio.py`. Playable mode uses the spatial impact kit. Sound propagation, levels and material responses are estimates.

### Implementation and limits

* The [chassis](../../addons/anka_world/vehicles/README.md) uses rigid collision shapes, a deforming rendered shell and four suspension rays. A sideways hit can release the latch, then a further hit or strong lifting impulse can tear the door off. The [Model Y](../../assets/cars/model_y/CREDITS.md) is the only pack here with a separately cut fascia. The motorway also uses the [S90](../../assets/cars/volvo_s90/CREDITS.md) and [Defender](../../assets/cars/defender_110/CREDITS.md). The vehicle mass settings are estimates.
* The shop has six panes, bonded piers, staggered floor sections, an independently supported sign and a sacrificial rear concrete lining over a solid wall. Steel ends and settling dust are visual. Ceiling lights can hang from one pin. The shop's outer shell and neighbouring buildings remain fixed. This is a destructible bay in a fictional test street. It has no city streaming or widespread structural simulation.
* Local traffic reacts after a short delay. Pedestrians use flinches, short escape targets and a ragdoll impulse for close escapes. These are simple local decisions. The spill, tyre marks, electrical sparks and steam are visual cues. Vehicles have no fluid solver. Heat is accumulated in 100 ms steps with three shielding rays against layer 8. The thresholds, spread distances and blast energies are gameplay estimates.
* Each trial has a ring of 440 road marks, up to 90 sparks at once in the vehicle residue pool, 36 heat sites, 5 rendered flame sources and 20 scorch marks. Full and reduced modes respectively limit simultaneous impact bursts to 5 and 2. Once over 32 or 10 loose pieces of glass, up to four small sleeping shards per quarter second can be retired beyond 20 or 7 m from **both** player and camera. Large, fixed, moving and nearby pieces stay. See `tests/anka_debris_budget.gd`.
* The [Mercado sources](#cost-scope-and-sources) apply here. Parking bays, buildings, highway signs, lighting, response delays, camera placement and launch speeds are test inputs. The nominal 3.6 m motorway lanes and 2.6 m parking bays are stand-ins. No real crash reconstruction or matched real-world camera was available.
* Running `tests/run.sh things` exercises the trials, the separate impact and building examples, heat shielding, severe vehicle damage, shard retirement and the rear impact through broken glass. The contact test distinguishes low-resistance glass from a hard stop even when shards occupy multiple contact slots.

### Earlier 4.0 physics intervals

Two passes on the shared four-core Linux cloud instance with Godot 4.7.2, Jolt and rendering disabled. Full and reduced runs alternated. The second pass reversed their order. These are milliseconds between physics callbacks, including scheduling delays. Startup is outside the sample. Other checks shared the machine, including Blender in the first pass. Treat the variation as noise when comparing settings.

| Trial | Full p95, both passes | Reduced p95, both passes | Worst interval on the second pass, full / reduced |
| --- | ---: | ---: | ---: |
| Parking | 2.91–6.00 | 2.71–10.80 | 51.64 / 15.17 |
| Pillar | 1.72–8.30 | 1.80–3.42 | 6.78 / 6.86 |
| Crossing | 9.37–9.64 | 4.55–5.36 | 21.99 / 16.62 |
| Storefront | 6.17–21.39 | 4.04–16.80 | 14.36 / 16.39 |
| Fuel | 13.69–36.06 | 9.82–21.23 | 76.38 / 58.61 |
| Motorway | 5.10–16.34 | 3.95–5.35 | 53.01 / 13.78 |

The 60 Hz budget is 16.67 ms. The second pass stayed within it at the 95th percentile across all trials. Individual delays exceeded it, especially after the fuel blast. The worst interval across both passes was 172.49 ms during the loaded run. These numbers cannot establish the rendered frame rate on a player's GPU.

## Mercado · a playable block

Open `tools/impact/mercado.tscn` and run the current scene in Godot 4.7.2. From the repository root, `godot --rendering-method gl_compatibility --script tools/impact/block.gd` launches it directly. Jolt runs at 60 physics ticks per second. The lab is separate from the starter and existing town saves.

| Input | Result |
| --- | --- |
| W / S, A / D, Space | Accelerate or reverse, steer, brake |
| Shift + D | Restart at 90 km/h and coast straight. W or Space takes control. |
| C | Cycle chase, street and raised corner views |
| R, Esc | Restart from rest, exit |
| F5 / F9 while playing | Save / reload the block in `user://mercado-2.save` |

The revised wall has a different set of piece IDs. The previous `user://mercado-1.save` is left untouched and can still be opened by the earlier build. A hard stop can disable the motor. R always gives a fresh car. Let the scene settle before saving. A return visit restores car poses, crush and missing panel names, fixture pieces, stock, broken panes, structural groups, the sign and the spent drum. Individual glass fragments, small chips, airborne panels, fires, exact ragdoll poses and pending contacts expire. A mid-crash load can settle differently.

### What to try

* Hold W from rest. Try braking as you pass the blue car, then drive the same line without braking. The other car brakes on a nearby disturbance. The two pedestrians can flinch, move, fall and get up. A simple box tests direct car contact.
* The demo starts 54 m from the glass. Both mirrors can detach while the main hulls clear. A lamp stands on a painted refuge. Contact transfers momentum before it shears. Shelves and loose stock can move. Glass is independent of its supports.
* The drum measures contact impulse. Reaching the store alone does not set it off. Its burst can sever pier courses, dislodge floor and facade sections, blow out more windows, throw street furniture and ignite local debris. Loss of overhead support releases the sign. Vent flames, glints and smoke are effects, with one physical blast.

### Reproduce and verify

```sh
godot --headless --fixed-fps 60 --script tools/impact/block.gd -- test
godot --headless --fixed-fps 60 --script tools/impact/block.gd -- test soak
tools/impact/block_capture.sh ../mercado-review
```

The additional test arguments `slow`, `brake`, `driver` and `contact` cover a 27 km/h start 17 m away, stopping early from 90 km/h, a W key press from rest and contact with a pedestrian. The soak test runs 18,420 ticks, saves to a separate test slot, builds a fresh scene and checks the main damage again. The suite in `tests/run.sh things` also exercises isolated panels, rotated fixtures, a translated blast, the shop at an angle and a localized burst.

The capture script uses an OpenGL display with the software and fonts listed below. It writes two simultaneous views, event times and speeds for each run. The separate editor adds the readouts and synthesized sound. The chase recording uses 30 captured frames per second. Street plays every frame at half speed. The half-speed comparison keeps both clocks, uses different launch distances and plays the fast run's audio. The live demo uses its own spatial impact sounds. No damage is triggered by the playback clock.

### Cost, scope and sources

Before the 4.0 wall and panel changes, three alternating 13 s fast runs on the Linux cloud CPU with rendering disabled measured 3.90–5.13 ms median, 6.97–11.12 ms p95 and 23.07–103.55 ms worst interval between physics callbacks. The slow and early-braking controls measured 4.52 and 3.78 ms p95. Startup and save reload are outside those samples. Scheduling and fracture work vary. Fixed-step video does not measure live frame rate. Target hardware, two graphics tiers and a matched real camera are unverified.

The block, shop, brands, paint and palms are fictional stand-ins. The shop uses the Ruins floor spacing and Pane glass, and the street uses the [coast textures](../../assets/walls/coast/CREDITS.md). The [Model Y](../../assets/cars/model_y/CREDITS.md), [people and clips](../../assets/walkers/rocketbox/CREDITS.md) and [roadside fixtures](../../addons/anka_world/roadside/README.md) have their own source notes. Force and fire parameters are game estimates. The original Mercado scenario uses one drum with local burning debris. The heat transfer experiment runs in Crash Lab. Neighbouring buildings, the shop's sides, rear party wall, outer cold cabinets and distant scenery stay fixed. Traffic and pedestrian logic are local to this test. The project has no citywide destruction budget or streaming integration.

## Reproduce the earlier reels

Run from the candidate project root. Tested on Linux using Godot 4.7.2, Jolt, a working OpenGL display, Python 3 with Pillow, NumPy and SciPy, FFmpeg with libx264 and AAC, Liberation Sans and DejaVu Sans Mono. Set `GODOT` to an absolute executable path if necessary. Use a fresh output directory outside the repository.

```sh
git worktree add --detach ../atum-reference 4bda8bc1b4711e41cf3391aa4fb66e79d2fc74ad
tools/impact/capture.sh ../atum-reference ../atum-capture
```

The MP4s are in `../atum-capture/videos`. For an existing reference checkout only the second command is needed. The render needs a display even when using software OpenGL. On the Linux cloud machine individual 120-frame captures took roughly a minute each in software, with some jobs overlapping. This is offline capture time. Target-device frame times, both quality levels and a full town drive remain unverified.

## What the camera sees

- **Collisions** at 0, 8 and 16 seconds show a centred rear hit, offset rear hit and side hit. `trace.gd` runs Driver and Traffic against the two projects with identical initial conditions on level ground at 60 Hz. The target is stationary loose traffic. `film.gd` replays the recorded poses and contacts with the current renderer and wreck grid. The revised view also shows the chassis reaction and impact effects. There is no steering correction during these runs.
- **Destruction** shows a parked car blast, a masonry strike and a sideways curb trip. `stunts.gd` uses a separate Jolt chassis and four suspension rays. The first shot deliberately uses a strong impulse and explicitly releases the front right door with an extra kick. The engine simulates the resulting motion. The curb shot starts with lateral speed. These are staged stress tests, with estimated body, tyre and masonry properties. This earlier shot uses an explicit release. The road test below exercises the later automatic transition.

## Fast checks

Run `godot --headless --fixed-fps 60 --script tests/anka_impact_response.gd` for contact behaviour. To check the physical outcomes without capturing frames run

```sh
for shot in blast wall roll; do
    godot --headless --fixed-fps 30 --script tools/impact/stunts.gd -- "$shot" new /tmp test
done
```

Each shot should print `ANKA STUNT OK`. The group's other checks in `tests/run.sh` cover upright landings, small fragments, a released panel, breakable supports, sound and the visual effects.

## Structures and vehicles

The following two reels exercise the changes since the first comparison. Their cameras, test structures, imposed impulses and initial conditions are authored. Crack paths, body motion, loss of support and the resulting damage come from the engine. All physics steps are at 60 Hz with 30 fps capture. Offline playback hides stalls.

| Reel | Time | What happens |
| --- | --- | --- |
| Buildings and objects | 0:00 | An intentionally severe interior blast hits a two-storey masonry test structure. Six panes and a common graph of wall, floor and roof parts respond. The large structure is one Breakable for this experiment. Generated towns use their own Ruins bays and floor rules. |
| | 0:14 | The first impact cracks the shop window at 25 J. The second at 500 J releases its shards. |
| | 0:22 | A steel impactor hits a loose wooden crate. Jolt contact alone drives fracture. |
| | 0:30 | A car hits five crates. Some fly clear and others break. |
| Vehicle physics | 0:00 | The Jolt car meets a fixed barrier at about 56 km/h. Watch the final deformation after the suspension rebounds. |
| | 0:08 | A road controller hits stationary traffic at 84 km/h. Both cars transfer to rigid bodies. |
| | 0:16 | An off-centre blast loads the door mounts on a street car. The same load triggers automatic release and the car rolls. |

`road.gd` uses a short invented lane and a static road in the yard. `tests/anka_street_flight.gd` also runs on generated town meshes with different street heights and handedness. The scenery and values in the yard are stand-ins. These runs do not establish real-world impact or structural safety ratings.

For the new footage alone, run the two loops for `district` and `road` in `capture.sh` after its setup and then generate the sound tracks. Pass `district` or `road` as the final argument to `edit.py` to encode that reel. The cutter expects complete sets of frame files. The original comparison and destruction shots can be recreated using the earlier revision `df46384` as the candidate.

To run the larger fracture with worker jobs as in gameplay, use

```sh
godot --headless --fixed-fps 30 --script tools/impact/district.gd -- house new /tmp test workers
```

Omit `workers` for synchronous timing like the capture. Two alternating runs of each mode on the shared Linux machine peaked at 287–298 ms for synchronous cuts and 88–119 ms with workers. A separate worker run under concurrent test load peaked at 281 ms. A fixed-fps simulation can run ahead of the workers. Worker scheduling changes the tick of fracture and the exact debris motion. Even with workers, admitting a large wall and its debris can exceed the 16.7 ms budget of a 60 Hz game. These are headless step times, including scheduling, and exclude GPU rendering.

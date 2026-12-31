# Wanderlust Realism Lab

[California route comparisons](benchmarks/README.md) pairs full-game cameras against the earlier build and independently credited photographs. Read [the regional terrain workflow](ranges.md) for route-wide coverage and limits. Use `npm run lab:benchmarks` to check the shared recipes. Use `npm run lab:gallery` to assemble the portable review.

[The Pacific Dream](pacificDream.md) covers the PCH approach and pier service.

[The Point Mugu drive](../records/runs/california-through/README.md#the-point-mugu-drive) compares the same hood camera before and after fitting the coastal relief. It includes transfer sizes and moving frame intervals for the connected browser game.

 See [Boardwalk](boardwalk.md) for the current driver, commerce and crossing study.

The current study covers PCH route metres 15,330–15,430, the white Model Y Performance and one player rig. The stretch combines existing map and coastal data with art-directed placements. The gateway, cruisers and call boxes are fictional set dressing. Riding the bikes and placing calls are outside this build.

## Repeat the study

Follow the root README to restore the development character and install dependencies. Use Node 22.12+, Python with Pillow, FFmpeg with libx264, and Chromium. Set CHROMIUM_PATH if Chromium lives outside /usr/bin/chromium. The browser runs locally. The desktop Blender and scan tools are optional when using the shipped derivatives.

```sh
npm run lab:check
npm run build
npm run lab
```

The lab first checks the site manifest, rig samples and compressed geometry. It writes 1152 × 648 game captures and render counters to dist/trial using a fixed seed and scenario order. The second pass draws the actual character in a studio at 30 frames per second. The review compiler compares these results with lab/baseline and writes dist/lab.html. Run the build before the lab, since Vite clears dist. Use `npm run lab -- --report-only` to regenerate the report from a trial. Archive successful trials outside dist and set `--baseline path` for subsequent reviews. Use the same scenario order and browser for both passes. Poses and the seat angle can change with the implementation. Loading, shaders and time of day can also affect comparisons.

1. Inspect Dash, Wheel and Sunset with the split control. In a matched photo, check the wheel hub, top of the rim, both visible display corners and the light-strip turn at the door. The local image picker does not upload pictures. Use only permitted references. The photo crop fills the frame.
2. In Measure, click a feature on the reference and its counterpart in the game. Repeat, then export the pairs before switching views. The root mean square pixel offset only describes the selected landmarks. Camera calibration must match before changing geometry based on these numbers.
3. Adjust one profile or parameter, rerun the build and lab, and save comparable results. Check rain, rearward views, steering and the door transition in the game. Reject geometry that obstructs a sightline or prevents interacting with an existing control.
4. Scrub the gait clip. Look at heel strike, knee flexion and the trailing arm. Sample 9–43% of the cycle after each walking heel strike and 5–16% after running contact. The lab adds root displacement to the skeleton's ankle coordinates, then measures the range along each axis. A report fails if the new rounded drift exceeds 3 mm on any axis in either controlled replay. This measures steady, flat motion with no lock correction. A separate test checks a loaded ankle through a gentle turn. Neither test measures toe slip or scores the naturalness of a performance.
5. Run the gameplay tests and drive the segment on the target laptop. The render counters include shadows, reflections and other passes. The optional shader check uses one small gradient and highlight with different synchronization APIs. It cannot select a renderer or establish the game’s FPS. The test host had WebGL 2 and no working WebGPU adapter.

### Second pass · Sand and sunlight

The second release included 14 still comparisons and the original pre-lab walk. The current release adds three comparisons and uses the second release as the movement baseline. The old cabin, beach and character screenshots are game captures. The independent 3D hand bake still uses `python3 art/grip.py /path/to/generic-hand/left.glb`. Lighting estimates glass transmission with rays against simplified window and pillar dimensions. Skin details are procedural.

The optional `drifts` array in each site describes sand ridges by offset along the route, distance toward the ocean, longitudinal half-length, transverse half-width and height. All values are metres. Each bank locally refines terrain to a 0.25 m grid with the same diagonal as the base mesh. The renderer, body, ankle targets, footprints, tire tracks and camera query the same vertices. Before reusing a profile, check coast orientation, ocean clearance and access to beaches on the new route.

The shoreline tests measure both 4 m and 10 m base cells and tile borders. The gameplay test walks a dune in both directions, comparing the character root minus its 19 mm rig offset against vertical ray intersections. In the Malibu test, 182 probes were within 1 mm. Minimum camera clearance exceeded 0.30 m. This is a body placement check. Toe and tread contact can still vary during steps. The tests also exercise seated interaction, driving across the bank and the route to the swash. See `california.test.mjs` and `shoreline.test.mjs`.

### Historical results from the first comparison

| Observation | Previous | Current |
| --- | ---: | ---: |
| Default pace on level ground | 2.50 m/s | 1.48 m/s |
| Footfalls per minute | 184 | 121 |
| Worst mid-stance lateral range | 100 mm | < 1 mm |
| Sunset cabin draw calls | 609 | 653 |
| Sunset cabin triangles across passes | 2,567,090 | 2,675,396 |
| Beach entrance draw calls | 215 | 229 |

The new dashboard is more expensive. Measure real hardware before multiplying this level of detail. The player cabin is active in the interior view. Exterior and traffic views have lighter models. The source contains one editable Blender assembly for the fascia and rim. Existing seats, glass, console, switches and driver still use Three.js geometry.

## Asset preparation

```sh
python3 lab/materials.py --find leather suede
python3 lab/materials.py
blender -b -t 2 --factory-startup -P lab/build.py -- lab/vehicles/juniper.json
python3 art/motion.py /path/to/cmu-subject-02
npm run lab:check
```

The search checks Poly Haven tags and names. Inspect previews, authors and usage terms before accepting inputs. The material build verifies the reviewed set with MD5 from the provider and pinned SHA-256 hashes. Use --pin only when deliberately revising sources. Keep licensed references outside distributed files. The motion bake requires NumPy, SciPy and the CMU 02_01.amc and 02_03.amc files. It derives ankle tracks in the subject 02 skeleton basis and aligns each loop to right foot contact just after maximum reach. A walk covers 133 source frames and a run covers 90.

Blender 4.3 generates lab/vehicles/juniper.blend and src/assets/juniper.bin. Model coordinates are metres, X right, Y up and negative Z forward. Blender uses (x, -z, y). The compressed packet stores positions at 18,000 units per metre, normals at 31,000, UVs at 15,000 and 16-bit triangle indices. The dashboard has metric texture coordinates. Materials and the live screen are applied at runtime. Factory CAD, measured interior dimensions and exact trim certification are unavailable. The vehicle profile and official owner manual links in DATA.md record the visual reference basis.

## Transfer to another stretch

A site combines a start station along an existing route, a length, seed, optional six-metre gate, scenery and test shots. Positive lateral offsets are to the right. Prop yaw is in radians relative to the road. Each placement supplies both the render transform and collision dimensions. Distances and camera stations are in metres. A gate center must land three metres after a six-metre rail joint. The following example creates an editable trial in a working copy.

```sh
npm run lab:register -- copy lab/sites/malibu.json trial 15690 "Trial beach"
npm run lab:check
LAB_PROFILE=lab/sites/trial.json node art/light-view.mjs /tmp/trial-before
node lab/stride.mjs /tmp/trial-before/motion
node lab/stride.mjs /tmp/trial-before/motion/run run
```

Review the placement, edit the titles and offsets, then run `npm run lab:register` and `npm run lab -- --profile lab/sites/trial.json --baseline /tmp/trial-before`. Remove trial.json and re-register to revert the experiment. A new file enables the same construction tools, including collisions and test cameras. It does not survey the site, infer correct roadside services or extend the walkable shoreline mask. Validate terrain, local architecture, plants, signs, traffic rules, scale and clearances on each new route. The lab currently supports this specific car profile, two CMU loops and five roadside prop types. New classes need builders, validation and tests.

The default game stays in Three.js on WebGL 2. Source geometry, scan records, route-relative placements, motion tracks and captures can travel independently of that choice. Future higher-end renderers need materials, animation bindings, integration and performance tests of their own. See ARCHITECTURE.md for the decision record.

Run `node lab/beach.test.mjs` from the project root to check the direct beach start, dune crossing and vehicle transfers. Set `CHROMIUM_PATH` if Chromium is installed outside /usr/bin.


## Motion regression cases

Use the two side windows to reproduce the cabin transition. Both shots put the vehicle on a southbound heading, run the cockpit once, then reparent the driver to the rendered car. The automated gameplay test covers both travel directions and three exterior transitions. The running and walking clips use the previous Dunes release as the baseline. The three new stills cover the driver regression and beach running. The other stills retain their earlier terrain and cockpit references.

The compaction test presses a shared tile edge with a shoe and tire and checks the maximum displacement at each resolution. The suspension test drives a single wheel over a 107 mm step at three fixed simulation rates and checks settling and return to pavement. The check makes no claim about graphics frame rates.

### Roadside stops and transfer study

Run `node actions.test.mjs` for ankle trajectories, checked approaches from the opposite side, depletion, sound triggers and smoke timing. The browser test in `california.test.mjs` also checks actual world displacement at cruise engagement and release, action persistence, transfer under held input, a passenger-side approach and indoor seats. These tests exercise simulation state. Inspect the hands and silhouette in motion as well.

The lab uses fixed viewpoints for rooms and close-ups. Use the same version of the capture script with both revisions. An older game without the shared cigarette state needs the `endSmoke(trip)` reset in the capture script removed. Place the earlier shots in a separate folder and capture the four door stages only for the new one.

```sh
node art/light-view.mjs /tmp/current counter cooler tables lobby boutique waterfront brew bottle waterwalk lighter smokefoot unlatched stepping passenger outside
python3 lab/inside.py /tmp/earlier /tmp/current dist/inside.html
```

The boarding sequence uses four selected frames from separate deterministic runs. One angle is at a service station. The action views compare equal elapsed time, so the hand may be at a different stage of the gesture. The web page embeds the frames and can be downloaded separately.

## Interactive motion review

Open `/?lab=human` or choose **Open Motion Lab** from the pause screen. The lab uses the same walker, saved look, door curves, IK solver and drink gestures as gameplay. It runs independently of the trip. Orbit with a drag, zoom with the wheel and use Space and the left and right arrows to pause or advance by 1/60 second. The 60 Hz timeline is a sampling interval. Actual rendering speed depends on hardware.

For walk and run the gold lines trace the two original CMU-derived ankle channels in the character frame. The green lines trace actual solved ankle bones over 96 intervals. Forward drift adds back distance traveled per cycle and measures the range of the resulting forward coordinate from 9% through 42% of each walk step cycle or 9% through 16% of each run cycle. The readout isolates level midstance. It excludes heel strike, toe-off, acceleration, turns, slopes and lateral movement. Toggle the skeleton and compare two stool heights to inspect knee flexion. Hands and car contact still require visual inspection. The get-in and step-out studies use a fixed ending angle, with the path to the car handled separately in gameplay.

With Vite running, use `node lab/human.mjs http://localhost:5173/ dist/studies` to test six scenes, the seat slider and single-frame advance in Chromium. Use `node art/stop-audio.mjs dist/steps.wav` for the scripted 15-second sound study. It drives the game mixer with a sequence of surface changes, passing traffic, a café entrance, espresso and a drink. This is an offline mix rendered from code, with no post-processing. Use `node art/light-view.mjs dist/photos trail sprint tables brew counter sunset helm` for the in-game camera positions.

## Highway assist regression

Run `node lab/cruise.mjs` with Chromium installed. It starts a temporary Vite server and runs the live road, traffic pool, planner and steering in Chromium at fixed simulation steps. The test omits drawing and collision response so that contact cannot be concealed by a physical push. It checks road position and overlap at every step, including during passes. The first 40 m are excluded from the lane measurements so an arrival from the charging bay can begin off the road. The static obstacle and car checks still cover that segment.

The reference route starts at kilometre 15.339 and runs through the sharp alternating bends near kilometre 18.8. Test 85 and 155 mph set speeds with traffic off and normal. Repeat in rain facing the other direction, start from a service bay, and exercise distant bends and city approaches. `drift` is the largest absolute difference in metres between the scheduled lane and the measured car position. The maximum outer edge includes a conservative allowance for body rotation. `hits` counts simulation steps with overlap. `barriers` counts invalid positions using the driving collision test. The speed setting is an upper bound.

The automated checks do not establish safety for any real vehicle. The controller, road data, traffic and physical model are for simulation only.

### Afternoon route and CarOS

Run `npm run lab:afternoon` to sweep tyre contacts and run a deterministic 300-second simulation. The test sends driving and walking inputs and advances the Three.js world at 20 Hz without rasterizing the frames. It checks the bay arrival, purchase, sips, beach crossing, return to the same vehicle and resumed cruise. Set `CLIP=/tmp/sample.webm` to also exercise the browser recorder with a few rendered frames after the drive. Use Shift + R in a live game to evaluate real-time frame pacing. The optional site field `shoreWalk` gives the two local stations, signed lateral offset and turn radius in metres. Check the path against local tides and props before adding it to another site.

Run `npm run lab:video` for UI checks with simulated provider responses. It covers discovery, saving, queuing, resizing, minimizing, docking, authorization state, paginated playlists, subscriptions, likes and disconnect. A live deployment still needs Google configuration and network access.

## Recovery and jumps

Run `npm run lab:kinetics` in Chromium for a seeded, fixed-step simulation with presentation disabled. It checks oncoming contact, a blocked travel lane, shoulder and cross-road starts, the fallback behind the barrier, and standing and uphill jumps. Use `/?recovery` then G or `/?walk=malibu` then Space for manual checks. Use `npm run lab:video` to verify that U preserves a floating video and that widescreen, cinema and all eight resize handles work.

For repeatable WebGL shots use `LAB_PROFILE=lab/sites/malibu.json node art/light-view.mjs dist/kinetic leap landing helm reverse seatleft`. Press 9 in the game or open `/?perf` to sample FPS and the 95th percentile of the last 180 frame intervals. The 33.3 ms threshold is a target. Measure on the intended hardware with the game running normally. Software WebGL captures and fixed-step tests cannot establish laptop performance.

## Sunset deck

Run `npm run lab:pier` to check the on-foot start, walk to the counter, cold brew payment, west seating, drinking, saving and reloading, camera mode and boarding from a fixture beside the parked car. It drives the simulation at a fixed step without rasterizing. The full highway test separately checks the center path to the railing.

Render `node art/light-view.mjs dist/pier pierWalk espresso pacific twin pierNight dreamStart dusk barista sunsetSeat dolphin`. For the five paired views run the same capture script on both builds, then `python3 art/pier-review.py before after review.html` with Pillow installed. The script checks camera metadata and WebGL error codes before creating a standalone slider. The sky follows game time. The dolphin shot uses a fixed clock and a viewpoint at the west rail. These shots do not measure interactive performance.

## Terrace

[Inside Solstice Café](terrace.md) records the ten-view slider, district frame costs, build sizes and reproduction commands. The close-up cameras are lab-only. Use **6** on foot and the scroll wheel for a similar look in regular play.

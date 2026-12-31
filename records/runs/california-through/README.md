# California through drive · 31 December 2026

## The Point Mugu drive

Use `?drive=mugu` for the rock cut, `?drive=coast` to start at the California Incline and the ordinary address for Dewey Street. Each start resumes independently. The version in this section is `v-d748b44cc8b6`. All native and browser measurements here used the M2 MacBook Air. The local server and game preparation ran separately.

| Earlier profile | Fitted ground and through lanes |
| --- | --- |
| ![Earlier rock and highway](point-mugu-before.jpg) | ![Approach to the road cut](point-mugu-sunset.jpg) |

Both hood cameras face along the highway at station 54,311.994 m on the southern survey. The earlier terrain smoothed over the crest and carried four lanes through the headland. The fitted terrain carries the road between the higher faces with two through lanes. Both runs started the comparison at 18.44 solar hours. The earlier parked clock ran faster, so the photographs are about 84 in-game seconds apart. [The new direct start with controls](point-mugu-guide.jpg) shows the local area above the map and the next stop above the road.

For the [moving comparison](point-mugu.json) use a new browser profile at 1280 × 720 and 1×. Start at Malibu, select the `south_015` stretch at local x 50.249, z 489.297 and set the hour. Wait 5.2 s at rest, press G, then brake after station 54,845 m. Measure animation frame intervals and draw calls between stations 54,360 and 54,790 m. The order was earlier, fitted, fitted, earlier. Other jobs were running on this machine. The two direct starts at the bottom also exercised the guide, camera change and F after stopping.

| Version | Moving samples | Median interval | 95th percentile | Median draws | Peak draws |
| --- | ---: | ---: | ---: | ---: | ---: |
| Earlier, first | 1,327 | 16.7 ms | 16.8 ms | 101 | 128 |
| Fitted, first | 1,150 | 16.7 ms | 33.4 ms | 103 | 131 |
| Fitted, second | 1,272 | 16.7 ms | 33.3 ms | 102 | 128 |
| Earlier, second | 1,332 | 16.7 ms | 16.8 ms | 102 | 128 |
| Local package | 1,086 | 16.7 ms | 33.4 ms | 111 | 247 |
| Private web playtest | 1,175 | 16.7 ms | 33.4 ms | 111 | 247 |

The more detailed version missed more refreshes in this sample. Each of the four comparison runs had one gap above 100 ms. Direct starts also include first-use work that had already finished in the Malibu runs. Check those separately before attributing changes to one part of the scene.

### One day from bed to window

The [final run](final-journey.txt) used G once to reach the café and once after breakfast. The car had to stop within five metres of the bay. The guest got out, went through the gate, paid, ate and drank, then returned to the car. The same session ended with the key, stairs, window and free roam at the Golden Gate Hotel. It covered **738.908 in-game km by car and 105.94 m on foot**, with 206 section visits, 11 service stops, 11% charge left and no rescue or ride-ahead. It entered Bixby's survey at about 5:09 pm and reached the desk at about 10:38 pm. A different pace, longer rests or a different start will change these times.

The [earlier test](door-to-door.txt) toggled G off when the car was already crawling near the café and recorded a slightly different walking distance. Both tests advance the controllers in an accelerated harness. Neither measures ten hours of browser performance. The [control reproduction](cafe-and-mixer.txt) includes the stop without a second input and the timing of audio cleanup. Existing tightly packed meshes still elicit byte-stride warnings under the verbose glTF importer. The new full-day run finished without script errors or an ObjectDB leak warning.

### Playing through a failed download

The [outage experiment](blocked-road.json) denies every request for the first detailed stretch. Before the change the test crossed its 20 s limit. One instrumented run requested 37 surface files totalling 60,611,846 bytes before learning the stretch was unavailable. The revised loader requested zero. It kept the guest room, reported the problem within 10.433 s at 1× and 10.700 s at 2×, then entered Big Sur after the block was removed. The same tests saved and reopened a trip on the highway. The threshold is unchanged. The [road and bridge test](crossings-and-materials.txt) checked 314 conditions, including geographic labels, backward service search and continuity of shader coordinates across survey changes.

The [browser checks](browser-journey.json) passed 54 story, 9 coastal and 35 highway assertions at each of 1× and 2×. The first 2× coastal attempt exceeded its 150 s allowance for reaching the highway. On a repeat with the same deadline and additional observations, the car left the Incline, crossed at 776 m and was already on the highway by the 84 s sample. The six successful runs reported no browser errors. Their short closing samples are separate from the moving comparison above.

An [earlier browser save](malibu-save.json) was reopened in the same test origin. Its station, local x and z, camera, cash and odometer matched at station 11,999.377 m, where the deck changed by 23.598 m. Pressing G and then braking recorded another 135.46 m. The ordinary address still opened at the first story card with no distance credited.

### Transfer and recovery

The [size and archive record](installed-size.json) compares the approach packets against `ee3f2a11`. The web bootstrap uses 58,854,402 compressed bytes. It also needs the first scene's streamed files. A complete download of the compressed game uses 1,126,107,640 bytes. The separate offline archive includes the server, launcher, instructions and source notices. Its 11,169 entries matched the extracted copy by CRC and size. Reassembling the six startup pieces reproduced the 90,450,952-byte game pack, whose 1,058 resources were checked individually. All 11,113 streamed files were decoded and matched by SHA-256. Their compressed bytes also matched the test server.

The [reviewed revision](reviewed-native.txt) passed all 41 native cases. Three long routes exceeded the 150 s limit when the machine ran several game tests at once. Those same rows passed in isolation with the original arguments and budgets. The independent assessment covered the geography, clock, parking and through drive at `3a925eb3`. Later changes to loading, map names, direction hints, the interaction probe and test teardown have their own evidence here.

The [release revision](release-native.txt) also passed all 41 cases. Its saves test and two of the long road rows initially ran out of time on the shared MacBook. They passed separately in 66, 94 and 97 seconds respectively with the same 150 s limit. The legacy renderer's production build, game data checks and all 34 Realism Lab benchmark scripts passed separately. A local run of the legacy California browser test stopped before launch because that checkout lacked a Playwright browser. The hosted matrix covers that browser separately.

## A single guest from one room to the next · 31 December 2026

The [whole day](door-to-door.txt) on a MacBook Air with Godot 4.7.2 goes from Dewey Street through breakfast to the window above Bush Street. No ride-ahead, starting stamps or rescue. The visitor walked 106.28 m and drove 738.908 in-game kilometres. The last view earned the hotel stamp. The test closed the end card and checked that free roam began. The four-metre delay in the log includes parking. Catch-up frames record the pressure of advancing ten driving ticks per rendered frame. They cannot be used to estimate the time taken to stream the same scene at real speed.

The [ground and lane checks](fitted-surface.txt) include 223,095 local terrain readings at 20 sites. The verifier found the corresponding mesh vertices for all 196,765 readings more than 24 m from the lane samples. The terrain under a bridge has its own elevation. Five crossings use the approaches on either side of the channel. The car-placement run passed 1,427,630 samples including both directions and the smaller installation. The Pismo charging reproduction began 289.2 km along the southern profile at 16 percent battery and covered 3.2 km. Before the sequencing fix it ended at 15.4 percent. Afterward it ended at 99.7 percent. The change preserves slow-roll unplugging and the manual E action.

## Cross Creek correction and packaged drive · 31 December 2026

The unbroken simulated drive below exercised the actual service and map transitions. A separate per-metre sweep then caught a local station error at 17,403.78 m. The raw registration table made a kink after the original smoothing pass. The corrected line now applies the offset first and samples bends in the registered frame. The 421,772.784 m southern survey is 2.31 m shorter than the preceding one. Its origin frames stay in place. Three image masks changed.

- [Registered sections](registered-sections.txt) passed 1,427,630 one-metre car placements, both directions, including the smaller-install route and the city. This uses the same 0.23 m horizontal projection and 0.01 m deck tolerance as before.
- [Survey inputs](surveys-final.txt) passed 618 packet checks. Each road has the same coordinate frame as its photo. Registration residual up to 0.1042 m describes the approximation to the game survey. Real-world error depends on the source, the lane estimates and smoothing.
- [Junction starts and return trip](return-trip.txt) passed 182 checks. [Malibu parking](pier-parking.txt) passed 131 with the reshaped road. A reversible route from a free bay to the pier must admit the same 18.4 cm radius and 20 cm step as the player. Manual photos taken on the pier or in its lot carry the Malibu label without advancing the journey.
- [Browser recording runs](browser-checks.json) include 30 road checks and eight coastal checks at each of 1× and 2×. The first direct start at Gorda previously crawled 5.8 m from a standstill at the last sample before a fork. After leaving room to join the lane, the tests travelled 22.5 m and 25.0 m respectively. These are short independent trials. The story tests passed at both densities. Six recording passes supply 974 programs in 139,708 compressed bytes. The recording can encounter new shaders while it learns each view. Report cold-start pauses separately from a warmed-up frame rate.

The packaged game uses a 59 MB initial transfer before streaming. The private offline archive contains the whole route. Its 11,165 files passed ZIP CRC verification. All 11,113 decompressed streamed resources match the MacBook export byte for byte. It uses the existing Atum loopback HTTP server, Node.js 22 or later, its own browser storage and no paid runtime service. Private build artefacts and personal saves stay out of Git.

## From the Incline through San Francisco · 31 December 2026

The phase after restoring the through route added a drive start in Santa Monica, a surveyed car park, the southern grove and 206 aerial ground layers. [Full accelerated run](run-scenic.txt) from the top of the California Incline to the hotel, `tests/coast_run.gd -- coast 0`. One G action, 206 section visits, 730.213 km, 37,088 simulated seconds in the driving loop and no rescues. It recharged at the invented San Simeon turnout and rested near Santa Cruz. The hotel was reached with 28.9% battery. The odometer is the driven distance in this game, not a road atlas measurement. Gaps under accelerated streaming are explicitly reported. This is a simulation test, not video at real speed.

| Evidence | Result on the M2 Air |
|---|---|
| [Registration](surveys.txt) | 618 packets, all four routes, photo total 102,590,828 bytes, median 498,683, maximum 933,984. It is streamed after the road. |
| [Parking](lot-test.txt) | 125 checks, 27 occupied bays and traversals of both kerb cuts. |
| [Withheld neighbour](gap.txt) | The car waited with its wheels on the old ground, resumed when still engaged and stayed put after G cancelled. |
| [Lamp and post fixtures](roads-light.txt) | 173 lamps and 255 reflectors on nine sections, no fixture in the driving lanes. |
| [Private link in Chrome](preview3.txt) | Fresh context, then five starts in order, zero browser errors. Malibu 29.3 s, sunset 34.5 s, home 20.1 s, Presidio 26.2 s and Incline 33.1 s. Repeated starts can reuse cached files. |
| [Pier, car park and lamps](landing4.txt) | Day, sunset, night and driving views at 1280 × 720, zero browser errors. An abrupt change to night can pause rendering while shaders compile. |

Fixed captures from the browser include [the Incline](coast-still.jpg), [the lot and the pier](malibu-still.jpg), [the shoreline](malibu-offshore.jpg), [the Big Sur sunset](sunset-still.jpg) and [the Presidio](city-looking.jpg). Compare the [earlier Malibu approach](malibu-before.jpg). The native tests and browser views are independent evidence.

## Uninterrupted simulation and Malibu · 31 December 2026

[First whole highway run](first-whole-drive.txt), Godot 4.7.2 headless on the M2 Air. From `places/bixby`, on a built copy of the game with the full 17 sections, use `godot --headless --fixed-fps 60 --path game --script "$PWD/tests/coast_run.gd" -- south 0`. This starts at the Santa Monica map boundary and takes 0.1 second simulation steps, with ten car steps per camera update. It waits at the previous ground when necessary. No N, stop jumps or rescue. It drove for 36,923.4 simulated seconds through all 205 section visits and reached Bush Street with 11% charge. This proves the driving route and its service stops. The suite checks breakfast and hotel entry separately. Catch-up frames measure loader contention under acceleration, not pauses at real speed.

The subsequent survey correction moved the pier's station to 16,305.765 m. [The gate at sunset](malibu-gate.jpg) and [the approach before higher-resolution terrain](malibu-before.jpg) are Chrome captures at 1280 × 720 in the revised survey. The Godot fixture made 1,016 checks. [Fixed views and moving frames](malibu-browser.txt) include the scene, active section, resident sections, transition, car state, speed, view, real odometer, draw calls, loader queue, notice, station, hour and sample count followed by median, 95th percentile, maximum frame interval in ms and count over 100 ms. The first sample includes startup and the night jump includes shader compilation. The second moving sample had a median of 16.7 ms. No frame-rate target is inferred.

## First integrated browser build

The M2 MacBook Air ran the measurements below. Its Chrome and Godot work ran while other jobs were active, so these are observations about playability and coverage. They do not certify a sustained frame rate. The first private build of the connected game is `v-bd6deab175f8`. The initial download was about 58 MB. It asks for road packets, sounds and models during play. The earlier preview passed 53 of 53 assertions before this change.

| Test | Result |
| --- | --- |
| [Detailed route grades](grade.txt) | 82,542 m in 17 sections. All grades passed the road checker. |
| [Restored Gorda and neighbours](gorda.txt) | 170 checks and 6,386 car poses passed. |
| [Changes of map](handoffs.txt) | 164 checks. Actual driving near the ends of each map, forward and back, placement, active scene, continued steering and save. The 16-section layout also passed 196 checks. |
| [Section diagnostic](samples.txt) | Travel over every profile and back with the driver, independent starts, queue on the way back. 1,427,692 one-metre samples including the smaller installation and city. No blocked poses. Maximum lateral-lane station projection error was 0.337 m. This exceeded the city's 0.23 m tolerance on the first trial. |
| Atmospheric model and clear view | 142 and 39 checks passed. |
| Private web link | Fresh Chrome profile. Direct start toward Carmel, ordinary guest room and sunset at Bixby all loaded. The car travelled 193 m on the approach. No WebGL errors in this run. |

On the travelling camera, the Fort Point approach exposed a feedback loop with the centre rear-view camera. Atum World [#136](https://github.com/anka-ventures-labs/atum-world/pull/136) isolates the glass. Binding inspection identified the sampler and its 320 × 82 active render target. A repeat of the driver's-seat test recorded zero errors after 58 with instrumentation on the old path.

The cold starts of the private browser build, in order, took 73 s into the north profile, 18 s back in the bedroom and 38 s at Bixby. These timings include transfer over the private network. On the initial visit to the profile there was a 15 s gap between frames before the curtain lifted. At 1280 × 720 the last 10 s of the drive toward Carmel had a median interval of 16.7 ms and a 95th percentile of 33.4 ms. The sunset sample on the detailed road was slower. Judge first arrival and sustained travel separately.

## Views

- [North in late afternoon](carmel-looking.jpg) and [golden hour from the bonnet](north-golden.jpg).
- [Light over the southern approach](south-dusk.jpg).
- [Bixby approach in the evening](sunset-looking.jpg).
- [The driver's view of Lincoln Boulevard](city-camera.jpg).

These are actual game frames. The northern and southern approaches use lower-resolution elevation and colour data than the LiDAR stretches. Distant features, traffic, measured landmarks, road-edge detail, time spent loading, and agreement with the corresponding real views still need review. This run did not drive every kilometre in a single normal-speed browser session.

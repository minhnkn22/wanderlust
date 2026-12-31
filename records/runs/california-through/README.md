# California through drive · 31 December 2026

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

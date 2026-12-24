# Pier contact and lighting controls

The walking controller shares a 0.63 m centre clearance with registered residents. A walker changes course around a stationary player. Movement away from existing overlap remains possible. Player release damping is separate from airborne inertia, with a short transition to the standing clip. A camera-only height filter follows the smoothed foot instead of subtracting its step offset, and ignores a low guardrail above its top. No camera smoothing is applied to a flight or a car.

While moving into a parked player car or a roadside guardrail (Malibu has had none since its [road is as wide as it is](godot-highway.md)), Space checks for a supported landing along the direction of travel. The controller borrows the assisted obstacle concept from src/leap.js. It follows a gravity arc with a timed horizontal crossing and uses the vehicle profile height, not triangle-level contact. Walk on the central roof, then face an open side and move plus Space to get down. A save during traversal stores the last safe support. Roof saves infer support on load using the local car position. Normal jumps, driving and the home stay separate.

Limits include the assisted arc rather than a hand-planted vault, approximation of the roof, and no mounting moving traffic, arbitrary props, or jumping through outer pier railings into deep water. The path checks traffic at launch, not predictive motion. The previous performance and art issues remain open.

O opens the lighting panel. Drag time to hold it and use the switch to resume. Comma and period step by one minute or 15 with Shift. L keeps its seven presets and V toggles rain. Time and weather use existing trip fields. The hold switch is session-only.

## Verification · 05a82d5

[Integrated results](../records/runs/engines/player-contact) include 37 native runner checks, 15 signed-app captures, staged motion frames and separate windowed keyboard runs at 55 and 40 fps. The fixed-step film uses controlled positions, an exterior camera and no traffic. It is not a timing test. The real-time walk trial saw one 133 ms gap. Steady walking and running had zero clip changes.

The first stop test ended next to the pavement boundary. After the full suite, the test was corrected to sprint along the open road at station 16400, and rerun on the same runtime. In kerb.log the first three lines of measurements are c6889d3 and the last three are this preview. In the first 100 ms of release, travel fell from 16.7–18.6 cm to 4.3–6.1 cm. At 30, 60 and 144 fps the maximum absolute vertical camera speed over the kerb at 16872 dropped from 3.57, 7.14 and 17.14 m/s to 0.72 m/s each. These measurements describe one crossing and do not rule out camera cuts near walls or the studio.

The avatar can stay on the parked roof after loading and must jump off before boarding. The pier interaction maintained 0.63 m horizontal spacing. No private screenshot is included.

## Pier circulation regression

Independent review found the short conversation check missed permanent gridlock. The original 30-minute replay on 05a82d5 left four walkers with zero turns and another reversing 338 times on one spot. See before-crowd.log. Walkers now reverse on arrival instead of repeatedly reversing as they walk sideways, reserve lateral room ahead and check the entire nearby group before taking a detour. A blocked walker keeps heading and idles.

Run tests/circulation.gd against an isolated generated project. The 30 Hz run leaves the player away from the pier. The --sixty case puts the player in the path. Both simulate 1,800 seconds of the regular pier controller with a distant camera, excluding skinning. Each of the eight walkers turned 11–13 times, the minimum pair gap was 0.82 m and no 10 cm progress interval exceeded the normal pause by more than 0.40 seconds. These are controlled cases and do not cover arbitrary crowd layouts. Also reject out-of-bounds roof launches, show clock hold in the HUD and explain how to dismount before boarding.

The revised 171b3ca build passed all 39 native runner cases, including both extended circulation runs, and rendered all 15 standard views. The package signature and game-data checksum verified after transfer. The earlier keyboard interval logs (foot.log and drive.log) remain measurements of 05a82d5. The 13-second film and package checksum are from the corrected build.

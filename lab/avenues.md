# The drive to breakfast

[Approach Pier Avenue](/?avenue=pier) and press **G**. The display reads “Waiting at Pier Ave” while the driver is stopped. A pedestrian crosses in front of the car during the all-red phase. The driver sets off again when 23rd Street gets the green.

![Autopilot waiting at Pier Avenue](avenues/waiting.png)

## What changed

The morning route previously used the waterfront's single stream of traffic, even several kilometres inland. The inland simulation now looks up nearby lanes on the directed street graph. A car can follow a bend, signal a turn, queue, brake when a pedestrian steps out and continue beyond a route endpoint. Both traffic and assisted driving read the same signal state. Red-light holds suspend the stuck timer. The old coastal boulevard and highway keep their own traffic systems.

The four frames are 23rd at Pier, 23rd at Hill, Berkeley at Nebraska and 18th at Colorado. They use the projected street network. Timing, placement of signal equipment and traffic patterns are inferred or designed for play. Trips other than the player's are simulated locally and recycled. No citywide timetable, surveyed signals or live traffic is implied. At unsignalled turns the 18 m conflict prediction and existing low-speed maneuver planner are approximations. Narrow lanes can still cause awkward pauses.

## Reproduce

Use the source setup in the README, then run these from the project root.

```sh
node lab/bakeLanes.mjs --check
node lab/avenues.mjs
APPROACH=1 node lab/north.mjs
MORNING=1 node lab/north.mjs
mkdir -p /tmp/avenues
AVENUES=1 REVIEW=/tmp/avenues node lab/north.mjs
node lab/companionReview.mjs --avenues
```

The comparison generator uses the retained PNG pairs in this folder. Copy new captures to the corresponding after files only when updating the reference set. The earlier frames used the same cameras, lighting and simulation step counts. The approach test is separate from the fixed viewpoints. It checks a red hold and release without a reroute. The full deterministic morning test goes from the guest room to breakfast to the highway with $33.32 left from $50. It recorded one local maneuver near Berkeley Street and zero forced position resets. Individual drives vary with departure time.

## Render cost

Chromium with software WebGL 2 at 1200 × 760, quality 1. All three captures reported zero WebGL errors. These counts include the scene and shadow passes. They do not establish a frame rate on laptop hardware.

| View | Draw calls before → after | Triangles before → after |
|---|---:|---:|
| Pier Avenue | 316 → 373 | 1,469,476 → 1,680,393 |
| Hill Street | 292 → 340 | 1,383,520 → 1,553,706 |
| Berkeley Street | 290 → 337 | 1,178,433 → 1,337,288 |

The lane pack is 17,199 bytes. The production JS bundle grew from 29,047.00 to 29,055.83 kB compressed. The standalone file grew by 30,679 bytes to 45,997,492 bytes. No new model downloads. Distant traffic uses the same reduced index buffers as parked cars. Signal groups cull at 215 m or 140 m in economy mode, with pedestrian rendering limited to 65 m or 32 m respectively.

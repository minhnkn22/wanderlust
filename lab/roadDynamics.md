# Road dynamics and city relief

## Reproduction

At 30 frames per simulated second, alternate pitch and roll torques on the constrained player rig. Keep the world and rig alive and sample a changing road under all four wheels. With only angular velocity locked, residual yaw accumulated from the composition of pitch and bank. By the ninth simulated minute the tire rays missed the support platforms. The visual bounds then masked a falling rigid body, producing up to 90 mm of displacement and 0.095 rad of bank.

The constrained rig now removes twist about world up after each 120 Hz step. The path controller retains steering and the free reference rig retains yaw. There is no periodic reset. In the same one-hour test, the lowest wheel load was 1,892 N, maximum vertical displacement was 4.68 mm and maximum body bank was 1.30°. These are synthetic inputs on the Model Y setup, including repeated turns.

- `ENDURANCE=1 npm run test:handling` checks suspension, axle loads, weather and surface grip, drift release, impact direction, landings and district data. The ordinary suite includes 12 simulated minutes of the drift regression.
- `SMOOTH=1 node lab/north.mjs` checks the live Model Y rig under Autopilot with the target set to 85 mph, traffic disabled, at route metres 545000, 555000, 574000, 550000 and 579000. Actual speed varies through curves. The five 12-second samples peaked below 5 mm of body heave. The test omits WebGL presentation.
- `HANDLING=1 node lab/north.mjs` checks takeover and return, input response, braking, persisted handling modes and the lightweight suspension fallback.
- `COURT=1 node lab/north.mjs` starts 190 m before the transfer, uses Travel and Autopilot, checks the location guide, connects and disconnects early. The STUDY run below checks fast travel, completion at 100%, boarding and G to resume northbound.

In Arcade, tap Space in a turn, hold W to maintain the slide and lift or countersteer to recover. Drive and braking consume some of each axle's grip. Surface and weather change the grip budget. Drive split, slip assistance, capped impulses and yaw are gameplay tuning. No panel deformation. Only manual Arcade takes flight over the highway profile. During flight steering and braking lose road authority. The test near 39,367 m at an initial 56 m/s recorded 36 airborne frames at 60 Hz, 0.372 m peak clearance and 45 mm of compression. The model omits independent rigid wheel collisions and individual obstacle launches.

## Fixed views

Use Chromium at 1200 × 760. The lab records draw calls and triangles for the full render, including any auxiliary passes. Software WebGL returned zero errors. These are workload observations, with no laptop frame-rate claim.

| View | Draws | Triangles | Check |
| --- | ---: | ---: | --- |
| [Monterey](roadDynamics/monterey.webp) | 414 | 1,437,552 | [Earlier flooded shoulder](roadDynamics/pe3.webp). At 532790 m, 16 m right, the surface is now 0.17 m below the road. |
| [King City](roadDynamics/charging.webp) | 423 | 1,640,163 | Bay 8, coupled, elapsed charging and local guide |
| [775 Bush](roadDynamics/bush4.webp) | 274 | 2,203,335 | Paired projecting bays, open lobby axis, neighbouring shops |
| [Crooked block](roadDynamics/crooked.webp) | 238 | 2,383,897 | [Earlier view](roadDynamics/lombard.webp). Height rises from 53.3 to 85.1 m between local Z 185 and 330. |
| [Fort Point](roadDynamics/headlands.webp) | 259 | 2,255,323 | [Earlier view](roadDynamics/span.webp). Check arch, anchorage, side cables and the distant shoreline. |

```sh
mkdir -p /tmp/drive-study
REVIEW=/tmp/drive-study STUDY='{"monterey":532790,"bush4":[2073,-287.5,2.2,2092,-287.5,7.25]}' node lab/north.mjs
REVIEW=/tmp/drive-study HILLS='{"headlands":[-854,4811,4,-1700,5150,101],"crooked":[630,305,2,630,238,5]}' node lab/north.mjs
CHASSIS=1 PASSAGE=valleys node lab/benchmarks/portable.mjs gorgeNorth
```

The reviewed production entry script is 63,460,759 bytes, the optional Rapier module is 4,340,292 bytes, the new guide image is 175,320 bytes and the standalone HTML is 79,532,228 bytes. The comparison captures live outside the game bundle.

## Scope

Elevation feeds the pedestrian and vehicle surface, road triangles, parks, shop pads and building foundations. Junction rounding uses mapped, same-level surface arms. Divided roads close together share a limited correction zone. Coarse distant facades use one instanced draw, disappear as detailed geometry arrives and follow the same plot heights. Occlusion and sharp slopes can still expose road margins and the transition between simplified and detailed buildings. Hills blend to the existing waterfront and highway gateway. The bridge and lookout are scenery. King City has a mapped local district with a designed charging court and timed game service. The inland links skip driving distance. Keep the coast route for Big Sur. See [source notes](../DATA.md) and [existing fields](fields.md).

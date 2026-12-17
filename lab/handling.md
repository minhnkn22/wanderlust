# Keyboard driving comparison

Try [the Gaviota approach](/?mile=116.34). Use **G** to take over and **Drive → Handling** to switch presets. After a short steering tap, try a sustained curve. Repeat the exercise on a city street at low speed. The turning circle should still feel tight when parking. Nothing in the steering assist selects a lane or guides you toward a route.

## What changed

Arcade raises the steering available for sustained turns while centering faster on release. Near rest it keeps the car’s parking lock. At speed it limits the turn using a lateral acceleration budget. The Model Y’s dry budget is 13.4 m/s², an intentionally generous game setting. Rain and loose sand reduce grip. The car can swing out under the handbrake. Bringing the body and direction of travel back together on release helps avoid an uncontrolled spin. Touring reproduces the old manual response.

Run `npm run test:handling` for all four cars and the reference rig. The manual test fixes the speed to isolate steering. These are changes in yaw after one second at 85 mph on dry pavement, starting with centered wheels.

| Car | Touring | Arcade | Arcade tap, 120 ms then release for 500 ms |
| --- | ---: | ---: | ---: |
| Solstice GT | 8.8° | 17.5° | 1.5° |
| Sierra 4×4 | 6.8° | 16.0° | 1.3° |
| Laguna RS | 10.9° | 17.8° | 1.5° |
| Model Y Performance | 8.0° | 17.8° | 1.5° |

The tests cover opposing turns, dry and wet surfaces, sand, handbrake recovery, reverse, parking and timestep sensitivity. Run `HANDLING=1 npm run lab:north` to test the menu, preference restoration, manual takeover, steering release and return to Autopilot in Chromium.

## Reuse decision

The player car uses [Rapier’s ray-cast vehicle controller](https://rapier.rs/javascript3d/classes/DynamicRayCastVehicleController.html) from the existing [rapier3d-compat](https://github.com/dimforge/rapier.js) package under Apache 2.0. Three.js ships a Rapier adapter which fetches its runtime from a CDN and manages world synchronization. Importing the pinned local package directly preserves offline play and allows an independent fixed timestep. [cannon-es](https://github.com/pmndrs/cannon-es/blob/master/examples/raycast_vehicle.html) also offers ray-cast vehicles. The existing dependency covered the experiment without another solver or new art.

Each player car supplies mass, stiffness and an effective center-of-mass height from `src/vehicles.js`. The chassis gets its four mount locations from the wheels. X points right, Y up and negative Z forward. Distances are metres. The Model Y uses the existing 2.89 m wheelbase and separate front and rear tire sizes. Spring rates, damping, mass, friction and assistance are tuning assumptions. They have no manufacturer validation.

## Free-body trials

Run `node lab/vehicleReference.mjs`. A test Model Y coasts on local colliders. These measurements apply to the laboratory body.

| Test | Result |
| --- | --- |
| One second from 85 mph steering left or right | 16.17° yaw in either direction |
| Same input with lower grip representing gravel | 7.20° yaw |
| 2° cross slope | 2.02° peak roll |
| Left wheels on a 60 mm curb at 25 mph | 60 mm maximum suspension travel, 8.2 mm peak body rise |
| Shallow rail scrape from 85 mph | 95.4% of initial speed retained along the road after one second |
| Reduced rear grip and rear braking for 58 ticks from 45 mph | Unassisted body spun 184°. With a corrective yaw moment after release, it turned 36° and finished with less than 0.03 radians of slip |

The spin is why the road game retains assisted steering and bounded slip. In Arcade, releasing the handbrake used to cut the permitted slip from 0.38 to 0.18 radians immediately. Now the car eases toward its velocity as the steering unwinds. Normal steering takes priority. Glancing wall contacts try clear travel directions around the impact point, including in reverse. The mapped rail projection still takes precedence. A direct impact can stop the vehicle.

## Live suspension and limits

The live chassis sits in a local frame on four independent platforms driven by tire samples and the existing swept reflector crossings. Real terrain height and grade orient the vehicle separately. Small-scale road and gravel irregularities are generated from world position. They are not surveyed potholes. The body can move vertically, pitch and roll while the established driving model controls its path. Wheel load changes affect body motion. The grip rules still use the selected surface, weather and handling preset. See the [road dynamics study](roadDynamics.md) for the current coupled grip, crest and contact rules. Body panels remain rigid.

Run `node lab/chassis.mjs` for four vehicle profiles, braking, left and right loads, settling, forward and reverse impacts and the Malibu and Gaviota alignments. At 9 m/s² the Model Y rig dipped 0.70° braking and rolled 1.83° cornering. Over the same Malibu sample its RMS body motion grew from 2.7 mm on asphalt to 9.6 mm on the simulated shoulder. An isolated Node run on the cloud CPU took about 0.04 ms per Model Y update over 1,800 updates at a simulated 60 Hz. This excludes rendering and does not predict laptop frame rates.

The local module is 4,340,292 bytes, or 1,645,573 bytes with gzip if compression is enabled. Hosted play loads it asynchronously. The embedded build grew from 73,343,281 to 79,146,551 bytes. `CHASSIS=1 PASSAGE=valleys node lab/benchmarks/portable.mjs gorgeNorth` serves only that document on loopback, checks the vehicle WASM initializes and blocks secondary requests. The standard production build includes the license in both forms. `HANDLING=1 node lab/north.mjs` covers browser activation, Light fallback, saved modes, takeover, cornering, braking, skids and Autopilot return.

## Browser captures

Run `HANDLING=1 REVIEW=lab/vehicles/handling node lab/north.mjs` at the default 1200 × 760. The scripted Gaviota test switches to the driver's seat under braking, then releases the handbrake and returns to the chase camera. The [braking frame](vehicles/handling/braking-cabin.png) recorded 706 draws and 2,786,156 triangles with mirrors. The [recovery frame](vehicles/handling/release-chase.png) recorded 391 draws and 1,567,942 triangles. Both reported zero WebGL errors in software Chromium. These captures document the pose and sightlines. They do not measure laptop frame rate.

# Malibu One · Roadside stops · 19 December 2026

The [region audit](../lab/region.md) flagged the café and car park. On foot at Moonbucks, the plain slab showed stripes in direct sun. At night it was hard to pick out the gap between the fast chargers. From the driver's seat a solid white edge line ran across the turnout and the approach wall was blank.

## Shared recipe

The highway now breaks the edge line at the station using its existing driveway marks. A dark asphalt approach meets brushed concrete under the canopy. The pad receives shadows without casting onto itself. Panel joints, tyre polish, small spills, worn corner marks and amber buffers share a surface. The raised islands retain their old footprints with painted skirts, capped posts, reflectors and pump details. The existing storefront badge and trim wrap onto the exposed end. A ribbed mat, threshold and warm light frame the sliding doors.

- [Service layout](../src/serviceLayout.js) keeps the lane centre at 8 m, chargers at ±3.05 m and pumps at ±5.8 m. The markings, steering target, island meshes, collision, lead, interaction and assisted walking use these offsets. +X points inland and +Z runs back along the road. The 29 m pad retains its 4 mm top. Two decorative 78 cm asphalt tapers meet the dirt beyond the ends. The game retains its original foot and vehicle heights. No new barrier, parked vehicle, save field, destination or menu.
- [Forecourt finish](../src/forecourt.js) uses the same metre coordinates and derivative filtering as the [highway finish](../src/roadSurface.js). Only the station needs an independent grain phase, seeded by station metre. The highway material and terrain sampler allocation are unchanged. The existing Brushed Concrete and Asphalt 02 maps are shared by reference. Light and adaptive economy skip the scan reads and keep joints, wear, bay paint and light. Rain darkens the paving.
- The canopy and entrance use fixed pools on the opaque batches, scaled by the game's daylight cycle. The nearest [street light](../src/illumination.js) illuminates moving subjects under the centre strip, fading between 6 and 14 m. This keeps the existing point-light count. The counter retains its own light. The pools approximate spill without dynamic occlusion. The avatar can still look lightly grounded at night.
- [Stations](../src/services.js), [marquees](../src/roadside.js) and [branches](../src/storefront.js) use existing Three.js batches, generated signs and the sliding-door recipe. The local art is invented. Neither site is a surveyed business. No new asset files, dependencies, downloads or external services. See [credits](../ASSETS.md#roadside-forecourts).

## Fixed views

Moonbucks at 15,444 m uses the green coffee frontage. Tide Basket at 20,244 m comes from [kitchen net](../src/builder/kitchens.js), with red awnings, its own menu, a different hillside and a road bearing 16.8° away. Both use the same slab and circulation. Supporting another layout would require checking the island clearances and pavement masks again.

Chromium 160 on Apple M2, ANGLE Metal, 1280 × 720 viewport, clear setting, no traffic. The lab sets the clock before eleven fixed steps. The Model Y looks right from 16 m before the station. The walking camera is 1.615 m high. [Baseline](../records/runs/malibu/roadside/before/views.json) at bfde4bf and [result](../records/runs/malibu/roadside/after/views.json) matched camera position, rotation, field of view, mode and image dimensions in all 12 pairs. Both Tide Basket Light pairs rendered at 1152 × 648 under adaptive resolution, the other ten at 1280 × 720. The 24 WebPs total 1,750,998 bytes and stay out of the game.

| Station · clock · setting · camera | Views | Draw calls | Triangles |
| --- | --- | ---: | ---: |
| 15444 · 14:00 · normal · driver | [before](../records/runs/malibu/roadside/before/15444-14-normal-driver.webp) · [after](../records/runs/malibu/roadside/after/15444-14-normal-driver.webp) | 1,005 → 1,007 | 4,474,201 → 4,458,197 |
| 15444 · 14:00 · normal · walk | [before](../records/runs/malibu/roadside/before/15444-14-normal-walk.webp) · [after](../records/runs/malibu/roadside/after/15444-14-normal-walk.webp) | 799 → 802 | 3,149,412 → 3,154,082 |
| 15444 · 18:18 · light · driver | [before](../records/runs/malibu/roadside/before/15444-18.3-light-driver.webp) · [after](../records/runs/malibu/roadside/after/15444-18.3-light-driver.webp) | 351 → 353 | 977,042 → 977,878 |
| 15444 · 18:18 · light · walk | [before](../records/runs/malibu/roadside/before/15444-18.3-light-walk.webp) · [after](../records/runs/malibu/roadside/after/15444-18.3-light-walk.webp) | 398 → 400 | 1,154,216 → 1,155,802 |
| 15444 · 21:00 · normal · driver | [before](../records/runs/malibu/roadside/before/15444-21-normal-driver.webp) · [after](../records/runs/malibu/roadside/after/15444-21-normal-driver.webp) | 371 → 373 | 1,120,687 → 1,121,523 |
| 15444 · 21:00 · normal · walk | [before](../records/runs/malibu/roadside/before/15444-21-normal-walk.webp) · [after](../records/runs/malibu/roadside/after/15444-21-normal-walk.webp) | 279 → 281 | 781,040 → 781,876 |
| 20244 · 14:00 · normal · driver | [before](../records/runs/malibu/roadside/before/20244-14-normal-driver.webp) · [after](../records/runs/malibu/roadside/after/20244-14-normal-driver.webp) | 537 → 539 | 1,660,271 → 1,662,607 |
| 20244 · 14:00 · normal · walk | [before](../records/runs/malibu/roadside/before/20244-14-normal-walk.webp) · [after](../records/runs/malibu/roadside/after/20244-14-normal-walk.webp) | 442 → 444 | 1,330,916 → 1,333,252 |
| 20244 · 18:18 · light · driver | [before](../records/runs/malibu/roadside/before/20244-18.3-light-driver.webp) · [after](../records/runs/malibu/roadside/after/20244-18.3-light-driver.webp) | 264 → 266 | 667,590 → 668,426 |
| 20244 · 18:18 · light · walk | [before](../records/runs/malibu/roadside/before/20244-18.3-light-walk.webp) · [after](../records/runs/malibu/roadside/after/20244-18.3-light-walk.webp) | 214 → 216 | 444,278 → 445,114 |
| 20244 · 21:00 · normal · driver | [before](../records/runs/malibu/roadside/before/20244-21-normal-driver.webp) · [after](../records/runs/malibu/roadside/after/20244-21-normal-driver.webp) | 282 → 284 | 798,763 → 799,599 |
| 20244 · 21:00 · normal · walk | [before](../records/runs/malibu/roadside/before/20244-21-normal-walk.webp) · [after](../records/runs/malibu/roadside/after/20244-21-normal-walk.webp) | 227 → 229 | 545,964 → 546,800 |

I checked the approach, chargers, glazing, shop signs, door gap and surrounding road in these views. The worn edges are clearest at walking speed. The brighter canopy and interrupted line read from the car. No new obstruction or missing surface was visible. The old reflections in the cabin mirrors can still show daylight at night. Rain, moving shadows, continuous streaming performance and other devices need separate checks.

Counts include secondary passes. Calls increased by 2–3. Triangles increased by up to 4,670. The lower Moonbucks driver count in daylight includes scene variation and should receive no performance credit. No frame rate was measured. WebGL reported zero errors. The apron program used five active samplers and the measured scene peak remained 16. Vertex attribute storage for the direct station batches grew by 89,208 bytes at each stop. This excludes child groups, the additional badge plane and highway paint. Changed runtime sources concatenated alphabetically measured 137,147 → 146,383 bytes or 42,641 → 46,139 with gzip level 9. These are source measurements. Production bundle and standalone sizes await integration.

## Access and repeatability

The [browser visit check](../lab/breaks.mjs) probes both charger and pump islands and both windows with a 245 mm walking radius, samples the door aisle every 5 cm and checks vehicle clearance after parking. It updates the vehicle and cable while charging, verifies coupling and counter access, verifies disconnection and drives at least 138 m beyond the stop. The [run](../records/runs/malibu/roadside/access.log) includes a third stop with traffic, a coffee visit and two motel stays.

Moonbucks northbound parked at (8.019, 0.453) m with no recovery. Tide Basket southbound parked at (8.017, −0.482) m. Re-engaging from the opposite shoulder invoked the existing steering recovery for 76 steps of 100 ms, matching a separate probe of bfde4bf. Neither required relocation. The test rejects other recovery reasons and fades. The named kitchen serves its own meal, so the check resolves its label from the existing menu.

The [five-launch coffee trip](../records/runs/malibu/roadside/resume.log) preserved the paid drink, car and onward pin through the counter restart, both bench saves and the return to the road. The [inline streaming run](../records/runs/malibu/roadside/stream.log) passed both directions. This exercises the portable sector loader. Running a newly packaged standalone file remains with integration. The Node checks below passed, including moved kitchen data, all 2,525 road tiles, two-way service departures and queue releases.

Run one browser at a time with Node 24. Omit BASELINE and use the same lab probe with the old runtime to capture a new baseline. The terrain views retain their usual defaults without ROADSIDE.

```sh
ROADSIDE=1 BASELINE=records/runs/malibu/roadside/before/views.json REVIEW=dist/roadside dev-server run --name roadside-views -- node lab/terrainViews.mjs
dev-server run --name roadside-access -- node lab/breaks.mjs
dev-server run --name roadside-resume -- node lab/malibuTrip.mjs
dev-server run --name roadside-stream -- node lab/streaming.mjs
node lab/golden.mjs
node lab/restStops.mjs
node lab/roadFinish.mjs
node lab/signalDrive.mjs
node lab/overnight.mjs
node vehicle.test.mjs
node lab/vehiclePackage.mjs
node lab/cabin.mjs
node lab/validate.mjs check
```

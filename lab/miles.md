# California, mile by mile

The game’s northbound alignment runs 727,158 metres, approximately 451.84 miles. The regular Santa Monica opening is unchanged. Open **T → Explore the coast** and use the selector above the list of outings. Choose a region or whole mile and press **Drive from here**. This scenic shortcut starts a new drive at 4:24 pm with clear skies, the tracking camera and autopilot toward Fort Point. It can be used without clearing checkpoints. It does not credit the skipped activities. The menu photo represents the surrounding area.

## Evidence and limits

The 452 rows in mileposts.csv mark full miles from 0 through 451. Each contains approximate latitude and longitude, an elevation estimate from a smoothed terrain sample, and the highest sampled horizon angle. That estimate is measured on the raster and can include the hillside above a road cut. It is distinct from the drivable grade. coast.html in the production build charts the latter. Use the slider to pick a mile, inspect the linked map or launch the game. The eight browser comparisons can be dragged side to side separately.

* 384 Terrarium elevation tiles, 404 USGS aerial tiles and 623 OpenFreeMap vector tiles were read for the broad pass. The source mosaics have different dates. No commercial street imagery is packaged.
* The sparse grid has 4,370 world cells at 640 m each. Height spacing is 32 m and colour spacing is 16 m. Four horizon bands cover 460–7,900 m at 320 bearings, every 200 m of travel. The finer Palisades, Malibu, reserve and Big Sur data take priority. The distant apron is visual only and can be disabled on the low detail path.
* The 35 named sections are editorial, not municipal boundaries. The cover classes use mapped polygons with regional fallbacks. Utility poles, trees, furrow directions, tower detailing and roadside structures are inferred. Most highway cross sections and side roads are still simplified. The street grid and interactive interiors have not been reproduced in every town.
* Building extraction found 54,570 eligible candidates outside the two existing building passes. The updated sector index includes 34,787 retained rectangles, including the 3,207 local records. The extension keeps the nearest 110 per 600 m sector. Only adjacent sectors are active and the renderer rejects additional conflicts. These numbers are not counts of fully reconstructed or accessible buildings.
* Arch lengths of 110 and 73 m follow published references. The curves use the current route geometry. The first driver render exposed an obstruction from the tower tops. They now clear the lane edges. A second pass removed the exposed DEM ocean floor and submerged triangles beyond the wave mesh.

## Checks

`node lab/miles.mjs` checks 39,108 stations and terrain availability 420 m either side, the full grade at two-metre intervals, all building rows, photo references, a shifted negative-coordinate raster, malformed profiles and a relocated arch. Maximum measured absolute grade is 7%. This is automated coverage, not a photographic review of 452 distinct miles.

`MILETRIP=1 REVIEW=/tmp/frames node lab/north.mjs` needs an existing output directory. The browser scenario starts at Bixby Creek, crosses the bridge to station 504,179, uses the actual travel menu to switch to mile 124 and then starts in Daly City. All three drives remained on valid road with autopilot active. The director frame recorded 239 draw calls and 763,146 triangles. The selector frame recorded 223 and 1,006,686.

`PACIFIC=1 MILES=west,valley,sur,road,arch,farms,north,city REVIEW=/tmp/frames node lab/north.mjs` captures the comparisons at 1200 × 760. The table shows calls and triangles at the comparison pass, before the final distant ocean cull. For each pair the camera, weather, clock and traffic settings match. Trees and moving objects can differ. Production includes the separate interactive review built by lab/coastalReview.mjs.

| View | Route m | Earlier | Survey pass |
|---|---:|---:|---:|
| Western Malibu | 44,112 | 294 / 1,152,065 | 266 / 993,778 |
| Santa Ynez Mountains | 200,705 | 266 / 1,010,874 | 260 / 985,730 |
| Big Sur | 441,800 | 255 / 812,484 | 255 / 831,796 |
| Bridge approach | 503,725 | 253 / 798,444 | 255 / 828,496 |
| Bixby Creek | 503,824 | 230 / 653,980 | 231 / 670,388 |
| Monterey Bay | 563,300 | 258 / 983,306 | 253 / 989,444 |
| San Mateo coast | 643,830 | 262 / 1,042,988 | 248 / 1,007,422 |
| San Francisco | 724,200 | 253 / 1,042,742 | 250 / 978,658 |

The standalone file grew from 56,853,949 to 63,336,295 bytes. The hosted script is approximately 34.9 MB with gzip if the server compresses it. The comparison gallery loads separately. The checks used Chromium software rendering. Frame rates and thermal behaviour on everyday laptops are unverified.

## Roadside and reference review

Open coast.html and select a whole mile. A north-up, 1,792 m square USGS crop shows the game alignment with the drive heading at centre. The street-view shortcut requests that same heading. A separate control launches the exact station of each fixed scene. Review classifications are personal to the browser and begin empty. Use Export log to retain a copy. A recorded assessment is a human decision.

The automated pass covers 35 regions, 452 local aerial references and 105 road-class and name intervals. Matching found nearby candidate roads at 447 whole-mile points. Miles 10, 13, 244, 245 and 246 have no class match and deserve inspection first. This heuristic also can select parallel roads. The 222 waterway records include seasonal or buried channels and the 86 settlement records are nearest approaches. The roadbook does not establish current stream flow. Some signs are filtered for clearance. Freeway pavement, roadside planting and the extra façade details are artistic treatments. Source records do not confirm the real paving material.

Fixed-view samples in lab/miles/verges retain the same 1200×760 views as the previous lab/miles/new baseline. The Western Malibu roadside frame recorded 359 draws and 1,061,760 triangles, Monterey Bay 278 and 959,400, and the San Francisco approach 235 and 934,652. These Chromium software-rendered captures cover the vegetation, pavement and colour pass before the additional end-bay trim. Timings on integrated laptop hardware remain unverified. Run `MILES=west,farms,city REVIEW=/tmp/frames node lab/north.mjs` with an existing output folder to repeat. Use `REVIEW=/tmp/frames node lab/mileReview.mjs` after building to check the reference page, its headings and the saved classification.

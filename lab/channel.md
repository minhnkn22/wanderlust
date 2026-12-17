# Oxnard to Gaviota and back toward Ventura

The continuous road uses the existing highway alignment and streamed terrain. Fourteen new roadside profiles start at the join with Point Mugu and end at road metre 190,000. Two Travel shortcuts begin on the 101. The earlier Santa Monica and Point Mugu shortcuts remain available.

The existing roadbook, cached OpenFreeMap geometry, terrain sampling, Three.js batches, grove and palm assets, sign lettering, world streaming and driving controller cover this pass. Reusing them keeps appearance and contact on one frame without a second network loader, train engine, mesh pack or runtime dependency. DATA.md records source limitations. Town layouts, lane counts, road divisions, building fronts, exact tree lines, visible railway height and sign placement still need field comparison. The railway is static. The roads in the gallery are compared with nearby photographs from other vantage points.

## Rendering

Run `npm run lab:channel` to regenerate dist/channel.html from the paired WebP and JSON files. Capture with lab/benchmarks/capture.mjs and the view IDs in lab/benchmarks/channel.json. Both sets share the same route position, camera, weather and time settings for each pair at 1280 × 720.

Mean draw calls went from 149.9 to 161.4 (+7.7%). Mean triangle count went from 425,699 to 468,395 (+10.0%). The portable document grew from 73,245,571 to 73,316,122 bytes (+70,551). The comparison gallery is separate. These are scene costs, not a measurement of laptop frame rate.

| View | Road m | Calls before | Calls now | Triangles before | Triangles now |
|---|---:|---:|---:|---:|---:|
| Across the plain | 68050 | 214 | 214 | 489,178 | 505,914 |
| First signs of the city | 87000 | 162 | 176 | 278,590 | 342,508 |
| Evening on the outskirts | 91500 | 155 | 171 | 274,941 | 340,035 |
| Homes on the water | 100870 | 98 | 136 | 472,880 | 453,312 |
| Front row on the Pacific | 102672 | 171 | 119 | 504,792 | 536,450 |
| The road back to Ventura | 106595 | 186 | 182 | 698,738 | 687,068 |
| Beyond the fields | 114850 | 181 | 179 | 607,652 | 586,780 |
| Sandstone and gardens | 128430 | 100 | 154 | 422,117 | 511,531 |
| Afternoon under the palms | 134800 | 147 | 163 | 331,423 | 422,593 |
| Southbound in morning light | 134905 | 139 | 158 | 320,723 | 418,259 |
| West of town | 149370 | 114 | 172 | 303,594 | 351,292 |
| Sun over the channel | 166010 | 131 | 133 | 426,472 | 473,070 |
| Railway above the creek | 166210 | 175 | 134 | 431,738 | 485,404 |
| Before the turn inland | 181110 | 125 | 169 | 396,950 | 443,312 |

## Route checks

- `node lab/channel.mjs` validates the shifted pack with reordered rows and identifiers, the sign routes in both directions, the railway mesh and floor on both sides of the highway, the absence of segments at blocked sites and campsite clearance.
- `node lab/signalDrive.mjs` covers 20 departures from five service positions at two time steps in both directions. A stationary departure outside the lane now accelerates gradually until aligned.
- `npm run test:channel` opens both drives, then uses the browser's steering, energy and service logic with accelerated simulation at 40 ms per step. Northbound covered 105.95 km including a stop near road metre 149,844. Southbound covered 93.93 km including one near 111,444. Both arrived with peak measured cross-track distances below 4.53 m outside stop areas. Long runs simulate transactions and omit live traffic and scene streaming after the opening. They do not measure a continuous rendered trip or the walk through each stop.

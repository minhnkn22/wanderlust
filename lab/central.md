# Central Coast drive study

Travel includes two independent starts through the same continuous world. The afternoon drive covers 131.127 km to San Luis Obispo. The morning return starts a little south of the city marker and travels 131.171 km to Gaviota.

Gaviota uses the roadbook's 144 m interval. One carriageway runs through the arch. The other runs outside the supporting wall. The game keeps the existing road width and curve. Cross-section, fixtures, stratification and planting are artistic estimates. The 18 additional roadside profiles extend the previous pass to the north side of San Luis Obispo. The rail survey adds 797 samples. Only 691 uninterrupted adjacent pairs qualify for segments before street and property clearance tests. The five new gantries span US 101. Distances are calculated along the route to named places, independent of actual freeway exits.

## Checks

- Run `node lab/central.mjs` for 27,574 shoulder samples, reordered and shifted site definitions, mirrored tunnel geometry, portal clearances on the registered road and invalid site rejection.
- Run `npm run test:central` for two browser openings, followed by accelerated steering and energy simulations with traffic and streaming omitted for the long portion. Both reached their targets with one simulated stop near road metre 250,644. Peak lateral distances outside service areas were 4.65 m northbound and 4.70 m southbound. This does not exercise the complete trip under live traffic.
- Run `npm run test:tunnel` to traverse the pass in heavy rain. The director camera stayed within the bore for 55 samples, with a minimum 2.64 m of clearance in this run. The check covers the rain mask, resumed rain, automatic driving and one WebGL render inside.
- Run `node lab/benchmarks/capture.mjs shellRoad` for the Shell Beach precision regression. The bottom strip had 78.7% nearly black pixels in the original frame, 0% with tile-centred projection. The check fails above 5% in this daylight scene. World survey coordinates remain unchanged.
- Run `npm run lab:central` for dist/central.html. The photographs are regional references. Only the approach to the Gaviota portal has a close comparison to the actual road feature.

## Rendering

Mean draw calls changed from 169.9 to 173.9 (+2.3%). Mean triangle count changed from 620,751 to 647,603 (+4.3%). The standalone document changed from 73,316,122 to 73,342,067 bytes (+25,945). The optional gallery loads separately. Terrain tiles now retain a local float triplet per rendered vertex in addition to their survey samples. The existing low-detail path is preserved. No new runtime packages or licensed downloads are required.

The counts below are WebGL submissions at 1280 × 720. They include streaming and instancing variation. Shell Beach remains expensive at over one million triangles. These measurements cannot establish laptop frame rates.

| Camera | Road m | Calls before | Calls now | Triangles before | Triangles now |
|---|---:|---:|---:|---:|---:|
| Through the ridge | 187307 | 173 | 180 | 568,458 | 569,887 |
| From amber to daylight | 187456 | 174 | 182 | 552,300 | 554,070 |
| Outside the bore | 187576 | 171 | 179 | 554,976 | 556,746 |
| Pasture gates | 195740 | 176 | 176 | 538,066 | 543,178 |
| Long afternoon shadows | 205880 | 123 | 123 | 543,040 | 547,432 |
| Into cultivated ground | 212555 | 171 | 171 | 556,086 | 577,820 |
| Leaving the valley | 225942 | 186 | 186 | 520,034 | 561,550 |
| Shade in the folds | 238515 | 170 | 170 | 551,948 | 589,114 |
| The fields west of Orcutt | 263600 | 142 | 142 | 562,688 | 593,056 |
| Green rows and shelter belts | 274836 | 150 | 150 | 589,390 | 621,770 |
| Back toward the beach towns | 288788 | 238 | 238 | 616,607 | 630,347 |
| At the butterfly grove | 294778 | 169 | 127 | 543,255 | 572,681 |
| Above the coastal neighbourhoods | 299278 | 171 | 185 | 1,104,262 | 1,167,766 |
| Morning toward Pismo | 299377 | 171 | 185 | 1,049,696 | 1,114,582 |
| Beyond the last inlet | 305896 | 150 | 194 | 564,682 | 600,880 |
| Approaching town | 311901 | 184 | 194 | 516,522 | 560,772 |

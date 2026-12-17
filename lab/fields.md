# Cultivation and vegetation

The coast now contains mapped agricultural parcels with raised rows, trellised vines or orchard trees. The roadside fences use their previous placement. The old four rows that followed each six-metre stretch of fence have been retired. In the geographic lab try station 563054, looking left towards cultivation near Monterey Bay, station 158915 looking inland towards orchards or station 327969 looking left towards vines. Look slightly down or move towards the field for a view across the rows.

## Evidence and limits

The corridor extraction retained 741 agricultural pieces in 3,194 terrain cells. These include 693 generic pieces, 42 orchard pieces and 6 vineyard pieces. Subclasses and outlines are mapped. A split parcel can appear as multiple pieces. A single land-cover polygon can contain several farms. The extraction clips to a 300 m radius of the game alignment, excludes the central 19 m either side, subtracts nearby building rectangles with a 2 m margin and trims overlaps, giving the more specific classes priority. The renderer also checks road clearance, elevation and nearby stops. Local parks, landmark areas and the detailed Big Sur pass retain their own placement systems. These counts measure the source layer. Some pieces are too small, submerged, masked or outside the camera range to see in play.

The long axis of each rotated polygon envelope estimates the direction of planting. The spacing and crop geometry are artistic choices. Quarter-metre clipping, original source tile seams and the estimated datum can produce discrepancies. The two-metre beds combine multiple crop lines for distant legibility. The orbital imagery cannot resolve individual rows or identify a crop variety. It supplies local colours and brightness. Warm brown generic parcels get lower profiles. Nearby orchard trees use the existing chaparral crown atlas. Generic vegetation colour varies with a coarser 64 m atlas based on relative green and brightness. Scattered tufts and thickets sample the walkable ground mesh. They are visual foliage, with no simulation of individual plants or harvesting.

## Inputs and regeneration

From geodata run the base survey, building and colour passes as described in WORLD_BUILDER.md. Then run `python cropland.py` and `python leafClimate.py` in that directory. Both use cached data. Dependencies are NumPy, SciPy, Pillow, Shapely 2 and mapbox-vector-tile. The aerial and parcel products are bundled for offline play.

* The agricultural outlines, route and buildings are derived from © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), via [OpenFreeMap](https://openfreemap.org/) and [OpenMapTiles](https://openmaptiles.org/), snapshot 20261122_124456_pt, zoom 14. The derived database is offered under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The in-game Coastal data download includes the cropland object. Each plot contains station in metres, row angle in radians from east towards south and class 0 for generic, 1 for orchard, 2 for vines. Each cell key denotes east and south tile indices. Each entry holds the plot index, sampled RGB and clipped outline rings in local quarter metres. The first ring is exterior. Subsequent rings are exclusions. src/assets/cropland.bin is 106,084 bytes, zlib-compressed JSON, SHA-256 `1d96a714e3e6d87ded34ed415689319a5cae0111d698a88db4bc184b91992e16`.
* Colours use public [USGS The National Map Imagery Only](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer) imagery at zoom 13 via the local 16 m atlas. src/assets/leafClimate.bin has SHA-256 `3022f5338673941af4c86322eebf54044029a7f45da7428dcbc535a3a96c51b1`. It contains 164,824 bytes of zlib-compressed tint data, ten rows of ten bytes per 640 m terrain cell in the same order as coastal.json. Low three bits encode a cool-to-warm control, high bits a brightness control.
* The existing chaparral textures and their notices are reused. The row microtexture is an original seeded canvas texture. A supported second landscape needs matching geographic sources, explicit metre frames, clearance rules, locally appropriate plant artwork and validation of map rights and coverage.

## Checks

`node lab/fields.mjs` exercises all 195,900 row intervals in the package, bounds and continuity in global coordinates, negative-coordinate plots with holes, moved fixtures, climate indexing and invalid records. `REVIEW=lab/fields node lab/fieldView.mjs` exercises the actual rendering modules on a flat test pad, including road clearance, service exclusions, economy mode and unloading visibility. It chooses a densely planted cell per class and stores repeatable 650×370 captures. It is an isolated geometry and shader check. The full drive still needs comparison with field photographs.

| Fixed cell | Game content | Triangles including test floor |
| --- | --- | ---: |
| −1200, −755 | [Raised beds](fields/crop.png) | 6,322 |
| −509, −216 | [Orchard](fields/orchard.png) | 3,902 |
| −1303, −923 | [Vineyard](fields/vineyard.png) | 15,458 |

Geometry builds lazily. The field batch is hidden beyond 350 m from cell centre, or 264 m on economy. The additional natural clusters only build on the higher detail setting. Distance fades start before the main cutoff. A cultivated cell can add one row batch, one canopy batch and one natural cluster batch. No laptop frame-rate claim is drawn from the Chromium software renderer.

# Farm rows from the coast road

The [parcel layer](fields.md) still owns land use, road exclusions, clipped outlines and planting bearings. Its 741 agricultural pieces retain their original 160 m cell grid. Local X points east, Z south and Y up, in metres. The existing vineyard and orchard classifications take precedence over any regional planting pattern. Of 693 generic pieces, the regional recipes suggest 94 berry, 134 globe artichoke and 465 other leafy plots before applying the colour-based bare ground and partly planted blocks. Counts are for clipped source records. They do not identify owners, farms, acreage or actual crops.

## Evidence

* [Moss Landing field, 2010](https://commons.wikimedia.org/wiki/File:FarmlandAtMossLanding3600ppx4.jpg) shows the contrast between rich turned soil, blocks of green foliage and rows meeting a bare access strip. It has no surveyed tie to station 563054. [A train window near Salinas](https://commons.wikimedia.org/wiki/File:From_train_window_in_Salinas_Valley_%28324701518%29.jpg) shows irrigation lines in the furrows.
* [Oxnard strawberry beds, 2012](https://commons.wikimedia.org/wiki/File:Oxnard%2C_CA%2C_Strawberry_Fields%2C_2012_-_panoramio.jpg) informed the dark plastic skirts and soil visible at the ends. [UC IPM field preparation](https://ipm.ucanr.edu/agriculture/strawberry/field-preparation/) describes four lines per bed in Santa Maria Valley and Southern California. The berry texture carries four lines per 2.12 m centre spacing. [UC IPM artichokes](https://ipm.ucanr.edu/agriculture/artichoke/integrated-weed-management/) describes perennial production in Monterey, Santa Cruz and San Mateo counties. [UC IPM lettuce](https://ipm.ucanr.edu/agriculture/lettuce/integrated-weed-management/) describes uniform raised beds.
* The USGS colour samples distinguish dry, mixed and greener blocks coarsely. The 16 m pixels cannot resolve individual rows. Belts, cultivar appearance, fabric, growth stages, timber and irrigation layout are artistic inferences. The vineyard's 5.8 m support spacing, double-sided foliage and low dark tape approximate trellised vines. They have no surveyed height or planting-date information. The agricultural fittings are scenery with no interaction or collision changes.
* These references were studied to draw original forms. No new photographs are embedded in game materials. [Photo notes](benchmarks/highwayPhotos.md) document the separate gallery. The [cropland credit and regeneration instructions](fields.md) for OpenStreetMap, OpenFreeMap, OpenMapTiles, USGS and the existing chaparral atlas still apply.

## Porting and checks

Add non-overlapping intervals in [the regional data](../src/builder/coastFarms.json), in metres along the route. Each stable ID owns an inclusive start, exclusive end and weighted list of supported bed types. A repeating type increases its share. Both plot station and world row number persist when cells are reordered. [Row selection](../src/cropRows.js) and [metric construction](../src/cropBeds.js) run without WebGL. [Crop art](../src/cropArt.js) paints a single seeded 512 × 1024 texture when the first cultivated mesh appears. Its long axis repeats every four metres along the crop. Field profiles, hardware and supports share one indexed mesh per active cell, with the existing crown batch for orchards. The existing distance fade, economy range and service masks still govern the layer.

Run `node lab/fields.mjs` and `node lab/farmBeds.mjs`. The latter builds every mapped cell on synthetic undulating ground. It checks finite values, vertex and index bounds, treatment of overlapping or unsupported belts, blocked fields, deterministic output, equal support spacing across negative tile boundaries and moved fixtures for all four planting families. An isolated visual check is available through `REVIEW=/tmp/fields node lab/fieldView.mjs` with an existing review directory.

The new geometry test measured a maximum 22,044 crop triangles before masks, omitting terrain and unrelated brush. The following totals use the same dense cells as the original [study](fields.md), including its two-triangle test floor and six triangles per orchard crown. Current counts are computed, earlier counts came from the test renderer.

| Tile | Profile | Earlier | Current |
| --- | --- | ---: | ---: |
| −1200, −755 | Beds | 6,322 | 11,184 |
| −509, −216 | Orchard | 3,902 | 6,502 |
| −1303, −923 | Vineyard | 15,458 | 22,046 |

The combined farm JS and JSON rose from 4,166 to 7,333 gzip bytes before production minification. The new RGBA texture takes about 2.67 MiB including mipmaps, replacing a 256 × 256 texture. It needs no texture download. These measurements do not establish frame time, first-use stall cost or laptop performance.

## Fixed views

Compare the [Monterey Bay field before](benchmarks/previous/field.webp) and [after](benchmarks/current/field.webp) at 563,054 m. Check the areas planted between soil beds, canopy silhouettes above them and aluminum irrigation lines at a grazing angle. Compare the [vineyard before](benchmarks/previous/vine.webp) and [after](benchmarks/current/vine.webp) at 327,969 m, especially the ends of rows on rolling ground. Additional route views use `oxnard`, `gaviota` and `rows` in [the same camera file](benchmarks/views.json). These compare all changes in the drive, including terrain, light and adjacent vegetation.

At the saved 1280 × 720 poses, both revised frames reported zero WebGL errors. The [field](benchmarks/current/field.json) rose from [231 calls and 992,476 triangles](benchmarks/previous/field.json) to 323 calls and 1,281,920 triangles. The [vineyard](benchmarks/current/vine.json) changed from [178 calls and 579,648 triangles](benchmarks/previous/vine.json) to 133 calls and 691,928 triangles. These totals include all scenery in the frame.

The field has distinct green and brown planting blocks and visible irrigation beyond the fence. A repeated texture is still visible along the foliage. The vineyard follows the slope, though the dark, uniform end profiles can read as clipped hedges. Check these at closer range before interpreting a road-distance view as evidence of individual vines.

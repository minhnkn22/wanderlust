# Park canopy on a coastal street

[Reference imagery](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer) from USGS The National Map shows the deep tree clusters on the inland side of Lighthouse Field, the second grove at Natural Bridges, and a mostly open ocean view along the walk. Run `python lab/cliffTrees.py` with the existing geodata dependencies. The script reads zoom-16 JPEGs relative to tile 10546, 25516 using [the shared local projection](cruzWaterfront.md). The root pack contains point estimates in metres. No external imagery is used at runtime. Imagery updates can change those estimates.

The three masks and sparse verge candidates are hand-marked from the imagery. A five-pixel window, green and brightness thresholds and deterministic thinning estimate canopy cover. 724 candidates become 374 trees after road, distance, spacing and shoreline exclusions. Locations, sizes, species, root contacts and the prevailing wind are interpretations. Several crowns can belong to the same real tree. The flowering verge and meadow are designed details.

[cliffRoots.js](../src/cliffRoots.js) supplies trunk contacts independently from the renderer. The existing chaparral atlas, leafy backlighting, wind shader and grove batches supply the sprays and distant trees. Nearby cypress have a separate original procedural fluted trunk, articulated limbs and low sprays below a wind-shaped crown. 3,832 verge patches include 988 patches of magenta or yellow iceplant flowers. Broad leaves and distant groves are crossed cards. [cliffGrade.js](../src/cliffGrade.js) indexes the rendered land triangles so a trunk or flower on a bend can use the actual ground elevation.

For another route set `site.grove` to a version 1 pack with integer seed, two-component horizontal wind direction and [east, south] metre pairs in roots. Supply the street's road, elevation and signed shoreline samplers. On West Cliff positive road offsets face inland. [Monterey](bayTrees.md) uses the opposite coast orientation, a denser flower recipe, a building mask and footpath clearance. The optional site.terrainHeight sampler follows the local mesh. The site keeps its points and junctions in the same frame. A pure sampler for other indexed land surfaces is available as `capHeight(xyz,indices,fallback)`.

Run `node lab/cliffTrees.mjs` for the 30,253 ground triangle centroids, house clearances, street offsets, deterministic planting and a small differently oriented graded site. These counts cover the whole foliage set on the first West Cliff survey. Peak mesh counts sample a camera along the road at 10 m intervals and exclude frustum culling, shadow passes and reflections.

| Quality | Triangles | Attribute and index bytes | Peak meshes within range |
| --- | ---: | ---: | ---: |
| Full | 230,534 | 23,240,976 | 26 |
| Reduced | 53,010 | 5,076,468 | 23 |

The three source modules and root pack compress together to roughly 9.1 kB. No new texture or engine dependency was needed. Run `node lab/cliffTreesQA/view.mjs` to isolate planting at five fixed cameras in Chromium. The [Lighthouse Field](cliffTreesQA/test0.jpg) and [verge](cliffTreesQA/test1.jpg) examples deliberately show untextured terrain with neutral lights for attachment and silhouette review. Use the complete road scene to evaluate the lighting and driving experience.

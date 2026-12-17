# Pacific Grove canopy and the purple carpet

The drive changes from dark street trees to wind-shaped cypresses, open coastal meadow and drifts of pink flowers. Look for the strongest colour on Ocean View Boulevard west of Lovers Point. The planting extends down the marine terrace. The lighthouse trail cuts through a second stand on the landward side of the road.

## Evidence and interpretation

[USGS The National Map](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer) aerial reference covers the roadside and the stand near Point Pinos. The [generator](bayTrees.py) reads 37 zoom-16 JPEG tiles at about 1.92 metres per pixel. It projects the shared road, shore and footprint survey into the image, masks out buildings, the approach and landmark forecourts, then runs the same five-pixel canopy detector as [Santa Cruz](cliffTrees.md). The data pack stores 968 candidate crown centres in local east/south metres. The game does not download or redistribute these photographs. Adjacent crowns may be part of the same tree, and shadows and dark shrubs can be misclassified.

Visual references from Wikimedia Commons include the [Drosanthemum bloom](https://commons.wikimedia.org/wiki/File:Drosanthemum_outbreak_-_%27Magic_Purple_Carpet%27_-_Monterey,_California10.jpg), [Berwick Park](https://commons.wikimedia.org/wiki/File:Berwick_Park,_Pacific_Grove,_California.jpg) and [Pacific Grove in 2022](https://commons.wikimedia.org/wiki/File:Pacific_Grove,_California_-_2022_5.jpg). These informed silhouette, palette and distribution. Heights, species, wind exposure, individual roots and flowering areas are estimates. This scene depicts a heavy seasonal bloom year-round.

[cliffRoots.js](../src/cliffRoots.js) derives the same trunk contacts for collision and rendering. All 933 accepted trunks clear the centreline by at least 11 metres, landward shoreline margin by 3 metres and the surveyed buildings by 4 metres. Both the road shoulder and the lighthouse path stay clear. The 554 broadleaf forms in town use the existing oak plate. The other 379 use the cypress renderer with extra exposure and shorter growth on the sea side. The [West Cliff renderer](../src/cliffTrees.js) already supplies the nearby branches, the chaparral foliage atlas, wind and lower-detail stands.

Of 3,409 verge patches, 1,636 are ice plant banks. 1,074 banks lie in the densest stretch between stations 8,110 and 9,500. [iceplant.js](../src/iceplant.js) draws the succulent leaves and flowers once in a seeded, seamless 512×512 Three.js DataTexture. Mounds sample the game terrain triangles up to 28 times each, including the embedded edge. The same material can drape the seaward lip. This addresses a local flower pattern absent from the existing chaparral atlas while sharing material, lighting and geometry tools. All new geometry and textures are generated in project code. No additional package or third-party texture is required.

## Reproduction and reuse

Run `python lab/bayTrees.py` from the project root with the survey dependencies. Cached imagery and a visual overlay of accepted candidates over the original tiles go to `../scratch/bayTrees`. Override with `AERIAL_CACHE`. The detector is deterministic for a fixed tile set. Imagery refreshes and survey edits can alter the counts.

Use the version 1 grove pack described in [cliffTrees.md](cliffTrees.md). Supply `site.seaSide` as +1 for this coast and −1 for West Cliff. Optional `bands` rows are ordered, nonoverlapping start/end station metres followed by verge density and bloom probability in [0, 1]. Omit bands for the original sparse flower recipe. The street's optional `houses.lots` and tour trails provide clearance checks at runtime, so a survey edit can disqualify a tree before the next bake. The optional `broadleafUntil`, `exposure`, `setback`, `maxDepth` and landmark `exclusions` tune the pack without changes to gameplay.

Run `node lab/bayTrees.mjs` for both real coastlines and a mirrored synthetic fixture, seed and ordering stability, building and trail clearance, terrain sampling, geometry validation, distance culling and both detail modes. The pack is 16,495 bytes or about 5.8 kB gzipped. The shared RGBA tile is 1 MiB before mipmaps. Geometry below covers the entire Monterey planting. Peak counts sample visibility at ten-metre intervals before camera frustum culling, shadows or reflections.

| Quality | Triangles | Attribute and index bytes | Peak meshes within range |
| --- | ---: | ---: | ---: |
| Full | 292,654 | 23,739,440 | 51 |
| Reduced | 76,848 | 5,528,080 | 34 |

Run `node lab/cliffTreesQA/view.mjs --bay` to regenerate five fixed camera checks with bare terrain and neutral lights. The [bank edge](cliffTreesQA/bay1.jpg), [sloping terrace](cliffTreesQA/bay0.jpg) and [Point Pinos grove](cliffTreesQA/bay3.jpg) views isolate foliage attachment and silhouette. These omit the road, ocean, other scenery and the game's lighting.

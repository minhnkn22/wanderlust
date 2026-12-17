# Pacific woodlands and grasslands

A driver should see open, pale pasture give way to broad oak crowns in the draws of Gaviota Pass, then see marine scrub, windswept cypress and taller pines at different points on the Monterey coast. Local photo references include [Gaviota](sightlines/Gaviota-tunnel.webp), [Santa Ynez](sightlines/North_Slope_Santa_Ynez_Mtns.webp), [Pescadero](sightlines/Pescadero_Marsh.webp) and the existing journey photographs of [Morro Bay](../src/assets/journey/morro.webp), [Point Lobos](../src/assets/journey/lobos.webp) and [San Simeon](../src/assets/journey/simeon.webp).

## Moving to a new route

Copy [the region file](../src/builder/pacificHabitat.json). Its 19 intervals cover 333.6 route km before local exclusions. Each row holds a stable ID, inclusive start and exclusive end in metres, growth family, stand density multiplier and dryness from 0 to 1. Wind is a horizontal direction in X east, Z south. Use `habitatIndex` to validate and index a new pack and pass its selection with the ground, cover and tint samplers to `growStand`. Higher priority park and highland planting retain their own recipes.

* The 32 m cover grid from `geodata/edges.py` supplies mapped woods, pasture, scrub and wetland. It excludes mapped agriculture, development, beach, bare rock and water. Unclassified land can receive plants.
* A 64 m colour field from `geodata/leafClimate.py` uses the USGS orthophoto's relative green and brightness to bias stand density and grass colour. This is an artistic proxy. Wind, species mix, root positions and dimensions are estimates. No individual tree survey is implied.
* The renderer reuses the two foliage atlases, tile meshes and wind shader. Crossed plates curve or spread at different heights and grass tips sway in a slower wave. Their silhouettes can repeat close up. The new source modules and pack compress to about 4.3 kB with gzip. No new textures or network requests.

## Repeatable checks

Run `node lab/woodland.test.mjs` and `node lab/canopy.test.mjs`. The first checks interval relocation, cover exclusions, wetland response, deterministic regeneration, valid mesh buffers and bounded ground probes. Example counts for 320 m square plots use the real route alignment, mapped cover, elevation and colour.

| Route metres | Oaks | Cypress | Pine | Scrub | Grass clumps |
| --- | ---: | ---: | ---: | ---: | ---: |
| 180000 | 1 | 0 | 0 | 172 | 749 |
| 185750 | 55 | 0 | 0 | 48 | 920 |
| 200705 | 63 | 0 | 0 | 137 | 710 |
| 350800 | 1 | 0 | 0 | 82 | 733 |
| 515400 | 7 | 0 | 0 | 296 | 715 |
| 521000 | 0 | 256 | 77 | 105 | 351 |
| 531500 | 0 | 24 | 112 | 82 | 385 |

These ten test plots range from 2,852 to 6,834 triangles with at most 943 secondary elevation probes. The plots use the local road tangent and raw ground. The game also applies curvature, road cuts, pullout and viewpoint masks. Counts measure the planting recipe only. Verify visibility, silhouette repetition, shadows and frame times with a moving camera.

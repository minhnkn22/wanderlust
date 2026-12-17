# Bluffs beyond the creek bridges

Five new route windows use the same [ground and contact pipeline](relief.md) as the Bixby and Rocky Creek bridges. Each window uses a U.S. Geological Survey public-domain 3DEP one-metre bare-earth elevation raster and two land-cover cues from USGS National Map Imagery. The sites cover about 2.66 square kilometres together, with the mesh refined to 2.5 m spacing over the central 0.82 square kilometres. The remaining drive uses coarser surveys.

| Section | Route metres | Source record | Test points | Mean absolute difference |
| --- | ---: | --- | ---: | ---: |
| Gaviota Coast | 176,700 | [Southern California 2018](https://www.sciencebase.gov/catalog/item/5eaa523d82cefae35a2221fd) | 6,029 | 0.064 m |
| Limekiln area | 442,300 | [FEMA Region 9, x63y399](https://www.sciencebase.gov/catalog/item/60d16f94d34e86b938ac0d72) | 3,189 | 0.163 m |
| Hurricane Point area | 501,500 | [FEMA Region 9, x59y403](https://www.sciencebase.gov/catalog/item/60d16febd34e86b938ac0f07) | 6,909 | 0.132 m |
| Northern Big Sur | 506,700 | [FEMA Region 9, x59y403](https://www.sciencebase.gov/catalog/item/60d16febd34e86b938ac0f07) | 6,729 | 0.092 m |
| North of Davenport | 630,300 | [Santa Cruz County 2020](https://www.sciencebase.gov/catalog/item/60c83955d34e86b9389c8c5e) | 2,501 | 0.176 m |

The metric compares the sampled mesh diagonal with the source raster between vertices on land above 1 m, before shoulder and road grading. It describes detail retained during conversion. The original raster, road alignment and nominal tide level have their own uncertainty. Retaining the existing highway grade puts the road below the measured ground by about 6.8 m and 5.7 m at the Gaviota and Davenport reference stations. A cut beside the road provides clearance. The signed shoreline at −4 m is artificial and represents no measured depth.

## Across the route

The earlier 32 m DEM included values down to −15,374 m. Interpolating those values inland before testing the water mask could produce impossible elevations at a cliff. The new shoreGround query limits depths and masks mapped ocean samples before interpolation. This keeps the original survey available to consumers needing raw data. The CPU test found 77,296 complete grid vertices with raw elevations below −4 m and 174,558 positive elevations classified as ocean across the regional atlas. These counts include deep ocean and many places beyond the playable shoreline. They describe inputs, not numbers of visible defects.

A fine tile uses 8,192 triangles. It replaces a 512 or 2,048 triangle tile and reuses the existing material. The 32 fine cells are spread among five separate windows. The contact mesh meets 5 m and 10 m neighbours on exactly their edge line. Trees and shrubs retain their previous sampling interval. The pack adds 655,091 JSON bytes and 428,933 samples. A full-browser timing budget still needs device testing.

## Reproduction and checks

Use the same tools as for [relief](relief.md), starting from geodata. See [bluffs.json](../src/builder/bluffs.json) for acquisition URLs, water levels, metre bounds and review stations. Each source uses a separate subdirectory under the chosen cache path. Use a fresh path after changing any source window.

```sh
python relief.py /tmp/coast-bluffs bluffs
python relief_qa.py /tmp/coast-bluffs bluffs
cd ..
node lab/bluffs.mjs
node lab/relief.mjs
node lab/corridors.mjs
node lab/alignment.mjs
node lab/miles.mjs
```

The generated [pack](../src/data/bluffs.json) has SHA-256 `845c96e3e0ceec4b53bc832c1f4a835c138ac647b671b9ac91a2ee722c178bf6`. Live imagery can change. The test probes 16,640 edge positions and every elevation sample in a reordered pack. It includes a synthetic shoreline where a rock wall and two ocean pixels should produce a midpoint at 6 m. For visual checks use the five stations in the table and approach each from both directions.

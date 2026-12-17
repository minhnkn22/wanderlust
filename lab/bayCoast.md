# Pacific Grove shoreline

[The Monterey survey](baySurvey.md) supplies the coast, 18 beach rings, 23 exposed-rock rings, the road grade and the ground mesh. After generating that survey, run `python bayCoast.py` from `geodata` in the same environment to generate [1,944 control samples](../src/builder/bayRim.json). These use the survey's public-domain USGS 3DEP one-metre tiles, a three-by-three median and cap coordinates derived from © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) under ODbL 1.0. Retain the attribution and make the derived database available on redistribution.

The final 20–31 metres of the terrace blend toward surveyed elevations with a floor above wave level to handle returns on the water. Sand rings taper to the sandy apron. [Ground and collision](../src/bayRoute.js) share the same cap triangles. The first 12 metres each side of the road and Cannery Row retain the road grade. The rock shapes, floral coverage, individual pinnacles and wave timing are artistic interpretations. The ledges, tide pools and coves beyond the walkable cap are scenery.

## References

The [Pacific Grove coast](https://commons.wikimedia.org/wiki/File:Pacific_Grove%2C_California_-_2022_5.jpg) informed the colour contrast between the small pale sand pockets and the darker waterline. [Purple carpet](https://commons.wikimedia.org/wiki/File:Drosanthemum_outbreak_-_%27Magic_Purple_Carpet%27_-_Monterey%2C_California10.jpg) informed the split, leaning crown of a standing outcrop and the flowering lip. [Asilomar rocks](https://commons.wikimedia.org/wiki/File:Rocks_at_the_Asilomar_State_Beach.jpg) informed the dark kelp belt, ochre spray zone and salt-white granite above. No copies of these photos ship with the game. Existing CC0 assets Aerial Rocks 02 and Coast Sand 02 are credited in [DATA.md](../DATA.md).

## Reuse

[West Cliff's shoreline system](../src/cliffCoast.js) accepts a material, a vertical section, a per-tile reef builder and oriented wave trains. A survey travelling east to west uses seaSide of 1 for a northern ocean and −1 for a southern one. The foam raster fills each intersection of the folded coastline independently. Both orientations share the same wave shape, indexed beach distance queries, spray, shaders and distance culling. [Local settings](../src/builder/bayCoast.json) give the seed, promontory weights, cleft pinnacles as X, Z, scale and rotation, and wave trains with centre in metres, offshore direction in radians, width in metres and vertical scale. The shared ocean underlies the rock pools so the swell can wash over them.

## Checks

Run `node lab/bayCoast.mjs` for 4,409 signed-distance controls, 66 sandy edge controls, sidewalk protection and offshore wave samples. The cached north-facing foam mask occupies 3,641,400 bytes and is created on first approach in full detail. Run `REVIEW=/tmp/bay-review node lab/bayCoast.mjs` for the optional isolated Chromium rendering check in both detail modes. Select views with `SHOTS=granite,shoals`. The test uses a plain ochre ground material so the silhouettes of the rocks are visible. The in-game flora, buildings and roads are omitted. The software renderer provides no reliable laptop frame-rate estimate.

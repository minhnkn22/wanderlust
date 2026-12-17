# West Cliff building frontages

[cliffHouses.json](../src/builder/cliffHouses.json) is a derived database offered under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/), © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), via OpenFreeMap. Keep attribution and make the derived database available when distributing the game. [The district survey](cliffSurvey.md) records the source snapshot, frame, dependencies and upstream road rebuild. This pass adds the building layer from the same five z14 tiles. No runtime download or map key is needed.

[The compiler](../geodata/cliffHouses.py) uses the existing town lot cleaner, tiles and road frame. It accepts 903 outer rings along West Cliff Drive and California and Bay streets, including 247 within 37 metres of either road by vertex distance. It drops small or invalid outlines, overlapping tiles, collisions with existing town buildings and intrusions on the walking and driving space. The mapped tower near the Wharf is retained on the ocean side. The pack covers up to 144 metres inland along the coast and a narrower band along the approach. Omitted buildings, simplified outlines and tile cutoffs can leave gaps.

## What was observed

* [Dream Inn](https://www.dreaminnsantacruz.com/images/hero/full/dream-inn_renato-films_photography_500.jpg) informed the pale structural grid, sea-facing turquoise balcony panels and strong horizontal rhythm. [Gallery detail](https://www.dreaminnsantacruz.com/images/content/photogallery/hotel-01.jpg) helped choose the accents. Check the tower near road metre 146.
* [West Cliff Inn](https://www.westcliffinn.com/wp-content/uploads/sites/17/AlinaTyulyu-WestCliffInn-50.jpg) informed the cream Victorian bay, porch rails and bracketed eaves near metre 76. A darker variation is used near Darling House at metre 430.

No photographs or third-party models are bundled here. These are exterior interpretations. We infer wall finishes, storefront and door positions, floors where reliable heights are absent, roofs, gardens, trees, fences, fittings and room lighting. These are roadside backdrops without individual interiors. The reference studies do not certify parcel-by-parcel appearance.

## Repeat the pass

Follow the survey rebuild first, then use Node with module hooks and the same Python geodata environment.

```sh
(cd geodata && python cliffHouses.py)
sha256sum src/builder/cliffHouses.json
node lab/cliffHouses.mjs
```

The pack measured 140,482 bytes, SHA-256 `e7c0adb995adc604116664a300f720d3d818002652fb4dba16a7b2eb308605f5`. The [test](cliffHouses.mjs) checks uniqueness, edge distance every 1.5 m, reversed pack order, both road traces, finite geometry buffers, roof hits and unloaded cells. The closest sampled footprint edge was 9.80 m from a road centreline. Maximum live housing resources before view culling, sampled every 51 metres with stub materials, were as follows.

| Tier | Meshes | Triangles | Geometry buffer bytes |
| --- | ---: | ---: | ---: |
| Low | 59 | 38,147 | 4,726,488 |
| Full | 81 | 51,908 | 6,400,888 |

For reuse, supply a route frame with road and optional approach projections, ground samples, junctions and a matching district pack to [cliffHouses](../src/cliffHouses.js). Update with the local viewer x and z. The module streams 115 m cells and shares the town façade planner, room shaders, porch recipes, planted bed generator and tree atlas. The terrain and street systems provide the lawns, sidewalks, road and intersecting streets. Change landmark coordinates and the district recipe in the compiler for another site. Inspect oblique views of the street returns as well as frontal views after rebuilding.

# Monterey and Pacific Grove street fronts

This is the second coastal district built with the [West Cliff kit](cliffHouses.md). The [data pack](../src/builder/bayHouses.json) includes **1,262 building outlines**, four short walls at mapped ruin points and two inferred parking areas. The lot index places buildings and collision boundaries from the same exterior rings. These are exterior studies. Shops, restaurants and inns here have no interactive interiors.

## Sources and interpretation

© [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via [OpenFreeMap](https://tiles.openfreemap.org/planet/20261122_124456_pt/14/2644/6399.pbf). The derived building database is offered under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Retain attribution and make it available on distribution. The [district survey](baySurvey.md) supplies the metre frame, tile list, approach, road centreline and elevation.

[The compiler](../geodata/bayHouses.py) uses the existing tile reader and lot cleaner. It takes building outlines and business classifications within 115 m of the street. The ramp, lighthouse and separately modelled landmark buildings are excluded. Very small or large outlines, duplicates, fragments and upper-level parts can be omitted. The builder trims overlaps with the sidewalk corridor, retaining at least two thirds of a clipped outline. Buildings may differ in shape or be absent. Roof heights use the tile attribute where available, with a regional estimate where the source gives five metres or no usable height. Business names are fictional. The renderer interprets room lighting, roofs, entries, landscaping, wall finishes, furniture and surviving masonry. Parking markings are scenery, without extra parking interactions.

* [Cannery Row reference](https://canneryrow.com/wp-content/uploads/2021/02/CR-Home-MobileHero.jpg) informed the muted red, cream trim, industrial window rhythm and warehouse styling around the separate packers’ crossings.
* [Green Gables Inn](https://www.greengablesinnpg.com/wp-content/uploads/sites/11/27-GG-Exterior-Single.jpg) informed the dark green gable trim, red roof and chimney, pale siding and projecting, deeply divided windows.
* [Seven Gables Inn](https://www.kirkwoodcollection.com/seven-gables-inn/wp-content/uploads/sites/6/2025/03/seven-gables-inn-victorian-houses-coastal-sunset.jpg) informed the pale yellow cottages, white trim and steep gables. Compare the two façades with the [Pacific Grove coastal outlook](https://www.seemonterey.com/wp-content/uploads/Pacific-Grove-scaled.jpg).

No reference photographs or external 3D assets are bundled. Regional profiles, colors and rules are in the compiler. The shared renderer now accepts optional profiles, industrial details, projecting gables, quay supports and yards. It reuses the existing shopfront lettering atlas, street furniture, foliage, room and façade materials. Grouping by 115 m cells and lower-detail fallbacks remain unchanged.

## Reproduce and check

After building the road and terrain per the survey notes, run from the repository root.

```sh
(cd geodata && BAY_CACHE=../../scratch/monterey python bayHouses.py)
node lab/bayHouses.mjs
node lab/cliffHouses.mjs
```

The pack measured 244,349 bytes. SHA-256 was `29e6e4a13e162f940fea739ab9f7a39d5b1bb77bab432254a01cf797b59ec3a7`.

The [test](bayHouses.mjs) reverses input order, checks IDs, registrations, landmark clearances, 6,047 sidewalk samples, both inn roofs, generated lettering UVs, finite buffers and streaming disposal. The nearest sampled edge was 9.11 m from the rounded road. There were 133 storefront plans and 434 near-detail candidates including one remnant. Resource peaks across 57 m steps are housing-only counts before frustum culling with stubbed materials. They exclude shared textures and other scenery.

| Tier | Meshes | Triangles | Geometry bytes |
| --- | ---: | ---: | ---: |
| Low | 66 | 47,333 | 6,115,336 |
| Full | 94 | 63,472 | 8,174,668 |

For fixed visual checks, place the camera two metres above the road. Face forward from metre 5,771 to see the works. At 6,854 use a lateral offset of +5 m and aim at 6,851, −21 m. At 7,566 use +4 m and aim at 7,571, −18 m. Signs and architectural details were inspected in a standalone WebGL scene. This does not measure laptop frame rate.

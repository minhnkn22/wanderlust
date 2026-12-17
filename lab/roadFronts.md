# Through California towns at road speed

The nonlocal highway uses [street and place rules](../src/builder/roadFronts.json) for the first rows of mapped buildings. These travel with the original 600 m sector loader. The source rectangles and their collision extents, route, reserved service stops, landmark districts and the separate Big Sur footprint renderer remain in place. Extra fenestration, garage doors, fire escapes and shops belong to scenery. There are no new functional businesses or interactable doors.

## Where to look

Use a lane-level northbound view at these route metres. Keep the same time, camera height and heading in before and after captures. Check the opposing view too. A good sign reads from both directions and the doors face the highway.

| Start (m) | Road | Visible distinction to check |
| ---: | --- | --- |
| 75,254 | North Oxnard Boulevard | Low mixed-use and workshop buildings with a projecting marquee |
| 221,744 | North H Street, Lompoc | Plaster, barrel tile ends, timber tails and occasional second-storey arcades |
| 270,768 | Guadalupe Street | Change from field buildings to shorter shop bays |
| 296,362 | Dolliver Street, Pismo Beach | Upper timber decks, cornices, painted signage |
| 600,435 | Mission Street, Santa Cruz | Low mixed siding, shops and studio fronts |
| 716,245 | 19th Avenue, San Francisco | Narrow homes with projecting bays and street garages |
| 724,650 | Lombard Street | Larger mixed-use blocks, signs on the sides facing approach traffic |

## Evidence and inference

The [coastal database](../DATA.md) gives the roadbook, chainage, surrounding land use and oriented footprints. Derived geography remains © OpenStreetMap contributors via OpenFreeMap and OpenMapTiles under ODbL 1.0. No new geography, bitmaps or external fetches were added. Each plot uses the road tangent at its projected station. The 21 named street spans override the broader town rules. Around place markers the profile gradually becomes less likely over the outer quarter of an inferred radius. A local quarter-turn puts the main facade on the road side without changing parcel bounds. The closest eligible plots use five terrain queries to fit foundations to the median front grade. Steep faces lose shop detailing. There is no storefront assignment on motorways.

The [guide photo records](../src/builder/pacificPhotos.json) include sources and licences for the references. The [Lompoc](../src/assets/journey/lompoc.webp) image shows plaster returns, deep eaves and clay profiles on a mission building. [Santa Barbara](../src/assets/journey/barbara.webp), [Morro Bay](../src/assets/journey/morro.webp) and [Santa Cruz](../src/assets/journey/cruz.webp) provide context for massing, terrain and the mixture of siding and roof colors. [Pismo](../src/assets/journey/pismo.webp) shows the pier and [San Francisco](../src/assets/journey/sf.webp) shows the skyline. They cannot establish individual street elevations. The prior [urban study](facades.md) and [district storefront study](frontages.md) document the shared graphic and glazing references.

The six street styles, ramp lengths, floor counts for unconfirmed five-metre records, choice of retailers and fine details are artistic estimates. Land-cover code 6 merges industrial and retail uses, so a small shop can occupy a parcel that was formerly always shown as a loading dock. Shop names come from the existing fictional tenant list. The street widths, storefronts, positions of windows and names are unsuitable for navigating or identifying real properties.

## Validation and cost

Run from the project root.

```sh
node lab/roadFronts.mjs
node lab/frontages.mjs
node lab/facades.mjs
node lab/miles.mjs
```

All four checks passed. The first checks both road sides at 50 rotations each, relocated and reordered street rules, sloped sites, motorway exclusions, lettering heights and footprint clearance. It scans the 660 existing sector files using their recorded stations and the road tangent, before runtime reprojection, shoreline filters, grade and reserved-site exclusions. The approximate sample included 7,167 nearby urban candidates and 694 eligible shopfronts. Runtime visibility depends on clearance and the active detail budget.

The listed streets are also tested on flat ground with the near-row budget of 52 detailed buildings including at most 18 signed buildings per sector. The largest tested parcel had 1,732 triangles and the largest sampled sector contributed 29,132 for these detailed street buildings alone. The existing shell and glass batches are reused. Signage adds at most one draw per visible signed sector via the existing district atlas. The planner, data and facade renderer are about 7 kB gzip as source, including code moved from the old generator. Slow-motion checks of streaming transitions and laptop frame times still require full-game verification.

A new region can register different exact street names and place radii in the JSON, select weighted families, and change the commercial mix. Use the same station units and settlement markers as the route book. Keep the original ground and vehicle clearance filters when adding a look.

## Street edges

The frontage lookup also serves the verge renderer. On named non-motorway streets within the radius of a mapped town or on mapped commercial and residential land, the street profile can override a rural chapter. Woodland, field and water exclusions still apply. This gives the town portion of a long agricultural valley a sidewalk without extending it along the whole highway. The Lompoc and Oxnard comparisons cover two separate settlements. At the H Street corner the real cross street, traffic signals and missing infill are still unresolved. The tests relocate the town marker and check both the fringe and a motorway.

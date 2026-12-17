# Highway town sidewalks

The [curb furnishing pass](../src/townWalks.js) uses the same street profile as the [first row of buildings](roadFronts.md). The street builder owns the curb, drainage, lamps and trees. A sunset pennant attaches to an existing lamp, slotted grating sits over an existing tree well, and the clear curb strip can hold a terracotta pot of flowering succulents, bicycle hoop, newspaper dispenser or slatted bin. Cyclists and newspaper purchases are outside this scenery pass.

## Evidence and art

The [2009 Lompoc photograph](benchmarks/photos/lompocStreet.webp) shows high-reaching masts, planting and the scale of curb details against the downtown storefronts. [Ocean Avenue](benchmarks/photos/ocean.webp) and [Third Street](benchmarks/photos/third.webp) show other California streets with planted containers and colourful equipment. The [Santa Cruz approach](benchmarks/photos/cruzRoad.webp) has a different roadside character. The furnishing pass belongs on town sidewalks, away from freeway ramps. See [the photo catalogue](benchmarks/photos.json) for sources and licences.

All five palettes, the sun motif and the mesh recipes are original project art. They require no external images or new runtime assets. Fixture types, colours, sizes and positions are design choices. No street survey established an individual bicycle rack, planter, lamp or civic banner here. Mapped street names and land use come from the existing [California data](../DATA.md).

## Using a different street

* Supply the frontage pack's street style to `townWalk` on each eligible six-metre street slab immediately after `furnishEdge`. Pass the two cross sections, increasing station in metres, the side as −1 or +1, and the street yaw in radians. A positive offset moves to the right of the northbound car. World X points east, Z south, Y up. Reserve side streets, approach roads and existing service pads in the caller.
* The style's `alcove` selects a default palette, and `trade` affects the share of eligible lamps with pennants. An optional `walk` object in the style replaces the palette. Supply `sky`, `sun`, `hill` and `base` as sRGB integers plus a nonempty `items` array of `pot`, `bin`, `rack` or `box`. Repeating an entry increases its share. See the moved one-item street in [the test](townWalks.mjs).
* A local seed for each side of a 24 m block selects at most one ground fixture. Opposite sides vary independently. Curves that squeeze the slab below 4.8 m or expand it beyond 7.4 m omit the fixture. The return value is the ground fixture’s collision disc or null. The banner is overhead, and the grate stays flush with the tree well. No extra state is saved. The exact placement regenerates with the chunk.
* Use both driving directions and a walking view. Compare shade, the visible curb strip, clearance beside the tree, and the intersection opening. Check Lompoc near station 220813, Pismo Beach near 296362 and Mission Street near 600435. The [comparison gallery](benchmarks/README.md) explains how to lock the view and time.

## Validation and cost

Run `node lab/townWalks.mjs` from the project root. The seven 288 m straight fixtures use the local frontage styles at Oxnard, Lompoc, Guadalupe, Pismo Beach, Santa Cruz and two San Francisco streets. Tests translate, rotate and grade the slabs, check every point against the walking strip and validate the lamp/tree spacing. A second run samples 1.5 km windows using the real route, its grade and mapped side arms. With a 6 m intersection clearance and before service or land-use exclusions, 564 potential ground pieces clear the side arms. Their collision discs span 7.112 to 8.139 m from the main road axis. The tree wells begin at 9.44 m. These are model-space checks only.

The pass shares the existing verge batch and adds no material or draw submission. The seven straight fixtures, with both sidewalks fully eligible, added 4,124 to 6,539 triangles per 288 m. The largest individual side of a slab added 279. The source compressed to 3,581 bytes with gzip before bundling. These counts do not predict laptop frame rates.

# A measured stop

Use the same grid for bare earth, streets, paths, a stepped shore and a deck. A town, the adjoining road and the cast stay with the place. A stop can be as small as one building and a garden.

```sh
python3 -m tools.shore.venue survey.json style.json out
```

Use the street tools' Python dependencies, plus SciPy. The two files written to `out` are `venue.json` and `venue.bin`. The manifest carries the ID, model spans, terrain header, SHA-256 of the binary, walls, posts and grounds, seats, entrances and prop instances. The binary contains a packed Land grid, a deflated colour field and a deflated GLB. It carries no scans or photographs. The place supplies the survey, its credit and source dates, all measured profiles and any rights to display names.

## Survey

Local metres, Y up, with plan points [x, z] and spatial points [x, y, z]. Give a stable string `id`, `extent` [west, north, east, south], `water_m` as a height or null, `terrain` and `features`. Terrain has the upper left sample `at`, positive `step`, `rows`, `cols` and a flat array `cm` of heights in centimetres, X first and then Z. A land grid needs at least two points each way and at most 4,194,304 samples. The terrain and extent must cover the foreground. `tests/venue.py` gives small complete examples.

Each feature group is a list. A polygon is one exterior `ring` without a repeated last point. A line is an ordered array of `points`. Use metres throughout.

- `buildings` take an ID, ring, kind and `height_m`. The wall of each side and the floor behind it block bodies. A door clears an opening in a wall. The place supplies any floor or furniture inside.
- `roads` and `trails` take points, kind and `width_m`, optionally surface, lanes and one-way flow. `lots` and `ground` take a ring and kind. `ground_colours` keys in the style select the land tint by cover.
- `trees` take a plan point `at`. Optional survey `crown_xzr` records a plan point and radius for each measured crown. The writer excludes crowns on streets, paths, lots, buildings and reserved paths. The plant collection and regional choice of species belong to the place. Trunks are keyed by species so the runtime can leave out the contacts of plants it cannot draw.
- A `pier` takes a clockwise ring in the mathematical X,Z plane, with level `y`. In the style, `pier.open_edges` lists zero-based sides without a railing. `pier.landings` names those at which to blend the ground into the deck. Optional `ramp` has plan points `from` and `to` and a starting `y`. The deck reaches its declared height at the far end.
- Optional `steps` take `top` and `bottom` spatial points, a riser `count` and `width_m`. A continuous walking slope follows the treads. The grid is locally fitted to the landings.

## Style

Where a level floor cuts across coarse elevation samples, trace its footprint in `level_areas`. Keep the original survey, attribution and a note on how you chose the finished level. A narrow threshold and the foundation of a shop both use the same rule.

```json
{"level_areas": [{"ring": [[6.8,-16.2],[12.8,-15.7],[12.6,-11.6],[6.4,-12]], "height": 2.26, "blend": 3.0, "limit": 0.4}]}
```

The XZ ring must be a simple polygon inside the grid. All dimensions are in metres. The absolute `height` uses the survey datum. All four corners of each cell touching the footprint are levelled, including cells on a boundary. From these samples a smooth interpolation returns to the survey over the positive `blend` distance. Choose a blend wider than a grid cell for a gradual change. `limit` bounds the largest permitted change to any sample, before the ordinary height encoding. If the limit is exceeded, check the elevations and the footprint.

Keep the whole blend clear of other work. The writer rejects overlaps with another level area or blend, a stair, deck, pier approach or water. A height which rounds down to the waterline also fails. The original `terrain.cm` stays unchanged. The baked land, its paving, props, walkers and tyres read one height grid. New floor geometry and separate collision planes are unnecessary.

The build uses the street grader’s cell selection and the existing SciPy distance transform. Only opted-in sites need two boolean masks, one byte per grid node each, plus temporary arrays for the deck if present and the local bounding box of each level area and its blend. There are no new files, surfaces or runtime passes.

If a height grid fills open water with a flat measured surface, give `flat_water_m` in the style. This is the fill value of the survey, which can differ from the world's `water_m`. The writer follows matching cells from the edge of the grid, within half a centimetre, via shared edges. It keeps disconnected inland flats at their original height. Use this only for a known survey fill value.

Wet cells drop at least `fall` metres per metre from shore to a depth of `depth` metres, defaulting to 0.18 and 9 m. If the source is deeper, that depth stays. This is an inferred bed for visible water, wave response and the walking boundary. It has no navigational value.

`buildings.details` gives overrides by ID. A wall takes a finish, roof finish, optional `windows`, `eave` and `sills`, and window bay width. A four-sided building can have a pitched `gable` of a given rise. A `door` takes `at` and `width`. The selected centre is projected onto the closest actual wall. A separate `light` can supply a tapered tower with a hall, gallery, rail and lantern bands. Place-specific profiles stay outside the writer.

Each entry in `seats` has a plan point `at`, a direction `face`, an approach point and optional `style` for the shared Bench. For `table`, also give `cup` and `food` as [right, forward, height of centre above top] measured from the seat. `rise` measures from the bench slats to the top. Reject placements too close to an edge. Use `markings` [records with at, nose, width] for stall lines, `fences` for barriers, and `keep_clear` for paths the plant writer must preserve.

The writer uses the existing street Slope and kerbside Mesh tools, Shapely for clipping and the shared terrain encoding. The runtime uses Godot GLTFDocument and the existing Atum Land, Sea, Grove and prop builders. Only the site geometry is new. Buildings are simple shells with exterior detail. Footings support one land level and an overlaid platform, with no public underpass under that platform. A flat measured water surface is deepened at a configurable rate in the wet region. This gives the water shader a bed without claiming a bathymetric survey.

Run `python3 tests/venue.py /tmp/venue-example` followed by `godot --headless --path . --quit-after 600 --script tests/anka_venue.gd -- /tmp/venue-example`. The fixtures include an inland stair beside a garden and an open platform over water, checked by feet and wheels. Cost and runtime instructions are in the [shore module](../../addons/anka_world/shore/README.md).

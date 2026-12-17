# Town side streets along the coast road

The [street bake](../geodata/townStreets.py) extracts cross streets from OpenStreetMap and places them in Wanderlust's existing highway frame. The [portable pack](../src/data/townStreets.json) contains 191 candidate junctions along 20 named main streets, with 101 two-arm and 90 single-arm records. Each arm describes a street leading away from the highway. These 292 branches cover only the first 22 to 80 m of each side street. A single arm means the bake found one qualifying side street. The real junction may have more.

The [runtime](../src/townNetwork.js) also reserves space for roadside services and lookouts. The initial placement admits 185 junctions and 283 arms. Do not use the raw candidate count as a count of intersections rendered or controlled by traffic lights. The pack takes 44,205 bytes on disk, about 8.4 kB gzip. It loads locally and requires no map service while playing.

## Worked locations

| Route station in m | Main street | Mapped side streets |
| ---: | --- | --- |
| 75,228.36 | North Oxnard Boulevard, Oxnard | West Robert Avenue |
| 220,813.44 | East Ocean Avenue turning north onto North H Street, Lompoc | West Ocean Avenue and South H Street |
| 270,658.73 | Guadalupe Street, Guadalupe | 10th Street |
| 296,374.89 | Dolliver Street, Pismo Beach | San Luis Avenue |
| 600,378.06 | Mission Street, Santa Cruz | Otis Street |
| 714,989.46 | 19th Avenue, San Francisco | Rivera Street |

Lompoc illustrates the distinction between a mapped junction and a smooth steering path. The mapped route turns at the northeast corner of a divided intersection. The anchor is X −180,298.40 m and Z −69,554.40 m, near 34.639023°, −120.457849°. The game rounds the driving line inside that corner. The [June 2009 photograph](benchmarks/highwayPhotos.md) shows a narrow median and traffic signals. The tagged camera position is about 20 m from the anchor. Neither that photograph nor a map line establishes exact lane widths. The road name changes in the roadbook about 11 m beyond the anchor because road names use 48 m sampling.

## Inputs and limits

The California derivative uses 42 OpenFreeMap vector tiles at zoom 14 from edition `20261122_124456_pt`, © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [OpenFreeMap](https://openfreemap.org/) and [OpenMapTiles](https://openmaptiles.org/), under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The request template is in [get.py](../geodata/get.py). Use the same snapshot as the [roadbook](../geodata/roadbook.py). The [frontage rules](../src/builder/roadFronts.json) hold the names selected for this survey.

* The script calls [registeredRoute](registeredRoute.mjs) to match the geographic route in Web Mercator. It removes the registration offsets when interpolating the physical world anchor. This leaves saved station distances unchanged.
* The script matches ground-level roads to the name layer using nearby geometry. It excludes motorway classes, marked ramps, bridges, tunnels, nonzero layers and roads marked private or inaccessible. Geometry must touch a named road within 1.5 tile units and lie within 24 m of its game counterpart. Merged geometry may continue through an intersection without a vertex. A missing bridge tag or a simplified curve can still give a false match.
* Split carriageways share a single anchor. Contacts within 31 station metres are grouped. A nearby sharp turn uses the existing route vertex. Through routes and nearly parallel branches are filtered by direction. Intersections with more than two qualifying extra directions are skipped. Where two retained junctions would be closer than 39 m in the route frame, the bake prefers the one with more qualifying arms.
* Angles are radians measured outward from the junction. In metres, positive X points east and positive Z points south. An arm of yaw a follows [−sin(a), −cos(a)] in X,Z. The chord to a point about 22 m down the mapped road supplies the bearing. A straight stub omits any later curves. Each arm has its own name. The top-level cross name is a short default.
* Road class supplies illustrative widths from 8.4 to 15.2 m. Parallel one-way streets with a lateral spread over 6 m can suggest a median. Nineteen arms use this estimate. The road surface, curb details, signal timing, lane allocations, pedestrian paths and legal access need separate evidence. This is scenery data for a game.

## Rebuild and transfer

Add mapped street names to the frontage rules for a new corridor and supply its roadbook, alignment and geographic tie. Preserve the existing station and yaw conventions. Use Node with JSON import attributes and Python with [the project dependencies](../geodata/requirements.txt). Run from the repository root.

```sh
cd geodata
python townStreets.py --check
# To regenerate after a deliberate change to the geography or rules
python townStreets.py
cd ..
node lab/townStreets.mjs
```

The Python check reorders candidates and moves a synthetic through-crossing to two different route headings. It compares the generated pack against the repository copy. The [Node test](townStreets.mjs) checks every world anchor against the independent unsmoothed alignment, the six worked examples, branch divergence, dimensions and station spacing. It translates and reorders the pack and rejects bad orientations, duplicate IDs and misplaced anchors. The smallest sampled centerline distance from the route was 13.47 m at 20 m intervals along side streets. That check concerns alignment only. Look separately for buildings, sidewalk furniture, service entrances and terrain contact in the playable scene.

The pack SHA-256 is `104a5d38f9b1d2c83ad6085c4479144ce4f9c062a36a52e2f1bcecd80a0eb59f`.

## Reading a junction on the map

Both the heading-up drive map and north-up travel map call [the town map layer](../src/townChart.js). A 256 m world grid indexes the same accepted junctions and footprint rings used by the game, independent of camera streaming. The query includes each arm's reach and the lot extent, so a viewport near the end of a side street can include the road even if its parent junction is off-screen. The sector overlay suppresses older building rectangles displaced by those shapes. Its cache uses weak references so an unloaded sector can be reclaimed.

The map omits branch strokes below 0.065 logical pixels per metre and supplemental footprints below 0.32. A street name requires at least 58 pixels of road, clear space and separation from the player. When the player walks or drives down a street beyond the intersection apron, a dotted blue line leads back along that arm. The street readout switches to the local name and the travel map’s fit includes the player's position. This cue does not create a new navigation destination. The travel map uses the route's existing shoreline-distance samples when zoomed into the corridor. Distant coastline and water behind the one-kilometre survey limit remain generalized.

Run `node lab/townChart.mjs` for the local and travel selections, reordered and moved grids, endpoint-only visibility, building replacement, the Lompoc branch cue, canvas transform balance and overview suppression.

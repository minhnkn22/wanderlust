# Highway 1 · San Simeon and southern Big Sur

The first local route patch replaces the old TIGER alignment from station 391,936.107 m through 396,490.529 m. Each end is an exact original vertex. The route still ends at 727,158.402 m in the save system. The replacement covers 4,631.782 ground metres over 4,554.422 original station metres. A metre displayed by navigation in this patch corresponds to about 1.017 metres of path. Existing saved locations outside the replaced interval retain their old station values.

The southern Big Sur patch covers stations 421,189.916 to 423,199.983 m. Its ground distance is 2,011.446 m over 2,010.067 original station metres. It rejoins the old route 244 m before the next service pad. Both patches together span 6,643.228 ground metres.

## Evidence and limits

At San Simeon the reference comes from two connected Highway 1 line fragments in OpenFreeMap's z14 transportation_name layer. The generator follows increasing station, joins sub-1.6 m tile seams, samples at 2 m, smooths the map line with a 22 m Gaussian standard deviation, ties its ends to the base route and exports 155 nodes at roughly 30 m intervals. The coast attribute measures distance to the ocean polygons with a 175 m transition from the base values. The new road elevation samples use the same public DEM and smoothing as the wider route. The profile blends back over 350 m at each end before the existing slope limiter runs. The steepest measured in-game grade is 6.57%.

| Distance to mapped centreline sampled every 4 m | Median | 95th percentile | Maximum |
| --- | ---: | ---: | ---: |
| San Simeon original | 82.676 m | 147.495 m | 149.725 m |
| San Simeon replacement | 0.172 m | 1.296 m | 2.418 m |
| Big Sur original | 3.018 m | 56.367 m | 66.952 m |
| Big Sur replacement | 0.177 m | 1.305 m | 2.415 m |

At the mapped Mud Creek crossing near 35.864°N, 121.431°W the Big Sur patch uses three map fragments and 135 resampled nodes with 15 m smoothing and spacing to follow tighter bends. The largest turn between successive segments is 10.4°. We retained the local highland road profile with a 6.33% maximum grade. The z13 DEM descends to 16.7 m at station 422,620 then reaches 87 m only 480 m later. A road following this terrain literally would climb at nearly 15% on average. The existing corridor terrain places the road on a graded embankment, up to 46.8 m above the interpolated ground at sampled nodes. The exact elevation and shape of that fill still need independent evidence.

These numbers measure agreement with the source used to fit the shape. Survey accuracy, the absolute map datum and the height of the paved surface are unverified. The game rounds corners again during driving. The original terrain and imagery tiles cover the new alignment. The precomputed horizon and other location products retain their original sampling unless regenerated separately. Authoring another segment requires a reviewed unbranched map reference, endpoint choice, terrain coverage and checks for nearby game objects.

## Reproduce

From geodata, run `python refine.py` after the coastal survey with the existing map dependencies, NumPy, SciPy, Pillow and Shapely 2 installed. The output is src/data/refined.json, 13,691 bytes, SHA-256 `a9829df0a116adad54ab8c9c7f44953691affb30857da8d8eb8295ee4767c714`. No runtime network access or new draw pass is required.

* Road and water geometry © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via [OpenFreeMap](https://openfreemap.org/) and [OpenMapTiles](https://openmaptiles.org/), snapshot 20261122_124456_pt. The derived database is offered under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Nodes contain east and south coordinates in metres, coastal distance in metres, and original route station in metres.
* San Simeon elevation uses the existing z12 [AWS Terrain Tiles](https://registry.opendata.aws/terrain-tiles/) Terrarium cache. Heights are in half metres at 40 m station intervals. The separate Big Sur profile uses the existing z13 data at 20 m station intervals. Roads use the same elevation model for gameplay and rendering.
* `node lab/alignment.mjs` verifies both patches, the highland terrain apron, the level service pad and moved, adjacent, reversed-order or invalid fixtures. `node lab/miles.mjs` checks the coastal survey.
* `node lab/cruise.mjs --refined` checks the in-game projection and drives both directions with 85 mph and 155 mph targets in empty and heavy traffic respectively. This exercises the live controller with drawing and collision response skipped. Target speeds are upper limits.

The first check covered 13,755 projection queries between 391,500 and 397,000 m. Maximum station or lateral error was 3.4 cm, with no wrong-side results. Four 5.5 km controller passes reported zero traffic overlaps and zero blocked positions. Peak speeds in the high-target passes were around 119–124 mph.

The Big Sur check covered 6,255 projection queries from station 421,000 to 423,500 m. Maximum error was 4.0 cm with no wrong-side results. Four more 2.5 km passes recorded zero overlaps and zero blocked positions. The controller limited speed to 55 mph on this winding road. Minimum computed side clearance was 1.37 m. Across both test sections the checks exercised 20,010 projection queries and 32 km of simulated driving.

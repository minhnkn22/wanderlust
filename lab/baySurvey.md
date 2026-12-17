# Monterey and Pacific Grove

The [drive survey](../src/builder/bayRoad.json) follows a branch of Highway 1 near the Highway 68 interchange through Monterey to Pacific Grove. The 11,031 m line includes a connecting ramp, Munras Avenue, Alvarado Street, Del Monte Avenue, Pacific Street, Lighthouse Avenue, Foam Street, Reeside Avenue, Cannery Row, David Avenue, a short link on Wave Street and Ocean View Boulevard. It ends near the junction with Lighthouse Avenue, on the ocean side of Point Piños. Distances here precede the driving controller’s corner rounding.

## Data and licence

Roads, points of interest, building outlines, shorelines, beaches and rock patches come from © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via [OpenFreeMap](https://tiles.openfreemap.org/planet/20261122_124456_pt/14/2644/6399.pbf), [OpenMapTiles](https://openmaptiles.org/) schema, edition 20261122_124456_pt. The road and [ground mesh database](../src/builder/bayCap.json) are available under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Retain attribution and make the derived data available when redistributing.

Road grades and landmark elevations come from the public-domain [USGS 3D Elevation Program](https://www.usgs.gov/3d-elevation-program), CA_AZ_FEMA_R9_Lidar_2017_D18, one-metre bare earth. The two tiles are [x59y405](https://www.sciencebase.gov/catalog/item/60d16fe7d34e86b938ac0ef0) and [x59y406](https://www.sciencebase.gov/catalog/item/60d16fe5d34e86b938ac0ee7). Direct raster URLs and UTM windows are in the [compiler](../geodata/baySurvey.py). The source years differ. Conditions, access and shoreline shape can change.

## Rebuilding the survey

Use the [West Cliff prerequisites](cliffSurvey.md). Cache new map tiles and three-dimensional survey data outside the repository. From the project root run the following commands.

```sh
cd geodata
BAY_CACHE=../../scratch/monterey python baySurvey.py
python bayCap.py
sha256sum ../src/builder/bay{Road,Cap}.json
```

| Pack | Bytes | SHA-256 |
| --- | ---: | --- |
| bayRoad.json | 52,927 | ac4be637a3b390aefe58bc64743e50bbe18737f839ddf182df14c52747ac3e7c |
| bayCap.json | 965,333 | da5bbe53527ee253f293d20a1c1b2b16ae56aec8060cbee6be4b7344291eff20 |

* **Coordinates.** The [shared frame](../src/builder/bayFrame.json) uses the highway anchor at station 529086.222698 m. At zoom 14, offset by 4096 units per tile from tile 2643/6401, subtract the local tile origin in the frame and multiply by 0.4795734056 m per unit. X increases east and Z south. The source list spans 13 tiles. The decimal places preserve seams across layers.
* **Access.** The first three controls are the game’s highway turn. About 1.2 km of approach combines an authored slip road, an offset parallel to the real ramp and a connection to Munras. This leaves clearance for the existing highway. After that, mapped lines from the transportation_name layer connect at shared vertices or short fitted joins. A single line represents divided carriageways and both game directions. The 52 inland street mouths are visual cues. Use the [gameplay pack](../src/builder/bayStops.json) to place stops. Turn permissions, parking, sidewalks and widths are estimates.
* **Positioning.** The aquarium uses its mapped point of interest. Point Piños Light uses the building footprint near the [published tower coordinates](https://en.wikipedia.org/wiki/Point_Pinos_Lighthouse). The reservation label is about 64 m from the lighthouse. The park, inland turn and outer end of Lovers Point have separate pins. The park and tower use different scales of detail from the general hillside terrain.
* **Shore.** The 1,298 vertices trace 13.33 km of the mainland water edge east to west and then south around the cape. There are 18 beach polygons and 23 exposed rock polygons over 8 m² within 110 m of this line. The ocean lies to the right on the outward drive. To classify land, join the shoreline to the artificial inland boundary in `closure`. Never render the closure as a beach. The exact trace reflects the generalized water polygon, including harbor edges. The data do not specify wave periods, tides or the shape of submerged rocks.
* **Elevation.** The compiler converts Web Mercator to NAD83 UTM zone 10N and samples the median of a 3 × 3 pixel window. All 5,517 samples along the road fell between 1 and 200 m. A Gaussian filter with a roughly 9 m standard deviation reduces noise. A straight grade across the first 105 m avoids following ground beneath the interchange. The 256 retained street controls range from 5.01 to 172.53 m. The lighthouse and aquarium control points sample at 18.70 and 4.74 m. Terrain between roads extends nearby grades. The source DEM does not establish building heights or interior floors.
* **Terrain mesh.** The [land compiler](../geodata/bayCap.py) uses West Cliff’s centreline and shoulder samples at roughly five-metre spacing. It adds a 40 m grid and denser patches by the lighthouse, aquarium and Lovers Point Park. Delaunay triangles cover the interior. Constrained triangulation fills the concave perimeter. The game supplies vertical positions and blends the highway grade.

## Checks and limits

The generator checks a simple road and shoreline, complete enclosure of the route, valid sand and rock polygons, and side street placement. The smallest centreline-to-shore distance is 14.64 m. From station 1,200 m onward, linear interpolation of exported heights at five-metre intervals differs from the source ground samples by a mean of 0.23 m, a 95th percentile of 1.00 m and a maximum of 2.56 m. These numbers measure the compression of one survey into road elevations before runtime adjustments.

The mesh contains 19,279 vertices and 36,677 upward triangles over 16.52 km². The compiler checks full coverage, no overlap, preservation of every coastal vertex, nonzero triangle areas and valid indices. Two transformed fixtures exercise a separate cove in opposite orientations. Both data packs rebuilt byte-identically in the tested toolchain. Full-game lighting, performance and collision behavior require browser checks.

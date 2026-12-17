# West Cliff Drive and its approach

This survey follows California Street from Laurel Street to Bay Street, turns toward the ocean, and meets West Cliff Drive. The coastal line starts on Beach Street near the Wharf plaza, passes Lighthouse Point and Mitchell’s Cove and ends by Swanton Boulevard at Natural Bridges State Beach. The approach joins at Bay Street. A drive from Laurel therefore covers only part of the Beach Street end of the coastal line.

## Source records and reuse

The [road and shore](../src/builder/westCliff.json) and the [approach](../src/builder/cliffLink.json) use [OpenFreeMap](https://tiles.openfreemap.org/planet/20261122_124456_pt/14/2638/6379.pbf) vector tiles, © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The [land mesh coordinates and indices](../src/builder/cliffCap.json) derive from the same database. The three derived databases are offered under ODbL 1.0. Retain attribution and make the derived databases available on distribution. The geometry scripts run locally. No player needs a map API key.

The road profile and sea stack cap use United States Geological Survey [3DEP one-metre DEM](https://www.usgs.gov/3d-elevation-program), Santa Cruz County 2020 project, tiles [x58y410](https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/1m/Projects/CA_SantaCruzCounty_2020_A20/TIFF/USGS_1M_10_x58y410_CA_SantaCruzCounty_2020_A20.tif) and [x58y409](https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/1m/Projects/CA_SantaCruzCounty_2020_A20/TIFF/USGS_1M_10_x58y409_CA_SantaCruzCounty_2020_A20.tif). USGS bare-earth data are public domain. The 2020 survey predates subsequent storm damage, road repairs and shoreline retreat. This game does not establish current driving permissions, directions, closures or ocean conditions.

The bake reuses the project's [tile reader](../geodata/get.py), [Santa Cruz Wharf frame](cruzWaterfront.md), [USGS windowing method](bluffs.md) and existing scientific geometry tools. SciPy and Shapely handle the offline triangulation. There is no new runtime dependency.

## Rebuild

From the project root, use the [geodata packages](../geodata/requirements.txt), GDAL with /vsicurl/, SciPy and pyproj. The measured build used Shapely 2.2.0 with GEOS 3.14.1, NumPy 2.5.5, SciPy 1.18.1 and pyproj 3.8.0. The cache argument holds three small windows of the original surveys. Start a fresh cache when changing windows or source rasters.

```sh
cd geodata
python cliffRoute.py ../../scratch/WestCliffDEM
python cliffCap.py
sha256sum ../src/builder/{westCliff,cliffLink,cliffCap}.json
```

| Pack | Bytes before compression | SHA-256 |
| --- | ---: | --- |
| westCliff.json | 21,960 | 22b4e2c7a0da3dcc3b44db3b6ac825e4888612d324ddb631c17e7f899cdf8b46 |
| cliffLink.json | 644 | acf28e9c70e4278c538d820c1b59472daa0ee900f2c180dec2496c9294493c15 |
| cliffCap.json | 738,883 | b86872c028c8b47f9e8f5d914a392a05618ba2567287fc4c4634e90e38b60821 |

## What the numbers mean

* The [survey script](../geodata/cliffRoute.py) reads zoom 14 columns 2636–2638 in rows 6379 and 6380 as needed, plus 2638/6378. Each tile spans 4096 units. Relative to tile 2638/6379, subtract (233, −345) and multiply by 0.477148585 to obtain local metres east and south from the game's cruz-30 anchor. Decimal coordinates retain interpolation precision. They do not establish centimetre ground accuracy.
* The transportation_name layer gives 166 points along 4,248.83 m of coastal road and 23 points along a 1,646.73 m approach before corner smoothing. Beach Street is cut back at its eastern end for plaza clearance. The fork follows one mapped carriageway. At Bay Street both lines share the point (831.19, 853.14) at 15.72 m elevation. The existing California Street block overlaps the first 179 m, so the new connector hands off by cruz-29 and the game blends out the existing block elevation offset. Lane widths, corner rounding and directional access are game choices.
* At nominal two-metre intervals the bake projects the source map coordinates from Web Mercator to NAD83 UTM zone 10N, reads a three-by-three pixel median and smooths longitudinally with a Gaussian kernel of roughly nine metres standard deviation. All road samples fall within the validation range. The files retain elevations only at street control points. The coastal line spans 7.45–16.42 m and the approach 15.72–20.34 m. Grades between widely spaced points are inferred. The game extends grades onto surrounding terrain. Only the sampled road and sea stack use the local 1 m DEM here.
* Twenty-four named side streets approach within about 1.4 m of the road. Angles use Three.js yaw from −Z toward the side street, averaging the arms of divided streets. Manor Avenue and Monterey Street share a junction. These data locate street mouths. They do not describe the full neighborhood traffic network.
* The water polygons yield 454 points and 6,430.48 m of shoreline following the coves. The load uses 13 nearby beach rings from landcover, each over 100 m². The mapped cliff ring at Natural Bridges yields a 27.63 × 13.31 m oriented bounding rectangle, with local X along the long axis. Its centre samples at 10.29 m elevation. A narrow connection to shore in the generalized water polygon was removed to separate the stack. The arch opening, tide and cliff faces are interpretations.
* The Santa Cruz Surfing Museum, Lighthouse Field, Steamer Lane surf area, Cowell’s surf area, Whale Point and the Natural Bridges viewpoint use mapped points of interest. The surfer statue is an estimate based on the lookout. The Mitchell’s Cove surf midpoint is an authored animation anchor. These positions are not forecasts of breaking waves.
* The [land triangulator](../geodata/cliffCap.py) clips the coast at local X from −2500 to 956 m and Z from 610 m south, keeping X at or below 940 m north of Z 800 m to clear the plaza. It adds samples around the roads every 5 m at offsets −10, 0 and 10 m, then a 20 m grid. The first Delaunay pass rejects faces outside the polygon. Constrained triangulation fills the remaining concave edges. The cap stores X and Z only. Heights come from the runtime ground sampler.

## Checks

The survey validates a single approach connection, a simple road, a simple coastline and over 10 m minimum separation between the raw centreline and the water trace. The minimum observed gap is 10.38 m. The mesh contains 15,540 vertices and 30,253 upward faces covering 4,807,774 m². Checks require complete, nonoverlapping coverage, positive triangle areas, preservation of the interior coast vertices and use of every index. Two separate synthetic shore layouts with different extents, turns and grid spacings also passed the mesh checks. Vertex counts describe the baked surface. They do not predict a browser frame rate.

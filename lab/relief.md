# Creek bridges and bare-earth surveys

Bixby Creek and Rocky Creek are the first two sites using the same local terrain importer. The existing highway, station distances, passing lanes, bridge footprints and saved positions remain authoritative. The ground drops away beneath each bridge. The road and lookout still need local fill near the abutments. Walking uses the same triangles seen by the player.

## Sources and reproducibility

* [USGS 3DEP](https://www.sciencebase.gov/catalog/item/60d16febd34e86b938ac0f07), one-metre bare-earth DEM tile USGS_1M_10_x59y403_CA_AZ_FEMA_R9_Lidar_2017_D18, published 19 June 2021. The public-domain USGS product uses NAD83 / UTM zone 10N (EPSG 26910), elevations in metres. Credit the U.S. Geological Survey. The builder reads just the relevant window by range request. The source TIFF stays outside the game.
* [USGS National Map Imagery](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer), zoom 16, tile columns 10575–10576, rows 25648–25652. Each output sample holds five bits of brightness and three of relative green, used to blend rock, sand and scrub. No aerial photograph is used as a facade, a backdrop or a source of permanent shadows. Sun, shadow, image date, water and road markings can still bias the classification. See [the project source register](../DATA.md) for source terms and the CC0 detail materials.
* The [Bixby Creek Bridge photograph by Diliff](https://commons.wikimedia.org/wiki/File:Bixby_Creek_Bridge%2C_California%2C_USA_-_May_2013.jpg) in the journey guide shows the pale beach, steeper western rock exposures and greener canyon. It informed the review and material choices. The relief data comes from the USGS surveys.

From geodata, use the corridor Python environment plus SciPy, pyproj, Pillow and NumPy. The importer uses curl and GDAL with HTTPS support. Use a separate cache directory for each source or acquisition window. With GDAL 3.10.3 the commands are

```sh
python relief.py /tmp/creek-survey
python relief_qa.py /tmp/creek-survey
cd ..
node lab/relief.mjs
node lab/alignment.mjs
node lab/corridors.mjs
MILES=arch,arcBluff,road,504902 node lab/north.mjs
```

The source URLs, native crop bounds, local datum and water levels are in [the builder input](../src/builder/relief.json). After local still-water adjustment the cropped DEM float32 little-endian sample SHA-256 was `c70a272dee573ccdc96e8e772547bbc0af9ade4dccafb797d2545416530c183b`. Running `sha256sum 16-*.jpg | sha256sum` in the clean cache gave `3be078a2ed36e2a4bef34a57ee55ecc137bd09af758c0b06fb535b69a7c7ba9b`. Generated src/data/relief.json SHA-256 was `79bbe8e9b7c67d55a178f8ba0b9d34d83120bfd7a4a75c87b3f1c3388b9b0bbc`. Live imagery can change over time.

## Placement, cost and limitations

The importer projects via geodata/alignment.py into the existing X-east, Z-south world. Place each origin on a 160 m boundary. Cells give the number of tiles along X and Z. The four detail indices bound a rectangle in local tile coordinates, including the minimum and excluding the maximum. Add a new site within the same acquisition by editing the builder data and regenerating. Overlapping sites are rejected. For a different region supply its carrier alignment, datum, source crop and water rules, then check the surveyed elevations and road ties before placing supports.

* The exported grid has 2.5 m spacing and 0.125 m vertical increments. Its 40 m border blends into the previous 20 m elevation samples. The visual mesh uses 2.5 m spacing in the central 12 Bixby and nine Rocky tiles, retaining the 5 m grid outside. The finer edge is aligned to each neighbouring contact triangle. Each refined tile adds 6,144 triangles to its former 2,048, with no additional ground draw or texture sampler. The map occupies 238,301 bytes as JSON and 445,638 bytes of decoded samples. No network or WebGL dependency is needed for the terrain query.
* The original survey has two hydro-flattened ocean levels. The imported pack lowers these flat cells and offshore no-data to −4 m and uses a nominal 0.61 m vertical tie for the terrain. The seabed is artificial. No bathymetry, current waterline or exact tidal datum is claimed. In particular this is a single-valued elevation field, so it cannot reproduce undercut cliffs, a hollow sea arch or overhangs.
* At stations 503,800 m and 504,902 m, the modelled road is 80.15 m and 39.89 m above the respective local bare-earth surface. These are game checks at the existing alignment, not measured bridge clearances or survey validation. The alignment still simplifies bends, and its offsets matter on steep cliffs. Compare the rendered road, opposite hillside, lookout apron and ocean against the reference from several angles.
* The CPU test compares all 148,546 samples to a reordered pack, checks a relocated fixture and rejects invalid coverage. It also checks both crossing depths, the approach grade and 8,346 contact points along mixed-resolution edges. These tests cannot establish a particular device frame rate.

## How much of the source relief survives sampling?

The source comparison uses a 5 m lattice offset 1.25 m from each mesh axis. It samples the centre diagonal of each selected 2.5 m ground cell, excluding water, heights at or below 1 m and the outer blend. The prior estimate is the bilinear 20 m corridor grid. The new estimate is the finer triangle surface before road and lookout grading. Both are compared against the same reprojected one-metre USGS raster.

| Local survey | Points | Prior mean absolute difference | New mean absolute difference | New 95th percentile |
| --- | ---: | ---: | ---: | ---: |
| Bixby Creek | 8,185 | 2.609 m | 0.139 m | 0.470 m |
| Rocky Creek | 5,348 | 2.250 m | 0.122 m | 0.399 m |

These numbers describe the loss of detail when sampling the source raster. They cannot measure errors already in that raster, registration to the road, or how closely the scene matches a photograph.

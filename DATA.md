# California geography

## Measured approaches on the through drive

Map services and data available from U.S. Geological Survey, National Geospatial Program. The [terrain catalogue](places/bixby/sources/through/relief/record.json) records the 3DEP bare-earth requests, source hashes, vertical offsets, sampling intervals and compact grids for 20 coastal locations. The [imagery catalogue](places/bixby/sources/through/imagery.json) supplies surface colours. These are [public-domain National Map data](https://www.usgs.gov/faqs/what-are-terms-uselicensing-map-services-and-data-national-map). The insets are estimates of ground near the highway. They do not establish the height of a bridge above a creek.

© OpenStreetMap contributors. The [lane and crossing record](places/bixby/sources/through/lane_counts.json), its [way geometry and tags](places/bixby/sources/through/lane_ways.bin) and the resulting geographic database are available under [ODbL 1.0](https://www.openstreetmap.org/copyright). The source is a zlib-compressed JSON object. `sources` gives the Overpass queries, response hashes and dates. `ways` maps each way ID to its geographic points and the subset of highway tags used by the converter. The [conversion notes](places/bixby/sources/through/README.md) distinguish measured data, fits, estimates and invented stops.

## San Francisco western waterfront

The existing San Francisco district and OpenFreeMap vector tiles use [OpenStreetMap contributors’ data](https://www.openstreetmap.org/copyright) under the ODbL. In district metres, X increases inland and Z increases westward along Jefferson Street. The mapped Wharf marker is near (−1, −41), Crab Station near (−24, −97), the Hyde turnaround at (54, 382), Ghirardelli Square near (159, 551), the Original Ice Cream & Chocolate Shop near (180, 496) and Fort Point near (−1098, 5154). These are local map anchors. The game shifts the service windows to (−23, −78) and (154, 515), opens the square for pedestrians and offsets the fort under the approach. The graph supplies the street connections. Boat berths, decor, play spaces and the parking spot are authored approximations.

* [Fisherman’s Wharf](https://en.wikipedia.org/wiki/Fisherman%27s_Wharf,_San_Francisco) informed the ship’s wheel and local crab dishes. The Crab Pot and Golden Square are fictional counters. Prices, opening hours, recipes and staff are gameplay choices.
* [SFMTA cable cars](https://www.sfmta.com/getting-around/muni/cable-cars) and the existing Hyde Street photograph informed the car and reversal at the terminus. The activity covers the turntable only.
* [Ghirardelli Square history](https://www.ghirardellisq.com/history) informed reuse of the brick factory. The roof lettering, fountain, shopfronts and proportions are original interpretations.
* [Fort Point National Historic Site](https://www.nps.gov/fopo/learn/historyculture/index.htm) informed the relationship of the fort to the bridge. The fort is an exterior model.
* The gallery reuses the existing licensed derivatives credited below. The square photograph by Towerman86 is CC BY 3.0. The cable car photograph by Pi.1415926535 and bridge photograph by Frank Schulenburg are CC BY-SA 4.0. No additional photos, third-party meshes or live map requests ship with this outing.

## Monterey and Pacific Grove

The [branch road and shoreline](geo/bayRoad.json), [park paths](geo/bayPark.json), [local frame](geo/bayFrame.json), [land mesh](geo/bayCap.json), [building outlines](geo/bayHouses.json), [points of interest and trails](geo/bayStops.json) and [landmark controls](geo/bayFootprint.js) use © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via [OpenFreeMap](https://openfreemap.org/) and [OpenMapTiles](https://openmaptiles.org/). The derived geographic database, including the bayCoast, bayRim, bayTrees, bayLife and bayMarkings packs, is provided under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) in the accompanying geo folder. OpenFreeMap planet edition 20261122_124456_pt. Local values are east and south in metres relative to the highway tie.

The road profile, nearshore terrain samples and beacon height use [USGS 3DEP](https://www.usgs.gov/3d-elevation-program) public domain bare earth, California/Arizona FEMA Region 9 2017, tiles x59y405 and x59y406. [USGS The National Map](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer) aerial imagery guided tree placement. The game includes inferred trees and original art. See [the survey](lab/baySurvey.md) and [evidence](lab/monterey.md) for production details and limitations. All scenes are interpretations for a game. References to real places imply no affiliation.

## West Cliff Drive, Santa Cruz

The [road and shoreline](geo/westCliff.json), [California and Bay street approach](geo/cliffLink.json), [land surface](geo/cliffCap.json), [building outlines](geo/cliffHouses.json) and [museum plan and footpaths](geo/cliffFootprint.js) use data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), via [OpenFreeMap](https://openfreemap.org/) and [OpenMapTiles](https://openmaptiles.org/), zoom 14 edition 20261122_124456_pt. These derived geographic data are available under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The linked files use local metres from Laurel and California streets. We joined tile edges, simplified outlines, filtered buildings for clearance and triangulated the land.

Road elevations and the Natural Bridges stack height use public-domain [USGS 3DEP](https://www.usgs.gov/3d-elevation-program) one-metre terrain data from Santa Cruz County 2020, tiles x58y409 and x58y410. [USGS National Map imagery](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer) guided estimates of tree cover. The game uses original interpretations of exteriors, vegetation, surf and wildlife. The [survey notes](lab/cliffSurvey.md) identify both rasters and explain how we estimated grades. The [building](lab/cliffHouses.md), [lighthouse](lab/cliffLight.md) and [shore](lab/cliffCoast.md) studies link the reference photographs. The survey predates later storms and repairs.

## Town crossings, buildings and businesses

The road junctions in src/data/townStreets.json, local streets in src/data/blockNetwork.json and business category hints in src/data/townTenants.json derive from © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via [OpenFreeMap](https://openfreemap.org/) and [OpenMapTiles](https://openmaptiles.org/), zoom 14 edition 20261122_124456_pt. All three derived datasets are available under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) in the Coastal data download. The [crossing recipe](lab/townStreets.md) locates side streets against the registered route, clips their lengths and estimates widths. The [local network recipe](lab/blockNetwork.md) connects selected arms through nearby blocks. Street widths, permitted turns, grades, planting, lighting, parking and signals are game interpretations. The [business recipe](lab/townLots.md) associates mapped points of interest with a nearby building. Signs use original identities. A category or location does not establish current occupancy.

The exterior rings and available height estimates for Oxnard, Lompoc, Guadalupe, Pismo Beach and Santa Cruz in src/data/townLots.json derive from Microsoft's [Global ML Building Footprints](https://github.com/microsoft/GlobalMLBuildingFootprints), United States release directory 2026-02-03, under [CDLA Permissive 2.0](https://cdla.dev/permissive-2-0/). The [source manifest](geodata/townLots.json) identifies the four quadkeys, URLs and checksums. The game simplifies aerial estimates, aligns them with the road, filters for clearances and supplies its own architectural details. The full agreement follows at the end of these credits.

## Pacific ranges and roadside detail

The distant landscape uses [Mapzen Terrain Tiles on AWS](https://registry.opendata.aws/terrain-tiles/) in Terrarium format at zoom 12, with [Tilezen and USGS attribution](https://github.com/tilezen/joerd/blob/master/docs/attribution.md). The ocean mask is derived from © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via [OpenFreeMap](https://openfreemap.org/) and [OpenMapTiles](https://openmaptiles.org/), zoom 10, edition 20261122_124456_pt. The derivative elevation grid is available under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) through Coastal data. See lab/ranges.md for the format.

Local terrain at Gaviota, Limekiln, Hurricane Point, Garrapata and north of Davenport uses USGS 3DEP one-metre bare-earth rasters and National Map Imagery cover cues. USGS records are [Southern California](https://www.sciencebase.gov/catalog/item/5eaa523d82cefae35a2221fd), [FEMA Region 9 south](https://www.sciencebase.gov/catalog/item/60d16f94d34e86b938ac0d72), [FEMA Region 9 north](https://www.sciencebase.gov/catalog/item/60d16febd34e86b938ac0f07) and [Santa Cruz County](https://www.sciencebase.gov/catalog/item/60c83955d34e86b9389c8c5e). See lab/bluffs.md for conversion and grading. Highway street fronts, growing patterns, roadside markers and planting use the earlier mapped inputs and original procedural artwork. Shop identities, tree positions, crop types and road finishes are inferred. Reference photographs are credited individually in the separate gallery.

## California landmark and street studies

* Bixby and Rocky Creek use the U.S. Geological Survey 3D Elevation Program one-metre bare-earth DEM USGS_1M_10_x59y403_CA_AZ_FEMA_R9_Lidar_2017_D18 from the 2017 collection, published June 2021. [USGS record](https://www.sciencebase.gov/catalog/item/60d16febd34e86b938ac0f07) · [public-domain raster](https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/1m/Projects/CA_AZ_FEMA_R9_Lidar_2017_D18/TIFF/USGS_1M_10_x59y403_CA_AZ_FEMA_R9_Lidar_2017_D18.tif). The 2.5 m derivative in src/data/relief.json includes coarse exposure and vegetation classifications from the [USGS National Map Imagery service](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer). The conversion, tile ranges, checksums, water and datum assumptions are in lab/relief.md and src/builder/relief.json. The road grade, turnout, shoulder and bridge geometry are gameplay adaptations.
* Pier, concrete span, sign, bike lane, shop facade and palm models are original geometry. Existing OpenStreetMap road, footprint and pier axis data retain their source terms below. The local floor and bark scans keep their Poly Haven credits. The solar shadow atlas uses Three.js r187 SunLight, covered by the Three.js licence. Study notes and source links are in lab/pierStudy.md, lab/arches.md, lab/frontages.md and lab/canopyReview.md.
* The comparison gallery is a separate collection. Each Wikimedia Commons photograph is accompanied by a credit, linked source and CC0, CC BY-SA 3.0 or CC BY-SA 4.0 notice. The resized WebP copies retain the corresponding licences. See lab/benchmarks/photos.json and lab/benchmarks/photoNotes.md. No gallery images ship as game textures. The Ocean Avenue street-edge study uses Benoît Prieur's CC0 views from July 2022. Street boundaries, cycle-lane gaps and posts are inferred from visual reference and road geometry. The 16 additional storefront identities are fictional.

## Santa Monica traffic

The source of the street graph remains the OpenStreetMap / OpenMapTiles extract documented below. The 26 directional chains in `src/builder/lanes/sm.json` are derived from `src/data/sm.json` via `lab/bakeLanes.mjs`. The existing OpenStreetMap attribution and ODbL terms apply to the derived geography. Endpoint pairs and four junction frames were selected by hand in the local coordinate system. The timing, signal equipment, pedestrian schedules, road widths used for markings, and number and behavior of cars are game design choices. No live traffic or municipal signal survey is used.

## Bush Street

[Golden Gate Hotel](https://www.goldengatehotel.com/) publishes the address 775 Bush Street, San Francisco and the location 37.78988° N, 122.41003° W. The lot is fitted to the mapped Bush Street frontage in the expanded San Francisco extract. Its paired bays, conical roofs and central escape are modelled from observation of the hotel's exterior. No website artwork is distributed. The shared hotel lobby, lot width, staff, parking position, breakfast schedule and stay mechanics are creative approximations. The surrounding blocks use the same map attribution below.

## Waterfront extensions and bridge

The Santa Monica–Venice and San Francisco waterfront extracts use the same OpenStreetMap / OpenMapTiles sources and license described below. Twenty-five z14 tiles cover the former, fifteen the latter and two the Cross Creek district. They contain 26,787 and 17,518 building outlines respectively for the two expanded waterfronts. The extracts are downloadable via Map data. The hotel, town exits, parking positions, street furniture, trees, pier details, lighting and shop interiors are interpreted or fictional. The connectors are fitted to the game highway endpoints. This is not a current navigation or closure map.

Golden Gate Bridge, Highway and Transportation District, [Design and construction statistics](https://www.goldengate.org/bridge/history-research/statistics-data/design-construction-stats/). The bridge model uses the published 1,280 m span, approximately 227 m tower height, 67 m clearance and 27.4 m width. Cable shape, approaches, shoreline, distant terrain and illumination are artistic interpretations.

## Chūō district data experiment

Source © Ministry of Land, Infrastructure, Transport and Tourism, Japan, [Project PLATEAU](https://www.mlit.go.jp/plateau/), Chūō-ku 2025, 13102 building LOD1, data3.b3dm. See the [site policy](https://www.mlit.go.jp/plateau/site-policy/) and [Public Data License 1.0](https://www.digital.go.jp/resources/open_data/public_data_license_v1.0). Exact input URL in geodata/plateau.py. Wanderlust converted the coordinates, extracted and simplified roof perimeters, retained measured or inferred heights, removed attributes and applied fictional materials and windows. Attribution applies to the separate Tokyo lab. These changes are by Wanderlust. No agency endorsement is implied.

## California street sources

Santa Monica, Cross Creek in Malibu and Fisherman's Wharf include data © OpenStreetMap contributors, provided by OpenFreeMap using the OpenMapTiles schema. The derived district databases in src/data/sm.json, src/data/creek.json and src/data/sf.json are offered under the Open Database License 1.0. Use the “Map data” link in the game to save a machine-readable copy. The game code and original meshes are separate from these databases.

- https://www.openstreetmap.org/copyright
- https://opendatacommons.org/licenses/odbl/1-0/
- https://openfreemap.org/
- https://openmaptiles.org/

The prototype uses 42 district tiles at zoom 14 from the OpenFreeMap planet snapshot 20261122_124456_pt. Extraction clips geometry to tile and district boundaries, transforms it to approximate local metres, simplifies polygons and lines, and assigns road widths from road classes. Coordinates increase right and down. The forward direction at the Santa Monica district origin follows Ocean Avenue northwest. On Jefferson Street the view faces east. The datasets include building outlines and mapped or estimated heights, roads, names, land cover, water and piers. A few footprints are omitted to make room for fictional businesses.

Cross Creek uses tiles 2790/6542 and 2790/6543. The import yields 435 road lines and 433 building features before scene overrides. Solstice Café, Point Surf and Canyon House are fictional. See WORLD_BUILDER.md for the coordinate frames and reproduction steps.

The Cross Creek profile in src/ridgeline.js samples the existing USGS and Terrarium rasters described below. It approximates the skyline from the district origin. The sidewalk elevations, crossing, garden trees and furniture are artistic placements using mapped road widths and fictional shop layouts.

The base highway geometry uses US Census Bureau public-domain data. The Malibu section also includes OpenStreetMap data as described below.

- https://www2.census.gov/geo/tiger/TIGER2024/PRISECROADS/tl_2024_06_prisecroads.zip
- https://www2.census.gov/geo/tiger/TIGER2024/ROADS/tl_2024_06075_roads.zip
- https://www2.census.gov/geo/tiger/GENZ2024/shp/cb_2024_us_state_500k.zip

The route follows a weighted shortest path favoring State Route 1, with connections to US 101 and local roads. Nearby gaps in the linework may be bridged. Each row of road.json contains local east and south displacements accumulated from the origin, followed by approximate distance to the California boundary capped at 1,000 metres. Stop offsets are measured in metres along the line. The map uses approximations for shoreline distance, grades, terrain, vegetation, lanes and street connections. Real road closures and restrictions are outside the simulation. This is game data only and unsuitable for navigation.

The Malibu map overlay in src/data/streets.json uses the same OpenStreetMap attribution and ODbL terms. It includes simplified roads, label positions and land cover. To regenerate, run streets.py from geodata after caching the Malibu tiles. These features are for the map only.

The CarOS interface uses Inter Variable by the Inter Project Authors under the SIL Open Font License 1.1. The font license is bundled with the game. KCLU, KCBX and KALW streams are linked from their respective public player listings. Live programs belong to their providers. No station recordings are packaged or redistributed. See https://www.kclu.org/, https://www.kcbx.org/ and https://www.kalw.org/.

## Optional data refresh

With Python 3.12, curl and a virtual environment, install geodata/requirements.txt and run `sh geodata/refresh.sh` from the project root. The script requests the current tile snapshot. Cached tile files in geodata are reused. Changes in the source map can shift landmarks, so review spawn positions, footprints and travel locations after a refresh. The game ships with the processed data and makes no runtime requests to map services.

## Road trip visuals and navigation

The compact WebP textures in src/assets were encoded for this game from these CC0 Poly Haven assets.

- Sky panorama — The Sky Is On Fire by Greg Zaal, https://polyhaven.com/a/the_sky_is_on_fire
- Drifting clouds, native game — Kloofendal 48d Partly Cloudy (Pure Sky), https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky, and Evening Road 01 (Pure Sky), https://polyhaven.com/a/evening_road_01_puresky, both Poly Haven, CC0. Flattened into cloud decks, see docs/godot-playtest.md
- Road — Asphalt 02 by Rob Tuytel, https://polyhaven.com/a/asphalt_02
- Terrain — Aerial Rocks 02 by Rob Tuytel, https://polyhaven.com/a/aerial_rocks_02
- Terrain — Grass Path 3 by Rob Tuytel, https://polyhaven.com/a/grass_path_3
- Terrain — Rocky Terrain 02 by Amal Kumar, https://polyhaven.com/a/rocky_terrain_02

The panorama is an atmospheric backdrop. It does not establish what the actual sky looks like at a particular location or time. Poly Haven's asset license is at https://polyhaven.com/license.

Additional local landmark coordinates in src/navigation.js were extracted from the same OpenStreetMap-derived POI layers in the two districts and rounded to local metres. They are offered under ODbL 1.0 with the district data. The search is limited to the game's curated list. Service locations, products and timing are fictional.

## Malibu scenery and vehicle

The Solstice GT uses adapted geometry from [Car Concept](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CarConcept), © 2024 Darmstadt Graphics Group GmbH, model and textures by Eric Chadwick, under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Based on a public domain concept car by Unity Fan. Changes include mesh simplification and regrouping, remapping the wheels, replacing the original materials and branded textures, a new rear light strip, lettering, plate, animated steering and live instruments. Original trademark artwork is omitted. No endorsement implied.

These further CC0 Poly Haven models are simplified or repacked with textures for use in the roadside scenery.

- https://polyhaven.com/a/coastal_cliff_01
- https://polyhaven.com/a/coastal_cliff_02
- https://polyhaven.com/a/coast_rocks_02 (browser game only)
- https://polyhaven.com/a/boulder_01, https://polyhaven.com/a/namaqualand_boulder_03, https://polyhaven.com/a/namaqualand_boulder_04, https://polyhaven.com/a/namaqualand_boulder_05 and https://polyhaven.com/a/namaqualand_boulder_06 by Rico Cilliers, Dario Barresi, Jenelle van Heerden and Greg Zaal, packed by Atum World: the native game's boulders
- https://polyhaven.com/a/aerial_sand and https://polyhaven.com/a/aerial_beach_01 by Rob Tuytel, the relief only, packed by Atum World: the native game's dry sand
- https://polyhaven.com/a/grass_bermuda_01
- https://polyhaven.com/a/shrub_02

The Malibu hillside uses [Terrain Tiles](https://registry.opendata.aws/terrain-tiles/) hosted by AWS Open Data, originally produced by Mapzen. See [terrain data sources and attribution](https://github.com/tilezen/joerd/blob/master/docs/attribution.md), including US Geological Survey elevation data. The two Terrarium tiles (13/1395/3271 and 13/1396/3271) are converted to quarter-metre samples. Game terrain is blended to the existing flat road and blended out at the tile edges. The shoreline, objects and cliff placements are artistic approximations.

The beach plants of the native game are leaves cut out of four photographs on iNaturalist, under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/): [6093565](https://www.inaturalist.org/photos/6093565) by Adam J. Searcy, [32449541](https://www.inaturalist.org/photos/32449541) and [18261513](https://www.inaturalist.org/photos/18261513) by als93, and [718688342](https://www.inaturalist.org/photos/718688342) by Christopher Cooke. Changed: cut out, freed of the light of the day and laid side by side, by Atum World.

## Pacific EV edition

The Malibu building database in public/geo and src/data/sectorKeys.json is © OpenStreetMap contributors via OpenFreeMap / OpenMapTiles, offered under ODbL 1.0 at https://opendatacommons.org/licenses/odbl/1-0/. Use “Malibu data” to download it. Processing uses the zoom 14 snapshot above, clips to the road corridor and approximates buildings as oriented rectangles. The 60 non-empty sectors span 600 metres each. Records contain local east and south in metres, width, depth, rotation in radians, mapped or estimated height, and the nearest road position in metres. The 3,207 records are filtered for road, water, clearance and draw distance. Materials, terraces, some extra homes, furniture, charging stations and shop locations are invented.

The sky in overcast weather uses [Approaching Storm](https://polyhaven.com/a/approaching_storm), a CC0 Poly Haven panorama, resampled as WebP and blended with a procedural marine layer. Weather and the original synthesized radio and vehicle sounds are simulated locally.

The player and highway attendant use the Michelle example model from Adobe Mixamo, obtained from https://threejs.org/examples/models/gltf/Michelle.glb. The game embeds a converted, quantized mesh and texture with new procedural joint animation. Mixamo assets are subject to Adobe's terms, including restrictions on standalone distribution. See https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html. The source archive excludes the character data. Use art/driver.py for local game development.

### Measured figure

The default body for the player, pedestrians and staff is the [MakeHuman hm08 base mesh](https://github.com/makehumancommunity/makehuman/tree/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data) with its default skeleton weights and young adult macro targets, at commit a8bc2d54. MakeHuman core assets are [CC0](https://static.makehumancommunity.org/about/license.html). `art/figure-inputs.json` lists the eleven input files and their SHA-256 hashes. Run `python3 art/figure.py /path/to/makehuman/makehuman/data` to rebuild `src/assets/figure.bin` and `src/data/figure.json`. NumPy, SciPy and Pillow are needed.

Measured from the source: body surface, joint positions, skin weights and the `helper-tights` clothing shell. Inferred: the mapping from MakeHuman bones to the 65 joints in `art/pattern-rig.json`, a neck joint lowered by 55 mm, joints centred front to back in the trunk and legs, and a neutral shape that averages the female and male young adult targets. Invented: the straight trouser leg and level hem, the lofted shoes and 20 mm sole, the shirt and trouser colours and all fabric shading. See [the people note](lab/people.md).

The Mixamo-derived body above remains only behind `?body=legacy` for comparison captures.

### Fitted hair, garments and shoes

Eight hair styles, three tops, four bottoms, three pairs of shoes and a teeth and tongue set come from MakeHuman asset packs. Every asset used is [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). No CC BY asset was taken, so no attribution is required; authors are credited here anyway.

- [makehuman_system_assets_cc0.zip](https://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip), listed on [system](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html), SHA-256 `b542127a8e25547c7c29c19f2d1d2adb9a664c80396ecd694095dbc8028a0107`
- [shirts01_cc0.zip](https://files.makehumancommunity.org/asset_packs/shirts01/shirts01_cc0.zip), listed on [shirts01](https://static.makehumancommunity.org/assets/assetpacks/shirts01.html), SHA-256 `a5a723b0e84a109bb190fcfeac7f1de4138d875da3e30fe5b3340eac9f38bcd3`
- [pants01_cc0.zip](https://files.makehumancommunity.org/asset_packs/pants01/pants01_cc0.zip), listed on [pants01](https://static.makehumancommunity.org/assets/assetpacks/pants01.html), SHA-256 `e4e0ec60db34f279be291a83cfd7b342a7c5cf09bb7676682a5f39f4f6ac4ad9`

The pack label is not relied on. Each `.mhclo` proxy was read and must state CC0 in its own header, which `art/wardrobe.py` enforces. Several files inside the same "CC0" packs carry an AGPL3 header that contradicts the pack metadata (for example `frankyaye_mini_skirt_01`, `sonntag78_junglebook_hair`, `culturalibre_hair_01`); those and the CC BY `o4saken_long01` were skipped. Files with no licence line at all (`cortu_jeans_shorts`, `cortu_cargo_pants`) were skipped as unclear. System assets carry the statement "explicitly released as CC0 in september 2020" by Data Collection AB, Joel Palmius and Jonas Hauquier.

| Game ID | Piece | Source asset and pack | Author | Asset page |
| --- | --- | --- | --- | --- |
| `short02` | Short, swept | `hair/short02` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `short03` | Short, parted | `hair/short03` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `short04` | Cropped | `hair/short04` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `afro01` | Afro | `hair/afro01` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `bob02` | Bob | `hair/bob02` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `ponytail01` | Ponytail | `hair/ponytail01` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `braid01` | Braid | `hair/braid01` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `long01` | Long | `hair/long01` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `teeth` | Teeth | `teeth/teeth_base` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `tongue` | Tongue | `tongue/tongue01` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `tee` | T-shirt | `clothes/elvs_crude_t-shirt_male` in shirts01 | Makehuman edited by Elvaerwyn | http://www.makehumancommunity.org/node/1416 |
| `polo` | Polo shirt | `clothes/namuhekam_male_polo_shirt` in shirts01 | Namuhekam | http://www.makehumancommunity.org/node/2909 |
| `sweater` | Fisherman sweater | `clothes/toigo_fisherman_sweater` in shirts01 | MRT | http://www.makehumancommunity.org/node/1187 |
| `jeans` | Jeans | `clothes/male_casualsuit02` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `slacks` | Wool trousers | `clothes/toigo_wool_pants` in pants01 | MRT | http://www.makehumancommunity.org/node/1194 |
| `shorts` | Denim shorts | `clothes/female_casualsuit02` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `skirt` | Pencil skirt | `clothes/female_elegantsuit01` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `sneakers` | Sneakers | `clothes/shoes05` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `loafers` | Loafers | `clothes/shoes01` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |
| `boots` | Boots | `clothes/shoes03` in system | Data Collection AB, Joel Palmius, Jonas Hauquier (MakeHuman) | http://www.makehumancommunity.org |

`art/wardrobe-inputs.json` records the pack hashes and the SHA-256 of every `.mhclo`, `.obj` and texture that is read. Download the three zips into one directory and run `python3 art/wardrobe.py /path/to/makehuman/makehuman/data /path/to/packs` to rebuild `src/assets/wear/` and `src/data/wardrobe.json`. A second run reproduced all 40 files byte for byte. NumPy and Pillow are needed. The raw packs are not in the repository.

Measured from the sources: garment, shoe and hair geometry, UVs and textures, and the binding of each vertex to three hm08 base vertices, from which skin weights are interpolated. Inferred: the same pattern-space solve as the figure; which body skin a short sleeve or hem exposes, found by casting rays from the body to the garment. Invented: 0.4 to 1 cm of ease and up to 1.4 cm of hem flare so tops hang outside trousers; the wool trousers cut off above the hip because every top covers the waistband; jeans, shorts and skirt separated from the tops they shipped with as whole outfits; shoes moved 1 to 19 mm so their soles meet the figure's ground; braid and long hair shortened below the jaw to 30 cm because a cut is rigid with the head; hair and tinted cloth textures reduced to grey so the game can colour them; the eight outfit combinations and all colours.

### Eyes and facial movement

The eye texture is cropped from `makehuman/data/eyes/materials/brown_eye.png` in the MakeHuman repository at the commit above (CC0 core asset), resampled to 256 px WebP as `src/assets/eye.webp`. Iris tinting, limbal ring and catch light are added in the shader.

Facial movement uses thirteen [MPFB expression unit targets](https://github.com/makehumancommunity/mpfb2/tree/232321450cb8f1090efb30dd70465c6749dc94d6/src/mpfb/data/targets/expression/units/caucasian) under the [MPFB asset license](https://github.com/makehumancommunity/mpfb2/blob/master/LICENSE.ASSETS.md) (CC0). `art/expression-inputs.json` lists them with SHA-256 hashes. Run `python3 art/expressions.py /path/to/makehuman/makehuman/data /path/to/mpfb2`. Left and right targets are summed into symmetric units. How strongly and when each unit plays is invented. Teeth and tongue are the `helper-upper-teeth`, `helper-lower-teeth` and `helper-tongue` groups of the same base.obj, converted by `python3 art/mouth.py /path/to/makehuman/makehuman/data /path/to/mpfb2`. Their colours are invented. Brow shape and the lash line are painted procedurally.

The Model Y is a hand-built visual approximation. Tesla, Model Y and FSD are used descriptively. The route follower is a game mechanic with no connection to Tesla software or any real vehicle. All roadside chains and their graphics are fictional. No affiliation or endorsement is implied.

The optional YouTube player uses the YouTube privacy-enhanced embed after a player submits a link. Playback requires internet access, an embeddable video, a supported site origin and access to YouTube media servers. The direct link opens the video on YouTube. No video content is packaged.

### fflate and QR Code Generator

QR Code Generator by Kazuhiko Arase. https://github.com/kazuhikoarase/qrcode-generator

Decompression via fflate, bundled with Three.js. https://github.com/101arrowz/fflate

MIT License

Copyright (c) 2009 Kazuhiko Arase (QR Code Generator)

Copyright (c) 2026 Arjun Barrett (fflate)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Articulated driver hands

Adapted from generic-hand/left.glb in @webxr-input-profiles/assets 1.0.20, https://github.com/immersive-web/webxr-input-profiles. Posed, smoothed, mirrored, shaded and repacked for driving. The following notice applies to the hand asset.
MIT License

Copyright (c) 2019 Amazon

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is furnished
to do so, subject to the following conditions:

The above copyright notice and this permission notice (including the next
paragraph) shall be included in all copies or substantial portions of the
Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS
OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF
OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

## Malibu survey edition

The USGS 3D Elevation Program [Los Angeles B23 LiDAR](https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_LosAngeles_1_B23/ept.json) provided ground and surface samples for the Carbon Beach and Malibu Pier area. The offline processor used 377 EPT point-cloud tiles at depths 6 through 10. The local height field, estimated canopy points and road datum are stored in src/assets/pch.bin and src/data/pch.json. The eighth field in some Malibu building records is the estimated height above ground in metres. These measurements do not identify building uses or tree species.

[USGS The National Map Imagery Only](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer), including USDA NAIP imagery, provided the aerial layer. It was mosaicked, projected and resampled to the same two-metre grid and encoded in pch.webp. The source elevation data and imagery are US public data. Horizon profiles also use Mapzen Terrain Tiles, linked above, at zoom 11. The overlays represent a fixed point in time and may differ from current conditions.

The same survey gave the places and sizes of the native game's boulders in `godot/regions/malibu_boulders`, by Atum World's `tools/measuring`. Their outlines, nine rocks in the water and the tone of the stones were read off [USGS NAIP Plus](https://imagery.nationalmap.gov/arcgis/rest/services/USGSNAIPPlus/ImageServer) imagery. Both are US public data.

The native game's car park beside the pier in `godot/regions/malibu_lot` was laid out over aerial photographs of 2018 to 2024 by the USDA's [National Agriculture Imagery Program](https://naip-usdaonline.hub.arcgis.com/), read from [Microsoft's Planetary Computer](https://planetarycomputer.microsoft.com/dataset/naip), and its slopes, kerbs, lamps and bins come from the same laser survey. The stains in its tar are the average of those photographs with everything taken out that stood there in one year only. Both are US public data. See [the notes](docs/godot-car-park.md).

The yards before the shops across the road in `godot/regions/malibu_yards` were read off the photograph of 12 May 2022 by the same National Agriculture Imagery Program, and how light their ground is was measured in it. US public data. The photograph itself is not in the game.

Who and what is on the native game's beach and pier, in `godot/regions/malibu_beach`, was read off an aerial photograph of 0.3 m a pixel, taken between 26 August and 29 November 2010 for the California Coastal Conservancy and published by NOAA's Office for Coastal Management as [2009 - 2011 CA Coastal Conservancy Coastal Imagery](https://coast.noaa.gov/digitalcoast/data/coastalimagery.html), read from [NOAA's copy](https://coastalimagery.blob.core.windows.net/digitalcoast/CoastalCA_2009_1168/CoastalCA_2009_m1168_EPSG-3718.vrt), without constraints on use. No picture of it is in the game, only places, sizes and colours. A crop with the marks drawn over it is in `records/runs/engines/beach-day`. The people are Microsoft Rocketbox's, MIT, credited in `godot/bystanders`.

The native game's highway in `godot/regions/malibu_highway`, its width, lanes, markings and the cars parked along it, was read off the same photograph, with places, lengths and colours of the cars and no picture of them in the game. See [the notes](docs/godot-highway.md).

The native game's beach heights, waterline and seabed in `godot/regions/malibu_coast` derive from the United States Geological Survey's [Coastal National Elevation Database](https://www.usgs.gov/special-topics/coastal-national-elevation-database-applications-project), Southern California, 1930 to 2014, one metre, public domain, read from [NOAA's copy](https://noaa-nos-coastal-lidar-pds.s3.amazonaws.com/dem/CA_Southern_CoNED_DEM_2016_8658/index.html). Heights on land are scaled to the game's flat road. See [the notes](docs/godot-coast-heights.md).

© OpenStreetMap contributors via OpenFreeMap and OpenMapTiles. The local correction of the Pacific Coast Highway route, shoreline distance field, pier placement and the updated building records are offered under ODbL 1.0. The Malibu data link includes the revised road line and building records. Source and packed data include the shore field and processing scripts. Road grade, access, shop locations, façades, piers and foliage have been adapted for gameplay. Most physical materials are generic reference assets.

Additional Poly Haven assets under [CC0](https://polyhaven.com/license), resampled, baked and compressed for browser use
- https://polyhaven.com/a/factory_brick by Rob Tuytel and https://polyhaven.com/a/clay_roof_tiles_02 by Amal Kumar, with the relief map of https://polyhaven.com/a/white_stucco by Amal Kumar: building finishes, rebuilt by `python3 art/finishes.py`, hashes in `art/finishes-inputs.json`
- https://polyhaven.com/a/shrub_03
- https://polyhaven.com/a/shrub_04
- https://polyhaven.com/a/coastal_cliff_04
- https://polyhaven.com/a/sand_rocks_small_01
- https://polyhaven.com/a/coast_land_rocks_04
- https://polyhaven.com/a/asphalt_06
- https://polyhaven.com/a/worn_asphalt
- https://polyhaven.com/a/coast_sand_02
- https://polyhaven.com/a/damp_beach_sand
- https://polyhaven.com/a/gravel_road
- https://polyhaven.com/a/white_stucco
- https://polyhaven.com/a/palm_tree_bark
- https://polyhaven.com/a/olive_veneer
- https://polyhaven.com/a/leather_white
- https://polyhaven.com/a/fabric_leather_01
- https://polyhaven.com/a/kiara_interior
- https://polyhaven.com/a/lythwood_lounge
- https://polyhaven.com/a/illovo_beach_balcony

## Pacific edition

The driver controls and seat profiles are original geometry. Tesla's US Model Y owner’s manual supplied visual references for the [front cabin](https://www.tesla.com/ownersmanual/modely/en_us/GUID-A5F2B9D0-E7C8-40F5-9642-58F3657B123E.html) and [wheel](https://www.tesla.com/ownersmanual/modely/en_us/GUID-DEB259CC-ABAC-4BFC-8D10-B7B1BBCFCB1F.html). No Tesla diagrams or factory CAD files are included. The hand adaptation described above now also includes rest coordinates and a connected wrist mesh.

The following additional [CC0 Poly Haven assets](https://polyhaven.com/license) are processed locally. The horizon lighting is an artistic choice. The photographs were taken elsewhere and do not document Malibu weather.

- [Qwantani Sunset](https://polyhaven.com/a/qwantani_sunset_puresky), [Kloofendal 48d Partly Cloudy](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) and [Kloppenheim 02](https://polyhaven.com/a/kloppenheim_02_puresky) are resampled sky panoramas. The native build uses a lossless copy of the Kloofendal 48d map, rebuilt from the 4K original by `art/pacific/cloud-map.sh`.
- [Island Tree 01](https://polyhaven.com/a/island_tree_01), [Island Tree 02](https://polyhaven.com/a/island_tree_02), [Jacaranda](https://polyhaven.com/a/jacaranda_tree), [Tree Small 02](https://polyhaven.com/a/tree_small_02), [Wild Rooibos Bush](https://polyhaven.com/a/wild_rooibos_bush) and [Grass Medium 01](https://polyhaven.com/a/grass_medium_01) are rendered to a texture atlas. Species and planting are visual approximations.

## Nocturne edition

The new body panels, wheels, lamps and traffic meshes are original procedural geometry. The [Model Y exterior overview](https://www.tesla.com/ownersmanual/modely/en_us/GUID-6C6C3944-9674-4E81-A0E8-94D60B6D87B9.html) served as a visual reference. The project contains no manufacturer CAD or manual illustrations.

## Malibu One • Pier study

The following assets from [Poly Haven](https://polyhaven.com/license) are [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The game uses resized WebP maps and quantized mesh derivatives of the original assets. These decorative assets are not surveys of Malibu.

- [Wood Planks Grey](https://polyhaven.com/a/wood_planks_grey) — Rob Tuytel
- [Painted Wooden Bench](https://polyhaven.com/a/painted_wooden_bench) — Kirill Sannikov
- [Lifebuoy](https://polyhaven.com/a/lifebuoy) — Hank Kaamura
- [Croissant](https://polyhaven.com/a/croissant) — Dario Barresi and Greg Zaal

The source distribution includes the asset register and checksums in art/malibu-one.json.

## Pacific Light

These three [Poly Haven](https://polyhaven.com/license) sky photographs are [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). They supply light and clouds. The ridgelines use the existing terrain data. The cameras that captured these skies were outside Malibu.

- [Wasteland Clouds (Pure Sky)](https://polyhaven.com/a/wasteland_clouds_puresky) by Sergej Majboroda, with sky edits by Jarod Guest
- [Belfast Sunset (Pure Sky)](https://polyhaven.com/a/belfast_sunset_puresky) by Dimitrios Savva, Greg Zaal and Jarod Guest
- [Kloofendal Overcast (Pure Sky)](https://polyhaven.com/a/kloofendal_overcast_puresky) by Greg Zaal

Run `sh art/pacific/sky-light.sh` from the project root to regenerate the bundled WebP hemispheres. The script verifies the original HDR downloads by SHA-256 before packing their luminance range. The game needs no Poly Haven account or network request.

## Malibu • Coast Road

The following [Poly Haven](https://polyhaven.com/license) assets are [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Their textures and meshes serve as examples of surface finishes and street objects. The buildings are original designs using the mapped parcel dimensions described above. The landscaping and street furniture locations are artistic choices.

- [Stacked Stone Wall](https://polyhaven.com/a/stacked_stone_wall) and [Coral Stone Wall](https://polyhaven.com/a/coral_stone_wall) by Dimitrios Savva
- [Japanese Cedar Planks](https://polyhaven.com/a/japanese_cedar_planks), scanned by Charlotte Baglioni and processed by Rico Cilliers
- [Brushed Concrete](https://polyhaven.com/a/brushed_concrete), photographed by Dimitrios Savva and processed by Dario Barresi
- [Fire Hydrant](https://polyhaven.com/a/fire_hydrant) by Gonçalo Felício, aged variant

The source includes SHA-256 checksums and reconstruction scripts. Run `python3 art/pacific/surfaces.py` and `python3 art/pacific/hydrant.py` from the project root with Python 3, NumPy, curl and ImageMagick 6 installed. Local WebP and quantized mesh derivatives ship with the game.


## Pacific Surf

The shoreline uses the existing Malibu terrain data and sand materials described above. The water surface, foam, footprints, wave timing and stereo surf synthesis are original procedural work. Regenerate the tiling foam texture `src/assets/spindrift.webp` with `python3 art/pacific/foam.py` from the project root using NumPy, SciPy and Pillow. No additional third-party recordings or image assets are required for this pass.

## Personal edition

### Driver

The head and neck use the [MakeHuman HM08 base mesh](https://raw.githubusercontent.com/makehumancommunity/makehuman/master/makehuman/data/3dobjs/base.obj) and selected materials from the community [skins 01](https://static.makehumancommunity.org/assets/assetpacks/skins01.html), [skins 02](https://static.makehumancommunity.org/assets/assetpacks/skins02.html) and [hair 01](https://static.makehumancommunity.org/assets/assetpacks/hair01.html) CC0 packs. The specific assets used are covered by [CC0](https://creativecommons.org/publicdomain/zero/1.0/).

- Midtoned female by callharvey3d, African middle age male and Aksel by mindfront, light female with freckles by toigo.
- Inverted bob by toigo (binding credited to MRT), short messy hair by cortu.

The conversion retains just the head region and corresponding texture islands. It binds the hair to the head, makes tintable hair textures, and packs fixed-point vertices and UVs. The game adds eyes, brows, sunglasses and a cap. The existing Mixamo body still has separate distribution terms, as described above. The four looks share the same body rig.

### Movement

The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

The [Carnegie Mellon Motion Capture Database FAQ](http://mocap.cs.cmu.edu/faqs.php) permits copying, modification and redistribution. The motion converter uses the subject 02 skeleton axes, walking clip 02_01 and running clip 02_03. It extracts and filters a cycle of shoulder, forearm, pelvis, spine, neck, ankle and head motion from each recording. The 30 channels include the measured forearm directions in the chest frame. The walking loop spans 133 source frames and the run spans 90. The runtime blends those samples based on distance travelled. Ankle contacts, carrying, seating and vehicle entry use procedural animation.

### Rebuilding the optional derivatives

Prebuilt derivatives are included. To regenerate, download the inputs in `art/driver-inputs.json` into one directory using the filenames in that file, verify their SHA-256 digests and run the following commands from the project root. These converters require Python, Pillow, NumPy and SciPy.

```sh
python3 art/portraits.py /path/to/inputs
python3 art/motion.py /path/to/inputs
```

## Wanderlust Realism Lab · Malibu

[Poly Haven, CC0](https://polyhaven.com/license) supplied the following material scans. The game uses resized WebP derivatives, with monochrome remapping, roughness extraction and normal mapping. The pinned URLs and checksums are in lab/scans.json.

- [Scuba Suede](https://polyhaven.com/a/scuba_suede) by colormass and Rico Cilliers
- [Fabric Leather 02](https://polyhaven.com/a/fabric_leather_02) by Rob Tuytel
- [Asphalt 07](https://polyhaven.com/a/asphalt_07) by Charlotte Baglioni
- [Yellow Stone Wall](https://polyhaven.com/a/yellow_stone_wall) by Sơn Nguyễn

The cabin study uses Tesla's [Model Y](https://www.tesla.com/modely) Performance photography and the manual links above as visual references. Cabin shapes, door profiles, wheel contours, weave, beach graphics and street furniture were authored for Wanderlust. Dimensions are visual estimates. The game has no manufacturer affiliation. The pelvis and ankle samples extend the CMU motion data credited above.

### Motion Lab materials and sound

Poly Haven materials, licensed under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The source JPEGs are diffuse and OpenGL normal maps. The game uses resampled WebP textures, with color and scale adjusted for the clothing, shoreline and shops.

* [Coast Sand 04](https://polyhaven.com/a/coast_sand_04) by Rob Tuytel and Dario Barresi
* [Concrete Floor 02](https://polyhaven.com/a/concrete_floor_02) and [Denim Fabric](https://polyhaven.com/a/denim_fabric) by Rob Tuytel
* [Cotton Jersey](https://polyhaven.com/a/cotton_jersey) by colormass and Rico Cilliers
* [Natural Walnut Veneer](https://polyhaven.com/a/natural_walnut_veneer) by Jenelle van Heerden
* [Oak Wood Planks](https://polyhaven.com/a/oak_wood_planks) by Dimitrios Savva

Rebuild with `python3 art/study-materials.py /tmp/coastline-textures`. SHA-256 digests of the source images are in `art/study-materials.json`. The detail layer uses filtered noise, panning, short delays and synthesized oscillators in the browser. No new audio samples or external audio service are required.

### Sunset deck

The pier retains its existing OpenStreetMap-derived axis and approximate footprint. Daybreak, Tide & Tackle, menu artwork, façade treatments, seating plan and dolphin model and behavior are original game content. The new scene uses the existing deck, bench, pastry, human and garment assets under the terms described above. Neither the venue names nor the menu, hours or sighting patterns are factual visitor information.

### Terrace and counter service

The new counter, uniforms, menu lettering, planters and folding fabric are original game artwork. The pastry case reuses the Poly Haven croissant and the uniforms use the cotton swatch and MakeHuman assets already listed here. The simulated cafés and staff are fictional. The game uses the meshoptimizer 1.1 simplifier bundled with Three.js for pedestrian detail levels. Its notice follows.

MIT License

Copyright (c) 2016-2026 Arseny Kapoulkine

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Cross Creek junction

The junction uses the existing © OpenStreetMap contributors / OpenFreeMap district extract under ODbL 1.0 and the corrected highway path above. The entry marker at [2065, 4125] in tile 2790/6542 corresponds to roughly 34.03432 N, 118.68521 W. The nearest highway station is about 18,566 m from the start. The imported street splits around local [2.5, 128.8], with PCH carriageways around Z 138 and 149. The join puts the highway centre at [2.5, 143.5] and approximates the final approach at a right angle. Paint, street signs, crosswalk and drop-off paths are authored. The signage and traffic controls have not been surveyed. The earlier district station was 18,220 m. The game updates saved district destinations on load.

## Coastal field notes

The six markers and Ragged Point building outlines in src/routeStops.json are derived from © OpenStreetMap contributors via OpenFreeMap and OpenMapTiles, under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The in-game Map data download includes those locations and outlines. The road class, direction, access and layer information retained in the district databases comes from the same source. The renderer infers widths and junctions. A missing restriction in this snapshot can produce a turn unavailable in reality. Tunnels are omitted.

The height field at Ragged Point uses [Mapzen Terrain Tiles via AWS Open Data](https://registry.opendata.aws/terrain-tiles/), Terrarium zoom 13, including USGS elevation data. See [source credits](https://github.com/tilezen/joerd/blob/master/docs/attribution.md). Samples are rounded to whole metres at 20 m spacing and blended with the flat road, viewing areas and procedural terrain. These are elevation samples, not a photogrammetric model.

Destination references include [Friends of the Elephant Seal](https://elephantseal.org/), [Ragged Point Inn](https://www.raggedpointinn.com/), [Highway 1 Road Trip and its aerial view](https://highway1roadtrip.com/things-to-do/ragged-point-beach/), [OpenStreetMap](https://www.openstreetmap.org/), [Julia Pfeiffer Burns State Park](https://www.parks.ca.gov/?page_id=578), [Visit California on Bixby Bridge](https://www.visitcalifornia.com/experience/bixby-bridge/) and [Point Lobos State Natural Reserve](https://www.parks.ca.gov/?page_id=571). No reference photographs are bundled. Paths, amenities, dialogue, guides, vegetation and architecture above the footprints are authored for play. Use official visitor information for real access, tide conditions and road closures.

## Dewey Street and Berkeley Street

The expanded Santa Monica district is clipped to [-810, -2070, 4120, 3980] local metres. Run `python extract.py sm` from geodata. The 2392 house number and Bluey's café POI from the OpenFreeMap snapshot project near [2431,2701] and [3685,528]. Entrances are adjusted to preserve pedestrian clearance and keep both building shells off the public roads. Reference for the stay is [Lovely Bedroom w/ Private Bath](https://www.airbnb.com/rooms/998664071482275120) and the street address supplied for the game. Reference for the café is [Blueys Kitchen](https://www.blueyskitchen.com/welcome), [photos](https://www.blueyskitchen.com/photos) and the [Santa Monica menu](https://www.blueyskitchen.com/santa-monica-all-day). The gallery covers more than one branch. Menu prices inform the game economy. The game distributes original geometry, signs, illustrations and game characters. No listing or gallery photos, logos, host details or floor plans were imported. Room geometry and the name Bubuey's are fictionalized.

## Highway 1 elevation and cover

From geodata, run `python ridge.py` with NumPy, Pillow, Shapely and mapbox-vector-tile. It projects the existing Census alignment back to geographic coordinates using the same Santa Monica tie as waypoints.py. The terrain samples use [Mapzen Terrarium elevation tiles](https://registry.opendata.aws/terrain-tiles/) at zoom 13, including USGS data. The RGB ground tint uses [USGS The National Map Imagery Only](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer) at zoom 14, resampled to 10 metres per pixel. Source imagery dates and lighting vary. The sparse atlas is 1,386 × 1,353 pixels. USGS and USDA NAIP imagery acknowledgments apply.

Roadside connections, bridge intervals, woods and building outlines derive from 80 OpenFreeMap zoom 14 tiles, © OpenStreetMap contributors, OpenMapTiles, under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The derived data is available as src/data/highland.json and via Map data. Keys in tiles are signed 320 m cell indices, X then Z. Within each cell 16 by 16 samples run X fastest with 20 m spacing. Each value is twice the elevation in metres plus the woodland flag. Access records give road metres, side and class. Elevations are smoothed terrain estimates. Lane count, speed cap, shoulders, retaining cuts, bridge design, trees, building details and roadside services are interpretations. No live highway status is implied.

## Scheduled residents and street detail

Santa Monica uses the existing OpenFreeMap extract credited above. The street painter infers at-grade crossings from intersecting road lines. The `rose` and `ocean-park` crossings added on 18 December 2026 take their position, bearing and widths from that extract. That they are signal-controlled is an assumption that was not checked against any source. House elevations, fences, driveways, curb parking, crosswalks and paint are illustrative. The business hours, characters, conversations, schedules and purchases are fictional game data. No individual travel records or shop transaction data are used.

### Santa Monica courtyard study

The [Santa Monica daytime menu](https://www.blueyskitchen.com/santa-monica-all-day) lists two addresses. This study uses 1814 Berkeley Street, distinct from the Mar Vista branch at 12825 Venice Boulevard. See also [Santa Monica Travel & Tourism](https://www.santamonica.com/restaurants/blueys-kitchen/) and [The Infatuation](https://www.theinfatuation.com/los-angeles/reviews/blueys-kitchen). The game follows the Santa Monica page's seven sections, 44 entries, printed prices and listed extras. The two house names change to the fictional brand. Ingredient summaries use new wording. GF marks reproduce menu labels only. The listed dual prices use inferred Regular and Large labels. Egg styles interpret the menu's “your choice”. These are fixed game prices, with optional game tips. The page lists 7 am to 4 pm on weekdays and 8 am to 4 pm on weekends. The simulation repeats weekday hours.

The gallery, public rental images and [Esri World Imagery](https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer) were visual references for the room, block context, setback, surface materials, parked vehicles, white tables, plants and fabric shades. The gallery mixes branches, so individual furnishings are an interpretation. The local map still supplies street data. No aerial imagery, photographs, maps from Google or exterior scans were bundled. Building heights, exact furniture positions, clearances, parking and façades are artistic estimates.


### Ocean Avenue and California Incline

The street geometry and alignment of California Incline come from the same OpenFreeMap / OpenMapTiles snapshot and OpenStreetMap contributors credited above. The revised clip includes 14,750 road lines and 33,228 source building features. These counts include clipped features. The junction anchors are in the rotated district frame. The gameplay gateway lies north of the lower junction. It maps to the existing coastal route origin, which preserves old saves and repeats roughly 1.4 km of the geographic alignment. The highway mileage and overview shoreline are approximate.

The rise of 22 m, approach, bridge and planting details, curb payment zone, local routines and building façades are authored estimates. The elevation is a local profile blended into the surrounding flat district. It is not a survey. No Google imagery or commercial city mesh was imported.

### Wanderlust · departure profiles

The two additional portrait shapes use the MakeHuman base linked under Driver, with [MPFB macro detail targets](https://github.com/makehumancommunity/mpfb2/tree/master/src/mpfb/data/targets/macrodetails) `asian-male-young.target.gz` and `asian-female-young.target.gz` under the [MPFB asset license](https://github.com/makehumancommunity/mpfb2/blob/master/LICENSE.ASSETS.md). The additional CC0 complexion sources are Light Skin Male Freckles by toigo in Skins 02 and Young Eurasian Female by onlytheghosts in Skins 01. The portraits are cropped, shaped and fitted to the existing eye anchors.

**Long01 by 04saken**, [MakeHuman Community Hair 01](https://static.makehumancommunity.org/assets/assetpacks/hair01.html), [Creative Commons Attribution 4.0](https://creativecommons.org/licenses/by/4.0/). The individual o4saken_long01.mhclo file specifies this license. The in-game adaptation binds the hair to the head, adjusts the length and crown, resamples the texture, supports tinting and compresses the geometry. This separate attribution applies to Long01 regardless of the collection label.

To regenerate the six additional files run `python3 art/travellers.py /path/to/hm08 /path/to/targets`. Use base.obj, skins01.zip, skins02.zip and hair.zip from the Driver links in the first directory. In the second directory save the two gzipped targets as male.gz and female.gz. The side part, garment meshes and fabric patterns are authored in groom.js and tailoring.js. The bag, prints, landscaping and reserved guest bay are invented set dressing. Their placement and the parking path have no survey accuracy claim.

## Traveler sculpting and the Malibu chapter

The creator reuses the MakeHuman HM08 head and skin sources described above. The new shape bank comes from [MPFB data targets](https://github.com/makehumancommunity/mpfb2/tree/0bf1118c5918b60c6f86c7ad7f05fa3cf1012613/src/mpfb/data/targets) by the MakeHuman Community, under the [MPFB asset license](https://github.com/makehumancommunity/mpfb2/blob/master/LICENSE.ASSETS.md) (CC0). Only the shape data is converted. MPFB and Blender are not runtime dependencies. See `art/mpfb-targets.json` for the 20 upstream paths and SHA-256 hashes. Run `python3 art/sculpt.py /path/to/HM08 /path/to/mpfb2` with the HM08 base.obj in the first directory and the MPFB repository tree in the second. The converter combines symmetrical targets and packs 15 independent controls in the UV-split portrait order, signed 16-bit XYZ in 10-micrometre units.

The new compass, layered locks, equipment, sightseeing guide, sound cues and marine animals are original work. The studio background uses the Wasteland Clouds sky credited above. The chapter uses the existing roads, pier frame and shore samples under their original terms. The Malibu Lagoon pin is the simulated road approach, derived from the road polyline via the coordinate conversion in `geodata/waypoints.py`. The [State Parks page](https://www.parks.ca.gov/?page_id=835) describes the real park. The timber overlook and guide are fictional. Country Mart and Malibu Village share a compact interpretation of Cross Creek with invented tenants. Neither the retail interiors nor the lagoon landing are surveyed replicas. The time of day, weather, people and wildlife are simulated.

The lagoon pool, wading birds, rushes and platform are original scenery. The wetland reserve excludes streamed house proxies within the authored buffer. Its shape is artistic and is not a surveyed hydrological boundary.

## Body fitting and patio study

The frame measurements reuse the CC0 HM08 body and young male and female MPFB targets listed above. See [MPFB](https://github.com/makehumancommunity/mpfb2) for the upstream tool. With the same verified inputs as the traveller build, run `python3 art/frames.py path/to/base.obj path/to/targets` from the repository root with NumPy installed. Name the compressed targets male.gz and female.gz. No Blender or avatar service runs in the game. The thumbnail sheet is rendered from the game's own models and retains their existing credits.

The [City of Santa Monica existing-site drawing, PDF page 17](https://www.santamonica.gov/media/Document%20Library/Topic%20Explainers/Santa%20Monica%27s%20Housing%20Progress/24ENT-0169%20%283025%20Olympic%20Blvd%20-%20Parcel%202A%29%20SB330%20Application.pdf#page=17) is the dimensional reference for the long café frontage (129.2 ft), patio strip (15.4 ft), building depth (40.2 ft) and height (12 ft). These dimensions describe the modeled portion of a longer complex. The seven playable stalls consolidate parking on the patio side for access. The drawing indicates seven spaces across the drive and a separate row of 21 along Berkeley. Position on the district grid, the guest space, adjacent buildings, doors, furniture, kitchen and service path are interpretations. No plan raster or street photography is shipped. Compare the [Berkeley daytime menu](https://www.blueyskitchen.com/santa-monica-all-day) for the food reference. Game prices and availability are a snapshot.

## Coast guide

The in-game guide contains original summaries and reading links in src/builder/pacificStories.json. Stories are curated snapshots, with no location tracking or live visitor information. Photo credits link to individual Commons file pages. The following photos are separate works, resized to WebP with their original licensing retained. Open a file page to see original dimensions, context and earlier edits. The album contains historical and nearby views as well as photographs of the exact stop.

The three Blueys Kitchen images reference the [café gallery](https://www.blueyskitchen.com/photos) only when viewed online. The business retains the rights to its gallery. These photographs are excluded from the game and source archives. The courtyard, tables and food are gallery illustrations. The gallery covers multiple locations. The address and Little Gordo ingredients come from [the Berkeley Street ordering page](https://order.toasttab.com/online/blueys-kitchen-1814-berkeley-st). The [daytime menu](https://www.blueyskitchen.com/santa-monica-all-day) lists Chagaccino. [Renude](https://drinkrenude.com/products/chagaccino) gives the preparation and ingredients. Neither a current supply agreement nor the branch’s exact recipe is confirmed.

* [aquarium.webp](https://commons.wikimedia.org/wiki/File:Aquariumofthebayexterior.jpg) · EditorAOTB2020 · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [barbara.webp](https://commons.wikimedia.org/wiki/File:Aerial-SantaBarbaraCA10-28-08_%28cropped%29.jpg) · John Wiley User:Jw4nvc - Santa Barbara, California · [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)
* [big.webp](https://commons.wikimedia.org/wiki/File:Central_Californian_Coastline%2C_Big_Sur_-_May_2013.jpg) · Diliff · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
* [bixby.webp](https://commons.wikimedia.org/wiki/File:Bixby_Creek_Bridge%2C_California%2C_USA_-_May_2013.jpg) · Diliff · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
* [bixbyold.webp](https://commons.wikimedia.org/wiki/File:Bixby_Creek_Bridge_1932..jpg) · Floyd Risvold, United States Coast & Geodetic Survey · Public domain
* [bridge.webp](https://commons.wikimedia.org/wiki/File:Golden_Gate_Bridge_as_seen_from_Battery_East.jpg) · Frank Schulenburg · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [cable.webp](https://commons.wikimedia.org/wiki/File:Cable_car_19_on_Hyde_Street%2C_July_2023.JPG) · Pi.1415926535 · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [civic.webp](https://commons.wikimedia.org/wiki/File:Santa_Monica_Civic_Auditorium.JPG) · Cbl62 at en.wikipedia · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
* [cliff.webp](https://commons.wikimedia.org/wiki/File:View_of_Pacific_Ocean_from_California_State_Route_1_in_Monterey_County%2C_California.jpg) · Intothewoods29 · Public domain
* [cove.webp](https://commons.wikimedia.org/wiki/File:CypressCoveTrail.jpg) · Janine Sprout · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [creek.webp](https://commons.wikimedia.org/wiki/File:MalibuCountryMart.jpg) · Koss Real Estate · Public domain
* [crissy.webp](https://commons.wikimedia.org/wiki/File:San_Francisco%2C_California.jpg) · Paxson Woelber · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
* [cruz.webp](https://commons.wikimedia.org/wiki/File:Santa_Cruz%2C_California_-_Boardwalk_%28cropped%29.jpg) · Matt314 (attributed) · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
* [fleet.webp](https://commons.wikimedia.org/wiki/File:SF_felluca_from_NARA_116.jpg) · Charles H. Townsend, Bureau of Fisheries, Department of Commerce and Labor · Public domain
* [fort.webp](https://commons.wikimedia.org/wiki/File:Golden_Gate_Bridge_tower_views_07.jpg) · Ɱ · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [gorda.webp](https://commons.wikimedia.org/wiki/File:Gorda%2C_California_2013-12-22_%28a%29.jpg) · Hydrargyrum · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
* [half.webp](https://commons.wikimedia.org/wiki/File:2009_aerial_view_of_Pillar_Point_Harbor_and_Bluff.jpg) · Doc Searls · [CC BY-SA 2.0](https://creativecommons.org/licenses/by-sa/2.0/)
* [harbor.webp](https://commons.wikimedia.org/wiki/File:Santa_Barbara_Downtown_%28may_2012%29_%282%29_%28cropped%29.jpg) · Pierre André · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [hotel.webp](https://commons.wikimedia.org/wiki/File:San_Francisco_Union_Square.jpg) · Lordsamp · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [hwy.webp](https://commons.wikimedia.org/wiki/File:Mugu_Rock_on_California_Route_1.jpg) · Timothy Pearce, edited by Daniel Case · [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/)
* [incline.webp](https://commons.wikimedia.org/wiki/File:California_Incline.JPG) · Tinton5 · Public domain
* [julia.webp](https://commons.wikimedia.org/wiki/File:McWay_Falls_Big_Sur_September_2012_002.jpg) · King of Hearts · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [lagoon.webp](https://commons.wikimedia.org/wiki/File:Beach_Scene_at_Malibu_Lagoon_-_Greater_Los_Angeles%2C_CA_-_USA_-_03_%286930664221%29.jpg) · Adam Jones from Kelowna, BC, Canada · [CC BY-SA 2.0](https://creativecommons.org/licenses/by-sa/2.0/)
* [lobos.webp](https://commons.wikimedia.org/wiki/File:Whaler%27s_Cove%2C_Point_Lobos%2C_CA%2C_US_-_May_2013.jpg) · Diliff · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
* [lompoc.webp](https://commons.wikimedia.org/wiki/File:La_Purisima_Mission.jpg) · John Bergez General Custer · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
* [malibu.webp](https://commons.wikimedia.org/wiki/File:MalibuAir.jpg) · Tillman on English Wikipedia · [CC BY-SA 2.0](https://creativecommons.org/licenses/by-sa/2.0/)
* [marina.webp](https://commons.wikimedia.org/wiki/File:Palaceofarts.jpg) · Philbertgray on English Wikipedia · Public domain
* [maritime.webp](https://commons.wikimedia.org/wiki/File:San_Francisco_Maritime_National_Historic_Park.JPG) · Sanfranman59 · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
* [monterey.webp](https://commons.wikimedia.org/wiki/File:Aerial_view_-_Monterey_CA_%28cropped%29.jpg) · Robert Campbell · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
* [morro.webp](https://commons.wikimedia.org/wiki/File:View_of_the_Morro_Bay_Rock%2C_from_the_Black_Hill_trail_copy.jpg) · Raleigh Littles · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [pacific.webp](https://commons.wikimedia.org/wiki/File:Pacific_Park_Enterance.JPG) · Saberwyn · Public domain
* [park.webp](https://commons.wikimedia.org/wiki/File:Palisades_Park_%28Santa_Monica%29.jpg) · Simon Cobb · [CC0](https://creativecommons.org/publicdomain/zero/1.0/)
* [pier.webp](https://commons.wikimedia.org/wiki/File:Pier_looking_south.jpg) · Caterpillar84 · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [pier39.webp](https://commons.wikimedia.org/wiki/File:Pier_39_in_2021.jpg) · Chris6d · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [pismo.webp](https://commons.wikimedia.org/wiki/File:Pismo_Pier_sunset_018_8x72.jpg) · iPismo · [CC0](https://creativecommons.org/publicdomain/zero/1.0/)
* [place.webp](https://commons.wikimedia.org/wiki/File:Santa_Monica_Place_Macerich.jpg) · Macerich · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
* [point.webp](https://commons.wikimedia.org/wiki/File:Malibu_Beach_Panorama.jpg) · www.gpix.at · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
* [ragged.webp](https://commons.wikimedia.org/wiki/File:Ragged_Point.jpg) · Eric Polk · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [seals.webp](https://commons.wikimedia.org/wiki/File:Northern_Elephant_Seal_rookery_at_San_Simeon.jpg) · Sanjay Acharya · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [sf.webp](https://commons.wikimedia.org/wiki/File:San_Francisco_centered_around_Market_St.jpg) · Podstawko · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [simeon.webp](https://commons.wikimedia.org/wiki/File:View_of_San_Simeon%2C_CA.jpg) · Doug Donaldson · [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/)
* [sm.webp](https://commons.wikimedia.org/wiki/File:Santa_Monica_Beach_01.jpg) · Cayambe · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [smp.webp](https://commons.wikimedia.org/wiki/File:Santa_monica_pier_entrance_evening.jpg) · web4camguy · [CC BY-SA 2.0](https://creativecommons.org/licenses/by-sa/2.0/)
* [square.webp](https://commons.wikimedia.org/wiki/File:Ghirardelli_Square_1.jpg) · Towerman86 at en.wikipedia · [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)
* [third.webp](https://commons.wikimedia.org/wiki/File:Santa_Monica_%E2%80%93_Third_Street_Promenade_%28a%29_06_Sept_2017.jpg) · Cayambe · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [tongva.webp](https://commons.wikimedia.org/wiki/File:Tongva_Park.jpg) · Mx. Granger · [CC0](https://creativecommons.org/publicdomain/zero/1.0/)
* [venice.webp](https://commons.wikimedia.org/wiki/File:Ocean_Front_Walk%2C_Venice_LA.jpg) · DanielMichaelPerry · [CC0](https://creativecommons.org/publicdomain/zero/1.0/)
* [ventura.webp](https://commons.wikimedia.org/wiki/File:Ventura_State_Beach%2C_Ventura%2C_California_8175278909.jpg) · Tony Webster · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
* [wheel.webp](https://commons.wikimedia.org/wiki/File:Ferris_wheel_in_Santa_Monica_CA_boardwalk_2009.jpg) · Melikamp · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)

### California Morning gesture curves

The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

[CMU database terms](http://mocap.cs.cmu.edu/faqs.php) permit copying, modifying and redistributing the data. [Subject 113, trial 15](http://mocap.cs.cmu.edu/subjects/113/113_15.amc) supplies two chair transfers. [Subject 13, trial 08](http://mocap.cs.cmu.edu/subjects/13/13_08.amc) supplies a drink gesture. The original trials are at 120 Hz. The shipped file contains selected normalized channels sampled from those trials, with endpoint drift removed. We scale their amplitudes and change their timing to fit the actor. No source captures are bundled. Run `python3 art/gestures.py /tmp/wanderlust-amc` with Python 3 and NumPy to verify source hashes and reproduce src/data/gestures.json. The notebooks, dishes, room additions, effects and new synthetic audio are original. The window treatment, clothing and characters reuse the previously credited models and surfaces.

## Pacific Dream elevation and invitation

The Palisades grid uses [Mapzen Terrain Tiles on AWS Open Data](https://registry.opendata.aws/terrain-tiles/) in Terrarium format at zoom 14, columns 2792–2799 and rows 6542–6544. See [Mapzen's source acknowledgments](https://github.com/tilezen/joerd/blob/master/docs/attribution.md) including USGS. Rebuild with `python3 geodata/terrain.py` from the repository root using NumPy, Pillow and curl. The script crops the 24 tiles and clamps negative elevations to sea level before quantizing in 0.25 m steps. The renderer only uses this layer inland, blends near the road and keeps the finer Malibu survey. The local projection, reference height, shoreline, grade, vegetation and street positions remain approximations.

The invitation reuses [MalibuAir.jpg](https://commons.wikimedia.org/wiki/File:MalibuAir.jpg) by Tillman on English Wikipedia, [CC BY-SA 2.0](https://creativecommons.org/licenses/by-sa/2.0/), converted to WebP and cropped by the UI. The adapted image retains that license. The shop, its stock, characters, prices, service and pier table menu are fictional.

## Point Dume to Ventura

The optional California Dream route uses the same continuous Highway 1 survey as the drive to San Francisco. Five trailhead references use OpenStreetMap features from OpenFreeMap in the existing road frame, with elevation estimates from the public AWS Terrarium tiles. Map and trail inputs © OpenStreetMap contributors, ODbL 1.0 (https://www.openstreetmap.org/copyright). Tile hosting by OpenFreeMap, based on OpenMapTiles. Source and attribution details for the elevation compilation are at https://registry.opendata.aws/terrain-tiles/ and https://github.com/tilezen/joerd/blob/master/docs/attribution.md. The grid derivatives and their recipe are included in the source distribution. Geographic derivatives retain their source terms.

Westward Beach Road and the El Matador approach use mapped points. The final alignments, bicycle handoff, connectors, grade smoothing, viewing rails, rest stop and parking are designed for play. The Pacific is rendered relative to the local road level. Elevation cells are resampled at 2 or 4 m, which does not imply survey accuracy at those scales. The arches, stacks, vegetation and inn are interpretations. These are game routes, unsuitable for real navigation.

## Continuous California survey

This edition expands the original 60 local building sectors to 660 nonempty sectors containing 34,787 oriented records. In the credits, “Coastal data” replaces “Malibu data”. Road geometry, land-use masks, building records and bridge anchors are derived in part from © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via [OpenFreeMap](https://openfreemap.org/) and [OpenMapTiles](https://openmaptiles.org/). Those database derivatives are offered under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The downloadable source includes the tile keys, public/geo, packed data, local transforms and processing scripts. OpenFreeMap planet 20261122_124456_pt, zoom 14. Land use is resampled, rectangles are fitted and culled, and estimated heights and architectural details are used. Street furniture, fields and building styles are interpretations.

Terrain comes from [AWS Terrain Tiles](https://registry.opendata.aws/terrain-tiles/) in Terrarium format, zoom 12. See the [Mapzen / Tilezen source attribution](https://github.com/tilezen/joerd/blob/master/docs/attribution.md), including USGS elevation sources. Colour is resampled from [USGS The National Map Imagery Only](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer), zoom 13. These are historical mosaics. The ground samples are not engineering surveys of the road surface. Route miles start at the game’s Santa Monica highway entrance and are not Caltrans postmiles.

The two procedural reinforced concrete arches use published span lengths from [Bixby Creek Bridge](https://en.wikipedia.org/wiki/Bixby_Bridge) and [Rocky Creek Bridge](https://en.wikipedia.org/wiki/Rocky_Creek_Bridge_(California)). Rib profiles, tower heights, approach supports and the channel offsets are estimates. Reference photographs are credited in src/builder/pacificPhotos.json and the in-game guide. The drive picker illustrates regions with nearby reference pictures, not a photograph at the slider coordinates.

### Road identification and aerial reference pass

The additional roadbook spans and named crossings in src/data/roadbook.json are © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via OpenFreeMap and OpenMapTiles, ODbL 1.0. See the Coastal data download for the machine-readable roadbook. geodata/roadbook.py processes the same z14 vector snapshot used for the coastal survey. It ranks nearby road segments by distance and heading every 48 m, votes across five samples, records intersections with named watercourses and projects nearby settlements onto the highway. Settlement centres can be up to 1,900 m from the line. A settlement marker does not establish a municipal boundary. Wayfinding boards, construction materials, vegetation and architecture are inferred from these data and regional styling. Sign positions, exits and traffic controls are not surveyed.

The road colour atlas and the north-up whole-mile references in the comparison page come from the same [USGS imagery service](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer). geodata/colour.py resamples the local z13 cache at 16 metres. Where higher detail or a landmark overrides it, local art still takes priority. The optional external Street View link passes a game coordinate and estimated heading when opened. The closest available panorama can differ from that coordinate. No Google image is included in the game or the comparison page.

### Registered highway and reference viewer

The coordinate offsets in src/data/registration.json, revised route in src/data/refined.json, and updated road names in src/data/roadbook.json are derived in part from © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via [OpenFreeMap](https://openfreemap.org/) and [OpenMapTiles](https://openmaptiles.org/), ODbL 1.0. The in-game database export includes the revised route and local registration corrections. The surface profiles use the same public Terrarium elevation tiles as the original survey. New locations retain the original trip-distance frame. The [alignment notes](lab/alignment.md) describe the local changes and inferred grades. The [agriculture notes](lab/fields.md) describe mapped boundaries and modeled plantings.

The independently loaded field viewer includes clipped USGS aerial colour, selected guide images and five additional photographs from Wikimedia Commons. Each photograph carries its individual credit, source and license in the viewer. See [sightlines](lab/sightlines.md) for the complete source list, operations and terms. Camera coordinates are Commons structured data (CC0) where present. No Google imagery is incorporated. Earth and Street View are optional external links. Game-to-viewer image transfers stay in memory on the player's device. The world sky uses the previously credited Poly Haven pure-sky captures. The lookout material pass reuses the existing CC0 cedar, brushed concrete and scrub materials.

## Microsoft building data licence

Community Data License Agreement - Permissive - Version 2.0

This is the Community Data License Agreement - Permissive, Version 2.0 (the "agreement"). Data Provider(s) and Data Recipient(s) agree as follows:

1. Provision of the Data

1.1. A Data Recipient may use, modify, and share the Data made available by Data Provider(s) under this agreement if that Data Recipient follows the terms of this agreement.

1.2. This agreement does not impose any restriction on a Data Recipient's use, modification, or sharing of any portions of the Data that are in the public domain or that may be used, modified, or shared under any other legal exception or limitation.

2. Conditions for Sharing Data

2.1. A Data Recipient may share Data, with or without modifications, so long as the Data Recipient makes available the text of this agreement with the shared Data.

3. No Restrictions on Results

3.1. This agreement does not impose any restriction or obligations with respect to the use, modification, or sharing of Results.

4. No Warranty; Limitation of Liability

4.1. All Data Recipients receive the Data subject to the following terms:

THE DATA IS PROVIDED ON AN "AS IS" BASIS, WITHOUT REPRESENTATIONS, WARRANTIES OR CONDITIONS OF ANY KIND, EITHER EXPRESS OR IMPLIED INCLUDING, WITHOUT LIMITATION, ANY WARRANTIES OR CONDITIONS OF TITLE, NON-INFRINGEMENT, MERCHANTABILITY OR FITNESS FOR A PARTICULAR PURPOSE.

NO DATA PROVIDER SHALL HAVE ANY LIABILITY FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING WITHOUT LIMITATION LOST PROFITS), HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE DATA OR RESULTS, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGES.

5. Definitions

5.1. "Data" means the material received by a Data Recipient under this agreement.

5.2. "Data Provider" means any person who is the source of Data provided under this agreement and in reliance on a Data Recipient's agreement to its terms.

5.3. "Data Recipient" means any person who receives Data directly or indirectly from a Data Provider and agrees to the terms of this agreement.

5.4. "Results" means any outcome obtained by computational analysis of Data, including for example machine learning models and models' insights.

## Coffeehouses and street detail

The three fictional businesses use the existing town lot and tenant extracts with the Microsoft and OpenStreetMap terms above. Doors and seating are estimated. The new furniture, signs and synthesized audio were made for this game. Existing pastry geometry, material textures, sky images, animation and actor assets retain their original notices. No candidate assets from the reuse review are bundled by this change.

## Pismo Beach Pier and Plaza

The deck axis, platform spacing, street approach and relative positions in
src/builder/waterfronts.json derive from [OpenStreetMap contributors](https://www.openstreetmap.org/copyright)
under ODbL 1.0. The approximately 361 m walking deck excludes the separate
landward approach. The openings, rail detail, material appearance, grading,
paving, plants, light fixtures, fishing gear, seating, shade structures and
illuminated lettering are original approximations. The park and shoreline
are simplified for play. Daybreak and Sundown are fictional businesses.

The [USGS National Map Imagery](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer)
and [Pismo Beach tourism office](https://experiencepismobeach.com/) imagery
served as visual references. No map tiles or tourism office photos were
copied into the game. See lab/pismoResearch.md for the local survey and
lab/waterfronts.md for the implementation and known differences. The
comparison gallery reuses iPismo's CC0 sunset photograph credited above.
The new environment reuses the bundled wood, concrete and sand scans,
the existing character rig and original Web Audio synthesis.

## Pismo Beach and Santa Cruz waterfronts

Street paths, shorelines, wharf outlines and approximate attraction locations in src/builder/cruzWaterfront.json are derived from © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via [OpenFreeMap](https://openfreemap.org/) under the [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The editable derived geometry is available at [cruzWaterfront.json](./cruzWaterfront.json). The registration, simplified geographic measurements and remaining approximations are documented in lab/cruzWaterfront.md. The two travel cards reuse the credited Pismo and Santa Cruz photographs above.

[Santa Cruz Beach Boardwalk](https://beachboardwalk.com/) and [Roller Coaster DataBase](https://rcdb.com/204.htm) provided descriptive references for the ride type, timing and dimensions. The track shape, boarding gates, homes, rooms, businesses, ride names, letters, seawall art and character routines are original interpretations. No source photographs, audio recordings or third-party ride models were added to the playable scene.

## Santa Monica municipal and amusement piers

The district uses the existing OpenStreetMap / OpenFreeMap extract described above. Rounded POIs use zoom 14 tiles 2798 and 2799 at row 6544, tile 2799 origin (563,973) and the district's 44° rotation. The two deck outlines and Pacific Wheel centre come from the district map. Local metres include the End of the Trail sign (−293,82), Pier Burger (−334,103), Funnel Cakes (−411,94), Pacific Wheel (−439,147) and West Coaster (−427,157). The game offsets service windows to the public side of each block. It simplifies the pier to a single level and leaves passages between the buildings. This is a historical interpretation, with no live construction or opening data.

[Pacific Park's wheel specifications](https://pacpark.com/santa-monica-amusement-park/ferris-wheel/) give an 85 ft wheel and a moving rate of 2.5 revolutions per minute. The game allows a solo rider for two continuous revolutions. The actual park has boarding stops and requires a companion. [West Coaster](https://pacpark.com/santa-monica-amusement-park/roller-coaster/) describes the 55 ft crest. The track spline, supports, speed, wheel mounting height and sight lines are artistic estimates.

[Pier Burger photos](https://pierburger.com/) informed the canopy, service windows and freestanding letters. The fictional Pier Patty counter uses a selection of the [restaurant menu](https://pierburger.com/menu) with original descriptions and prices in US cents. Other businesses, the funnel cake stand's recipes and prices, staff, kitchen hours and furnishing are interpreted. Only references were consulted. No restaurant photography or commercial marks were packaged. The Realism Lab also reuses the credited wheel and Pacific Park entrance photographs listed above.

## San Francisco Pier 39

The district uses the existing OpenStreetMap / OpenFreeMap extract and local metre projection documented above. The main deck and K-Dock float polygons are from that extract. Local points near the bakery (14, −636), mini donuts (−40, −628) and sea lions (−206, −520) guided placement. The service windows move to the promenade side of the shop footprints. The entrance, parking position, animal counts, canopy and bridge dimensions, benches and the precise ride position are estimates. This is a walkable interpretation with a widened passage and simplified storefronts. Upper galleries are scenery.

* [Pier 39, 2021](https://commons.wikimedia.org/wiki/File:Pier_39_in_2021.jpg), Chris6d, [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The existing WebP conversion is reused in Travel, the guide and the comparison gallery. Compare gables, balcony crossings and flower pots.
* [Boudin Bakery Cafe](https://www.pier39.com/boudin-bakery-cafe/) and [Trish’s Mini Donuts](https://www.pier39.com/trishs-mini-donuts/) informed Baydough and Trixie’s. The chowder, chili, fresh bread and donut bag or bucket are local specialties. Hours use the directory’s 10 am to 8 pm listing. The menus are abbreviated, with fictional prices, staff, signage and branding.
* [San Francisco Carousel](https://www.pier39.com/san-francisco-carousel/) guided the two levels, ring of mounts, lights and rear placement. Original simplified horses and geometric panels stand in for the varied animals and painted scenes. Ride time and operation are game choices.
* [Pier 39 sea lions](https://www.pier39.com/sea-lions/) informed the guide and activity. The game simulates a fixed haul-out with moving heads and breathing. It does not track live population, seasons or tides.

Pier 39 directory pages and photos were consulted for reference only. No images, recordings, models or logos from those pages are bundled.

## Golden Journey

Three additional Wikimedia Commons photographs appear in the album, guide and Realism Lab. The distributed WebPs have been auto-oriented, scaled down where necessary, stripped of metadata and re-encoded for browser delivery. The credited licenses apply to their respective photographs and derivatives. Original URLs and SHA-256 hashes are in src/builder/pacificPhotos.json.

* [Chinatown San Francisco gateway arch](https://commons.wikimedia.org/wiki/File:1_chinatown_san_francisco_arch_gateway.JPG) by chensiyuan, [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).
* [North Beach Columbus Avenue](https://commons.wikimedia.org/wiki/File:North_Beach_Columbus_Avenu.jpg) by Maxbatt at English Wikipedia, released into the public domain.
* [Lombard Street in 2020](https://commons.wikimedia.org/wiki/File:Lombard_Street_2020.jpg) by Christopher Michel, [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).

Neighborhood and guide references include SF Travel on [Chinatown](https://www.sftravel.com/neighborhoods/chinatown), [North Beach](https://www.sftravel.com/neighborhoods/north-beach) and [Lombard Street](https://www.sftravel.com/things-to-do/attractions/iconic-sf/lombard-street), [Golden Gate Hotel](https://www.goldengatehotel.com/) and [Santa Monica Travel & Tourism](https://www.santamonica.com/). Placement uses the existing district street and venue data. Local dressings, festival flags and hotel blade sign are interpretations. The Lombard gardens use the mapped bends on a simplified grade. Gate ornament, profiles, pillars and lights are authored estimates.

The eleven fictional kitchens occupy existing highway service pads. Their specialties, prices and staff belong to the game. Regional research included [Malibu Seafood](https://malibuseafood.com/), [Brophy Bros.](https://www.brophybros.com/), [Visit California on Solvang](https://www.visitcalifornia.com/places-to-visit/solvang/), [Splash Café](https://www.splashcafe.com/), [Giovanni’s](https://www.giovannisfishmarket.com/), [Linn’s](https://www.linnsfruitbin.com/), [Nepenthe](https://www.nepenthe.com/), [Carmel Bakery](https://www.carmelbakery.com/), [Old Fisherman’s Grotto](https://www.oldfishermansgrotto.com/) and [Sam’s Chowder House](https://www.samschowderhouse.com/). None of those businesses supplied artwork or endorsed this project. The Santa Ynez stop borrows a tradition from inland Solvang. It does not add the inland detour.

New planting rules are inferred regional mixtures on the existing terrain, land cover and canopy inputs. Field furrows, vegetation, haze and shadows are synthesized. A photo tagged as regional context may be many miles away or taken in a different direction.

### Southern coast driving study

The station intervals in `src/builder/sunCoast.json` are authored estimates
on the existing aligned road, in metres from the southern origin. They guide
planting and barrier style. They are not measured tree positions, a barrier
inventory or new lane geometry. The coast and park surfaces use the existing
road, coastal terrain, cover and reserves packs. The heights around parks now
convert the sea-level grid to the local road datum before blending.

The comparison viewer uses the local copies and author credits from
`src/builder/pacificPhotos.json`. See `lab/benchmarks/sun.json` for how each
view relates to the source. The eight photographs include regional references
and different viewpoints. No map screenshots or third-party meshes were added.

## Ventura and the Santa Barbara Channel

The [parallel rail extract](geo/coastRail.json) in the web build is derived from © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/) via OpenFreeMap. The corresponding source database is `src/data/coastRail.json` in this repository. From geodata, run `python3 parallel.py` with the same cached tiles and registration used for the roadbook. Each record gives road metres, signed lateral metres and a mapped bridge flag. Samples are 12 m apart in two windows around Rincon and the Gaviota Coast. The model omits gaps, crossings too close to the highway and branches. Deck heights, track construction and roadside planting are inferred. Guide distances use the existing roadbook town markers. The signs do not reproduce official exit numbers or locations.

The [Rincon Parkway North location](https://nrm.dfg.ca.gov/FileHandler.ashx?DocumentID=222498#page=117) anchors the camping area between Faria and Hobson. Parking and occupancy are illustrative. Regional references include [Olive Mill](https://www.sbroads.com/projects/olive-mill-roundabout.aspx), [Highway 101 project updates](https://www.sbroads.com/projects/construction-update.aspx) and the [California State Parks coastal guide](https://parks.ca.gov/pages/24317/files/cspinventura.pdf#page=3). These inform material and site choices. No photographs from these publications ship in the game.

## Central Coast road study

The OpenStreetMap / OpenFreeMap parallel extract described above also covers the approaches to Guadalupe, Nipomo Mesa and Grover Beach. See the survey windows in geodata/parallel.py and [the complete ODbL table](geo/coastRail.json). The Gaviota Gorge Tunnel interval follows the two registered roadbook stations at 187,368 and 187,512 metres. These are in-game distances along the shared alignment. The game fits one covered carriageway alongside the other. The cross section, portal stones, adjoining hill and lamp spacing are inferred. The geology and the unrepresented separation of the two roads are limitations.

The [northbound approach photograph](https://commons.wikimedia.org/wiki/File:Gaviota-tunnel.jpg), [Santa Barbara drive description](https://www.nationalgeographic.com/travel/article/santa-barbara-california-road-trip), [Lompoc drives](https://explorelompoc.com/blog/4-scenic-country-drives-in-and-around-lompoc/), [Oso Flaco trail account](https://angelusnews.com/voices/oso-flaco/) and [Pismo State Beach Monarch Butterfly Grove](https://parks.ca.gov/?page_id=30273) informed the road treatment. The grove represents an overwintering season. The gates, valves, tree locations and winter clusters are illustrative. The game does not report live butterfly counts or the current condition of the highway.

## Vehicle simulation

[Rapier JS 0.21.0](https://github.com/dimforge/rapier.js) by the Rapier contributors. The build uses the unmodified rapier3d-compat JavaScript module and embedded WebAssembly under the [Apache License 2.0](https://github.com/dimforge/rapier.js/blob/master/LICENSE). The full license accompanies the site in NOTICES.txt and is embedded in the offline game. No hosted runtime or additional vehicle assets are needed. The game-specific suspension and steering settings are original approximations.

## San Francisco grades, bridge setting and King City

The district and bridge elevation samples in `src/builder/districts/sf.json` use [Terrain Tiles on AWS](https://registry.opendata.aws/terrain-tiles/) in Terrarium format with [Mapzen / Tilezen source credits](https://github.com/tilezen/joerd/blob/master/docs/attribution.md), including the USGS. Run `python geodata/districtRelief.py sf` and then `python geodata/districtRelief.py sf --shore` in the project root with NumPy and Pillow. Local street axes follow extract.py. The street grid uses zoom 14 averaged onto 32 m spacing, in decimetres. The distant shore uses zoom 12 averaged onto 60 m spacing, in metres from the southern bridge origin, +Z along the span. Waterline taper, colours, junction rounding, waterfront transitions and level shop pads are rendering and gameplay decisions.

**Bush Street runs.** The eleven `streetRuns` in `src/builder/districts/sf.json` are generated by `tools/streetRuns.mjs` from `geodata/streetRuns.sf.json` and the San Francisco extract (© OpenStreetMap contributors, ODbL). Frontage intervals, the building lines, the service drive gap and storey counts derive from mapped footprints and their mapped or estimated heights. Street levels derive from the Terrarium grid above. Front type, wall colours, kerb and sidewalk widths, street trees, meters and parked cars are invented. No photograph or street-level imagery was used, and none could be fetched when they were made. See [the build-out note](lab/cityBuildout.md).

The [Golden Gate Hotel](https://goldengatehotel.com/) photos informed the 775 Bush Street bay windows, fire escape and sign. Neighbours and room plans are interpretations. Dimensions for the suspension span, approaches, tower and rail placement draw from the [Bridge District engineering statistics](https://www.goldengate.org/bridge/history-research/statistics-data/design-construction-stats/). The lookout uses the local OSM tower footprint and height, with details informed by [SF Recreation and Parks](https://www.sfrecpark.org/Facilities/Facility/Details/Coit-Tower-290). All these meshes were built here. [Hillbomb SF's map notes](https://github.com/Aarymanv/hillbomb-sf/tree/main/tools/map) informed the review of street-level transitions. No Hillbomb code, models, tiles, sounds or screenshots are bundled.

King City geometry in `src/data/king.json` derives from © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/), via [OpenFreeMap](https://openfreemap.org/). Rebuild with `cd geodata && python extract.py king` using tile 2679/6422 at zoom 14. The local origin corresponds to the charging POI, with the +X axis north and +Z east. [Tesla's directory](https://www.tesla.com/findus/location/supercharger/28415) supplies the 600 Canal Street address, count and peak rating. [Exit reference](https://www.iexitapp.com/map/4/california/2195/us-101-north/search/2294/tesla-charging-stations). The row arrangement, modelled hardware, landscaping and Crown Grill are illustrative. Game wait times are accelerated. The US 101 connectors are transfers, leaving the existing coastal survey intact.

The guide uses [King City station](https://commons.wikimedia.org/wiki/File:King_City_station.jpg) by Mjdestroyerofworlds under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The local 980 px auto-oriented WebP at quality 84 is resized and recompressed under that same license. The original file URL and SHA-256 are in `src/builder/pacificPhotos.json`. The photograph depicts the rail station.

### Bush Street frontage and ground contact

The [Golden Gate Hotel exterior](https://goldengatehotel.com/) is the reference for the narrow bay pair, relative heights of the shops, awning, gallery windows, brick return and uphill planting. The model uses original geometry and the existing glass, tree and vehicle kits. The photograph is not shipped. The estimated +4.7% grade toward local +Z is a fit to the district elevation grid near the frontage. The road datum is sampled under the street axis. Shop names, window displays, trees, parking dimensions and the cross-section are artistic reconstructions. The reference covers one face of the street. See [the lab notes](lab/bushStreet.md).

## Sound recordings, native Malibu

Every sound in the native game, apart from the music, is a real recording. The recordings come from [FSD50K](https://zenodo.org/records/4060432) by Eduardo Fonseca, Xavier Favory, Jordi Pons, Frederic Font and Xavier Serra, a collection of Freesound clips published under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Only clips that their makers released under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) are used. They were cut, filtered, levelled, looped and compressed by `tools/sound_bank.py` in Atum World following `godot/sound/recipe.json`, which holds the address, checksum and cut of each one. They are stand-ins for the real thing and none was recorded in Malibu: the horn is an Audi A1, the wipers and doors belong to other cars, and the car's motor hum is a pool pump's electric motor.

| Heard as | Recording | Maker |
| --- | --- | --- |
| Passing cars | [CAR PASS, Volkswagen Golf,  Medium speed, left to right, on gritty country road.wav](https://freesound.org/s/39120/) | Uganda |
| Water under the pier | [boat_on_the_dock.wav](https://freesound.org/s/55041/) | suonidigenova |
| Steps on sand | [Steps sand beach.wav](https://freesound.org/s/74924/) | epsilon24 |
| Tyres | [cars over segmented roadway.wav](https://freesound.org/s/84909/) | cognito perceptu |
| Car door opening | [Car_Door-Open_bulky.aif](https://freesound.org/s/86229/) | nmscher |
| Steps on wood | [Footsteps_Deck_Walking.aif](https://freesound.org/s/154663/) | crcavol |
| Gulls | [sea gulls.wav](https://freesound.org/s/166703/) | Snapper4298 |
| Passing cars | [nissan-leaf](https://freesound.org/s/170421/) | Eelke |
| Car door closing | [car door close.wav](https://freesound.org/s/173009/) | ninebilly |
| Gulls | [110713_01 seagulls (8).wav](https://freesound.org/s/174888/) | toiletrolltube |
| Gulls | [110728_01 (2) seagull.wav](https://freesound.org/s/174903/) | toiletrolltube |
| Wind | [Windy Canyon.wav](https://freesound.org/s/135447/) | ciccarelli |
| Crickets | [Crickets.wav](https://freesound.org/s/220281/) | michaeljblake |
| Passing cars | [MERCEDES passing medium speed.wav](https://freesound.org/s/241721/) | addiofbaddi |
| Charging plug | [12 V cap open.wav](https://freesound.org/s/244409/) | 961_Studios |
| Charging plug | [12 V cap Close.wav](https://freesound.org/s/244410/) | 961_Studios |
| Passing cars | [Car drives by](https://freesound.org/s/258002/) | DallasBass |
| Camera | [Nikon D800 Shutter 1_125 Sec with Lens.mp3](https://freesound.org/s/270878/) | spy15 |
| Passing cars | [Car Passing Suburb](https://freesound.org/s/275164/) | robotjay |
| Steady surf, foam | [waves_on_the shore.WAV](https://freesound.org/s/317658/) | ivolipa |
| Sipping | [Drink Sip and Swallow](https://freesound.org/s/320139/) | OwlStorm |
| Air heard in the car | [QF23 QANTAS A330 to Bangkok 3.WAV](https://freesound.org/s/320786/) | freesoundjon01 |
| Electric window | [Driver window down - Suzuki.wav](https://freesound.org/s/329610/) | LOVEBURD |
| Passing cars | [Vehicle Drive-By.wav](https://freesound.org/s/336205/) | Anthousai |
| Receipt printer | [epson receipt printer3](https://freesound.org/s/345056/) | azumarill |
| Passing cars | [Mini Van Drive-by.wav](https://freesound.org/s/345761/) | djtiii |
| Studio door | [open a sliding door.wav](https://freesound.org/s/347790/) | ZoraGr |
| Wipers | [Car Windshield Wipers](https://freesound.org/s/349188/) | weaveofk |
| Steps on paving | [Walking Steps](https://freesound.org/s/353615/) | timothy_neville |
| Car door closing, from inside | [car_door_close.wav](https://freesound.org/s/369051/) | AndrewAlexander |
| Road heard in the car | [Driving.WAV](https://freesound.org/s/369245/) | gabirel |
| Rain on the car | [Rain from Inside a Car](https://freesound.org/s/369492/) | blewis20 |
| Steps on tile | [Footsteps on tile.wav](https://freesound.org/s/371015/) | theshuggie |
| Leaves | [F8_wind leaves.mp3](https://freesound.org/s/371719/) | Iamgiorgio |
| Indicator | [blinkr1.wav](https://freesound.org/s/377286/) | 13GPanska_Sekera_Krystof |
| Cup set down | [hrnek položení.wav](https://freesound.org/s/377500/) | 13GPanska_Nalevajko_Filip |
| Rain | [Heavy rain.wav](https://freesound.org/s/380153/) | BonnyOrbit |
| Eating crisps | [Chomp on Chip.wav](https://freesound.org/s/382660/) | bbrocer |
| Crisp packet | [Chip bag rustled.wav](https://freesound.org/s/382661/) | bbrocer |
| Drinking water | [Human Drinking Swallowing Liquid Water](https://freesound.org/s/383742/) | deleted_user_7146007 |
| Car door opening | [Car Door Open and Close 01.wav](https://freesound.org/s/387983/) | DCPoke |
| Breaking waves | [Ambience EXT day beach medium waves splash (estoril portugal).flac](https://freesound.org/s/392647/) | corkob |
| Electric motor | [Humming Electric Sound.mp3](https://freesound.org/s/394731/) | jasonlee3071 |
| Tyres on a wet road | [Cars driving on a wet road (2).MP3](https://freesound.org/s/396489/) | macdaddyno1 |
| Flush | [Toilet Flush](https://freesound.org/s/418018/) | derjuli |
| Cold brew over ice | [pouring water in glass cup.wav](https://freesound.org/s/420867/) | swordofkings128 |
| Breaking waves | [sea 03.wav](https://freesound.org/s/425072/) | hmilleo |
| Breaking waves | [sea 02.wav](https://freesound.org/s/425073/) | hmilleo |
| Breaking waves | [sea 01.wav](https://freesound.org/s/425074/) | hmilleo |
| Horn | [Car Horn](https://freesound.org/s/431841/) | Audy_Leonard |
| Shop refrigerator | [Appliance - refrigerator running.wav](https://freesound.org/s/433860/) | jodybruchon |

## The player's car, native Malibu

The car is a 2025 Tesla Model Y Performance built from Tesla's published sizes and measurements taken from 43 photographs. No photograph, downloaded model or scan of this car is in the game or this repository. The photographs come from Wikimedia Commons under CC BY 4.0, CC BY-SA 4.0, CC BY-SA 3.0 de and CC0. They were taken by S5A-0043, Dllu, Ethan Llamas, Damian B Oh, Alexander Migl, M 93, JustAnotherCarDesigner, Ot, Kazyakuruma and Oq10pass. [Each title, author, licence and page](https://github.com/anka-ventures-labs/atum-world/blob/main/recipes/cars/model_y/photographs.json). Tesla and Model Y are trademarks of Tesla, Inc., which has no part in this game. The number plate is an original drawing.

The other cars on the road are that Model Y and five models that their authors share under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/):

* [Volvo S90 Recharge (Free)](https://sketchfab.com/3d-models/volvo-s90-recharge-free-9462b07c10244fd4a28d86846dc9e3a9) by lazercar: `volvo_s90`
* [FREE 1975 Porsche 911 (930) Turbo](https://sketchfab.com/3d-models/free-1975-porsche-911-930-turbo-8568d9d14a994b9cae59499f0dbed21e) by lionsharp (Lionsharp Studios): `porsche_930`
* [Land Rover Defender 110](https://sketchfab.com/3d-models/land-rover-defender-110-5773ec04488b46148816b5f7a9f3f44f) by meeww: `defender_110`
* [VW Van](https://sketchfab.com/3d-models/vw-van-718f8f0185bb4ce1b34242796b19418c) by jesseroberts: `vw_t1`
* [Jeep Wrangler 3D Model](https://sketchfab.com/3d-models/jeep-wrangler-3d-model-531f120594d946be8cd9d87b5095f856) by Suyogmodak: `wrangler_jk`

They come from the [Objaverse](https://huggingface.co/datasets/allenai/objaverse) copies. Atum World scaled them to the published size of the real car, thinned them, left out what cannot be seen from outside and gave them new paint, glass and lamps. The game names the authors under its key list. Neither they nor the makers of the cars have a part in this game, and all names and shapes of cars belong to their makers.

The people who drive them are nine adults of [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox), MIT, as is the cast. Atum World put them into a driving pose, left out their legs, thinned them, made their pictures smaller and added a plain wheel and seat. Its [recipes](https://github.com/anka-ventures-labs/atum-world/tree/main/recipes/people/rocketbox) name every file. The licence is in NOTICES.txt.

The petrol pumps and charging posts were built by Atum World from measures of photographs on Wikimedia Commons. No photograph and no downloaded model is in the game. The [post](godot/fixtures/charging_post/CREDITS.md) was measured in pictures by Panagiotis Katoikos and Mliu92, the [pump](godot/fixtures/fuel_dispenser/CREDITS.md) in pictures by TaurusEmerald and Tony Webster and in a model by alvaro932. What the pumps show and cost is invented. Tesla has no part in this game.

The car's fabric and leather are [Poly Haven](https://polyhaven.com/license) scans, CC0, reduced to small relief maps in `godot/vehicles/model_y/scans`: [Leather White](https://polyhaven.com/a/leather_white) by Rob Tuytel, and by colormass and Rico Cilliers [Rough Linen](https://polyhaven.com/a/rough_linen), [Jogging Melange](https://polyhaven.com/a/jogging_melange), [Scuba Suede](https://polyhaven.com/a/scuba_suede) and [Terry Cloth](https://polyhaven.com/a/terry_cloth).

## The houses along the beach, native Malibu

`godot/regions/malibu_fronts` holds the bodies of the houses between the highway and the beach. Their outlines derive from [LA County building outlines](https://services.arcgis.com/RmCCgQtiZLDCtblq/arcgis/rest/services/Countywide_Building_Outlines/FeatureServer) by Los Angeles County, whose terms grant a licence to copy, publish, distribute, adapt and exploit the data for commercial and personal use. The county gives them as they are and does not endorse this game. Only rings and row numbers are kept here, no names, addresses or parcels.

Heights, roofs, walls and hedges were measured in the laser survey [CA_LosAngeles_1_B23](https://registry.opendata.aws/usgs-lidar/) of 2023, courtesy of the U.S. Geological Survey's 3D Elevation Program, public domain. The colours of roofs were read off the NOAA photograph of 2010 named above for the beach.

`godot/regions/malibu_hillside` holds those on the other side of the highway, by the same outlines of the county and the same survey of 2023. The colours of their roofs were read off the photograph of 12 May 2022 by the [National Agriculture Imagery Program](https://naip-usdaonline.hub.arcgis.com/) of the US Department of Agriculture, public domain, tiles m_3411859_se and m_3411859_sw, fetched through Microsoft's Planetary Computer.

`godot/regions/malibu_trees` holds the trees on both sides: places, heights and breadths from the same survey of 2023, their greens from the same photograph of 2022. Which kinds grow there was read off the counts of [iNaturalist](https://www.inaturalist.org), and no picture of it is used. Leaves and bark are fourteen CC0 scans from [ambientCG](https://docs.ambientcg.com/license) and [Poly Haven](https://polyhaven.com/license), listed in `godot/regions/malibu_trees/plants/CREDITS.md`.

`godot/regions/malibu_shops` holds the names over the shops, all invented, and six fonts under the SIL Open Font License 1.1 from [Google Fonts](https://github.com/google/fonts), listed with their makers in its `CREDITS.md`.

Windows, doors, finishes and the colours of walls are invented on both sides. No house in the game shows the one at its address.

The plaster, boards, tiles and shingles on them are eight scans from [Poly Haven](https://polyhaven.com/license), CC0, listed with their makers in `godot/fixtures/walls/CREDITS.md`.

The surface of the native game's highway and its painted words and lines, in `godot/regions/malibu_road` and `godot/regions/malibu_highway/markings.json`, were read off the [emergency response imagery](https://storms.ngs.noaa.gov/) that NOAA's National Geodetic Survey took on 28 January 2025 after the Palisades fire, public domain, eight sheets of [2025_California_Fires/20250128a_RGB](https://registry.opendata.aws/noaa-eri/). Kept here is a grey sheet of how light the asphalt is, without cars, people, paint or anything beside the road. The stones are [Asphalt Floor](https://polyhaven.com/a/asphalt_floor) by eye-candy.xyz, published by Poly Haven, CC0. See [the notes](docs/godot-road-surface.md).

Its traffic lights, street lamps and buttons, in `godot/regions/malibu_highway/lights.json`, were read off the same photograph, and their sizes come from the Standard Plans of the California Department of Transportation (2024, revised April 2025), facts only, no drawing. The steps of those who cross are Microsoft Rocketbox's, MIT, credited in `godot/bystanders/lookout/CREDITS.md`. See [docs/godot-signals.md](docs/godot-signals.md).

Where its kerbs are painted and lowered, in `godot/regions/malibu_kerbs`, was read off the same photograph, and their section comes from sheets A87A and A88A of the same plans, facts only. See [docs/godot-kerbs.md](docs/godot-kerbs.md).

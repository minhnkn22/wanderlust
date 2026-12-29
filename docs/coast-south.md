# Highway 1 south to Gorda

The full installation carries seventeen consecutive stretches from Bixby through Plaskett, Willow Creek and Gorda. The centreline check measured about 82.5 km. The last two sections add 2.50 and 2.82 km. Willow Creek owns the deck that crosses the shared boundary. Gorda retains the road and both bridge walls. Its steepest eight metres have an 8.5% grade.

## Install and check

Start in `places/bixby`. Set `ATUM_STORE` to the folder holding the road packs. The new Gorda pack has 329 files. Its contents digest starts with `1e16e97d763a`. The seven house files, roadside description and swell come from this repository. If the private store lacks the pack, use the matching archive from the build delivery or [rebuild it](../places/bixby/sources/stretches/gorda/rebuild/GORDA.md).

```sh
python3 atum/tools/play/store.py get store.json
python3 atum/tools/play/store.py check store.json gorda willow_creek
PYTHONPATH=atum python3 -m tools.streets.profile game/data/road.json sources/stretches game/data/stretches "ref=CA 1"
godot --headless --path game --script ../tests/south_coast.gd
godot --headless --path game --script ../tests/onward.gd -- far both 14/16
godot --headless --path game --script ../tests/onward.gd -- far both 15/16
godot --headless --path game --script ../tests/onward.gd -- saved
```

The first Godot check puts a 1.95 × 4.88 m car on both sides of the highway at Plaskett, Willow Creek and Gorda. All 6,386 samples cleared the barriers. Within 120 m of the Willow Creek–Gorda boundary, the two maps disagree by at most 3.1 mm horizontally and 2.9 mm vertically along either lane. The traffic tests then take the same car across each end and back. After a change of terrain, run `PYTHONPATH=atum python3 -m tools.landscape.swell game/data/place.json game/data/road.json game/data/stretches` once for all seventeen.

## Source coverage


| Coverage | Source and terms |
| --- | --- |
| All three | [OpenStreetMap](https://overpass-api.de/api/interpreter), © contributors, [ODbL 1.0](https://www.openstreetmap.org/copyright). The two extracts are dated 29 December 2026. [USDA NAIP](https://www.usgs.gov/centers/eros/science/usgs-eros-archive-aerial-photography-national-agriculture-imagery-program-naip) and USGS 3DEP heights and surface models via [Planetary Computer](https://planetarycomputer.microsoft.com/api/stac/v1/search), public domain. [National Bridge Inventory](https://services.arcgis.com/xOi1kZaI0eWDREZv/arcgis/rest/services/NTAD_National_Bridge_Inventory/FeatureServer/0), public domain. Far sheets use [USGS elevations](https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/13/TIFF/current/) and Sentinel-2 L2A via the same catalog, free with attribution, contains modified Copernicus Sentinel data 2024. |
| A through Ragged Point and C north to Point Lobos | [Central California CoNED 2017](https://noaa-nos-coastal-lidar-pds.s3.amazonaws.com/dem/CA_Central_CoNED_DEM_2017_8657/), [USGS lidar](https://s3-us-west-2.amazonaws.com/usgs-lidar-public/), public domain. A uses CA_FEMA_Z4_B2_2018 and West Coast El Niño 2016. Check coverage again for each box. Measure Ragged Point's inn, walk and lookout. For C test the inward Bixby cut and remap saves on the transferred strip per end-to-end §5.2. No northern extension surveyed yet. |
| B California Incline to Malibu | Use NAIP 2022 and May 2024, USGS CA_LosAngeles_1_B23 and _2_B23 (2023), [Digital Coast](https://coast.noaa.gov/digitalcoast/data/coastalimagery.html) federal public-domain beach imagery and the native Malibu survey. Check image dates before use. [LA County LARIAC 2020](https://public.gis.lacounty.gov/public/rest/services/LACounty_Dynamic/LARIAC_Buildings_2020/MapServer/0), [county reuse terms](https://egis-lacounty.hub.arcgis.com/pages/terms-of-use), commercial adaptation allowed without warranty or endorsement. Request geometry, height and code only. Divided lanes, interchanges and the two existing endpoints need proof. No B work started. |

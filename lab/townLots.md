# Town footprints and street-facing businesses

The local model of H Street at Ocean Avenue in Lompoc had very few building shapes to work from. The existing OSM extract bundles some polygons in multipolygon features and has little roof coverage beside this junction. Its first pass also excludes buildings too close to a generously sized rectangle around the road. Simply adding more storefront styles cannot restore a missing corner. The new importer preserves exterior rings and passes them to the same street model that evaluates road clearance and collisions.

## Sources and terms

* Microsoft [Global ML Building Footprints](https://github.com/microsoft/GlobalMLBuildingFootprints) provides estimates of the shapes and heights visible in aerial imagery. Four United States quadkeys from the 2026-02-03 directory were used. [The manifest](../geodata/townLots.json) pins each HTTPS URL and SHA-256 checksum. Keep the [CDLA Permissive 2.0 licence text](townLots.license.txt) with any redistributed copy of these [derived lot rings](../src/data/townLots.json). See the [official agreement](https://cdla.dev/permissive-2-0/).
* The [business type hints](../src/data/townTenants.json) are keyed separately to the footprint IDs. These locations derive from © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), via [OpenFreeMap](https://openfreemap.org/) and [OpenMapTiles](https://openmaptiles.org/), under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The expanded extraction reuses 13 cached zoom 14 tiles from the edition in [get.py](../geodata/get.py), 20261122_124456_pt. The registered road and its existing source notices are in [DATA.md](../DATA.md). Credit both sources when distributing the assembled scene.

## Extent

The road windows extend 750 m by station on both sides of each centre. The lateral limit is now 375 m on each side of the unrounded road, up from 95 m. The 280 m increase on each side adds 3,235 candidate roofs and 34 business hints. All 956 original candidate IDs, coordinates, heights, outlines, frontage references and 54 original hints survive unchanged.

| Town | Centre station (m) | Earlier roofs | Expanded roofs | Height estimates | POI hints | Roofs at least 300 m from road |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Oxnard | 75,254 | 125 | 999 | 788 | 4 | 222 |
| Lompoc | 220,813 | 119 | 866 | 469 | 6 | 207 |
| Guadalupe | 270,693 | 134 | 304 | 257 | 1 | 34 |
| Pismo Beach | 296,362 | 244 | 598 | 536 | 60 | 87 |
| Santa Cruz | 600,435 | 334 | 1,424 | 1,366 | 17 | 261 |
| Total | | 956 | 4,191 | 3,416 | 88 | 811 |

The five sets of polygons have 22,943 exterior vertices. The lot file is 754,004 bytes and its separate business lookup is 5,832 bytes. Together they weigh 227,375 bytes as combined gzip JSON, an increase of 172,466 bytes. The same four Microsoft source files from the earlier run cover the enlarged area. Matching POIs used three more tiles from the existing OpenFreeMap cache.

These figures count candidates **before** clearance, duplicate suppression and visibility checks. A street with a known building shape may have no corresponding mapped business. Guadalupe and Pismo Beach have markedly fewer outer roofs on one side of the road. Retaining that uneven distribution avoids inventing buildings to reach a density target.

## Method and limits

1. [townLots.py](../geodata/townLots.py) reads the same [registered road](registeredRoute.mjs) used by the reference viewer. Nearest-point projection works in local geographic metres. The resulting station is interpolated back onto the playable alignment, preserving the local offset of the building. Registration corrections apply once. This avoids shifting every lot when the game origin changes.
2. X points east, Z south, distances are metres. Each record contains a stable ID for the pinned GeoJSON line, town, world centroid, road station, unclosed exterior offsets and either a positive estimated height or null. Signed area in X,Z is positive. The producer uses 1 cm storage precision, filters invalid or sub-35 m² polygons and omits courtyards. It removes edges below 1.04 m when the simplified area changes by at most 6%. Overlap beyond 0.05 m² favours the larger footprint. Nineteen candidates were eliminated for overlap. Adjacent businesses can share one roof record. Canopies, elevation differences and imagery age can shift apparent outlines.
3. [townTenants.py](../geodata/townTenants.py) matches supported mapped POI categories to a containing roof or its nearest edge within 3 m. It exports world positions and types for 65 roofs. No original business names, logos, floor plans or operating status are implied. At the southwest corner in Lompoc the data supports café and music uses on H Street. The two signs and decorative details are interpretations. The 2009 [street photo](benchmarks/highwayPhotos.md) and newer geodata have different observation dates.
4. Ten original geographic centroids were compared to the converted coordinates, one near the highway and one beyond 355 m in each town. The largest discrepancy was 0.058 m after simplification and rounding, which measures conversion loss only. Road alignment, actual curb position and building accuracy need separate validation. The source estimated heights between 2.50 and 14.97 m in this sample. The scene may use local overrides, substitute a regional height or suppress a building to keep a road open.

## Rebuilding and extending

Run these commands from the project root. The conversion uses Node, Python with NumPy and Shapely 2, curl and the existing mapbox-vector-tile environment. Use an external cache for the roughly 55 MiB of compressed inputs. No tile access is required during play.

```sh
python3 geodata/townLots.py /tmp/lotdata
(cd geodata && python3 townTenants.py)
node lab/townLots.mjs
(cd geodata && python3 townLots_qa.py /tmp/lotdata)
```

Add a stable ID and centre station to the manifest. Select the required zoom 9 quadkeys in [the Microsoft index](https://minedbuildings.z5.web.core.windows.net/global-buildings/dataset-links.csv), pin the file hashes and verify that each tile covers the requested windows. Keep windows short and disjoint. Regenerate storefront hints after any footprint change. The portable tests check references, ring orientation, edge lengths, centroid, station, POI assignment and the geographic probes. The Python test replays the 95 m import to verify that the earlier roofs and their business assignments survived widening, moves the origin, reverses outlines and rebuilds the expanded packs with changed ordering. Recheck route clearance in the game and capture both an approach view and a pedestrian view before approving a new town.

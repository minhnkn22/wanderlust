# Long Avenue to Bush Street · 31 December 2026

The 7,350.985 m road leaves Fort Point on Long Avenue, turns left onto Lincoln Boulevard, continues via Presidio Boulevard and Presidio Avenue, then turns left onto Bush Street at about 4,172 m. It approaches the Golden Gate Hotel from the west. This is a driving corridor with side-street scenery. Turning off it needs a junction network.

## Integration

Use Atum World `5ab18f9db7a76a35530c04b8f5e2213da4cae3f1`. Open `res://data/through/city/index.json` with `onward/profile_road.gd`. Keep the index and its `links` file local (18,852 + 5,587 bytes). Supply the same directory for local play or the corresponding Later folder in a browser. Each section needs exactly its `file` and `land`. Read the hashes, filenames, `at`, `shift`, station bounds and `stamp` from the index. The link table extends driving lanes 300 m across joins. Total size is 554,732 bytes before transport compression.

| Section | Stations (m) | Rows including seam | Buildings | Profile + land (bytes) |
|---|---:|---:|---:|---:|
| city_lincoln | 0–1921.924 | 675 | 91 | 119980 + 57909 |
| city_presidio | 1921.924–4475.875 | 627 | 834 | 130682 + 58554 |
| city_bush | 4475.875–5891.875 | 237 | 829 | 62931 + 19304 |
| city_nob_hill | 5891.875–7350.985 | 244 | 666 | 61045 + 19888 |

Set `road.options.side = "right"`, `speed = 10.0` m/s, `fronts = index.fronts`, `aprons = index.aprons` and pass the regional planting and material settings before opening. The smoke fixture uses cypress on W, alder on T and coyote brush on C. These species stand in for mixed city planting. Keep the tree colour filter off on T because city pavement surrounds many observed street trees. Cover codes are O ocean, G grass, W woods, S sand, U urban, B bare, T trees and C scrub. Display the map credits and include the derived data licence with distribution.

**Use the index's `story_stations_m` for transitions.** Increase station toward the hotel, using `pose_at(m,1)`. Use `pose_at(m,-1)` on return. Do not put a stationary car right at an open end. A test at 1 m stalled with the rear wheels off the survey. Allow at least 3 m for the whole car. The first left turn begins immediately, so enter slowly.

| Story station | Step | Approximate XYZ in current profile frame | Bearing clockwise from north | Story connection |
|---|---:|---|---:|---|
| sf_fort 5.5 | +1 | −580.638, 26.800, −380.459 | 212.40° | Leave Long lane 6 southwest |
| sf_fort 5.5 | −1 | −578.024, 26.800, −378.799 | 32.40° | Enter Long lane 7 northeast |
| sf_bush 7345.984839067522 | +1 | 797.310, 51.900, −139.645 | 80.82° | Enter Bush lane 43 eastbound |
| sf_bush 7345.984839067522 | −1 | 796.774, 51.900, −142.962 | 260.82° | Return west on the profile only |

The forward poses project to Fort town (410.334, 26.800, 397.609) and Bush town (−87.996, 51.900, 37.808), within 0.43 m and 0.01 m of the specified car anchors. The Long turn is already starting at the transfer, about 18° left of the original straight lane. Align the returning car to the story lane. Bush is one-way in the story map. The reverse profile lane is a game concession. Never ask the Bush street network to route west on it.

## Offline rebuild

Run from the Wanderlust root. Use the pinned engine tooling when available or supply the matching upstream checkout. Verified with Python 3.14.9, NumPy 2.5.5, SciPy 1.18.1, Pillow 13.0.0 and Shapely 2.2.0. No source download, server, runtime library or import of game assets is needed.

```sh
src=places/bixby/sources/through/san_francisco
work="$HOME/Wanderlust-native/work/through/sfcity"
py="$HOME/Wanderlust-native/tools/py/bin/python3"
export PYTHONPATH="$HOME/anka-world" PYTHONDONTWRITEBYTECODE=1
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
"$py" "$src/build.py" --work "$work"
"$py" "$src/check.py" --rebuild "$work"
```

The source survey is temporary. The script packs it with Atum's `profile.pack`, builds the triangulated land with `profile_land.prepare`, clips the crossings and sidewalks to that deck, then calls `profile_links.prepare`. The default output is `places/bixby/game/data/through/city`. Both Python scripts accept `--out DIR`. For an intentional source change use a fresh output directory, inspect the new catalogue, then replace the previous packets together. The shared packer preserves old hashes and the reproducibility test rejects extras.

For the coordinator's separate Godot 4.7.2 verification host, copy the engine's `project.godot` and `addons/anka_world` into a small scratch project, then copy the two GDScript fixtures there. Use absolute paths for their arguments. Run `tests/drive_sections.gd` as a SceneTree with `city` after `--`. For `views.gd` use Compatibility at 640 × 360 and pass the city folder, existing output folder and absolute `places/bixby/game/assets/plants/big_sur` path after `--`. No editor import is needed. The views use plain lighting to isolate the geometry.

## Survey and rights

- The alignment, building outlines, height tags or estimates, ground cover and side roads use the existing `src/data/sf.json` district. Invert `geodata/extract.py` using the district's tile, origin and rotation in `src/builder/districts/sf.json`. The underlying z14 [OpenFreeMap](https://openfreemap.org/) snapshot 20261122_124456_pt uses the OpenMapTiles schema. © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). The derived city database is offered under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The existing `public/geo` coastal sectors have a different frame and were excluded to avoid duplicate buildings.
- Ground comes from [Mapzen Terrain Tiles](https://registry.opendata.aws/terrain-tiles/) with [USGS elevation attribution and public domain terms](https://github.com/tilezen/joerd/blob/master/docs/attribution.md). Use the four cached 14-2619/2620-6331/6332 tiles in `geodata` and the two Terrarium tiles stored here. On 31 December 2026 the [6330 tile](https://s3.amazonaws.com/elevation-tiles-prod/terrarium/14/2618/6330.png) had SHA-256 `7ff82716abb729a2afdeca966665ae84f12b4890627eff4bb6aaa42251006c3c` and [6331](https://s3.amazonaws.com/elevation-tiles-prod/terrarium/14/2618/6331.png) had `be9383c76dcf7f20b965fd1270c1b15cdfd0fb136519d77e1c99e3dcd47177ae`.
- The [Bush survey](../../streets/sf_bush/README.md) and `sources/stretches/sf_gate/map/heights.npz` supply local USGS 3DEP laser heights (CA_SanFrancisco_1_B23, 2023, public domain). Blend over the outer 24 m into the wider DEM. Use approximate NAVD88 metres and the Fort scene's NOAA 9414290 mean sea level of 0.97 m. Only a few outer sections of the terrain touch water. No surf line or bathymetric survey is claimed. Colour is bilinear sRGB sampled from the existing [USGS aerial imagery](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer) tiles `geodata/air-13-{1309,1310}-{3165,3166}.jpg`, as credited in [DATA.md](../../../../../DATA.md).
- City and County of San Francisco [Building Footprints](https://data.sf.gov/resource/ynuv-fyni.json) from the Bush survey take precedence near the hotel. The [Street Tree List](https://data.sf.gov/resource/tkzw-k3nq.json) supplies the 625 coordinates in `trees.json`. Both use [PDDL 1.0](https://opendatacommons.org/licenses/pddl/1-0/). On 31 December 2026 the tree query selected treeid, longitude and latitude in treeid order where longitude was between −122.451 and −122.409 and latitude between 37.783 and 37.793, limit 25000. Of 8,903 results retain lon/lat pairs within 20 m of a station, SHA-256 `76268a711b7135da40e6e60a0eaaf93420a64f88980829ee6ad0d91336e553cf`. These indicate tree cover within 3.8 m. Dark green aerial patches within broad grass polygons also suggest trees. Actual roots depend on section sampling, paving, obstructions and regional planting density.

## Measurements and limits

The builder works east and south in Fort town metres, then returns WGS84 coordinates for Atum's successive local frames. Named street ties select clipped map segments, including the short gap at the Lincoln roundabout. The last 90 m fit the Bush survey. Gaussian smoothing at 9 m and 14 m at the Bush turn takes the sampled centreline at most 5.19 m from the joined input. The minimum estimated radius is 12.13 m. Widths use the story's 3.05 m and 3.36 m lane sizes with inferred 3.30 m lanes between them. Bush's 10.08 m carriageway becomes two lanes with extra kerb space. Side-street aprons extend up to 75 m. They omit signals, crossing traffic and parking.

Road height follows a 15 m Gaussian filter on the median of the centre and two lateral samples, tied to the two story heights. Elevation spans 12.69–99.27 m. Grade spans −10.65% to +11.25%. The residual against that median has 0.097 m RMS and 0.432 m peak. This measures smoothing, not absolute vertical accuracy. Footprints become inset oriented rectangles. The closest building is 8.19 m from the centreline. The renderer accepted 2,417 of 2,420 boxes, skipping three without supported terrain corners. Façades use the Bush palette and Atum patterns. Details, heights without surveys, exact species and the visible street widths remain estimates.

The offline rebuild matched every byte. A Godot fixture checked 14,692 car poses with a 2.02 × 4.88 m footprint including all three seams both ways, drove each section with the real driver at 30 Hz, and loaded eight deferred packets on return. It models the browser byte queue without HTTP. Four fixed views at 850, 2350, 4700 and 6880 m showed the woods, open Presidio, residential street and dense blocks. The M2 Compatibility fixture reported 479047, 319743, 291678 and 192099 primitives respectively. No frame rate or integrated browser result follows from this. The coordinator owns the story transitions, full game checks and distribution.

All simulation, geometry, foliage and streaming systems remain upstream. The local work is the SF district projection, street choices, regional measurements and appearance. A second district using this legacy rotated extract would justify moving the inverse projection into the shared importer.

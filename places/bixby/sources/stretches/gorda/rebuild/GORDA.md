# Gorda controlled rebuild

Only the derived game files under `game/data/stretches/gorda` are runtime data. The neighbouring stretch is Willow Creek. Their common coordinate is 53,120 m south in the Big Sur frame. The same line is Willow Creek +1,088 m and Gorda −1,024 m. Positions in the Gorda frame are 768 m west and 2,112 m north of those in the Willow Creek frame. Subtract those amounts from Willow Creek local X and Z when moving south.

## Measurements and rights

* Road topology and buildings come from the 29 December 2026 extract of [OpenStreetMap](https://www.openstreetmap.org/copyright), © OpenStreetMap contributors, [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Compare the recorded map SHA-256 before applying adjustments. Offer the derived geographic database when distributing it.
* [USGS CoNED](https://www.usgs.gov/special-topics/coastal-national-elevation-database-applications-project) Central California 2017, served by NOAA, provides 79.3% of the 2 m topobathymetric grid. [USGS 3DEP](https://www.usgs.gov/3d-elevation-program) 1/3 arc second tile n36w122 supplies the rest. These federal data are public domain. The 2,241 by 1,857 grid samples are metres in NAVD88. NOAA and USGS observations can differ along their boundary.
* USDA and USGS, [The National Map Orthoimagery](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer). The service metadata describes a June 2024 refresh. The dates of individual exposures vary. These public data supply the RGB measurements. The recipe uses one image mosaic, sampled into the local metre grid at 1 m and resampled at 0.4 m near the road. Neither a second summer nor an infrared channel was available. Finer output spacing does not imply a finer source. The compiler removes roads and compensates for sunlight before deriving ground colour. The source imagery and temporary crops are excluded from the game files.
* [USGS 3DEP public lidar](https://registry.opendata.aws/usgs-lidar/) point surveys CA_FEMA_Z4_B2_2018 and USGS_LPC_CA_WestCoastElNinoUTM10_2016_LAS_2017 supply vegetation and house observations, in that order. These are public-domain federal measurements. The recipe reads the EPT point files directly, more densely near roads and buildings. It measures the median class 2 ground difference against the shared height field before estimating growth over ground. Tree species, roof completions and the placement of crash barriers by the drop beside the road are estimates.
* Both mapped bridge ways at the northern edge are shared with Willow Creek. The source for the seven-span deck is the public-domain National Bridge Inventory, Willow Creek number 44 0066. The hillside slab and the adjoining lanes use Willow Creek’s measured alignment. The transition onto the local photograph takes place over 190 m, well south of the seam. The second image season remains implicit in the original Willow Creek corrections.
* The lidar fit suggested six building corrections. Five increase roof coverage from 64–81% to 88–97% of their outlines while leaving at least 11.55 m from the lane edges and 4.12 m from a neighbouring building. They are in `roads.json` under `changes.shift`. The sixth, way 924323312, would extend 1.3 m beyond a service lane edge. Its mapped position stays. The original and proposed fits are in `input/house-registration.json`.
* Keep the survey credits visible with the other map and material credits. A map of a different year or a service with replacement imagery can produce different geometry. Review the deltas before distributing any replacement.

## Repeat from the existing place plans

The USGS source supplies three visible bands. Its RGB ground follows the normal Atum colour tool. A separate vegetation field uses two visible-colour contrasts, brightness and lidar height. The method estimates the green fraction, without generating a false infrared channel. It learns those fractions against the existing Willow Creek ground pack, where NAIP supplied the fourth band. Whole 96 m blocks of the overlap are withheld to measure agreement. The common area uses the measured Willow Creek vegetation up to the ownership seam and blends into the estimate over 96 m. No RGB values are changed by the vegetation step. The source SHA-256, error measurements and the share covered by vegetation are in `input/greenness.json`.

An independent check compares visible ground colour across the ownership line with twelve one-metre transitions in each of the neighbouring photographs. It tests land above 2 m within the common area. When the join exceeds the largest neighbouring mean difference by more than half a colour step, the earlier registered photograph supplies the colour up to the cut. The two registered colours then blend in linear light over 96 m. This also tapers over 96 m at the far eastern edge of their shared coverage, beyond the owned area. All colours outside that strip and the northern overlap retain the normal Gorda ground recipe. The `colour_registration` field in the same report gives the observed result before texture compression.

The 29 December build measured 1,627 land pairs across the cut. Their mean absolute colour change fell from 20.43 to 5.27 sRGB byte values, compared with a maximum of 5.62 for ordinary neighbouring rows. For the green coverage estimate, 733,010 withheld samples gave a mean absolute error of 0.1553 on the 0–1 scale. At the growth tool's 0.12 threshold the green intersection divided by the union was 90.18%. These measurements compare two surveys in their common area. The southern part of the pack is an extrapolation.

On 31 December the saved archive was missing from the road store. The original map and 553 laser files gave the same coverage and elevation range using Atum World 5ab18f9d on Apple Silicon. The new 329-file pack has content hash `10bb078de12a2543a57da09465d980384e2c6fd964bde0782d3613ac1d86a3dd`. Street triangulation differs by ten triangles and the lane file has a new hash. The newly prepared pack passed the integrated seam tests, using the existing tracked houses, swell and verge. See [the second build record](gorda-mac.json). Keep the December 29 report as the historical reference.

Use the matching Atum World tools for measurement, streets, landscape and houses, with their pinned Python and street compiler dependencies. The measured build used Python 3.12.14, NumPy 2.3.5, SciPy 1.16.3, Shapely 2.1.2, Pillow 11.3.0, laspy 2.7.0 and lazrs 0.9.0. Use the shared roadside tools for the verge. The small source inputs are the existing Gorda plans, the matching map extract, the house style and the shared roadside rules and verge command. Keep the same town coordinate system. The supplied `roads.json` uses one service mosaic and incorporates the five accepted building corrections. The individual source URLs and SHA-256 values are recorded alongside the scratch inputs.

Run one phase at a time in an isolated directory. The following scripts use relative input and output paths. Use Atum World `009c4c21c40d740e82d2162e630e9364f8ccc452` for the compiler. This revision includes the sparse grading improvement from `f184506`. Its grader is byte-for-byte identical to the one used during this build, which started from `23b4795` before the improvement landed. The other measured build phases use unchanged modules.

In an empty working directory, set `BIXBY` to the absolute path of the installed `places/bixby` and `ATUM` to its `atum` folder. First restore the Gorda map and Willow Creek pack from the road store. The installer excludes house files, roadside geometry and swell because Git tracks them separately. Copy the inputs into this work directory so that the compiler cannot modify the running game. Keep the original report for comparison.

```sh
(cd "$BIXBY" && python3 atum/tools/play/store.py get store.json gorda_map willow_creek)
mkdir -p sources/stretches input
cp "$BIXBY/sources/stretches/gorda/rebuild/input/house-registration.json" input/
cp -R "$BIXBY/sources/stretches/gorda" "$BIXBY/sources/stretches/willow_creek" sources/stretches/
cp "$BIXBY"/sources/stretches/gorda/rebuild/*.py .
export PYTHONPATH="$ATUM"
export WILLOW_PLANS="$BIXBY/sources/stretches/willow_creek"
export WILLOW_GROUND="$BIXBY/game/data/stretches/willow_creek/ground.webp"
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1 RAYON_NUM_THREADS=1
export NUMEXPR_NUM_THREADS=1 OPENCV_FOR_THREADS_NUM=1 OPENCV_OPENCL_RUNTIME=disabled
export GDAL_NUM_THREADS=1 GDAL_CACHEMAX=48 MALLOC_ARENA_MAX=2
mkdir -p sources/road
cp "$BIXBY/sources/houses.json" sources/
cp "$BIXBY/sources/road/verge.py" "$BIXBY/sources/road/roadside.json" sources/road/
python3 check.py images lidar
python3 -u data.py
python3 greenness_test.py
python3 colour_joint_test.py
python3 -u compile.py roads align crossings streets
python3 house_check.py
python3 -u compile.py houses colour bridges growth shore verge
python3 limited.py python3 verify.py
```

The historical `aerial*.json` plans supply grid dimensions and coordinate systems. The RGB sampler uses only the URLs in the source manifests for the new mosaic. The original plans’ exposure dates and NAIP download locations do not describe this substitute. Keep the USGS notices and the new source manifests with this version.

When working from a different map, inspect the optional `python3 compile.py shifts` report before accepting any new correction. Check intersections with roads and other footprints. Rebuild the calibrated lanes after changing the plan.

The shared stretch list and other packs stay outside this directory. Add the completed Gorda directory to the other native stretches. The inventory records separate hashes for the ordinary stored payload and the full runtime directory, including the independently managed houses and roadside. Both use names relative to the place root, beginning with `game/data/stretches/gorda/`. Neither includes swell. Build swell over the complete restored road exactly once. Run the integrated driving, saved-game and graphics checks in the assembled game. The offline seam checks exercise the actual street network and ground reader between the two pieces in each direction.

Preserve `floor.webp.import` and `ground.webp.import` in the stored payload. These two short texture settings files are part of the ordinary pack under the existing Willow Creek rules. Keep `sources/stretches/gorda/map/map.osm` in a separate map pack. The `holds` and `leave` fields and the map pack's independent hash are recorded in `gorda-report.json`. The writer uses the shared Atum store file selector to derive them.

# The California approaches

A trip can use several kinds of map without changing car, controls or save. Santa Monica and Bush Street are towns. The 17 sections of Big Sur and Fort Point use Atum World's detailed Road. For the long, narrower surveys between them, ProfileRoad uses the same Ride, road interfaces, driving lanes, traffic rules, feet, materials and sea. The lighter road between Long Avenue and the hotel has its own [survey](san_francisco/README.md).

## Rebuild

From `places/bixby`, with Node 24, the Python packages used by the existing geography tools and the pinned Atum tools present, use a fresh output folder. No network requests are made by this conversion.

```sh
python3 engine.py
python3 sources/through/coast.py build/through
python3 sources/through/register.py --check
python3 sources/through/highway_lanes.py --check
python3 sources/through/verify_survey.py
```

Compare the south, central and north directories to the corresponding folders in `game/data/through`. For intentional changes, replace each directory as a unit and run the registration tool without `--check` after rebuilding the city as well. The index hashes its two packets per section and the lane links. The Python packer retains superseded files in an existing directory, so never pack new content over an old runtime folder. Use `--leg south --limit 23000` for a small trial only. The 31 December build used Python 3.14, NumPy 2.5.5, SciPy 1.18.1, Shapely 2.2.0 and Pillow 13.0.0. Triangulation and compression can differ on other platforms.

## Sources and estimates

- The [California data record](../../../../DATA.md#continuous-california-survey) details the repository's US Census TIGER/Line alignment, OpenStreetMap corrections and land cover via OpenFreeMap, Mapzen Terrain Tiles and USDA and USGS National Map photography. © OpenStreetMap contributors. The derived geographic database is provided under ODbL 1.0 with source in this repository. See the original notices and attributions in DATA.md. No street photographs, streaming map API or proprietary video are required.
- `spine.mjs` reads the existing alignment with its corrections and the road deck in metres from the browser edition. Its historical station selects the matching photographs, hills and buildings. The converter recovers latitude and longitude using the same tie and accumulated eastings as `geodata/alignment.py`. Atum measures the rounded road again in each successive tangent plane. Positive offsets lie to the right going north. Route distances can differ slightly from the historical odometer.
- Ground near the centreline uses the 32 m height atlas and 16 m colour atlas. The 64 m range atlas extends the view to 5.4 km on either side. Where the imagery ends we extend the last available colour. Open water in the range atlas is a mask with an estimated depth. Waves in these sections and the ground under buildings are estimates. Big Sur retains its detailed seabed, swell and two-metre ground survey.
- The building sectors supply oriented footprints and heights. We reject buildings too close to the road and infer their finishes from regional styles. Cover, colour and grade inform the choice of trees and scrub, their density and the placement of safety rails. They are not a tree or barrier census. The open road uses estimated lane widths and shoulders, mapped lane counts where verified and road class elsewhere, one guided lane per direction, additional drivable lanes and the original marked bridges. Junction corners are rounded and the approach to Long Avenue interpolates the last few hundred metres to the surveyed entrance. Side streets, interchange ramps, medians, individual storefronts and every real structure have not been reconstructed.
- `stops.json` names the marked places and candidate rest sites from the existing roadbook, land mask and building sectors. The twelve services along these approaches are invented for the game. Their locations describe the road, not real charging equipment. `register.py` projects each one into its own section. The older Highway 1 service survey remains independent.
- The `central` profile covers the part of Big Sur that may be missing in a smaller installation. The connection plan selects the most detailed installed continuous road at load time. A failed HTTP request never silently replaces an installed section.

## Checks and limits

An assisted charge can offer a break at a particular stop. Set `rest_after_charge_min` on a charging stop in [stops.json](stops.json), then rebuild the registration. It must be a positive whole number of minutes. The stop and duration are authored for this trip. The existing car-rest calculation handles the clock, energy and other needs. Manual charging, cancelling before full charge and stops without this field keep their usual behaviour. The player can press G during the eight seconds after charging to leave immediately.

Pismo Dunes is the first use. The earlier assisted itinerary made a two-hour stop near Santa Cruz during sunset. Raising the threshold for seeking a rest still missed the campgrounds further south. The new break uses the same pull-in that the car already makes for power. It changes neither the solar model nor the rate at which the clock advances on a moving road. `tests/whole_day.gd` checks the angle of the sun as the car passes the evening camera. The player can reach that point under very different light.

Run `tests/through.gd` on a copy of the game to approach each change of map, carry the driver through it and return. Run `tests/drive_sections.gd` for per-metre deck, clearance, streaming and direction checks over the longer approaches. Both use Godot 4.7.2. The latter accepts one or more leg names after `--`. Keep the separate southern survey and travel tests. Place transitions use the existing loading curtain. Normal section changes within a road stream during the drive.

Atum World contributed the profile converter, terrain, overlap loader, roadside, house fronts and shared camera fix. This folder is the California conversion recipe. Another consumer of the same historic station atlas would justify moving the adapter upstream.

## Malibu registration and the two shoulders

The statewide map uses the correction table in `src/data/registration.json`. The Malibu inset uses its own legacy projection. Apply the offset only to statewide elevation, colour and geography. The two-metre `pch.bin` height grid, smoothed four-metre deck, `pch.webp` and four-metre `tide.bin` signed shore distances are sampled before the correction. The local survey fades into the regional one over 135 m. Cross Creek is the original station 18,566 m transformed with `src/routePosition.js`. Keep the aerial boxes off the [pier decks](malibu_landing/README.md).

The road surface from NOAA is the original `godot/regions/malibu_road/worn.{json,webp}`, copied byte for byte to `game/data/story/malibu_road` with `.bin` on the WebP to bypass Godot import. Its start at old station 15,100 m is now 13,660.520 m from the southern profile's zero. The 2,740 m strip at 10 cm pitch has 54.1% visible and 5.5% shaded samples. It repeats in mirror order at 78% strength. Its use elsewhere represents California asphalt wear, not a photograph of that part of the road.

Tighter turns take intermediate samples while the base spacing stays 8 m. In the game, `HighwayEdge` follows the actual paved width and avoids the aprons. The twelve pull-offs are invented for the journey. Four unbranded Atum World posts stand at each of the nine with charging. `tests/turnouts.gd` checks location, clearance, service and collision.

## Road colour and the southern grove

The approach renderer uses the same two core packets as before. An optional `.rgb` packet per section contains WebP sRGB and alpha coverage in the section's own coordinates. The renderer can start without it. A late delivery fades in, and a missing image leaves the ground's original vertex colour. Each name and digest belongs to the catalogue. No map service is contacted while playing.

`aerial.py` requests the [USGS National Map imagery service](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer), including USDA NAIP. Map services and data available from U.S. Geological Survey, National Geospatial Program. [USGS terms](https://www.usgs.gov/faqs/what-are-terms-uselicensing-map-services-and-data-national-map) and [source URLs and checksums](imagery.json). The service can change. Compare checksums before accepting a refresh. The outputs included in the game are sufficient to play offline from a local installation. The route's projected samples are checked against a local tangent frame with 1,200 m padding, nominal 3 m north spacing and up to 2,048 pixels a side. The checked transformation residual is under 0.11 m. This describes numerical registration alone. The input map is coarser. The renderer blends out the centre and shoulders, the image boundary and blue water. Abrupt changes of season between photos are possible.

From this place directory, first bake the profiles in a fresh directory as above. Install their packets and indices in `game/data/through`, including the city drive. Then use the recipes below. Reuse an existing raw input cache by omitting `--fetch`. The image step writes the new images and updated indices only, leaving the core packets in place. Keep all source data and output directories separate.

```sh
python3 sources/through/malibu_landing/make.py
python3 sources/through/malibu_landing/lot.py
python3 sources/through/malibu_landing/check.py game/data/through/south
python3 sources/through/canopy.py
python3 sources/through/register.py
python3 sources/through/aerial.py build/ortho-cache build/colour --fetch
```

After checking the new source record, copy each leg's `.rgb` files and `index.json` into its corresponding folder in `game/data/through`, retire unreferenced pictures and copy the new imagery.json into this recipe directory. `python3 sources/through/verify.py` validates all core and image packets, poses and image masks, survey candidates and the original pavement strip. `python3 sources/through/register.py --check` verifies all stops. Image cost and fixed views are in the [run log](../../../../records/runs/california-through/README.md).

The southern grove keeps one mesh variant per species and the matching index in the original atlas. The [laser survey](../../../../docs/godot-trees.md) locates 14,217 crown candidates. The loaded ground decides which ones can stand. Species and other roadside vegetation are estimates. Away from this local survey, the southern species stand in for similar trees. The source recipe and source masters are retained in `godot/regions/malibu_trees`. On the original road sectors, the eighth value, when present, is the laser-estimated roof height. The first seven fields remain sufficient elsewhere.

Lights use Atum's StreetLamp mesh, distant lamp heads and up to five nearby spots per section. The plan infers urban positions or alternates sides in the city. The corner and straight intervals for rural delineators come from the existing roadside recipe. These are visual estimates, not an inventory of signs or lights. Vegetation, reflectors and lamp positions leave the physical lanes clear. The street-specific adaptation remains here. A second regional consumer of this profile dressing would justify promoting the adapter into Atum World.


Apply the local offsets **before** rounding the route and selecting denser samples. Reverse that shift only for inputs measured in Malibu's original frame. A previously shipped geographic crop can outlive a small road correction. The colour tool reuses the recorded service box when its edges remain within 10 m, projects the original bounds into the current plane and recomputes its clearance mask. Use the per-metre drive test in addition to observing the actual car. The first complete trip missed a kink that the station projection check caught.

## Ground that the current maps leave blank

The National Map draws two kinds of gap in its photographs: pure white around Vandenberg and beyond the coastal flight lines, and one black tile south of Guadalupe. Our statewide 16 m colour atlas has the same hole in black. On the drive, sections `south_064` to `south_069` (about 240 to 251 km from Santa Monica) crossed chalk white land with black strips beside the road.

`withheld.py` completes both layers from an earlier flight:

- USDA flew the area for NAIP on 18 and 19 May 2012 at one metre. The [2012 sheets](https://planetarycomputer.microsoft.com/dataset/naip) are public domain and cover the whole gap. The 2014 sheets and all later ones we checked are blank or absent there. [record.json](withheld/record.json) lists the sheets, the exact requests, their checksums and the two colour fits.
- `aerial.py` finds large plain white or black areas in each sheet. Inside the recorded box it lays the 2012 picture into the gap with a 45 m soft edge. Elsewhere the gap becomes transparent, so the ground keeps its own colour. All of those other gaps are open sea. `imagery.json` lists the added sources under `withheld`.
- `coast.py` takes the same flight at 16 m from [vandenberg.webp](withheld/vandenberg.webp) wherever the atlas is missing, before the edge colour is carried outwards. Vegetation follows, because the cover of unmapped land comes from its colour.

Gain and offset per channel are fitted where both pictures show ground, or against road sections that this step never changes. The 2012 picture shows late spring and the current one summer, so a change of season can still be seen at some edges. Buildings and roads in the picture are as they stood in 2012. Heights, road, lanes, links and shoreline are unchanged.

`verify.py` now fails if more than 1% of a section is land without colour, or if a picture shows a plain white or black block. It rejects all of the earlier packets listed above. To rebuild the inset, with the aerial cache in place:

```sh
python3 sources/through/withheld.py build/flight-cache build/ortho-cache --fetch
```

## Houses on a slope

The building sectors give one rectangle and one height per building. Atum's renderer adds that height to the highest corner of the lot and draws windows down to the lowest ground, which is right on level streets. On the Malibu slopes it turned two-storey houses into slabs of up to ten floors. `hillside.py` now steps a footprint down its steeper side when the ground falls 3 m or more across it. Each terrace is one storey lower and at least 4.5 m deep, up to eight in a lot. The height counts from the average ground under it instead of the top corner. The uphill wall keeps at least 2.8 m.

Together the terraces cover the mapped footprint exactly, so collision, planting and clearance of the road follow as before. The steps are an estimate. They do not claim the real floor plans. About 4,000 of 33,600 lots stand on such ground, most of them in sections 001 to 012. The city drive has its own recipe and keeps its level rooflines. Run `python3 tests/hillside.py` after a change. This stays in the local converter because it needs the cross sections before Atum packs them. A second survey with hillside lots would justify moving it into Atum's profile tools.

## How a town looks

`game/data/through/appearance.json` holds sixteen styles under `fronts`. Two sets choose among them by the size of a lot: `mission` for the coast towns from Malibu to Carpinteria, Santa Barbara, Goleta and San Luis Obispo Bay, `valley` for Oxnard, Lompoc and Santa Maria. `sections` says which set each section follows. Each house takes its tones, its roof, its tenants and its garden from its own position, so a visit never changes it.

What is measured: footprints, and heights where the building survey has one. About 15,400 of the 20,664 buildings on the southern route carry a height of exactly 5 m, which is the survey's stand-in. They take a height from the range in `tall` of their style. What is invented: every tone, arch, board, awning and tile, the division of long blocks into shops, and the trees and shrubs beside the walls. No board carries a name. The wide empty strips between the highway and the first houses in Santa Barbara and Goleta are still there.

## Broken readings in the height grids

The global terrain tiles behind the 32 m and 64 m grids have a few broken cells, mostly along the shore. One put a 205 m pyramid in the sea by San Simeon. Another raised a 27 m mound at the edge of the road near Rincon. `readings.py` replaces 50 cells of the near grid and 23 of the far one with USGS 3DEP heights before anything else uses them. The [record](readings/record.json) lists each cell with its old and new value, and the build stops if the grid no longer holds the old one.

We compared 2,898 cells that stood out from their neighbours or rose beside the sea. The wrong ones sat in six places, and real rocks such as Morro Rock agreed. A wider check of 2,400 random points up to 1.7 km from the road found a median difference of 0.4 m, with 95% within 7 m. The diatomite mine by Lompoc is about 110 m lower in the newer survey. We left it, because there the whole hill differs.

Run `python3 tests/readings.py` after a change. `python3 sources/through/readings.py --survey` asks USGS again for every cell in the listed places and rewrites the record. This stays local because it corrects one atlas. Atum's own regional terrain reads 3DEP directly.

## Local relief and through lanes

Twenty [coastal insets](relief/record.json) retain the bare ground and colour at selected locations. The largest visual error at Point Mugu was the shape of the rock between cross sections. The old survey also put an artificial climb in eastern Malibu and made the road dip into creeks at five mapped crossings. The new fit keeps the alignment, station values, camera starts, section origins and stop IDs. It adds a Point Mugu start and rebuilds the affected approach roads and the links used before the next section arrives.

### Heights

The source is the [USGS 3DEP bare-earth elevation service](https://elevation.nationalmap.gov/arcgis/rest/services/3DEPElevation/ImageServer). Grid spacing is 1.5 m at Mugu and 2.5 m elsewhere. It describes the stored samples, not a guarantee of that accuracy. Water offsets are estimated from low, flat cells per survey. Use the transform in each GeoTIFF. The service sometimes adjusts the requested rectangle. Each inset holds horizontal differences of little-endian signed decimetres followed by RGB at twice the spacing, in one zlib stream. The RGB observations come from the same [aerial source sheets](imagery.json) as the landscape. Both data sources are [public domain](https://www.usgs.gov/faqs/what-are-terms-uselicensing-map-services-and-data-national-map). Map services and data available from U.S. Geological Survey, National Geospatial Program.

The ordinary offline build consumes the compact grids directly. For a source check, put the original TIFFs in a separate folder as `ID-3dep.tif` beside the existing aerial cache and use the following command. Add `--fetch` to try fetching missing originals from the recorded addresses. A changed hash requires inspection. Rebuild in a new location and compare both the data and the record before adopting it.

```sh
python3 sources/through/relief_input.py build/dem-cache build/ortho-cache --out build/relief-check
diff -rq sources/through/relief build/relief-check
```

The road follows the median of a short transverse strip of bare earth before the existing grade limit and smoothing pass. It keeps the original grade where the strip tilts too far or drops into water. The five mapped bridge decks join dry banks on either side. Heights under them remain separate. Only their positions are mapped. Abutment rounding, slabs and rails are estimates. Other bridges, short dips and missing underpasses still need local checks.

`relief.py` blends the cross sections toward the inset before calling the Atum World terrain compiler. The compiler receives the extra samples through `infill`. The seed is stable per site. One reading in four suffices outside the near field. Colour and slope are proxies for cover and tree species. Sand, plant spacing and rock tones still depend on local judgement. The compiler pins and clears the actual road using the same triangles that the game samples. At Mugu the crest is about 65.4 m above the local sea and the road about 17 m. A ground fix should survive the clearance pass as well as a drive in both directions.

### Lanes and bridge records

© OpenStreetMap contributors. [ODbL 1.0](https://www.openstreetmap.org/copyright). The [lane record](lane_counts.json) lists the three Overpass queries, UTC snapshot times, input hashes, coverage and contributing ways. [Retained inputs](lane_ways.bin) are the geometry, direction, bridge and lane tags needed to reproduce the fit. Running `python3 sources/through/highway_lanes.py --check` fits them again to the current centreline offline. To prepare a new snapshot, save each raw response and a JSON object with its query, endpoint URL and SHA-256 as `coast-ways.json` and `coast-ways-query.json`, likewise for `middle` and `north`. Pass that folder to `--from-responses`. Review the changes and bake the approaches again.

The converter compares direction and distance to the nearest road. It ignores one-way carriageways and does not combine a turning pocket with through traffic. It accepts sustained observations within 12 m and about 22 degrees, checks 205 m windows, joins short gaps without opposing evidence and keeps runs of at least 2 km with at least 76 percent support. The result covers 17 stretches, about 271 km. About 129 km change width class. Apart from the two guided lanes, others remain available to a manual driver. This is a historical play space. It makes no assertion about present closures, road conditions or lane availability.

For a long approach the map title follows the scene’s `areas_m` pairs of station and caption. Use increasing stations in the local profile, measured in metres. The labels use the [earlier regional chapters](../../../../src/builder/passage.json), rounded in the new frame, with editorial boundaries for smaller places including Point Mugu, Pacifica and Montara. They describe a district or view, without claiming a municipal boundary. Labels work in either direction, on foot and in the car, independently of the odometer and next destination.

Run `verify.py`, `verify_survey.py` and `register.py --check` after installing the new packets. The survey check compares off-road vertices to the stored grids, verifies the new start, tests the Mugu cross section, compares decks with channels and checks that the compiler respected lane observations. A fresh pack still needs the existing aerial files and their index entries, even when their hashes did not change.

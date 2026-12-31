# The California approaches

A trip can use several kinds of map without changing car, controls or save. Santa Monica and Bush Street are towns. The 17 sections of Big Sur and Fort Point use Atum World's detailed Road. For the long, narrower surveys between them, ProfileRoad uses the same Ride, road interfaces, driving lanes, traffic rules, feet, materials and sea. The lighter road between Long Avenue and the hotel has its own [survey](san_francisco/README.md).

## Rebuild

From `places/bixby`, with Node 24, the Python packages used by the existing geography tools and the pinned Atum tools present, use a fresh output folder. No network requests are made by this conversion.

```sh
python3 engine.py
python3 sources/through/coast.py build/through
python3 sources/through/register.py --check
```

Compare the south, central and north directories to the corresponding folders in `game/data/through`. For intentional changes, replace each directory as a unit and run the registration tool without `--check` after rebuilding the city as well. The index hashes its two packets per section and the lane links. The Python packer retains superseded files in an existing directory, so never pack new content over an old runtime folder. Use `--leg south --limit 23000` for a small trial only. The 31 December build used Python 3.14, NumPy 2.5.5, SciPy 1.18.1, Shapely 2.2.0 and Pillow 13.0.0. Triangulation and compression can differ on other platforms.

## Sources and estimates

- The [California data record](../../../../DATA.md#continuous-california-survey) details the repository's US Census TIGER/Line alignment, OpenStreetMap corrections and land cover via OpenFreeMap, Mapzen Terrain Tiles and USDA and USGS National Map photography. © OpenStreetMap contributors. The derived geographic database is provided under ODbL 1.0 with source in this repository. See the original notices and attributions in DATA.md. No street photographs, streaming map API or proprietary video are required.
- `spine.mjs` reads the existing alignment with its corrections and the road deck in metres from the browser edition. Its historical station selects the matching photographs, hills and buildings. The converter recovers latitude and longitude using the same tie and accumulated eastings as `geodata/alignment.py`. Atum measures the rounded road again in each successive tangent plane. Positive offsets lie to the right going north. Route distances can differ slightly from the historical odometer.
- Ground near the centreline uses the 32 m height atlas and 16 m colour atlas. The 64 m range atlas extends the view to 5.4 km on either side. Where the imagery ends we extend the last available colour. Open water in the range atlas is a mask with an estimated depth. Waves in these sections and the ground under buildings are estimates. Big Sur retains its detailed seabed, swell and two-metre ground survey.
- The building sectors supply oriented footprints and heights. We reject buildings too close to the road and infer their finishes from regional styles. Cover, colour and grade inform the choice of trees and scrub, their density and the placement of safety rails. They are not a tree or barrier census. The open road uses estimated lane widths, shoulders and counts from road class, one guided lane per direction, additional drivable lanes and the original marked bridges. Junction corners are rounded and the approach to Long Avenue interpolates the last few hundred metres to the surveyed entrance. Side streets, interchange ramps, medians, individual storefronts and every real structure have not been reconstructed.
- `stops.json` names the marked places and candidate rest sites from the existing roadbook, land mask and building sectors. The twelve services along these approaches are invented for the game. Their locations describe the road, not real charging equipment. `register.py` projects each one into its own section. The older Highway 1 service survey remains independent.
- The `central` profile covers the part of Big Sur that may be missing in a smaller installation. The connection plan selects the most detailed installed continuous road at load time. A failed HTTP request never silently replaces an installed section.

## Checks and limits

Run `tests/through.gd` on a copy of the game to approach each change of map, carry the driver through it and return. Run `tests/drive_sections.gd` for per-metre deck, clearance, streaming and direction checks over the longer approaches. Both use Godot 4.7.2. The latter accepts one or more leg names after `--`. Keep the separate southern survey and travel tests. Place transitions use the existing loading curtain. Normal section changes within a road stream during the drive.

Atum World contributed the profile converter, terrain, overlap loader, roadside, house fronts and shared camera fix. This folder is the California conversion recipe. Another consumer of the same historic station atlas would justify moving the adapter upstream.

## Malibu registration and the two shoulders

The statewide map uses the correction table in `src/data/registration.json`. The Malibu inset uses its own legacy projection. Apply the offset only to statewide elevation, colour and geography. The two-metre `pch.bin` height grid, smoothed four-metre deck, `pch.webp` and four-metre `tide.bin` signed shore distances are sampled before the correction. The local survey fades into the regional one over 135 m. Cross Creek is the original station 18,566 m transformed with `src/routePosition.js`. Keep the aerial boxes off the [pier decks](malibu_landing/README.md).

The road surface from NOAA is the original `godot/regions/malibu_road/worn.{json,webp}`, copied byte for byte to `game/data/story/malibu_road` with `.bin` on the WebP to bypass Godot import. Its start at old station 15,100 m is now 13,660.845 m from the southern profile's zero. The 2,740 m strip at 10 cm pitch has 54.1% visible and 5.5% shaded samples. It repeats in mirror order at 78% strength. Its use elsewhere represents California asphalt wear, not a photograph of that part of the road.

Tighter turns take intermediate samples while the base spacing stays 8 m. In the game, `HighwayEdge` follows the actual paved width and avoids the aprons. The twelve pull-offs are invented for the journey. Four unbranded Atum World posts stand at each of the nine with charging. `tests/turnouts.gd` checks location, clearance, service and collision.

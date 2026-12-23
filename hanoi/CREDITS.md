# Sources

One row for each source, before its first use. "Use" is measured, stand-in, estimated or reference only.

| What | Maker | Address | Date | Licence | Use | SHA-256 |
| --- | --- | --- | --- | --- | --- | --- |

## Ocean Park

| What | Maker | Address | Licence | Taken |
| --- | --- | --- | --- | --- |
| Streets, water, land, trees, towers | OpenStreetMap contributors, in the Overture Maps edition 2026-12-16.0 | https://overturemaps.org | ODbL 1.0 | 2026-12-23 |
| Building outlines missing there | Google Open Buildings, Microsoft | https://docs.overturemaps.org/attribution/ | ODbL 1.0 | 2026-12-23 |
| Heights of houses, estimates | Google Open Buildings 2.5D Temporal | https://sites.research.google/gr/open-buildings/temporal/ | CC BY 4.0 | 2026-12-23 |
| Level of the ground | Copernicus DEM GLO-30, © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018, provided under COPERNICUS by the European Union and ESA | https://registry.opendata.aws/copernicus-dem/ | Copernicus DEM licence | 2026-12-23 |

`sources/ocean-park/map.osm`, SHA-256 435a0bda3d96201bac2f1b02cab407dafb0f3fb44e8da6c506c4bd18a9c000f8.

## Ground, plants and furniture

Packed by `tools/green_scans.sh`. The colours on screen are not the scans' own: see `from` in `game/data/surfaces.json` and `green.json`.

| What | Maker | Address | Licence | Taken | SHA-256 of the download |
| --- | --- | --- | --- | --- | --- |
| Asphalt 01 (streets), stand-in | Dario Barresi, Charlotte Baglioni | https://polyhaven.com/a/asphalt_01 | CC0 1.0 | 2026-12-23 | 10fe1daf… colour, 60fd6af2… relief |
| Brushed Concrete (pavers, kerbs, courts), stand-in | Dario Barresi, Dimitrios Savva | https://polyhaven.com/a/brushed_concrete | CC0 1.0 | 2026-12-23 | 5af96604… colour, 3d1f1c7a… relief |
| Dry Ground Rocks (soil), stand-in | Rob Tuytel | https://polyhaven.com/a/dry_ground_rocks | CC0 1.0 | 2026-12-23 | ebfb8b98… colour, 6e4d9e19… relief |
| Grass004 (lawn), Ground037 (weeds), Ground080 (trodden sand), Rocks023 (stone banks), Bark007 and Bark012 (stems), stand-ins | ambientCG, Lennart Demes | https://ambientcg.com/a/Grass004 and so on | CC0 1.0 | 2026-12-23 | d7d3f08e…, defa9f88…, 7b8593f6…, e6d52538…, eaa1e1bc…, 8514e883… |
| LeafSet022, LeafSet024, Foliage006: the leaves of every plant, stand-ins for the real species | ambientCG, Lennart Demes | https://ambientcg.com/a/LeafSet022 and so on | CC0 1.0 | 2026-12-23 | b2bb1712…, 5038f0df…, e842382a… |
| Crossings, lights, stops, chargers, gates, benches, poles (`sources/ocean-park/points.json`) | OpenStreetMap contributors, in the Overture Maps edition 2026-12-16.0 | https://overturemaps.org | ODbL 1.0 | 2026-12-23 | |
| Letters on signs and number plates: Liberation Sans Bold | Red Hat, Inc. | https://github.com/liberationfonts | SIL OFL 1.1 | 2026-12-23 | |

## Cars, people and sounds

| What | Maker | Address | Licence | Use |
| --- | --- | --- | --- | --- |
| The player's car until the VF 7 is there, and the shape of most other cars: Model Y Performance | Atum World, measured in photographs named in its `CREDITS.md` | https://github.com/anka-ventures-labs/atum-world | see `game/assets/cars/model_y/CREDITS.md` | stand-in |
| Volvo S90, Defender 110, Wrangler JK in the traffic | named in the `CREDITS.md` of each, and in the game beside the list of keys | https://github.com/anka-ventures-labs/atum-world | CC BY 4.0 | as they are, few |
| Bus and scooter | `tools/stand_ins.py`, invented shapes at published sizes | | own | stand-in |
| Number plates | `sources/plates/`. Sizes and colours from Circular 79/2024. All numbers are invented, in series that are not given out | | own | published sizes, estimated lettering |
| People | see `game/assets/people/CREDITS.md` | | | stand-in |
| Sounds | see `game/assets/sounds/everyday/CREDITS.md`. None was recorded in Hanoi | | CC0 1.0 | stand-in |

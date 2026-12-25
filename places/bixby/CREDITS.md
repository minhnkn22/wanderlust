# Sources

One row for each source. "Use" is measured, stand-in, estimated or reference only.

| What | Maker | Address | Date | Licence | Use |
| --- | --- | --- | --- | --- | --- |
| Ground and sea bed, 1 m | USGS, NOAA: Central California CoNED model | noaa-nos-coastal-lidar-pds, `CA_Central_CoNED_DEM_2017_8657` | 2017 | public domain | measured |
| Hills inland, 10 m | USGS 3DEP, 1/3 arc second | prd-tnm, `USGS_13_n37w122` | current | public domain | measured |
| Decks, arches, columns and towers of both bridges | USGS laser points, `USGS_LPC_CA_WestCoastElNinoUTM10_2016_LAS_2017` | rockyweb.usgs.gov | 2016 | public domain | measured |
| The bridges over the Little Sur River, the Big Sur River, Pfeiffer Canyon and Castro Canyon: year, spans, length, widths | Federal Highway Administration, National Bridge Inventory, numbers 44 0020, 44 0021, 44 0298 and 44 0035, from the U.S. Department of Transportation's map service | `sources/stretches/*/map/bridges.json` | 2026 | public domain | measured. Beams, columns and railing are estimated from them |
| Ground of the stretches south of Bixby Creek | as above, and what each `sources/stretches/*/ground.json` names | the same | 2017 | public domain | measured |
| Level of the sea | NOAA, tide gauge 9413450 at Monterey | api.tidesandcurrents.noaa.gov, datums | 1983 to 2001 | public domain | measured |
| Colour of the ground, lines of the roads, places of parked cars, places of small dark figures taken for visitors | NAIP, U.S. Department of Agriculture | `sources/stretches/*/aerial.json`, `sources/stretches/*/aerial_fine.json`, and `aerial_fine_2022.json` for the yellow line under trees | 30 May and 4 June 2024, and 16 and 18 May 2022 | public domain | measured |
| Roads, buildings, names | OpenStreetMap contributors | openstreetmap.org | `sources/stretches/*/map/map.osm` | ODbL 1.0, say so in the game | measured |
| Surfaces | Poly Haven, makers in `game/assets/scans/polyhaven.json` | polyhaven.com | 2026 | CC0 1.0 | stand-in for the real rock, soil and concrete |
| Railings, ledges, ribs and beams of both bridges, piers at the ends of Rocky Creek Bridge | photographs on Wikimedia Commons, not kept | commons.wikimedia.org, category Bixby Creek Bridge, and the file Rocky-Creek-Bridge-only.jpg | 2026 | reference only | estimated |
| Heights of plants and houses | USGS 3DEP, surveys CA_FEMA_Z4_B1_2018 and CA_FEMA_Z4_B2_2018, worked out by Microsoft's Planetary Computer | `sources/stretches/*/growth.json` | 2018 | public domain | measured. Kinds are guessed |
| Colour of the hills beyond | Sentinel-2, contains modified Copernicus Sentinel data 2024 | `sources/far_photo.json` | 3 May 2024 | free, with that notice in the game | measured |
| How tall redwoods are built | USGS 3DEP, laser points CA_FEMA_Z4_B2_2018, 128 trees near the Big Sur River | three squares of 224 by 222 m, which `sh sources/rebuild.sh shared crowns` names and measures again (129 trees, since their edges are rounded there) | 2018 | public domain | measured |
| Bark of the trees | Poly Haven: Metasequoia Bark, Japanese Zelkova Bark, Japanese Cedar Bark, by Charlotte Baglioni | polyhaven.com, `sources/leaves` | 2026 | CC0 1.0 | stand-in: scans of other trees, in the tones of these |
| Walls of the houses south of Bixby Creek | Poly Haven: Weathered Plank Siding, by Dimitrios Savva | polyhaven.com | 2026 | CC0 1.0 | stand-in, nobody looked at the real walls |
| Leaves | ambientCG, LeafSet013, LeafSet019, LeafSet024 | ambientcg.com, `sources/leaves` | 2026 | CC0 1.0 | stand-in: scans of other plants, in the tones of these |
| Which plants grow here | iNaturalist, sightings within 4 km: coyote brush 55, sagebrush 40, redwood 25, Monterey cypress 18, alder 5 | inaturalist.org | 24 December 2026 | facts | says which, not how many or where |
| What grows below the redwoods | iNaturalist, sightings within 2.5 km of Pfeiffer Big Sur: redwood sorrel 214, bracken 100, giant chain fern 76, western sword fern 67 | inaturalist.org | 25 December 2026 | facts | says which. Where they stand, and how thick, is a guess |
| Ferns | Poly Haven: Fern 02, by Rico Cilliers and Rob Tuytel | polyhaven.com, `sources/leaves` | 2026 | CC0 1.0 | stand-in: its fronds are cut like those of the western sword fern, nobody says which fern it is |
| Needles and leaves on the ground | Poly Haven: Forest Leaves 04, by Rob Tuytel | polyhaven.com, `game/assets/scans/polyhaven.json` | 2021 | CC0 1.0 | stand-in |
| Their colour | Wikimedia Commons: "Pfeiffer Big Sur State Park - tree round 01" (below redwoods, red to green to blue as 2.4 to 1 to 0.46) and "California State Route 1 crosses Big Sur River 01" (below alders, 1.1 to 1 to 0.9) | commons.wikimedia.org | looked at on 25 December 2026 | not part of the game | hue read from one spot each, in the light of that hour, and evened out by eye |
| The visitors and how they move | Microsoft Rocketbox | github.com/microsoft/Microsoft-Rocketbox, `game/assets/people/lookout/CREDITS.md` | 2020 | MIT, its notice must come with the game | real bodies and recorded motions, other people than those who stood there |
| The birds | People who recorded them for iNaturalist, near San Jose and Santa Cruz | `game/assets/sounds/central_california/CREDITS.md`, with a page for each | 2012 to 2026 | CC0 | a bird of the right kind and region, not one from here |
| How loud the sea is | Tollefsen and Byrne, Dependence of Airborne Surf Noise on Wave Height, Canadian Acoustics 39 (3) | https://jcaa.caa-aca.ca/index.php/jcaa/article/view/2485 | 2011 | figures read off, nothing copied | spectra of waves of 0.4 to 1.5 m, 20 m from the high-water mark. Their weighting with A, the line through them and the 30 m to the break are ours |
| The cars, sounds | Atum World, and the makers named in `CREDITS.md` of each car | `game/assets/cars`, `game/assets/sounds/everyday` | 2026 | the credits beside them | as said there |

# Pismo Beach Pier and Plaza field notes

## Local reference frame

Use the common Pomeroy Avenue and Cypress Street node of [the block network](../src/data/blockNetwork.json) at game X,Z −197118.73, −125157.45. Its [mapped crossing](https://www.openstreetmap.org/#map=18/35.140042/-120.642210) is at 35.140042° N, 120.642210° W. The table gives offsets from this crossing in metres. Positive X is east and positive Z is south. Coordinates are estimates from a generalized map.

| Feature | ΔX | ΔZ |
|---|---:|---:|
| Pomeroy ends at the parking entrance | −54.7 | 53.7 |
| Inn at the Pier | −0.5 | 82.0 |
| Pier parking lot | −33.7 | 97.2 |
| Restrooms | −72.3 | 102.6 |
| Drinking water | −71.8 | 106.0 |
| Named pier footpath begins in the plaza | −31.3 | 117.2 |
| Deck entrance (35.138789, −120.643020) | −73.7 | 139.4 |
| Visitor information | −104.5 | 142.6 |
| Sunsets at Pismo | −125.5 | 142.1 |
| Playground | −48.3 | 180.7 |
| Hinds Avenue beach end | −38.6 | 187.0 |
| Outer diamond tip (35.137633, −120.646722) | −410.7 | 268.1 |

Pomeroy extends 76.7 m from the junction. A service lane turns through (−49.3, 67.9) and reaches Hinds at (11.7, 137.7). The plaza's pedestrian polygon runs through (−63.5, 54.2), (−72.8, 84.0), (−10.7, 150.4), (−3.4, 145.5), (−1.0, 148.5), (−41.5, 183.6), (−44.4, 177.3), (−49.3, 173.4), (−51.8, 169.5), (−56.6, 168.0), (−59.1, 169.0), (−96.7, 83.5).

## Deck geometry

The deck starts 157.7 m in a straight line from Cypress and Pomeroy. Measure seaward from the deck entrance along (−0.93478, 0.35523). Facing offshore, the right side points along (−0.35523, −0.93478). The mapped polygon reaches 360.7 m. The named footway starts about 47 m further inland. [Pier Fishing in California](https://www.pierfishing.com/pismo-beach-pier/) reports differing published lengths of 1,250 and 1,370 ft, a width of 32 ft (9.75 m) and an approximate deck height of 25 ft (7.62 m) above water. The water datum is unspecified.

| Diamond | Centre along deck, m | Half diagonal, m |
|---|---:|---:|
| Concessions | 43.1 | 28.2 |
| Second | 158.1 | 17.0 |
| Third | 268.5 | 15.2 |
| Terminal | 345.0 | 15.5 |

The shaft widens to about 14 m between 65 and 93 m. Paired fishing bays extend roughly 2 m beyond each rail for 6 m at a time starting near 283, 293, 303, 313 and 324 m. Visitor information is about 30 m along and 8 m right. Sunsets is 49 m along and 16 m right.

## Evidence and limits

- [OpenFreeMap tile 2701/6481](https://tiles.openfreemap.org/planet/20261122_124456_pt/14/2701/6481.pbf) and [2701/6482](https://tiles.openfreemap.org/planet/20261122_124456_pt/14/2701/6482.pbf), © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), ODbL. Decode the cached tiles with [get.py](../geodata/get.py). Add 4096 to Y in the second tile before taking the union of the two transportation polygons with class pier. Subtract (1798, 3603) and multiply by 0.488335 m per tile unit. The plaza comes from the pedestrian polygon. POIs represent approximate positions.
- [USGS National Map aerial](https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/tile/16/25927/10805) shows a broad strip of sand. The wet edge appears roughly 95–110 m seaward of the deck entrance. The original route coast passed near the entrance at station 295900 m. Allow for tide, image date and the older plaza layout.
- [City tourism office](https://experiencepismobeach.com/) identifies an Airstream information centre. Its [dusk photograph](https://experiencepismobeach.com/wp-content/smush-webp/2026/12/pismo-beach-letters-pier-plaza-dusk-hero-768x280.jpg.webp) shows tall outlined PISMO BEACH letters glowing blue, pink and lavender on pale paving, with palms, white funnel canopies and dark curved lampposts. The letters stand to the left when facing down the pier. A centre around (−58, 145) is inferred. The [palm and pier view](https://experiencepismobeach.com/wp-content/smush-webp/2026/09/pismo-beach-pier-palms-sunset.jpg.webp) shows angled pile braces. These are visual references only.
- The existing [CC0 photograph by iPismo](https://commons.wikimedia.org/wiki/File:Pismo_Pier_sunset_018_8x72.jpg) in [the journey assets](../src/assets/journey/pismo.webp) shows dark horizontal rails, closely spaced piles and reflections on wet sand. [Cypress Street](benchmarks/townPhotos.md) is a separate reference near Stimson Avenue.

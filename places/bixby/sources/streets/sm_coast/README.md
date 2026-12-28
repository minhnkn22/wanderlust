# From Berkeley Street to the sea and to Malibu Pier: the facts

Nothing is built here yet. This is what the next leg stands on, looked up on 28 December 2026. Zero, axes and heights are those of [the streets before it](../sm/README.md).

**The way** (`route.json`, OpenStreetMap contributors, ODbL 1.0): 22.3 km. It is the quickest way without the freeway, by class of street, past Ocean Avenue and down the Incline.

| From | Street | Metres | Beside it |
| --- | --- | --- | --- |
| 0 | Nebraska Avenue, Stewart Street | 397 | drawn already |
| 397 | Olympic Boulevard | 2,569 | two carriageways with a planted middle; halls, offices, flats |
| 2,966 | Lincoln Boulevard | 664 | shops, car parks |
| 3,630 | Santa Monica Boulevard | 860 | shops wall to wall, up to 34 m high |
| 4,490 | Ocean Avenue | 631 | hotels up to 93 m on the right, the park over the bluff on the left: 50 trees on the map, most of them palms by the look of the park |
| 5,121 | California Incline | 456 | the bluff on the right hand of one who drives down, the beach on the left |
| 5,577 | Highway 1 | 16,745 | see below |

What the last column says of shops, halls and palms is general knowledge and not yet looked up in the photograph.

The map has 853 buildings, 64 nodes of traffic lights, 43 bus stops and 88 car parks within 75 m of it. By kilometre of the coast: beach houses and car parks to km 7, open beach with breakwaters and car parks to 13, few houses under the hills from 13 to 18, houses wall to wall on the sea's side from 18 to the pier.
Two bridges of the highway (`way/42563897`, `way/42820777`) and the Incline's own (`way/23008980`, `way/1317546300`).

**The California Incline** (`incline.json`, laser of 2023, public domain, a row every 12 m): from 5.7 m at the highway to 31.8 m at Ocean Avenue in 456 m, 6 to 7 % nearly all the way. Seen by one who climbs: the bluff on the left, whose edge lies at 33 to 35 m, 12 m beside the middle of the road; at its foot a wall about two metres high; 9 m of
road for three lanes; a barrier 1.0 m high; a path 4 m wide; a railing 1.1 m high; and then the ground falls to 6 m within 14 m, so that the lower two thirds stand on a viaduct. The laser saw the new bridge that opened in 2016.

**What has to be fetched.** Laser `CA_LosAngeles_1_B23`: 385 squares of 128 m within 60 m of the way, 555 within 120 m. A square is 1 to 2 MB, so 0.4 to 1 GB in all: read one after another, turned into rasters (ground 2 m, plants 1 m, what stands at the kerb) and let go. The Incline with its 1.35 million points took 8 seconds. Photographs: NAIP
2022 and 2024 everywhere, NOAA of 28 January 2025 at 7 cm for the city.

**How it could be cut.** Olympic Boulevard to the head of the Incline is a town like `sm`, traced and built with the same tools: 5.2 km, about one and a half times the way there is. The coast is four stretches of 3,840 m and a short fifth, as `atum/tools/landscape/onward.py` cuts them, from the foot of the Incline to the pier:
(-4211, 56), (-7426, -1989), (-11091, -2102), (-14803, -1922), (-18572, -2090), (-19909, -1842). The Incline belongs to the town, with the cut 40 m or more west of its foot, so that its junction and signals stay in one box.

**To be decided before building.** In January 2025 the Palisades Fire burnt houses along this coast. The laser is of 2023 and shows them, NAIP of 2024 too; the map of today has only 1 to 24 buildings a kilometre on either side between km 13 and 18; the finest photograph is of three weeks after. The rest of Malibu in this project is as it was before. Suggestion: the coast before the
fire, from laser and photograph of 2023 and 2024, and the houses' outlines from the county's list of 2020. This is the owner's decision.

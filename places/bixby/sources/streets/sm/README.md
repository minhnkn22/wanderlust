# The streets between Dewey Street and Berkeley Street

3.5 km of Santa Monica on real ground: Dewey Street, 23rd Street, Ocean Park Boulevard, 28th Street, Stewart Street, Nebraska Avenue, Berkeley Street, the way that a car can really take. `game/data/story/sm`, 13 MB in 399 sections, is
built from this folder. Zero is 34.0207775 N, 118.461037 W, x to the east, z to the south, y in metres over the datum of the survey (NAVD88). Bubuey's own frame lies at (-163.758, 47.68, -1182.714) in it.

| File | What it is |
| --- | --- |
| `map.osm`, `map.json` | OpenStreetMap of 27 December 2026, cut to 160 m of streets and 80 m of houses beside the way there and the way back (`tools/streets/ways.py`, `strip.py`). The route is in `map.json` |
| `changes.json` | The names of the traces, streets moved and widths measured where they meet the square round the guest room, Berkeley Street moved to where the photograph has it, the two buildings that Bubuey's draws itself taken out, its yard flush with the street, the four carriageways of the I-10 ended 14 m before the bridge over Stewart Street, and the houses and alleys within 370 m of the first 2,300 m of the way set 0.73 m east and 0.81 m south (`frame`, `roads`) |
| `dewey.npz` | The bend of Dewey Street from its laser survey, 1 m, for the ground of the town round it. The square itself is a hole in the town: `sm_dewey_block.gd` draws it |
| `laser.py`, `laser.tif` | Bare ground every 2 m within 60 m of the way, from the points that the laser survey of 2023 calls ground. A quarter of it lies under houses, cars and trees and is closed from the rim |
| `under.py` | Mends `laser.tif` below the bridge of the I-10, after `laser.py`: closed from the rim, Stewart Street wore a hump of 1.7 to 2.8 m there, for half of the rim was the freeway's. It is closed along the street alone. Twice does no harm |
| `ground.json`, `heights.npz` | Heights every 8 m: `laser.tif`, and beyond it the USGS seamless model at 10 m. The five traced streets are bedded in level across, since a grid of 8 m carries the banks beside them into their asphalt. Level under Bubuey's. Within 30 m of the way nine tenths of it lie within 0.3 m of the laser's points |
| `trace.py`, `traced.json` | 23rd Street, Ocean Park Boulevard, 28th Street, Stewart Street and Nebraska Avenue as read off two aerial photographs: kerbs, islands, verges, every painted line, arrow, word and crossing, in metres along a line. The numbers are in `trace.py`, whose head says how fine they are |
| `rules.json` | They drive on the right, all ground of a section is one sheet, and the plain boxes of the houses are left out |
| `houses.json`, `houses_measured.json` | What `tools/houses/scattered.py` is told, and the bodies and roofs it measured |
| `plants.py` | Makes the four that follow, and sets plants into the game |
| `trees_known.json` | The city's list of its street trees within 60 m of the way: 939 of them, by kind, place and class of height. No address was asked for or kept |
| `high.npz` | How high plants stand, every metre, from the laser of 2023, without wires, poles and roofs |
| `edges.json` | 117 garden walls and 333 hedges or shrubs within 7 to 20 m of the way, from the same points (`tools/houses/bounds.py`). What stands alone, is shorter than 5 m and higher than 1.2 m is left out by `garden_walls` in `kerb.py`: 33 pieces here, 5 by `olympic`, 13 by `shore`. That is inferred: drawn they were grey boards on the pavement. By `olympic` and `shore` a wall also has to bound a yard (`on_yards`): off the lanes, on the town's own ground, not at a bus stop and not where a balustrade stands already. `street.py` tells the cars of those that are left, 78 of 178, and draws the same ones into `sm_houses_olympic` and `sm_houses_shore`: what stops a car is seen |
| `trees.json`, `plants.json` | What `tools/landscape/growth.py` is told, and the fifteen kinds that `tools/planting/grow.py` grows, each street tree slender and broad |
| `street.py`, `street.json` | What stands beside the way: poles and wires, lamps, signs, bus stops, the masts of the signals, cars at the kerb, the bridge. The plan of `tools/kerbside/street.py`, and `sm_street/block.json` for the game |
| `kerb.py` | How far a place is inside the drawn asphalt, where somebody steps back to who stands in it, and where a trunk, a post or a parked car is in no car's way (`Beside`) |
| `solid.py`, `solid.npz` | Everything solid beside the lanes, 84,000 short walls, as the game tells it to the ground, and which lanes were tight already. `rules.json` names it (`stands`): a build of the town after which a lane has less room for a car than before ends with an error that names the tree. `tests/solids.gd` and `tests/envelope.py` hold it against the running game |
| `homes_fetch.py`, `homes.py` | The way to Berkeley Street whole, in stretches of some 430 m: fetches the laser's points and three aerial photographs, measures roofs and ground, draws houses and gardens. What is measured, inferred and invented stands in the head of `homes.py` and below |
| `homes/N/`: `homes.json`, `yards.webp`, `verges.webp`, `yards.json` | What was measured in stretch N, 3,715 slopes of 552 houses in all six, with their colours and chimneys; the ground in cells of a quarter of a metre, red a lawn, green a bed, blue paved, clear where a tree hid it; and in the same colours the strip between kerb and pavement |
| `homes/drawn.json` | Written by `homes.py draw`, read by the build of the town (`rules.json`, `drawn`): where the houses stand that are drawn, and which outlines of OpenStreetMap nobody draws any more. The ground is solid there and nowhere else. Outlines only, numbered from 0 |
| `slopes.json` | Slopes where nobody gardens: all that the laser saw standing there is scrub (`plants.py grow`) |
| `blocks.py` | Shops, offices, halls and large flats as one block each, on their outline of the map and as high as the laser found the roof: which ones, and which walls look at a street |
| `styles.py`, `houses_styles.json` | The kinds of houses, their windows, doors, garages and paint: inferred or invented, none of them looked at one by one |

```sh
cd places/bixby/atum          # or a checkout of Atum World, with npm ci --prefix tools/streets once
python3 tools/measuring/ground.py ../sources/streets/sm/ground.json ../sources/streets/sm/heights.npz      # only if the plan changed
python3 -m tools.streets.build ../sources/streets/sm ../game/data/story/sm ../sources/streets/sm/rules.json ../sources/streets/sm/changes.json     # one minute
python3 -m tools.streets.coloured ../game/data/story/sm PHOTOS --pixels 128 --known road=0.113,0.122,0.125 concrete_road=0.34,0.335,0.32 pavement=0.325,0.295,0.25 kerb=0.31,0.29,0.255 path=0.3      # PHOTOS: NAIP 2022, one I_J.webp for each section
python3 -m tools.streets.cracks ../game/data/story/sm_streets/cracks.png
python3 -m tools.houses.scattered ../sources/streets/sm/houses.json ../build/sm/houses        # one minute. index.json, styles.json and the three .bin of it go to game/data/story/sm_houses
cd ../sources/streets/sm                                                                      # trees, hedges, shrubs. ATUM: the engine. WORK: see the head of plants.py
for step in city high hedges grow lanes place; do python3 plants.py ATUM WORK $step; done           # 10, 25, 15, 35 s and one
(cd ATUM; python3 -m tools.planting.grow .../sources/streets/sm/plants.json LEAVES .../game/data/story/sm_plants)                           # 45 s
$GODOT --headless --path ATUM --script res://addons/anka_world/pictures_pack.gd -- .../game/data/story/sm_plants                             # S3TC: a quarter of the memory
```

```sh
python3 under.py                                                                              # see its head. Then ground.py, build and coloured as above
python3 plants.py ATUM WORK lanes && python3 plants.py ATUM WORK place                       # after each build of the town: where its asphalt is
python3 street.py ATUM WORK                                                                   # one minute. WORK/laser and WORK/pw/lanes.npz
python3 homes.py ATUM WORK draw 1 2 && python3 solid.py ATUM                                  # last, for the shrubs in the beds go behind the trees. Fails if a lane has less room for a car than it had
(cd ATUM; python3 -m tools.kerbside.street .../sources/streets/sm/street.json .../game/data/story/sm .../game/data/story/sm_street)
```

`laser.py` and `scattered.py` want the laser's points as `build/sm/houses.npz` (100 MB, not kept in Git) and the photograph as `build/sm/aerial.png`. Without the first, `scattered.py` fetches them itself from the survey's public archive.

**The houses.** 1,028 houses stand on the county's outlines, as the map has them. 913 have the eaves, ridge and direction of roof that the laser saw, and half of those roofs lie within 0.55 m of its points; the rest stand beyond the strip that was fetched and have the map's height and
a stock roof. 963 roofs have the colour of the photograph. Everything on the walls is a guess in the manner of the place: what is a shop, a flat or a hall by the map's use, size and height, storeys by height, windows, doors, garages and paint by chance with a seed. There is no sign, number, name or brand.
The county's terms are written down in [the guest room's README](../../venues/sm_dewey/README.md).

**The trees.** 928 street trees stand where the city has counted them, with the kind it wrote down. 873 of the 939 on its list have the crown that the laser saw, in the middle 1.0 m from the city's point, also in the islands of 23rd Street and Ocean Park Boulevard (`lanes`: where the town has asphalt); the others were too small or are gone, and stand as high as the city's class says.
1,531 more stand in gardens and yards where the laser saw a crown and no roof: place, height and breadth measured, **the kind is a guess**. Within 20 m of the way the crowns cover 78 % of the ground that the laser's do (`shared`), and part of the rest is the deck of the I-10, which is no tree. 245 shrubs, 948 low bushes and 76 hedges are as high and as broad as the laser saw them; what grows there nobody knows, so all wear one leaf. Every plant has the colour that the
photograph has at its place. Thirteen kinds of tree stand for the city's 71: a Brisbane box also stands for magnolia and camphor, a pepper tree for strawberry trees. Jacarandas are in blossom, as they are in late May, and in the photograph of 11 May. The garden walls stand where the laser saw them; what they are made of is invented.

**Asphalt and lines.** The tint is that of NOAA's photograph beside white paint, a little bluer than grey. How light it is, 0.12 (0.113, 0.122, 0.125), stays an assumption: against the paint the photograph has 0.36, which with paint of 0.7 would be lighter than any asphalt, so its curve is not true to light. The streets and the guest room's square now have the same, and shine alike in the sun: the square's own light had made rough asphalt mirror four times too much. Dewey Street has its double yellow line on both sides of the seam, and 23rd Street a yellow line at either side of its islands.

**Measured:** where streets and houses are (the map), the height of 1,027 of 1,053 houses (the map, which has them from Los Angeles County), the ground, the five traced streets, and the width of Berkeley Street and of the streets that touch the guest room's square. **Guessed:** the widths of all other side streets, by their kind; how light asphalt (0.12) and concrete (0.33) are in daylight. **Invented:** where a crack, a sealed seam or a patch lies. **Left out:** lowered kerbs before driveways. **Not there yet:** traffic, the gates of the
railway crossing, lowered kerbs, and whatever lamps stand hidden under the crowns of trees.

**What stands beside the way.** All out of the laser's points of 2023 unless said otherwise.

| | Measured | Inferred | Invented |
| --- | --- | --- | --- |
| 99 wooden poles | place, height, direction, height and breadth of each cross-arm, within 85 m of the way; the row along Nebraska Avenue fitted by hand | | the thickness, the insulators |
| 74 spans of wire | | that a wire hangs between two poles whose arms look at each other within 95 m | how many, and how deep they hang |
| 15 street lamps | place, height, arm. Three of them fitted by hand. What the laser showed and the photograph did not, branches and arms of signals, was dropped | | the lamp's form |
| 22 masts of signals at seven places, one of them the railway crossing | the foot, direction and length of each mast, and its street lamp | how many heads an arm has; which direction goes with which | the seconds, by the engine's `signal_cycle.gd` from speed and width |
| 16 stop signs, 9 bus stops | the map has them, with bench, bin and shelter; round blue roofs at three stops are in the photograph | the place at the kerb | the sign of a bus stop is blank |
| 212 parked cars | which places at the kerb had a car on them that day, and whether a high or a low one | | which model and which colour. No plates, no names. One that stood partly on the green cycle lane stands between lane and kerb, moved by 0.55 m at the most (`Cycling` in `kerb.py`) |
| the bridge of the I-10 | height, outline, skew, the wall and the barrier in the laser; three spans, the longest 21 m, 41.8 by 42.9 m, 4.64 m clear, concrete tee beams, 1965: National Bridge Inventory, structure 53 1600 (public domain) | where between the abutments the two rows of columns stand | how many columns and beams, the paved banks; the joints over the columns and at both ends, and that the wall is laid in lengths on a foot of concrete: as the state builds them. There is no railing: the laser shows the wall, 3 m high, at both edges and nothing beside it |

Laser and drawn kerbs disagree by a metre here and there. 51 poles, lamps and masts and 125 trunks stood on drawn asphalt; they stepped back behind the kerb, by 3.3 m at the most. Everything here is hard, as are the 117 garden walls and the hedges: 17,500 walls of the ground, of which a car asks only those
within a few metres. A trunk is a thirty-fourth as thick as its tree is high, which nobody measured. `tests/streets_solid.gd` lets the car drive itself there and back among all of it, and then into a car, a signal and a trunk.

`game/story/places/sm_streets.gd` draws the ground with the engine's `streets/sheet.gd`. It is an entry in `extras` of the scene `sm` in `game/data/journey.json`, so the story's own script needs no line for it. `tests/streets_views.gd` takes pictures every 250 m from the
driver's seat and from above.

**Seen beside the photograph.** [Thirteen places on the way](../../../docs/streets.webp), every 250 m: the driver's seat in Chrome, the photograph from the air (NAIP 2022, NOAA of 28 January 2025; both public domain), and the made street from above. [Three places between 850 and 1,280 m](../../../docs/streets_850.webp), with the drawn houses, beside the same aerial photograph and the laser heights. [Three between 1,280 and 1,710 m](../../../docs/streets_1280.webp), with the shops and offices. [Three between 1,710 and 2,140 m](../../../docs/streets_1710.webp). [Three between 2,140 and 2,560 m](../../../docs/streets_2140.webp), with the crossing at Pico Boulevard.

**Still unlike it.** Lamps that crowns hide, the gates of the railway crossing and lowered kerbs are missing. The bays at right angles to Nebraska Avenue hold the 42 cars that stood there in NAIP 2022 (`stands.json`), light or dark as photographed. The last eleven of the photograph are missing, because the drawn asphalt ends before them.

**What it costs.** With both mains of 28 December and the engine's `feat/guest-room` the whole story passes (`tests/story.gd`, 131 checks). `tests/streets_drive.gd` drives the way in Chrome at 40 miles an hour, 1280 by 720 on an M2 Mac mini without threads: see [STATE.md](../../../STATE.md). The last drive over the whole way, with everything in it, had no frame over 25 ms. It must be exported with `renderer.js` of the engine, as `tools/story_web.py` does, or all that is white burns out.

## Houses and gardens, whole

```sh
python3 homes_fetch.py ATUM WORK/s1 0 420 75   # 20 s for each stretch: s2 420 850, s3 850 1280, s4 1280 1710, s5 1710 2140, s6 2140 2560, s7 2560 3420 75 3365 105
python3 homes.py ATUM WORK measure 1 2 3 4 5 6 7 # 30 s each. homes/N
python3 homes.py ATUM WORK draw 1 2 3 4 5 6 7   # 30 s each, those that SHOWS names. game/data/story/sm_homes, sm_homes_2 ..., sm_streets/yards.* and homes.json, shrubs behind the trees in sm_plants, and WORK/houses_left.json
# homes/drawn.json has changed with it: build the town and its colours as above, then `draw` once more, for the gardens look at the ground of the town
(cd ATUM; python3 -m tools.houses.dress WORK/houses_left.json .../sm/houses_styles.json OUT)      # the plain houses that are left: OUT goes to game/data/story/sm_houses
```

`plants.py place` writes the trees without these shrubs, so `draw` comes after it.

- **Measured** (USGS laser survey of 2023, public domain): each slope of each roof, its eaves, ridges, hips and valleys, chimneys, how high every part stands. In the middle 94 % of a house's survey lies within 15 cm of what is drawn. (NAIP of 2020, 2022 and 2024, public
  domain): the colours of roofs, lawns, beds and paving where no tree hides them.
- **Inferred**: where a wall stands below its eaves, which side is the front (the nearest street that is no alley), a garage where a paved strip ends at a wall, and the kind of house, by its size, height, form and roof. The kinds are those of Sunset Park: bungalow, cottage,
  low ranch house, white Spanish house with tiles, box of the last years, garage or shed behind.
- **Estates.** Small houses in rows, as wide, as steep and as close as each other, were built at once and painted at once (ATUM `tools/houses/planes.py`, `estates`): the court north of the way from 1,010 to 1,240 m. Which paint is invented, the paler ones only. Where crowns hid one of them from the laser, it is inferred: its outline of the map, moved like all others, under four slopes as high and as steep as its fellows'. 18 of 41 stand like that.
- **Invented**: windows, doors, paint, sills, gutters, vents, meters, lamps, and which shrub stands in a bed. No house was looked at one by one. No address, parcel, name or tax row was asked for or kept, and nothing here shows how somebody lives.
- The square round the guest room keeps the houses of `sm_dewey_block.gd`.
- **The map lies a metre aside.** 247 houses that the laser saw stand 0.73 m east and 0.81 m south of their outlines in OpenStreetMap (median; half of them within 0.2 m of that), and on the photograph the asphalt of the alleys lies as far south-east of their lines. Houses that were measured then stood in alleys that were not. `frame` in `changes.json` moves all outlines there, `roads` 28 alleys and yards and 19 drives and ways through car parks between moved houses, 17 of these without the joint at the street (a third number, 0), and the plain houses of `sm_houses` go along. 27th Court goes 0.9 m further north-east: there the photograph shows the asphalt that far from the building.
  The build refuses houses that take a lane its room (ATUM `tools/streets`). Before and after, in metres between houses: Hill Place North 2.67, 1.18 with the measured houses, 3.35 now; the alley south of it 2.77, 1.04, 3.20. With all six stretches drawn no lane or turn of the town falls below 2.2 m that had it, and no middle of a lane leads through a house that it ran beside on the map.
- **What stands beside the lanes** steps out of a car's way: `Beside` in `kerb.py` for trunks, shrubs, poles, lamps, signs and masts, and parked cars go over to the kerb by 0.6 m at the most where the asphalt reaches. 16 trunks and poles stepped aside for that, by 2.4 m at the most, beside the 286 trunks and 80 poles, lamps and masts that stood on drawn asphalt; 39 parked cars moved over; shrubs whose stem a car would touch are left out. Of 5,576 lanes and turns a car touches something on 115 (147 before).
- **Each wall once.** The town has the outlines, bays included, from the first moment; `homes.json` of a parcel holds only walls that the town lacks, at present none. `python3 tests/homes_once.py ATUM` checks that, and that manifest, journey and `SHOWS` name the same stretches.
- **Where it does not fit:** `fits()` in `homes.py` leaves out what the map calls a shop, an office, a school or a hall, and anything without a word that covers more than 620 m². Those stay in `sm_houses`, with fronts by `styles.py`. What the map calls apartments and covers more than 150 m² is drawn as flats.
- **Shops and offices.** `massing.py` cuts a building with one flat roof into dozens of boxes two metres wide, and no window fits on those. `blocks.py` takes what the map calls a shop, an office, a hall or a school, and any plain house over 900 m², if most of its roof lies within a metre of one height: 65 in the whole town stand as blocks. Outline, height and ground are measured; which walls look at a street is inferred, and so is the use of a large building without a word on the map that stands wall to wall with an office. The fronts are invented by rule (`styles.py`): a shop every seven metres with a window, a door and a name or an awning; an office with bands of glass or glass between piers and one name at its door; flats with sliding windows and balconies; a parapet round each roof. The twelve names (`SIGNS`) are invented and stand for nobody. No building was looked at one by one. A building with two roofs that the laser tells apart (2.2 m or more, each at least a sixth of it) stands as two blocks, and a wall of the higher one opens only above the lower roof: three in the town, one behind the shops at 1,540 m, two beyond Bubuey's. What fits neither rule stays as it was.
- **Parcels:** stretch 1 comes with the first download, each of the others (`sm_homes_2` ...) on the way (`on_the_way` in `journey.json`). `sm_streets.gd` brings one from 400 m on and lets it go at 440 m, so there are two or three at a time. A square of 64 m with fewer than three houses is drawn with its neighbour (`joined` in `homes.py`), for each square costs three draws and its shadows.
  A parcel of houses alone has no parked cars, signals or things: `tests/streets_solid.gd` asks only the stretches of kerb for them. `tests/streets_drive.gd` with `?late=40` lets the parcels come during the drive and tells the longest frame meanwhile, with `?late=99999` never, to compare the memory.
- **Beds** are planted as far as one sees into a garden from the street, 24 m from its middle: low shrubs in drifts of one kind, 5,727 with those along the walls. Where a bed is comes from the photographs and the laser, what grows in it is invented.
- **Not there yet:** trees and houses farther than some 90 m from the way, where the extract of the map and the tree survey end. One sees it from above and at the end of a side street, not from the way. Blades on the lawns.

[Pictures](../../../docs/sunset_park.webp), from above, left then right: a house of this kind (photograph "North of Montana Santa Monica CA5" by Sunsetwatcher, Wikimedia Commons, 2012, [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/), cropped; another street, for the manner only) and one in the game;
the chase view at 23rd Street and the driver's seat; two views in Chrome; the aerial photograph of 2022 (NAIP, USDA, public domain) and the game from 170 m. The sheet as a whole is under CC BY-SA 3.0 because of the first. It is not shipped with the game.

## From Berkeley Street down to the sea

Six more kilometres in the same town: Stewart Street, Olympic Boulevard, Lincoln Boulevard, Santa Monica Boulevard, Ocean Avenue, the California Incline and the first 500 m of the Pacific Coast Highway. They stand as they were before the fires of January 2025. Of the photograph of that month
only the road's own surface, paint and kerbs were taken. The town has 949 sections now; the page fetches those beyond 180 m of Dewey Street while one drives.

| File | What it is |
| --- | --- |
| `kerbs_sea.json`, `trace_sea.py` | Both kerbs of the six streets out of the laser's points of 2023 (ATUM `tools/streets/kerbs.py`), and the paint, crossings and medians read off two photographs. Which photograph counts where stands at its head. It writes into the same `traced.json` |
| `olympic/`, `shore/` | What the folder above has for the first part of the way, for metres 380 to 3010 and 2970 to 6060: `leg.json`, the plan and measures of the houses, `edges.json`, `trees_known.json`, `high.npz`, `stands.json`, `street.json`. The scripts take the name as their last word |
| `park.tif` | Bare ground of the bluff and of Palisades Park every 2 m, by `bluff.py`, for `ground.json`: the coarse model beyond `laser.tif` lifts the edge of the park by four metres |
| `bluff.py`, `bluff.npz`, `bluff.json` | The bluff beside the Incline and the highway every metre, from the laser, and what ATUM `tools/streets/bank.py` is told. The town leaves a hole for it (`holes` in `changes.json`) |
| `sea.py`, `pier.json` | Santa Monica Bay, the beach, the mountains to Point Dume, Palos Verdes and the pier |

```sh
python3 bluff.py ATUM WORK                                                 # first, if the bluff changed: the ground, the town and the plants all go by its outline
python3 trace_sea.py                                                       # after trace.py. Then ground.py, build and coloured as above, with concrete_road=0.29,0.285,0.27
for leg in olympic shore; do for step in city high hedges grow lanes; do python3 plants.py ATUM WORK $step $leg; done; done; python3 plants.py ATUM WORK place
python3 street.py ATUM WORK olympic; python3 street.py ATUM WORK shore     # then tools.kerbside.street for each, into sm_street_olympic and sm_street_shore
(cd ATUM; python3 -m tools.streets.bank .../bluff.json .../game/data/story/sm .../game/data/story/sm_bluff)      # and bank.json and bank.bin of it into sm_streets, for the feet of the trees
python3 sea.py ATUM WORK fetch && python3 sea.py ATUM WORK
```

| | Measured | Inferred | Invented |
| --- | --- | --- | --- |
| The Incline | line, kerbs, slope, the edge of its shelf, the retaining wall to its right | the barrier between lanes and footway, 0.81 m; the size of the slabs | |
| Its arch rail, 390 m | where it stands and that it is 1.37 m high | the pitch of its posts | the form of the openings |
| The bluff | the ground, how light and how green a place is, where and how high its scrub stands: on 65 % of the slope beside the Incline and half of the one below it | the paler ground at its foot | its buff and grey-brown, the runnels and layers; which shrubs they are |
| Three footbridges, two of them over the highway | line, height and ramps | columns and depth of the deck, the last flight of the one at the foot of the Incline | the rails |
| The light-rail viaduct over Olympic Boulevard | line, height, breadth, both ramps, four columns | three columns beside and between the lanes, the girder, the parapet | |
| 71 masts of signals, 52 lamps, 41 poles | as on the first part | | |
| 83 parked cars | 62 on Ocean Avenue and Santa Monica Boulevard as NAIP 2022 has them, 21 of the laser's, which flew over empty kerbs early in the morning | | model; paint where the laser saw them |
| 377 houses | outlines and heights of the map, roofs of the laser | | walls, windows, paint; no sign and no name |
| Trees | place, height, breadth, and the city's kind for street trees | Canary date palms and fan palms by the city's list, in Palisades Park by the shape of the crown | |
| Beach, seabed, mountains | USGS CoNED and 3DEP | that May is green on the shaded slopes | the colours |
| The pier | outlines of deck and houses, where the wheel stands (map) | houses without a height are 7 m, the deck lies 6.7 m up | piles, spokes, colours |

**Sources and licences.** Laser points: USGS 3DEP, Los Angeles 2023, public domain. Photographs: NAIP 2022 (USDA) and NOAA emergency imagery of 28 January 2025, both public domain. Seabed and beach: USGS CoNED topobathymetric model, Southern California, 2016, public domain. Mountains: USGS 3DEP 1 arc-second, public domain. Streets, houses, pier, railway: OpenStreetMap
contributors, ODbL. Street trees: City of Santa Monica, open data, ODC-BY. Nothing from Google or from any picture without a free licence. No names, plates, faces or brands.

**The bay's colour** is chosen, between the clear water off Big Sur and that below the Golden Gate.

**How it comes and goes.** `game/story/places/sm_streets.gd` asks for the parcels of a stretch 900 m before it, builds it from 430 m on, 4 ms in each frame (ATUM `display/bits.gd`), and lets it go at 700 m. `sm_coast.gd` does the same with the bay, by how far west one is. [What it costs](../../../STATE.md), [each 500 m beside the photograph](../../../docs/to_the_sea.webp).

**Not there:** people, moving traffic, trains, the lifeguard towers, the Ferris wheel's motion, shop signs, lowered kerbs. Crossing stripes on Stewart Street at Olympic Boulevard are a few decimetres off.

# Where the work stands

## Ocean Park 1 · 30 December 2026

The Ocean Park checkpoint adds measured beach shelters, rope posts, planting,
Sapphire S1.02, the TechnoPark entrance and lighting, school fronts and two
types of villa gate inside the existing map. Reusable parts and the optional
visitor loader live in Atum. This place owns the measured dimensions and poses.
Photos are references only. The public build uses Atum's redistributable
characters. An authorised external wardrobe is optional.

Resume with `feat/ocean-park` in both repositories. This branch includes
the fleet work. From this directory with Atum checked out alongside
Wanderlust, restore the pinned files before following [the build guide](README.md).

```sh
python3 engine.py fill ../../atum-world
python3 engine.py
python3 tests/papers.py
```

Atum `b4833ce` includes fleet revision `ddf6fa5`. The two game locks
match on all 190 vehicle files. On this map all 27 installed models
completed the 60-step turn on Đường Tiên Dung. The ten comparison pairs
were taken before the last vehicle exports.

Follow [the Ocean Park checks](tests/ocean_park.md) after rebuilding.
The 4.36 km Sapphire–TechnoPark–lagoon simulation reached both stops in
611.25 seconds with no recorded bump or recovery on the earlier map.
Repeat on the current build. Newer mapped buildings obscure part of the
lawn photograph. Treat villa styles as examples, not surveys of specific plots.

Open the [offline comparison](../records/runs/ocean-park-2026-12-30/Ocean-Park.html)
in a browser after checkout. All ten pairs passed the camera match with
public visitors. Trees cover some colour samples on the school and tower.
On the lagoon the mean absolute channel difference was 23 on a 0–255 scale.

The new [counts](research/counts.json) record 1,248 scroll lamps and 320
fewer low lamps, three fewer park lamps and 51,054 plants. The TechnoPark
band and lake star have 365 and 402 lights after the spacing checks. Leave
room at the gates when reviewing the drop from 392 to 377 groups and from
1,548 to 1,449 parked scooters. The placement test flagged eight of 75,431
items, one coconut off the map, one hedge in a building and six drains at
the wrong level. High kerbs are outside that test.

## Shared vehicle pipeline in Hanoi · 30 December 2026

Hanoi uses Atum's shared vehicle generator, traffic meshes, crew and
suspension. The game supplies its traffic choices, dashboard stops, VF 7
steering and travel settings and the street cameras. All 33 models passed
Atum's fleet audit and a 60-step turn in Hanoi. The ordinary game uses 27
of them including its fallback. The other six were added to a test copy only.
See the [checkpoint record](../records/runs/hanoi-fleet-2026-12-30.md) for recovery,
measurements and open visual checks.

See [the road tests](tests/vehicles.md). Compare the same cameras and
traffic seed at both quality settings. The 33-model comparison includes
optional models outside the normal traffic selection. Earlier renders are
controls and do not establish visual approval of newly exported bodies.

- **VF 7 surfaces, 28 December 2026.** [Atum World `54b1130`](https://github.com/anka-ventures-labs/atum-world/commit/54b1130d38149fe4a953a40c6dab0670aca6e6b3) refits the door highlights, the rounded corner above the charging flap and the windscreen bow. Review the Neptune Grey car at 09:42 on Sapphire in both presets. The close view still shows a small pinch at the end of the bonnet near the pillar. The measured lower front corner is 6.0 mm off one outline, previously 5.3 mm. The other vehicles, traffic logic, tint and paint settings are unchanged in this update. Keep the remaining cars on their existing recipes while visual review and Mac timing are open.

- **VF 7 windscreen and bonnet, 27 December 2026.** The [Atum World pin](https://github.com/anka-ventures-labs/atum-world/commit/cd797da909065ff4075fd9a895d7e4069d032eec) changes only this vehicle relative to `bdb5a4c`. The maximum rise from glass to roof fell from 23.9 to 6.7 mm over 15 mm. The largest side-view errors along the screen and bonnet fell to 8.9 and 7.5 mm. All 2,706 wiper contact samples hit the pane with at most 0.35 mm offset. The camera solutions still disagree on the top edge. Tint and gloss are estimates. Keep the rest of the fleet unchanged pending visual review and a run on target hardware.

- **VF 7 fit and vehicle inspection, 27 December 2026.** The [Atum World pin](https://github.com/anka-ventures-labs/atum-world/commit/36648528edf774575726364998ec0aad766eff68) changes only the VF 7 among vehicles compared with `ebf1197`. Both bumpers, the tail beside the vertical lamps and the roof aerial were refitted. Across 660 photo samples the 90th percentile fell from 16.8 to 10.7 mm. The 27 mm windscreen discrepancy and the upper wing transition remain. Inside the wheel housing the steering test measured at least 24.6 mm clearance. The [vehicle production protocol](atum/tools/vehicles/PIPELINE.md) adds a shape check before lighting, per-axle checks and a local report viewer. Await visual approval before changing the rest of the fleet.

- **VF 7 benchmark and vehicle workflow, 27 December 2026.** The earlier [Atum World pin](https://github.com/anka-ventures-labs/atum-world/commit/d2862472f9dff2d33bafd44819876dee7fc02024) changes only the VF 7 among vehicles relative to `056824a`. The rear light, glass and paint now follow a common fitted section. The measured peak along each bonnet crease is 0.254° in the reflection test. The body has 343,597 triangles including seams. The middle and far copies use 11,996 and 2,496. The four meshes grew by 325,664 bytes in total. The [production workflow](atum/tools/vehicles/PIPELINE.md) runs in an Atum World checkout with the authored recipes. Compare the rear quarter and bonnet in Sapphire before using these settings on another car. The front bumper, aerial, on-device frame time and moving reflections still need review.

- **VF 7 surfaces, 27 December 2026.** The previous [Atum World pin](https://github.com/anka-ventures-labs/atum-world/commit/3a813170939debad27506b0dbc9545f968b8da7e) changes only the VF 7 among vehicles. The panoramic glass has a shallow estimated arch and a fitted seal at both front pillars. The packer preserves reflections on narrow triangles, and the tyres face outwards for lighting. Body triangles rose from 313,458 to 329,666. The middle and far copies use 11,999 and 2,498. The nine Hanoi checks passed on a copy with matching game assets. After pinning, the steering check measured 24.6 mm of clearance, and 27 shared vehicles loaded at both traffic distances. Compare the eight matched pairs at Sapphire with `bdf298c` using Neptune Grey at 09:42. The largest rear lamp outline error is 49 mm. Keep other models unchanged pending visual review and a frame time check on Mac.

- **First VF 7 benchmark, 26 December 2026.** The game pinned [Atum World #75](https://github.com/anka-ventures-labs/atum-world/pull/75) at `f419f50`. This pass rebuilds only the VF 7. The tray, wheel wells, roof opening, headlamps and wheel details use the measured wheel and body references. The cabin is fitted and lit again. Its control points, driver and passenger locations, doors and wheel pivots are unchanged. Mid and far copies use 11,998 and 2,499 triangles. The roof, lamp and steering checks live in Atum World. Review in Sapphire at 09:42 with the Neptune Grey car before adopting this recipe elsewhere. The first review found a 35 mm step at the bonnet. With the corrected fit both sides measure below 10 mm. The rear lamp corner remains up to 47 mm off the photo outline, and motion and Mac performance still need review.

- **Fleet, 26 December 2026.** The shared vehicle changes went into [Atum World #75](https://github.com/anka-ventures-labs/atum-world/pull/75), pinned at `662624b`. A Godot check loaded all 27 shared vehicles at both traffic distances, including taxis and bikes, and submitted 54 instances. The two local stand-ins were outside this check. The engine also brings the landscape and street tools already on the parent branch. No route, traffic mix or map inputs changed here. Run `python3 engine.py fill ENGINE` after a fresh checkout to restore the assets omitted from Git.

- **Works:** Vinhomes Ocean Park from map data, 3.3 by 2.5 km: streets, fronts, water, planting, furniture, people, traffic with taxis and buses, a car to get into that also drives to six places by itself. `sh tools/all.sh`
  makes all of it from `sources/` (5 minutes 51 on a busy server).
- **Whose code:** the place holds data and choices. Car, screen, traffic and its drawing, buses, sounds, keys, saves, photographs, clock and rain are Atum World's. `game/place/` is one short script for each kind of thing.
- **The VinFast fleet** comes from Atum World by `engine.py add` (`tools/all.sh` does it). The player drives the VF 7 with its cabin. In the traffic: VF 3, VF 5, VF 6, VF 7, VF 8, VF 9, VF e34, the cyan taxis Herio Green and VF e34, the scooters Evo200, Evo Grand and Klara S, Limo Green and Minio Green in cyan as taxis and in other colours. Only the EC Van is missing.
  VinBus drives and stands in its depot. What drives as soon as its folder is there: `sheet.json`, `body.glb.bin` and `far.glb.bin`, or a sheet that names the car it builds on.

## Measured, 23 December 2026, software renderer, 1280 x 720

| Street view, 9:30 | Draws before, picture + shadows | Now | Of these the level ground, before | Now |
| --- | --- | --- | --- | --- |
| Sapphire | 1,467 + 1,298 | 558 + 700 | 923 + 573 | 21 + 13 |
| Between the towers | 1,643 + 1,171 | 583 + 550 | 1,062 + 600 | 20 + 11 |
| VinUni | 962 + 1,060 | 304 + 327 | 668 + 721 | 17 + 11 |
| Hải Âu | 241 + 407 | 135 + 222 | 99 + 164 | 5 + 10 |

On 24 December the finish of Atum World went underneath. Triangles and draws, picture + shadows, with traffic, `--cheap` being the way for weak hardware:

| Street view | Before | On the finish | Cheap |
| --- | --- | --- | --- |
| Avenue, 10:00 | 2.5 + 5.2 M, 464 + 522 | 2.2 + 4.8 M, 437 + 471 | 1.8 + 4.0 M, 425 + 446 |
| Hải Âu 2, 10:00 | 2.5 + 6.5 M, 450 + 567 | 2.4 + 6.4 M, 412 + 516 | 2.3 + 6.3 M, 368 + 447 |
| Hải Đăng, 10:00 | 2.6 + 6.0 M, 622 + 608 | 2.6 + 6.0 M, 626 + 614 | 2.0 + 4.5 M, 571 + 468 |
| Salt lagoon, 10:00 | 2.4 + 6.0 M, 373 + 431 | 2.3 + 6.0 M, 370 + 431 | 2.0 + 5.5 M, 357 + 383 |

`atum/tools/play/bar.py` on sixteen fixed views: eight things fell short of the best earlier place before, five now. Road grain and stains pass everywhere (fine 2.4 to 3.5 at 5 m, before 0.4 to 1.2). Pavements are still too even (0.9 to 1.4, the bar is 1.6). The
fifth, "things for every ten metres of kerb", counts only what the pack set, not our own lamps, bins and signs.

In the evening of 24 December, on Atum World efaa2e2, from behind the VF 7 as the owner shows it (`game/data/drive.json`), full quality, 10:00, million triangles:

| View | Picture | Shadows | Shadows with four maps to 400 m, as before |
| --- | --- | --- | --- |
| Start | 4.5 | 1.3 | 1.6 |
| Avenue | 3.6 | 1.1 | 1.5 |
| TechnoPark | 2.5 | 1.0 | 1.3 |
| San Hô | 3.6 | 1.0 | 1.3 |
| Hải Âu 2 | 3.8 | 1.4 | 1.7 |
| Mall | 4.0 | 1.5 | 3.0 |
| Lagoon, 16:00 | 4.2 | 1.1 | 1.5 |

Two shadow maps that end at 260 m do for this place. The goal is 5 for the avenue and Hải Âu 2 together with their shadows: 4.7 and 5.2. Middle quality was not counted.
On the card the engine counts 1.2 GB at 1280 x 720 before `tools/play/pack.gd` has packed the pictures, and 0.6 GB of plain memory beside it. A software renderer needs 5 to 6 GB for the same place, which says nothing about a Mac.
**No frame rate was ever measured on a real graphics card.** `sh tools/try.sh numbers` does it (README.md).

Processor time of the main thread for a frame, without a screen, on a busy server, so for comparison only (`cpu_quick`, 24 December, before and after Atum World 5f61e16): mall 23.5 to 5.8 ms, lagoon 30.3 to 7.5, Hải Âu 2 15.2 to 9.2, avenue 24.8 to 10.3. On c2e8c42, on a quieter server: 5 to 7 ms at all seven places, as just before that pin.

**The lakes were covered** in commits e632173a and 4e314511 (24 December, on Atum World efaa2e2 and 65a31eb): all 47 waters, the salt lagoon too, lay under the plain land. The engine had begun to load the plan of the ground with two of its three numbers, and `delta.gdshader`
read from the third where water is. It had a copy of its own from 3d9a9f36 (the same evening, on Atum World 5f61e16) and asks the engine's `anka_lies()` since Atum World c2e8c42, and the check `water` measures it: with the fault 526,988 of 530,594 m² lay under the land, now 122.

## Every quarter of Ocean Park 1, 24 December 2026

Counted in the built town against the map's own areas, the published numbers in `research/buildings.json` and Vinhomes's drawings (`research/plan.json`). A look rests on a **photograph** measured or seen there, on a **neighbour** that was measured,
or on a **guess**. The target is all of it at one standard. The showcase drive comes first, marked with *.

| Quarter | Buildings: ours, and what is known | Look rests on | Photograph wanted | Next |
| --- | --- | --- | --- | --- |
| Sapphire 1 | 11 towers of 11 | neighbour: S2.12 | any tower from its street | own bays where they differ |
| Sapphire 2 * | 16 of 16 | photograph: two walls of S2.12, a gable at Vinschool | ground floor with shops, by day | shops, signs, courts and pools from drawing 3 |
| TechnoPark * | there. Its fins rise along two straight lines, 9 to 25 m, read off the picture from the avenue. Canopy at 4.8 m, a bed of hedge and flowers along its kerb | photograph, at night only | by day | the back, ends of the other three sheets of fins |
| Masteri Waterfront * | 6 of 6 | photograph: M3 before it was finished | finished, by day | its commercial plot: three rows of shophouses stand on the drone picture, here are 21 loose boxes seen by a machine |
| The Zenpark | 4 of 4 | photograph from 1.4 km, bays of a neighbour | near | Japanese garden, ochre piers, from drawing 4 |
| The Pavilion | 4 of 4 | guess, as Zenpark | any | |
| The Ocean View | the map's name for Zenpark, Pavilion and Lumière together | see there | | |
| The Zurich | 3 of 3 | façade grid of a neighbour | any from outside | |
| The Beverly | 4, all that the map has | guess, as Zurich | any | handover was planned for the end of 2026: finished or not? |
| The London | 3, all that the map has | guess, as Zurich | any | the same |
| The Paris | 5, all that the map has, on ground it calls a building site | guess, as Zurich | any | handover is planned for 2026 and 2027: may stand in scaffolding |
| Lumière Orient Pearl | **being built**, 28 November 2026: 2 raw towers of 4, the eastern half open earth, as the satellite saw it. Begun March 2026, two topped out in October, handover 2027 | footprints: drawing 1 and shadows. Look, nets, cranes: guess | the site from the street | |
| Masteri Lakeside | **being built**: 2 towers of 34 to 38 storeys cast full shadows. The third that is published was not found | the same | the same | which body is which tower |
| The Senique | **being finished**: 3 towers, 37 storeys, topped out 6 May 2026, handover 2027 | the same | the same | |
| San Hô * | 175 villa outlines against 142 published. Explained: in the twelve rows 117 are whole buildings and 46 are halves that the map draws singly, 23 buildings, together 140. The rest are loose ones. 89 shophouses in 10 rows | photograph from the air, white and slate | from the street | every house with its number and kind, from drawing 7 |
| Ngọc Trai | 350 villa outlines, 339 published. Rows and shophouses in 17 outlines | photograph from the air | from the street | larger detached houses are not told from halves yet |
| Hải Âu * | 512 to 522 houses published. 113 blocks of three from drawing 8 in rows along Hải Âu 2 and 3, and beside them outlines seen by a machine, partly fragments | one row across the bus depot, photograph | Hải Âu 2 by day | the rest of the rows from drawing 8, 30 fragments out |
| Sao Biển | 186 villa outlines, 188 published. 122 row houses and 350 shophouses in 41 outlines | shophouses at the mall: photograph. Villas: as elsewhere | a villa street | 14 fragments out |
| VinUni * | its 9 named halls, tower, sports hall, dormitory, gate, two colonnades, fountain, barrel roof, spire with its golden bunch of leaves | photograph. The figures of the fountain are plain stand-ins | the gate from near | roof gardens, clipped cypresses, statues |
| Vinmec hospital | **never begun**: bare earth on 28 November 2026, so a fenced empty plot here. The one that opened in March 2026 is in Ocean Park 2 | satellite, 10 m a pixel. The hoarding is a guess | | |
| Vincom Mega Mall * | there, its far corner moved by 3 m and the wall with the yellow fins turned back by 15 degrees, seen over 27 m, the rest of it guessed. Fins, screen, roof on a trunk, charging sign | three photographs, one camera solved to a pixel | the entrance itself | what is behind the fins, shops with names |
| Vinschool, 4 schools | there. The primary school has four storeys by its photographs, the others a height from the raster | primary: gate and court by two photographs. Kindergarten: **wrong**, it wears the primary school's front | | grounds with walls, gates, courts and trees in stakes |
| Brighton College | there | photograph | | running tracks, solar roofs, slanted parapets |
| Other school plots | gone through one by one on drawing 1 and the satellite picture of 28 November 2026. **Built and missing in the map:** four storeys beside Vinschool's secondary school, by its plot The Dewey Schools (inferred). Bare earth on five plots, meadow on two, shophouses in place of three. Blue-violet courts on one | satellite, 10 m a pixel | the Dewey front, which is said to be curved | |
| Car parks | 4 drawn, at least 5 on the drawing | photograph of one from the air, one from the street | | the glass pool hall on a roof |
| VinBus depot | office, four open roofs on posts, fence between white pillars, buses | photograph. How many buses: guess | | round corner of the office, its letters, the wall with the sign |
| San Hô lake, VinUni lake * | there | photograph at night, from the air by day | shore by day | walls and paths of the shore from drawing 3 |
| Ngọc Trai lake | there, the same sand | photograph from the air and one on the beach | | pavilion on the round pier, fountain like a sail, lamps along the water's edge |
| Salt lagoon * | there, white sand trodden into bowls, the lawn running out thin into it | sand, edge, huts and loungers: photographs on the lagoon and from the air. Water: colour and the shelf's edge from the air, depths estimated | any of the lagoon | water and furniture of the beach |
| Parks and courts | as in the map | guess | any | from drawings 2, 3, 6 and 7 |
| Edges: the brigade, two graveyards, water works, villages, expressway | there, heights estimated | villages: guess. Land: photographs from the air | village street | the brigade's block of flats has a guessed height |

## Beside photographs, since 23 December 2026

Nine photographs have solved cameras (`research/cameras.json`, made with Atum World's `tools/fronts/read.py`), and the game was drawn from the same places. Two of Vinhomes's layout drawings are tied to the map: Sapphire 2 through 16 towers, 1.6 m
off on average and 2.8 at worst, Hải Âu through seven crossings, 3.6 and 5.1.

| What | Now rests on | What it was before |
| --- | --- | --- |
| Sapphire towers | measured: storey 3.27 m, order and width of the bays on two walls, colours, light strips at night. Other walls are put together from those bays | 3.15 m, one row of bays repeated, no lights |
| Masteri Waterfront | measured: storey 3.5 m, bays of two walls, navy glass, beige piers, four beige storeys below. Drawn 14 to 18 m higher than the map has it | as Sapphire |
| TechnoPark | measured at night: storeys of 3.80 m, light points 2.9 m apart, crown, lit shaft between the towers. Height published and found again within 2.5 percent. Its glass by day is an estimate | 4.14 m, no lights |
| Avenue, San Hô and mall streets | measured: crowns 9 to 12 m, 11 to 12 m apart, two rows in the median, fan palms 8.7 m high (measured later on, see below) and 9 m apart, slabs of 0.6 m, red and yellow rows of pavers | palms in the median, guesses |
| VinUni | measured on building D, the main block and the tower: 4.5 to 4.7 m a storey, arcade of 5.9 m. It stood at half its height before | 3.15 and 4.2 m |
| Shophouses | one bay measured at the mall part by part, `research/shophouse_bay.json`: floors of 4.9, 4.65 and three times 3.4 m, a bay every 12.6 m, grooved bays, ribs, lattice, strings, iron. How far things stand out is a guess. Hải Âu 2 and the attached houses on San Hô get the same parts on 6 m, with shops below: no photograph of them | beige rows of 3.4 m, later flat ones |
| Ground at the mall | the kerb solved from two photographs: a bay of asphalt up to 20 m deep before the mall, the carriageway 6.5 m nearer to it than the map says, slabs of 0.4 by 0.83 m in three tones and squares of 0.4 beside the kerb, a row of palms | slabs of 0.6 m all the way to the map's road |
| Night | walls of the towers lilac to white, rooms amber and white. In the pictures of 2020 or 2021 6 to 20 windows in a hundred are lit, here up to 62 in 2026: estimate. The red front with the yellow star is `shows` in data/finish.json, on national holidays or by `-- --show holiday` | brown walls, dark rooms |
| Villas | white walls, slate gables, tall round windows, black iron: seen on four pictures. Sizes by eye | yellow and terracotta, wrong |
| Hải Âu 2 and 3 | 113 rows of houses from the drawing in place of 86 fragments. Only the row across Hải Âu 3 was seen in a photograph | gaps |
| The Zurich and the west | a façade grid measured earlier out of a flat there. Beverly, London, Paris, Pavilion take it over: estimate | as Sapphire |
| Streets by the hour | data/life.json `hours`: up to 99 vehicles and 110 people near by, cars at half of the kerbs and on the paving before shops, two or three together and a gap, by `research/parking.json`. Counted on three photographs of one place, the hours are estimates | 70 and 45 at any time |
| Mall, car parks, Brighton College, Vinschool | seen on photographs, colours and order right, sizes mostly by eye. Screen, fins and the roof on its trunk since 24 December | invented |
| Air | a clear day after a north-easterly, sixteen kilometres of sight: chosen after the drone pictures | six kilometres, brown |

**The showcase drive** runs from the Sapphire towers down the avenue past TechnoPark and along San Hô and Hải Âu 2 to the salt lagoon. Its views by day and night are in the lead's comparison folder, not here. By day the crowns are darker and heavier than on the pictures, and the far land greyer.

**Seen beside the pictures and not put right:** VinUni lacks its roof gardens. Phones and drones brighten shade and colour, so no colour here is surer than a tenth.

**Known on the ground:** 13 of 64,743 things stand wrong (the check `stands`, 25 December, on Atum World d12214a). No strip between two carriageways lies dark for more than 54 m: `tools/furniture.py` stops the build otherwise, and names every kind of thing that is 3 percent fewer than `research/counts.json` has. Whoever means it so writes the new numbers down with `tools/counts.py`. `town.json` says which tools built the town, and the checks fail when they are not those of the pin: then `tools/town.sh`, and all that follows it in `tools/all.sh`. A new hedge had once put out all 18 lamps of Hải Âu 2, and no check saw it.

**Order by lot:** lamps of the strips and the paths come first, by their rule, and trees and bushes give way to them. Every plant, bench and hut has dice of its own by its place, and parked cars by their street, so that a change in one street leaves the others alone: with Hải Âu 3 taken out, 220 of about 45,000 plants changed, all within 123 m. Huts and parasols stand in full rows, as they do from the air. How far apart is by eye.

**The check `careless`** said for a night that a car ended inside a house at (-676, -699). Its corner stood 14 to 16 cm before the wall, and only the ground's squares of ten centimetres called that spot house. The check now holds the body against the walls'
own lines, and first proves that a car set across a wall is found.

**Looked at again on 25 December, the three worst things:** the grounds of schools and towers (the buildings stand on open lawn, without wall, gate, court or beds), the beach in the evening (no shadow under loungers, parasols and palms at 17:00) and the village lanes (no scooter, wire or pot, and nobody in them).
On small lawns the stretches of yellow and green read as stains.

**Vehicles near the eye:** four are drawn whole, those that are largest in the picture, and light copies stand for the others. One vehicle whole has up to 320,000 triangles. The middle setting has two, the cheap one has one.

**Before a named place is built or judged:** look for photographs of that very place, and write into [research/places.json](research/places.json) where was looked, what each picture gives and what was not found. It has 26 pictures and 14 places without one, of 25 December 2026. That had not been done for the schools, and they were built after one photograph of one gate.

**Still estimates:** the lagoon's sand, how deep its water is (a pale shelf 11 m wide and an edge, by a photograph from the air), lamp heights, which rooms are lit, until when the light strips burn, everything in the villages. No daylight photograph of TechnoPark and none of the
lagoon was at hand. The light points of TechnoPark show one blue and cyan show, in slow bands. The real one runs pictures.

**Behind the photographs, seen in the comparisons:** roofs of towers are emptier, balconies carry no washing, air conditioners or shutters of their own, signs name trades and no real shops, hedges are much alike, villas repeat one front, no scaffolding or nets, no
banners on lamp posts, and at night no glow round lamps beyond what the lens adds. A photograph shows a hundred small things on a pavement where the game shows five.

## Small things that stood as towers, 24 December 2026

Slender white houses of 14 m stood on the lawns by the Sapphire towers. Most came from this place's own rule, not from the height raster: every narrow outline near a quarter's street got the 4.5 storeys of its row houses, a kiosk of 15 m² too, and was
called published. Now an outline under 60 m² in the estate is 3 m high unless it is a piece of a row (388 of them). Elsewhere Atum World's `tools/streets/raster.py` decides: 1,035 small outlines get 3 m, where the raster sees nothing, where they would be over
three times as high as wide, or where the open ground beside them has the same height and a taller neighbour stands near. Each has its reason as `height:why` in `sources/ocean-park/changes.json`. No photograph was looked at for any of them.

## On the finish of Atum World, since 24 December 2026

The finish pack `tropical_city` lies underneath, and what was measured or chosen here lies over it, through `tools/dress.py`: ground and pavers (`surfaces.json`), all fronts with their styles (`fronts.json`, `tools/fronts.py`), air, night hours, signs,
scooters and how little the estate has aged (`finish.json`, each with its `from`). `place/finish.gd` replaces two scripts of our own, `facades.gd` and `green.gd`, and a third of `ground.gd`. Our own stay: the map of plain ground, trees by street, furniture,
lamps, lakes, landmarks, buses and the depot, because no pack knows them. Tables, stalls and sellers stand before shophouses and in the old villages only, pipes, meters and yard gates in the villages only: a choice, no photograph shows any in the estate.

**Seen beside the photographs on this pin, and wrong:** the mall's folds are flat and white where the picture has deep grey ones, and its wall of yellow fins shows mostly white bars. Its forecourt is one bright field where dark joints and slabs should show, and the
road that runs there three metres from the photographer is missing. Before TechnoPark the trees are twice as big as on the picture and hide the fins, and no flowers show in the bed. The towers beside it are brown at night, on the picture white to violet, with
more windows lit.

| Kept from the photographs | Where it is now |
| --- | --- |
| Storeys, bays and colours of Sapphire, Masteri, TechnoPark, VinUni, shophouses, villas, mall, depot | `fronts.json`, unchanged, dealt out by `named` |
| Slabs of 0.6 m, red and yellow rows, asphalt and kerb by their measured grey | `surfaces.json`, unchanged but for sand and how much slabs differ |
| Avenue crowns, two rows in the median, fan palms, mangos | `green.json`. New: trees every 8.5 m along Đường Đại Dương, small round ones in the side streets, three kinds mixed along the rows at Hải Âu 3, 10 and 15, in pits with poles |
| Strips and points of light, warm lamps | `finish.json`, `fronts.json`, `furniture.json` |
| Haze of a clear day | `place.json`, unchanged. Clouds are new, by eye after the drone pictures |

## Air

Sky, horizon and distance come from one description, `air` in `game/data/place.json`: depth 0.24, exponent 1.34, albedo 0.92, a layer of 1 km, chosen for a clear winter day (see its `from`). The usual December day has two to three times that haze. The sky was deep blue because the engine only guessed at light that haze scatters more than once, and had haze take as much from red as from blue. The
distance was a fog that the ground part had added by itself. A grey card of 18 % in the sun shows as 129 of 255, 118 would be exact, and in the shade as 82, before 69.

## Known to be wrong or missing

- 4,435 heights are estimates, 418 are guesses, of 5,848. Street widths are worked out from measured spacing, not surveyed. No lane counts from the map.
- Twenty outlines that a machine saw and that shut main streets were taken out (`tools/corrections.py`, `REMOVE`). Nobody looked at them in a photograph, so one or the other may be a real house. 338 lanes (360 before) are still tighter than
  2.2 m between buildings, mostly alleys in the villages.
- How many drive, which cars and how they are painted is chosen, not counted.
  **There are more VinFasts here than in truth, and too few other brands.** The owner decided on 24 December 2026: some other brands too. Since the evening of that day a quarter of the private cars are Toyota Vios,
  Hyundai Grand i10, Mazda CX-5 and Kia Morning, and a quarter of the two-wheelers Honda Wave Alpha and Vision. Both quarters, and how the makes divide them, are guesses. In Hanoi as a whole far more two-wheelers are Hondas.

  Counted by eye on the photographs we have of the estate, each vehicle once:

  | Photograph | VinFast | Others |
  | --- | --- | --- |
  | Newone, first blue VF 9, 01 to 04, before the mall, 27 March 2023, 11:48 | 4: three VF 9 being handed over that day and a lettered VF 8 that came with them. None that was simply parked or passing | 7: Toyota Camry, a small Hyundai as a taxi, Mercedes GLC, a small white lorry, probably a Suzuki, two white SUVs and a red car that cannot be told |
  | Newone, VinBus 02 to 04, avenue by the shophouses, 2021 | 0 | one scooter, two cars too far away |
  | Newone, VinBus 01 and 05 to 18, Depot VOP, 2021 | buses only | 0 |

  So 7 of 11 were others, and all of those that were not there for VinFast's sake. That is one spot on one morning, more than three years ago, and carries no share: it says only that other brands are common. The share in the game is therefore
  a choice of ours and no measurement: `others.share` in `game/data/life.json`, 0.25 of the private cars, so that VinFasts stay the clear majority. Taxis and buses are VinFasts. When a street film of
  2026 comes, count again.
- **White walls under a closed sky are a little dark beside the road.** Linear luminance on the view of photograph 03: wall 0.410, road 0.166, a ratio of 2.5. That photograph has 2.8, five of Newone's (2021 and 2023) have 3.1 in the middle. Left as it is: a telephone changes a picture by as much. `closed_gain` and `closed_white` in
  `game/data/finish.json` made the picture a sixth brighter as a whole. By day in the sun, from dusk to dawn and by night neither does anything. By sun nothing was compared: there is no photograph of white fronts here.
- **Upper windows of the shophouses** mirror 0.03 and look into plain rooms, nearly all without curtains, since on two photographs some thirty of them are evenly dark and none shows goods or a curtain. Under a closed sky they had 0.045 to 0.067 before the curtains went, the photograph has 0.037.
- **Where cars park** is counted on photographs by kind of street, `research/parking.json`: 34 cars in four streets of San Hô, 18 along the kerb on the road, 11 half up, 5 on the pavement. 301 streets keep a strip for them along one kerb, and traffic of both ways moves over there (`tools/parking.gd`). That it is the kerb to the
  east-southeast is seen in San Hô and taken for everywhere. Tertiary streets: on the pavement, after four cars. Service roads: no photograph. Streets with a bus, 215, keep their whole width, and cars there stand mostly on the pavement: a choice.
- **Tables, stalls and guests** stand before every shop that serves food or drink and has room for them: 386 groups, 35 of them on Hải Âu 2, 2.9 to a hundred metres of shops. Photographs 02 to 04 of the first blue VF 9 show three cafés with four large cream parasols to some ninety metres there. Everything on other streets is a guess, as are
  the carts, how many guests there are, and stools before one other shop in seventeen. `tools/dress.py` names what has become fewer.
- **What shops sell** is a guess by the names on their signs, and the mix of trades is one too: `signs_from` in `game/data/finish.json`. Atum World has no picture of a kindergarten, a language school, an estate agent, yoga, flowers, pets, laundry or parcels. They borrow one: a kindergarten and an estate agent have books.
  The check `shops` holds the sign of each of 5,524 shops against the room behind it.
- **Plants are Atum World's since 25 December** (`assets/plants/street`, made out of free scans), and none is of the species that stands here. `game/data/green.json` says which real plant each is meant for and how it is known. Places, sizes and rows are ours (`tools/green.py`).
  - **The trees of San Hô and of the tree avenue at the Sapphire towers are a guess:** no photograph from the street shows them. Crown widths and distances are from the air, kind and shape of the crown are not known.
  - The strip in the middle of the avenue follows Newone's VinBus 01 to 06 (2021): a high kerb, a low yellow-green hedge, large dark leaves over the soil, fan palms without a stem. Hải Âu 2 has the same: a guess. The kerb is 0.3 m high, between 0.23 and 0.4 m read off two photographs.
  - The clipped bush has its colour from one bush on photograph 02 of the first blue VF 9. Colours of the other kinds are estimates, but for the low hedge and the ground cover.
  - Trees whose crown would grow into a house are smaller, and gone where too little would be left. How many cracks a road has and how wide they are: estimates.
  - Lawns and fields drift between green and yellow (`drift` in `game/data/surfaces.json`). How far is measured on seven pieces of three drone photographs, how wide the patches are is by eye.
  - The round bushes at the mall are 1.3 to 1.5 m wide and 0.65 to 0.8 m high. On photograph 02 they are 1.1 and 1.
- Fan palms: height and breadth measured on photograph 03, 8.7 m to the top. That rests on their distance, taken from their spacing. The rail along the French windows opposite the mall runs on behind the palms, where the photograph does not show it: a guess.
- Number plates: sizes and colours are published, the lettering is Liberation Sans.
- Rain wets level ground, glass and paint. Fronts, plants and furniture stay dry to look at.
- Lamp posts, benches, signs and trunks stop feet and wheels. People on foot walk along the footways of the map and do not look out for them.
- Light at dusk and dawn was not compared with anything. The glow of the city at night is one even tone, without brighter places over the centre.
- Screen-space reflections show in lakes and glass what is in the picture, and nothing that is not: a tower whose top is cut off is mirrored without its top. Their cost was never measured on a real graphics card.

## The showcase, decided by the owner on 23 December 2026

One polished drive: the VF 7 from the Sapphire towers past TechnoPark to the salt lagoon, by day and at night with the lights on. Whatever is seen on it comes first.
The rest of the electric fleet, scooters included, goes on beside it. No petrol cars.

## Wanted later: any vehicle in the player's own colours and artwork

Asked for by the owner on 24 December 2026, not urgent, after the VF 7 and the showcase. For every vehicle, scooters and the cars of the other places included, not for one model.

- **Works:** any colour, metal and flake, and other finishes such as a roof or a seat along with it (`paints` and `also`, Atum World's `vehicles/README.md`).
- **To build, in Atum World:** a picture on the paint. No car carries texture coordinates for its body, but the paint shader knows each point in the body's own metres, so one picture for each of left, right, top, front and rear can be laid on
  from outside, across doors and panels, without making a car again. Text must not come out mirrored on the other side. It stretches where a panel turns away.
- **From afar:** first the main colour only, then a small copy of the picture in the shared far draw.
- **For the player:** one place to choose colour, second colour and artwork for whatever they drive or ride, kept in the save. A place brings its own ready designs. A picture from outside is data, checked for size and kind.
- **Proof:** a car and a scooter, one of them from another place.

## To take this over

- **VinFast fleet:** `tools/photos/queue.txt` lists the openly licensed photographs by model. `python3 tools/photos/get.py tools/photos/queue.txt private/photos` brings them slowly into a folder that git ignores. Atum World's
  `tools/vehicles/README.md` and `recipes/cars/vinfast_vf3` show how one is made. After each outside comes a cabin like the VF 7's.
- **People:** Atum World's eight in summer clothes, baked here with the grips of our three scooters: `sources/people/crowd.json` says how. Another scooter needs `ride-ID` and `pillion-ID` there and another bake. Who stands and looks is `game/data/people.json`.
- **Ocean Park against photographs:** `research/cameras.json` holds the cameras. To add one, read `tools/fronts/README.md` in Atum World, mark corners of outlines, and give the style its `from`. Photographs of the lagoon and of TechnoPark by day are wanted most.

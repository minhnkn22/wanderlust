# The house on Dewey Street, and the bend outside

The first place of the road trip: a guest room in a house in Santa Monica, the shared area behind its door with kitchen and living room, the
passage that leads out to the street, and some 130 m of that street. The story wakes the player here at 8:06.

It is somebody's home. Only what a public survey, a published aerial photograph or a passer-by shows is used of the street. The inside follows
pictures that the room's host has published, which the owner of this project asked to use as a reference. They were looked at and measured, and
are neither in this repository nor in the game, as a file, a texture or a colour picked point by point. No name, face, review, number plate or
personal thing is here, and none was sent anywhere.

## Making it again

```sh
PY=~/Wanderlust-native/tools/py/bin/python3; ATUM=path/to/Atum-World   # with tools/interior/guest.py
cd places/bixby
$PY sources/venues/sm_dewey/surfaces.py SCANS MAPS                              # 20 s: floor, wood, plaster, cloth, tile, stone, two pictures
$PY sources/venues/sm_dewey/room.py $ATUM MAPS game/story/places/sm_dewey       # 100 s, with "draft" 20 s: geometry, light, what mirrors see, sm_dewey.tscn
$PY sources/venues/sm_dewey/surfaces.py SCANS game/data/story/sm_dewey street   # 5 s: asphalt, paving, shingles
(cd $ATUM; $PY -m tools.planting.grow PLACE/sources/venues/sm_dewey/plants.json LEAVES PLACE/game/data/story/sm_dewey/plants)   # 12 s
$PY sources/venues/sm_dewey/room.py $ATUM MAPS game/story/places/sm_dewey plan  # 1 s: only the boxes and named places of sm_dewey.tscn
$PY sources/venues/sm_dewey/surfaces.py - MAPS hall                             # oak, rug, print and the laptop's picture, all drawn
$PY sources/venues/sm_dewey/hall.py $ATUM MAPS game/story/places/sm_dewey/hall  # 170 s, with "draft" 40 s: the shared area
$PY sources/venues/sm_dewey/host.py game                                        # the host: pose, motion, picture
$PY $ATUM/tools/measuring/lidar.py ...                                          # the laser's points into SURVEY, the whole command is at the head of survey.py
$PY sources/venues/sm_dewey/survey.py $ATUM SURVEY                              # 60 s: outlines, heights, photographs, roofs. Needs rasterio
$PY sources/venues/sm_dewey/block.py $ATUM SURVEY game/data/story/sm_dewey      # 69 s, with "draft" less: the whole bend with house, passage, bay and shade
$GODOT --path game --script tests/dewey_views.gd -- OUT                         # pictures of all of it, names and words at its top
```

`SURVEY` is a folder that `survey.py` fills: `ground.npy` and `top.npy` (heights every 0.25 m over 150 x 150 m, bare and with all that stands on it),
`points.npz` (the laser's returns), `outlines.json` (the county's), `photo.webp` (the aerial photograph of 2022, cut to the same square), `looks.npz` (that of 2024 with its
infrared) and `roofs.json` (the planes of each roof). `SCANS` holds one folder for each scan of Poly Haven and ambientCG named in `surfaces.py`. Axes: metres, y up from the oak floor. Seen from the bed, -x is
out of the door and -z out of the window. The house stands 31.9 degrees off north.

| File | Has |
| --- | --- |
| `room.py` | Walls, openings, joinery, furniture and where each thing stands; the kit's `Scene` draws it |
| `hall.py` | The same for the shared area: kitchen, living room, desk, roof light, front door, and its sky |
| `host.py` | The man at the desk, out of one of the game's people. A build with private packs puts somebody else there, by `close_ups()`: [CAST.md](../../../CAST.md) |
| `passage.py` | Fence, lattice, steps and pots from the front door to the pavement, and the kerb bay. `block.py` calls it |
| `build.py` | Sky, bake of its light and the lamps' (Atum World `tools/roomlight`), four small panoramas for what shines, `sm_dewey.tscn`, import settings |
| `surfaces.py` | Finishes, from free scans or drawn |
| `plan.py` | The street, traced in metres; the house, read off the laser by hand |
| `survey.py` | Fetches and works out what `block.py` reads of the real place |
| `block.py` | Ground, kerbs, lanes, my own house, poles, planting, and the light of 8:06, 12:30 and 16:48 baked in |
| `bend.py` | What stands along the street: the frame over the reservoir, the bank's wall, fences, guard rails, signs, grass, bins, and the houses round it. `block.py` calls it |
| `../streetside.py` | Shared with Bubuey's: rails, fences, walls, mesh, signs, tufts, and the one picture that all plain paints and signs of a place share |
| `plants.json` | Ten kinds of plants, grown by `tools/planting/grow.py` |

Since 2 January 2027 the whole bend is drawn by one run of `block.py`; `passage.py` no longer runs by itself. Out of it come `block.glb` (ground, kerbs, my own house, and `things`, `blades` and
`link`: all plain paints, grass, wire mesh), `homes.glb` (the houses round the bend, near and far form), `things.png`, `blocks.jpg` and its relief (the wall's masonry).

## The house: how its parts lie

The bedroom is as the pictures show it, door and window in their places. Looking out of its door the kitchen is on the left and the living room on the right, where the host
works at a standing desk, his face to that door. The front door is opposite, in the west wall; the passage runs from it along the house to the pavement, and the car stands there at the kerb.

**One outline is not the measured one.** On the survey the bedroom's door gives onto a porch and a forecourt, not into the house. For a shared area behind that door the house has an
addition on that forecourt: 5.76 x 5.83 m, its front in line with the bedroom wing's, its side in line with the main house's, under a gable of its own that runs back into the main
roof. The main house is opened to it. Every other outline, eave and ridge is the measured one. `plan.py` has the addition as the fifth of the house's `parts`.

| Part | In the room's metres | How it is known |
| --- | --- | --- |
| Outlines, eaves and ridges of wing and main house | wing x -1.93 to 5.10, z -0.18 to 5.70; main house x -7.69 to 5.30, z 5.65 to 16.5 | **Measured**: laser and the county's outline |
| The addition | x -7.69 to -1.93, z -0.18 to 5.65 | **Invented**, on ground that is an open forecourt in the survey |
| That bedroom, shared area, passage and street follow one another, kitchen left, living room right, host on the right | | **Told** by the owner of this project, who has stayed there |
| Bedroom's door (x -0.26, z 3.14 to 3.90) | 0.76 x 2.03 | **From the pictures**, see below |
| Shared area | x -7.54 to -0.38, z -0.03 to 9.60, without the bedroom's bath (x over -2.00, z under 3.08); ceiling 2.50 | How deep it is, the beam where the main house was opened and the roof light (0.80 x 1.40, at -2.70, 4.15) **invented** |
| Everything in it, two windows to the street, one over the sink, the front door (z 4.35 to 5.25 in the west wall) and its colour, the shut door to the host's own rooms | | **Invented** |
| The host | 1.87 m tall, at (-6.15, 2.86) | **Invented**: nobody asked who lives there |
| Passage: fence, gate, lattice, landing, slabs, pots, two letter boxes without names, second lantern | x -9.61 to -7.69, z 5.62 to -5.20, falls and rises with the ground | The ground **measured**, the rest **invented** |
| Kerb bay, centre (1.17, -6.77), 1.19 m off the kerb, front to the east as its lane runs | 6.4 m each way | The kerb **measured**. **Invented** that one may park there: on the photograph of 2022 a green cycle lane runs along that kerb and nobody stands on it. Its paint stops for the bay |

The bed before the window begins at the addition, and the three bins stand outside the fence. The forecourt's bay is gone. `room.glb` still has the porch that was baked with it; the game leaves that node out.

**The way out** is written once: `way_out` in `game/data/venues/sm_dewey.json`, points `[x, z]` in the room's metres from beside the bedroom's shut door to the pavement by the car. The tests walk it.

The front door has no box in `sm_dewey.tscn`: it opens by itself to whoever comes within 1.6 m (`who`, or the camera) and shuts behind them; `front_moved` tells when. `host_look(at, on)` lifts the host's head; left alone he
looks up by himself at who comes in or stands by him. Behind the bedroom's shut door the shared area is not drawn, and the other way round.

## The room: from which picture each part is

The pictures are called after what they show: bed 1 to bed 4, bath 1. The camera of each was solved from corners of the window, the door and the
ceiling, with a queen mattress (1.52 m), the 55-inch screen (1.21 m) and the door (2.03 m) as the measure. Laid over them, edges fall within
2 to 4 cm near the camera and some 8 cm at the far wall.

| Part | Size | From |
| --- | --- | --- |
| Room | 3.52 x 3.23 m, ceiling 2.50 | bed 1, 2, 3 |
| Entry in its recess, smoke detector | x -0.26 to 1.05, z 3.08 to 3.95 | bed 1, 3 |
| Room door with lever, lock and hook | 0.76 x 2.03 | bed 1, 3, 4 |
| Closet: two sliding doors, shelf, rail, hangers, organiser, shoe rack | opening 1.78 x 2.04 | bed 1, 2, 3 |
| Window of two sashes, wooden blinds | 2.09 x 1.30, sill at 0.80 | bed 2, 3 |
| Screen, vent, switch, outlets | 55 in, centre at 1.49 | bed 1, 2, 3 |
| Chest of four drawers | 0.82 x 0.50 x 1.04 | bed 1, 2, 3 |
| Bed, duvet, pillows | 1.67 x 2.15, headboard 1.00 | bed 1, 2, 3 |
| Table, task chair, lamp, tower heater | 1.00 x 0.60 x 0.73 | bed 1, 2, 3 |
| Tray table with vase, carafe and a red cloth | 0.45 across | bed 2 |
| Picture over the bed: its size and that it shows an elephant. The painting is our own | 1.02 x 0.78 | bed 2 |
| Ceiling lamp | 0.33 across | bed 1, 2, 3 |
| Bath: door, cabinet, mirror, bar of light, toilet, where they stand | cabinet 1.18 x 0.53 x 0.84 | bed 1, 3 |
| Bath: stone top, oval basin, tap, tiles with a dark course, glass, towels, bottles | | bath 1 |

**Inferred:** how deep the shower is and its fittings, all backs of things, the light: sky through a window to
the north-north-west, no sun in there at any hour. **Invented:** the alarm clock, the picture on the screen (our own Big Sur), the print in the bath.

## The street: what is measured and what is not

Plan metres count from 118.45631 W, 34.00969 N, x to the east and z to the south. `sm_dewey_block.gd` turns all of it into the room's frame.

| Part | How it is known |
| --- | --- |
| Heights of the ground, the slope, kerbs' places, the houses' eaves, ridges and roof planes, the frame over the reservoir, six poles and four lamps, crowns of trees | **Measured** in the laser survey. Ridges of my own house come out within 0.1 m, those of the others within 0.2 to 0.5 m |
| Kerbs, lanes, green paint, buffers, arrows, islands, forecourt, solar panels, parked cars' places | **Measured**: traced over the aerial photograph, whose pixels are 0.6 m wide (drawn at 0.3 m). Laid over it again they lie within half a metre, out to all five edges of the square |
| Outlines of houses | **Measured** by the county |
| Kinds of trees on the public ground | City's inventory of trees; their size from the laser |
| Colours of soil and of the ground; where the shrubs of the slope are green, grey or dry | **Read off** the aerial photographs of 2022 and 2024, the second with infrared |
| That a wall in steps holds the bank, that wire mesh stands on it, guard rails round the bend, the board fence to the east, the white wall, the upright figs and the dark conifers to the west, the yellow arrows, the other signs, hydrant, the grey old road with its dark trenches and seams | **Seen from the street** in published street-level pictures, looked at on 2 January 2027 and not kept. Their places and heights are to a hand's breadth or two, their colours by eye |
| Width of a stripe, size of cyclist and arrows, posts of 0.91 m | **Inferred** from the federal manual for markings (MUTCD) |
| Wires between the poles, the low wall before the bed, the line to the roof | **Inferred**: a laser does not see a wire, but it saw the arms they hang on, and a step in the ground |
| Kind and colour of the nearest houses' walls, their roofs' stuff, where a garage is | **Seen from the street**, by eye |
| Places of windows and doors in those houses, everything of the houses further off but outline and roof | **Invented**, except the window and the door of the room itself |
| Bins, lantern, electric meter, downspouts, vent, each shrub in the beds, each tuft on the islands, each crack, patch and oil stain | **Invented**, of the kind that every house and street here has. House numbers are left out |
| Which cars stand in the driveways | **Invented**. No car has a number plate |

## Light

The rooms' light is their own bake. No sun falls into the shared area at 8:06: it stands behind the house. Outdoors the sun of `light_rig.gd` shines on everything and a shader takes away what houses, trees and slope keep off: baked for three hours and blended between them, since a
browser cannot afford shadow maps here. The one car that moves throws a shadow that the ground's shader works out (`carry`). An eye used to the street sees the room darker, and the other way round (`FROM_OUTSIDE`).

## Sources and licences

| What | Licence |
| --- | --- |
| Heights and points: USGS 3D Elevation Program, `CA_LosAngeles_1_B23`, 2023 | public domain |
| Aerial photographs: USDA NAIP 2022 and 2024, 0.6 m | public domain |
| Letters on the signs: Aileron, which comes with Pillow | CC0 1.0 |
| How the street looks to who stands in it: street-level pictures of the place | looked at only, nothing of them is here |
| Outlines of houses: Los Angeles County, `LARIAC_Buildings_2020` | County of Los Angeles eGIS Hub, [Terms of Use](https://egis-lacounty.hub.arcgis.com/pages/terms-of-use), read 27 December 2026: "you are granted a license to copy, publish, distribute and/or transmit the Data, to adapt the Data and to exploit the Data for commercial and/or personal use". Nothing may suggest that the county endorses the use, there is no warranty, whoever breaks the terms loses the licence and answers for the damage. A citation is recommended, not demanded |
| Trees of the city: Santa Monica open data, Trees Inventory | ODC-BY 1.0 |
| Oak, cherry, plaster, cotton, concrete, stucco, asphalt, shingles: [Poly Haven](https://polyhaven.com/license) and [ambientCG](https://docs.ambientcg.com/license/), named in `surfaces.py` | CC0 1.0 |
| The host: body, clothes and breathing from Microsoft Rocketbox (`assets/people/lookout/m06`), hands and colours changed | MIT, its notice in `game/data/story/sm_dewey/host/CREDITS.md` |
| Tiles, stone top, basket, oak of the furniture, rug, prints, the laptop's picture, surfboard | drawn here |
| Leaves of the plants: ambientCG LeafSet013, 022, 024 | CC0 1.0 |

## What it costs

See [STATE.md](../../../STATE.md) for the room and the bend alone. With the shared area, 2 January 2027: 39 MB of files, 22 MB packed (28 and 17 before). In the browser's renderer, run on
the desktop, in the same view before and after: 164 draws on waking (163), 203 along the bend (159), 298 from the wheel (254); 145 to 192 inside the shared area, 273 at the most on the
street with the car in view. 186 MB of pictures (149). It has not been measured in a browser.

The street as it is now, the same evening: M2 MacBook Air, Compatibility on the desktop, 8:06, `tests/town_views.gd`, before and after. Again not in a browser.

| View | Draw calls | Triangles, millions |
| --- | --- | --- |
| out of the passage | 533, 484 | 2.83, 3.00 |
| at the car | 462, 419 | 2.62, 2.80 |
| from the wheel | 384, 336 | 2.44, 2.65 |
| back at the house | 656, 612 | 3.24, 3.49 |
| back from the east | 651, 601 | 2.56, 2.81 |
| along the pavement | 467, 424 | 2.63, 2.82 |
| to the tank | 405, 359 | 2.19, 2.37 |
| the next houses | 340, 306 | 2.04, 2.22 |
| to the west | 296, 251 | 1.57, 1.80 |
| to the east | 215, 164 | 1.21, 1.53 |

251 MB of pictures. The street and the café's lane together add about 11 MB to the packed download.

## What still does not look like a photograph

Trees over 70 m off are flat pictures, and crowns near by have fewer leaves than real ones. Windows of the other houses mirror a drawn sky, not the street. Walls and roofs of the neighbours are clean and have no
curtains, plants or things behind them. The stems of the eucalyptus are too plain, the green paint of the cycle lane too clean. The square ends after 75 m; beyond it stand the town's own simpler houses.

# The coast's heights, survey against game

What this led to is in [the notes](../../../../docs/godot-coast-heights.md).

## Before

24 December 2026. Metres above the sea. The survey is the USGS one of 2023, whose points on water lie at 1.0 to 1.2 m. The game's still water is at -2.4.

| At x | Road or lot, survey | Road or lot, game | Waterline at z, survey | Waterline at z, game |
| --- | --- | --- | --- | --- |
| -1180 | 5.4 | 2.3 | 60 | 58 |
| -1140 | 5.2 | 2.3 | 44 | 40 |
| -1060 | not surveyed | 2.3 | 16 | 6 |
| 1240 | 5.1 | 2.3 | 64 | 56 |
| 1280 | 4.8 | 2.3 | 36 | 29 |

So the plan is right within about ten metres and the heights are not. Beside the pier the real lot ends in a bank that falls 4 m within 8 to 12 m, and the sand below it runs out gently.
The game falls evenly to a flat bed 1.5 m under the water. `profile.gd` prints the game's side of it from a built project.

## After

![Before, left, and after](views.webp)

Same cameras, same hours. `godot/tests/heights_views.gd` takes them, from the road, from the pier and from eyes 1.65 m over the sand wherever that lies.

| Look at | Before | After |
| --- | --- | --- |
| The real road over the sea, along the playable coast | | 4.3 to 7.8 m, 5.2 on average |
| The game's road over the sea | 2.3 m | 5.2 m |
| Beach at station 15380, metres over the sea at 32, 40, 48, 56 and 64 m from the road | not kept | 4.6, 3.7, 2.7, 1.4, 0.5 |
| Boulders in the open, of 736 | 675 | 734 |

Putting the umbrellas on the sand with their towels added 0.7 MB to the 472 MB of the built game. `towels.py CACHE` compares every corner of the stand's towels with the drawn sand: they
lie 0.000 to 0.090 m over it, which is their thickness.

## Independent review

It held the engine half for two faults in `ground.py`: a mask in a file beside the model was overlooked, and heights in feet or in scaled numbers were taken for metres. Neither touches
Malibu, whose heights came out the same to the last bit after the repair. It also found six smaller things. Coarse grids were shifted at the edge and hid holes. The wet sand
followed deeper troughs than the water, by up to 31 cm. The build took a cache with the old heights for walkers beside the new scenery. Two towels floated by up to 7 cm. The suite ran
the coast's test on a template that lacks the sea's height. And 2.9 km of road were called six. All are fixed, each fault that a test can hold has one, and the build refused a real old cache.

A second look passed this game's half and found four more faults in how `ground.py` took means for coarse grids. They are fixed and tested there and touch nothing here: Malibu's heights
are still the same to the last bit.

All 15 fixed views: the road, the car, the cafe and the forecourt differ by 0.14 of 255 or less. Carbon Beach, the pier, its bench and the rain over the sea changed, as they should.
The native suite, the map test on the packed data and the browser game's tests pass.

Milliseconds a frame on the M2 Mac mini, by `heights_views.gd --cost`, both builds in turn and twice, which agreed within 0.12:

| Same camera | Before | After |
| --- | --- | --- |
| From the road at the pier | 15.2 | 15.3 |
| Above the pier's beach, above Carbon Beach | 18.6, 21.8 | 18.7, 21.9 |
| From the pier's rail down, along the pier | 18.1, 16.3 | 18.6, 16.8 |

The five views from the sand stand at other places in the two builds and took between 1.7 less and 0.3 more. Nothing here was tried on the MacBook.

## A crash on the way

`coastal_depth.mjs` still expected the old coast and compared two maps of 763,000 bytes with `assert.deepEqual`. When they differ, that writes out both, and took 11 GB in each of four
parts run side by side. The Mac mini with 8 GB restarted. The test compares with `equals` now and holds the bed as well.

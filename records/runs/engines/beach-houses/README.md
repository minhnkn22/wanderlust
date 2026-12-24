# The houses along Malibu's beach

What this led to is in [the notes](../../../../docs/godot-beach-houses.md).

![Before, left, and after](before-after.webp)

Same stations, hours and cameras: three from the road, two from the sand, one at nine in the evening. An M2 Mac mini, Godot 4.7.2, Metal.

![Thirty houses as the laser saw them and as they were made](seen-and-made.jpg)

The thirty worst of 120, the worst first. Left of each pair the survey, right the house in the game, both lit from the side and coloured by height. This sheet showed ten "new houses" that were trees and four roofs that began below the ground. All tests had passed before.

## Cost

Middle of 64 frames each, at 1280 x 720 as the picture lab draws it, whole frames with the picture read back. The game before had other houses in the same places. The last two columns were measured on the final build, after the repairs below, and the first one earlier the same night.

| Look at | Game before | Now | Now, without the row |
| --- | --- | --- | --- |
| Driving, the first houses | 22.2 ms | 22.1 ms | 21.7 ms |
| Driving, where they stand closest | 21.9 ms | 20.9 ms | 20.0 ms |
| Driving, the highest ones | 22.7 ms | 21.5 ms | 20.6 ms |
| On the pavement | 21.9 ms | 20.9 ms | 19.8 ms |
| On the sand | 24.0 ms | 22.6 ms | 24.0 ms |
| From above | 22.0 ms | 21.5 ms | 21.6 ms |

One frame more or less is about 1 ms here, so nothing got slower or faster that one could rely on. Textures hold 1,185 MB as before, meshes 400 MB instead of 419. The game's data is 18 MB smaller.

## Tests

`beach_houses` looks at every part of every house: none on the pavement, the pier, our home or the ways to the sand, all solid. It walks both ways to the beach, reads how deep the walls beside the sand are drawn, and goes on with trips saved inside 119 of the houses, at three places in the first part of each. The other parts are not tried that way. Of the engine, `tests/houses.py` and `tests/anka_houses.gd` build two invented settings.

## Independent review

Astra held the first version back with ten findings. The [development log](../../../../DEVELOPMENT_LOG.md) has what they were. Each is mended, and those that a test can see have one: walls under a sloping roof, both sides of a street, a door behind a hedge, a bend, half a set of records, nothing at all (in the engine's `tests/houses.py` and `tests/anka_houses.gd`), and walls over the sand and in the car park (in `beach_houses`).

A second look at the repairs found four more, also mended and tested: a seam of up to 5 cm where a roof climbs away from the wall behind it, walls made twice in the same plane, which flicker, a house in the corner of two streets that kept clear of only one, and a cut file of shadow walls that was taken for a whole one.

The engine revision that holds these last repairs is `7a0fb053`, pinned in `godot/atum-world.lock.json`. With it Malibu was built anew, and `beach_houses` passed on that build.

On that build all four parts of the native suite and `npm test` passed, and the pictures above were taken.

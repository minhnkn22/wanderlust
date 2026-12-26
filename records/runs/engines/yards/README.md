# The yards before the shops

What this led to is in [the notes](../../../../docs/godot-yards.md).

![Before, left, and after](before-after.webp)

Same stations and cameras, at two in the afternoon. The car park at 17,010, the shops by the pier, the inn at 16,740, the inn at 16,190, and on foot in the car park at 17,000, where the hill was before. An M2 Mac mini, Godot 4.7.2, Metal.

## Cost

Whole frames at 1280 x 720 as the picture lab draws them, with the picture read back. One run each on 26 December 2026. One frame more or less is about 1 ms here.

| Look at | Before | After |
| --- | --- | --- |
| Driving, the first houses | 23.95 ms | 23.64 ms |
| Driving, where they are dense | 23.17 ms | 22.93 ms |
| An inn, from the pavement | 19.64 ms | 19.89 ms |
| The highest villas | 19.14 ms | 19.55 ms |
| Flats in steps | 19.90 ms | 20.10 ms |
| From above | 23.98 ms | 22.41 ms |

Meshes hold 360 MB instead of 365, textures as before. `lot.json` is 0.8 MB.

## Driven and walked

`yards` in the native suite: a car gets off the road at all 33 entrances and nowhere beside them, and drives up into one with pedals and wheel. 390 walks in and around the yards, the largest step 8 cm, nobody in a house, a trunk or a parked car. At 599 places one steps from the pavement into a yard.

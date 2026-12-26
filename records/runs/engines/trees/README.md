# Malibu's real trees

What this led to is in [the notes](../../../../docs/godot-trees.md).

![Before, left, and after](before-after.webp)

Same stations, hour and cameras, from the pavement by the beach. An M2 Mac mini, Godot 4.7.2, Metal.

![Late in the afternoon at station 16,950, now](late.webp)

![What was found, over the photograph of 2022](found.webp)

The photograph is the US Department of Agriculture's, public domain. Circles are as broad as the crowns: red fan palms, orange date palms, blue the tallest, yellow sycamores, violet pines, green evergreens, white shrubs.

## Cost

Middle of the frames of one run each at 1280 x 720 as the picture lab draws it, whole frames with the picture read back, on the evening of 26 December 2026.

| Look at | Game before (#90) | Now |
| --- | --- | --- |
| Driving, the first houses | 24.0 ms | 23.1 ms |
| Driving, where they stand closest | 21.8 ms | 22.9 ms |
| The inn, from the pavement across | 19.1 ms | 19.1 ms |
| The highest ones | 18.7 ms | 18.3 ms |
| Flats in steps up the hill | 18.7 ms | 19.5 ms |
| From above | 21.3 ms | 21.8 ms |

At most 1.1 ms more, and a run differs from the next by about as much. Textures hold 1,280 MB instead of 1,185, meshes 365 instead of 368. The last change to the leaves' shaders, which limits a few numbers, came after this and was not timed again.

## Flashes

Moments in which a soft spot on the hill was more than 14 of 255 steps brighter than just before and after, 60 at each place, from the pavement at 14 h:

| Station | Game before (#90) | Now |
| --- | --- | --- |
| 15,200 | 0 | 0 |
| 15,900 | 3 (up to 102 steps) | 0 |
| 16,500 | 0 | 0 |
| 17,000 | 1 (34) | 0 |
| 17,500 | 0 | 0 |
| 17,900 | 1 (22) | 0 |

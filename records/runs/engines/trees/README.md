# Malibu's real trees

What this led to is in [the notes](../../../../docs/godot-trees.md).

![Before, left, and after](before-after.webp)

Same stations, hour and cameras, from the pavement by the beach. An M2 Mac mini, Godot 4.7.2, Metal.

![Late in the afternoon at station 16,950](late.webp)

![What was found, over the photograph of 2022](found.webp)

The photograph is the US Department of Agriculture's, public domain. Circles are as broad as the crowns: red fan palms, orange date palms, blue the tallest, yellow sycamores, violet pines, green evergreens, white shrubs.

## Cost

Middle of 32 frames each at 1280 x 720 as the picture lab draws it, whole frames with the picture read back, one run each on 26 December 2026.

| Look at | Game before | Now without trees | Now |
| --- | --- | --- | --- |
| Driving, the first houses | 24.0 ms | 23.1 ms | 23.8 ms |
| Driving, where they stand closest | 21.8 ms | 20.9 ms | 23.4 ms |
| The inn, from the pavement across | 19.1 ms | 22.1 ms | 19.6 ms |
| The highest ones | 18.7 ms | 23.0 ms | 18.8 ms |
| Flats in steps up the hill | 18.7 ms | 23.4 ms | 19.5 ms |
| From above | 21.3 ms | 25.7 ms | 22.0 ms |

The middle column was taken while something else ran on the computer from its third row on, and says nothing there. Against the game before the trees cost 0.1 to 1.6 ms. Textures hold 1,280 MB instead of 1,185, meshes 365 instead of 368.

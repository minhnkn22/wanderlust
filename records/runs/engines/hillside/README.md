# The houses on Malibu's hill side

What this led to is in [the notes](../../../../docs/godot-hillside.md).

![Before, left, and after](before-after.webp)

Same stations, hours and cameras, from the pavement by the beach, the last one at half past eight in the evening. Taken before the repairs of the review: the houses are the same, some of their colours fell differently since. An M2 Mac mini, Godot 4.7.2, Metal.

![The inn at station 16,200: the photograph of 2022, and what the laser saw](inn.jpg)

Left the photograph of the US Department of Agriculture, public domain, with the county's outlines, right the laser's heights. This inn had come out as 29 boxes in steps while the tool measured both wings in one frame.

## Cost

Middle of 72 frames each at 1280 x 720 as the picture lab draws it, whole frames with the picture read back, one run each on 26 December 2026.

| Look at | Game before | Now |
| --- | --- | --- |
| Driving, the first houses | 23.1 ms | 22.7 ms |
| Driving, where they stand closest | 22.1 ms | 21.2 ms |
| The inn, from the pavement across | 18.7 ms | 17.7 ms |
| The highest ones | 19.3 ms | 18.0 ms |
| Flats in steps up the hill | 19.9 ms | 18.1 ms |
| From above | 22.0 ms | 21.5 ms |

Meshes hold 369 MB instead of 400, textures 1,185 MB as before.

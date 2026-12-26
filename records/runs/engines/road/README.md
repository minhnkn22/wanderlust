# The real surface of the highway

What this led to is in [the notes](../../../../docs/godot-road-surface.md).

![Before, left, and after](before-after.webp)

Same stations and cameras, at two in the afternoon: before the pier's car park, the crossing at 16,150, the highway at 17,672 and two of them in rain. An M2 Mac mini, Godot 4.7.2, Metal.

## Cost

Whole frames at 1280 x 720 as the picture lab draws them, with the picture read back. One run each on 26 December 2026, one right after the other. One frame more or less is about 1 ms here.

| Look at | Before | After |
| --- | --- | --- |
| Driving, the first houses | 25.16 ms | 22.14 ms |
| Driving, where they are dense | 22.64 ms | 21.85 ms |
| An inn, from the pavement | 19.49 ms | 17.83 ms |
| The highest villas | 19.11 ms | 17.86 ms |
| Flats in steps | 20.21 ms | 19.74 ms |
| From above | 22.91 ms | 21.14 ms |

It costs nothing that could be measured. That it should be faster is chance or the machine. Textures hold 1,256 MB instead of 1,245, meshes 365 instead of 360.

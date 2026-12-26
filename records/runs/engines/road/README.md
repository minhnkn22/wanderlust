# The real surface of the highway

What this led to is in [the notes](../../../../docs/godot-road-surface.md).

![Before, left, and after](before-after.webp)

Same stations and cameras, at two in the afternoon: before the pier's car park, the crossing at 16,150, the highway at 17,672 and two of them in rain. An M2 Mac mini, Godot 4.7.2, Metal.

## Cost

Whole frames at 1280 x 720 as the picture lab draws them, with the picture read back. One run each on 26 December 2026, one right after the other. One frame more or less is about 1 ms here.

| Look at | Before | After |
| --- | --- | --- |
| Driving, the first houses | 22.23 ms | 22.85 ms |
| Driving, where they are dense | 21.50 ms | 21.91 ms |
| An inn, from the pavement | 18.60 ms | 18.73 ms |
| The highest villas | 18.82 ms | 18.50 ms |
| Flats in steps | 19.27 ms | 19.02 ms |
| From above | 21.49 ms | 21.64 ms |

No difference that is larger than chance. Textures hold 1,254 MB instead of 1,245, meshes 360 as before.

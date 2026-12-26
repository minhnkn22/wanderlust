# Malibu's kerbs

What this led to is in [the notes](../../../../docs/godot-kerbs.md).

![Before, left, and after](before-after.webp)

Yellow and red before the shops at 16,570 m, a drive and a worn red kerb at 17,015 m, the crossing at 16,598 m, and the pavement that now begins before the forecourt, at 15,404 m. The same places at two in the afternoon.

## Cost

Whole frames at 1280 x 720 as the picture lab draws them, on an M2 Mac mini with Godot 4.7.2 and Metal, on 27 December 2026, one right after the other. A millisecond more or less is chance.

| Look at | Before | After |
| --- | --- | --- |
| Driving, the first houses | 23.01 ms | 24.67 ms, a second time 23.65 |
| Driving, where they are dense | 22.74 ms | 22.51 ms, a second time 22.11 |
| An inn, from the pavement | 19.00 ms | 19.16 ms |
| The highest villas | 18.46 ms | 18.55 ms |
| Flats in steps | 19.21 ms | 18.93 ms |
| From above | 22.12 ms | 21.96 ms |

A few thousand triangles fewer, since five thousand slabs are gone. Buffers hold 368 MB instead of 362. Textures are the same.

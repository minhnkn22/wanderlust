# Lights, lamps and people who cross

What this led to is in [the notes](../../../../docs/godot-signals.md).

![Before, left, and after](before-after.webp)

The pier and the crossing at 16,605 m, at two in the afternoon and nine in the evening, from the same places.

![Two people cross at the pier while a car waits](crossing.webp)

At the pier, every three seconds from the fifth after they may go.

## Cost

Whole frames at 1280 x 720 as the picture lab draws them, on an M2 Mac mini with Godot 4.7.2 and Metal. One run each on 27 December 2026, one right after the other. A millisecond more or less is chance.

| Look at | Before | After |
| --- | --- | --- |
| Driving, the first houses | 22.97 ms | 23.94 ms |
| Driving, where they are dense | 22.71 ms | 22.73 ms |
| An inn, from the pavement | 19.16 ms | 19.20 ms |
| The highest villas | 18.52 ms | 18.57 ms |
| Flats in steps | 19.49 ms | 19.21 ms |
| From above | 22.01 ms | 21.72 ms |
| Shops by night | 17.00 ms | 17.70 ms |
| Shops by night, from the pavement | 19.04 ms | 19.46 ms |
| Both sides by night | 18.61 ms | 18.93 ms |

By night the eight real lamps cost some 0.3 to 0.7 ms. Textures hold 1,266 MB instead of 1,254.

These pictures had nobody crossing in them. People who cross take 0.07 ms of the processor in a middle frame, 0.1 in one of a hundred and at most 2.9, over two minutes at the pier. Reading them and asking for their ways took 60 ms at once at first, seen as a jerk. That happens while the game loads now.

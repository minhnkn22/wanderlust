# A summer's day on the beach, what was looked at

- `photograph.webp`: NOAA's aerial photograph of 2010 beside the beach, in four rows from the west end of Carbon Beach to Surfrider, with what `scattered.py` found. Red a parasol, magenta a towel, blue a board, yellow somebody standing, cyan something small.
- `places.webp`: the same three views before, left, and after, at one o'clock: from the road's end of Surfrider, from the point, and from 75 m above.
- `near.webp`: at the rainbow parasol from two sides, and on the pier.

Looked at again after the review's repairs: `near.webp` is of the repaired build.

Cost on the M2 at 1280 x 720, whole frame with the picture read back, people and things off and on in turns, middle of 64 frames each:

| Where | Off | On |
| --- | --- | --- |
| Beside the rainbow parasol, looking west | 15.7 ms | 17.3 ms |
| The same, looking at the pier | 23.0 | 24.2 |
| On the wet sand at half past four | 18.3 | 19.6 |
| On the pier, at a bench | 14.8 | 15.3 |
| On the pier, looking out | 13.9 | 14.4 |
| On the pier, looking at the bench from the rail | 14.9 | 15.2 |

The computer used swap at the time, so take the differences and not the sums.

Malibu took 120 files of the engine's present state with this. All native checks passed on it in four parts. Of the 15 fixed views, taken from the build before and from this one, ten are the same to the eye and to 0.03 of 255 steps on the mean, and the others
differ where people now stand: at most 0.71 on the mean and 0.7 % of the picture, at the pier.

[What was done and what is still wrong](../../../../docs/godot-beach-day.md)

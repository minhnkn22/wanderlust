# First playtest of the coast · evidence

23 December 2026, M2 mini, Godot 4.7.2, Atum World ba75c89. Left is the game after #56, right is this work, at the same hours.

![Pier at 15:30, open sea at 18:03, pier at 14:00](outside.webp)

![Driver's seat at 14:00 and 17:00](cabin.webp)

The first pair faces different ways because the new bench faces the sea on its own side.

## Checks

Clean build, native suite in three parts, 116 npm checks (9 browser checks left to CI), 15 standard views in full quality and Economy, Mac display guard, Atum World's suite. A photo was saved through the 7 key and opened.

## Frame time

Milliseconds at 1920x1200 with 3D at 67 %, no vertical sync, means. The Mac was shared and a browser was using its graphics chip at times, so treat 2 ms as noise.

| View | Before | Now | Economy before | Economy now |
| --- | --- | --- | --- | --- |
| Driver's seat | 34.8 to 35.5 | 36.2 to 39.6 | 24.9 | 27.6 |
| Road at 18:00 | 18.5 to 20.3 | 19.4 to 19.7 | 13.5 | 14.1 |
| Café | 20.6 to 22.0 | 20.7 to 21.3 | 12.7 | 13.8 |
| Night | 27.3 to 28.9 | 29.7 to 30.0 | 21.5 | 23.6 |
| Pier, same pose toward the sea | 17.9 to 18.0 | 22.3 to 23.9 | 14.4 to 15.0 | 16.0 to 16.3 |
| Pier, same pose toward the shore | 22.3 to 29.6 | 24.2 to 25.4 | 17.5 to 18.4 | 18.5 to 18.7 |

Looking out to sea costs about 5 ms more in full quality and 1.5 ms in Economy. Taking parts out one at a time found no single cause: benches, boats, sea and sky each account for about a millisecond. The driver's seat remains the slowest view and is not at 60 frames a second on this machine.

## Café camera

| Turn, rad/s | Frames behind a wall, before | Now | Largest step now, m |
| --- | --- | --- | --- |
| 1.0 | 27 | 0 | 0.25 |
| 1.9 | 13 | 1 | 0.31 |
| 3.5 | 12 | 2 | 0.33 |

2,400 frames each, ten tight spots.

## Not checked

By ear: horn and indicator tick. On the MacBook: any of this, until it is packaged. Cars, sounds and small props are still modelled or synthesized.
